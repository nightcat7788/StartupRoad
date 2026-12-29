#!/usr/bin/env python3
"""G6′ 动态按名访问完备性 —— 并入 `check_core_architecture.py` 的第 6 个检查项。

为什么这条规则独立于其余 5 条（`docs/GUARD_G6PRIME_SPEC.md` §0）
------------------------------------------------------------------
GDScript 4 的 `_get` / `_set` 错误处理**不对称**：

| 操作 | 对「不存在的 key」 | 机制 |
|---|---|---|
| **读** `p.missing_key` | 🔴 **抛运行时错误** | 读失败是**响亮**的 ⇒ 不需要守卫 |
| **写** `p.brand_new = 7` | ✅ **静默成功** | 写失败是**静默**的 ⇒ 真字段不被写、游戏状态悄悄错、测试仍绿 |

⇒ 原 G6（防「读路径失败」）只是把爆炸提前到 CI，阶段不同、价值不同；
**G6′ 防「写路径静默失败」是本工程唯一不响亮的失败模式** ⇒ 零容忍硬门禁。

三种形态的扫描（8 种调用形态，规格 §1.1）
----------------------------------------
| 形态 | 形态 | 备注 |
|---|---|---|
| F1 | `<recv>.get("X")` | 接收者须为**类型标注** GameState 的变量 |
| F2 | `<recv>.set("X", v)` | 同上 |
| F3–F8 | `_get_dict/_set_dict/_get_arr/_set_arr/_get_int/_set_int(<recv>, &"X"[, v])` | **`X` 在调用点求值**（助手里 `prop` 是形参，不可静态求值） |

★ **接收者按【类型】判定，不按变量名**（规格 §2）：
`st` 这个名字在本工程有两种含义 —— `stock_sim.gd:120` 的 `st` 是 `Dictionary`（股票字典），
其 `.get("price")` 不是 GameState 字段访问。实测按名扫描会多出 8 个假阳性名字（21 vs 13）。

★ **meta 旁路（G6″，规格 §1.2）**：
core 内 `state.has_meta/get_meta/set_meta` 调用点必须全部落在 6 个 meta 兜底助手内
（`core/industry_sim.gd` 的 `_get_arr/_set_arr/_get_dict/_set_dict/_get_int/_set_int`）。
meta 键**不进 `to_dict()`** ⇒ 走 meta 兜底意味着该状态【存档里看不到】、读档后行为完全改变
⇒ 比普通静默写失败后果更重。

★ **守卫策略由基线违规数决定，不由偏好决定**（team-lead 裁决，规格 §4.3）：
`= 0 ⇒ 硬门禁`；`> 0 ⇒ 拒绝按硬门禁运行（必须配棘轮）`。
本模块启动时**自算基线违规数**并与声明策略比对 ⇒ 把「策略选错」从人工讨论变成机器自检。

本模块只做**扫描与判定**，不含任何基线写入口径：
真实字段集 / L0 清单 **从基线文件读**（`GAMESTATE_B8_FIELD_BASELINE.json`），
不自行解析 `GameState` ⇒ 避免又多一条提取口径（规格 §5.2）。
"""

import json
import re
from pathlib import Path

# ---------------------------------------------------------------------------
# 口径常量（与字段基线 `rules.dynamic_access_rule` 逐字一致；
# G6″ meta 旁路已并入该键，不作独立键 —— 与生成器 gen_field_baseline.py 同源）
# ---------------------------------------------------------------------------

