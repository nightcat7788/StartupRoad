#!/usr/bin/env python3
"""Core 分层与写入纪律守卫。

在 4.3 万行的存量 Godot 工程里，架构约束靠人守不住，必须靠 CI 拦。
本脚本把已实测确认的工程纪律固化为可自动判定的红线：

1. 唯一写入口：声望只能经 GameState.add_reputation() 改，不得直接写 state.reputation。
2. 唯一账桶：month_ledger 只能经 GameState.record_ledger() 写，不得直接下标赋值。
3. 依赖方向：core 内不得出现 A 引 B 且 B 引 A 的循环引用（class_name 静态调用图）。
4. 文件体量：core 单文件行数与函数数上限（巨型文件拆分的进度尺，不是禁止新增）。
5. 现金写入形态：state.cash 的赋值必须是 += / -= 形态（保证未来可机械收口到 CashService）。
6. 动态按名访问完备性（G6′）：GameState 的动态按名访问点（`state.get("X")` / `state.set("X",v)`
   / `_get_dict(state,&"X")` 等 8 种形态）的 `<X>` 必须是真实字段；
   且 core 内 `state.*_meta(` 调用点必须全部落在 6 个 meta 兜底助手内。
   ⇒ **本工程唯一「不响亮」的失败模式**：写路径对未知键静默成功（不报错、真字段未被写、
   状态悄悄错、测试仍绿）；meta 兜底键不进 `to_dict()` ⇒ 存档里看不到。
   ⇒ 硬门禁（基线 0 违规），详见 `docs/GUARD_G6PRIME_SPEC.md` 与 `tools/_g6prime.py`。

用法：
    python tools/check_core_architecture.py [godot_root]
退出码非 0 即为违规，CI 判定失败。
"""

import re
import sys
from pathlib import Path

# G6′ 的扫描与判定逻辑放在独立模块，本文件只做「并入第 6 个检查项」的接线。
# 独立成模块的理由：G6′ 有自己的口径常量与基线来源（字段基线文件），
# 与本文件的架构图口径互不相干；放一起会让两套口径的元数据互相污染。
sys.path.insert(0, str(Path(__file__).resolve().parent))
import _g6prime  # noqa: E402

ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
CORE = ROOT / "core" if (ROOT / "core").is_dir() else ROOT.parent / "godot_v2" / "core"

# 上限：当前最大是 market_sim.gd 4588 行。设为 5000 留出余量，
# 拆分后应逐步下调（每次拆分后调紧），禁止用「新增巨型文件」绕过。
MAX_FILE_LINES = 5000
# 单文件函数数上限：当前最大 market_sim.gd 145 个。禁止继续增长。
MAX_FILE_FUNCS = 160

# 不构成「core 模拟层依赖边」的类：数据加载器与纯数据容器是叶子依赖，
# 由它们反向持有 core 类名只属于类型注解或静态缓存，不是调用依赖。
NON_DEPENDENCY_CLASSES = {"DataLoader", "ThemeFactory", "ArtSheets"}

# 口径标识（单行紧凑串，仅用于与基线比对；口径描述写在本注释里，不写进元数据，
# 否则改一次描述文案就会误触发口径失配——与其他守卫的同一纪律）。
# edge_rule: class_name 成员访问图，宽松口径 X.member 皆算边，剥离注释与字符串字面量
# node_rule: 以 class_name 为图节点（非文件名），无 class_name 的文件不参与
# scope:     core/*.gd 顶层文件
GUARD_EDGE_RULE = "class-name-member-graph:loose:strip-comments+strings:exclude-non-dep"
GUARD_NODE_RULE = "class-name-as-node:not-filename:skip-no-class-name"
GUARD_SCOPE = "godot_v2/core/*.gd:top-level"

FUNC_RE = re.compile(r"^\s*(?:static\s+)?func\s+(\w+)")
# class_name 允许出现在 extends 之后（GDScript 规范），故用 MULTILINE 而非 ^ 锚定行首
CLASS_NAME_RE = re.compile(r"^\s*class_name\s+(\w+)", re.M)
# 依赖边口径：宽松 —— 「类名.成员」任何形式的成员访问都算一条边。
# 类型注解（DataLoader）不带点号，不会被误判为边。
# 基线值由本口径生成并写入 core/_arch/baseline_graph.json，口径必须与快照一致。
CALL_RE = re.compile(r"(?<![\w.])([A-Z]\w*)\.")
# 真正的属性写入：等号两侧都不是比较符。
ASSIGN_EQ_RE = re.compile(r"(?<![=!<>])=(?!=)")


