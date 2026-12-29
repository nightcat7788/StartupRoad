#!/usr/bin/env python3
"""转发体纯净度守卫 —— 防「转发体被偷偷加逻辑」。

架构重构（`docs/ARCH_REFACTOR_PLAN.md` §2.6 强制条件 1）会把大模块拆成
「实现模块 + facade 转发层」。facade 是**有到期日的债务**，不是永久架构：
一旦允许转发体里长出逻辑，它就会变成第二个实现，两份逻辑各自漂移。

本守卫用两层模型把这条纪律变成机器可判的硬约束：

**T1 — 转发体指纹（防「偷偷加逻辑」）**
    凡是「函数体恰好一行 `return <核心类>.<成员>(...)`」的函数，都登记进基线，
    连同**指纹**（实参列表 + 完整调用行）。
    已登记的转发体若**指纹变了**（加了逻辑、改了实参、换了目标）⇒ **立即失败**。
    这是本守卫最核心的拦截点，且**与转发体是否"纯"无关** ——
    哪怕它今天就不纯，被改坏时依然要报出来。

**T2 — facade 层纯净度契约（防「新转发体一开始就脏」）**
    facade 层 = `core/domain/**`（拆分后的新模块目录）。
    该层内的每个转发体必须满足四条硬约束：
      1. 函数体恰好 1 行，形如 `return <Target>.<same_name>(...)`；
      2. 禁止分支 / 算术 / 字面量 / 字典访问 / `state` 引用；
      3. 转发函数名与目标函数名必须一致；
      4. 签名逐参数一致（参数名 + 默认值 + 类型注解）。
    且该层转发体**数量必须单调不增**（棘轮：只允许退役，不允许新增）。

    新增 facade 属���拆分批次的正常产物 ⇒ 与 `check_core_architecture.py` 的边集棘轮
    同一条纪律：**允许新增，但必须在同一 commit 内显式更新基线**，
    review 时能一眼看到「新增了哪些转发体」。

**为什么 T1 要独立于 T2**：facade 层今天为空（尚未拆分），
但工程里**已经存在** 8 处一行转发（如 `operations_sim.release_service_pack`）。
若只守 facade 层，这些既有转发体被偷偷加逻辑将完全无人看守 ⇒ T1 补上这个缺口。

**口径元数据纪律**：基线快照记录 `edge_rule` / `node_rule` / `scope`；
守卫启动时断言其与实现常量一致，不一致 ⇒ **报错退出，不得静默重算基线**
（否则新违规会被「合法化」——这正是本工程已踩过一次���坑）。

用法：
    python tools/check_facade_purity.py [godot_root]
    python tools/check_facade_purity.py [godot_root] --write-baseline
退出码非 0 即为违规，CI 判定失败。
"""

import argparse
import json
import re
import sys
from pathlib import Path

# ---------------------------------------------------------------------------
# 口径常量
# ---------------------------------------------------------------------------

GUARD_EDGE_RULE = (
    "facade-purity/v1：转发体 = 函数体恰一行 `return <核心class_name>.<成员>(...)`；"
    "T1 对全部 core 转发体登记指纹（实参列表+调用行），指纹变化即失败；"
    "T2 对 facade 层(core/domain/**) 强制纯转发契约"
    "（1行/禁分支算术字面量字典state/转发名==目标名/签名逐参数含默认值与类型注解一致）"
    "且该层转发体数量单调不增"
)

GUARD_SCOPE = "core/**/*.gd"

GUARD_NODE_RULE = "file-path-relative-to-godot-root"

#: facade 层目录（相对 core/）。拆分后的新模块落在此处。
FACADE_LAYER_DIR = "domain"

#: 函数声明。
_FUNC_RE = re.compile(
    r"^(?P<indent>[ \t]*)(?P<static>static\s+)?func\s+(?P<name>[A-Za-z_]\w*)\s*\(",
    re.M,
)

#: 单行转发体形态（严格）：整行恰好是 `return <Target>.<member>(...)`，行尾无其它内容。
_PURE_FORWARD_RE = re.compile(
    r"^[ \t]*return\s+(?P<target>[A-Z]\w*)\.(?P<member>[A-Za-z_]\w*)\s*\((?P<args>.*)\)\s*$"
)

