#!/usr/bin/env python3
"""数字字面量漂移守卫 —— 「禁止改玩家可见数值」的机器化落实。

本脚本是本次架构重构**唯一**能防住「顺手把 0.06 改成 0.08」的护栏。
其他守卫（依赖图 / 写入纪律 / 转发体纯净度）全都抓不到这类改动：
字面量既不是依赖边，也不是写入形态，改它不会触发任何既有检查。

口径（与 `docs/GUARD_ALGORITHM_SPEC.md` §2.3 同源，**不得静默漂移**）：

1. **扫描范围**：`core/**/*.gd`（含子目录）。core 是玩家可见数值的唯一产地；
   `ui/` 与 `tests/` 的数字不构成玩家承诺，不纳入（避免把测试夹具当成玩法数值）。
2. **剥离顺序**：先剥字符串字面量、再剥行注释，二者**必须**由同一个状态机完成。
   分两次正则替换会踩两个坑：
     - 先剥注释：`"# not a comment"` 里的 `#` 会被当成注释起点 ⇒ 截断字符串；
     - 先剥字符串：`# 他说 "hi"` 里的 `"` 会开启一个伪字符串 ⇒ 吞掉后续真代码。
   ⇒ 本脚本用**单趟状态机**（`_strip_code`）同时处理，天然规避上述两类误伤。
3. **字面量提取**：只认「独立数字 token」。
   - `v38_strategy_sim` 里的 `38` 是标识符的一部分，**不算**数值参数；
   - `1.5e-3` / `0x1F` / `0b1010` / `1_000_000` 各自算一个 token；
   - 提取用 lookaround 前后哨兵，不依赖分词器。
4. **比对粒度**：**逐文件**的字面量**多重集**（排序后的列表，保留重复项）。
   刻意**不**用全文哈希 —— 任何格式化/重排/换行都会让哈希变化，产生与质量无关的假红。

   ⚠️ **为什么是多重集而不是去重集合**：去重集合会漏掉本守卫最该抓的那一类漂移。
   实测：`market_sim.gd` 里 `0.06` 出现 12 次、`0.08` 已出现 5 次，
   此时把其中一处 `0.06` 改成 `0.08` ⇒ **集合完全不变 ⇒ 漏报**。
   而这恰恰是「顺手把 0.06 改成 0.08」的标准形态。
   ⇒ 用多重集后，同一文件内任一数字的出现次数变化都会被抓到，且
     **格式化/重排只改顺序不改次数 ⇒ 排序后逐值比对，零假红**。

**允许的差异只有两类**（§2.7 表）：
- 新增文件（拆分批次会新建 `core/domain/**`）；
- 被删除文件（拆分批次会删除旧文件）。
⇒ **既有文件内任何字面量增删 = 失败**。

新增转发体/新文件在迁移批次里是常态，因此本守卫提供 `--write-baseline`
用于**在同一批次内显式更新快照**（与 `check_core_architecture.py` 的边集棘轮同一条纪律：
允许新增，但必须显式登记，review 时能一眼看到基线 diff）。

用法：
    python tools/check_numeric_drift.py [godot_root]
    python tools/check_numeric_drift.py [godot_root] --write-baseline
退出码非 0 即为违规，CI 判定失败。
"""

import argparse
import json
import re
import sys
from collections import Counter
from pathlib import Path

# ---------------------------------------------------------------------------
# 口径常量（改动这里必须同步改基线快照里的同名元数据，否则守卫报错退出）
# ---------------------------------------------------------------------------

#: 与基线快照 `edge_rule` 字段比对；不一致 ⇒ 报错退出，不得静默重算基线。
GUARD_EDGE_RULE = (
    "numeric-literal-multiset/v1：单趟状态机剥离字符串(含三引号)与行注释后，"
    "以 lookaround 提取独立数字 token（整数/小数/科学计数/十六进制/二进制/下划线分隔），"
    "逐文件存为排序多重集（保留重复项）；仅允许新增文件与删除文件两类差异"
)