def collect_core_files():
    if not CORE.is_dir():
        return []
    return sorted(p for p in CORE.glob("*.gd") if p.is_file())


def _strip_strings_and_comments(text):
    """去掉字符串字面量与注释，避免把文案里的类名/关键字当成代码。"""
    text = re.sub(r'"(?:[^"\\]|\\.)*"', '""', text)
    text = re.sub(r"'(?:[^'\\]|\\.)*'", "''", text)
    text = re.sub(r"^\s*#.*$", "", text, flags=re.M)
    return text


INIT_FUNCS = ("func create_new_game", "func from_dict")


def _is_init_line(path, lineno, line):
    """开局/读档初始化：新档设置初始现金、声望、负债等，不属于运行时写入。

    create_new_game 与 from_dict 是唯一允许直接赋值的两个函数体。
    """
    text = path.read_text(encoding="utf-8").split("\n")
    for j in range(max(0, lineno - 60), min(len(text), lineno + 1)):
        if any(k in text[j] for k in INIT_FUNCS):
            return True
    return False


def check_single_writer_split(files, writer_violations, ledger_violations):
    """声望与账桶的唯一写入口（拆成两组，便于分别计数）。"""
    for path in files:
        if path.name == "game_state.gd":
            continue  # GameState 自身就是写入口，允许
        text = path.read_text(encoding="utf-8")
        for i, line in enumerate(text.split("\n"), 1):
            code = _strip_strings_and_comments(line)
            # state.reputation = ... 但不能是 == / != / <= / >=
            m = re.search(r"\.reputation\s*([=!<>]*)", code)
            if (
                m
                and m.group(1) == "="
                and "add_reputation" not in code
                and not _is_init_line(path, i, line)
            ):
                writer_violations.append(
                    f"{path.relative_to(ROOT)}:{i} 直接写 state.reputation —— "
                    f"声望唯一写入口是 GameState.add_reputation()"
                )
            if re.search(r"\.month_ledger\s*\[", code) and "record_ledger" not in code:
                ledger_violations.append(
                    f"{path.relative_to(ROOT)}:{i} 直接下标写 month_ledger —— "
                    f"账桶唯一写入口是 GameState.record_ledger()"
                )


def check_single_writer(files, violations):
    """声望与账桶的唯一写入口。"""
    for path in files:
        if path.name == "game_state.gd":
            continue  # GameState 自身就是写入口，允许
        text = path.read_text(encoding="utf-8")
        for i, line in enumerate(text.split("\n"), 1):
            code = _strip_strings_and_comments(line)
            # state.reputation = ... 但不能是 == / != / <= / >=
            m = re.search(r"\.reputation\s*([=!<>]*)", code)
            if (
                m
                and m.group(1) == "="
                and "add_reputation" not in code
                and not _is_init_line(path, i, line)
            ):
                violations.append(
                    f"{path.relative_to(ROOT)}:{i} 直接写 state.reputation —— "
                    f"声望唯一写入口是 GameState.add_reputation()"
                )
            if re.search(r"\.month_ledger\s*\[", code) and "record_ledger" not in code:
                violations.append(
                    f"{path.relative_to(ROOT)}:{i} 直接下标写 month_ledger —— "
                    f"账桶唯一写入口是 GameState.record_ledger()"
                )


def check_cycles(files, violations):
    """core 内循环依赖检测（class_name 静态调用图）。

    只统计「类名.小写方法()」形式的真实静态调用；类型注解（DataLoader）
    与常量引用不构成依赖边。
    """
    classes = {}
    for path in files:
        text = path.read_text(encoding="utf-8")
        m = CLASS_NAME_RE.search(text)
        if not m:
            continue  # 无 class_name 的文件（如 operating_review.gd）不参与图节点
        name = m.group(1)
        if name in NON_DEPENDENCY_CLASSES:
            continue
        clean = _strip_strings_and_comments(text)
        refs = set()
        for cm in CALL_RE.finditer(clean):
            target = cm.group(1)
            if target != name:
                refs.add(target)
        classes[name] = refs
    seen = set()
    for a, refs in classes.items():
        for b in refs:
            if b in NON_DEPENDENCY_CLASSES:
                continue
            if a in classes.get(b, ()):
                key = tuple(sorted((a, b)))
                if key in seen:
                    continue
                seen.add(key)
                violations.append(
                    f"core 循环依赖：{a} <-> {b} —— 拆分前必须先断开"
                )