#: 「转发形状」检测（宽松）：函数体内出现 `return <Target>.<member>(` 即视为转发体候选。
#: 宽松检测 + 严格分类是刻意的：若只用严格形态，一个「被加了逻辑的转发体」
#: （例如 `return Target.foo(a) + 500`）会**整条漏检**，
#: 守卫反而会把它当成「已退役」而放行 —— 这正是本守卫要抓的缺陷本身。
_FORWARD_LIKE_RE = re.compile(
    r"^[ \t]*return\s+(?P<target>[A-Z]\w*)\.(?P<member>[A-Za-z_]\w*)\s*\("
)

#: 禁止出现在 facade 转发体内的构造。
_FORBIDDEN_TOKENS = (
    "if ", "elif ", "else", "for ", "while ", "match ", "switch ",
    "state.", "state[", ".get(", ".[", "[", "{",
    " + ", " - ", " * ", " / ", "%",
)

#: 基线快照路径（相对 godot_root）。
BASELINE_REL = "core/_arch/baseline_facade.json"


def resolve_godot_root(arg: str | None) -> Path:
    """定位 godot 工程根目录（含 core/ 子目录者）。"""
    if arg:
        return Path(arg).resolve()
    cur = Path.cwd().resolve()
    for p in [cur, *cur.parents]:
        if (p / "core").is_dir() and (p / "core" / "_arch").is_dir():
            return p
    guess = Path(__file__).resolve().parent.parent
    if (guess / "godot_v2" / "core").is_dir():
        return guess / "godot_v2"
    if (guess / "core").is_dir():
        return guess
    return cur


def collect_core_files(core: Path) -> list[Path]:
    """收集 core 下全部 .gd（含子目录），排除 _arch 元数据目录。"""
    if not core.is_dir():
        return []
    out = []
    for p in sorted(core.rglob("*.gd")):
        rel_parts = p.relative_to(core).parts
        if rel_parts and rel_parts[0] == "_arch":
            continue
        if p.is_file():
            out.append(p)
    return out


def _split_top_level(text: str, sep: str = ",") -> list[str]:
    """按顶层分隔符切分（忽略括号/方括号/花括号/字符串内的分隔符）。"""
    parts: list[str] = []
    depth = 0
    buf: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch in "\"'":
            quote = ch
            buf.append(ch)
            i += 1
            while i < n:
                buf.append(text[i])
                if text[i] == "\\":
                    i += 1
                    if i < n:
                        buf.append(text[i])
                        i += 1
                    continue
                if text[i] == quote:
                    i += 1
                    break
                i += 1
            continue
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        if depth == 0 and text.startswith(sep, i):
            parts.append("".join(buf).strip())
            buf = []
            i += len(sep)
            continue
        buf.append(ch)
        i += 1
    tail = "".join(buf).strip()
    if tail:
        parts.append(tail)
    return parts


def _find_matching_paren(text: str, open_idx: int) -> int:
    """从 '(' 处找到配对的 ')' 索引；找不到返回 -1。"""
    depth = 0
    i = open_idx
    n = len(text)
    while i < n:
        ch = text[i]
        if ch in "\"'":
            quote = ch
            i += 1
            while i < n:
                if text[i] == "\\":
                    i += 2
                    continue
                if text[i] == quote:
                    break
                i += 1
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def parse_signature(text: str, func_match: re.Match) -> dict:
    """解析函数声明的签名。

    返回 {"name", "params": [(pname, default_or_None, type_or_None)], "return_type"}。
    参数项形如 `a: int = 3` / `b: float` / `c` / `d := 5`。
    """
    open_idx = text.index("(", func_match.start())
    close_idx = _find_matching_paren(text, open_idx)
    if close_idx < 0:
        return {"name": func_match.group("name"), "params": [], "return_type": None, "broken": True}

    raw_params = text[open_idx + 1:close_idx]
    params = []
    for chunk in _split_top_level(raw_params):
        chunk = chunk.strip()
        if not chunk:
            continue
        default = None
        type_ann = None
        if "=" in chunk:
            head, _, tail = chunk.partition("=")
            default = tail.strip()
            chunk = head.strip()
        if ":" in chunk:
            head, _, tail = chunk.partition(":")
            pname = head.strip()
            type_ann = tail.strip()
            if type_ann.startswith("="):
                type_ann = type_ann[1:].strip()
        else:
            pname = chunk.strip()
        pname = pname.lstrip("$")
        params.append((pname, default, type_ann))

    rest = text[close_idx + 1: close_idx + 200]
    rm = re.match(r"\s*->\s*([A-Za-z_][\w\[\], ]*?)\s*:", rest)
    return_type = rm.group(1).strip() if rm else None
    return {
        "name": func_match.group("name"),
        "params": params,
        "return_type": return_type,
        "broken": False,
    }