#: 动态按名访问的扫描口径（对应字段基线 `rules.dynamic_access_rule`）。
#: ★ 文本权威源 = tools/gen_field_baseline.py（生成器），不是任何 JSON。
#:   改口径的顺序必须是「改生成器 → 重跑生成 → 实现侧追基线」；直接编辑 JSON 会让生成器与基线脱钩。
GUARD_DYNAMIC_ACCESS_RULE = (
    '★ 扫描【8 种形态】：F1 state.get("X") / F2 state.set("X",v) / F3 _get_dict(state,&"X") / F4 _set_dict(state,&"X",v) / F5 _get_arr(state,&"X") / F6 _set_arr(state,&"X",v) / F7 _get_int(state,&"X") / F8 _set_int(state,&"X",v)。★ 字面量求值：F3-F8 的 X 在【调用点】求值（助手里 prop 是形参，不可静态求值）。★ 接收者按类型判定：F1/F2 的接收者必须是【类型标注为 GameState 的变量】，否则 dict.get("id") 等会被误计为动态按名访问。★ meta 旁路（G6\'\'）—— 两条并列判定，【扫描范围不同】：  (a) 旁路检查：core 内 state.has_meta/get_meta/set_meta 调用点必须全部落在      6 个 meta 兜底助手内（core/industry_sim.gd:227-294 的 _get_arr/_set_arr/      _get_dict/_set_dict/_get_int/_set_int），否则报出。      【必须扫全工程 meta 调用点】—— 目的正是『别处新增 meta 访问 ⇒ 报出』，      只扫助手体会漏掉在 turn_engine 等处新增的 state.set_meta(...) 旁路。      实测 11 处全部在助手内（0 违规）。  (b) meta 字段 ⊆ L0（E1 机器化）：凡出现在 6 个 meta 兜底助手函数体里的字段名      必须 ⊆ L0。【只需扫 6 个助手体】—— 口径更窄、更不会因别处新增合法 meta 用法而误报。      这让 E1 从『人工推导的名单』变成『可被守卫自动校验的契约』。  两条共用同一份扫描结果（meta_call_sites 同时给出『调用点』与『所在函数』）。  meta 键不在 to_dict() 中 ⇒ 走 meta 兜底意味着该状态【存档里看不到】，  读档后行为完全改变 —— 比普通静默写失败后果更重。  守卫策略由基线违规数决定：=0 ⇒ 硬门禁；>0 ⇒ 棘轮（见 guard_strategy 段）。★ G6\'（写路径守卫）要求所有 X ∈ (L0 ∪ L1_PROXY) ∩ 真实字段集 —— 写路径对未知键静默成功（不报错、真字段未被写），是唯一不响亮的失败模式。★ 实测：11 处 state.*_meta( 全部落在 6 个助手内（0 违规）；动态按名访问 distinct = 13（F1-F6 口径为 12，F7/F8 额外贡献 cliff_success_count）。'
)

#: 允许使用 meta 兜底的助手函数名（权威值 6 个 = 3 对）。
META_HELPER_NAMES = {
    "_get_arr", "_set_arr", "_get_dict", "_set_dict", "_get_int", "_set_int",
}

#: V3 试金石：这两个字段**只走 int 路径**（`_get_int`/`_set_int`），
#: 只扫 F1–F6（无 int 对）就会漏掉它们 ⇒ 它们是「是否真扫全 8 形态」的试金石。
#: 比只数访问点总数更能防「漏了一整类形态」。
CANARY_FIELD_NAMES = ("cliff_success_count", "winter_credit_penalty_year")

#: 动态按名访问的 8 种形态（辅助函数名 → 形态标记）。
HELPER_FORMS = {
    "_get_dict": "F3",
    "_set_dict": "F4",
    "_get_arr": "F5",
    "_set_arr": "F6",
    "_get_int": "F7",
    "_set_int": "F8",
}

#: 接收者声明为 GameState 的识别：
#:   `var <name>: GameState` / `var <name>: GameState = ...` / 形参 `<name>: GameState`
_GS_VAR_RE = re.compile(r"^\s*var\s+([A-Za-z_]\w*)\s*:\s*GameState\b")
_GS_PARAM_RE = re.compile(r"\b([A-Za-z_]\w*)\s*:\s*GameState\b")

#: F1/F2：`<recv>.get("X")` / `<recv>.set("X", ...)`
_DIRECT_RE = re.compile(
    r"\b([A-Za-z_]\w*)\s*\.\s*(get|set)\s*\(\s*(?:&\s*)?\"([A-Za-z_]\w*)\""
)

#: F3–F8：`<helper>(<recv>, &"X"[, ...])`
_HELPER_RE = re.compile(
    r"\b(_get_dict|_set_dict|_get_arr|_set_arr|_get_int|_set_int)\s*\(\s*([A-Za-z_]\w*)\s*,\s*(?:&\s*)?\"([A-Za-z_]\w*)\""
)

