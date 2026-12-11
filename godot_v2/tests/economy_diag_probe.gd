extends SceneTree

# 经济系统只读取证探针（设计验证工具，不进 CI 断言基线）
# 目的：为「经济系统优化」方向取实测证据，零代码侵入。
#   E1 年代剪刀差：收入端 vs 成本端各条曲线 43 年涨幅比，是否存在结构性挤压
#   E2 置业 IRR：买断 vs 租赁 vs 拍地自建 三条路径的盈亏平衡年与真实年化
#   E3 信贷套利：贷款月息 vs 自有物业租金收益率 vs 股市股息，是否存在无风险套利
#   E4 现金流结构：43 年逐年代收入/支出/净现金流构成，固定成本占比走势

var _w_year: int = 1984


func _w(v: int) -> String:
	var a: float = absf(float(v))
	var sign_s: String = "-" if v < 0 else ""
	if a >= 100000000.0:
		return "%s%.2f亿" % [sign_s, a / 100000000.0]
	if a >= 10000.0:
		return "%s%.1f万" % [sign_s, a / 10000.0]
	return "%s%d" % [sign_s, int(a)]


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	_run_scissors()
	_run_estate_irr(data)
	_run_arbitrage(data)
	_run_cashflow(data)
	print("[ECON_DIAG_DONE]")
	quit(0)


# ============ E1 年代剪刀差 ============
func _run_scissors() -> void:
	print("========== E1 年代剪刀差（各曲线相对 1984 的倍数）==========")
	var years: Array = [1984, 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2026]
	print("[E1HDR] year | 收入端: mktScale 硬件价 软件价 | 成本端: wage ops land constr rent rd | 资产端: property econ")
	for y in years:
		# 收入端：market_scale × 品类价格倍率。硬件/软件取 1984 解锁品类的代表值
		var ms: float = EstateSim.era_market_scale(y)
		var hw_p: float = EstateSim.era_product_price_mult(y, 0, "hardware")
		var sw_p: float = EstateSim.era_product_price_mult(y, 0, "software")
		var hw_rev: float = ms * hw_p
		var sw_rev: float = ms * sw_p
		print("[E1] %d | mkt=%.2f hwP=%.2f swP=%.2f => 硬件收入×%.2f 软件收入×%.2f | wage=%.1f ops=%.1f land=%.1f constr=%.1f rent=%.1f rd=%.1f | prop=%.1f econ=%.1f" % [
			y, ms, hw_p, sw_p, hw_rev, sw_rev,
			EstateSim.era_wage_mult(y), EstateSim.era_ops_mult(y),
			EstateSim.era_land_mult(y), EstateSim.era_construction_mult(y),
			EstateSim.era_rent_mult(y), EstateSim.era_rd_cost_mult(y),
			EstateSim.era_property_multiplier(y), EstateSim.era_economy_mult(y),
		])
	# 剪刀差指标：收入端涨幅 / 成本端涨幅
	var rev_hw_2026: float = EstateSim.era_market_scale(2026) * EstateSim.era_product_price_mult(2026, 0, "hardware")
	var rev_sw_2026: float = EstateSim.era_market_scale(2026) * EstateSim.era_product_price_mult(2026, 0, "software")
	print("[E1SCIS] 2026 硬件收入×%.2f / 工资×%.1f = %.3f | 软件收入×%.2f / 工资×%.1f = %.3f" % [
		rev_hw_2026, EstateSim.era_wage_mult(2026), rev_hw_2026 / EstateSim.era_wage_mult(2026),
		rev_sw_2026, EstateSim.era_wage_mult(2026), rev_sw_2026 / EstateSim.era_wage_mult(2026),
	])
	print("[E1SCIS] 2026 硬件收入×%.2f / 租金×%.1f = %.3f | 硬件收入 / 研发×%.1f = %.3f | 硬件收入 / ops×%.1f = %.3f" % [
		rev_hw_2026, EstateSim.era_rent_mult(2026), rev_hw_2026 / EstateSim.era_rent_mult(2026),
		EstateSim.era_rd_cost_mult(2026), rev_hw_2026 / EstateSim.era_rd_cost_mult(2026),
		EstateSim.era_ops_mult(2026), rev_hw_2026 / EstateSim.era_ops_mult(2026),
	])
	print("[E1NOTE] 收入/成本比 <1 = 该成本项相对收入越来越贵（挤压）；>1 = 越来越便宜（宽松）")


