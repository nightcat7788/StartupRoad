#!/usr/bin/env python3
"""基准值基线生成器 —— 覆盖「复用型配对」的固有盲区。

为什么需要它（实测结论，不是推测）
----------------------------------
`PREVIEW_REUSE_REGISTRY.md` §0 把 67 条配对分成三类，其中：

| 类别 | 条数 | 「执行侧复用了 preview 的哪个字段」是否可机械校验 |
|---|---|---|
| D4 = 直接可比 | 31 | ✅ 可（改坏 preview 而执行侧仍用旧字段 ⇒ 复用断言失败） |
| D4 = 需传递验证 | 21 | ⚠️ 部分 |
| D4 = 需基准值兜底 | 15 | ❌ 不可 —— **执行侧直接复用 preview 的返回值**，改坏 preview 会**同时**改坏实算 |

第三类是**复用型配对的固有盲区**：
`execute_na_ipo` 内部 `var pv := na_ipo_preview(...)` 后 `var net_raise := int(pv["net_raise"])`。
把 `na_ipo_preview` 的 `net_raise` 改坏 ⇒ preview 与实算**一起**变 ⇒
「预估 == 实算」的一致性断言**恒绿**（我实测 M4 确实不红，见交付报告）。

⇒ 唯一能抓住这类漂移的手段是**基准值断言**：
在**固定种子 + 固定状态**下，断言 preview 的返回值 == 记录在案的基准值。
这层守住的是「preview 本身算对」，与一致性断言守住的「执行侧没绕过 preview」互补。

本生成器产出 `core/_arch/baseline_values.json`：

```json
{
  "rules": { "<口径字段>": "<单行紧凑标识串>" },   // 6 条口径元数据
  "golden_values": { "<probe_id>": { "<key>": <value> } },
  "probes": { "<probe_id>": { "func": "...", "keys": [...] } }
}
```

**6 条口径元数据**（PM 提出的 5 条 + scope），全部在生成时写死、单行紧凑串，
格式与 `baseline_numeric.json` / `baseline_facade.json` 保持一致：

| 字段 | 含义 |
|---|---|
| `rng_scan_rule` | RNG 消费点的扫描口径（文件:行号:行内序号） |
| `stream_rule` | 流的归属口径（按种子公式划界，非按创建点） |
| `field_access_rule` | `pv.<key>` 字段读取的三形态口径 |
| `adjacency_rule` | 可合并判定的相邻窗口口径 |
| `bucket_extract_rule` | 账桶名的三口径并集提取口径 |
| `scope` | 扫描范围 |

**口径漂移 ⇒ 报错退出，不得静默重算**（与 `check_numeric_drift.py` 等守卫同一条纪律）。
守卫启动时断言 `baseline.rules` 与实现常量逐项一致。

用法：
    python tools/gen_baseline_values.py                  # 生成
    python tools/gen_baseline_values.py --check          # 只校验现有基线是否可复现
    python tools/gen_baseline_values.py --probe <id>     # 只跑单个探针
退出码非 0 即失败。
"""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

# ---------------------------------------------------------------------------
# 口径常量（改动这里必须同步改基线里的 rules，否则守卫启动时报错退出）
# ---------------------------------------------------------------------------

GUARD_RULES = {
    "rng_scan_rule": "rng-consume-point/v1：消费点标识 = <文件>:<行号>#<该行内第 N 个 rng.* 调用>；#N 锚定在行内，不跨行累加",
    "stream_rule": "rng-stream/v1：流按种子公式划界；条件播种点（rng!=null 时复用传入流）算创建点但不算独立流",
    "field_access_rule": "pv-field-access/v1：pv.<key> 读取三形态 = .get(\"k\") / [\"k\"] / .k，等价计入",
    "adjacency_rule": "merge-adjacency/v1：可合并判定 = 相邻 1-2 行 + 同一金额变量 + 同一桶名，三者同时成立才计为可合并点位",
    "bucket_extract_rule": "ledger-bucket/v1：桶名集合 = new_month_ledger() 静态键 ∪ record_ledger 纯字面量实参 ∪ 条件表达式两侧操作数",
    "internal_access_rule": "internal-read-write/v1：类内读取与类内写入分开统计（w_int_sites 只记写入、r_int_sites 只记读取）；误把读取计入写入会使可下沉候选从 58 被压到 11 而不报错",
    "dynamic_access_rule": "dynamic-access/v1：扫描 8 种形态 F1-F8（F1/F2 接收者按 GameState 声明类型判定，F3-F8 的字段名在调用点求值）；core 内 state.*_meta 调用点必须全落在 6 个 meta 兜底助手内；守卫策略由基线违规数决定（0⇒硬门禁，>0⇒棘轮）",
    "scope": "core/**/*.gd + 探针函数直接调用的跨模块只读接口",
}

