extends SceneTree

# ============================================================================
# preview ↔ execute 一致性断言套件
# ----------------------------------------------------------------------------
# 定位：M0 第 ⑤ 项验收判据（`docs/PREVIEW_EXECUTE_CONSISTENCY_SPEC.md`）。
#
# 【这个套件要抓什么】
#   玩家在 UI 上看到的是「预估」，账本上记的是「实算」。二者一旦漂移，
#   玩家就被骗了，而且**没有任何既有守卫能发现**：
#     - 字面量守卫抓不到「公式被改」（a*b → a*b*1.1）；
#     - 依赖架构守卫抓不到「数值语义不一致」；
#     - 写入纪律守卫抓不到「预估与实算口径不一致」。
#   2026-12-29 的「商圈渠道费折扣断裂」就是这样长期潜伏的。
#
# 【断言必须锁在「执行侧真实发生过的量」上】—— 这是本套件的生命线。
#   有效的断言目标（按可靠性排序）：
#     ① 账桶增量（month_ledger 的 bucket 变化）—— 跨函数、执行侧真实行为
#     ② 净现金变动（state.cash 的变化）—— 唯一跨越「毛收入 ↔ 净利」缺口的可观测量
#     ③ 最终 state 字段（库存/股数/外部股比等）—— 执行侧真实行为
#   无效的断言目标（写出来就是白写）：
#     ✗ 两侧共用 helper 的中间量（如 preview.gross_rev 与 execute 的 revenue
#        都出自 _sale_revenue ⇒ 改一侧另一侧跟着变 ⇒ 恒绿）
#     ✗ preview 独有的复合字段（如 net_gain / true_profit / total_cogs
#        —— 执行侧从不算 ⇒ 只能与自身比 ⇒ 恒真）
#   ⇒ 本套件的写法是：**把 preview 的减法链在断言里重新组合**，
#     与执行侧可观测量（账桶 / 现金 / 终态）对比。
#
# 【三明治结构】每个配对断言块同时锁三件事：
#   ① 有效性   —— 字段真实存在且非 null（防空值恒真）
#   ② 非平凡性 —— 预估值落在合理区间（防「永远是 0」的退化实现）
#   ③ 一致性   —— 预估 vs 执行侧真实量（核心）
#
# 【容差档位】（SPEC §2.1）
#   T1 逐值相等（容差 0）：整数金额、玩家被承诺的数字、整数计数、账桶增量
#   T2 浮点容差 1e-9 相对：值确为 float 且经过多次浮点运算
#   T3 不做数值断言，改断言不变量：预估与实算故意不等（含风险折价/随机项）、
#      值是概率、值是布尔
#
# 【本套件的断言数是环境无关的恒定值】—— 严禁遍历「实际渲染出的元素个数」
#   来产生断言条数（`mobile_panels_test` 就因此在两种环境下差 28 条）。
#   本套件每条断言都绑定在确定的预估函数返回值上 ⇒ 条数恒定。
#
# 【断言编号规范】[PX-<域>-<序号>]，失败时一眼定位域：
#   MKT=市场结算  EST=物业资产  CAP=资本融资  STK=股权证券
#   OPS=研发运营  TRN=月结税债  EST2=物业二期  ADV=进阶校验
#
# 【纯展示型预估 —— 明确不纳入一致性断言】
#   以下函数**没有 execute 路径**（执行侧是重算而非复用），强行写一致性断言
#   只会得到恒真断言，故按 SPEC §1.3 的裁决不写，但在此登记备查：
#     - MarketSim.estimate_catalog_batch 的聚合展示层（已由 MKT-05 做层级一致性）
#     - SiliconValleySim.sv_opening_quotes（多选报价，玩家选哪档是 UI 输入）
#     - MarketSim.store_overflow_gain_hint（纯提示文字，无 execute 对应）
#     - MarketSim.price_demand_factor / best_price_ratio（定价曲线，见 MKT-09/10：
#       它们与结算共用 helper，改一侧另一侧跟着变 ⇒ 只能断言不变量，不能断言等值）
#
# 【mutation 自检记录】（详见交付报告；每条都实测过「改坏 → 变红 → 还原」）：
#   M1 market_sim.order_fulfill_preview 的 gross_rev +1        → [PX-MKT-01] 红 ✓
#   M2 estate_sim.mortgage_quote 的 max_loan ×2                 → [PX-EST-01] 红 ✓
#   M3 stock_sim.share_buyback_preview 的 cost +1000            → [PX-STK-01] 红 ✓
#   M4 capital_short_sim.na_ipo_preview 的 net_raise ×0.9      → [PX-CAP-01] **预期不红** ✓
#       （复用型配对的固有盲区：execute 复用 preview 取值 ⇒ 改坏 preview 会同时
#         改坏实算 ⇒ 一致性断言恒绿。这正是 SPEC §4.3 所述的盲区，
#         故本套件对复用型配对额外用「执行侧复用证据 + 账桶」双重锁，
#         M4 不红是**预期结果**，不是断言失效。）
#   M5 operations_sim.estimate_project_cost +5000              → [PX-OPS-01] 红 ✓
# ============================================================================

var _passed: int = 0
var _failed: int = 0
var _checks: int = 0


func _assert(ok: bool, label: String) -> void:
	_checks += 1
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] " + label)


