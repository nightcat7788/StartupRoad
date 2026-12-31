class_name StockSim
extends RefCounted

const TRADE_FEE_RATE: float = 0.002
const BASE_BANK_LOAN_MONTHLY_RATE: float = 0.0090
const HARDCORE_LOAN_MULT: float = 1.25
const SOFT_PRICE_FLOOR: float = 1.5


static func init_stocks(state: GameState, data: DataLoader) -> void:
	state.stocks.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + 4242
	for s in data.stocks:
		var base_p: float = maxf(10.0, float(s.get("base_price", 30.0)))
		var hist: Array = []
		var cur: float = base_p * rng.randf_range(0.86, 1.08)
		for _i in range(8):
			cur = clampf(cur * rng.randf_range(0.94, 1.07), maxf(4.0, float(s.get("low_price", 5.0))), maxf(base_p * 3.0, float(s.get("high_price", 300.0))))
			hist.append(snappedf(cur, 0.01))
		var final_p: float = float(hist[hist.size() - 1])
		var prev_p: float = float(hist[hist.size() - 2])
		state.stocks.append({
			"id": int(s.get("id", 0)),
			"code": String(s.get("code", "ZGC6001")),
			"name": String(s.get("name", "科技股")),
			"category_id": int(s.get("category_id", 0)),
			"price": final_p,
			"prev_price": prev_p,
			"high": maxf(final_p * 1.4, float(s.get("high_price", final_p * 2.0))),
			"low": minf(final_p * 0.5, maxf(3.0, float(s.get("low_price", final_p * 0.3)))),
			"history": hist,
			"held_shares": 0,
			"avg_cost": 0.0,
			"sector_boost": 0.0,
			"is_player": false,
			"list_year": int(s.get("list_year", 1990)),
			"list_month": int(s.get("list_month", 12)),
		})


static func is_market_open(state: GameState) -> bool:
	return ProgressionSim.is_unlocked(state, "stock_market")


static func is_ipo_open(state: GameState) -> bool:
	return ProgressionSim.is_unlocked(state, "ipo")


static func is_stock_listed(state: GameState, s: Dictionary) -> bool:
	if bool(s.get("is_player", false)):
		return true
	if not is_market_open(state):
		return false
	var ly: int = int(s.get("list_year", 1990))
	var lm: int = int(s.get("list_month", 12))
	return state.year > ly or (state.year == ly and state.month >= lm)


static func listed_stocks(state: GameState) -> Array:
	var out: Array = []
	for s in state.stocks:
		if is_stock_listed(state, s):
			out.append(s)
	return out


static func next_unlisted_stock(state: GameState) -> Dictionary:
	var best: Dictionary = {}
	var best_key: int = 999999
	for s in state.stocks:
		if is_stock_listed(state, s):
			continue
		var k: int = int(s.get("list_year", 1990)) * 12 + int(s.get("list_month", 12))
		if k < best_key:
			best_key = k
			best = s
	return best


static func get_stock(state: GameState, stock_id: int) -> Dictionary:
	for s in state.stocks:
		if int(s.get("id", -1)) == stock_id:
			return s
	return {}


static func _sector_wave_drift(year: int, _month: int, cat_id: int) -> float:
	if year >= 2000 and year <= 2012 and cat_id == 17:
		return 0.004
	if year >= 2008 and year <= 2020 and cat_id == 18:
		return 0.005
	if year >= 2013 and cat_id == 19:
		return 0.004
	if year >= 2020 and cat_id == 20:
		return 0.005
	return 0.0


static func is_stock_in_wave(year: int, cat_id: int) -> bool:
	return _sector_wave_drift(year, 1, cat_id) > 0.0


static func max_position_value_per_stock(state: GameState, stock: Dictionary = {}) -> int:
	# 单只股票持仓上限随物价 CPI 扩容（v3.7 匹配 B1-B7 真实成本后的净资产量级），叠加流派系数与浪潮期 0.25× 限额
	var base_cap: float = 1150000.0 * EstateSim.era_ops_mult(state.year)
	var strat_cap_m: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("stock_cap_mult", 1.0))
	var wave_m: float = 1.0
	if not stock.is_empty() and not bool(stock.get("is_player", false)):
		if is_stock_in_wave(state.year, int(stock.get("category_id", -1))):
			wave_m = 0.25
	return maxi(100000, int(round(base_cap * strat_cap_m * wave_m / 100000.0)) * 100000)


static func buy_stock(state: GameState, stock_id: int, shares: int) -> Dictionary:
	if not is_market_open(state):
		return {"ok": false, "msg": "沪深证券交易所尚未开市（预计 1990年12月 鸣锣开业），当前仅开放中关村银行信贷。"}
	if shares <= 0:
		return {"ok": false, "msg": "买入股数必须大于 0。"}
	var st: Dictionary = get_stock(state, stock_id)
	if st.is_empty():
		return {"ok": false, "msg": "未找到该股票。"}
	if bool(st.get("is_player", false)) or int(st.get("id", -1)) == 999:
		return {"ok": false, "msg": "本公司股票（ZGC8888）受创始人持股与上市公司合规监管约束，请通过右侧【本公司市值管理】执行股份回购或年度分红。"}
	if not is_stock_listed(state, st):
		return {"ok": false, "msg": "【%s】尚未挂牌上市（预计 %d年%02d月 IPO）。" % [String(st.get("name", "")), int(st.get("list_year", 1992)), int(st.get("list_month", 1))]}
	var price: float = float(st.get("price", 10.0))
	var old_sh: int = int(st.get("held_shares", 0))
	var pos_cap: int = max_position_value_per_stock(state, st)
	var after_val: int = int(round(float(old_sh + shares) * price))
	if after_val > pos_cap and not bool(st.get("is_player", false)):
		return {"ok": false, "msg": "证监会单票举牌限制：单只股票市值上限为 %s，当前已接近上限，请分散配置或投资实业！" % ThemeFactory.fmt_compact_money(pos_cap)}
	var gross: float = price * float(shares)
	var fee_free: bool = bool(state.founder_talent().get("stock_fee_free", false))
	var fee: int = 0 if fee_free else maxi(10, int(round(gross * TRADE_FEE_RATE)))
	# 保守取整（买向上、卖向下）彻底杜绝免佣主角拆单四舍五入无风险套利
	var total_cost: int = int(ceil(gross)) + fee
	if state.cash < total_cost:
		return {"ok": false, "msg": "买入 %d 股需 ¥%d（含手续费 ¥%d），现金不足。" % [shares, total_cost, fee]}
	state.cash -= total_cost
	state.record_ledger("investing_out", total_cost)
	var old_avg: float = float(st.get("avg_cost", 0.0))
	var new_sh: int = old_sh + shares
	st["avg_cost"] = snappedf(((float(old_sh) * old_avg) + float(total_cost)) / float(new_sh), 0.01)
	st["held_shares"] = new_sh
	st["last_buy_turn"] = state.turn_index
	if int(st.get("bought_this_turn_idx", -99)) == state.turn_index:
		st["bought_this_turn_shares"] = int(st.get("bought_this_turn_shares", 0)) + shares
	else:
		st["bought_this_turn_idx"] = state.turn_index
		st["bought_this_turn_shares"] = shares
	return {"ok": true, "msg": "买入【%s】%d 股（均价 ¥%.2f，总付 ¥%d）。" % [String(st["name"]), shares, float(st["avg_cost"]), total_cost]}


