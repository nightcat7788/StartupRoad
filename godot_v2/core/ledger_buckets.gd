class_name LedgerBuckets
extends RefCounted
# 账桶注册表 + 记账符号口径（L0 纯常量表）。
#
# 为什么需要它
# ------------
# `GameState.new_month_ledger()` 只声明 **17** 个键，而 `record_ledger()` 实际会写
# **20** 个桶名 —— 另有 3 个 `ma_*` 桶靠 `month_ledger.get(bucket, 0)` 动态创建
# （`rivalry_sim.gd:344-346`）。按字面量 grep 还会漏掉 `own_sw_order_rev`：
# 它只出现在条件桶名表达式里（`market_sim.gd:3306` 的三元），运行时二选一。
#
# ⇒ 本表把 20 个**真实存在**的桶名集中登记，供 `apply_cash` 校验拼写错误。
#
# ★ 刻意不改 `new_month_ledger()` 的返回值（仍是 17 键）
#   它的返回值会被序列化进存档（`game_state.gd:1009`），补键 = 存档字典结构变更；
#   读档合并（`game_state.gd:1406-1411`）已验证会保留动态桶，不是 bug。
#   本表只在**校验层**补齐 20 个名字。
#
# 记账符号口径（§sign）—— 这是现金收口能做成「1:1 机械替换」的前提
# ------------------------------------------------------------------
# 存量代码对同一个 `delta` 记进账桶的**金额符号并不统一**，实测三类：
#
# | 类别 | 记账金额 | 例 |
# |---|---|---|
# | 成本/流出桶 | `+abs(delta)`（记正的数量级） | `cash -= cost` → `record_ledger("operating_expense", cost)` |
# | 收入/流入桶 | `+delta` | `cash += rev` → `record_ledger("sales_revenue", rev)` |
# | `non_operating` | `delta`（带符号净额） | `cash -= pay` → `record_ledger("non_operating", -pay)` |
#
# 若 `apply_cash(delta, bucket)` 只做 `record_ledger(bucket, delta)`，
# **全部 118 处成本类写点会记反符号** —— 这正是架构方案警告的「双扣/漏账」型真金白银 bug。
# ⇒ 符号映射必须由本表按桶给出，`apply_cash` 不得自行判断。
#
# 纪律：零 `state` 引用、零 `.cash` 写、零外部依赖（纯常量表）。

const VERSION: int = 1

# `new_month_ledger()` 静态声明的键数 —— 恒为 17，刻意不等于 BUCKETS.size()。
const DECLARED_KEYS: int = 17

# 成本/流出桶：账桶里记**正的数量级**（`cash -= X` ⇒ 桶 `+X`）。
const COST_BUCKETS: Array[String] = [
	"operating_expense",
	"income_tax",
	"property_tax",
	"sales_cogs",
	"agency_cogs",
	"inventory_purchase",
	"pilot_stock_transfer",
	"investing_out",
	"financing_out",
	"ma_operating_cost",
	"ma_integration_cost",
]

# 收入/流入桶：账桶里记 `+delta`。
const REVENUE_BUCKETS: Array[String] = [
	"sales_revenue",
	"own_sw_order_rev",
	"own_hw_order_rev",
	"agency_order_rev",
	"other_operating_rev",
	"investing_in",
	"financing_in",
	"ma_operating_income",
]

# 带符号净额桶：账桶里记 `delta` 本身（可正可负）。
const SIGNED_BUCKETS: Array[String] = [
	"non_operating",
]

# 20 个合法桶名 = 上面三类的并集（17 注册键 + 3 个运行时动态桶）。
const BUCKETS: Array[String] = [
	# —— 主营收入与成本 ——
	"sales_revenue",
	"own_sw_order_rev",
	"own_hw_order_rev",
	"agency_order_rev",
	"agency_cogs",
	"sales_cogs",
	"other_operating_rev",
	# —— 费用与税 ——
	"operating_expense",
	"income_tax",
	"property_tax",
	# —— 非经营损益（净额，可正可负）——
	"non_operating",
	# —— 存货 ——
	"inventory_purchase",
	"pilot_stock_transfer",
	# —— 投资与融资 ——
	"investing_in",
	"investing_out",
	"financing_in",
	"financing_out",
	# —— 并购（运行时动态桶，不在 new_month_ledger() 的 17 键内）——
	"ma_operating_income",
	"ma_operating_cost",
	"ma_integration_cost",
]

# 运行时动态追加（不在 new_month_ledger() 里，靠 record_ledger 的 get(bucket,0) 创建）。
const DYNAMIC_BUCKETS: Array[String] = [
	"ma_operating_income",
	"ma_operating_cost",
	"ma_integration_cost",
]


static func is_valid(bucket: String) -> bool:
	return BUCKETS.has(bucket)


static func all() -> Array[String]:
	return BUCKETS.duplicate()


static func declared_count() -> int:
	return DECLARED_KEYS


static func is_dynamic(bucket: String) -> bool:
	return DYNAMIC_BUCKETS.has(bucket)


# 把现金增量 delta 换算成「该桶应记的金额」，复刻存量代码的符号口径。
# 成本桶记正的数量级，收入桶与 non_operating 记 delta 本身。
static func ledger_amount(bucket: String, delta: int) -> int:
	if COST_BUCKETS.has(bucket):
		return absi(delta)
	return delta
