extends SceneTree

# D1 授信折扣敏感性探针（设计验证工具，不进 CI 断言基线，零游戏代码侵入）
# 目的：为 NUMERIC-OPTIMIZATION-D §4.3 的 D1 方案取实测证据。
#   D1 设想：授信基数 = 经营净资产 = nw − 地产估值 × k，k 为折扣系数。
#   游戏侧 max_bank_credit 不改；本探针在 bot 侧按折扣公式限制"可申请额度"，
#   等价于模拟 D1 生效后的玩家行为上限（take_bank_loan 本身的上限更宽，不会先拦住）。
# 对照组：
#   discount = 1.0 → 等价现状（地产 100% 计入授信）
#   discount = 0.9 / 0.7 / 0.5 → D1 候选三档
# 两种 bot：
#   basic     ：与 economy_diag_probe 的 basic 一致，不主动贷款囤楼
#   leveraged ：basic + 现金达阈值即"满额贷款买楼"（E3 段识别出的套利策略）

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
	print("========== D1 授信折扣敏感性（4 档 × 2 bot，seed 固定）==========")
	print("[D1SHDR] discount | bot | 结局 | 终局净资产 | 地产 | 地产占比 | 峰值负债 | 买楼次数 | 贷款次数")
	var discounts: Array = [1.0, 0.9, 0.7, 0.5]
	var seed_base: int = 77031
	for disc in discounts:
		for bot in ["basic", "leveraged"]:
			_run_one(data, float(disc), String(bot), seed_base)
	print("[D1_SENS_DONE]")
	quit(0)


func _run_one(data: DataLoader, disc: float, bot: String, seed_v: int) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "D1敏感", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var peak_debt: int = 0
	var nw_series: Dictionary = {}
	var cnt: Dictionary = {"buys": 0, "loans": 0}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		# 探针侧授信：D1 公式 = 经营净资产 × 0.45 + 声望项，再乘 credit_mult，再封顶
		var avail_d1: int = _credit_d1(st, data, disc)
		if bot == "leveraged":
			_loverage_step(st, data, avail_d1, cnt)
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
		peak_debt = maxi(peak_debt, st.debt)
		if st.year != _w_year:
			_w_year = st.year
			nw_series[st.year] = st.net_worth(data)
	var end: String = "破产 %d.%02d" % [st.year, st.month] if st.bankrupt else "存活 2026.12"
	var ab: Dictionary = st.asset_breakdown(data)
	var nw: int = int(ab.get("net_worth", 0))
	var est: int = int(ab.get("estate_value", 0))
	var ratio: float = float(est) / float(maxi(1, nw)) * 100.0
	print("[D1SENS] k=%.1f | %-10s | %-14s | %-10s | %-9s | %5.1f%% | %-9s | %3d | %3d" % [
		disc, bot, end, _w(nw), _w(est), ratio, _w(peak_debt), int(cnt["buys"]), int(cnt["loans"]),
	])
	# 关键年份快照（仅 leveraged，看套利窗口是否被压缩）
	if bot == "leveraged":
		var snaps: Array = []
		for y in [1990, 2000, 2010, 2020, 2026]:
			if nw_series.has(y):
				snaps.append("%d:%s" % [y, _w(int(nw_series[y]))])
		print("[D1SENSNW] k=%.1f leveraged | %s" % [disc, " ".join(snaps)])


# D1 授信公式（复刻 stock_sim.max_bank_credit，仅把 nw 换成经营净资产）
func _credit_d1(st: GameState, data: DataLoader, disc: float) -> int:
	var ab: Dictionary = st.asset_breakdown(data)
	var nw: int = int(ab.get("net_worth", 0))
	var est: int = int(ab.get("estate_value", 0))
	var op_nw: int = nw - int(round(float(est) * (1.0 - disc)))
	var econ_m: float = EstateSim.era_economy_mult(st.year)
	var ops_m: float = EstateSim.era_ops_mult(st.year)
	var base_cap: int = int(round(15000000.0 * econ_m))
	var max_cap: int = int(round(20000000.0 * econ_m))
	var base_limit: float = float(clampi(int(round(float(maxi(50000, op_nw)) * 0.45)) + int(round(float(st.reputation) * 2500.0 * ops_m)), 100000, base_cap))
	var credit_mult: float = 1.0 + float(TalentSim.mgmt_bonus_summary(st).get("credit_bonus", 0.0)) + float(EstateSim.district_bonus_summary(st, data).get("office_credit_bonus", 0.0))
	var limit: int = clampi(int(round(base_limit * credit_mult)), 100000, max_cap)
	return maxi(0, limit - st.debt)


func _loverage_step(st: GameState, data: DataLoader, avail_d1: int, cnt: Dictionary) -> void:
	# "贷款囤楼"策略：可贷额度 ≥ 一栋楼价且未持有该楼时，满额贷款后买楼。
	# 只在 2010 年前执行（E3 段实测套利窗口在 1984–2010）。
	if st.year >= 2010:
		return
	if avail_d1 < 1200000:
		return
	# 选择：尚未持有、已开放、最便宜的可买楼
	var best_id: int = -1
	var best_price: int = 0
	for lm in data.landmarks:
		var lid: int = int(lm.get("id", -1))
		if not EstateSim.is_landmark_open(lm, st.year):
			continue
		if EstateSim.is_vacant_plot(lm):
			continue
		var site: Dictionary = EstateSim.get_site_by_landmark(st, lid)
		if not site.is_empty() and String(site.get("mode", "")) == "owned":
			continue
		var bp: int = EstateSim.effective_buy_price(lm, st.year, st.month)
		if best_id < 0 or bp < best_price:
			best_id = lid
			best_price = bp
	if best_id < 0:
		return
	var need: int = best_price - st.cash
	if need <= 0:
		var r0: Dictionary = EstateSim.buy_landmark(st, data, best_id, "store")
		if bool(r0.get("ok", false)):
			cnt["buys"] = int(cnt["buys"]) + 1
		return
	var want: int = mini(need, avail_d1)
	if want < need:
		return  # 折扣后贷不够 → 放弃囤楼（这正是 D1 要制造的摩擦）
	var lr: Dictionary = StockSim.take_bank_loan(st, data, want)
	if not bool(lr.get("ok", false)):
		return
	cnt["loans"] = int(cnt["loans"]) + 1
	if st.cash >= best_price:
		var r: Dictionary = EstateSim.buy_landmark(st, data, best_id, "store")
		if bool(r.get("ok", false)):
			cnt["buys"] = int(cnt["buys"]) + 1


# basic bot（与 economy_diag_probe 一致；去掉其中的买楼动作以免与 leveraged 冲突）
func _basic_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int) -> void:
	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
	# 还债：经营缓冲优先——现金超过"经营缓冲 × 4"才还债，不拿进货钱去填利息
	# （诊断 _d1_diag 实测：k=1.0 下旧规则把现金抽到负值，1994 起营收归零 → 1995 破产，属 bot 缺陷非 D1 证据）
	var buf: int = 120000 if st.debt > 0 else 60000
	if st.debt > 0 and st.cash > buf * 4:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - buf))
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
	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
	if not st.legal_shield_active and st.cash > 400000:
		RivalrySim.toggle_legal_shield(st)
	for lw in st.active_lawsuits.duplicate():
		RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