static func sell_stock(state: GameState, stock_id: int, shares: int) -> Dictionary:
	if not is_market_open(state):
		return {"ok": false, "msg": "沪深证券交易所尚未开市，当前无法交易股票。"}
	if shares <= 0:
		return {"ok": false, "msg": "卖出股数必须大于 0。"}
	var st: Dictionary = get_stock(state, stock_id)
	if st.is_empty():
		return {"ok": false, "msg": "未找到该股票。"}
	if bool(st.get("is_player", false)) or int(st.get("id", -1)) == 999:
		return {"ok": false, "msg": "本公司股票（ZGC8888）属创始人原始股及公司回购持仓，不可通过散户通道直接抛售减持。"}
	var held: int = int(st.get("held_shares", 0))
	var sell_n: int = mini(held, shares)
	if sell_n <= 0:
		return {"ok": false, "msg": "当前未持有该股票。"}
	var price: float = float(st.get("price", 10.0))
	var avg: float = float(st.get("avg_cost", price))
	var gross: float = price * float(sell_n)
	var fee_free: bool = bool(state.founder_talent().get("stock_fee_free", false))
	var fee: int = 0 if fee_free else maxi(10, int(round(gross * TRADE_FEE_RATE)))
	var net_recv: int = maxi(0, int(floor(gross)) - fee)
	var pnl: int = net_recv - int(round(avg * float(sell_n)))
	state.cash += net_recv
	state.record_ledger("investing_in", net_recv)
	state.stock_realized_profit += pnl
	st["held_shares"] = held - sell_n
	if int(st.get("bought_this_turn_idx", -99)) == state.turn_index:
		st["bought_this_turn_shares"] = maxi(0, int(st.get("bought_this_turn_shares", 0)) - sell_n)
	if int(st["held_shares"]) == 0:
		st["avg_cost"] = 0.0
	var sign_s: String = "+" if pnl >= 0 else ""
	return {"ok": true, "msg": "卖出【%s】%d 股，到账 ¥%d（本次盈亏 %s¥%d）。" % [String(st["name"]), sell_n, net_recv, sign_s, pnl]}


static func portfolio_unrealized_pnl(state: GameState) -> int:
	var pnl: float = 0.0
	for s in state.stocks:
		var h: int = int(s.get("held_shares", 0))
		if h > 0:
			pnl += (float(s.get("price", 0.0)) - float(s.get("avg_cost", 0.0))) * float(h)
	return int(round(pnl))


static func max_bank_credit(state: GameState, data: DataLoader) -> int:
	var freeze_v: Variant = state.get("bridge_loan_freeze_until")
	if freeze_v != null and int(freeze_v) > state.turn_index:
		return 0
	var nw: int = maxi(50000, state.net_worth(data))
	var econ_m: float = EstateSim.era_economy_mult(state.year)
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var strat_cr: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var strat_cr_m: float = float(strat_cr.get("credit_mult", 1.0))
	var winter_v: Variant = state.get("winter_credit_penalty_year")
	var winter_m: float = 0.70 if (winter_v != null and int(winter_v) == state.year) else 1.0
	var base_cap: int = int(round(15000000.0 * econ_m))
	var max_cap: int = int(round(20000000.0 * econ_m * maxf(1.0, strat_cr_m) * winter_m))
	var base_limit: float = float(clampi(int(round(float(nw) * 0.45)) + int(round(float(state.reputation) * 2500.0 * ops_m)), 100000, base_cap))
	var trust_m: float = 0.70 if state.inst_trust < 35 else 1.0
	var credit_mult: float = (1.0 + float(TalentSim.mgmt_bonus_summary(state).get("credit_bonus", 0.0)) + float(EstateSim.district_bonus_summary(state, data).get("office_credit_bonus", 0.0)) + float(strat_cr.get("credit_mult_bonus", 0.0))) * strat_cr_m * winter_m * trust_m
	var min_floor: int = maxi(50000, int(round(100000.0 * winter_m)))
	var limit: int = clampi(int(round(base_limit * credit_mult)), min_floor, maxi(min_floor, max_cap))
	return maxi(0, limit - state.debt)


static func effective_bank_loan_monthly_rate(state: GameState) -> float:
	# v3.7 四档难度接入基准月息（轻松 0.80% / 标准 0.90% / 挑战 0.95% / 硬核 1.00%），取代旧硬核额外 1.25×
	var base_rate: float = BASE_BANK_LOAN_MONTHLY_RATE
	if state != null:
		base_rate = float(TurnEngine.difficulty_profile(state.npc_difficulty).get("loan_monthly_rate", BASE_BANK_LOAN_MONTHLY_RATE))
	var perk_mult: float = float(state.founder_talent().get("loan_rate_mult", 1.0)) if state != null else 1.0
	var exec_disc: float = float(TalentSim.executive_bonus_summary(state).get("loan_rate_discount", 0.0)) if state != null else 0.0
	var cfo_mult: float = maxf(0.50, 1.0 - exec_disc)
	return base_rate * perk_mult * cfo_mult


static func take_bank_loan(state: GameState, data: DataLoader, amount: int) -> Dictionary:
	if state.challenge_mode == "no_loan":
		return {"ok": false, "msg": "【零借贷纯净挑战】已开启：本局禁止向银行申请新贷款！"}
	if amount <= 0:
		return {"ok": false, "msg": "贷款金额必须大于 0。"}
	var avail: int = max_bank_credit(state, data)
	if amount > avail:
		return {"ok": false, "msg": "中关村银行当前最高可授信额度为 ¥%d。" % avail}
	var loan_rate: float = effective_bank_loan_monthly_rate(state)
	state.cash += amount
	state.add_debt(amount, loan_rate)
	state.record_ledger("financing_in", amount)
	return {"ok": true, "msg": "获批中关村银行科技发展贷 ¥%d（新综合月息 %.2f%%），资金已到账。" % [amount, state.debt_monthly_rate * 100.0]}