def collect_edges(files):
    """收集 class_name 成员访问图的全部有向边。

    边集棘轮是必需的：只棘轮二环数会漏检「新增单向依赖」——
    新模块单向引用 EstateSim 不构成二环（实测二环数不变），
    却是 R4 禁止的跨域新增依赖，必须单独盯边集。
    """
    classes = {}
    for path in files:
        text = path.read_text(encoding="utf-8")
        m = CLASS_NAME_RE.search(text)
        if not m:
            continue
        name = m.group(1)
        if name in NON_DEPENDENCY_CLASSES:
            continue
        clean = _strip_strings_and_comments(text)
        refs = {c.group(1) for c in CALL_RE.finditer(clean) if c.group(1) != name}
        classes[name] = refs
    names = set(classes)
    pairs = set()
    for a, refs in classes.items():
        for b in refs:
            if b in names:
                pairs.add(f"{a}->{b}")
    return sorted(pairs)


def collect_cash_writes(files):
    """统计全部现金写点（+= / -= 复合赋值 + 纯赋值）。

    这是 B4 现金收口的真实进度尺：目标 186 → 0。
    纯赋值（=）中合法的初始化已在 check_cash_shape 里豁免。
    """
    out = []
    for path in files:
        lines = path.read_text(encoding="utf-8").split("\n")
        for i, line in enumerate(lines, 1):
            code = _strip_strings_and_comments(line)
            m = re.search(r"\.cash\s*([+\-]?=)", code)
            if not m:
                continue
            op = m.group(1)
            if op in ("+=", "-="):
                out.append(f"{path.relative_to(ROOT)}:{i} 现金裸写待收口")
            elif not _is_init_line(path, i, line):
                out.append(f"{path.relative_to(ROOT)}:{i} 现金写入形态为 '{op}'")
            else:
                # 初始化纯赋值：合法，但需在 B4 改为 set_cash_initial
                out.append(f"{path.relative_to(ROOT)}:{i} 现金初始化赋值待改 set_cash_initial")
    return out


def check_file_size(files, violations):
    """巨型文件体量与函数数上限（拆分进度尺）。"""
    for path in files:
        text = path.read_text(encoding="utf-8")
        lines = text.split("\n")
        if len(lines) > MAX_FILE_LINES:
            violations.append(
                f"{path.relative_to(ROOT)} 共 {len(lines)} 行，超过上限 {MAX_FILE_LINES}"
            )
        funcs = sum(1 for ln in lines if FUNC_RE.match(ln))
        if funcs > MAX_FILE_FUNCS:
            violations.append(
                f"{path.relative_to(ROOT)} 有 {funcs} 个函数，超过上限 {MAX_FILE_FUNCS}"
            )


def check_cash_shape(files, violations):
    """现金写入必须是 += / -= 形态。

    只看「.cash」后紧跟赋值运算符的写法；比较表达式（>= <=）不算写入。
    """
    for path in files:
        text = path.read_text(encoding="utf-8")
        for i, line in enumerate(text.split("\n"), 1):
            code = _strip_strings_and_comments(line)
            m = re.search(r"\.cash\s*([+\-]?=)", code)
            if not m:
                continue
            op = m.group(1)
            if op in ("+=", "-="):
                continue
            if _is_init_line(path, i, line):
                continue  # 初始化赋值合法
            if True:
                violations.append(
                    f"{path.relative_to(ROOT)}:{i} 现金写入形态为 '{op}'，"
                    f"只允许 += / -=（否则无法机械收口到统一写入口）"
                )