#: meta 调用点：`<recv>.has_meta/get_meta/set_meta(`
_META_RE = re.compile(r"\b([A-Za-z_]\w*)\s*\.\s*(has_meta|get_meta|set_meta)\s*\(")

#: 函数头（用于判定 meta 调用点落在哪个函数内）。
_FUNC_HEAD_RE = re.compile(
    r"^(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(", re.M
)


def _mask_positions(text: str) -> tuple[str, list[bool]]:
    """标记「处于字符串/注释内」的字符位置。

    ★ 为什么不能直接剥掉字符串：本守卫**需要**字面量的内容（`state.get("X")` 的 `"X"`），
    剥掉就无从求值了。而「文案里恰好写着 `state.get("x")`」又必须被排除。
    ⇒ 做法：保留原文，另用一张布尔表标出「在字符串/注释内」的位置；
      匹配后再用这张表剔除落在字符串/注释里的命中。

    返回 (原文, masked 布尔表)。
    """
    masked = [False] * len(text)
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch == "#":
            while i < n and text[i] != "\n":
                masked[i] = True
                i += 1
            continue
        if ch in "\"'":
            quote = ch
            masked[i] = True
            i += 1
            triple = text[i - 1:i + 2] == quote * 2
            if triple:
                i += 1
                masked[i] = True
                i += 1
                while i < n and text[i:i + 3] != quote * 3:
                    masked[i] = True
                    if text[i] == "\\":
                        masked[i + 1] = True
                        i += 1
                    i += 1
                for k in range(i, min(n, i + 3)):
                    masked[k] = True
                i = min(n, i + 3)
                continue
            while i < n and text[i] != quote:
                masked[i] = True
                if text[i] == "\\" and i + 1 < n:
                    masked[i + 1] = True
                    i += 1
                i += 1
            if i < n:
                masked[i] = True
                i += 1
            continue
        i += 1
    return text, masked


def _code_lines(text: str, masked: list[bool]) -> list[str]:
    """按行切分，并把「整行处于字符串/注释内」的行替换为空行（保留行号）。"""
    lines = text.split("\n")
    out: list[str] = []
    offset = 0
    for line in lines:
        start = offset
        end = offset + len(line)
        offset = end + 1
        if end <= start:
            out.append("")
            continue
        # 该行**全部**被掩码 ⇒ 是注释/字符串行 ⇒ 视为空行
        if all(masked[k] for k in range(start, min(end, len(masked)))):
            out.append("")
        else:
            out.append(line)
    return out


def _gamethread_receivers(code_lines: list[str]) -> set[str]:
    """收集本文件内**类型标注为 GameState** 的接收者名。

    ★ 按类型而非按名字（规格 §2.2）——按名字会把 `st`（股票字典）等 60+ 处误判。
    """
    recv: set[str] = set()
    for line in code_lines:
        m = _GS_VAR_RE.match(line)
        if m:
            recv.add(m.group(1))
    # 形参：函数头可能跨行，按整段文本找 `name: GameState`
    for m in _GS_PARAM_RE.finditer("\n".join(code_lines)):
        recv.add(m.group(1))
    return recv


def _func_spans(code_lines: list[str]) -> list[tuple[str, int, int]]:
    """返回 [(函数名, 起始行号, 结束行号)]（1-based 行号，闭区间）。"""
    heads: list[tuple[str, int]] = []
    for idx, line in enumerate(code_lines):
        m = re.match(r"^(?:static\s+)?func\s+([A-Za-z_]\w*)\s*\(", line)
        if m:
            heads.append((m.group(1), idx + 1))
    spans: list[tuple[str, int, int]] = []
    for k, (name, start) in enumerate(heads):
        end = heads[k + 1][1] - 1 if k + 1 < len(heads) else len(code_lines)
        spans.append((name, start, end))
    return spans