static func ipo_requirements(state: GameState, data: DataLoader) -> Dictionary:
	var nw: int = state.net_worth(data)
	var ipo_open: bool = is_ipo_open(state)
	var need_nw: int = 3000000
	if state.start_year > 1984:
		need_nw = int(round(3000000.0 * maxf(1.0, EstateSim.era_economy_mult(state.start_year) * 0.25) / 100000.0)) * 100000
	var ok_nw: bool = nw >= need_nw
	var ok_rep: bool = state.reputation >= 60
	var ok_prod: bool = state.self_developed_product_count() >= 2
	var ok_debt: bool = state.debt <= nw / 4
	var ok_eq: bool = (not state.ipo_completed) or (state.ipo_external_equity_pct + 0.06 <= 0.4501)
	var can_list_zgc: bool = ((not state.ipo_completed) or state.listing_venue == "na") and state.listing_venue != "privatized" and ok_eq
	return {
		"open": ipo_open,
		"eligible": ipo_open and can_list_zgc and ok_nw and ok_rep and ok_prod and ok_debt,
		"net_worth": nw,
		"need_net_worth": need_nw,
		"ok_nw": ok_nw,
		"ok_rep": ok_rep,
		"ok_prod": ok_prod,
		"ok_debt": ok_debt,
		"ok_eq": ok_eq,
	}


static func execute_ipo(state: GameState, data: DataLoader) -> Dictionary:
	if not is_ipo_open(state):
		return {"ok": false, "msg": "股份制企业 IPO 通道将于 1992年04月 南巡改革浪潮后正式开放！"}
	if state.listing_venue == "privatized":
		return {"ok": false, "msg": "公司已完成私有化退市，不再重复发起国内 IPO。"}
	if state.ipo_completed and state.listing_venue != "na":
		return {"ok": false, "msg": "贵公司已完成 IPO 上市！"}
	if state.listing_venue == "na" and state.ipo_external_equity_pct + 0.06 > 0.4501:
		return {"ok": false, "msg": "外部公众股比已接近 45% 控股权红线，无法再回境内二次公开发行。"}
	var req: Dictionary = ipo_requirements(state, data)
	if not bool(req["eligible"]):
		return {"ok": false, "msg": "尚未满足上市条件（需净资产≥%s、声望≥60、自研≥2款且负债率低）。" % ThemeFactory.fmt_compact_money(int(req["need_net_worth"]))}
	var nw: int = int(req["net_worth"])
	var strat_ipo: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var raise_cap: int = maxi(25000000, int(round(12000000.0 * EstateSim.era_economy_mult(state.year))))
	var raise_cash: int = clampi(int(round(float(nw) * 0.42 * float(strat_ipo.get("ipo_raise_mult", 1.0)))), 1500000, raise_cap)
	var val_new: int = int(round(float(nw) * 3.0 * float(strat_ipo.get("ipo_price_mult", 1.0))))
	var raw_dil_add: float = float(strat_ipo.get("ipo_dilution_add", 0.0))
	var dil_add: float = (raw_dil_add / 100.0) if raw_dil_add > 1.0 else raw_dil_add
	var ipo_dilute: float = clampf(float(raise_cash) / maxf(1.0, float(val_new)), 0.12, 0.22) + maxf(0.0, dil_add)
	ipo_dilute = clampf(ipo_dilute, 0.12, 0.32)
	var rem_eq: float = maxf(0.0, 0.45 - state.ipo_external_equity_pct)
	if state.listing_venue == "na" and ipo_dilute > rem_eq:
		var scale_eq: float = clampf(rem_eq / maxf(0.01, ipo_dilute), 0.20, 1.0)
		ipo_dilute = rem_eq
		raise_cash = maxi(500000, int(round(float(raise_cash) * scale_eq)))
	state.cash += raise_cash
	state.record_ledger("financing_in", raise_cash)
	state.ipo_completed = true
	state.listing_venue = "dual" if state.listing_venue == "na" else "zgc"
	state.ipo_valuation = maxi(state.ipo_valuation, val_new)
	state.ipo_year = state.year
	state.ipo_month = state.month
	state.ipo_external_equity_pct = clampf(state.ipo_external_equity_pct + ipo_dilute, 0.0, 0.45)
	state.add_reputation(15)
	# 在科创股市正式挂牌本公司股票（total_shares = 创始人持仓 + 真实外部流通股本，确保私有化与回购比例精确对应外部股比）
	var ipo_price: float = snappedf(clampf(float(nw) * float(strat_ipo.get("ipo_price_mult", 1.0)) / maxf(60000.0, 45000.0 * EstateSim.era_ops_mult(state.year)), 28.0, 260.0), 0.01)
	var founder_shares: int = 10000
	var target_tot_sh: int = maxi(11500, int(round(float(founder_shares) / maxf(0.55, 1.0 - state.ipo_external_equity_pct))))
	var float_shares: int = maxi(1500, target_tot_sh - founder_shares)
	var founder_equity_val: int = int(round(float(founder_shares) * ipo_price))
	var existing_ps: Dictionary = _find_player_stock(state)
	if not existing_ps.is_empty():
		var cur_p_ex: float = maxf(1.0, float(existing_ps.get("price", ipo_price)))
		existing_ps["high"] = maxf(float(existing_ps.get("high", ipo_price * 2.5)), ipo_price * 2.5)
		existing_ps["sector_boost"] = maxf(float(existing_ps.get("sector_boost", 0.0)), 0.04)
		founder_shares = int(existing_ps.get("held_shares", 10000))
		var target_dual_tot: int = maxi(founder_shares + 1500, int(round(float(founder_shares) / maxf(0.55, 1.0 - state.ipo_external_equity_pct))))
		existing_ps["total_shares"] = maxi(int(existing_ps.get("total_shares", founder_shares)), target_dual_tot)
		founder_equity_val = int(round(float(founder_shares) * cur_p_ex))
	else:
		state.stocks.insert(0, {
			"id": 999,
			"code": "ZGC8888",
			"name": state.company_name.left(6) + "(本公司)",
			"category_id": 0,
			"price": ipo_price,
			"prev_price": ipo_price,
			"high": ipo_price * 2.5,
			"low": ipo_price * 0.4,
			"history": [ipo_price, ipo_price, ipo_price, ipo_price],
			"held_shares": founder_shares,
			"avg_cost": ipo_price,
			"total_shares": founder_shares + float_shares,
			"float_scoped": true,
			"last_buy_turn": state.turn_index,
			"bought_this_turn_idx": state.turn_index,
			"bought_this_turn_shares": founder_shares,
			"sector_boost": 0.04,
			"is_player": true,
		})
	EstateSim.refresh_office_tier(state)
	var board_lbl: String = ProgressionSim.listing_board_label(state.year, state.month)
	state.add_chronicle("敲钟上市", "成功登陆%s（ZGC8888）：公司到账募资现金 %s（公开发行稀释 %.1f%% 股权），创始人获授 %d 股（账面市值 %s）！" % [
		board_lbl,
		ThemeFactory.fmt_compact_money(raise_cash),
		ipo_dilute * 100.0,
		founder_shares,
		ThemeFactory.fmt_compact_money(founder_equity_val),
	])
	return {
		"ok": true,
		"msg": "敲钟上市成功（ZGC8888）！公司到账募集现金 %s（公众股稀释 %.1f%%）；创始人获授 %d 股（发行价 ¥%.2f · 账面市值 %s）！" % [
			ThemeFactory.fmt_compact_money(raise_cash),
			ipo_dilute * 100.0,
			founder_shares,
			ipo_price,
			ThemeFactory.fmt_compact_money(founder_equity_val),
		],
		"raised": raise_cash,
		"ipo_venue": "zgc",
		"dilute_pct": ipo_dilute,
		"founder_shares": founder_shares,
		"ipo_price": ipo_price,
		"founder_equity_val": founder_equity_val,
	}