# ============ E2 置业 IRR ============
func _run_estate_irr(data: DataLoader) -> void:
	print("========== E2 置业三路径 IRR ==========")
	# 取一个 1984 可买的现成大厦 + 一块空地，算「买断 vs 租赁」与「拍地自建 vs 买断」
	var bldg: Dictionary = data.landmarks_by_id.get(0, {})
	var plot: Dictionary = data.landmarks_by_id.get(14, {})
	if bldg.is_empty() or plot.is_empty():
		print("[E2] landmarks 缺失，跳过")
		return
	print("[E2HDR] %s buy=%s rent/月=%s | %s land=%s build=%s" % [
		String(bldg.get("name", "")), _w(int(bldg.get("buy_price", 0))), _w(int(bldg.get("monthly_rent", 0))),
		String(plot.get("name", "")), _w(int(plot.get("buy_price", 0))), _w(int(plot.get("build_cost", 0))),
	])
	for y in [1984, 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2026]:
		var bp: int = EstateSim.current_buy_price(bldg, y)
		var mr: int = EstateSim.current_rent(bldg, y)
		var rent_yr: int = mr * 12
		var gross_yr: float = float(rent_yr) / float(maxi(1, bp))
		# 买断后富余楼层租金（自有物业年化）
		var own_inc: int = EstateSim.owned_site_monthly_rental_income(bldg, "owned", y) * 12
		var own_yr: float = float(own_inc) / float(maxi(1, bp))
		# 简单回本年数（不算折现）：买断价 / (省下的年租 + 自有物业年租)
		var payback: float = float(bp) / float(maxi(1, rent_yr + own_inc))
		# 租售比（年租 / 房价）：真实商办通常 3%–5%
		print("[E2] %d 买断价=%-12s 月租=%-9s 租售比=%.2f%% 自有物业年化=%.2f%% 买断回本=%.1f年" % [
			y, _w(bp), _w(mr), gross_yr * 100.0, own_yr * 100.0, payback,
		])
	# 拍地自建 vs 直接买现成：同一目标（store 业态）
	print("[E2BUILD] 拍地自建 vs 买现成（1984 基准，2026 估值）")
	var land_1984: int = EstateSim.current_buy_price(plot, 1984)
	var build_1984: int = EstateSim.current_build_cost(plot, 1984)
	var land_2026: int = EstateSim.current_buy_price(plot, 2026)
	var build_2026: int = EstateSim.current_build_cost(plot, 2026)
	print("[E2BUILD] 1984 拍地=%s + 建安=%s = 合计=%s | 2026 该地块估值=%s 建安=%s" % [
		_w(land_1984), _w(build_1984), _w(land_1984 + build_1984), _w(land_2026), _w(build_2026),
	])
	print("[E2BUILD] 地块 43 年涨幅=%.1fx（%.2f%%/年）| 建安 43 年涨幅=%.1fx（%.2f%%/年）" % [
		float(land_2026) / float(maxi(1, land_1984)),
		(pow(float(land_2026) / float(maxi(1, land_1984)), 1.0 / 42.0) - 1.0) * 100.0,
		float(build_2026) / float(maxi(1, build_1984)),
		(pow(float(build_2026) / float(maxi(1, build_1984)), 1.0 / 42.0) - 1.0) * 100.0,
	])
	# 现成大厦涨幅
	var b1984: int = EstateSim.current_buy_price(bldg, 1984)
	var b2026: int = EstateSim.current_buy_price(bldg, 2026)
	print("[E2BUILD] 现成大厦 43 年涨幅=%.1fx（%.2f%%/年）" % [
		float(b2026) / float(maxi(1, b1984)),
		(pow(float(b2026) / float(maxi(1, b1984)), 1.0 / 42.0) - 1.0) * 100.0,
	])
	# 卖出折价：估值 vs 实际卖出价
	var sale_2026: int = EstateSim.estimate_sale_price(bldg, "owned", 2026)
	var val_2026: int = EstateSim.site_market_value(bldg, "owned", 2026)
	print("[E2SELL] 2026 现成大厦 估值=%s 卖出价=%s 折价=%.1f%%（买卖摩擦）" % [
		_w(val_2026), _w(sale_2026), (1.0 - float(sale_2026) / float(maxi(1, val_2026))) * 100.0,
	])
	var plot_sale: int = EstateSim.estimate_sale_price(plot, "owned", 2026)
	var plot_val: int = EstateSim.site_market_value(plot, "owned", 2026)
	print("[E2SELL] 2026 自建大楼 估值=%s 卖出价=%s 折价=%.1f%%（建安按 80%% 计入）" % [
		_w(plot_val), _w(plot_sale), (1.0 - float(plot_sale) / float(maxi(1, plot_val))) * 100.0,
	])