#: 扫描范围元数据。
GUARD_SCOPE = "core/**/*.gd"

#: 节点规则：基线以「相对 godot_root 的文件路径」为 key。
GUARD_NODE_RULE = "file-path-relative-to-godot-root"

#: 数字 token 正则。
#:   lookbehind `(?<![A-Za-z0-9_.])`  —— 排除标识符尾巴（v38 / m2 / _38）与小数点粘连；
#:   lookahead  `(?![A-Za-z0-9_])`   —— 排除 38_weeks 这类以数字开头的标识符片段。
#:   三进制写法：0x / 0b 单独成 token；十进制允许 `_` 分隔。
_NUM_RE = re.compile(
    r"(?<![A-Za-z0-9_.])"
    r"(?:"
    r"0[xX][0-9a-fA-F][0-9a-fA-F_]*"        # 十六进制
    r"|0[bB][01][01_]*"                     # 二进制
    r"|\d[\d_]*(?:\.[\d_]+)?"               # 整数 / 小数
    r"|\.[\d_]+"                            # .5 形式
    r")"
    r"(?:[eE][+-]?\d[\d_]*)?"
    r"(?![A-Za-z0-9_])"
)

#: 基线快照路径（相对 godot_root）。
BASELINE_REL = "core/_arch/baseline_numeric.json"


def resolve_godot_root(arg: str | None) -> Path:
    """定位 godot 工程根目录（含 core/ 子目录者）。"""
    if arg:
        return Path(arg).resolve()
    # 1) 当前工作目录向上找
    cur = Path.cwd().resolve()
    for p in [cur, *cur.parents]:
        if (p / "core").is_dir() and (p / "core" / "_arch").is_dir():
            return p
    # 2) 脚本所在仓库根（tools/ 的上一级）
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
            continue  # _arch 只放基线 JSON，不是游戏逻辑
        if p.is_file():
            out.append(p)
    return out


def _strip_code(text: str) -> str:
    """单趟状态机：剔除字符串字面量与行注释，保留代码骨架。

    与「两次正则替换」相比，本实现规避两类假伤：
      - `"# not a comment"` —— 字符串内的 `#` 不会开启注释；
      - `# 他说 "hi"`     —— 注释内的 `"` 不会开启伪字符串。
    被剔除的字符串以一个空格占位，避免 `1"2"` 被拼成 `12`。
    """
    out: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        # --- 行注释 ---
        if ch == "#":
            while i < n and text[i] != "\n":
                i += 1
            continue
        # --- 字符串（含三引号） ---
        if ch == '"' or ch == "'":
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
            out.append(" ")
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def extract_literals(text: str) -> list[str]:
    """提取文件内全部独立数字 token，返回**排序多重集**（保留重复项）。

    保留重复项是刻意的：同一文件里 `0.06` 出现 12 次时，把其中一处改成 `0.08`
    在「去重集合」口径下完全不可见（漏报本守卫最该抓的漂移形态），
    在「多重集」口径下表现为 `0.06` 计数 -1、`0.08` 计数 +1 ⇒ 立刻定位。
    格式化/重排只改顺序不改次数，排序后逐值比对仍为零假红。
    """
    code = _strip_code(text)
    found: list[str] = []
    for m in _NUM_RE.finditer(code):
        found.append(m.group(0))
    found.sort()
    return found


def build_snapshot(core: Path, godot_root: Path) -> dict:
    """扫描 core 生成当前快照。"""
    files = collect_core_files(core)
    per_file: dict[str, list[str]] = {}
    total_literals = 0
    for p in files:
        rel = p.relative_to(godot_root).as_posix()
        lits = extract_literals(p.read_text(encoding="utf-8", errors="replace"))
        per_file[rel] = lits
        total_literals += len(lits)
    return {
        "edge_rule": GUARD_EDGE_RULE,
        "node_rule": GUARD_NODE_RULE,
        "scope": GUARD_SCOPE,
        "strip_comments": True,
        "strip_string_literals": True,
        "counts": {
            "files": len(files),
            "unique_literals": total_literals,
        },
        "files": per_file,
    }