def check_dynamic_access(godot_root: Path) -> list[str]:
    """G6′ 动态按名访问完备性（第 6 个检查项，硬门禁）。

    与其余 5 项不同，本项**不走棘轮**：
      - 基线违规数 = 0 ⇒ 硬门禁（team-lead 裁决的通用规则：策略由基线违规数决定，
        =0 ⇒ 硬门禁；>0 ⇒ 拒绝按硬门禁运行，必须配棘轮）。
      - 理由：其余 5 项守卫生效时都会**响亮报错**；只有 G6′ 面对的是
        「静默创建垃圾键 → 状态悄悄错 → 测试仍绿」⇒ 只能靠零容忍规则挡。

    口径自检：字段基线里的 `rules.dynamic_access_rule` 必须与实现常量逐字一致
    ⇒ 不一致即 exit 1（不静默重算基线）。

    ★ 字段基线的 `rules` 段现有 6 个键，**已无 `meta_bypass_rule`** —— 该口径已并入
      `dynamic_access_rule` 文本（`tools/gen_field_baseline.py` 是权威源）。
      实现侧 `check_rule_consistency` 也只比对 `dynamic_access_rule` 一个键，与之一致。
      注意：顶层 `guard_strategy.meta_bypass_expected_strategy` 是**另一个独立字段**，
      策略自检（V11）依赖它，**不要删**。
    """
    field_baseline = _g6prime.load_field_baseline(godot_root)
    rule_problems = _g6prime.check_rule_consistency(field_baseline)
    if rule_problems:
        return rule_problems

    # 扫描范围：core 全部 .gd（含子目录），**glob 扫盘**而非 git ls-files
    # —— 未跟踪文件同样必须被扫到，否则基线文件与守卫都还没入库时会整批漏检。
    core = godot_root / "core" if (godot_root / "core").is_dir() else CORE
    scan_files = []
    for p in sorted(core.rglob("*.gd")):
        rel_parts = p.relative_to(core).parts
        if rel_parts and rel_parts[0] == "_arch":
            continue
        if p.is_file():
            scan_files.append(p)

    # ★ 共享快照：两个扫描必须读**同一份**文件内容。
    # 若各自 read_text，两次之间有并发写入就会读到不同内容 ⇒ 假违规（实测 100/100）。
    snapshot = _g6prime._read_snapshot(scan_files)
    sites = _g6prime.scan_dynamic_access(scan_files, godot_root, snapshot)
    meta_sites = _g6prime.scan_meta_bypass(scan_files, godot_root, snapshot)
    violations = _g6prime.check_dynamic_access(sites, meta_sites, field_baseline)

    # 策略自检（V11）：自算基线违规数 ⇒ 决定策略 ⇒ 与基线声明的策略比对。
    strategy = field_baseline.get("guard_strategy", {})
    declared = str(strategy.get("meta_bypass_expected_strategy", "hard"))
    violations += _g6prime.check_strategy(len(violations), declared)

    return violations


def check_baseline_meta(base: dict) -> list[str]:
    """基线口径自检：元数据与实现常量不一致 ⇒ 报错退出（不得静默重算）。

    为什么必须：棘轮只罚【违规集】的新增，这是设计意图；
    而本函数防的是【测量方式】被换掉——若有人收窄了 collect_edges() 的匹配，
    那些「实际仍存在但不再被检出」的违规会被记成「已修复」而只进 improved、不 fail，
    ⇒ 真实回归被静默掩盖。口径变宽只会误报（安全但吵），口径变窄会漏报（危险）。
    """
    problems = []
    for key, expected in (
        ("edge_rule", GUARD_EDGE_RULE),
        ("node_rule", GUARD_NODE_RULE),
        ("scope", GUARD_SCOPE),
    ):
        actual = base.get(key)
        if actual != expected:
            problems.append(
                f"基线元数据 `{key}` 与守卫实现常量不一致：\n"
                f"    基线: {actual!r}\n"
                f"    实现: {expected!r}\n"
                f"    ⇒ 口径已漂移。禁止静默重算基线（否则新违规会被『合法化』）。\n"
                f"    如确为有意变更，请显式执行 --write-baseline 并在 review 中核对基线 diff。"
            )
    return problems