# ============ E3 套利检测 ============
func _run_arbitrage(data: DataLoader) -> void:
	print("========== E3 无风险套利检测 ==========")
	print("[E3HDR] 贷款月息 → 年化 | 自有物业满租年化 | 股市年股息 | 判定")
	for y in [1984, 1992, 2000, 2010, 2020, 2026]:
		var loan_m: float = 0.0065
		var loan_yr: float = (pow(1.0 + loan_m, 12.0) - 1.0) * 100.0
		# 自有物业：基础租金 0.18%/月 + NPC 租客溢价
		var lm: Dictionary = data.landmarks_by_id.get(0, {})
		var base_inc: int = EstateSim.owned_site_monthly_rental_income(lm, "owned", y)
		var npc1: int = EstateSim.npc_tenant_monthly_rent(lm, y, 0)
		var slots: int = EstateSim.max_tenant_slots(lm)
		var npc_tot: int = npc1 * slots
		var val: int = EstateSim.site_market_value(lm, "owned", y)
		var own_yr_pct: float = float(base_inc + npc_tot) * 12.0 / float(maxi(1, val)) * 100.0
		var div_yr_pct: float = 2.5
		var arb: String = "无套利"
		if own_yr_pct > loan_yr:
			arb = "!! 物业套利 %.2f%%" % (own_yr_pct - loan_yr)
		print("[E3] %d 贷款年化=%.2f%% | 物业满租年化=%.2f%%(基础%.2f%%+NPC%.2f%%) | 股息=%.2f%% | %s" % [
			y, loan_yr, own_yr_pct,
			float(base_inc) * 12.0 / float(maxi(1, val)) * 100.0,
			float(npc_tot) * 12.0 / float(maxi(1, val)) * 100.0,
			div_yr_pct, arb,
		])
	# 地产增值 vs 贷款利率：真正的套利是「借钱买楼吃增值」
	print("[E3GROWTH] 地产年化增值 vs 贷款年化（借钱买楼是否套利）")
	for pair in [[1984, 1990], [1990, 2000], [2000, 2010], [2010, 2020], [2020, 2026]]:
		var y0: int = int(pair[0])
		var y1: int = int(pair[1])
		var lm2: Dictionary = data.landmarks_by_id.get(0, {})
		var p0: int = EstateSim.current_buy_price(lm2, y0)
		var p1: int = EstateSim.current_buy_price(lm2, y1)
		var n: float = float(y1 - y0)
		var cagr: float = (pow(float(p1) / float(maxi(1, p0)), 1.0 / n) - 1.0) * 100.0
		var loan_yr2: float = (pow(1.0 + 0.0065, 12.0) - 1.0) * 100.0
		var net: float = cagr - loan_yr2
		print("[E3GROWTH] %d→%d 地产年化=%.2f%% 贷款年化=%.2f%% 净套利=%+.2f%% %s" % [
			y0, y1, cagr, loan_yr2, net, "!! 套利" if net > 0.5 else "无",
		])


