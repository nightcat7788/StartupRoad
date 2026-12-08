class_name StockSim
extends RefCounted

const TRADE_FEE_RATE: float = 0.002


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


static func max_position_value_per_stock(state: GameState) -> int:
	# 单只股票持仓上限随年代扩容（1991≈¥350万 -> 2005≈¥1,020万 -> 2026≈¥2,700万），让股市辅助资本运作而不替代主业
	return int(round(2000000.0 * EstateSim.era_economy_mult(state.year) / 100000.0)) * 100000


static func buy_stock(state: GameState, stock_id: int, shares: int) -> Dictionary:
	if not is_market_open(state):
		return {"ok": false, "msg": "沪深证券交易所尚未开市（预计 1990年12月 鸣锣开业），当前仅开放中关村银行信贷。"}
	if shares <= 0:
		return {"ok": false, "msg": "买入股数必须大于 0。"}
	var st: Dictionary = get_stock(state, stock_id)
	if st.is_empty():
		return {"ok": false, "msg": "未找到该股票。"}
	if not is_stock_listed(state, st):
		return {"ok": false, "msg": "【%s】尚未挂牌上市（预计 %d年%02d月 IPO）。" % [String(st.get("name", "")), int(st.get("list_year", 1992)), int(st.get("list_month", 1))]}
	var price: float = float(st.get("price", 10.0))
	var old_sh: int = int(st.get("held_shares", 0))
	var pos_cap: int = max_position_value_per_stock(state)
	var after_val: int = int(round(float(old_sh + shares) * price))
	if after_val > pos_cap and not bool(st.get("is_player", false)):
		return {"ok": false, "msg": "证监会单票举牌限制：单只股票市值上限为 %s，当前已接近上限，请分散配置或投资实业！" % ThemeFactory.fmt_compact_money(pos_cap)}
	var gross: float = price * float(shares)
	var fee_free: bool = bool(EstateSim.protagonist_perk_info(state.protagonist_id).get("stock_fee_free", false))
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
	var held: int = int(st.get("held_shares", 0))
	var sell_n: int = mini(held, shares)
	if sell_n <= 0:
		return {"ok": false, "msg": "当前未持有该股票。"}
	var price: float = float(st.get("price", 10.0))
	var avg: float = float(st.get("avg_cost", price))
	var gross: float = price * float(sell_n)
	var fee_free: bool = bool(EstateSim.protagonist_perk_info(state.protagonist_id).get("stock_fee_free", false))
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
	var nw: int = maxi(50000, state.net_worth(data))
	var econ_m: float = EstateSim.era_economy_mult(state.year)
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var base_cap: int = int(round(15000000.0 * econ_m))
	var max_cap: int = int(round(20000000.0 * econ_m))
	var base_limit: float = float(clampi(int(round(float(nw) * 0.45)) + int(round(float(state.reputation) * 2500.0 * ops_m)), 100000, base_cap))
	var credit_mult: float = 1.0 + float(TalentSim.mgmt_bonus_summary(state).get("credit_bonus", 0.0)) + float(EstateSim.district_bonus_summary(state, data).get("office_credit_bonus", 0.0))
	var limit: int = clampi(int(round(base_limit * credit_mult)), 100000, max_cap)
	return maxi(0, limit - state.debt)


static func take_bank_loan(state: GameState, data: DataLoader, amount: int) -> Dictionary:
	if amount <= 0:
		return {"ok": false, "msg": "贷款金额必须大于 0。"}
	var avail: int = max_bank_credit(state, data)
	if amount > avail:
		return {"ok": false, "msg": "中关村银行当前最高可授信额度为 ¥%d。" % avail}
	var loan_rate: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("loan_rate", 0.0065))
	var old_debt: int = state.debt
	var old_rate: float = state.debt_monthly_rate
	state.cash += amount
	state.debt = old_debt + amount
	state.debt_cycle_peak = maxi(state.debt_cycle_peak, state.debt)
	state.record_ledger("financing_in", amount)
	if old_debt > 0 and old_rate > 0.0001:
		state.debt_monthly_rate = (float(old_debt) * old_rate + float(amount) * loan_rate) / float(state.debt)
	else:
		state.debt_monthly_rate = loan_rate
	return {"ok": true, "msg": "获批中关村银行科技发展贷 ¥%d（新综合月息 %.2f%%），资金已到账。" % [amount, state.debt_monthly_rate * 100.0]}


static func ipo_requirements(state: GameState, data: DataLoader) -> Dictionary:
	var nw: int = state.net_worth(data)
	var ipo_open: bool = is_ipo_open(state)
	var ok_nw: bool = nw >= 3000000
	var ok_rep: bool = state.reputation >= 60
	var ok_prod: bool = maxi(state.own_products.size(), state.total_own_products_launched) >= 2
	var ok_debt: bool = state.debt <= nw / 4
	return {
		"open": ipo_open,
		"eligible": ipo_open and (not state.ipo_completed) and ok_nw and ok_rep and ok_prod and ok_debt,
		"net_worth": nw,
		"need_net_worth": 3000000,
		"ok_nw": ok_nw,
		"ok_rep": ok_rep,
		"ok_prod": ok_prod,
		"ok_debt": ok_debt,
	}