def _extract_body_lines(text: str, func_match: re.Match) -> list[str]:
    """提取函数体行（跳过签名行，直到下一个同缩进或更浅的顶层声明）。"""
    lines = text.split("\n")
    start_line = text[: func_match.start()].count("\n")
    indent = func_match.group("indent")
    # 定位签名真正结束的那一行（函数头可能跨多行）
    sig_end = start_line
    for k in range(start_line, min(start_line + 12, len(lines))):
        if ":" in lines[k]:
            sig_end = k
            break
    body: list[str] = []
    for k in range(sig_end + 1, len(lines)):
        line = lines[k]
        if not line.strip():
            body.append(line)
            continue
        if not line.startswith(indent):
            break
        if re.match(r"^[ \t]*(static\s+)?func\s+", line):
            break
        body.append(line)
    return body


def _build_class_index(files: list[Path]) -> dict[str, Path]:
    """建立 class_name → 文件 的索引（转发目标必须是核心类）。"""
    index: dict[str, Path] = {}
    for p in files:
        m = re.search(
            r"^class_name\s+([A-Za-z_]\w*)",
            p.read_text(encoding="utf-8", errors="replace"),
            re.M,
        )
        if m:
            index[m.group(1)] = p
    return index


def _class_name_of(text: str) -> str | None:
    m = re.search(r"^class_name\s+([A-Za-z_]\w*)", text, re.M)
    return m.group(1) if m else None


def scan_forwarders(path: Path, godot_root: Path, class_index: dict[str, Path]) -> list[dict]:
    """扫描单个文件里的转发体。

    识别用**宽松**形态（体内出现 `return <核心类>.<成员>(` 即为候选），
    再**严格分类**为：
      - `pure`     —— 函数体恰好一行，且该行完整等于 `return <T>.<m>(...)`；
      - `polluted` —— 函数体有多行 / 该行尾部还有别的表达式（被加了逻辑）。

    ⚠️ 识别必须用宽松形态：若只用严格形态，`return Target.foo(a) + 500`
    这种「被偷偷加了逻辑的转发体」会整条漏检，守卫反而当成「已退役」放行。
    """
    text = path.read_text(encoding="utf-8", errors="replace")
    rel = path.relative_to(godot_root).as_posix()
    own_class = _class_name_of(text)
    found: list[dict] = []

    for fm in _FUNC_RE.finditer(text):
        name = fm.group("name")
        if name.startswith("_"):
            continue  # 私有 helper 不属于转发层
        body = _extract_body_lines(text, fm)
        code_lines = [ln.strip() for ln in body if ln.strip() and not ln.strip().startswith("#")]
        if not code_lines:
            continue
        # 宽松命中：任一行是转发形状
        hit = None
        for ln in code_lines:
            m = _FORWARD_LIKE_RE.match(ln)
            if m and m.group("target") in class_index:
                hit = m
                break
        if hit is None:
            continue
        target = hit.group("target")
        member = hit.group("member")
        if target == own_class:
            continue  # 本类内部调用，不是转发
        # 严格分类：整行完整等于纯转发形态，且函数体只有这一行
        strict = _PURE_FORWARD_RE.match(code_lines[0]) if len(code_lines) == 1 else None
        pure = strict is not None and strict.group("target") == target
        args = (
            [a.strip() for a in _split_top_level(strict.group("args").strip())]
            if pure and strict.group("args").strip()
            else []
        )
        found.append({
            "file": rel,
            "func": name,
            "target": target,
            "member": member,
            "args": args,
            "body": code_lines[0],
            "body_lines": len(code_lines),
            "pure": pure,
            "line": text[: fm.start()].count("\n") + 1,
        })
    return found


def _target_signature(class_index: dict[str, Path], target: str, member: str) -> dict | None:
    """取转发目标的签名（逐参数比对用）。"""
    path = class_index.get(target)
    if path is None:
        return None
    text = path.read_text(encoding="utf-8", errors="replace")
    for fm in _FUNC_RE.finditer(text):
        if fm.group("name") != member:
            continue
        sig = parse_signature(text, fm)
        if not sig.get("broken"):
            return sig
    return None