#: 基线快照路径（相对 godot_root）。
BASELINE_REL = "core/_arch/baseline_values.json"

#: 探针脚本（相对 godot_root）。由本生成器驱动 Godot 跑一遍，把确定性输出吐成 JSON。
PROBE_REL = "tests/_golden_probe.gd"

#: 本生成器注入到探针里的常量（探针读这些来构造固定种子 + 固定状态的场景）。
PROBE_CONSTANTS = {
    # 探针 id -> 该探针需要的额外常量
}

GODOT_CANDIDATES = [
    ".tools/godot/Godot_v4.3-stable_win64_console.exe",
    ".tools/godot/Godot_v4.3-stable_win64.exe",
]


def resolve_godot_root(arg: str | None) -> Path:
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


def find_godot(repo_root: Path) -> Path | None:
    for rel in GODOT_CANDIDATES:
        p = repo_root / rel
        if p.is_file():
            return p
    for name in ("godot", "godot4", "Godot_v4.3-stable_win64_console.exe"):
        from shutil import which
        hit = which(name)
        if hit:
            return Path(hit)
    return None


PROBE_SOURCE = '''extends SceneTree

# ============================================================================
# 基准值探针（由 tools/gen_baseline_values.py 生成/驱动，**不要手工编辑**）
# ----------------------------------------------------------------------------
# 目的：为「复用型配对」提供可比基准 —— 守住「preview 本身算对」。
# 复用型配对（execute 直接取 preview 的返回值）的一致性断言天生恒绿，
# 这是**固有盲区**，只能靠本探针产出的基准值兜底。
#
# 契约：
#   1. 场景必须**完全确定**：固定种子 + 固定状态 + 固定参数，不读随机源；
#   2. 输出格式：`GOLDEN_JSON_BEGIN` / `GOLDEN_JSON_END` 之间夹一行 JSON；
#   3. 探针 id 与 baseline_values.json 的 probes 键一一对应。
# ============================================================================

func _emit(payload: Dictionary) -> void:
	print("GOLDEN_JSON_BEGIN")
	print(JSON.stringify(payload))
	print("GOLDEN_JSON_END")


func _init() -> void:
	var data: DataLoader = DataLoader.load_all()
	if data == null:
		print("GOLDEN_JSON_BEGIN")
		print("{}")
		print("GOLDEN_JSON_END")
		print("[SUITE_COMPLETE]")
		quit(2)
		return
	var out: Dictionary = {}
__PROBE_CALLS__
	_emit(out)
	print("[SUITE_COMPLETE]")
	quit(0)
'''


def build_probe_source() -> str:
    """拼装探针源码：模板 + 各探针函数体。

    注意结构：模板尾部（_emit 调用 + quit）必须留在 `_init` **内部**，
    探针函数体追加在其**后面**（GDScript 不允许函数体内再嵌函数定义）。
    ⇒ 用 `__PROBE_CALLS__` 占位符，待探针函数体追加后再回填调用。
    """
    calls = "\n".join(f'\tout["{pid}"] = {fn}(data)' for fn, pid in PROBE_CALLS)
    head = PROBE_SOURCE.replace("__PROBE_CALLS__", calls)
    return head + "".join([
        _PROBE_NA_IPO, _PROBE_MORTGAGE, _PROBE_PROJECT,
        _PROBE_BUYBACK, _PROBE_FIXED_COST, _PROBE_ORDER,
    ])


# ---------------------------------------------------------------------------
# 各探针：固定种子 + 固定状态，产出确定性数值
# ---------------------------------------------------------------------------