static func execute_ipo(state: GameState, data: DataLoader) -> Dictionary:
	if not is_ipo_open(state):
		return {"ok": false, "msg": "股份制企业 IPO 通道将于 1992年04月 南巡改革浪潮后正式开放！"}
	if state.ipo_completed:
		return {"ok": false, "msg": "贵公司已完成 IPO 上市！"}
	var req: Dictionary = ipo_requirements(state, data)
	if not bool(req["eligible"]):
		return {"ok": false, "msg": "尚未满足上市条件（需净资产≥¥300万、声望≥60、自研≥2款且负债率低）。"}
	var nw: int = int(req["net_worth"])
	var raise_cap: int = maxi(25000000, int(round(12000000.0 * EstateSim.era_economy_mult(state.year))))
	var raise_cash: int = clampi(int(round(float(nw) * 0.42)), 1500000, raise_cap)
	state.cash += raise_cash
	state.record_ledger("financing_in", raise_cash)
	state.ipo_completed = true
	state.ipo_valuation = nw * 3
	state.ipo_year = state.year
	state.reputation = mini(100, state.reputation + 15)
	# 在科创股市正式挂牌本公司股票（第 21 只）
	var ipo_price: float = snappedf(clampf(float(nw) / maxf(60000.0, 45000.0 * EstateSim.era_ops_mult(state.year)), 28.0, 260.0), 0.01)
	var founder_shares: int = 10000
	var founder_equity_val: int = int(round(float(founder_shares) * ipo_price))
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
		"last_buy_turn": state.turn_index,
		"bought_this_turn_idx": state.turn_index,
		"bought_this_turn_shares": founder_shares,
		"sector_boost": 0.04,
		"is_player": true,
	})
	EstateSim.refresh_office_tier(state)
	state.add_chronicle("敲钟上市", "成功登陆科创板（ZGC8888）：公司到账募资现金 %s，创始人获授 %d 股（账面市值 %s）！" % [
		ThemeFactory.fmt_compact_money(raise_cash),
		founder_shares,
		ThemeFactory.fmt_compact_money(founder_equity_val),
	])
	return {
		"ok": true,
		"msg": "敲钟上市成功（ZGC8888）！公司到账募集现金 %s（可用于经营与补货）；创始人获授 %d 股（发行价 ¥%.2f · 账面市值 %s，计入净资产但不可直接用于补货）！" % [
			ThemeFactory.fmt_compact_money(raise_cash),
			founder_shares,
			ipo_price,
			ThemeFactory.fmt_compact_money(founder_equity_val),
		],
		"raised": raise_cash,
		"founder_shares": founder_shares,
		"ipo_price": ipo_price,
		"founder_equity_val": founder_equity_val,
	}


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


static func settle_monthly_stocks(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state.stocks.is_empty():
		init_stocks(state, data)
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
		var drift: float = 0.003 + macro_drift
		# 时代浪潮温和拉动对应新经济赛道（避免单边暴涨取代主业）
		if state.year >= 2000 and state.year <= 2012 and cat_id == 17:
			drift += 0.010
		elif state.year >= 2008 and state.year <= 2020 and cat_id == 18:
			drift += 0.012
		elif state.year >= 2013 and cat_id == 19:
			drift += 0.010
		elif state.year >= 2020 and cat_id == 20:
			drift += 0.014
		elif bool(s.get("is_player", false)):
			var op_prof: int = int(state.last_turn_breakdown.get("gross_profit", 0)) + int(state.last_turn_breakdown.get("other_operating_rev", 0)) - int(state.last_turn_breakdown.get("fixed_cost", 0))
			if state.last_turn_breakdown.is_empty():
				op_prof = int(state.last_month_summary.get("net_delta", 0))
			drift += 0.012 if op_prof > 0 else -0.014

		var sec_b: float = float(s.get("sector_boost", 0.0))
		drift += sec_b * 0.42
		s["sector_boost"] = sec_b * 0.65

		# 均值回归防止 43 年价格数值爆炸或跌穿地板
		var lo_b: float = maxf(4.0, float(s.get("low", 6.0)))
		var hi_b: float = maxf(lo_b * 5.0, float(s.get("high", 260.0)) * (1.0 + float(state.turn_index) / 300.0))
		if old_p > hi_b * 0.82:
			drift -= 0.042
		elif old_p < lo_b * 1.30:
			drift += 0.036

		var chg: float = clampf(drift + rng.randf_range(-0.10, 0.10), -0.18, 0.20)
		var new_p: float = snappedf(clampf(old_p * (1.0 + chg), lo_b, hi_b), 0.01)

		# 每年 12 月向持股满 1 月以上的老股派发 2.5% 年度股息并按合资格持股占比等值除权，避免误伤当月新买股本金
		if state.month == 12 and int(s.get("held_shares", 0)) > 0:
			var held_n: int = int(s.get("held_shares", 0))
			var bought_now: int = int(s.get("bought_this_turn_shares", 0)) if int(s.get("bought_this_turn_idx", -99)) == state.turn_index else (held_n if int(s.get("last_buy_turn", -99)) == state.turn_index else 0)
			var elig_sh: int = maxi(0, held_n - bought_now)
			if elig_sh > 0:
				dividend_total += int(round(float(elig_sh) * new_p * 0.025))
				var ex_drop: float = 0.025 * (float(elig_sh) / float(held_n))
				new_p = snappedf(maxf(lo_b, new_p * (1.0 - ex_drop)), 0.01)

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