def check_baseline_meta(base: dict, godot_root: Path) -> list[str]:
    """基线口径自检：元数据与实现常量不一致 ⇒ 报错退出（不得静默重算）。"""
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
                f"      请人工确认口径变更后，用 --write-baseline 显式更新快照。"
            )
    if "files" not in base or not isinstance(base["files"], dict):
        problems.append("基线快照缺少 `files` 字段（应为 {相对路径: [字面量...]}）")
    return problems


def diff_snapshots(base: dict, cur: dict) -> tuple[list[str], list[str], list[str]]:
    """比对基线与当前快照。

    返回 (违规, 已修复, 允许的差异)。
    允许的差异只有两类：新增文件、被删除文件。
    """
    base_files: dict = base.get("files", {})
    cur_files: dict = cur.get("files", {})

    added_files = sorted(set(cur_files) - set(base_files))
    removed_files = sorted(set(base_files) - set(cur_files))
    common = sorted(set(base_files) & set(cur_files))

    violations: list[str] = []
    for rel in common:
        b = Counter(base_files.get(rel) or [])
        c = Counter(cur_files.get(rel) or [])
        lost = sorted((b - c).elements())
        gained = sorted((c - b).elements())
        if not lost and not gained:
            continue
        detail = []
        if gained:
            detail.append(f"新增/增多字面量 {gained}")
        if lost:
            detail.append(f"消失/减少字面量 {lost}")
        violations.append(
            f"{rel}: 既有文件的数字字面量发生变化（{'；'.join(detail)}）"
            f" —— 禁止在迁移批次里顺手改数值。"
            f"若为有意变更，请在同批次显式执行 --write-baseline 并在 review 中核对基线 diff。"
        )

    allowed = []
    for rel in added_files:
        allowed.append(f"新增文件 {rel}（{len(cur_files[rel])} 个字面量，允许）")
    for rel in removed_files:
        allowed.append(f"删除文件 {rel}（{len(base_files[rel])} 个字面量，允许）")
    return violations, allowed, common


def main() -> int:
    ap = argparse.ArgumentParser(description="core 数字字面量漂移守卫（棘轮制）")
    ap.add_argument("godot_root", nargs="?", default=None)
    ap.add_argument("--write-baseline", action="store_true",
                    help="显式重写基线快照（仅允许在迁移批次内、且 review 已核对 diff 时使用）")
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
            f"[OK] 已写入数字字面量基线：{baseline_file}  "
            f"文件={cur['counts']['files']}  字面量={cur['counts']['unique_literals']}"
        )
        return 0

    if not baseline_file.exists():
        print(
            "[FAIL] 缺少数字字面量基线快照。请先运行：\n"
            f"      python tools/check_numeric_drift.py {godot_root} --write-baseline"
        )
        return 2

    try:
        base = json.loads(baseline_file.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        print(f"[FAIL] 基线快照无法解析：{exc}")
        return 2

    meta_problems = check_baseline_meta(base, godot_root)
    if meta_problems:
        print("[FAIL] 数字字面量守卫：基线口径自检失败")
        for p in meta_problems:
            print(f"  · {p}")
        return 2

    violations, allowed, common = diff_snapshots(base, cur)

    if violations:
        print(f"[FAIL] 数字字面量漂移守卫：{len(violations)} 处既有文件数值变化")
        for v in violations:
            print(f"  · {v}")
        print(f"  基线快照：{baseline_file}")
        return 1

    base_count = int(base.get("counts", {}).get("files", len(base.get("files", {}))))
    cur_count = int(cur["counts"]["files"])
    print(
        f"数字字面量漂移守卫通过（棘轮制）：{cur_count} 文件，"
        f"既有文件 {len(common)} 个字面量集合逐值一致，"
        f"新增字面量 {int(cur['counts']['unique_literals']) - int(base.get('counts', {}).get('unique_literals', 0)):+d} 处（新增/删除文件除外）。"
    )
    for a in allowed:
        print(f"  允许的差异：{a}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