static func _find_player_stock(state: GameState) -> Dictionary:
	for s in state.stocks:
		var sd: Dictionary = s as Dictionary
		if bool(sd.get("is_player", false)) or int(sd.get("id", -1)) == 999:
			return sd
	return {}


static func _buyback_plan(ps: Dictionary, cost: int, ext_pct: float = 0.20, ref_val: int = 0) -> Dictionary:
	# 回购按市价成交并严格受公众流通股本（total_shares - held_shares）约束：
	# 既杜绝创始人持股超逾总股本 100%，也在公众流通盘缩窄时平滑收敛拉盘幅度。
	var old_p: float = maxf(1.0, float(ps.get("price", 40.0)))
	var high_p: float = float(ps.get("high", old_p * 3.0))
	if ps.is_empty():
		return {"old_p": old_p, "new_p": old_p, "boost": 0.0, "add_shares": 0, "actual_cost": cost, "max_float": 0}
	var held_sh: int = maxi(0, int(ps.get("held_shares", 10000)))
	var raw_tot: int = int(ps.get("total_shares", 0))
	var eff_tot: int = maxi(held_sh, raw_tot) if raw_tot > 0 else maxi(1, held_sh) * 10
	var max_float: int = maxi(0, eff_tot - held_sh)
	if max_float <= 0:
		return {"old_p": old_p, "new_p": old_p, "boost": 0.0, "add_shares": 0, "actual_cost": 0, "max_float": 0}
	var float_mkt_val: float = float(max_float) * old_p
	var eff_ext: float = clampf(ext_pct, 0.05, 0.45)
	var mkt_cap: float = maxf(float(maxi(0, ref_val)), maxf(float(eff_tot) * old_p, float_mkt_val / eff_ext))
	var float_damp: float = clampf(eff_ext / 0.12, 0.25, 1.0) if bool(ps.get("float_scoped", false)) else clampf((float(max_float) / float(maxi(1, eff_tot))) / 0.25, 0.15, 1.0)
	var boost: float = clampf(0.085 * float(cost) / maxf(1.0, mkt_cap), 0.005, 0.085) * float_damp
	var new_p: float = snappedf(minf(high_p, old_p * (1.0 + boost)), 0.01)
	var raw_shares: int = maxi(1, int(round(float(cost) / maxf(0.01, new_p))))
	var add_shares: int = mini(max_float, raw_shares)
	var actual_cost: int = cost if add_shares == raw_shares else mini(cost, maxi(1, int(round(float(add_shares) * new_p))))
	return {"old_p": old_p, "new_p": new_p, "boost": boost, "add_shares": add_shares, "actual_cost": actual_cost, "max_float": max_float}


static func share_buyback_preview(state: GameState) -> Dictionary:
	var ps: Dictionary = _find_player_stock(state)
	var cd_left: int = maxi(0, 6 - (state.turn_index - state.last_buyback_turn))
	var base_cost: int = maxi(400000, int(round(350000.0 * EstateSim.era_ops_mult(state.year))))
	if not ps.is_empty():
		base_cost = maxi(base_cost, int(round(float(ps.get("price", 40.0)) * 1200.0)))
	var safe_floor: int = maxi(150000, int(state.last_turn_breakdown.get("fixed_cost", 50000)) * 3)
	var plan: Dictionary = _buyback_plan(ps, base_cost, state.ipo_external_equity_pct, state.ipo_valuation)
	var eff_cost: int = int(plan.get("actual_cost", base_cost)) if int(plan.get("max_float", 0)) > 0 else base_cost
	var float_exhausted: bool = not ps.is_empty() and int(plan.get("max_float", 0)) <= 0
	var blackout_bb: bool = bool(state.short_war.get("active", false)) or CapitalShortSim.is_insider_blackout(state)
	return {
		"available": state.ipo_completed and state.listing_venue != "privatized" and not blackout_bb and not ps.is_empty() and cd_left == 0 and not float_exhausted,
		"float_exhausted": float_exhausted,
		"cooldown_left": cd_left,
		"cost": eff_cost,
		"can_afford": (not float_exhausted) and state.cash >= eff_cost + safe_floor,
		"safe_floor": safe_floor,
		"price_boost_pct": int(round(float(plan["boost"]) * 1000.0)) / 10.0,
		"add_shares": int(plan["add_shares"]),
		"rep_gain": 3,
	}