_PROBE_NA_IPO = '''

## 探针 1：na_ipo_preview 的募资额与摊薄比例（复用型配对 #1 的兜底）
func _probe_na_ipo(data: DataLoader) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准探针", 20240101)
	st.cash = 10000000
	st.year = 2001
	st.month = 6
	st.turn_index = 200
	st.reputation = 80
	st.ipo_completed = false
	st.listing_venue = "zgc"
	st.ipo_external_equity_pct = 0.05
	st.own_products.append({
		"id": 8801, "name": "探针自研一", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 80, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 100, "stock_cost": 30000,
		"last_month_sold": 30, "obsolete": false,
	})
	st.own_products.append({
		"id": 8802, "name": "探针自研二", "category_id": 1, "kind": "software",
		"version": 1, "weighted_score": 80, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 100, "stock_cost": 30000,
		"last_month_sold": 30, "obsolete": false,
	})
	st.offshore_structure = true
	st.story_flags["comeback_interest_until"] = -1
	st.story_flags["comeback_opening_waiver_until"] = -1
	# 把估值抬到「募资额高于 2,000,000 下限」的水平：
	# 否则 net_raise 的 maxi(2_000_000, ...) 下限会把 ×0.9 变异整个吸收掉，
	# 探针就测不出任何漂移（变异变成 no-op，断言变成恒真）。
	st.last_turn_breakdown = {"sales_revenue": 60000000, "other_operating_rev": 0}
	var pv: Dictionary = CapitalShortSim.na_ipo_preview(st, data)
	return {
		"net_raise": int(pv.get("net_raise", 0)),
		"dilute_pct": snappedf(float(pv.get("dilute_pct", 0.0)), 0.000001),
		"valuation": int(pv.get("valuation", 0)),
		"eligible": bool(pv.get("eligible", false)),
	}
'''

_PROBE_MORTGAGE = '''

## 探针 2：mortgage_quote 的可贷额度与月息（复用型配对 #6 的兜底）
func _probe_mortgage(data: DataLoader) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准探针", 20240102)
	st.cash = 200000000
	st.year = 2020
	st.month = 6
	st.turn_index = 430
	st.owned_sites = [{
		"landmark_id": 1, "mode": "owned", "name": "基准探针大厦",
		"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
	}]
	var q: Dictionary = EstateSim.mortgage_quote(st, data, 1)
	return {
		"max_loan": int(q.get("max_loan", 0)),
		"monthly_rate": snappedf(float(q.get("monthly_rate", 0.0)), 0.000001),
		"est_monthly_interest": int(q.get("est_monthly_interest", 0)),
		"can_mortgage": bool(q.get("can_mortgage", false)),
	}
'''

_PROBE_PROJECT = '''

## 探针 3：estimate_project_cost 的立项成本（复用型配对 #20 的兜底）
func _probe_project(data: DataLoader) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准探针", 20240103)
	st.cash = 100000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150
	st.owned_sites = [{
		"landmark_id": 1, "mode": "owned", "name": "基准探针总部",
		"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
	}]
	st.staff.append({
		"id": 6001, "name": "基准探针工程师", "room": "lab", "biz_skill": 70,
		"base_salary": 9000, "loyalty": 80, "mood": 80, "exp": 3,
	})
	var cat_id: int = -1
	for c in data.categories_by_id.values():
		var cd: Dictionary = c as Dictionary
		if int(cd.get("unlock_month", 0)) <= st.turn_index:
			cat_id = int(cd.get("id", -1))
			break
	if cat_id < 0:
		return {"cat_id": -1, "dev_cost": 0}
	return {
		"cat_id": cat_id,
		"dev_cost": OperationsSim.estimate_project_cost(st, data, cat_id, 1, 1),
	}
'''

_PROBE_BUYBACK = '''

## 探针 4：share_buyback_preview 的回购价与股数（复用型配对 #27 的兜底）
func _probe_buyback(data: DataLoader) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准探针", 20240104)
	st.cash = 500000000
	st.year = 2005
	st.month = 6
	st.turn_index = 250
	st.ipo_completed = true
	st.listing_venue = "zgc"
	st.ipo_external_equity_pct = 0.30
	st.ipo_valuation = 200000000
	st.stocks.append({
		"id": 999, "is_player": true, "name": "基准探针股份",
		"price": 40.0, "prev_price": 38.0, "high": 60.0,
		"held_shares": 10000, "avg_cost": 30.0,
		"total_shares": 2000000, "float_shares": 1990000,
	})
	st.last_buyback_turn = -99
	var pv: Dictionary = StockSim.share_buyback_preview(st)
	return {
		"cost": int(pv.get("cost", 0)),
		"add_shares": int(pv.get("add_shares", 0)),
		"safe_floor": int(pv.get("safe_floor", 0)),
	}
'''