def main():
    import argparse
    import json

    global ROOT, CORE

    ap = argparse.ArgumentParser()
    ap.add_argument("godot_root", nargs="?", default=str(ROOT))
    ap.add_argument("--write-baseline", action="store_true")
    args = ap.parse_args()

    root = Path(args.godot_root).resolve()
    ROOT = root
    CORE = root / "core" if (root / "core").is_dir() else root.parent / "godot_v2" / "core"
    baseline_file = CORE / "_arch" / "baseline_graph.json"

    files = collect_core_files()
    if not files:
        print(f"[FAIL] 未找到 core 目录：{CORE}")
        return 1


    violations = {}
    for cat, fn in (
        ("cycle", check_cycles),
        ("size", check_file_size),
    ):
        items = []
        fn(files, items)
        violations[cat] = items
    # 账桶直写与声望直写共用 check_single_writer，需拆开统计
    writer_items = []
    ledger_items = []
    check_single_writer_split(files, writer_items, ledger_items)
    violations["writer"] = writer_items
    violations["ledger"] = ledger_items
    violations["edges"] = collect_edges(files)
    violations["cash"] = collect_cash_writes(files)
    violations["cash_compound"] = violations["cash"]

    if args.write_baseline:
        baseline_file.parent.mkdir(parents=True, exist_ok=True)
        total_lines = sum(len(p.read_text(encoding="utf-8").split("\n")) for p in files)
        # ★ 写盘前对每个类别排序：check_cycles 用 set 去重后直接 append，顺序随
        #   set 迭代序漂移 ⇒ 每次 --write-baseline 都可能把 59 条 cycle 整段重排，
        #   真实变化（新增边 / 违规数变化）被淹没在噪音 diff 里，棘轮的
        #   「review 中核对基线 diff」机制随之失效（实测：本轮真变化只有 3 行，
        #   却混进 20+ 行 cycle 重排）。
        #   判定侧用 sorted(set(items) - known)，与顺序无关 ⇒ 本排序只影响
        #   落盘稳定性，不改变任何判定结果。
        stable_violations = {k: sorted(v) for k, v in violations.items()}
        data = {
            "edge_rule": GUARD_EDGE_RULE,
            "node_rule": GUARD_NODE_RULE,
            "scope": GUARD_SCOPE,
            "counts": {k: len(v) for k, v in stable_violations.items()},
            "violations": stable_violations,
            "core_files": len(files),
            "core_lines": total_lines,
        }
        baseline_file.write_text(
            json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8"
        )
        print(
            f"[OK] 已写入架构基线：{baseline_file}  "
            f"环={data['counts']['cycle']} 裸写={data['counts']['cash']} "
            f"声望直写={data['counts']['writer']} 账桶直写={data['counts']['ledger']}"
        )
        return 0

    if not baseline_file.exists():
        print(
            "[FAIL] 缺少架构基线快照。请先运行：\n"
            "      python tools/check_core_architecture.py --write-baseline"
        )
        return 1

    base_raw = json.loads(baseline_file.read_text(encoding="utf-8"))
    meta_problems = check_baseline_meta(base_raw)
    if meta_problems:
        print("[FAIL] core 架构守卫：基线口径自检失败")
        for mp in meta_problems:
            print(f"  · {mp}")
        return 1
    base_v = base_raw.get("violations", {})
    failures = []
    improved = []
    for cat, items in violations.items():
        if cat == "edges":
            continue  # 边集单独棘轮，见下
        known = set(base_v.get(cat, []))
        base_count = len(base_v.get(cat, []))
        if len(items) > base_count:
            failures.append(
                f"[{cat}] 违规数从基线 {base_count} 增加到 {len(items)}（棘轮只允许下降）"
            )
        for n in sorted(set(items) - known):
            failures.append(f"[{cat}] 新增违规：{n}")
        for gone in sorted(known - set(items)):
            improved.append(f"[{cat}] 已修复：{gone}")

    # 边集棘轮：新增单向依赖不构成二环，却是 R4 禁止的跨域新增依赖。
    # 只棘轮二环数会漏检它，必须单独盯边集。
    base_edges = set(base_v.get("edges", []))
    cur_edges = set(violations.get("edges", []))
    for e in sorted(cur_edges - base_edges):
        failures.append(f"[edges] 新增依赖边：{e}（新增跨域依赖需在同一批次显式更新基线）")

    # ---- 第 6 个检查项：G6′ 动态按名访问完备性（硬门禁，不走棘轮）----
    # 单独判定、单独报错：它的失败语义是「静默写失败」，与架构图类违规不同源，
    # 混进 failures 会让「哪一类坏了」变得难读。
    g6_violations = check_dynamic_access(root)
    if g6_violations:
        print(f"[FAIL] core 架构守卫：G6′ 动态按名访问 {len(g6_violations)} 处违规（硬门禁）")
        for g in g6_violations:
            print(f"  · {g}")
        return 1

    if failures:
        print(f"[FAIL] core 架构守卫：{len(failures)} 处违规")
        for f in failures:
            print(f"  · {f}")
        return 1

    counts = {k: len(v) for k, v in violations.items() if k != "edges"}
    print(
        f"core 架构守卫通过（棘轮制）：{len(files)} 文件，"
        f"环={counts['cycle']} 边={len(cur_edges)} 裸写待收口={counts.get('cash_compound', 0)} "
        f"声望直写={counts['writer']} 账桶直写={counts['ledger']} 体量={counts['size']}；"
        f"无新增违规、无新增依赖边、计数未上升；G6′ 动态按名访问 0 违规（硬门禁）。"
    )
    if improved:
        print(f"  提示：{len(improved)} 项基线违规已修复，可收紧基线快照。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