static func execute_share_buyback(state: GameState) -> Dictionary:
	if not state.ipo_completed or state.listing_venue == "privatized":
		return {"ok": false, "msg": "仅限已完成 IPO 上市的企业发起股份回购。"}
	if bool(state.short_war.get("active", false)) or CapitalShortSim.is_insider_blackout(state):
		return {"ok": false, "msg": "做空战与内幕静默期内禁止常规二级市场回购，请在做空反击面板按战时底价执行。"}
	var ps: Dictionary = _find_player_stock(state)
	if ps.is_empty():
		return {"ok": false, "msg": "未找到本公司挂牌股票记录。"}
	var pv: Dictionary = share_buyback_preview(state)
	if bool(pv.get("float_exhausted", false)):
		return {"ok": false, "msg": "本公司公众流通股已全部回购完毕，无需继续回购。"}
	if int(pv["cooldown_left"]) > 0:
		return {"ok": false, "msg": "股份回购冷却中（还需等待 %d 个月）。" % int(pv["cooldown_left"])}
	var cost: int = int(pv["cost"])
	var safe_f: int = int(pv["safe_floor"])
	if state.cash < cost:
		return {"ok": false, "msg": "回购需资金 %s，当前现金不足。" % ThemeFactory.fmt_compact_money(cost)}
	if state.cash < cost + safe_f:
		return {"ok": false, "msg": "为保障经营安全，回购后须保留至少 3 个月固定支出安全垫（%s）。" % ThemeFactory.fmt_compact_money(safe_f)}
	var plan: Dictionary = _buyback_plan(ps, cost, state.ipo_external_equity_pct, state.ipo_valuation)
	var add_shares: int = int(plan["add_shares"])
	var actual_cost: int = int(plan.get("actual_cost", cost))
	if add_shares <= 0 or actual_cost <= 0:
		return {"ok": false, "msg": "本公司公众流通股已全部回购完毕，无需继续回购。"}
	cost = actual_cost
	state.cash -= cost
	state.record_ledger("financing_out", cost)
	state.last_buyback_turn = state.turn_index
	var old_p: float = float(plan["old_p"])
	var new_p: float = float(plan["new_p"])
	var actual_lift: float = maxf(0.0, (new_p - old_p) / maxf(0.01, old_p))
	var boost_pct: float = actual_lift * 100.0
	var prev_held: int = maxi(0, int(ps.get("held_shares", 10000)))
	var prev_avg: float = float(ps.get("avg_cost", old_p))
	var max_float: int = maxi(0, int(plan.get("max_float", 0)))
	var next_held: int = prev_held + add_shares
	ps["prev_price"] = old_p
	ps["price"] = new_p
	ps["high"] = maxf(float(ps.get("high", new_p)), new_p * 1.15)
	ps["avg_cost"] = snappedf(((float(prev_held) * prev_avg) + float(cost)) / float(maxi(1, next_held)), 0.01)
	ps["held_shares"] = next_held
	if max_float > 0 and state.ipo_external_equity_pct > 0.0:
		var by_sh: float = float(add_shares) / float(max_float)
		var ref_ext_v: float = maxf(1.0, float(maxi(cost, state.ipo_valuation)) * state.ipo_external_equity_pct)
		var rec_r: float = clampf(minf(by_sh, float(cost) / ref_ext_v), 0.0, 1.0)
		state.ipo_external_equity_pct = clampf(state.ipo_external_equity_pct * (1.0 - rec_r), 0.0, 0.45)
	state.ipo_valuation = int(round(float(state.ipo_valuation) * (1.0 + actual_lift)))
	state.add_reputation(3)
	state.add_chronicle("股份回购", "斥资 %s 实施二级市场股份回购，本公司股价拉升至 ¥%.2f（+%.1f%%），市场信心大振！" % [
		ThemeFactory.fmt_compact_money(cost), new_p, boost_pct
	])
	return {
		"ok": true,
		"msg": "股份回购完成！耗资 %s 按市价增持 %d 股，本公司股价升至 ¥%.2f（+%.1f%%，声望 %s）！" % [
			ThemeFactory.fmt_compact_money(cost), add_shares, new_p, boost_pct, GameState.fmt_rep_delta(state.rep_last_delta)
		],
	}


static func annual_dividend_preview(state: GameState) -> Dictionary:
	var already_this_year: bool = (state.last_dividend_year == state.year)
	var base_cost: int = maxi(250000, int(round(220000.0 * EstateSim.era_ops_mult(state.year))))
	var profit_12m: int = 0
	var win_n: int = mini(12, state.history.size())
	for i in range(state.history.size() - win_n, state.history.size()):
		var h_row: Dictionary = state.history[i] as Dictionary
		profit_12m += maxi(0, int(h_row.get("net_profit", 0)))
	var ext_ratio: float = clampf(state.ipo_external_equity_pct, 0.10, 0.45)
	var dyn_div: int = int(round(float(profit_12m) * ext_ratio * 0.30 / 10000.0)) * 10000
	var div_cap: int = maxi(base_cost * 4, int(round(8000000.0 * EstateSim.era_economy_mult(state.year))))
	var cost: int = clampi(maxi(base_cost, dyn_div), base_cost, div_cap)
	return {
		"available": state.ipo_completed and state.listing_venue != "privatized" and not already_this_year,
		"already_paid": already_this_year,
		"cost": cost,
		"can_afford": state.cash >= cost * 2,
		"rep_gain": 4,
	}


static func distribute_annual_dividend(state: GameState) -> Dictionary:
	if not state.ipo_completed or state.listing_venue == "privatized":
		return {"ok": false, "msg": "公司上市后方可派发公众股东年度分红。"}
	var pv: Dictionary = annual_dividend_preview(state)
	if bool(pv["already_paid"]):
		return {"ok": false, "msg": "%d 年度股东分红已派发完毕，请明年再议。" % state.year}
	var cost: int = int(pv["cost"])
	if state.cash < cost * 2:
		return {"ok": false, "msg": "派发年度分红（%s）要求账面现金充裕（至少 2 倍分红额）。" % ThemeFactory.fmt_compact_money(cost)}
	state.cash -= cost
	state.record_ledger("financing_out", cost)
	state.last_dividend_year = state.year
	var ps: Dictionary = _find_player_stock(state)
	if not ps.is_empty():
		var p0: float = float(ps.get("price", 30.0))
		ps["prev_price"] = p0
		ps["price"] = snappedf(p0 * 1.045, 0.01)
		ps["sector_boost"] = minf(0.12, float(ps.get("sector_boost", 0.04)) + 0.01)
	state.add_reputation(4)
	state.add_chronicle("股东分红", "慷慨派发 %d 年度股东现金分红 %s，企业美誉度与长期估值稳步提升！" % [
		state.year, ThemeFactory.fmt_compact_money(cost)
	])
	return {
		"ok": true,
		"msg": "已派发 %d 年度股东分红 %s！长期投资者信心增强，股价稳步上扬，行业声望 %s！" % [
			state.year, ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)
		],
	}


const MAX_SECONDARY_OFFERINGS: int = 3


static func secondary_offering_preview(state: GameState, data: DataLoader) -> Dictionary:
	var ps: Dictionary = _find_player_stock(state)
	var cd_left: int = maxi(0, 36 - (state.turn_index - state.last_offering_turn))
	var rem_uses: int = maxi(0, MAX_SECONDARY_OFFERINGS - state.ipo_offering_count)
	var ab: Dictionary = state.asset_breakdown(data) if data != null else {"gross_net_worth": state.cash, "net_worth": state.cash}
	var gross_nw: int = maxi(1000000, int(ab.get("gross_net_worth", state.cash)))
	var era_cap: int = maxi(10000000, int(round(5000000.0 * EstateSim.era_economy_mult(state.year))))
	var gross_raise: int = clampi(int(round(float(gross_nw) * 0.11 / 10000.0)) * 10000, 650000, era_cap)
	var fee: int = int(round(float(gross_raise) * 0.06 / 1000.0)) * 1000
	var raise_amt: int = maxi(600000, gross_raise - fee)
	# 新股发行按真实投后股比稀释创始人权益，触及 55% 控股权下限时如实截断
	var cur_founder: float = 1.0 - clampf(state.ipo_external_equity_pct, 0.0, 0.45)
	var raw_dilute: float = clampf(float(gross_raise) / float(gross_nw + gross_raise), 0.08, 0.14)
	var new_founder: float = maxf(0.55, cur_founder * (1.0 - raw_dilute))
	var dilute_share: float = maxf(0.0, 1.0 - (new_founder / maxf(0.01, cur_founder)))
	var equity_cap_hit: bool = cur_founder <= 0.5501
	var trust_frozen: bool = CapitalShortSim.is_financing_frozen(state)
	return {
		"available": state.ipo_completed and not ps.is_empty() and cd_left == 0 and rem_uses > 0 and not equity_cap_hit and not trust_frozen,
		"trust_frozen": trust_frozen,
		"equity_cap_reached": equity_cap_hit,
		"cooldown_left": cd_left,
		"remaining_uses": rem_uses,
		"max_uses": MAX_SECONDARY_OFFERINGS,
		"raise_amount": raise_amt,
		"underwriting_fee": fee,
		"equity_dilution_pct": int(round(dilute_share * 100.0)),
		"equity_dilution_ratio": dilute_share,
		"price_drop_pct": 14.0,
		"rep_cost": 5,
	}