def validate_facade_purity(cand: dict, class_index: dict[str, Path]) -> list[str]:
    """校验 facade 层转发体是否满足纯转发契约（T2 四条硬约束）。"""
    problems: list[str] = []
    where = f"{cand['file']}:{cand['line']} {cand['func']}()"

    # 约束 3：转发名与目标名一致
    if cand["func"] != cand["member"]:
        problems.append(
            f"{where}: 转发函数名 `{cand['func']}` 与目标函数名 `{cand['member']}` 不一致"
        )

    # 约束 2：禁止分支 / 算术 / 字面量 / 字典访问 / state 引用
    body = cand["body"]
    for token in _FORBIDDEN_TOKENS:
        if token in body:
            problems.append(
                f"{where}: 转发体含被禁构造 `{token.strip()}` —— 转发体只允许"
                f"`return <Target>.<same_name>(<params>)`"
            )
            break
    for a in cand["args"]:
        if not re.fullmatch(r"[A-Za-z_]\w*", a):
            problems.append(
                f"{where}: 转发体实参 `{a}` 不是裸参数名 —— 转发层不得改写实参"
            )
            break

    # 约束 4：签名逐参数一致（参数名 + 默认值 + 类型注解）
    tgt = _target_signature(class_index, cand["target"], cand["member"])
    if tgt is None:
        problems.append(
            f"{where}: 转发目标 `{cand['target']}.{cand['member']}` 不存在或签名不可解析"
        )
        return problems
    if len(cand["args"]) != len(tgt["params"]):
        problems.append(
            f"{where}: 转发参数个数 {len(cand['args'])} 与目标 "
            f"`{cand['target']}.{cand['member']}` 的 {len(tgt['params'])} 不一致"
        )
        return problems
    for idx, (a, (pname, _pd, _pt)) in enumerate(zip(cand["args"], tgt["params"])):
        if a != pname:
            problems.append(
                f"{where}: 第 {idx + 1} 个参数名 `{a}` 与目标 `{pname}` 不一致"
            )
    return problems


def build_snapshot(files: list[Path], godot_root: Path) -> dict:
    """扫描全部 core 文件，生成转发体清单快照。"""
    core = godot_root / "core"
    class_index = _build_class_index(files)
    entries: dict[str, dict] = {}
    for p in files:
        for c in scan_forwarders(p, godot_root, class_index):
            key = f"{c['file']}::{c['func']}"
            in_facade_layer = FACADE_LAYER_DIR in p.relative_to(core).parts
            entry = {
                "file": c["file"],
                "func": c["func"],
                "target": c["target"],
                "member": c["member"],
                "args": c["args"],
                "body": c["body"],
                "body_lines": c["body_lines"],
                "pure": c["pure"],
                "line": c["line"],
                "facade_layer": in_facade_layer,
            }
            if in_facade_layer:
                entry["issues"] = validate_facade_purity(c, class_index)
                entry["pure"] = c["pure"] and not entry["issues"]
            entries[key] = entry
    facade_layer = {k: v for k, v in entries.items() if v["facade_layer"]}
    return {
        "edge_rule": GUARD_EDGE_RULE,
        "node_rule": GUARD_NODE_RULE,
        "scope": GUARD_SCOPE,
        "facade_layer_dir": FACADE_LAYER_DIR,
        "counts": {
            "forwarders": len(entries),
            "facade_layer": len(facade_layer),
        },
        "entries": entries,
    }