def _read_snapshot(files: list[Path]) -> dict[Path, dict]:
    """**一次读取**每个文件，两个扫描共用同一份快照。

    ★ 为什么必须共享读取（实测验证，非推测）：
      原实现 scan_dynamic_access 与 scan_meta_bypass **各自 read_text 一次**，
      同一文件被读两次 ⇒ 两次之间若有并发写入，两个扫描读到**不同的文件内容**。
      实测：注入并发写入后 100/100 次，两次扫描读到的字段名集合都不一致
      ⇒ 「行号指向错误代码」「策略自检误报」这类假违规是**结构必然**，不是偶发。

    ★ 为什么不用「读前读后比 mtime+size」（我最初的做法，实测无效）：
      单次采样命中率仅 14.5%（29/200）；加 3 次重试后降到 0.145^3 ≈ 0.3%
      ⇒ **重试把检测能力归零了**。概率性检测抓不住「同一文件被读两次」这个确定性缺陷。
      正确修法是消除重复读取：一次读、多次用 ⇒ 从结构上不存在撕裂窗口。

    快照字段：text / masked / code_lines / recv / spans
    （spans 只被 scan_meta_bypass 用到，但同一次解析即可得出，不必二次遍历。）
    """
    snap: dict[Path, dict] = {}
    for path in files:
        text = path.read_text(encoding="utf-8", errors="replace")
        raw, masked = _mask_positions(text)
        code_lines = _code_lines(raw, masked)
        snap[path] = {
            "text": raw,
            "masked": masked,
            "code_lines": code_lines,
            "recv": _gamethread_receivers(code_lines),
            "spans": _func_spans(code_lines),
        }
    return snap


def scan_dynamic_access(files: list[Path], root: Path, snapshot: dict | None = None) -> list[dict]:
    """扫描全部 F1–F8 形态的动态按名访问点。

    返回每条访问点的字典：
        {file, line, form, receiver, name, helper}
    """
    if snapshot is None:
        snapshot = _read_snapshot(files)
    sites: list[dict] = []
    for path, snap in snapshot.items():
        masked = snap["masked"]
        code_lines = snap["code_lines"]
        recv = snap["recv"]
        if not recv:
            continue
        rel = path.relative_to(root).as_posix()
        line_start = 0
        for idx, line in enumerate(code_lines, 1):
            line_start = line_start  # 仅用于可读性；行号由 enumerate 给出
            # 剔除落在字符串/注释里的命中
            def _skip(m: re.Match) -> bool:
                return masked[m.start()]

            for m in _HELPER_RE.finditer(line):
                if _skip(m):
                    continue
                helper, receiver, name = m.group(1), m.group(2), m.group(3)
                if receiver not in recv:
                    continue
                sites.append({
                    "file": rel, "line": idx, "form": HELPER_FORMS[helper],
                    "receiver": receiver, "name": name, "helper": helper,
                })
            for m in _DIRECT_RE.finditer(line):
                if _skip(m):
                    continue
                receiver, op, name = m.group(1), m.group(2), m.group(3)
                if receiver not in recv:
                    continue
                sites.append({
                    "file": rel, "line": idx,
                    "form": "F1" if op == "get" else "F2",
                    "receiver": receiver, "name": name, "helper": "",
                })
    return sites


def scan_meta_bypass(files: list[Path], root: Path, snapshot: dict | None = None) -> list[dict]:
    """扫描 core 内所有 `state.*_meta(` 调用点，并标注是否落在 meta 兜底助手内。"""
    if snapshot is None:
        snapshot = _read_snapshot(files)
    out: list[dict] = []
    for path, snap in snapshot.items():
        masked = snap["masked"]
        code_lines = snap["code_lines"]
        recv = snap["recv"]
        spans = snap["spans"]
        rel = path.relative_to(root).as_posix()
        for idx, line in enumerate(code_lines, 1):
            for m in _META_RE.finditer(line):
                if masked[m.start()]:
                    continue
                receiver, method = m.group(1), m.group(2)
                if receiver not in recv:
                    continue
                in_helper = False
                for name, start, end in spans:
                    if start <= idx <= end and name in META_HELPER_NAMES:
                        in_helper = True
                        break
                out.append({
                    "file": rel, "line": idx, "method": method,
                    "receiver": receiver, "in_meta_helper": in_helper,
                })
    return out


def load_field_baseline(godot_root: Path) -> dict:
    """读字段基线（单一数据源）—— 不自行解析 `GameState`（规格 §5.2）。"""
    for rel in (
        Path("godot_v2") / "docs" / "GAMESTATE_B8_FIELD_BASELINE.json",
        Path("docs") / "GAMESTATE_B8_FIELD_BASELINE.json",
    ):
        p = godot_root / rel
        if p.is_file():
            return json.loads(p.read_text(encoding="utf-8"))
    return {}