_PROBE_FIXED_COST = '''

## 探针 5：estimate_monthly_fixed_cost 的月度固定支出（复用型配对 #34 的兜底）
func _probe_fixed_cost(data: DataLoader) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准探针", 20240105)
	st.cash = 100000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150
	st.owned_sites = [{
		"landmark_id": 1, "mode": "owned", "name": "基准探针楼",
		"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
	}]
	st.staff.append({
		"id": 6101, "name": "基准探针工程师", "room": "lab", "biz_skill": 70,
		"base_salary": 9000, "loyalty": 80, "mood": 80, "exp": 3,
	})
	return {
		"fixed_cost": TurnEngine.estimate_monthly_fixed_cost(st, data),
	}
'''

_PROBE_ORDER = '''

## 探针 6：order_fulfill_preview 的订单预估（复用型配对 #16 的兜底）
func _probe_order(data: DataLoader) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准探针", 20240106)
	st.cash = 50000000
	st.own_products.append({
		"id": 7701, "name": "基准探针软件", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 75, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 500, "stock_cost": 150000,
		"last_month_sold": 40, "obsolete": false, "sales_channel": 0,
	})
	st.pending_orders.append({
		"id": 99001, "kind": "order", "client_name": "基准探针采购方",
		"product_key": "own:7701", "product_name": "基准探针软件",
		"qty": 20, "unit_price": 1100, "expires_in": 2,
	})
	var pv: Dictionary = MarketSim.order_fulfill_preview(st, st.pending_orders[0])
	return {
		"gross_rev": int(pv.get("gross_rev", 0)),
		"restock_cost": int(pv.get("restock_cost", 0)),
		"cloud_cost": int(pv.get("cloud_cost", 0)),
		"net_gain": int(pv.get("net_gain", 0)),
		"true_profit": int(pv.get("true_profit", 0)),
	}
'''

#: 探针函数名 -> 探针 id
PROBE_CALLS = [
    ("_probe_na_ipo", "na_ipo_preview"),
    ("_probe_mortgage", "mortgage_quote"),
    ("_probe_project", "estimate_project_cost"),
    ("_probe_buyback", "share_buyback_preview"),
    ("_probe_fixed_cost", "estimate_monthly_fixed_cost"),
    ("_probe_order", "order_fulfill_preview"),
]


def write_probe(godot_root: Path) -> Path:
    """把探针源码写到 tests/_golden_probe.gd。"""
    src = build_probe_source()
    path = godot_root / PROBE_REL
    path.write_text(src, encoding="utf-8")
    return path


def run_probe(godot: Path, godot_root: Path) -> dict:
    """跑探针，解析出 JSON 载荷。"""
    proc = subprocess.run(
        [str(godot), "--headless", "--quit-after", "600", "--path", str(godot_root),
         "-s", "res://" + PROBE_REL],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
        cwd=str(godot_root), timeout=300,
    )
    out = proc.stdout + proc.stderr
    m = re.search(r"GOLDEN_JSON_BEGIN\s*(\{.*?\})\s*GOLDEN_JSON_END", out, re.S)
    if not m:
        print("[FAIL] 探针未产出 GOLDEN_JSON 载荷：")
        print(out[-4000:])
        return {}
    try:
        return json.loads(m.group(1))
    except json.JSONDecodeError as exc:
        print(f"[FAIL] 探针 JSON 解析失败：{exc}")
        print(m.group(1)[:2000])
        return {}


def build_baseline(values: dict) -> dict:
    """组装基线快照。"""
    probes = {}
    for fn, pid in PROBE_CALLS:
        probes[pid] = {
            "probe_fn": fn,
            "keys": sorted(values.get(pid, {}).keys()) if pid in values else [],
        }
    return {
        "rules": dict(GUARD_RULES),
        "counts": {
            "probes": len(values),
            "golden_keys": sum(len(v) for v in values.values()),
        },
        "probes": probes,
        "golden_values": values,
    }