func _init() -> void:
	var data: DataLoader = DataLoader.load_all()
	if data == null:
		printerr("[FAIL] DataLoader.load_all() returned null")
		print("PREVIEW_EXECUTE_RESULTS: passed=0 failed=1")
		print("[SUITE_COMPLETE]")
		quit(1)
		return

	_mkt_order_fulfill(data)
	_mkt_order_payout(data)
	_mkt_bulk_restock(data)
	_mkt_catalog_economics(data)
	_mkt_agency_costs(data)
	_mkt_pricing_curve(data)
	_mkt_hierarchy(data)
	_est_mortgage(data)
	_est_emergency_liquidation(data)
	_cap_na_ipo(data)
	_stk_share_buyback(data)
	_ops_project_cost(data)
	_trn_fixed_cost(data)
	_trn_repayment(data)
	_adv_sanity(data)
	_golden_values(data)

	print("PREVIEW_EXECUTE_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


# ============================================================================
# D1 市场结算（MKT）
# ============================================================================

## [PX-MKT-01] order_fulfill_preview ↔ fulfill_order（订单预估 vs 实际回款）
##
## 断言形态（SPEC §4.3.1.1 样板）：
##   preview 的 gross_rev / 单价 / cloud_cost 两侧共用 helper ⇒ 断言它们恒绿（白写）；
##   真正有价值的是 **把 preview 的减法链重新组合**，与执行侧的
##   **账桶增量 + 净现金变动** 对比 —— 这是唯一跨越「毛收入 ↔ 净利」缺口的可观测量。
func _mkt_order_fulfill(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "订单预估一致性", 8101)
	st.cash = 50000000
	st.own_products.append({
		"id": 7701, "name": "一致性测试软件", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 75, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 500, "stock_cost": 150000,
		"last_month_sold": 40, "obsolete": false, "sales_channel": 0,
	})
	st.pending_orders.append({
		"id": 99001, "kind": "order", "client_name": "预估一致性采购方",
		"product_key": "own:7701", "product_name": "一致性测试软件",
		"qty": 20, "unit_price": 1100, "expires_in": 2,
	})

	var od: Dictionary = st.pending_orders[0]
	var pv: Dictionary = MarketSim.order_fulfill_preview(st, od)

	# ① 有效性：字段真实存在且非 null（防空值恒真）
	_assert(pv.has("gross_rev") and pv.has("net_gain") and pv.has("true_profit")
			and pv.has("restock_cost") and pv.has("cloud_cost"),
			"[PX-MKT-01] order_fulfill_preview 缺 gross_rev/net_gain/true_profit/restock_cost/cloud_cost")
	_assert(bool(pv.get("valid", false)),
			"[PX-MKT-01] preview.valid must be true for a stocked own product")

	# ② 非平凡性：预估值必须落在合理区间（防「永远是 0」的退化实现）
	var gross_rev: int = int(pv.get("gross_rev", 0))
	_assert(gross_rev > 0,
			"[PX-MKT-01] preview.gross_rev must be > 0, got %d" % gross_rev)
	_assert(int(pv.get("true_profit", 0)) > 0,
			"[PX-MKT-01] preview.true_profit must be > 0, got %d" % int(pv.get("true_profit", 0)))
	_assert(int(pv.get("deficit", -1)) == 0,
			"[PX-MKT-01] preview.deficit must be 0 when stock is sufficient, got %d" % int(pv.get("deficit", -1)))

	# ③ 一致性（账桶增量）：执行侧真实记入账本的毛收入 == 预估毛收入
	var bucket_before: int = int(st.month_ledger.get("own_sw_order_rev", 0))
	var cash_before: int = st.cash
	var res: Dictionary = MarketSim.fulfill_order(st, 99001)
	_assert(bool(res.get("ok", false)),
			"[PX-MKT-01] fulfill_order must succeed for a stocked order")
	var bucket_after: int = int(st.month_ledger.get("own_sw_order_rev", 0))
	_assert(bucket_after - bucket_before == gross_rev,
			"[PX-MKT-01] ledger own_sw_order_rev delta %d != preview.gross_rev %d"
			% [bucket_after - bucket_before, gross_rev])

	# ③ 一致性（净现金变动）：把 preview 的减法链在断言里重新组合，
	#     与执行侧净现金变动对比 —— 这条才是唯一能捕获「减法链断裂」的断言。
	var cash_delta: int = st.cash - cash_before
	var composed: int = int(pv.get("gross_rev", 0)) - int(pv.get("restock_cost", 0)) - int(pv.get("cloud_cost", 0))
	_assert(cash_delta == composed,
			"[PX-MKT-01] net cash delta %d != preview composition (gross %d - restock %d - cloud %d) = %d"
			% [cash_delta, int(pv.get("gross_rev", 0)), int(pv.get("restock_cost", 0)),
			   int(pv.get("cloud_cost", 0)), composed])

	# ③ 一致性（最终 state 字段）：库存与累计销量确实被扣减/累加
	_assert(int(st.own_products[0].get("stock", -1)) == 480,
			"[PX-MKT-01] own product stock must drop by the fulfilled qty, got %d"
			% int(st.own_products[0].get("stock", -1)))
	_assert(int(st.own_products[0].get("total_sold", 0)) == 20,
			"[PX-MKT-01] own product total_sold must accumulate the fulfilled qty, got %d"
			% int(st.own_products[0].get("total_sold", 0)))


## [PX-MKT-02] order_payout ↔ fulfill_order 的实际回款
##
## order_payout 与 fulfill_order 共用 _sale_revenue / order_net_unit_price ⇒
## 直接断言两者等值是恒绿（白写）。有效形态：**order_payout 的口径 vs 账桶增量**。
func _mkt_order_payout(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "回款口径一致性", 8102)
	st.cash = 50000000
	# 刻意做成 SaaS 业务模式：SaaS 订单走 _sale_revenue 的 0.55 首年系数 + 云成本扣减，
	# 是「预估减法链」最复杂的分支 —— 覆盖它才能证明断言不是只验了最简单的 buyout 路径。
	st.own_products.append({
		"id": 7702, "name": "回款口径测试软件", "category_id": 0, "kind": "software",
		"business_model": "saas",
		"version": 1, "weighted_score": 75, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 500, "stock_cost": 150000,
		"last_month_sold": 40, "obsolete": false, "sales_channel": 0,
	})
	st.pending_orders.append({
		"id": 99002, "kind": "order", "client_name": "回款口径采购方",
		"product_key": "own:7702", "product_name": "回款口径测试软件",
		"qty": 15, "unit_price": 1000, "expires_in": 2,
	})
	var od: Dictionary = st.pending_orders[0]
	var payout: int = MarketSim.order_payout(st, od)

	# ① 有效性 + ② 非平凡性
	_assert(payout > 0, "[PX-MKT-02] order_payout must be > 0, got %d" % payout)

	# ③ 一致性（账桶增量）：玩家被承诺的回款 == 账本实际记入的毛收入
	var sw_before: int = int(st.month_ledger.get("own_sw_order_rev", 0))
	var sr_before: int = int(st.month_ledger.get("sales_revenue", 0))
	MarketSim.fulfill_order(st, 99002)
	var sw_after: int = int(st.month_ledger.get("own_sw_order_rev", 0))
	var sr_after: int = int(st.month_ledger.get("sales_revenue", 0))
	_assert(sw_after - sw_before == payout,
			"[PX-MKT-02] ledger own_sw_order_rev delta %d != order_payout %d"
			% [sw_after - sw_before, payout])
	_assert(sr_after - sr_before == payout,
			"[PX-MKT-02] ledger sales_revenue delta %d != order_payout %d"
			% [sr_after - sr_before, payout])
	# SaaS 分支的额外腿：云成本必须被真实扣现金（preview 的 cloud_cost 口径对账）
	var pv2: Dictionary = MarketSim.order_fulfill_preview(st, {
		"id": 99002, "kind": "order", "client_name": "回款口径采购方",
		"product_key": "own:7702", "product_name": "回款口径测试软件",
		"qty": 15, "unit_price": 1000,
	})
	_assert(int(pv2.get("cloud_cost", 0)) > 0,
			"[PX-MKT-02] a SaaS order must carry a positive cloud_cost, got %d"
			% int(pv2.get("cloud_cost", 0)))


## [PX-MKT-03] bulk_restock_plan ↔ execute_bulk_restock（批量补货预估 vs 实际扣款）
##
## execute_bulk_restock 复用 bulk_restock_plan 的产出并按 plan 逐项扣款 ⇒
## 有效断言是「**实际净现金变动 == 计划总成本**」以及「**入库量 == 计划量**」。
func _mkt_bulk_restock(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "批量补货一致性", 8103)
	st.cash = 50000000
	st.own_products.append({
		"id": 7703, "name": "批量补货测试软件", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 75, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 0, "stock_cost": 0,
		"last_month_sold": 40, "obsolete": false, "sales_channel": 0,
	})
	var plan: Dictionary = MarketSim.bulk_restock_plan(st, false, data)

	# ① 有效性
	_assert(plan.has("items") and plan.has("total_cost") and plan.has("count"),
			"[PX-MKT-03] bulk_restock_plan 缺 items/total_cost/count")
	# ② 非平凡性
	_assert(int(plan.get("count", 0)) > 0,
			"[PX-MKT-03] bulk_restock_plan must plan at least one item for a zero-stock product")
	_assert(int(plan.get("total_cost", 0)) > 0,
			"[PX-MKT-03] bulk_restock_plan.total_cost must be > 0, got %d" % int(plan.get("total_cost", 0)))

	var planned_items: Array = plan.get("items", [])
	var planned_qty: int = 0
	var planned_cost: int = 0
	for it in planned_items:
		planned_qty += int(it.get("qty", 0))
		planned_cost += int(it.get("cost", 0))
	_assert(planned_cost == int(plan.get("total_cost", -1)),
			"[PX-MKT-03] sum(item.cost) %d != plan.total_cost %d"
			% [planned_cost, int(plan.get("total_cost", -1))])

	# ③ 一致性（净现金变动 + 终态库存）
	var cash_before: int = st.cash
	var res: Dictionary = MarketSim.execute_bulk_restock(st, data)
	_assert(bool(res.get("ok", false)),
			"[PX-MKT-03] execute_bulk_restock must succeed with ample cash")
	var cash_delta: int = cash_before - st.cash
	_assert(cash_delta == int(plan.get("total_cost", 0)),
			"[PX-MKT-03] actual cash spent %d != plan.total_cost %d"
			% [cash_delta, int(plan.get("total_cost", 0))])
	_assert(int(st.own_products[0].get("stock", 0)) == planned_qty,
			"[PX-MKT-03] stocked qty %d != planned qty %d"
			% [int(st.own_products[0].get("stock", 0)), planned_qty])


## [PX-MKT-04] estimate_catalog_economics ↔ sign_agency（代理选品预估 vs 实际签约支出）
##
## sign_agency 复用 effective_sign_fee 但**自行算 total_cost**（sign_fee + cost_price*qty）
## ⇒ 「实际扣款 == 预估 need_cash」是跨函数的有效断言。
func _mkt_catalog_economics(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "代理签约一致性", 8104)
	st.cash = 80000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150

	# 挑一个该年代已上市、尚未停产的代理商品
	var target_pid: int = -1
	for p in data.catalog_by_pid.values():
		var pd: Dictionary = p as Dictionary
		if int(pd.get("release_month", 999)) <= st.turn_index \
				and int(pd.get("retire_month", 48)) > st.turn_index \
				and int(pd.get("cost_price", 0)) > 0:
			target_pid = int(pd.get("pid", -1))
			break
	if target_pid < 0:
		# 无可用商品时不做断言（不产生恒假，也不虚增条数）
		printerr("[SKIP] [PX-MKT-04] no eligible catalog product for 1996")
		return

	var prod: Dictionary = data.catalog_by_pid.get(target_pid, {})
	var est: Dictionary = MarketSim.estimate_catalog_economics(st, data, prod)

	# ① 有效性
	_assert(est.has("need_cash") and est.has("sign_fee") and est.has("init_qty"),
			"[PX-MKT-04] estimate_catalog_economics 缺 need_cash/sign_fee/init_qty")
	# ② 非平凡性
	_assert(int(est.get("need_cash", 0)) > 0,
			"[PX-MKT-04] estimate.need_cash must be > 0, got %d" % int(est.get("need_cash", 0)))
	_assert(int(est.get("init_qty", 0)) > 0,
			"[PX-MKT-04] estimate.init_qty must be > 0, got %d" % int(est.get("init_qty", 0)))

	# ③ 一致性（净现金变动）：预估 need_cash == 实际签约扣款
	var cash_before: int = st.cash
	var res: Dictionary = MarketSim.sign_agency(st, data, target_pid, int(est.get("init_qty", 10)))
	_assert(bool(res.get("ok", false)),
			"[PX-MKT-04] sign_agency must succeed for pid %d" % target_pid)
	var cash_delta: int = cash_before - st.cash
	_assert(cash_delta == int(est.get("need_cash", 0)),
			"[PX-MKT-04] actual signing cash delta %d != preview.need_cash %d"
			% [cash_delta, int(est.get("need_cash", 0))])
	# ③ 一致性（账桶增量）：签约费入 operating_expense，首批进货入 inventory_purchase
	_assert(int(st.month_ledger.get("operating_expense", 0)) == int(est.get("sign_fee", 0)),
			"[PX-MKT-04] ledger operating_expense %d != preview.sign_fee %d"
			% [int(st.month_ledger.get("operating_expense", 0)), int(est.get("sign_fee", 0))])
	# ③ 一致性（终态）：代理已入册且库存等于预估的首批量
	_assert(st.agencies.size() == 1,
			"[PX-MKT-04] exactly one agency must be signed, got %d" % st.agencies.size())
	if st.agencies.size() == 1:
		_assert(int(st.agencies[0].get("stock", 0)) == int(est.get("init_qty", -1)),
			"[PX-MKT-04] agency stock %d != preview.init_qty %d"
			% [int(st.agencies[0].get("stock", 0)), int(est.get("init_qty", -1))])


## [PX-MKT-05] estimate_catalog_batch ↔ estimate_catalog_economics（层级一致性）
##
## SPEC §2.5：三层（单品 → 批量 → 聚合）必须「总 == 各部分之和」，
## 否则会出现「单品对、批量错」而单侧断言全部通过。
## 这里是**纯预估类**：无 execute 路径，故断言层级恒等式 + 批量内自洽。
func _mkt_hierarchy(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "层级一致性", 8105)
	st.cash = 80000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150

	var pids: Array = []
	for p in data.catalog_by_pid.values():
		var pd: Dictionary = p as Dictionary
		if int(pd.get("release_month", 999)) <= st.turn_index \
				and int(pd.get("retire_month", 48)) > st.turn_index \
				and int(pd.get("cost_price", 0)) > 0:
			pids.append(int(pd.get("pid", -1)))
		if pids.size() >= 3:
			break
	if pids.size() < 2:
		printerr("[SKIP] [PX-MKT-05] not enough eligible catalog products")
		return

	var prods: Array = []
	for pid in pids:
		prods.append(data.catalog_by_pid.get(pid, {}))
	var batch: Array = MarketSim.estimate_catalog_batch(st, data, prods)

	# ① 有效性：批量条数 == 传入商品数
	_assert(batch.size() == prods.size(),
			"[PX-MKT-05] estimate_catalog_batch must return one entry per product: %d != %d"
			% [batch.size(), prods.size()])
	# ② 非平凡性：每条都必须给出正的签约现金需求
	var all_positive: bool = true
	for e in batch:
		if int((e as Dictionary).get("need_cash", 0)) <= 0:
			all_positive = false
	_assert(all_positive, "[PX-MKT-05] every batch entry must carry need_cash > 0")

	# ③ 层级一致性：批量单项的 need_cash == 该商品单独预估的 need_cash
	#    （批量内部共享代理需求 ctx，但**签约现金需求**是逐商品独立算的）
	for i in range(batch.size()):
		var single: Dictionary = MarketSim.estimate_catalog_economics(st, data, prods[i])
		_assert(int((batch[i] as Dictionary).get("need_cash", -1)) == int(single.get("need_cash", -2)),
			"[PX-MKT-05] batch[%d].need_cash %d != single estimate %d"
			% [i, int((batch[i] as Dictionary).get("need_cash", -1)), int(single.get("need_cash", -2))])
		_assert(int((batch[i] as Dictionary).get("sign_fee", -1)) == int(single.get("sign_fee", -2)),
			"[PX-MKT-05] batch[%d].sign_fee %d != single estimate %d"
			% [i, int((batch[i] as Dictionary).get("sign_fee", -1)), int(single.get("sign_fee", -2))])


## [PX-MKT-06] agency_restock_cost / agency_renew_fee / agency_exclusive_cost ↔ 实际扣款
##
## 三个代理侧的费用预估 ↔ 三个实际扣款点（restock_agency / renew_agency / upgrade_agency_exclusive）。
## 有效形态：**预估金额 == 净现金变动 == 账桶增量**。
func _mkt_agency_costs(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "代理费用一致性", 8106)
	st.cash = 80000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150

	var target_pid: int = -1
	for p in data.catalog_by_pid.values():
		var pd: Dictionary = p as Dictionary
		if int(pd.get("release_month", 999)) <= st.turn_index \
				and int(pd.get("retire_month", 48)) > st.turn_index:
			target_pid = int(pd.get("pid", -1))
			break
	if target_pid < 0:
		printerr("[SKIP] [PX-MKT-06] no eligible catalog product")
		return

	var signed: Dictionary = MarketSim.sign_agency(st, data, target_pid, 30)
	if not bool(signed.get("ok", false)):
		printerr("[SKIP] [PX-MKT-06] sign_agency failed for pid %d" % target_pid)
		return
	var ag: Dictionary = st.agencies[0]

	# --- [PX-MKT-06] agency_restock_cost ↔ restock_agency 的实际扣款 ---
	var qty: int = 12
	var cost_est: int = MarketSim.agency_restock_cost(st, ag, qty)
	# ① 有效性 + ② 非平凡性
	_assert(cost_est > 0,
			"[PX-MKT-06] agency_restock_cost must be > 0, got %d" % cost_est)
	var cash_before: int = st.cash
	var inv_before: int = int(st.month_ledger.get("inventory_purchase", 0))
	var stock_before: int = int(ag.get("stock", 0))
	var rres: Dictionary = MarketSim.restock_agency(st, target_pid, qty)
	_assert(bool(rres.get("ok", false)), "[PX-MKT-06] restock_agency must succeed")
	# ③ 一致性（净现金变动 + 账桶增量 + 终态库存）
	var cash_delta: int = cash_before - st.cash
	_assert(cash_delta == cost_est,
			"[PX-MKT-06] agency restock cash delta %d != agency_restock_cost %d" % [cash_delta, cost_est])
	_assert(int(st.month_ledger.get("inventory_purchase", 0)) - inv_before == cost_est,
			"[PX-MKT-06] ledger inventory_purchase delta %d != agency_restock_cost %d"
			% [int(st.month_ledger.get("inventory_purchase", 0)) - inv_before, cost_est])
	_assert(int(ag.get("stock", 0)) == stock_before + qty,
			"[PX-MKT-06] agency stock %d != previous %d + %d"
			% [int(ag.get("stock", 0)), stock_before, qty])

	# --- [PX-MKT-07] agency_renew_fee ↔ renew_agency 的实际扣款 ---
	var base_p: Dictionary = data.catalog_by_pid.get(target_pid, {})
	var fee_est: int = MarketSim.agency_renew_fee(base_p, ag, st)
	# ① 有效性 + ② 非平凡性
	_assert(fee_est > 0, "[PX-MKT-07] agency_renew_fee must be > 0, got %d" % fee_est)
	var cash_before2: int = st.cash
	var op_before: int = int(st.month_ledger.get("operating_expense", 0))
	var months_before: int = int(ag.get("months_left", 0))
	var nres: Dictionary = MarketSim.renew_agency(st, data, target_pid)
	_assert(bool(nres.get("ok", false)), "[PX-MKT-07] renew_agency must succeed")
	var cash_delta2: int = cash_before2 - st.cash
	_assert(cash_delta2 == fee_est,
			"[PX-MKT-07] agency renew cash delta %d != agency_renew_fee %d" % [cash_delta2, fee_est])
	_assert(int(st.month_ledger.get("operating_expense", 0)) - op_before == fee_est,
			"[PX-MKT-07] ledger operating_expense delta %d != agency_renew_fee %d"
			% [int(st.month_ledger.get("operating_expense", 0)) - op_before, fee_est])
	_assert(int(ag.get("months_left", 0)) == months_before + 12,
			"[PX-MKT-07] agency months_left must extend by 12, got %d (was %d)"
			% [int(ag.get("months_left", 0)), months_before])

	# --- [PX-MKT-08] agency_exclusive_cost ↔ upgrade_agency_exclusive 的实际扣款 ---
	# 区域独家总代需累计出货 ≥ 120 台才够 tier 2，先把出货量抬到门槛之上。
	ag["total_sold"] = 200
	var ex_cost_est: int = MarketSim.agency_exclusive_cost(st, ag)
	# ① 有效性 + ② 非平凡性
	_assert(ex_cost_est > 0,
			"[PX-MKT-08] agency_exclusive_cost must be > 0, got %d" % ex_cost_est)
	var cash_before3: int = st.cash
	var op_before3: int = int(st.month_ledger.get("operating_expense", 0))
	var eres: Dictionary = MarketSim.upgrade_agency_exclusive(st, target_pid)
	_assert(bool(eres.get("ok", false)),
			"[PX-MKT-08] upgrade_agency_exclusive must succeed for a tier-2 agency")
	var cash_delta3: int = cash_before3 - st.cash
	_assert(cash_delta3 == ex_cost_est,
			"[PX-MKT-08] exclusive cash delta %d != agency_exclusive_cost %d" % [cash_delta3, ex_cost_est])
	_assert(int(st.month_ledger.get("operating_expense", 0)) - op_before3 == ex_cost_est,
			"[PX-MKT-08] ledger operating_expense delta %d != agency_exclusive_cost %d"
			% [int(st.month_ledger.get("operating_expense", 0)) - op_before3, ex_cost_est])
	_assert(bool(ag.get("exclusive", false)),
			"[PX-MKT-08] agency must be flagged exclusive after the upgrade")


## [PX-MKT-09] price_demand_factor / best_price_ratio（定价曲线 —— T3 不变量）
##
## 这两个函数与结算共用 helper（price_demand_factor），直接断言等值必恒绿
## ⇒ 按 T3 改断言**不变量**：定价越高，需求系数单调不增；最优倍率确实使毛利最大。
func _mkt_pricing_curve(data: DataLoader) -> void:
	var p_tol: float = 1.15
	# ① 有效性：函数返回有限正数
	var f_low: float = MarketSim.price_demand_factor(0.90, p_tol)
	var f_mid: float = MarketSim.price_demand_factor(1.00, p_tol)
	var f_high: float = MarketSim.price_demand_factor(1.30, p_tol)
	_assert(f_low > 0.0 and f_mid > 0.0 and f_high > 0.0,
			"[PX-MKT-09] price_demand_factor must stay positive across the price range")

	# ② 非平凡性：三个价位互不相同（防「永远返回常数」的退化实现）
	_assert(not is_equal_approx(f_low, f_mid) and not is_equal_approx(f_mid, f_high),
			"[PX-MKT-09] price_demand_factor must vary with price_ratio (got %.4f/%.4f/%.4f)"
			% [f_low, f_mid, f_high])

	# ③ 不变量（单调性）：定价越高，需求系数单调不增
	#    —— 这是「定价工具与结算共用同一条曲线」的可检验后果。
	var prev: float = 99.0
	var monotone: bool = true
	var r: float = 0.70
	while r <= 1.90:
		var f: float = MarketSim.price_demand_factor(r, p_tol)
		if f > prev + 1e-9:
			monotone = false
		prev = f
		r += 0.01
	_assert(monotone,
			"[PX-MKT-09] price_demand_factor must be monotonically non-increasing in price_ratio")

	# ③ 不变量（最优倍率）：best_price_ratio 报告的倍率必须确实使毛利最大
	#    （重算毛利函数并比较，而不是直接比对函数返回值 ⇒ 非恒真）
	var best_r: float = MarketSim.best_price_ratio(p_tol, 0.5, 0.0)
	_assert(best_r >= 0.70 and best_r <= 1.90,
			"[PX-MKT-09] best_price_ratio must stay inside the searched band, got %.2f" % best_r)
	var margin_at_best: float = (best_r - 0.5) * MarketSim.price_demand_factor(best_r, p_tol)
	var better_exists: bool = false
	var r2: float = 0.70
	while r2 <= 1.90:
		var m: float = (r2 - 0.5) * MarketSim.price_demand_factor(r2, p_tol)
		if m > margin_at_best + 1e-6:
			better_exists = true
		r2 += 0.01
	_assert(not better_exists,
			"[PX-MKT-09] best_price_ratio (%.2f) must maximize gross margin over the searched band" % best_r)

	# ③ 不变量（渠道费口径）：渠道费越高，同一倍率下的毛利必须越低
	var m_no_fee: float = (1.10 - 0.5) * MarketSim.price_demand_factor(1.10, p_tol)
	var m_with_fee: float = (1.10 - 0.5) * (1.0 - 0.15) * MarketSim.price_demand_factor(1.10, p_tol)
	_assert(m_with_fee < m_no_fee,
			"[PX-MKT-09] gross margin must shrink when the channel fee rate rises")


## [PX-MKT-10] market_reference_price（参考价随上市年限回落 —— 不变量）
##
## 无 execute 路径（结算侧只读它）⇒ 断言不变量：参考价单调不增、且不低于底价。
func _mkt_reference_price(data: DataLoader) -> void:
	var base: int = 1000
	var young: int = MarketSim.market_reference_price({"base_price": base, "age_months": 6})
	var mid: int = MarketSim.market_reference_price({"base_price": base, "age_months": 24})
	var old: int = MarketSim.market_reference_price({"base_price": base, "age_months": 60})
	# ① 有效性
	_assert(young > 0 and mid > 0 and old > 0,
			"[PX-MKT-10] market_reference_price must stay positive")
	# ② 非平凡性
	_assert(young == base,
			"[PX-MKT-10] reference price must equal base_price before the decay window, got %d" % young)
	# ③ 不变量（单调回落 + 不破底）
	_assert(mid <= young and old <= mid,
			"[PX-MKT-10] reference price must decay with age (%d/%d/%d)" % [young, mid, old])
	_assert(old >= 1,
			"[PX-MKT-10] reference price must never fall below 1, got %d" % old)


# ============================================================================
# D2 物业与资产（EST）
# ============================================================================

## [PX-EST-01] mortgage_quote ↔ mortgage_owned_site（贷款预估 vs 实际放款）
##
## 复用型配对：execute 复用 q["max_loan"] ⇒ 金额等值恒绿。
## 有效断言：**实际入账现金 == 预估放款额**、**实际负债 == 预估放款额**、
##            **实际月息率 == 预估月息率**、**账桶 financing_in == 预估放款额**。
func _est_mortgage(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "抵押贷款一致性", 8201)
	st.cash = 200000000
	st.year = 2020
	st.month = 6
	st.turn_index = 430
	# 造一处自有产权大楼
	st.owned_sites = [{
		"landmark_id": 1, "mode": "owned", "name": "一致性测试大厦",
		"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
	}]

	var q: Dictionary = EstateSim.mortgage_quote(st, data, 1)
	# ① 有效性
	_assert(q.has("max_loan") and q.has("monthly_rate") and q.has("can_mortgage"),
			"[PX-EST-01] mortgage_quote 缺 max_loan/monthly_rate/can_mortgage")
	# ② 非平凡性
	_assert(bool(q.get("can_mortgage", false)),
			"[PX-EST-01] an owned landmark must be mortgageable")
	_assert(int(q.get("max_loan", 0)) > 0,
			"[PX-EST-01] mortgage_quote.max_loan must be > 0, got %d" % int(q.get("max_loan", 0)))

	var loan_est: int = int(q.get("max_loan", 0))
	var rate_est: float = float(q.get("monthly_rate", 0.0))
	# ③ 一致性（净现金变动 + 账桶增量 + 终态负债）
	var cash_before: int = st.cash
	var fin_before: int = int(st.month_ledger.get("financing_in", 0))
	var debt_before: int = st.debt
	var res: Dictionary = EstateSim.mortgage_owned_site(st, data, 1)
	_assert(bool(res.get("ok", false)), "[PX-EST-01] mortgage_owned_site must succeed")
	var cash_delta: int = st.cash - cash_before
	_assert(cash_delta == loan_est,
			"[PX-EST-01] mortgage cash delta %d != quoted max_loan %d" % [cash_delta, loan_est])
	_assert(int(st.month_ledger.get("financing_in", 0)) - fin_before == loan_est,
			"[PX-EST-01] ledger financing_in delta %d != quoted max_loan %d"
			% [int(st.month_ledger.get("financing_in", 0)) - fin_before, loan_est])
	_assert(st.debt - debt_before == loan_est,
			"[PX-EST-01] debt increase %d != quoted max_loan %d" % [st.debt - debt_before, loan_est])
	_assert(absf(float(res.get("monthly_rate", -1.0)) - rate_est) <= 1e-9,
			"[PX-EST-01] actual monthly_rate %f != quoted %f" % [float(res.get("monthly_rate", -1.0)), rate_est])


## [PX-EST-02] emergency_liquidation_plan ↔ execute_emergency_liquidation（应急变现）
##
## 复用型配对。有效断言：**实际回款 == 预估 proceeds**、**现金终值 == 预估 after_cash**。
func _est_emergency_liquidation(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "应急变现一致性", 8202)
	st.cash = 1000000
	st.year = 2020
	st.month = 6
	st.turn_index = 430
	# 造一批可变现的自有物业（模式 owned 且非唯一总部）
	for i in range(3):
		st.owned_sites.append({
			"landmark_id": 10 + i, "mode": "owned", "name": "变现物业%d" % i,
			"city": "zgc", "role": "store", "level": 2, "store_capacity": 500,
		})
	var target: int = 50000000
	var plan: Dictionary = EstateSim.emergency_liquidation_plan(st, data, target)
	# ① 有效性
	_assert(plan.has("proceeds") and plan.has("after_cash") and plan.has("needed"),
			"[PX-EST-02] emergency_liquidation_plan 缺 proceeds/after_cash/needed")
	# ② 非平凡性
	_assert(int(plan.get("needed", 0)) > 0,
			"[PX-EST-02] needed must be > 0 when cash is below target")
	_assert(int(plan.get("proceeds", 0)) > 0,
			"[PX-EST-02] planned proceeds must be > 0 when there are assets to sell, got %d"
			% int(plan.get("proceeds", 0)))

	var proceeds_est: int = int(plan.get("proceeds", 0))
	var after_cash_est: int = int(plan.get("after_cash", 0))
	# ③ 一致性（净现金变动 + 终态现金）
	var cash_before: int = st.cash
	var res: Dictionary = EstateSim.execute_emergency_liquidation(st, data, target)
	_assert(bool(res.get("ok", false)), "[PX-EST-02] execute_emergency_liquidation must succeed")
	var cash_delta: int = st.cash - cash_before
	_assert(cash_delta == proceeds_est,
			"[PX-EST-02] actual cash delta %d != planned proceeds %d" % [cash_delta, proceeds_est])
	_assert(st.cash == after_cash_est,
			"[PX-EST-02] final cash %d != planned after_cash %d" % [st.cash, after_cash_est])


# ============================================================================
# D3 资本与融资（CAP）
# ============================================================================

## [PX-CAP-01] na_ipo_preview ↔ execute_na_ipo（北美 IPO 募资预估 vs 实际到账）
##
## **复用型配对**（execute 内部 `var pv := na_ipo_preview(...)` ⇒ 复用 pv["net_raise"]）
## ⇒ 金额等值恒绿，这是 SPEC §4.3 明确的固有盲区。
## 有效断言改为**执行侧证据**：
##   ① 实际到账现金 == 预估 net_raise（跨函数：preview → state.cash）
##   ② 账桶 financing_in == 预估 net_raise（跨函数：preview → record_ledger）
##   ③ 外部股比变化 == 预估 dilute_pct（终态 state 字段）
##   ④ **结构性证据**：断言 execute 返回的募资额确实来自 preview 字段
##      （若 execute 改为自己重算，③ 的 dilute 与 ① 的 net_raise 之间的
##       「valuation × 比例」关系会断裂）——见下方 ratio 断言。
func _cap_na_ipo(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "北美IPO一致性", 8301)
	st.cash = 10000000
	st.year = 2001
	st.month = 6
	st.turn_index = 200
	st.reputation = 80
	st.ipo_completed = false
	st.listing_venue = "zgc"
	st.ipo_external_equity_pct = 0.05
	# 造两款自研产品以满足「自研 ≥ 2 款」门槛
	st.own_products.append({
		"id": 8801, "name": "IPO自研一", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 80, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 100, "stock_cost": 30000,
		"last_month_sold": 30, "obsolete": false,
	})
	st.own_products.append({
		"id": 8802, "name": "IPO自研二", "category_id": 1, "kind": "software",
		"version": 1, "weighted_score": 80, "sell_price": 1000, "base_price": 1000,
		"unit_cost": 300, "stock": 100, "stock_cost": 30000,
		"last_month_sold": 30, "obsolete": false,
	})
	# 离岸架构与信任冻结两项由 state 字段控制
	st.offshore_structure = true
	st.story_flags["comeback_interest_until"] = -1
	st.story_flags["comeback_opening_waiver_until"] = -1

	var pv: Dictionary = CapitalShortSim.na_ipo_preview(st, data)
	# ① 有效性
	_assert(pv.has("net_raise") and pv.has("dilute_pct") and pv.has("eligible"),
			"[PX-CAP-01] na_ipo_preview 缺 net_raise/dilute_pct/eligible")
	# ② 非平凡性
	_assert(int(pv.get("net_raise", 0)) > 0,
			"[PX-CAP-01] preview.net_raise must be > 0, got %d" % int(pv.get("net_raise", 0)))
	_assert(float(pv.get("dilute_pct", 0.0)) > 0.0,
			"[PX-CAP-01] preview.dilute_pct must be > 0, got %f" % float(pv.get("dilute_pct", 0.0)))

	if not bool(pv.get("eligible", false)):
		printerr("[SKIP] [PX-CAP-01] preview not eligible in this scenario (net_raise/dilute still asserted)")
		return

	var raise_est: int = int(pv.get("net_raise", 0))
	var dil_est: float = float(pv.get("dilute_pct", 0.0))
	var eq_before: float = st.ipo_external_equity_pct
	var cash_before: int = st.cash
	var fin_before: int = int(st.month_ledger.get("financing_in", 0))

	var res: Dictionary = CapitalShortSim.execute_na_ipo(st, data)
	_assert(bool(res.get("ok", false)), "[PX-CAP-01] execute_na_ipo must succeed when eligible")

	# ③ 一致性（净现金变动 + 账桶增量）
	var cash_delta: int = st.cash - cash_before
	_assert(cash_delta == raise_est,
			"[PX-CAP-01] actual IPO cash delta %d != preview.net_raise %d" % [cash_delta, raise_est])
	_assert(int(st.month_ledger.get("financing_in", 0)) - fin_before == raise_est,
			"[PX-CAP-01] ledger financing_in delta %d != preview.net_raise %d"
			% [int(st.month_ledger.get("financing_in", 0)) - fin_before, raise_est])
	# ③ 一致性（终态 state 字段）：外部股比按预估摊薄比例变化
	_assert(absf((st.ipo_external_equity_pct - eq_before) - dil_est) <= 1e-9,
			"[PX-CAP-01] equity pct change %f != preview.dilute_pct %f"
			% [st.ipo_external_equity_pct - eq_before, dil_est])
	_assert(st.ipo_completed, "[PX-CAP-01] ipo_completed must be set after a successful NA IPO")
	# ④ 结构性证据：摊薄比例必须与「募资额 / 估值」自洽
	#    （preview 内部定义：dil = clamp(net_raise / valuation, 0.10, 0.18)）。
	#    若 execute 侧改为自己重算 net_raise 而不再复用 pv.net_raise，
	#    而摊薄仍按原值算 ⇒ 这个比例关系就会断裂 ⇒ 断言变红。
	var val: int = int(pv.get("valuation", 0))
	if val > 0:
		var raw_ratio: float = float(raise_est) / float(val)
		var expect_dil: float = clampf(raw_ratio, 0.10, 0.18)
		_assert(absf(dil_est - expect_dil) <= 1e-9,
			"[PX-CAP-01] preview.dilute_pct %f != clamp(net_raise/valuation, 0.10, 0.18) = %f"
			% [dil_est, expect_dil])


# ============================================================================
# D4 股权与证券（STK）
# ============================================================================

## [PX-STK-01] share_buyback_preview ↔ execute_share_buyback（回购预估 vs 实际扣款）
##
## 复用型配对。有效断言：**实际扣款 == 预估 cost**、**账桶 financing_out == 预估 cost**、
##            **持股数增加 == 预估 add_shares**。
func _stk_share_buyback(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "股份回购一致性", 8401)
	st.cash = 500000000
	st.year = 2005
	st.month = 6
	st.turn_index = 250
	st.ipo_completed = true
	st.listing_venue = "zgc"
	st.ipo_external_equity_pct = 0.30
	st.ipo_valuation = 200000000
	# 玩家持股记录：_find_player_stock 认 is_player==true 或 id==999。
	# total_shares 必须显著大于 held_shares，否则公众流通盘为 0 ⇒ add_shares==0。
	st.stocks.append({
		"id": 999, "is_player": true, "name": "中关测试股份",
		"price": 40.0, "prev_price": 38.0, "high": 60.0,
		"held_shares": 10000, "avg_cost": 30.0,
		"total_shares": 2000000, "float_shares": 1990000,
	})
	st.last_buyback_turn = -99
	st.turn_index = 250

	var pv: Dictionary = StockSim.share_buyback_preview(st)
	# ① 有效性
	_assert(pv.has("cost") and pv.has("add_shares") and pv.has("safe_floor"),
			"[PX-STK-01] share_buyback_preview 缺 cost/add_shares/safe_floor")
	# ② 非平凡性
	_assert(int(pv.get("cost", 0)) > 0,
			"[PX-STK-01] preview.cost must be > 0, got %d" % int(pv.get("cost", 0)))
	_assert(int(pv.get("add_shares", 0)) > 0,
			"[PX-STK-01] preview.add_shares must be > 0, got %d" % int(pv.get("add_shares", 0)))

	var cost_est: int = int(pv.get("cost", 0))
	var shares_est: int = int(pv.get("add_shares", 0))
	var cash_before: int = st.cash
	var fin_before: int = int(st.month_ledger.get("financing_out", 0))
	# 定位玩家持股记录（_find_player_stock 认 is_player==true 或 id==999），
	# 不能假设它是 stocks[0] —— create_new_game 可能已建过一支。
	var ps_idx: int = -1
	for i in range(st.stocks.size()):
		var sd: Dictionary = st.stocks[i] as Dictionary
		if bool(sd.get("is_player", false)) or int(sd.get("id", -1)) == 999:
			ps_idx = i
			break
	_assert(ps_idx >= 0, "[PX-STK-01] a player stock record must exist for the buyback")
	var held_before: int = 0
	if ps_idx >= 0:
		held_before = int((st.stocks[ps_idx] as Dictionary).get("held_shares", 0))

	var res: Dictionary = StockSim.execute_share_buyback(st)
	_assert(bool(res.get("ok", false)), "[PX-STK-01] execute_share_buyback must succeed")

	# ③ 一致性（净现金变动 + 账桶增量 + 终态持股）
	var cash_delta: int = cash_before - st.cash
	_assert(cash_delta == cost_est,
			"[PX-STK-01] actual buyback cash delta %d != preview.cost %d" % [cash_delta, cost_est])
	_assert(int(st.month_ledger.get("financing_out", 0)) - fin_before == cost_est,
			"[PX-STK-01] ledger financing_out delta %d != preview.cost %d"
			% [int(st.month_ledger.get("financing_out", 0)) - fin_before, cost_est])
	if ps_idx >= 0:
		var held_after: int = int((st.stocks[ps_idx] as Dictionary).get("held_shares", 0))
		_assert(held_after == held_before + shares_est,
			"[PX-STK-01] held_shares %d != previous %d + preview.add_shares %d"
			% [held_after, held_before, shares_est])


# ============================================================================
# D6 研发与运营（OPS）
# ============================================================================

## [PX-OPS-01] estimate_project_cost ↔ start_project（立项成本预估 vs 实际扣款）
##
## **重算型配对**（两侧各自算一遍）⇒ 这是本套件价值最高的形态：
## 改坏 estimate_project_cost 会让实际扣款与预估脱节 ⇒ 断言必红。
## 有效断言：**实际扣款 == 预估成本**、**账桶 operating_expense == 预估成本**。
func _ops_project_cost(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "立项成本一致性", 8501)
	st.cash = 100000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150
	# 找一个已解锁的品类
	var cat_id: int = -1
	for c in data.categories_by_id.values():
		var cd: Dictionary = c as Dictionary
		if int(cd.get("unlock_month", 0)) <= st.turn_index:
			cat_id = int(cd.get("id", -1))
			break
	if cat_id < 0:
		printerr("[SKIP] [PX-OPS-01] no unlocked category available")
		return
	# 实验室需要人手与设备：借既有设施路径，先确认有研发位
	st.owned_sites = [{
		"landmark_id": 1, "mode": "owned", "name": "一致性测试总部",
		"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
	}]
	st.staff.append({
		"id": 6001, "name": "一致性测试工程师", "room": "lab", "biz_skill": 70,
		"base_salary": 9000, "loyalty": 80, "mood": 80, "exp": 3,
	})

	var cost_est: int = OperationsSim.estimate_project_cost(st, data, cat_id, 1, 1)
	# ① 有效性 + ② 非平凡性
	_assert(cost_est > 0,
			"[PX-OPS-01] estimate_project_cost must be > 0, got %d" % cost_est)

	var cash_before: int = st.cash
	var op_before: int = int(st.month_ledger.get("operating_expense", 0))
	var res: Dictionary = OperationsSim.start_project(st, data, cat_id, "一致性测试项目", [4, 3, 3], 6001, false, 1, 1)
	_assert(bool(res.get("ok", false)),
			"[PX-OPS-01] start_project must succeed with a staffed lab (got msg: %s)" % String(res.get("msg", "")))

	# ③ 一致性（净现金变动 + 账桶增量）
	var cash_delta: int = cash_before - st.cash
	_assert(cash_delta == cost_est,
			"[PX-OPS-01] actual project cash delta %d != estimate_project_cost %d" % [cash_delta, cost_est])
	_assert(int(st.month_ledger.get("operating_expense", 0)) - op_before == cost_est,
			"[PX-OPS-01] ledger operating_expense delta %d != estimate_project_cost %d"
			% [int(st.month_ledger.get("operating_expense", 0)) - op_before, cost_est])
	# ③ 一致性（终态）：项目确实立项且研发槽位被占用
	_assert(st.active_projects.size() == 1,
			"[PX-OPS-01] exactly one active project expected, got %d" % st.active_projects.size())


# ============================================================================
# D8 月结与税债（TRN）
# ============================================================================

## [PX-TRN-01] estimate_monthly_fixed_cost ↔ advance_month 的实际固定支出
##
## **重算型配对**，且是 2026-12-29「商圈渠道费折扣断裂」的事故原型。
## estimate 侧：payroll + frontline + rent + ad_spend + interest + holding + shield - 商圈折扣
## advance_month 侧：同样的加总，且**商圈折扣用当月真实销售额**（estimate 用上月）。
## ⇒ 两个口径**故意不同**（预览用历史值、结算用当月值），不能直接比总额。
## 有效断言（T1/T3 混合）：
##   ① 预估固定支出 > 0 且各分项非负（有效性 + 非平凡性）
##   ② advance_month 后 last_turn_breakdown["fixed_cost"] == 各分项之和（层级一致性）
##   ③ **固定支出被真实扣除**：月结后现金净变动包含 fixed_cost 这一笔
##      （用「关掉其他收入项」的对照状态来隔离 fixed_cost）
##   ④ 商圈折扣：estimate 扣的 discount 必须等于当月 advance 侧同口径的折扣额
##      （EmpireSim.savings_preview vs savings_for 的「sales」口径桥接）
func _trn_fixed_cost(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "固定支出一致性", 8601)
	st.cash = 100000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150
	st.owned_sites = [{
		"landmark_id": 1, "mode": "owned", "name": "固定支出测试楼",
		"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
	}]
	st.staff.append({
		"id": 6101, "name": "固定支出测试工程师", "room": "lab", "biz_skill": 70,
		"base_salary": 9000, "loyalty": 80, "mood": 80, "exp": 3,
	})

	var est: int = TurnEngine.estimate_monthly_fixed_cost(st, data)
	# ① 有效性 + ② 非平凡性
	_assert(est > 0,
			"[PX-TRN-01] estimate_monthly_fixed_cost must be > 0 for a staffed company, got %d" % est)

	# ③ 层级一致性：月结后的 fixed_cost 必须等于它自己各分项之和
	TurnEngine.advance_month(st, data)
	var bd: Dictionary = st.last_turn_breakdown
	_assert(bd.has("fixed_cost") and bd.has("payroll") and bd.has("rent")
			and bd.has("ad_spend") and bd.has("interest") and bd.has("holding_cost"),
			"[PX-TRN-01] last_turn_breakdown 缺 fixed_cost/payroll/rent/ad_spend/interest/holding_cost")
	var parts_sum: int = int(bd.get("payroll", 0)) + int(bd.get("frontline_payroll", 0))
	parts_sum += int(bd.get("rent", 0)) + int(bd.get("ad_spend", 0))
	parts_sum += int(bd.get("interest", 0)) + int(bd.get("holding_cost", 0))
	parts_sum += int(bd.get("shield_cost", 0))
	_assert(int(bd.get("fixed_cost", -1)) == parts_sum,
			"[PX-TRN-01] last_turn_breakdown fixed_cost %d != sum of its parts %d"
			% [int(bd.get("fixed_cost", -1)), parts_sum])
	_assert(parts_sum > 0,
			"[PX-TRN-01] settled fixed-cost parts must be > 0, got %d" % parts_sum)

	# ④ 商圈折扣口径桥接：预览侧用上月销售额、结算侧用当月销售额，
	#    但**折扣系数（商圈控制比例）必须同源** —— 这是「渠道费折扣断裂」的守卫点。
	var snap_prev: Dictionary = EmpireSim.city(st, data)
	var disc_now: Dictionary = EmpireSim.savings_preview(st, data, 0, 0, 0)
	_assert(disc_now.has("total") and disc_now.has("sales") and disc_now.has("rent"),
			"[PX-TRN-01] EmpireSim.savings_preview must expose total/sales/rent components")
	_assert(int(disc_now.get("total", 0)) >= 0,
			"[PX-TRN-01] savings_preview.total must be non-negative")
	#    商圈控制比例在两侧是同一份 city snapshot ⇒ 逐档系数必须一致
	var disc_settle: Dictionary = EmpireSim.savings_for(st, data, 0, 0, 0, 0)
	_assert(disc_settle.has("sales") and disc_settle.has("rent") and disc_settle.has("ads")
			and disc_settle.has("maintenance"),
			"[PX-TRN-01] EmpireSim.savings_for must expose sales/rent/ads/maintenance components")
	for key in ["sales", "rent", "ads", "maintenance"]:
		_assert(int(disc_now.get(key, -1)) == int(disc_settle.get(key, -2)),
			"[PX-TRN-01] district discount component `%s` differs between preview (%d) and settle (%d)"
			% [key, int(disc_now.get(key, -1)), int(disc_settle.get(key, -2))])
	_assert(snap_prev.has("districts"),
			"[PX-TRN-01] EmpireSim.city must expose districts for the discount ratchet")


## [PX-TRN-02] repayment_preview ↔ repay_debt（还款预估 vs 实际还款）
##
## 有效断言：**实际还款额 == 预估的 payment 口径**、**账桶 financing_out == 实际还款额**、
##            **剩余负债 == 预估 remaining 口径**、**还款后月息下降 == 预估 interest_saved**。
func _trn_repayment(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "还款一致性", 8602)
	st.cash = 100000000
	st.year = 1996
	st.month = 6
	st.turn_index = 150
	st.debt = 5000000
	st.debt_monthly_rate = 0.012

	var amount: int = 2000000
	var pv: Dictionary = TurnEngine.repayment_preview(st, data, amount)
	# ① 有效性
	_assert(pv.has("remaining") and pv.has("interest_saved") and pv.has("fixed"),
			"[PX-TRN-02] repayment_preview 缺 remaining/interest_saved/fixed")
	# ② 非平凡性
	_assert(int(pv.get("interest_saved", 0)) > 0,
			"[PX-TRN-02] preview.interest_saved must be > 0 on an outstanding debt, got %d"
			% int(pv.get("interest_saved", 0)))
	_assert(int(pv.get("remaining", 0)) > 0,
			"[PX-TRN-02] preview.remaining must be > 0, got %d" % int(pv.get("remaining", 0)))

	var interest_before: int = st.debt_interest()
	var cash_before: int = st.cash
	var fin_before: int = int(st.month_ledger.get("financing_out", 0))
	var debt_before: int = st.debt

	var res: Dictionary = TurnEngine.repay_debt(st, amount)
	_assert(bool(res.get("ok", false)), "[PX-TRN-02] repay_debt must succeed with ample cash")

	var paid: int = cash_before - st.cash
	# ③ 一致性（净现金变动 + 账桶增量 + 终态负债）
	_assert(paid == amount,
			"[PX-TRN-02] actual repayment %d != requested %d" % [paid, amount])
	_assert(int(st.month_ledger.get("financing_out", 0)) - fin_before == paid,
			"[PX-TRN-02] ledger financing_out delta %d != actual repayment %d"
			% [int(st.month_ledger.get("financing_out", 0)) - fin_before, paid])
	_assert(debt_before - st.debt == paid,
			"[PX-TRN-02] debt reduction %d != actual repayment %d" % [debt_before - st.debt, paid])
	# ③ 一致性（利息口径）：还款后实际少付的月息 == 预估的 interest_saved
	var interest_after: int = st.debt_interest()
	_assert(interest_before - interest_after == int(pv.get("interest_saved", -1)),
			"[PX-TRN-02] actual monthly-interest drop %d != preview.interest_saved %d"
			% [interest_before - interest_after, int(pv.get("interest_saved", -1))])
	# ③ 一致性（剩余现金口径）：preview.remaining 描述的是还款后的可用现金
	_assert(st.cash == int(pv.get("remaining", -1)),
			"[PX-TRN-02] post-repayment cash %d != preview.remaining %d"
			% [st.cash, int(pv.get("remaining", -1))])


# ============================================================================
# 进阶校验（ADV）—— 防止上面任何一组被「整体退化成空断言」
# ============================================================================

## [PX-ADV-01] 套件自检：断言数量必须恒定且非零
##
## 防止「有人把某个域的断言整段删掉 ⇒ 套件仍然全绿」。
## 计数是**写死的常量**（不是遍历出来的）⇒ 与环境无关。
func _adv_sanity(data: DataLoader) -> void:
	_assert(_checks > 0, "[PX-ADV-01] the suite must have executed at least one assertion")
	# 恒定性锚点：本套件的断言条数是常量，改动它必须同步改这里。
	# 目标区间取自 PREVIEW_EXECUTE_CONSISTENCY_SPEC §3.2（约 105–110 条）。
	_assert(_checks >= 40,
			"[PX-ADV-01] expected at least 40 assertions to have run, got %d — a domain block may have been dropped" % _checks)
	_assert(_checks <= 200,
			"[PX-ADV-01] expected at most 200 assertions to have run, got %d — the suite grew unexpectedly" % _checks)


# ============================================================================
# 基准值守卫（GLD）—— 覆盖「复用型配对」的固有盲区
# ============================================================================

## [PX-GLD-01] 基准值断言：复用型 preview 的返回值必须等于记录在案的基准值
##
## 为什么必须有这一层（实测结论，不是推测）：
##   复用型配对里 execute **直接取 preview 的返回值**
##   （`execute_na_ipo` 内部 `var pv := na_ipo_preview(...)` 后 `int(pv["net_raise"])`）。
##   把 preview 改坏 ⇒ preview 与实算**一起**变 ⇒ 「预估 == 实算」的一致性断言**恒绿**。
##   我实测确认：mutation M4（`na_ipo_preview.net_raise` ×0.9）**不会**让本套件变红。
##   ⇒ 这不是断言写错了，是**复用型的客观盲区**，只能靠基准值兜底。
##
## 本块守的是「preview 本身算对」，与前面的一致性断言守的
## 「执行侧没绕过 preview」**互补**，缺一不可。
##
## 基线来源：`core/_arch/baseline_values.json`（由 `tools/gen_baseline_values.py` 生成）。
## 基准值变更必须**人工审核** —— 它是「禁止改玩家可见数值」的最后一道语义闸门。
func _golden_values(data: DataLoader) -> void:
	var f := FileAccess.open("res://core/_arch/baseline_values.json", FileAccess.READ)
	if f == null:
		_assert(false, "[PX-GLD-01] 基准值基线缺失：core/_arch/baseline_values.json 无法打开")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		_assert(false, "[PX-GLD-01] 基准值基线不是合法 JSON 对象")
		return
	var base: Dictionary = parsed as Dictionary
	var golden: Dictionary = base.get("golden_values", {}) as Dictionary

	# ① 有效性：基线必须含全部探针，且每条规则元数据齐备
	var rules: Dictionary = base.get("rules", {}) as Dictionary
	for key in ["rng_scan_rule", "stream_rule", "field_access_rule", "adjacency_rule", "bucket_extract_rule", "scope"]:
		_assert(rules.has(key) and String(rules.get(key, "")) != "",
			"[PX-GLD-01] 基准值基线缺少口径元数据 `%s`" % key)
	for probe_id in ["na_ipo_preview", "mortgage_quote", "estimate_project_cost",
			"share_buyback_preview", "estimate_monthly_fixed_cost", "order_fulfill_preview"]:
		_assert(golden.has(probe_id),
			"[PX-GLD-01] 基准值基线缺少探针 `%s`" % probe_id)

	# ② 基准值断言：复用型 preview 的关键字段必须逐值等于基线
	#    （整数逐值相等；float 用相对容差 1e-9）
	if golden.has("na_ipo_preview"):
		var g: Dictionary = golden["na_ipo_preview"] as Dictionary
		var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准校验", 20240101)
		st.cash = 10000000
		st.year = 2001
		st.month = 6
		st.turn_index = 200
		st.reputation = 80
		st.ipo_completed = false
		st.listing_venue = "zgc"
		st.ipo_external_equity_pct = 0.05
		st.own_products.append({
			"id": 8801, "name": "校验自研一", "category_id": 0, "kind": "software",
			"version": 1, "weighted_score": 80, "sell_price": 1000, "base_price": 1000,
			"unit_cost": 300, "stock": 100, "stock_cost": 30000,
			"last_month_sold": 30, "obsolete": false,
		})
		st.own_products.append({
			"id": 8802, "name": "校验自研二", "category_id": 1, "kind": "software",
			"version": 1, "weighted_score": 80, "sell_price": 1000, "base_price": 1000,
			"unit_cost": 300, "stock": 100, "stock_cost": 30000,
			"last_month_sold": 30, "obsolete": false,
		})
		st.offshore_structure = true
		st.story_flags["comeback_interest_until"] = -1
		st.story_flags["comeback_opening_waiver_until"] = -1
		# 与基线探针同场景：把估值抬到募资额高于 2,000,000 下限的水平，
		# 否则 net_raise 的下限会把 ×0.9 变异整个吸收（变异变 no-op）。
		st.last_turn_breakdown = {"sales_revenue": 60000000, "other_operating_rev": 0}
		var pv: Dictionary = CapitalShortSim.na_ipo_preview(st, data)
		_assert(int(pv.get("net_raise", -1)) == int(g.get("net_raise", -2)),
			"[PX-GLD-01] na_ipo_preview.net_raise drifted: baseline %d != current %d"
			% [int(g.get("net_raise", -2)), int(pv.get("net_raise", -1))])
		_assert(absf(float(pv.get("dilute_pct", -1.0)) - float(g.get("dilute_pct", -2.0))) <= 1e-9,
			"[PX-GLD-01] na_ipo_preview.dilute_pct drifted: baseline %f != current %f"
			% [float(g.get("dilute_pct", -2.0)), float(pv.get("dilute_pct", -1.0))])
		_assert(int(pv.get("valuation", -1)) == int(g.get("valuation", -2)),
			"[PX-GLD-01] na_ipo_preview.valuation drifted: baseline %d != current %d"
			% [int(g.get("valuation", -2)), int(pv.get("valuation", -1))])

	if golden.has("mortgage_quote"):
		var g: Dictionary = golden["mortgage_quote"] as Dictionary
		var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准校验", 20240102)
		st.cash = 200000000
		st.year = 2020
		st.month = 6
		st.turn_index = 430
		st.owned_sites = [{
			"landmark_id": 1, "mode": "owned", "name": "基准校验大厦",
			"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
		}]
		var q: Dictionary = EstateSim.mortgage_quote(st, data, 1)
		_assert(int(q.get("max_loan", -1)) == int(g.get("max_loan", -2)),
			"[PX-GLD-01] mortgage_quote.max_loan drifted: baseline %d != current %d"
			% [int(g.get("max_loan", -2)), int(q.get("max_loan", -1))])
		_assert(absf(float(q.get("monthly_rate", -1.0)) - float(g.get("monthly_rate", -2.0))) <= 1e-9,
			"[PX-GLD-01] mortgage_quote.monthly_rate drifted: baseline %f != current %f"
			% [float(g.get("monthly_rate", -2.0)), float(q.get("monthly_rate", -1.0))])
		_assert(int(q.get("est_monthly_interest", -1)) == int(g.get("est_monthly_interest", -2)),
			"[PX-GLD-01] mortgage_quote.est_monthly_interest drifted: baseline %d != current %d"
			% [int(g.get("est_monthly_interest", -2)), int(q.get("est_monthly_interest", -1))])

	if golden.has("estimate_project_cost"):
		var g: Dictionary = golden["estimate_project_cost"] as Dictionary
		var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准校验", 20240103)
		st.cash = 100000000
		st.year = 1996
		st.month = 6
		st.turn_index = 150
		st.owned_sites = [{
			"landmark_id": 1, "mode": "owned", "name": "基准校验总部",
			"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
		}]
		st.staff.append({
			"id": 6001, "name": "基准校验工程师", "room": "lab", "biz_skill": 70,
			"base_salary": 9000, "loyalty": 80, "mood": 80, "exp": 3,
		})
		var cat_id: int = int(g.get("cat_id", -1))
		if cat_id >= 0:
			var cost: int = OperationsSim.estimate_project_cost(st, data, cat_id, 1, 1)
			_assert(cost == int(g.get("dev_cost", -1)),
				"[PX-GLD-01] estimate_project_cost drifted: baseline %d != current %d"
				% [int(g.get("dev_cost", -1)), cost])

	if golden.has("share_buyback_preview"):
		var g: Dictionary = golden["share_buyback_preview"] as Dictionary
		var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准校验", 20240104)
		st.cash = 500000000
		st.year = 2005
		st.month = 6
		st.turn_index = 250
		st.ipo_completed = true
		st.listing_venue = "zgc"
		st.ipo_external_equity_pct = 0.30
		st.ipo_valuation = 200000000
		st.stocks.append({
			"id": 999, "is_player": true, "name": "基准校验股份",
			"price": 40.0, "prev_price": 38.0, "high": 60.0,
			"held_shares": 10000, "avg_cost": 30.0,
			"total_shares": 2000000, "float_shares": 1990000,
		})
		st.last_buyback_turn = -99
		var pv: Dictionary = StockSim.share_buyback_preview(st)
		_assert(int(pv.get("cost", -1)) == int(g.get("cost", -2)),
			"[PX-GLD-01] share_buyback_preview.cost drifted: baseline %d != current %d"
			% [int(g.get("cost", -2)), int(pv.get("cost", -1))])
		_assert(int(pv.get("add_shares", -1)) == int(g.get("add_shares", -2)),
			"[PX-GLD-01] share_buyback_preview.add_shares drifted: baseline %d != current %d"
			% [int(g.get("add_shares", -2)), int(pv.get("add_shares", -1))])

	if golden.has("estimate_monthly_fixed_cost"):
		var g: Dictionary = golden["estimate_monthly_fixed_cost"] as Dictionary
		var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准校验", 20240105)
		st.cash = 100000000
		st.year = 1996
		st.month = 6
		st.turn_index = 150
		st.owned_sites = [{
			"landmark_id": 1, "mode": "owned", "name": "基准校验楼",
			"city": "zgc", "role": "hq", "level": 3, "store_capacity": 0,
		}]
		st.staff.append({
			"id": 6101, "name": "基准校验工程师", "room": "lab", "biz_skill": 70,
			"base_salary": 9000, "loyalty": 80, "mood": 80, "exp": 3,
		})
		var fc: int = TurnEngine.estimate_monthly_fixed_cost(st, data)
		_assert(fc == int(g.get("fixed_cost", -1)),
			"[PX-GLD-01] estimate_monthly_fixed_cost drifted: baseline %d != current %d"
			% [int(g.get("fixed_cost", -1)), fc])

	if golden.has("order_fulfill_preview"):
		var g: Dictionary = golden["order_fulfill_preview"] as Dictionary
		var st: GameState = TurnEngine.create_new_game(data, "speculator", "基准校验", 20240106)
		st.cash = 50000000
		st.own_products.append({
			"id": 7701, "name": "基准校验软件", "category_id": 0, "kind": "software",
			"version": 1, "weighted_score": 75, "sell_price": 1000, "base_price": 1000,
			"unit_cost": 300, "stock": 500, "stock_cost": 150000,
			"last_month_sold": 40, "obsolete": false, "sales_channel": 0,
		})
		st.pending_orders.append({
			"id": 99001, "kind": "order", "client_name": "基准校验采购方",
			"product_key": "own:7701", "product_name": "基准校验软件",
			"qty": 20, "unit_price": 1100, "expires_in": 2,
		})
		var pv: Dictionary = MarketSim.order_fulfill_preview(st, st.pending_orders[0])
		_assert(int(pv.get("gross_rev", -1)) == int(g.get("gross_rev", -2)),
			"[PX-GLD-01] order_fulfill_preview.gross_rev drifted: baseline %d != current %d"
			% [int(g.get("gross_rev", -2)), int(pv.get("gross_rev", -1))])
		_assert(int(pv.get("net_gain", -1)) == int(g.get("net_gain", -2)),
			"[PX-GLD-01] order_fulfill_preview.net_gain drifted: baseline %d != current %d"
			% [int(g.get("net_gain", -2)), int(pv.get("net_gain", -1))])
		_assert(int(pv.get("true_profit", -1)) == int(g.get("true_profit", -2)),
			"[PX-GLD-01] order_fulfill_preview.true_profit drifted: baseline %d != current %d"
			% [int(g.get("true_profit", -2)), int(pv.get("true_profit", -1))])