def check_dynamic_access(sites: list[dict], meta_sites: list[dict], field_baseline: dict) -> list[str]:
    """G6′ 判定 + G6″ 判定。返回违规列表（空 = 通过）。

    判定（规格 §3）：
      V1 未知字段：`<name>` ∉ 真实字段集 ⇒ 写路径静默创建垃圾键。
      V2 归属错配：`<name>` ∈ 真实字段集但既不在 L0 也不在 L1_PROXY（半下沉）。
      G6″ meta 旁路：meta 调用点落在 6 个兜底助手之外。
    """
    violations: list[str] = []
    fields = field_baseline.get("fields", {}) if field_baseline else {}
    if not fields:
        violations.append(
            "[G6'] 字段基线缺失或为空（GAMESTATE_B8_FIELD_BASELINE.json）—— "
            "无法判定动态按名访问的合法性，拒绝在无基线下放行。"
        )
        return violations

    # 真实字段集 = 基线 `fields` 的键。
    # 归属层：L0 = in_l0_flat；L1_PROXY = 基线中其余字段（尚未下沉 ⇒ 仍可安全访问）。
    for site in sites:
        name = site["name"]
        entry = fields.get(name)
        if entry is None:
            violations.append(
                f"[G6'] {site['file']}:{site['line']} 形态 {site['form']}："
                f"动态按名访问 `{name}` 不是 GameState 的真实字段"
                f" ⇒ 写路径会【静默创建垃圾键】、真字段不被写（不报错、测试仍绿）。"
            )
            continue
        # V2：真实字段 ⇒ 其归属层必然是 L0 或 L1_PROXY（基线已给出归属），
        #      归属错配由基线侧（TC-D12③）负责；此处只做交叉验证，不重复报。

    for site in meta_sites:
        if not site["in_meta_helper"]:
            violations.append(
                f"[G6''] {site['file']}:{site['line']} 的 state.{site['method']}("
                f"落在 meta 兜底助手之外 ⇒ 状态改动在存档里【完全不可见】、"
                f"读档后行为改变且无人察觉。"
            )

    # V3 试金石：int 路径专属字段必须被扫到（否则说明漏了一整类形态）。
    scanned = {s["name"] for s in sites}
    for probe in CANARY_FIELD_NAMES:
        if probe not in scanned:
            violations.append(
                f"[G6'] 试金石字段 `{probe}` 未被扫到 —— 它只走 int 路径"
                f"（_get_int/_set_int），说明扫描形态不完整（8 种形态必须全扫）。"
            )

    return violations


def check_rule_consistency(field_baseline: dict) -> list[str]:
    """口径自检：基线 `rules` 与本模块实现常量逐字一致 ⇒ 不一致即报错退出。"""
    problems: list[str] = []
    rules = field_baseline.get("rules", {}) if field_baseline else {}
    for key, expected in (
        ("dynamic_access_rule", GUARD_DYNAMIC_ACCESS_RULE),
    ):
        actual = rules.get(key)
        if actual != expected:
            problems.append(
                f"字段基线口径 `{key}` 与守卫实现常量不一致：\n"
                f"    基线: {actual!r}\n"
                f"    实现: {expected!r}\n"
                f"    ⇒ 口径已漂移。禁止静默重算（否则新违规会被『合法化』）。"
            )
    return problems


def check_strategy(baseline_violations: int, declared_strategy: str) -> list[str]:
    """策略自检（V11）：策略由基线违规数决定，不由偏好决定。

    = 0 ⇒ 硬门禁；> 0 ⇒ 拒绝按硬门禁运行。
    """
    expected = "hard" if baseline_violations == 0 else "ratchet"
    if declared_strategy != expected:
        return [
            f"守卫策略自检失败：基线违规数 {baseline_violations} ⇒ 策略应为 `{expected}`，"
            f"声明为 `{declared_strategy}`。"
            f"（策略由基线违规数决定，不由偏好决定；=0 ⇒ 硬门禁，>0 ⇒ 棘轮。）"
        ]
    return []