def check_rules(base: dict) -> list[str]:
    """口径自检：rules 与实现常量逐项一致。"""
    problems = []
    base_rules = base.get("rules")
    if not isinstance(base_rules, dict):
        return ["基线快照缺少 `rules` 字段"]
    for key, expected in GUARD_RULES.items():
        actual = base_rules.get(key)
        if actual != expected:
            problems.append(
                f"基线口径 `{key}` 与生成器实现常量不一致：\n"
                f"    基线: {actual!r}\n"
                f"    实现: {expected!r}\n"
                f"    ⇒ 口径已漂移。禁止静默重算基线。\n"
                f"      请人工确认口径变更后，用 --write-baseline 显式更新快照。"
            )
    for key in base_rules:
        if key not in GUARD_RULES:
            problems.append(f"基线含未知口径字段 `{key}`（实现里没有对应常量）")
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description="基准值基线生成器（覆盖复用型配对盲区）")
    ap.add_argument("godot_root", nargs="?", default=None)
    ap.add_argument("--write-baseline", action="store_true", help="写入/覆盖基线快照")
    ap.add_argument("--check", action="store_true", help="只校验现有基线可复现且口径一致")
    args = ap.parse_args()

    godot_root = resolve_godot_root(args.godot_root)
    repo_root = godot_root.parent if godot_root.name == "godot_v2" else godot_root
    godot = find_godot(repo_root)
    if godot is None:
        print("[FAIL] 未找到 Godot 可执行文件（无法跑基准值探针）")
        return 2

    baseline_file = godot_root / BASELINE_REL
    probe_path = write_probe(godot_root)
    try:
        values = run_probe(godot, godot_root)
    finally:
        probe_path.unlink(missing_ok=True)

    if not values:
        return 2

    if args.check:
        if not baseline_file.exists():
            print(f"[FAIL] 缺少基线快照：{baseline_file}")
            return 2
        base = json.loads(baseline_file.read_text(encoding="utf-8"))
        problems = check_rules(base)
        if problems:
            print("[FAIL] 基准值守卫：基线口径自检失败")
            for p in problems:
                print(f"  · {p}")
            return 2
        drift = []
        for pid, vals in sorted(base.get("golden_values", {}).items()):
            cur = values.get(pid, {})
            for k, v in sorted(vals.items()):
                if k not in cur:
                    drift.append(f"{pid}.{k}：基线有值但当前探针未产出")
                elif cur[k] != v:
                    drift.append(f"{pid}.{k}：基线 {v!r} ⇒ 当前 {cur[k]!r}")
        if drift:
            print(f"[FAIL] 基准值漂移：{len(drift)} 处（预估值本身被改坏了）")
            for d in drift:
                print(f"  · {d}")
            return 1
        print(f"基准值守卫通过：{len(base.get('golden_values', {}))} 个探针，"
              f"{sum(len(v) for v in base.get('golden_values', {}).values())} 个基准值全部可复现。")
        return 0

    snapshot = build_baseline(values)
    if args.write_baseline:
        baseline_file.parent.mkdir(parents=True, exist_ok=True)
        baseline_file.write_text(
            json.dumps(snapshot, ensure_ascii=False, indent=2), encoding="utf-8"
        )
        print(
            f"[OK] 已写入基准值基线：{baseline_file}  "
            f"探针={snapshot['counts']['probes']}  基准值={snapshot['counts']['golden_keys']}"
        )
        return 0

    # 默认模式：与现有基线比对（等价于 --check，但允许直接跑）
    if not baseline_file.exists():
        print("[FAIL] 缺少基线快照。请先运行：\n"
              f"      python tools/gen_baseline_values.py {godot_root} --write-baseline")
        return 2
    base = json.loads(baseline_file.read_text(encoding="utf-8"))
    problems = check_rules(base)
    if problems:
        print("[FAIL] 基准值守卫：基线口径自检失败")
        for p in problems:
            print(f"  · {p}")
        return 2
    drift = []
    for pid, vals in sorted(base.get("golden_values", {}).items()):
        cur = values.get(pid, {})
        for k, v in sorted(vals.items()):
            if cur.get(k) != v:
                drift.append(f"{pid}.{k}：基线 {v!r} ⇒ 当前 {cur.get(k)!r}")
    if drift:
        print(f"[FAIL] 基准值漂移：{len(drift)} 处（预估值本身被改坏了）")
        for d in drift:
            print(f"  · {d}")
        return 1
    print("基准值守卫通过（预估值未被改坏）。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