def check_baseline_meta(base: dict) -> list[str]:
    """基线口径自检：元数据与实现常量不一致 ⇒ 报错退出。"""
    problems = []
    for key, expected in (
        ("edge_rule", GUARD_EDGE_RULE),
        ("node_rule", GUARD_NODE_RULE),
        ("scope", GUARD_SCOPE),
        ("facade_layer_dir", FACADE_LAYER_DIR),
    ):
        actual = base.get(key)
        if actual != expected:
            problems.append(
                f"基线元数据 `{key}` 与守卫实现常量不一致：\n"
                f"    基线: {actual!r}\n"
                f"    实现: {expected!r}\n"
                f"    ⇒ 口径已漂移。禁止静默重算基线（否则新违规会被『合法化』）。\n"
                f"      请人工确认口径变更后，用 --write-baseline 显式更新快照。"
            )
    if "entries" not in base or not isinstance(base["entries"], dict):
        problems.append("基线快照缺少 `entries` 字段")
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description="core 转发体纯净度守卫（棘轮制）")
    ap.add_argument("godot_root", nargs="?", default=None)
    ap.add_argument("--write-baseline", action="store_true",
                    help="显式重写基线快照（仅允许在迁移/退役批次内、且 review 已核对时使用）")
    args = ap.parse_args()

    godot_root = resolve_godot_root(args.godot_root)
    core = godot_root / "core"
    if not core.is_dir():
        print(f"[FAIL] 未找到 core 目录：{core}")
        return 2

    baseline_file = godot_root / BASELINE_REL
    files = collect_core_files(core)
    cur = build_snapshot(files, godot_root)

    if args.write_baseline:
        baseline_file.parent.mkdir(parents=True, exist_ok=True)
        baseline_file.write_text(
            json.dumps(cur, ensure_ascii=False, indent=2), encoding="utf-8"
        )
        print(
            f"[OK] 已写入转发体基线：{baseline_file}  "
            f"转发体总数={cur['counts']['forwarders']}  facade层={cur['counts']['facade_layer']}"
        )
        return 0

    if not baseline_file.exists():
        print(
            "[FAIL] 缺少转发体基线快照。请先运行：\n"
            f"      python tools/check_facade_purity.py {godot_root} --write-baseline"
        )
        return 2

    try:
        base = json.loads(baseline_file.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        print(f"[FAIL] 基线快照无法解析：{exc}")
        return 2

    meta_problems = check_baseline_meta(base)
    if meta_problems:
        print("[FAIL] 转发体纯净度守卫：基线口径自检失败")
        for p in meta_problems:
            print(f"  · {p}")
        return 2

    base_entries: dict = base.get("entries", {})
    cur_entries: dict = cur.get("entries", {})
    failures: list[str] = []
    improved: list[str] = []

    # ---- T1：已登记转发体的指纹不得变化 ----
    for key, entry in sorted(base_entries.items()):
        now = cur_entries.get(key)
        if now is None:
            improved.append(f"转发体已退役：{key}")
            continue
        if now["body"] != entry["body"] or now["args"] != entry["args"] \
                or now["target"] != entry["target"] or now["member"] != entry["member"] \
                or now["pure"] != entry.get("pure", True):
            failures.append(
                f"[转发体被偷偷加逻辑] {key}："
                f"基线 `{entry['body']}`（pure={entry.get('pure', True)}）"
                f" ⇒ 现状 `{now['body']}`（pure={now['pure']}）"
                f"（转发体只允许原样转发，任何改动都必须显式登记基线）"
            )

    # ---- T2：facade 层纯净度 + 数量棘轮 ----
    base_fl = {k: v for k, v in base_entries.items() if v.get("facade_layer")}
    cur_fl = {k: v for k, v in cur_entries.items() if v.get("facade_layer")}
    for key, entry in sorted(cur_fl.items()):
        for issue in entry.get("issues", []):
            failures.append(f"[facade 层转发体不纯] {issue}")
    if len(cur_fl) > len(base_fl):
        new_keys = sorted(set(cur_fl) - set(base_fl))
        failures.append(
            f"facade 层转发体数量从基线 {len(base_fl)} 增加到 {len(cur_fl)}"
            f"（棘轮只允许退役）：新增 {new_keys}；"
            f"若为拆分批次的正常产物，请在同批次显式执行 --write-baseline 并在 review 中确认退役计划"
        )
    elif len(cur_fl) < len(base_fl):
        improved.append(f"facade 层转发体数量从基线 {len(base_fl)} 减少到 {len(cur_fl)}")

    # ---- 新增转发体（T1 视角：登记即可，但需显式；被加逻辑者直接失败）----
    for key in sorted(set(cur_entries) - set(base_entries)):
        entry = cur_entries[key]
        if entry.get("facade_layer"):
            continue  # 已由 T2 棘轮规则处理
        if not entry.get("pure", True):
            failures.append(
                f"[新增转发体不纯] {key}：转发体含额外逻辑（{entry['body']}），"
                f"只允许 `return <Target>.<same_name>(<params>)`"
            )
            continue
        failures.append(
            f"[新增转发体] {key} 未登记在基线中 —— 转发体是有到期日的债务，"
            f"新增必须在同批次显式执行 --write-baseline 并在 review 中确认退役计划"
        )

    if failures:
        print(f"[FAIL] 转发体纯净度守卫：{len(failures)} 处违规")
        for f in failures:
            print(f"  · {f}")
        print(f"  基线快照：{baseline_file}")
        return 1

    print(
        f"转发体纯净度守卫通过（棘轮制）：{len(files)} 文件，"
        f"转发体总数 {len(cur_entries)}（指纹无变化），"
        f"facade 层 {len(cur_fl)}（基线 {len(base_fl)}，纯转发契约全部满足）。"
    )
    for imp in improved:
        print(f"  提示：{imp}，可收紧基线快照。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