static func execute_secondary_offering(state: GameState, data: DataLoader) -> Dictionary:
	if not state.ipo_completed:
		return {"ok": false, "msg": "仅限已完成 IPO 上市的企业发起定向增发募资。"}
	var ps: Dictionary = _find_player_stock(state)
	if ps.is_empty():
		return {"ok": false, "msg": "未找到本公司挂牌股票记录。"}
	var pv: Dictionary = secondary_offering_preview(state, data)
	if bool(pv.get("trust_frozen", false)):
		return {"ok": false, "msg": "机构信任低于 35 或处于战后 12 月禁增发锁定期，暂不可定向增发。"}
	if int(pv["remaining_uses"]) <= 0:
		return {"ok": false, "msg": "本公司已累计完成 %d 次定向增发，达到上市企业终身增发上限。" % MAX_SECONDARY_OFFERINGS}
	if bool(pv.get("equity_cap_reached", false)):
		return {"ok": false, "msg": "外部机构股比已达 45% 上限，为保创始人控股权无法继续定向增发。"}
	if int(pv["cooldown_left"]) > 0:
		return {"ok": false, "msg": "定向增发窗口冷却中（还需等待 %d 个月）。" % int(pv["cooldown_left"])}
	var raise_amt: int = int(pv["raise_amount"])
	var dilute_r: float = float(pv["equity_dilution_ratio"])
	state.cash += raise_amt
	state.record_ledger("financing_in", raise_amt)
	state.last_offering_turn = state.turn_index
	state.ipo_offering_count += 1
	# 按投后比例扣减创始人净股权，并同步稀释外部持股结构
	var cur_founder: float = 1.0 - clampf(state.ipo_external_equity_pct, 0.0, 0.45)
	var new_founder: float = maxf(0.55, cur_founder * (1.0 - dilute_r))
	state.ipo_external_equity_pct = clampf(1.0 - new_founder, 0.0, 0.45)
	var old_p: float = maxf(2.0, float(ps.get("price", 30.0)))
	var lo_b: float = maxf(4.0, float(ps.get("low", 6.0)))
	var new_p: float = snappedf(maxf(lo_b, old_p * 0.86), 0.01)
	ps["prev_price"] = old_p
	ps["price"] = new_p
	var cur_tot: int = maxi(10000, int(ps.get("total_shares", 100000)))
	if dilute_r > 0.0001:
		ps["total_shares"] = int(round(float(cur_tot) / maxf(0.80, 1.0 - dilute_r)))
	state.add_reputation(-5)
	var founder_pct_i: int = int(round(new_founder * 100.0))
	state.add_chronicle("定向增发", "完成第 %d 次定向增发实收 %s（出让机构股比，我方持股降至 %d%%），股价回调至 ¥%.2f。" % [state.ipo_offering_count, ThemeFactory.fmt_compact_money(raise_amt), founder_pct_i, new_p])
	state.record_decision("secondary_offering", "定向增发募资", "第 %d 次增发实收 %s" % [state.ipo_offering_count, ThemeFactory.fmt_compact_money(raise_amt)], {
		"summary": "净到账 %s，创始人股比降至 %d%%，股价 -14%% 至 ¥%.2f（声望 -5）" % [ThemeFactory.fmt_compact_money(raise_amt), founder_pct_i, new_p],
		"tone": "warn",
	})
	return {
		"ok": true,
		"msg": "定向增发完成（%d/%d）！扣除承销费后净到账 %s，创始人股权稀释至 %d%%，股价回调至 ¥%.2f（-14%%，声望 -5）。" % [
			state.ipo_offering_count, MAX_SECONDARY_OFFERINGS, ThemeFactory.fmt_compact_money(raise_amt), founder_pct_i, new_p
		],
		"raised": raise_amt,
	}


static func _estimate_recent_monthly_rev(state: GameState) -> int:
	var n: int = mini(6, state.history.size())
	if n > 0:
		var sum_r: int = 0
		for i in range(state.history.size() - n, state.history.size()):
			var h: Dictionary = state.history[i] as Dictionary
			var full_r: int = int(h.get("sales_revenue", 0)) + int(h.get("other_operating_rev", 0))
			sum_r += maxi(0, full_r if (h.has("sales_revenue") or h.has("other_operating_rev")) else int(h.get("revenue", 0)))
		return maxi(30000, int(round(float(sum_r) / float(n))))
	return maxi(30000, int(round(120000.0 * EstateSim.era_ops_mult(state.year))))


static func ipo_guidance_info(state: GameState) -> Dictionary:
	var g: Dictionary = state.ipo_guidance
	var is_listed: bool = state.ipo_completed and state.listing_venue != "privatized"
	var active: bool = is_listed and not g.is_empty() and int(g.get("year", 0)) == state.year and not bool(g.get("settled", false))
	var rem_months: int = maxi(1, 13 - state.month)
	var base_m: int = _estimate_recent_monthly_rev(state)
	var base_rem: int = base_m * rem_months
	var tiers: Array = [
		{"tier": "conservative", "label": "稳健 +10%", "target": int(round(float(base_rem) * 1.10 / 10000.0)) * 10000, "win_p": 6, "win_r": 3, "lose_p": -8, "lose_r": -2},
		{"tier": "balanced", "label": "进取 +25%", "target": int(round(float(base_rem) * 1.25 / 10000.0)) * 10000, "win_p": 14, "win_r": 6, "lose_p": -14, "lose_r": -4},
		{"tier": "aggressive", "label": "激进 +45%", "target": int(round(float(base_rem) * 1.45 / 10000.0)) * 10000, "win_p": 24, "win_r": 10, "lose_p": -22, "lose_r": -6},
	]
	var cur_prog: int = maxi(0, state.total_revenue - int(g.get("start_total_rev", state.total_revenue))) if active else 0
	var already_done_year: bool = not g.is_empty() and int(g.get("year", 0)) == state.year and bool(g.get("settled", false))
	return {
		"available": is_listed and not active and not already_done_year and state.month <= 9,
		"active": active,
		"settled_this_year": already_done_year,
		"current": g,
		"progress_rev": cur_prog,
		"target_rev": int(g.get("target_rev", 0)) if active else 0,
		"tiers": tiers,
	}