# ============ E4 现金流结构 ============
func _run_cashflow(data: DataLoader) -> void:
	print("========== E4 现金流结构（basic bot，43 年逐年代月均）==========")
	var st: GameState = TurnEngine.create_new_game(data, "heir", "经济取证", 26201)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 26201 + 123
	var by_year: Dictionary = {}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_bot_step(st, data, rng, m)
		var cash_open: int = st.cash
		TurnEngine.advance_month(st, data)
		var y: int = st.year
		if not by_year.has(y):
			by_year[y] = {
				"n": 0, "rev": 0, "cogs": 0, "opex": 0, "fixed": 0, "payroll": 0, "rent": 0,
				"ad": 0, "interest": 0, "inv_out": 0, "inv_in": 0, "fin_in": 0, "fin_out": 0,
				"other_rev": 0, "non_op": 0, "net": 0, "cash": 0, "nw": 0, "debt": 0,
				"estate": 0, "stock": 0, "inv": 0,
			}
		var b: Dictionary = by_year[y]
		# month_ledger 在 advance_month 末尾已被 reset_month_ledger() 清空，
		# 必须读 last_month_summary（完整快照）而非 month_ledger。
		var ml: Dictionary = st.last_month_summary
		var ltb: Dictionary = st.last_turn_breakdown
		b["n"] = int(b["n"]) + 1
		b["rev"] = int(b["rev"]) + int(ml.get("sales_revenue", 0))
		b["cogs"] = int(b["cogs"]) + int(ml.get("sales_cogs", 0))
		b["opex"] = int(b["opex"]) + int(ml.get("operating_expense", 0))
		b["other_rev"] = int(b["other_rev"]) + int(ml.get("other_operating_rev", 0))
		b["non_op"] = int(b["non_op"]) + int(ml.get("non_operating", 0))
		b["inv_out"] = int(b["inv_out"]) + int(ml.get("investing_out", 0))
		b["inv_in"] = int(b["inv_in"]) + int(ml.get("investing_in", 0))
		b["fin_in"] = int(b["fin_in"]) + int(ml.get("financing_in", 0))
		b["fin_out"] = int(b["fin_out"]) + int(ml.get("financing_out", 0))
		b["inv_pur"] = int(b.get("inv_pur", 0)) + int(ml.get("inventory_purchase", 0))
		b["resid"] = int(b.get("resid", 0)) + int(ml.get("other_cash_net", 0))
		b["fixed"] = int(b["fixed"]) + int(ltb.get("payroll", 0)) + int(ltb.get("rent", 0)) + int(ltb.get("ad_spend", 0)) + int(ltb.get("interest", 0)) + int(ltb.get("shield_cost", 0))
		b["payroll"] = int(b["payroll"]) + int(ltb.get("payroll", 0))
		b["rent"] = int(b["rent"]) + int(ltb.get("rent", 0))
		b["ad"] = int(b["ad"]) + int(ltb.get("ad_spend", 0))
		b["interest"] = int(b["interest"]) + int(ltb.get("interest", 0))
		b["net"] = int(b["net"]) + (st.cash - cash_open)
		b["cash"] = int(b["cash"]) + st.cash
		b["nw"] = int(b["nw"]) + st.net_worth(data)
		b["debt"] = int(b["debt"]) + st.debt
		var ab: Dictionary = st.asset_breakdown(data)
		b["estate"] = int(b["estate"]) + int(ab.get("estate_value", 0))
		b["stock"] = int(b["stock"]) + int(ab.get("stock_value", 0))
		b["inv"] = int(b["inv"]) + int(ab.get("inventory_cost", 0))
	print("[E4HDR] year | 月均营收 毛利 毛利率 | 工资 房租 广宣 利息 固定合计 固定/营收 | 月均净现金流 | 净资产 现金 地产 股票 库存 负债")
	var ys: Array = by_year.keys()
	ys.sort()
	for y in ys:
		var b2: Dictionary = by_year[y]
		var n: int = maxi(1, int(b2["n"]))
		var rev: int = int(b2["rev"]) / n
		var cogs: int = int(b2["cogs"]) / n
		var gross: int = rev - cogs
		var fixed: int = int(b2["fixed"]) / n
		var payroll: int = int(b2["payroll"]) / n
		var rent: int = int(b2["rent"]) / n
		var ad: int = int(b2["ad"]) / n
		var interest: int = int(b2["interest"]) / n
		var net: int = int(b2["net"]) / n
		var gm: float = float(gross) / float(maxi(1, rev)) * 100.0
		var fr: float = float(fixed) / float(maxi(1, rev)) * 100.0
		print("[E4] %d | %-10s %-10s %5.1f%% | %-9s %-8s %-8s %-7s %-10s %6.1f%% | %-11s | %-11s %-11s %-10s %-9s %-9s %-9s" % [
			int(y), _w(rev), _w(gross), gm,
			_w(payroll), _w(rent), _w(ad), _w(interest), _w(fixed), fr,
			_w(net),
			_w(int(b2["nw"]) / n), _w(int(b2["cash"]) / n), _w(int(b2["estate"]) / n),
			_w(int(b2["stock"]) / n), _w(int(b2["inv"]) / n), _w(int(b2["debt"]) / n),
		])
		# 附加：账桶核对（收入桶合计 vs 现金净变动）
		var other_rev: int = int(b2["other_rev"]) / n
		var opex: int = int(b2["opex"]) / n
		var inv_out: int = int(b2["inv_out"]) / n
		var inv_in: int = int(b2["inv_in"]) / n
		var fin_in: int = int(b2["fin_in"]) / n
		var fin_out: int = int(b2["fin_out"]) / n
		var non_op: int = int(b2["non_op"]) / n
		var inv_pur: int = int(b2.get("inv_pur", 0)) / n
		var resid: int = int(b2.get("resid", 0)) / n
		print("[E4B] %d 其他经营收入=%-9s 经营费用=%-9s 非经营=%-9s 采购=%-9s 投资出=%-10s 投资入=%-9s 融资入=%-10s 融资出=%-9s | 残差校验=%s" % [
			int(y), _w(other_rev), _w(opex), _w(non_op), _w(inv_pur), _w(inv_out), _w(inv_in), _w(fin_in), _w(fin_out), _w(resid),
		])


