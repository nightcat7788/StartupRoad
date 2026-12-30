#!/usr/bin/env python3
"""core 预加载 / 类名唯一性 / 继承白名单守卫。

三条纪律，都属于「结构纪律」而非「玩法纪律」，故与数值漂移守卫互补：

**R1 — core 内 `preload` 计数单调不增**
    `preload()` 是**文件级依赖**，绕过了 `class_name` 静态调用图 ——
    依赖架构守卫（`check_core_architecture.py`）按 `class_name` 成员访问建图，
    `preload` **不出现在那张图里**（见 GUARD_ALGORITHM_SPEC §2.3）。
    ⇒ 预加载是依赖图的「影子通道」：core 里每多一个 `preload`，
      就多一条图上看不见的依赖边。
    ⇒ 基线 1 处（`core/v38_strategy_sim.gd:4`，用于 `operating_review.gd`），
      拆分批次的目标是把它降到 0。

**R2 — `class_name` 全局唯一**
    GDScript 的 `class_name` 是**全局注册**的：同名类会让引擎在加载期直接报
    「Class X hides a global script class」。这类问题在 `--import` 期暴露，
    但如果只影响某台机器或某个 Godot 版本，就会变成「我这儿好的」���幻觉。
    ⇒ 唯一性必须在**提交前**机器判定。

**R3 — core 内 `extends` 白名单**
    core 的行为模块只能是纯数据/纯逻辑容器：`RefCounted`（可 `static` 调用、
    无生命周期）或 `Node`（需要进场景树者）。
    允许 `extends Object` / `extends Scene` 之类会把生命周期语义带进 core，
    也会让静态调用图之外多出一条隐式依赖。
    ⇒ 白名单：`RefCounted` / `Node`。

**R4 — 全工程禁止设置 `Engine.print_error_messages`（硬门禁，不走棘轮）**
    `tools/ci_suite_verdict.py` 的崩溃类判定靠**输出里的 `ERROR:` / `SCRIPT ERROR`
    文本**（`ERROR_RE`）。任何脚本只要先执行 `Engine.print_error_messages = false`，
    引擎就不再打印这些行 ⇒ **崩溃类判定被整体绕过**。
    实测（Godot 4.3 headless）：子函数里的 Nil 成员访问（真运行时 `SCRIPT ERROR`）
    在开关关闭后**完全消失**，而调用方继续执行并打出
    `RESULTS: passed=1 failed=0` + `[SUITE_COMPLETE]` + `exit=0`
    ⇒ 判定器给出 `VERDICT=PASS`，**一个跑着运行时错误的套件被判全绿**。
    编译期 Parse Error 不受影响（引擎在脚本加载期就报错，开关来不及生效）。
    ⇒ 必须在**源码层**拦：改开关的代码根本不该进仓库。
    ★ 判据是**扫源码**，不是扫套件输出 —— 开关是在代码里设的，输出里不会出现
      `print_error_messages` 字样，故「输出含该字符串即判 FAIL」这类方案
      **抓不到真实绕过路径**（已实测验证）。

**口径元数据纪律**：基线快照记录 `edge_rule` / `node_rule` / `scope`；
守卫启动时断言其与实现常量一致，不一致 ⇒ **报错退出，不得静默重算基线**。

用法：
    python tools/check_preload_policy.py [godot_root]
    python tools/check_preload_policy.py [godot_root] --write-baseline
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
    "preload-policy/v1：core 内 preload( 计数单调不增（棘轮）；"
    "class_name 在全工程 .gd 文件间全局唯一；"
    "core 内 extends 仅允许 RefCounted / Node；"
    "全工程 .gd 禁止设置 Engine.print_error_messages（硬门禁）"
)

GUARD_SCOPE = "core/**/*.gd + 全工程 *.gd（R2/R4）"

GUARD_NODE_RULE = "class_name-global-uniqueness"

#: core 内允许的基类。
ALLOWED_EXTENDS = ("RefCounted", "Node")

#: 基线快照路径（相对 godot_root）。
BASELINE_REL = "core/_arch/baseline_preload.json"

#: R4 硬门禁：禁止出现的引擎错误打印开关（剥离注释与字符串后匹配）。
#: 匹配 `.print_error_messages` 赋值/读取两种形态——读取同样可疑
#: （`if Engine.print_error_messages: ...` 也能构造条件绕过）。
_PRINT_ERROR_RE = re.compile(r"\bprint_error_messages\b")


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


def collect_project_files(godot_root: Path) -> list[Path]:
    """收集全工程 .gd（class_name 唯一性是全局注册 ⇒ 必须全工程判）。

    排除以 `.` 开头的目录（Godot 导入缓存、`.godot/` 等）——它们不是源码。
    """
    out = []
    for p in sorted(godot_root.rglob("*.gd")):
        rel_parts = p.relative_to(godot_root).parts
        if any(part.startswith(".") for part in rel_parts):
            continue
        if p.is_file():
            out.append(p)
    return out


_PRELOAD_RE = re.compile(r"\bpreload\s*\(")
_CLASS_NAME_RE = re.compile(r"^\s*class_name\s+([A-Za-z_]\w*)", re.M)
_EXTENDS_RE = re.compile(r"^\s*extends\s+([A-Za-z_]\w*)", re.M)


def build_snapshot(core: Path, godot_root: Path) -> dict:
    """扫描生成预加载策略快照。"""
    core_files = collect_core_files(core)
    project_files = collect_project_files(godot_root)

    # --- R1: core 内 preload 清单 ---
    preloads: list[dict] = []
    for p in core_files:
        text = p.read_text(encoding="utf-8", errors="replace")
        raw_lines = text.split("\n")
        # 注释与字符串里的 preload( 不算真实预加载
        code = _strip_comments_and_strings(text)
        for i, line in enumerate(code.split("\n"), 1):
            if _PRELOAD_RE.search(line):
                preloads.append({
                    "file": p.relative_to(godot_root).as_posix(),
                    "line": i,
                    "text": raw_lines[i - 1].strip() if i - 1 < len(raw_lines) else line.strip(),
                })

    # --- R2: class_name 全局唯一 ---
    class_index: dict[str, list[str]] = {}
    for p in project_files:
        text = p.read_text(encoding="utf-8", errors="replace")
        m = _CLASS_NAME_RE.search(text)
        if m:
            class_index.setdefault(m.group(1), []).append(
                p.relative_to(godot_root).as_posix()
            )
    duplicates = {k: v for k, v in class_index.items() if len(v) > 1}

    # --- R3: core 内 extends 白名单 ---
    bad_extends: list[dict] = []
    extends_counts: dict[str, int] = {}
    for p in core_files:
        text = p.read_text(encoding="utf-8", errors="replace")
        m = _EXTENDS_RE.search(text)
        if not m:
            continue
        base = m.group(1)
        extends_counts[base] = extends_counts.get(base, 0) + 1
        if base not in ALLOWED_EXTENDS:
            bad_extends.append({
                "file": p.relative_to(godot_root).as_posix(),
                "extends": base,
            })

    # --- R4: 全工程禁止设置 Engine.print_error_messages ---
    # 必须扫**全工程**（含 tests/ 与 ui/）：套件在 tests/ 下，最危险的绕过点正在那里。
    # 剥离注释与字符串后匹配，故文档里提到该开关不会误报。
    error_print_switches: list[dict] = []
    for p in project_files:
        text = p.read_text(encoding="utf-8", errors="replace")
        code = _strip_comments_and_strings(text)
        for i, line in enumerate(code.split("\n"), 1):
            if _PRINT_ERROR_RE.search(line):
                error_print_switches.append({
                    "file": p.relative_to(godot_root).as_posix(),
                    "line": i,
                })

    return {
        "edge_rule": GUARD_EDGE_RULE,
        "node_rule": GUARD_NODE_RULE,
        "scope": GUARD_SCOPE,
        "allowed_extends": list(ALLOWED_EXTENDS),
        "counts": {
            "preloads": len(preloads),
            "class_names": len(class_index),
            "duplicate_class_names": len(duplicates),
            "core_files": len(core_files),
            "project_files": len(project_files),
            "error_print_switches": len(error_print_switches),
        },
        "preloads": preloads,
        "duplicate_class_names": duplicates,
        "extends_counts": extends_counts,
        "bad_extends": bad_extends,
        "error_print_switches": error_print_switches,
    }


def _strip_comments_and_strings(text: str) -> str:
    """剥离字符串与行注释，避免把文案里的 preload( 当成真实预加载。

    与数值漂移守卫同款单趟状态机（先处理字符串再处理注释，
    两个方向都不会误伤）。
    """
    out: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch == "#":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch in "\"'":
            quote = ch
            triple = text[i:i + 3] == quote * 3
            if triple:
                i += 3
                while i < n and text[i:i + 3] != quote * 3:
                    if text[i] == "\\":
                        i += 1
                    i += 1
                i = min(n, i + 3)
            else:
                i += 1
                while i < n and text[i] != quote:
                    if text[i] == "\\":
                        i += 1
                    i += 1
                i = min(n, i + 1)
            out.append('""')
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def check_baseline_meta(base: dict) -> list[str]:
    """基线口径自检。"""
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
                f"    ⇒ 口径已漂移。禁止静默重算基线。\n"
                f"      请人工确认口径变更后，用 --write-baseline 显式更新快照。"
            )
    if list(base.get("allowed_extends", [])) != list(ALLOWED_EXTENDS):
        problems.append(
            f"基线 `allowed_extends` {base.get('allowed_extends')} "
            f"与实现白名单 {list(ALLOWED_EXTENDS)} 不一致"
        )
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description="core 预加载/类名唯一性/继承白名单守卫（棘轮制）")
    ap.add_argument("godot_root", nargs="?", default=None)
    ap.add_argument("--write-baseline", action="store_true",
                    help="显式重写基线快照")
    args = ap.parse_args()

    godot_root = resolve_godot_root(args.godot_root)
    core = godot_root / "core"
    if not core.is_dir():
        print(f"[FAIL] 未找到 core 目录：{core}")
        return 2

    baseline_file = godot_root / BASELINE_REL
    cur = build_snapshot(core, godot_root)

    if args.write_baseline:
        baseline_file.parent.mkdir(parents=True, exist_ok=True)
        baseline_file.write_text(
            json.dumps(cur, ensure_ascii=False, indent=2), encoding="utf-8"
        )
        print(
            f"[OK] 已写入预加载策略基线：{baseline_file}  "
            f"preload={cur['counts']['preloads']}  "
            f"class_name={cur['counts']['class_names']}  "
            f"重复 class_name={cur['counts']['duplicate_class_names']}"
        )
        return 0

    if not baseline_file.exists():
        print(
            "[FAIL] 缺少预加载策略基线快照。请先运行：\n"
            f"      python tools/check_preload_policy.py {godot_root} --write-baseline"
        )
        return 2

    try:
        base = json.loads(baseline_file.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        print(f"[FAIL] 基线快照无法解析：{exc}")
        return 2

    meta_problems = check_baseline_meta(base)
    if meta_problems:
        print("[FAIL] 预加载策略守卫：基线口径自检失败")
        for p in meta_problems:
            print(f"  · {p}")
        return 2

    failures: list[str] = []
    improved: list[str] = []

    # --- R1: preload 计数棘轮 ---
    base_preloads = int(base.get("counts", {}).get("preloads", 0))
    cur_preloads = int(cur["counts"]["preloads"])
    if cur_preloads > base_preloads:
        failures.append(
            f"core 内 preload 计数从基线 {base_preloads} 增加到 {cur_preloads}"
            f"（棘轮只允许下降；preload 是依赖图上看不见的影子依赖通道）"
        )
    elif cur_preloads < base_preloads:
        improved.append(f"core 内 preload 计数从基线 {base_preloads} 降到 {cur_preloads}")

    # --- R2: class_name 全局唯一 ---
    if cur["duplicate_class_names"]:
        for name, files in sorted(cur["duplicate_class_names"].items()):
            failures.append(
                f"class_name `{name}` 在多个文件重复声明：{files}"
                f" —— GDScript 的 class_name 是全局注册的，重名会让引擎加载期直接报错"
            )

    # --- R3: extends 白名单 ---
    for bad in cur["bad_extends"]:
        failures.append(
            f"{bad['file']}: core 内 `extends {bad['extends']}` 不在白名单 "
            f"{list(ALLOWED_EXTENDS)} 内"
        )

    # --- R4: 全工程禁止设置/读取 Engine.print_error_messages（硬门禁，不走棘轮）---
    # 单独判定、单独报错：它的失败语义是「崩溃类判定可被绕过」，与结构类违规不同源。
    # 硬门禁 ⇒ 不进基线、不走棘轮，命中即红（判据是扫源码，不是扫套件输出）。
    switch_hits = cur.get("error_print_switches", [])
    if switch_hits:
        print(
            f"[FAIL] 预加载策略守卫：{len(switch_hits)} 处设置/读取 "
            f"Engine.print_error_messages（硬门禁）"
        )
        for hit in switch_hits:
            print(f"  · {hit['file']}:{hit['line']}")
        print(
            "  ⇒ 关闭引擎错误打印会让 ci_suite_verdict.py 的 ERROR_RE 整体失效：\n"
            "     实测子函数内的运行时 SCRIPT ERROR 被完全吞掉，而套件仍打出\n"
            "     passed=N failed=0 + [SUITE_COMPLETE] + exit=0 ⇒ 判 PASS（假绿）。\n"
            "     若确需静默某个引擎报错，请改判定口径，不要放宽 ERROR_RE 或关打印。"
        )
        return 1

    if failures:
        print(f"[FAIL] 预加载策略守卫：{len(failures)} 处违规")
        for f in failures:
            print(f"  · {f}")
        print(f"  基线快照：{baseline_file}")
        return 1

    ext_summary = "、".join(
        f"{k}={v}" for k, v in sorted(cur["extends_counts"].items())
    )
    print(
        f"预加载策略守卫通过（棘轮制）：core {cur['counts']['core_files']} 文件，"
        f"preload={cur_preloads}（基线 {base_preloads}），"
        f"全工程 class_name={cur['counts']['class_names']} 个全部唯一，"
        f"core 继承分布 {ext_summary}；"
        f"R4 错误打印开关 0 处命中（硬门禁）。"
    )
    for imp in improved:
        print(f"  提示：{imp}，可收紧基线快照。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