static func set_ipo_guidance(state: GameState, tier: String) -> Dictionary:
	if not state.ipo_completed or state.listing_venue == "privatized":
		return {"ok": false, "msg": "仅限 IPO 上市公司发布年度业绩指引。"}
	var info: Dictionary = ipo_guidance_info(state)
	if not bool(info.get("available", false)):
		return {"ok": false, "msg": "本年度业绩指引已发布或已过发布窗口（每年 1–9 月开放）。"}
	var chosen: Dictionary = {}
	for t_raw in (info.get("tiers", []) as Array):
		var td: Dictionary = t_raw as Dictionary
		if String(td.get("tier", "")) == tier:
			chosen = td
			break
	if chosen.is_empty():
		return {"ok": false, "msg": "无效的业绩指引档位。"}
	var target_r: int = maxi(50000, int(chosen["target"]))
	state.ipo_guidance = {
		"year": state.year,
		"tier": tier,
		"label": String(chosen["label"]),
		"target_rev": target_r,
		"start_total_rev": state.total_revenue,
		"win_p": int(chosen["win_p"]),
		"win_r": int(chosen["win_r"]),
		"lose_p": int(chosen["lose_p"]),
		"lose_r": int(chosen["lose_r"]),
		"settled": false,
	}
	state.add_chronicle("业绩指引", "向%s发布 %d 年度业绩指引【%s】（年末前目标营收 %s）！" % [ProgressionSim.listing_board_label(state.year, state.month), state.year, String(chosen["label"]), ThemeFactory.fmt_compact_money(target_r)])
	state.record_decision("ipo_guidance", "%d 年度业绩指引" % state.year, String(chosen["label"]), {
		"summary": "承诺年底前实现营收 %s（12 月开奖）" % ThemeFactory.fmt_compact_money(target_r),
		"tone": "info",
	})
	return {
		"ok": true,
		"msg": "已向资本市场发布 %d 年度业绩指引【%s】：年末前营收达 %s 将获股价 +%d%%、声望 +%d；未达标则回调 %d%%！" % [
			state.year, String(chosen["label"]), ThemeFactory.fmt_compact_money(target_r), int(chosen["win_p"]), int(chosen["win_r"]), int(chosen["lose_p"])
		],
	}


static func settle_annual_ipo_guidance(state: GameState, events: Array) -> void:
	if not state.ipo_completed or state.listing_venue == "privatized" or state.month != 12 or state.ipo_guidance.is_empty():
		return
	var g: Dictionary = state.ipo_guidance
	if bool(g.get("settled", false)) or int(g.get("year", 0)) != state.year:
		return
	g["settled"] = true
	var actual_rev: int = maxi(0, state.total_revenue - int(g.get("start_total_rev", state.total_revenue)))
	var target_rev: int = maxi(1, int(g.get("target_rev", 1)))
	var beat: bool = actual_rev >= target_rev
	var ps: Dictionary = _find_player_stock(state)
	var pct: int = int(g.get("win_p", 10)) if beat else int(g.get("lose_p", -10))
	var rep_d: int = int(g.get("win_r", 4)) if beat else int(g.get("lose_r", -3))
	if not ps.is_empty():
		var p0: float = maxf(2.0, float(ps.get("price", 30.0)))
		var lo_b: float = maxf(4.0, float(ps.get("low", 6.0)))
		var hi_b: float = maxf(lo_b * 5.0, float(ps.get("high", 260.0)) * (1.0 + float(state.turn_index) / 300.0))
		ps["prev_price"] = p0
		ps["price"] = snappedf(clampf(p0 * (1.0 + float(pct) / 100.0), lo_b, hi_b), 0.01)
	state.add_reputation(rep_d)
	var res_txt: String = (
		"%d 年度业绩指引【%s】超额兑现（实际 %s / 目标 %s）！股价飙升 +%d%%、声望 %s！" % [
			state.year, String(g.get("label", "")), ThemeFactory.fmt_compact_money(actual_rev), ThemeFactory.fmt_compact_money(target_rev), pct, GameState.fmt_rep_delta(state.rep_last_delta)
		]
	) if beat else (
		"%d 年度业绩指引【%s】未能兑现（实际 %s / 目标 %s）！机构下调评级，股价回调 %d%%、声望 %d。" % [
			state.year, String(g.get("label", "")), ThemeFactory.fmt_compact_money(actual_rev), ThemeFactory.fmt_compact_money(target_rev), pct, rep_d
		]
	)
	state.add_chronicle("财报兑现" if beat else "财报失约", res_txt)
	state.record_decision("ipo_guidance_result", "%d 年报考核" % state.year, "兑现指引" if beat else "未达指引", {
		"summary": res_txt,
		"tone": "good" if beat else "bad",
	})
	events.append({
		"type": "ipo_guidance_settled",
		"room": "boss",
		"title": "%d 年报业绩指引%s" % [state.year, "兑现" if beat else "失约"],
		"text": res_txt,
	})


static func boost_sector(state: GameState, category_id: int, delta_boost: float) -> void:
	# 仅向已上市股票施加板块冲击，避免开市前冻结累积到首月集中爆冲
	for s in state.stocks:
		if int(s.get("category_id", -1)) == category_id and is_market_open(state) and is_stock_listed(state, s):
			s["sector_boost"] = clampf(float(s.get("sector_boost", 0.0)) + delta_boost, -0.25, 0.35)


static func _macro_stock_cycle_drift(year: int, month: int) -> float:
	# 还原真实历史宏观牛熊周期：2000-2001 科网泡沫破裂、2008 全球金融危机、2015下/2018 震荡回调
	if (year == 2000 and month >= 6) or (year == 2001 and month <= 9):
		return -0.026
	if year == 2008 and month >= 3 and month <= 11:
		return -0.032
	if (year == 2015 and month >= 7) or (year == 2018 and month >= 5 and month <= 10):
		return -0.018
	if year in [1992, 1996, 2006, 2007, 2014, 2020]:
		return 0.008
	return 0.0


static func player_operating_profit(state: GameState) -> int:
	if state.last_turn_breakdown.is_empty():
		return int(state.last_month_summary.get("net_delta", 0))
	# 玩家股价跟随真实经营利润：主营毛利 + 其他经营收益 − 固定成本 − 当期经营费用。
	# fixed_cost 由 TurnEngine 在月度结算时统一写入，禁止只凭毛利制造永久正漂移。
	return int(state.last_turn_breakdown.get("gross_profit", 0)) + int(state.last_turn_breakdown.get("other_operating_rev", 0)) - int(state.last_turn_breakdown.get("fixed_cost", 0)) - int(state.last_turn_breakdown.get("operating_expense", 0)) - int(state.last_turn_breakdown.get("equipment_depreciation", 0))