# ============ bot（与 numeric_audit 的 basic 一致）============
func _bot_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int) -> void:
	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
	if st.debt > 0 and st.cash > 45000:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
	if st.staff.size() < 4 and st.cash > 12000:
		var cands: Array = TalentSim.available_candidates(st, data)
		if not cands.is_empty():
			TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
	for emp in st.staff:
		if int(emp["loyalty"]) < 62:
			TalentSim.raise_salary(st, int(emp["id"]), 0.15)
	if st.agencies.size() < 2:
		var avail: Array = MarketSim.available_catalog(st, data)
		for p in avail:
			if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
				MarketSim.sign_agency(st, data, int(p["pid"]), 20)
				break
	for od in st.pending_orders.duplicate():
		var pk: String = String(od["product_key"])
		if pk.begins_with("ag:"):
			MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
		MarketSim.fulfill_order(st, int(od["id"]))
	for ag in st.agencies:
		if int(ag["months_left"]) <= 2 and st.cash > 25000:
			MarketSim.renew_agency(st, data, int(ag["pid"]))
		if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
			MarketSim.restock_agency(st, int(ag["pid"]), 50)
	for op in st.own_products:
		if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
			OperationsSim.restock_own_product(st, int(op["id"]), 100)
	if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
		var cats: Array = OperationsSim.available_categories(st, data)
		if not cats.is_empty():
			var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
			var dims: Array = pick_c.get("dims", [])
			var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
			OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
	if st.owned_sites.size() < 2 and st.cash > 120000:
		EstateSim.lease_landmark(st, data, 0, "store")
	if st.cash > 650000 and st.owned_sites.size() < 3:
		EstateSim.buy_landmark(st, data, 2, "hq")
	if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
		StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
	if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
		StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
	if not st.legal_shield_active and st.cash > 400000:
		RivalrySim.toggle_legal_shield(st)
	for lw in st.active_lawsuits.duplicate():
		RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