static func settle_monthly_stocks(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	settle_stock_results(state, sample_stock_moves(state, data, rng), events)


# 在原先的回合阶段抽取行情，避免推迟财报结算改变 AI、海外波动等系统的随机序列。
static func sample_stock_moves(state: GameState, data: DataLoader, rng: RandomNumberGenerator) -> Dictionary:
	if state.stocks.is_empty():
		init_stocks(state, data)
	var moves := {}
	if not is_market_open(state):
		return moves
	for s in state.stocks:
		if is_stock_listed(state, s):
			var low := maxf(4.0, float(s.get("low", 6.0)))
			var vol := 0.04 if float(s.get("price", 20.0)) < low * 0.75 else 0.10
			moves[int(s.id)] = rng.randf_range(-vol, vol)
	return moves


static func settle_stock_results(state: GameState, moves: Dictionary, events: Array) -> void:
	if not is_market_open(state):
		return
	var dividend_total: int = 0
	var macro_drift: float = _macro_stock_cycle_drift(state.year, state.month)
	for s in state.stocks:
		if not is_stock_listed(state, s):
			continue
		var old_p: float = float(s.get("price", 20.0))
		s["prev_price"] = old_p
		var cat_id: int = int(s.get("category_id", 0))
		# A3-f：时代浪潮温和拉动且不与宏观牛市正向叠加（取 max），退潮后 6 个月每月 -1.2% 泡沫出清
		var wave_drift: float = _sector_wave_drift(state.year, state.month, cat_id)
		var bubble_drag: float = 0.0
		if (state.year == 2013 and state.month >= 1 and state.month <= 6 and cat_id == 17) or (state.year == 2021 and state.month >= 1 and state.month <= 6 and cat_id == 18):
			bubble_drag = -0.012
		var drift: float = 0.003 + maxf(maxf(0.0, macro_drift), wave_drift) + minf(0.0, macro_drift) + bubble_drag
		if bool(s.get("is_player", false)):
			var op_prof: int = player_operating_profit(state)
			drift += 0.012 if op_prof > 0 else -0.014

		var sec_b: float = float(s.get("sector_boost", 0.0))
		drift += sec_b * 0.42
		s["sector_boost"] = sec_b * 0.65

		# 对称对数均值回归 + 软地板困境衰减（消除贴地板必涨期权套利，保证任意低价位月期望均 <=0.9% 贷款利率）
		var lo_b: float = maxf(4.0, float(s.get("low", 6.0)))
		var soft_lo: float = maxf(SOFT_PRICE_FLOOR, lo_b * 0.55)
		var hi_b: float = maxf(lo_b * 5.0, float(s.get("high", 260.0)) * (1.0 + float(state.turn_index) / 300.0))
		var mid_p: float = sqrt(lo_b * hi_b)
		var mr_pull: float = clampf(log(mid_p / maxf(1.0, old_p)) * 0.008, -0.028, 0.005)
		drift += mr_pull
		if old_p < lo_b * 1.20:
			drift -= 0.003
		if old_p < lo_b * 0.75:
			# 深度破发困境区（类 ST 风险）：收窄振幅并压制正向漂移，避免触及软底截断产生免费看涨期权
			drift = minf(drift, -0.008)
		if old_p > hi_b * 0.85:
			drift -= 0.020

		var chg: float = clampf(drift + float(moves.get(int(s.id), 0.0)), -0.18, 0.20)
		var new_p: float = snappedf(clampf(old_p * (1.0 + chg), soft_lo, hi_b), 0.01)

		# 每年 12 月向持股满 1 月以上的老股派发 2.5% 年度股息并等值除权；贴近地板的困境股停发股息（防地板白嫖除权套利）
		var is_own_stock: bool = bool(s.get("is_player", false)) or int(s.get("id", -1)) == 999
		if state.month == 12 and int(s.get("held_shares", 0)) > 0 and not is_own_stock and new_p > lo_b * 1.05:
			var held_n: int = int(s.get("held_shares", 0))
			var bought_now: int = int(s.get("bought_this_turn_shares", 0)) if int(s.get("bought_this_turn_idx", -99)) == state.turn_index else (held_n if int(s.get("last_buy_turn", -99)) == state.turn_index else 0)
			var elig_sh: int = maxi(0, held_n - bought_now)
			if elig_sh > 0:
				dividend_total += int(round(float(elig_sh) * new_p * 0.025))
				var ex_drop: float = 0.025 * (float(elig_sh) / float(held_n))
				new_p = snappedf(maxf(soft_lo, new_p * (1.0 - ex_drop)), 0.01)

		s["price"] = new_p
		var hist: Array = s.get("history", [])
		hist.append(new_p)
		if hist.size() > 24:
			hist.remove_at(0)
		s["history"] = hist

	if dividend_total > 0:
		state.cash += dividend_total
		state.record_ledger("investing_in", dividend_total)
		state.stock_realized_profit += dividend_total
		events.append({
			"type": "stock_dividend",
			"room": "boss",
			"title": "年度科技股分红",
			"amount": dividend_total,
			"text": "年末持股分红到账 ¥%d！" % dividend_total,
		})
	# A2-a：资本运作流派上市后每年 12 月若当年净利为正，按 capital_mandatory_div_rate 强制派发现金分红
	if state.ipo_completed and state.listing_venue != "privatized" and state.month == 12:
		var strat_div: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
		var mand_div_on: bool = bool(strat_div.get("capital_mandatory_div", false))
		if not mand_div_on:
			var doc_div: Variant = state.get("doctrine")
			if doc_div != null and String(doc_div) == "capital":
				mand_div_on = true
		var mand_div_rate: float = float(strat_div.get("capital_mandatory_div_rate", 0.105)) if mand_div_on else 0.0
		if mand_div_on and mand_div_rate > 0.0:
			var yr_prefix: String = "%d年" % state.year
			var annual_net: int = player_operating_profit(state)
			for h_raw in state.history:
				var h_d: Dictionary = h_raw as Dictionary
				var same_year: bool = int(h_d["settled_year"]) == state.year if h_d.has("settled_year") else String(h_d.get("date", "")).begins_with(yr_prefix)
				if same_year:
					annual_net += int(h_d.get("gross_profit", 0)) + int(h_d.get("other_operating_rev", 0)) - int(h_d.get("fixed_cost", 0)) - int(h_d.get("operating_expense", 0)) - int(h_d.get("equipment_depreciation", 0))
			if annual_net > 0:
				var mand_div: int = mini(maxi(0, state.cash), int(round(float(annual_net) * mand_div_rate)))
				if mand_div > 0:
					state.cash -= mand_div
					state.record_ledger("financing_out", mand_div)
					events.append({
						"type": "capital_mandatory_dividend",
						"room": "finance",
						"title": "资本流派强制年度分红",
						"amount": -mand_div,
						"text": "作为资本运作路线上市公司，按 %d 年度经营净利（%s）的 %s%% 向公众股东强制派发现金分红 %s。" % [
							state.year, ThemeFactory.fmt_compact_money(annual_net), str(snappedf(mand_div_rate * 100.0, 0.1)), ThemeFactory.fmt_compact_money(mand_div)
						],
					})
	settle_annual_ipo_guidance(state, events)
