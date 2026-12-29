class_name CapitalShortSim
extends RefCounted

# v3.7 国际资本闭环：3 派战略 VC、双市场估值（北美科技板/香港二次上市/私有化）、
# 机构信任 T ∈ [0,100]（T<35 冻结）与可预防的海外做空保卫战（防套利四铁律 EV < 0）。

const VC_ORDER: Array[String] = ["vc_redpine", "vc_dunegeek", "vc_pacific"]

const VC_DEFS: Dictionary = {
	"vc_redpine": {
		"id": "vc_redpine",
		"name": "赤松岭资本",
		"partner": "哈里森·韦伯",
		"landmark_id": 118,
		"equity_pct": 0.06,
		"due_months": 60,
		"buyback_rate": 0.08,
		"defer_equity": 0.03,
		"defer_months": 24,
		"max_defers": 2,
		"perk_title": "渠道上市",
		"perk_desc": "离岸架构通行证即刻生效，北美科技板承销费减免 20%。",
		"clause_desc": "交割后 60 个月未在北美或香港挂牌须按年化 8% 单利回购，可让出 3% 股比延期 24 个月。",
	},
	"vc_dunegeek": {
		"id": "vc_dunegeek",
		"name": "砂丘极客基金",
		"partner": "克莱尔·本内特",
		"landmark_id": 117,
		"equity_pct": 0.06,
		"due_months": 60,
		"buyback_rate": 0.06,
		"defer_equity": 0.03,
		"defer_months": 24,
		"max_defers": 2,
		"perk_title": "美系猎头",
		"perk_desc": "美系人才签字费减免 30%，海外挖角猎手挖角概率减半。",
		"clause_desc": "60 个月未挂牌或连续两年营收增速低于 30% 触发回购，可让出 3% 延期 24 个月。",
	},
	"vc_pacific": {
		"id": "vc_pacific",
		"name": "太平洋产业资本",
		"partner": "理查德·莫里森",
		"landmark_id": 121,
		"equity_pct": 0.06,
		"due_months": 72,
		"buyback_rate": 0.07,
		"defer_equity": 0.02,
		"defer_months": 24,
		"max_defers": 2,
		"perk_title": "法务护盾",
		"perk_desc": "海外专利诉讼赔付减免 40%，每年 1 次关税游说对冲；低信任期仍支持反做空。",
		"clause_desc": "交割后 72 个月未挂牌按年化 7% 单利回购，可让出 2% 股比延期 24 个月。",
	},
}

const SHORT_SELLERS: Dictionary = {
	"short_deepwater": {
		"id": "short_deepwater",
		"name": "深水做空研究所",
		"lead": "马修·格雷夫斯",
		"report_title": "《光环下的良品率迷雾》",
		"rumor_t2": "有人在南湾三家经销商处成批买走我方样机，现金结算未索发票。",
		"rumor_t1": "两名前产线员工证实，上月有人约谈打听返修与良品率明细。",
		"standdown": "深水做空研究所撤回了对%s的调研，相关渠道探访已中止。",
		"second_title": "《良品率迷雾（续）：返修台上的第二条产线》",
		"win_news": "深水做空研究所已平仓%s全部空头头寸。格雷夫斯只留一句：我们会继续看渠道。",
		"lose_news": "深水做空研究所对%s的空头头寸获利了结，并继续关注消费电子板块。",
	},
	"short_greyrhino": {
		"id": "short_greyrhino",
		"name": "灰犀牛资本",
		"lead": "朱利安·克罗斯",
		"report_title": "《一张借来的资产负债表》",
		"rumor_t2": "交易大厅里有人在详细打听%s的银行授信与负债条款。",
		"rumor_t1": "两家评级机构分析师证实，灰犀牛资本近期调阅了%s全部历史债务记录。",
		"standdown": "灰犀牛资本将%s移出观察名单，认为其负债率已回落至安全区间。",
		"second_title": "《借来的资产负债表（续）：利息比利润涨得快》",
		"win_news": "灰犀牛资本确认平仓%s。克罗斯在季度信中写道：现金是真的，我们判断失误。",
		"lose_news": "灰犀牛资本对%s获利平仓，三家银行随后下调了授信评级。",
	},
	"short_reefwatch": {
		"id": "short_reefwatch",
		"name": "暗礁审计观察",
		"lead": "伊莎贝尔·霍克",
		"report_title": "《太平洋两岸的两本账》",
		"rumor_t2": "有人按%s年报披露的地址逐一核对北美客户名单。",
		"rumor_t1": "一名前审计经理证实，暗礁审计观察正在比对%s两地海外营收口径。",
		"standdown": "暗礁审计观察暂停对%s的研究，内部评估显示两地客户台账一致。",
		"second_title": "《两本账（续）：审计师看过的那一本》",
		"win_news": "暗礁审计观察撤回对%s的全部指控，并在官网置顶更正声明。",
		"lose_news": "暗礁审计观察称%s的回应未能解释关联交易，北美科技板发出问询函。",
	},
}

const BUBBLE_AUCTION_LOTS: Array = [
	{"id": "auc_107_pat", "seller_id": 107, "name": "杉林编译微内核专利包", "base_cost": 80000, "desc": "sv_compiler_os 攻关费 -30%，软件专利估值 +5%。"},
	{"id": "auc_107_team", "seller_id": 107, "name": "杉林图形渲染四人小队", "base_cost": 50000, "desc": "下两款显卡/游戏/多媒体研发品质 +2。"},
	{"id": "auc_110_floor", "seller_id": 110, "name": "星帆帕洛阿托退租整层", "base_cost": 40000, "desc": "大学路极客阁楼 24 月半价租约，全套布线留用。"},
	{"id": "auc_111_dom", "seller_id": 111, "name": "淘金门户域名与日活池", "base_cost": 60000, "desc": "北美互联网新品首发 3 月需求 +18%，声望 +3。"},
	{"id": "auc_111_bill", "seller_id": 111, "name": "淘金企业邮局计费系统", "base_cost": 45000, "desc": "云计算研发提速 +10%（12 月），saas_engine 费用 -20%。"},
	{"id": "auc_114_lab", "seller_id": 114, "name": "欧洲型号认证实验室资质", "base_cost": 55000, "desc": "欧洲合规罚单永久减半，欧洲区域定制费 -25%。"},
]


static func bubble_auction_list(state: GameState) -> Array:
	var out: Array = []
	if state == null or not SiliconValleySim.is_bubble_window(state.year, state.month):
		return out
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	for lot_v in BUBBLE_AUCTION_LOTS:
		var lot: Dictionary = lot_v as Dictionary
		var lid: String = String(lot["id"])
		var bought: bool = bool(state.story_flags.get("bubble_" + lid, false))
		var cost: int = maxi(15000, int(round(float(int(lot["base_cost"])) * ops_m * 0.65 / 1000.0)) * 1000)
		out.append({
			"id": lid,
			"name": String(lot["name"]),
			"desc": String(lot["desc"]),
			"cost": cost,
			"bought": bought,
			"can_buy": state.sv_opened and (not bought) and state.cash >= cost,
		})
	return out


static func buy_bubble_auction_lot(state: GameState, lot_id: String) -> Dictionary:
	if state == null or not state.sv_opened:
		return {"ok": false, "msg": "请先开通硅谷据点再参与湾区泡沫清盘拍卖。"}
	if not SiliconValleySim.is_bubble_window(state.year, state.month):
		return {"ok": false, "msg": "泡沫清盘拍卖仅在 2001-06 至 2003-06 窗口开放。"}
	var target: Dictionary = {}
	for row in bubble_auction_list(state):
		if String((row as Dictionary)["id"]) == lot_id:
			target = row as Dictionary
			break
	if target.is_empty():
		return {"ok": false, "msg": "未找到该清盘拍品。"}
	if bool(target["bought"]):
		return {"ok": false, "msg": "该拍品已收入囊中。"}
	var cost: int = int(target["cost"])
	if state.cash < cost:
		return {"ok": false, "msg": "竞拍【%s】需现金 %s，资金不足。" % [String(target["name"]), ThemeFactory.fmt_compact_money(cost)]}
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	state.story_flags["bubble_" + lot_id] = true
	SiliconValleySim.record_bubble_deal(state, lot_id)
	match lot_id:
		"auc_107_pat":
			state.add_reputation(2)
		"auc_107_team":
			state.story_flags["bubble_gfx_q_charges"] = 2
		"auc_110_floor":
			state.story_flags["bubble_sv_rent_half_until"] = state.turn_index + 24
		"auc_111_dom":
			state.add_reputation(3)
			state.story_flags["bubble_na_net_until"] = state.turn_index + 12
		"auc_111_bill":
			state.rd_bonus = minf(GameState.RD_BONUS_CAP, state.rd_bonus + 0.02)
		"auc_114_lab":
			state.add_reputation(2)
	state.add_chronicle("泡沫抄底拍卖", "在硅谷网泡清盘会上拍得【%s】（%s）：%s" % [String(target["name"]), ThemeFactory.fmt_compact_money(cost), String(target["desc"])])
	return {"ok": true, "cost": cost, "msg": "成功拍得【%s】（支出 %s）：%s" % [String(target["name"]), ThemeFactory.fmt_compact_money(cost), String(target["desc"])]}


static func trust_multiplier(trust: int) -> float:
	return snappedf(0.70 + 0.006 * float(clampi(trust, 0, 100)), 0.001)


static func is_financing_frozen(state: GameState) -> bool:
	if state == null:
		return false
	return state.inst_trust < 35 or state.turn_index < state.buyback_reissue_lock_until


static func is_insider_blackout(state: GameState) -> bool:
	if state == null:
		return false
	return bool(state.short_war.get("active", false)) or state.turn_index < state.insider_blackout_until


static func dual_market_valuation(state: GameState, data: DataLoader, venue: String) -> Dictionary:
	var nw: int = maxi(100000, state.net_worth(data))
	var ann_rev: float = maxf(float(nw) * 0.45, float(_annual_operating_rev(state)))
	var ann_profit: float = float(StockSim.player_operating_profit(state)) * 12.0
	var tau: float = trust_multiplier(state.inst_trust)
	var yr: int = state.year
	var val: float = float(nw) * 2.0
	if venue == "na":
		var ps_na: float = 1.5 if yr <= 2002 else (3.0 if yr <= 2019 else 4.0)
		var by_ps: float = ann_rev * ps_na
		var by_pe: float = ann_profit * 28.0 if ann_profit > 0.0 else 0.0
		val = maxf(by_ps, by_pe) * tau
		if SiliconValleySim.has_sv_district(state, data, "sv_sand_hill"):
			val *= 1.08
	elif venue == "hk":
		val = maxf(float(nw) * 1.4, maxf(0.0, ann_profit) * 14.0) * tau
	else:
		var pe_zgc: float = 45.0 if yr <= 2000 else (30.0 if yr <= 2013 else (50.0 if yr <= 2015 else 35.0))
		val = maxf(float(nw) * 1.8, maxf(0.0, ann_profit) * pe_zgc) * tau
	return {
		"venue": venue,
		"valuation": maxi(1000000, int(round(val / 10000.0)) * 10000),
		"tau": tau,
		"ann_rev": int(round(ann_rev)),
		"ann_profit": int(round(ann_profit)),
	}


static func _annual_operating_rev(state: GameState) -> int:
	var rev_m: int = int(state.last_turn_breakdown.get("sales_revenue", 0)) + int(state.last_turn_breakdown.get("other_operating_rev", 0))
	if rev_m > 0:
		return rev_m * 12
	var avg_m: float = float(maxi(0, state.total_revenue)) / float(maxi(1, state.turn_index + 1))
	return maxi(100000, int(round(avg_m * 12.0)))


static func vc_term_sheet_preview(state: GameState, data: DataLoader, vc_id: String) -> Dictionary:
	var def: Dictionary = VC_DEFS.get(vc_id, VC_DEFS["vc_redpine"]) as Dictionary
	var nw: int = maxi(200000, state.net_worth(data))
	var ann_rev: float = float(_annual_operating_rev(state))
	var yr: int = state.year
	var ym: int = yr * 100 + state.month
	var cycle_m: float = 0.50 if (ym >= 200004 and ym <= 200212) else (1.30 if (yr in [2014, 2015, 2020, 2021]) else 1.0)
	var v_pre: float = maxf(float(nw) * 1.6, ann_rev * 1.5) * cycle_m
	if SiliconValleySim.has_sv_district(state, data, "sv_sand_hill"):
		v_pre *= 1.08
	if bool(state.story_flags.get("sv_vc_roadshow", false)):
		v_pre *= 1.05
	var cap_round: float = 3000000.0 * EstateSim.era_economy_mult(yr)
	var eq_pct: float = float(def["equity_pct"])
	var invest_amt: int = clampi(int(round(minf(v_pre * eq_pct / (1.0 - eq_pct), cap_round) / 10000.0)) * 10000, 120000, int(cap_round))
	var due_m: int = int(def["due_months"])
	var years_due: float = float(due_m) / 12.0
	var rate: float = float(def["buyback_rate"])
	var buyback_amt: int = int(round(float(invest_amt) * (1.0 + rate * years_due) / 10000.0)) * 10000
	var due_turn: int = state.turn_index + due_m
	var due_y: int = 1984 + int(due_turn / 12)
	var due_mo: int = (due_turn % 12) + 1
	var ext_after: float = state.ipo_external_equity_pct + eq_pct
	var hurdle_pp: int = clampi(int(round((eq_pct / maxf(0.20, 1.0 - ext_after)) * 100.0 / years_due * 1.5)), 2, 12)
	var can_sign: bool = (
		state.year >= 1999
		and state.strategic_vc.is_empty()
		and not is_financing_frozen(state)
		and ext_after <= 0.4501
	)
	var reason: String = ""
	if state.year < 1999:
		reason = "1999-03 砂丘路风投潮后开放。"
	elif not state.strategic_vc.is_empty():
		reason = "本局已签约领投战略 VC。"
	elif is_financing_frozen(state):
		reason = "机构信任过低或处于融资冻结期。"
	elif ext_after > 0.4501:
		reason = "外部股比将超过 45% 红线。"
	return {
		"id": vc_id,
		"name": String(def["name"]),
		"partner": String(def["partner"]),
		"amount": invest_amt,
		"equity_pct": eq_pct,
		"ext_after_pct": snappedf(ext_after * 100.0, 0.1),
		"due_ym": "%d-%02d" % [due_y, due_mo],
		"due_months": due_m,
		"buyback_amount": buyback_amt,
		"hurdle_growth_pp": hurdle_pp,
		"perk_title": String(def["perk_title"]),
		"perk_desc": String(def["perk_desc"]),
		"clause_desc": String(def["clause_desc"]),
		"can_sign": can_sign,
		"reason": reason,
	}


static func sign_strategic_vc(state: GameState, data: DataLoader, vc_id: String) -> Dictionary:
	var pv: Dictionary = vc_term_sheet_preview(state, data, vc_id)
	if not bool(pv["can_sign"]):
		return {"ok": false, "msg": String(pv["reason"])}
	var amt: int = int(pv["amount"])
	var eq_pct: float = float(pv["equity_pct"])
	state.cash += amt
	state.record_ledger("financing_in", amt)
	state.ipo_external_equity_pct = clampf(state.ipo_external_equity_pct + eq_pct, 0.0, 0.45)
	state.offshore_structure = true
	state.offshore_setup_until = 0
	state.vc_rounds_done += 1
	state.last_vc_round_turn = state.turn_index
	state.last_vc_round_rev12 = _annual_operating_rev(state)
	state.strategic_vc = {
		"id": vc_id,
		"name": String(pv["name"]),
		"partner": String(pv["partner"]),
		"principal": amt,
		"equity_pct": eq_pct,
		"signed_turn": state.turn_index,
		"due_turn": state.turn_index + int(pv["due_months"]),
		"buyback_amount": int(pv["buyback_amount"]),
		"defers_used": 0,
		"status": "active",
		"short_boost_used": false,
		"reminded_6m": false,
	}
	state.add_reputation(3)
	state.add_chronicle("战略风投签约", "与【%s】交割 %s（出让 6%% 股权，离岸架构通行证即时生效，回购触发日 %s）。" % [
		String(pv["name"]), ThemeFactory.fmt_compact_money(amt), String(pv["due_ym"])
	])
	return {"ok": true, "msg": "已签约【%s】，到账 %s，离岸架构与专属资源即时生效。" % [String(pv["name"]), ThemeFactory.fmt_compact_money(amt)]}


static func resolve_vc_buyback(state: GameState, action: String) -> Dictionary:
	if state == null or state.strategic_vc.is_empty():
		return {"ok": false, "msg": "当前无在履约战略 VC 条款。"}
	var vc: Dictionary = state.strategic_vc
	var def: Dictionary = VC_DEFS.get(String(vc.get("id", "vc_redpine")), VC_DEFS["vc_redpine"]) as Dictionary
	var buyback_amt: int = int(vc.get("buyback_amount", 0))
	if action == "buyback":
		var pay: int = mini(maxi(0, state.cash), buyback_amt)
		var shortfall: int = maxi(0, buyback_amt - pay)
		state.cash -= pay
		if pay > 0:
			state.record_ledger("financing_out", pay)
		if shortfall > 0:
			state.add_debt(shortfall, StockSim.effective_bank_loan_monthly_rate(state))
		state.ipo_external_equity_pct = maxf(0.0, state.ipo_external_equity_pct - float(vc.get("equity_pct", 0.06)))
		var vnm: String = String(vc.get("name", "战略 VC"))
		state.strategic_vc = {}
		var loan_note: String = "（差额 %s 转为银行贷款）" % ThemeFactory.fmt_compact_money(shortfall) if shortfall > 0 else ""
		return {"ok": true, "msg": "已结清【%s】回购款 %s%s，外部股比同步收回。" % [vnm, ThemeFactory.fmt_compact_money(buyback_amt), loan_note]}
	var defers: int = int(vc.get("defers_used", 0))
	var add_eq: float = float(def.get("defer_equity", 0.03))
	if defers >= int(def.get("max_defers", 2)) or state.ipo_external_equity_pct + add_eq > 0.4501:
		return resolve_vc_buyback(state, "buyback")
	state.ipo_external_equity_pct = clampf(state.ipo_external_equity_pct + add_eq, 0.0, 0.45)
	vc["equity_pct"] = float(vc.get("equity_pct", 0.06)) + add_eq
	vc["defers_used"] = defers + 1
	vc["due_turn"] = int(vc.get("due_turn", state.turn_index)) + int(def.get("defer_months", 24))
	vc["reminded_6m"] = false
	vc["status"] = "extended"
	return {"ok": true, "msg": "与【%s】达成延期协议：再让出 %.0f%% 股权，回购期延后 %d 个月。" % [String(vc.get("name", "")), add_eq * 100.0, int(def.get("defer_months", 24))]}


static func start_self_offshore_setup(state: GameState) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态无效。"}
	if state.offshore_structure:
		return {"ok": true, "msg": "离岸架构已搭设完成。"}
	if state.offshore_setup_until > state.turn_index:
		return {"ok": false, "msg": "离岸架构正在搭设中，剩余 %d 个月。" % (state.offshore_setup_until - state.turn_index)}
	var cost: int = maxi(120000, int(round(120000.0 * EstateSim.era_ops_mult(state.year) / 10000.0)) * 10000)
	if state.cash < cost:
		return {"ok": false, "msg": "自筹搭设离岸架构需律师与架构费 %s，现金不足。" % ThemeFactory.fmt_compact_money(cost)}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.offshore_setup_until = state.turn_index + 10
	return {"ok": true, "msg": "已启动自筹离岸架构搭设（费用 %s，预计 10 个月完成）。" % ThemeFactory.fmt_compact_money(cost)}


static func na_ipo_preview(state: GameState, data: DataLoader) -> Dictionary:
	var val_info: Dictionary = dual_market_valuation(state, data, "na")
	var val: int = int(val_info["valuation"])
	var open_ym: bool = (state.year > 1999) or (state.year == 1999 and state.month >= 7)
	var already_na: bool = state.listing_venue in ["na", "dual", "privatized"]
	var ok_rep: bool = state.reputation >= 58
	var ok_prod: bool = state.self_developed_product_count() >= 2
	var ok_offshore: bool = state.offshore_structure
	var ok_trust: bool = not is_financing_frozen(state)
	var fee_rate: float = 0.048 if String(state.strategic_vc.get("id", "")) == "vc_redpine" else 0.06
	var raw_raise: int = int(round(float(val) * 0.14))
	var raise_cap: int = maxi(40000000, int(round(16000000.0 * EstateSim.era_economy_mult(state.year))))
	var net_raise: int = maxi(2000000, int(round(float(mini(raw_raise, raise_cap)) * (1.0 - fee_rate))))
	var dil: float = clampf(float(net_raise) / float(maxi(1, val)), 0.10, 0.18)
	var ok_eq: bool = (state.ipo_external_equity_pct + dil) <= 0.4501
	var eligible: bool = open_ym and (not already_na) and ok_rep and ok_prod and ok_offshore and ok_trust and ok_eq
	return {
		"eligible": eligible,
		"open": open_ym,
		"already_na": already_na,
		"valuation": val,
		"net_raise": net_raise,
		"dilute_pct": dil,
		"ok_offshore": ok_offshore,
		"ok_rep": ok_rep,
		"ok_prod": ok_prod,
		"ok_trust": ok_trust,
		"ok_eq": ok_eq,
	}


static func execute_na_ipo(state: GameState, data: DataLoader) -> Dictionary:
	var pv: Dictionary = na_ipo_preview(state, data)
	if not bool(pv["eligible"]):
		if not bool(pv["open"]):
			return {"ok": false, "msg": "北美科技板通道自 1999-07 起开放。"}
		if not bool(pv["ok_offshore"]):
			return {"ok": false, "msg": "须先完成离岸架构搭设（签约战略 VC 即刻生效，或自筹搭设 10 个月）。"}
		if not bool(pv["ok_trust"]):
			return {"ok": false, "msg": "当前处于机构信任冻结或融资锁定期，暂不可挂牌。"}
		return {"ok": false, "msg": "尚未满足北美科技板挂牌条件（需声望 >= 58、自研 >= 2 款且外部股比留有余量）。"}
	var net_raise: int = int(pv["net_raise"])
	var dil: float = float(pv["dilute_pct"])
	var val: int = int(pv["valuation"])
	state.cash += net_raise
	state.record_ledger("financing_in", net_raise)
	state.ipo_external_equity_pct = clampf(state.ipo_external_equity_pct + dil, 0.0, 0.45)
	state.ipo_completed = true
	if state.ipo_year <= 0:
		state.ipo_year = state.year
		state.ipo_month = state.month
	state.ipo_valuation = maxi(state.ipo_valuation, val)
	var was_zgc: bool = (state.listing_venue == "zgc") or (not StockSim._find_player_stock(state).is_empty())
	state.listing_venue = "dual" if was_zgc else "na"
	state.inst_trust = maxi(state.inst_trust, 60)
	if not state.strategic_vc.is_empty():
		state.strategic_vc["status"] = "exited_ipo"
	var ps: Dictionary = StockSim._find_player_stock(state)
	if ps.is_empty():
		var ipo_p: float = snappedf(clampf(float(val) / maxf(180000.0, 140000.0 * EstateSim.era_ops_mult(state.year)), 32.0, 220.0), 0.01)
		var tot_sh_na: int = maxi(11500, int(round(10000.0 / maxf(0.55, 1.0 - state.ipo_external_equity_pct))))
		state.stocks.insert(0, {
			"id": 999,
			"code": "NA8888",
			"name": state.company_name.left(6) + "(北美)",
			"category_id": 0,
			"price": ipo_p,
			"prev_price": ipo_p,
			"high": ipo_p * 2.5,
			"low": ipo_p * 0.4,
			"history": [ipo_p, ipo_p, ipo_p, ipo_p],
			"held_shares": 10000,
			"avg_cost": ipo_p,
			"total_shares": tot_sh_na,
			"float_scoped": true,
			"last_buy_turn": state.turn_index,
			"bought_this_turn_idx": state.turn_index,
			"bought_this_turn_shares": 10000,
			"sector_boost": 0.04,
			"is_player": true,
		})
	else:
		var held_na: int = maxi(10000, int(ps.get("held_shares", 10000)))
		var target_na_tot: int = maxi(held_na + 1000, int(round(float(held_na) / maxf(0.55, 1.0 - state.ipo_external_equity_pct))))
		ps["total_shares"] = maxi(int(ps.get("total_shares", held_na)) + 500, target_na_tot)
		ps["high"] = snappedf(float(ps.get("high", 200.0)) * 1.25, 0.01)
	state.add_reputation(12)
	EstateSim.refresh_office_tier(state)
	state.add_chronicle("太平洋交易所敲钟", "登陆北美科技板（估值 %s，实收募资 %s，机构信任起点 60）。" % [
		ThemeFactory.fmt_compact_money(val), ThemeFactory.fmt_compact_money(net_raise)
	])
	return {"ok": true, "net_raise": net_raise, "ipo_venue": "na", "msg": "北美科技板敲钟完成，到账募资 %s（估值 %s）。" % [ThemeFactory.fmt_compact_money(net_raise), ThemeFactory.fmt_compact_money(val)]}


static func execute_hk_secondary_listing(state: GameState, data: DataLoader) -> Dictionary:
	var ym: int = state.year * 100 + state.month
	if ym < 201911:
		return {"ok": false, "msg": "香港主板二次上市/回流通道自 2019-11 起开放。"}
	if state.listing_venue != "na":
		return {"ok": false, "msg": "须先在北美科技板挂牌后方可申请香港主板二次上市。"}
	if is_financing_frozen(state):
		return {"ok": false, "msg": "机构信任低于 35 或处于融资冻结期，暂不可二次挂牌。"}
	if state.ipo_external_equity_pct + 0.06 > 0.4501:
		return {"ok": false, "msg": "外部股比余额不足 6%，无法实施二次发行。"}
	var hk_val: int = int(dual_market_valuation(state, data, "hk")["valuation"])
	var raise_amt: int = clampi(int(round(float(hk_val) * 0.08)), 3000000, int(round(12000000.0 * EstateSim.era_economy_mult(state.year))))
	state.cash += raise_amt
	state.record_ledger("financing_in", raise_amt)
	state.ipo_external_equity_pct = clampf(state.ipo_external_equity_pct + 0.06, 0.0, 0.45)
	state.listing_venue = "dual"
	state.hk_secondary_listed = true
	var ps: Dictionary = StockSim._find_player_stock(state)
	if not ps.is_empty():
		var held_hk: int = maxi(10000, int(ps.get("held_shares", 10000)))
		var target_hk_tot: int = maxi(held_hk + 1000, int(round(float(held_hk) / maxf(0.55, 1.0 - state.ipo_external_equity_pct))))
		ps["total_shares"] = maxi(int(ps.get("total_shares", held_hk)) + 500, target_hk_tot)
		ps["high"] = snappedf(float(ps.get("high", 200.0)) * 1.25, 0.01)
	state.add_reputation(6)
	state.add_chronicle("香港主板二次上市", "完成北美与香港双地挂牌，募资 %s，估值上限拓宽 25%%。" % ThemeFactory.fmt_compact_money(raise_amt))
	return {"ok": true, "net_raise": raise_amt, "ipo_venue": "hk", "msg": "香港主板二次上市完成，募资 %s，双地估值上限提升 25%%。" % ThemeFactory.fmt_compact_money(raise_amt)}


static func privatize_delist_preview(state: GameState, data: DataLoader) -> Dictionary:
	if state == null or not (state.listing_venue in ["na", "dual", "zgc"]):
		return {"available": false, "cost": 0, "can_afford": false, "ext_pct": 0.0, "reason": "当前未处于挂牌状态。"}
	if bool(state.short_war.get("active", false)):
		return {"available": false, "cost": 0, "can_afford": false, "ext_pct": state.ipo_external_equity_pct, "reason": "做空交锋期间不可私有化摘牌，须先击退或结案后再发起退市要约。"}
	var ps: Dictionary = StockSim._find_player_stock(state)
	var bd: Dictionary = state.asset_breakdown(data)
	var gross_nw: int = maxi(1000000, int(bd.get("gross_net_worth", state.net_worth(data))))
	var ext_pct: float = clampf(state.ipo_external_equity_pct, 0.0, 0.45)
	var ext_eq_val: int = int(round(float(gross_nw) * ext_pct))
	var float_val: int = maxi(ext_eq_val, int(round(float(maxi(1000000, state.ipo_valuation)) * maxf(0.08, ext_pct))))
	if not ps.is_empty():
		var tot_s: int = maxi(10000, int(ps.get("total_shares", 100000)))
		var held_s: int = clampi(int(ps.get("held_shares", 10000)), 0, tot_s)
		var cur_p_pr: float = float(ps.get("price", 40.0))
		var mkt_float_v: int = int(round(float(tot_s - held_s) * cur_p_pr)) if bool(ps.get("float_scoped", false)) else int(round(float(tot_s) * cur_p_pr * maxf(0.08, ext_pct)))
		float_val = maxi(float_val, mkt_float_v)
	var buyout_cost: int = int(round(float(float_val) * 1.10))
	var afford: bool = state.cash >= buyout_cost
	return {
		"available": true,
		"cost": buyout_cost,
		"can_afford": afford,
		"ext_pct": ext_pct,
		"reason": "" if afford else ("按外部股本 1.10 倍要约私有化摘牌需现金 %s，当前资金不足。" % ThemeFactory.fmt_compact_money(buyout_cost)),
	}


static func privatize_delist(state: GameState, data: DataLoader) -> Dictionary:
	var pv: Dictionary = privatize_delist_preview(state, data)
	if not bool(pv.get("available", false)):
		return {"ok": false, "msg": String(pv.get("reason", "当前未处于挂牌状态。"))}
	var buyout_cost: int = int(pv["cost"])
	if not bool(pv.get("can_afford", false)):
		return {"ok": false, "msg": String(pv["reason"])}
	state.cash -= buyout_cost
	state.record_ledger("financing_out", buyout_cost)
	state.listing_venue = "privatized"
	state.ipo_external_equity_pct = 0.0
	for i in range(state.stocks.size() - 1, -1, -1):
		if bool((state.stocks[i] as Dictionary).get("is_player", false)) or int((state.stocks[i] as Dictionary).get("id", -1)) == 999:
			state.stocks.remove_at(i)
	state.add_chronicle("私有化摘牌", "以 %s 溢价要约收购全部外部流通股完成私有化退市。" % ThemeFactory.fmt_compact_money(buyout_cost))
	return {"ok": true, "cost": buyout_cost, "msg": "私有化摘牌完成（要约支出 %s），已转为非上市独资架构。" % ThemeFactory.fmt_compact_money(buyout_cost)}


static func assess_vulnerabilities(state: GameState, data: DataLoader) -> Dictionary:
	var nw: int = maxi(1, state.net_worth(data))
	var debt_ratio: float = float(maxi(0, state.debt)) / float(nw)
	var ps: Dictionary = StockSim._find_player_stock(state)
	var surge_pct: float = 0.0
	if not ps.is_empty():
		var hist: Array = ps.get("history", []) as Array
		var ref_p: float = float(hist[0]) if not hist.is_empty() else float(ps.get("price", 40.0))
		if ref_p > 0.01:
			surge_pct = (float(ps.get("price", ref_p)) - ref_p) / ref_p
	var max_bug: int = 0
	var flagship_nm: String = "主力产品"
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if bool(od.get("obsolete", false)):
			continue
		var br: int = int(od.get("bug_risk", 0))
		if br > max_bug:
			max_bug = br
			flagship_nm = String(od.get("name", flagship_nm))
	var cur_rev: int = int(state.month_ledger.get("sales_revenue", 0)) + int(state.month_ledger.get("other_operating_rev", 0))
	if cur_rev <= 0:
		cur_rev = int(state.last_turn_breakdown.get("sales_revenue", 0)) + int(state.last_turn_breakdown.get("other_operating_rev", 0))
	var hist_rev: Array = state.story_flags.get("op_rev_hist_24m", []) as Array
	var rev_drop: float = 0.0
	if hist_rev.size() >= 18:
		var recent_sum: int = 0
		var prior_sum: int = 0
		var n_h: int = hist_rev.size()
		var win_n: int = mini(12, n_h / 2)
		for i in range(win_n):
			recent_sum += int(hist_rev[n_h - 1 - i])
			prior_sum += int(hist_rev[n_h - 1 - win_n - i])
		if prior_sum > 1000:
			rev_drop = float(prior_sum - recent_sum) / float(prior_sum)
	else:
		var prev_rev: int = maxi(1, int(state.story_flags.get("rev_12m_ago", cur_rev)))
		rev_drop = float(prev_rev - cur_rev) / float(prev_rev) if prev_rev > 1 else 0.0
	var hits: Array = [
		{"key": "stock_surge", "label": "近 6 月股价涨幅 > 45%", "hit": surge_pct > 0.45, "val_str": "+%d%%" % int(round(surge_pct * 100.0))},
		{"key": "high_debt", "label": "负债率 > 35%", "hit": debt_ratio > 0.35, "val_str": "%d%%" % int(round(debt_ratio * 100.0))},
		{"key": "buggy_flagship", "label": "主力品缺陷风险 >= 15", "hit": max_bug >= 15, "val_str": "%d" % max_bug},
		{"key": "rev_drop", "label": "营收同比下滑 > 15%", "hit": rev_drop > 0.15, "val_str": "-%d%%" % int(round(maxf(0.0, rev_drop) * 100.0))},
		{"key": "low_trust", "label": "机构信任 T < 45", "hit": state.inst_trust < 45, "val_str": "%d" % state.inst_trust},
	]
	var hit_cnt: int = 0
	for h in hits:
		if bool((h as Dictionary)["hit"]):
			hit_cnt += 1
	var thr: int = 3 if state.npc_difficulty == "easy" else 2
	var dirty: bool = (debt_ratio > 0.35) or (max_bug > 12)
	var pref_seller: String = "short_deepwater"
	var dw_s: int = (1 if bool(hits[2]["hit"]) else 0) + (1 if bool(hits[0]["hit"]) else 0)
	var gr_s: int = (1 if bool(hits[1]["hit"]) else 0) + (1 if bool(hits[3]["hit"]) else 0)
	var rw_s: int = 1 if bool(hits[4]["hit"]) else 0
	if gr_s > dw_s and gr_s >= rw_s:
		pref_seller = "short_greyrhino"
	elif rw_s > dw_s and rw_s > gr_s:
		pref_seller = "short_reefwatch"
	return {
		"count": hit_cnt,
		"threshold": thr,
		"at_risk": hit_cnt >= thr,
		"dirty_books": dirty,
		"debt_ratio": debt_ratio,
		"max_bug": max_bug,
		"flagship_name": flagship_nm,
		"surge_pct": surge_pct,
		"rev_drop": rev_drop,
		"items": hits,
		"preferred_seller": pref_seller,
	}


static func _build_accusations(state: GameState, seller_id: String, vuln: Dictionary) -> Array:
	var out: Array = []
	var fnm: String = String(vuln.get("flagship_name", "主力产品"))
	var bug_v: int = int(vuln.get("max_bug", 0))
	var debt_p: int = int(round(float(vuln.get("debt_ratio", 0.0)) * 100.0))
	var surge_p: int = int(round(float(vuln.get("surge_pct", 0.0)) * 100.0))
	var drop_p: int = int(round(maxf(0.0, float(vuln.get("rev_drop", 0.0))) * 100.0))
	if seller_id == "short_deepwater":
		var t1: int = int(round(clampf(float(bug_v - 5) / 15.0, 0.0, 1.0) * 100.0))
		out.append({"id": "D1", "text": "走访经销商与前员工，《%s》返修率高于披露值。" % fnm, "verdict": "属实" if bug_v >= 15 else ("部分属实" if bug_v >= 10 else "不实"), "truth_pct": t1})
		var t2: int = int(round(clampf(float(surge_p) / 90.0, 0.0, 1.0) * 100.0))
		out.append({"id": "D4", "text": "近六个月股价上涨 %d%%，与同期出货增速不匹配。" % surge_p, "verdict": "属实" if surge_p > 45 else "不实", "truth_pct": t2})
		out.append({"id": "D2", "text": "海外仓与在途存货偏高，出货数据存在渠道压货嫌疑。", "verdict": "部分属实" if state.trade_batches.size() >= 3 else "不实", "truth_pct": 55 if state.trade_batches.size() >= 3 else 15})
	elif seller_id == "short_greyrhino":
		var g1: int = int(round(clampf(float(debt_p - 15) / 30.0, 0.0, 1.0) * 100.0))
		out.append({"id": "G1", "text": "截至上季负债率达 %d%%，扩张高度依赖银行授信。" % debt_p, "verdict": "属实" if debt_p > 35 else ("部分属实" if debt_p >= 25 else "不实"), "truth_pct": g1})
		var g4: int = int(round(clampf(float(drop_p) / 25.0, 0.0, 1.0) * 100.0))
		out.append({"id": "G4", "text": "剔除一次性大单后，主营营收同比下滑 %d%%。" % drop_p, "verdict": "属实" if drop_p > 15 else ("部分属实" if drop_p >= 5 else "不实"), "truth_pct": g4})
		out.append({"id": "G2", "text": "海外回款账期拉长，应收周转速度不及去年。", "verdict": "部分属实" if not state.trade_batches.is_empty() else "不实", "truth_pct": 45 if not state.trade_batches.is_empty() else 10})
	else:
		var r2_t: int = (50 if state.trade_autopilot_tier >= 2 else 0) + (50 if state.inst_trust < 45 else 0)
		out.append({"id": "R2", "text": "按披露地址核对五家北美客户，信息透明度不足。", "verdict": "属实" if r2_t >= 100 else ("部分属实" if r2_t >= 50 else "不实"), "truth_pct": r2_t})
		var r1_t: int = 75 if state.inst_trust < 45 else 20
		out.append({"id": "R1", "text": "两地报表海外关联口径存在差异，需独立核验。", "verdict": "属实" if state.inst_trust < 45 else "不实", "truth_pct": r1_t})
		out.append({"id": "R3", "text": "北美报表海外毛利率高于国内主营口径，建议公开明细。", "verdict": "不实", "truth_pct": 15})
	return out


static func _short_clear_mult(state: GameState) -> float:
	var m: float = 1.0
	for st_v in state.staff:
		var tb: Dictionary = TalentSim.legend_trait_bonus(st_v as Dictionary, "short_war")
		m = maxf(m, float(tb.get("short_clear_mult", 1.0)))
	return m


static func start_short_war(state: GameState, data: DataLoader, seller_override: String = "") -> Dictionary:
	var vuln: Dictionary = assess_vulnerabilities(state, data)
	var seller_id: String = seller_override if SHORT_SELLERS.has(seller_override) else String(vuln["preferred_seller"])
	var prev_seller: String = String(state.story_flags.get("last_short_seller", ""))
	if seller_id == prev_seller:
		for sk in ["short_deepwater", "short_greyrhino", "short_reefwatch"]:
			if sk != prev_seller:
				seller_id = sk
				break
	var sdef: Dictionary = SHORT_SELLERS[seller_id] as Dictionary
	var init_p: int = 80 if state.npc_difficulty == "easy" else (115 if state.npc_difficulty == "challenge" else (130 if state.npc_difficulty == "hardcore" else 100))
	var drop_pct: float = 0.18 if state.npc_difficulty == "easy" else (0.24 if state.npc_difficulty == "challenge" else (0.26 if state.npc_difficulty == "hardcore" else 0.22))
	var cfo_shield: bool = int(state.executives.get("cfo", -1)) >= 0
	if cfo_shield:
		drop_pct *= 0.50
	drop_pct *= float(V38StrategySim.mandate_modifiers(state).get("short_drop_mult", 1.0))
	var ps: Dictionary = StockSim._find_player_stock(state)
	var pre60: float = 60.0
	if not ps.is_empty():
		var hist: Array = ps.get("history", []) as Array
		var sum_h: float = 0.0
		var cnt_h: int = 0
		for hi in range(maxi(0, hist.size() - 3), hist.size()):
			sum_h += float(hist[hi])
			cnt_h += 1
		pre60 = (sum_h / float(cnt_h)) if cnt_h > 0 else float(ps.get("price", 60.0))
		var old_p: float = float(ps.get("price", pre60))
		var new_p: float = snappedf(maxf(float(ps.get("low", 8.0)), old_p * (1.0 - drop_pct)), 0.01)
		ps["prev_price"] = old_p
		ps["price"] = new_p
	state.inst_trust = maxi(0, state.inst_trust - 25)
	state.insider_blackout_until = state.turn_index + 6
	state.story_flags["last_short_seller"] = seller_id
	state.short_wars_total += 1
	state.short_war = {
		"active": true,
		"seller_id": seller_id,
		"seller_name": String(sdef["name"]),
		"report_title": String(sdef["report_title"]),
		"pressure": init_p,
		"max_pressure": init_p,
		"pre60_price": snappedf(pre60, 0.01),
		"months_elapsed": 0,
		"months_limit": 3,
		"start_turn": state.turn_index,
		"last_buyback_turn": -99,
		"audit_used": false,
		"clean_audited": false,
		"earnings_used": false,
		"vc_used": false,
		"second_strike_fired": false,
		"accusations": _build_accusations(state, seller_id, vuln),
	}
	return state.short_war


static func short_war_card_preview(state: GameState, data: DataLoader, card_id: String) -> Dictionary:
	var sw: Dictionary = state.short_war
	var active: bool = bool(sw.get("active", false))
	var mult_c: float = _short_clear_mult(state)
	var vuln: Dictionary = assess_vulnerabilities(state, data)
	match card_id:
		"buyback":
			var ps: Dictionary = StockSim._find_player_stock(state)
			var cur_p: float = float(ps.get("price", 50.0)) if not ps.is_empty() else 50.0
			var pre60: float = float(sw.get("pre60_price", cur_p))
			var exec_p: float = snappedf(maxf(cur_p * 1.03, pre60 * 0.95), 0.01)
			var is_fl_sc: bool = bool(ps.get("float_scoped", false))
			var float_cur: int = maxi(0, int(ps.get("total_shares", 100000)) - int(ps.get("held_shares", 10000)))
			var shares_bb: int = (
				maxi(300, int(round(maxf(float(maxi(1, float_cur)) * 0.12, float(state.ipo_valuation) * 0.022 / maxf(1.0, exec_p)))))
				if is_fl_sc else
				maxi(1200, int(round(float(maxi(10000, int(ps.get("total_shares", 100000)))) * 0.025)))
			)
			var cost_bb: int = maxi(350000, int(round(float(shares_bb) * exec_p)))
			var cd_ok: bool = (state.turn_index - int(sw.get("last_buyback_turn", -99))) >= 1
			var avail: bool = active and cd_ok and state.cash >= cost_bb
			var bb_mult: float = mult_c * float(V38StrategySim.mandate_modifiers(state).get("buyback_eff_mult", 1.0))
			return {
				"id": "buyback", "title": "战时回购逼空", "cost": cost_bb, "exec_price": exec_p,
				"suppress_range": "-%d~-%d" % [int(round(35.0 * bb_mult)), int(round(45.0 * bb_mult))],
				"available": avail, "audit_backfire_risk": false,
				"reason": "" if avail else ("本月已执行回购，下月可用。" if not cd_ok else "现金不足。"),
			}
		"audit":
			var cost_a: int = maxi(40000, int(round(15000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000)
			var dirty: bool = bool(vuln["dirty_books"])
			var used_a: bool = bool(sw.get("audit_used", false))
			var avail_a: bool = active and (not used_a) and state.cash >= cost_a
			return {
				"id": "audit", "title": "聘请独立审计", "cost": cost_a,
				"suppress_range": "+20 反噬 (账不干净)" if dirty else "-%d" % int(round(30.0 * mult_c)),
				"available": avail_a, "audit_backfire_risk": dirty,
				"reason": "" if avail_a else ("本场已请过独立审计。" if used_a else "现金不足。"),
			}
		"earnings":
			var has_hit: bool = false
			for op in state.own_products:
				var od: Dictionary = op as Dictionary
				if int(od.get("age_months", 99)) <= 3 and int(od.get("weighted_score", 0)) >= 85:
					has_hit = true
					break
			var ov_net: int = maxi(0, state.trade_last_month_net)
			if ov_net >= maxi(80000, int(round(float(int(state.last_turn_breakdown.get("sales_revenue", 100000))) * 0.15))):
				has_hit = true
			var used_e: bool = bool(sw.get("earnings_used", false))
			var avail_e: bool = active and (not used_e) and has_hit
			return {
				"id": "earnings", "title": "业绩打脸公告", "cost": 0,
				"suppress_range": "-%d" % int(round(40.0 * mult_c)),
				"available": avail_e, "audit_backfire_risk": false,
				"reason": "" if avail_e else ("本场已发布业绩公告。" if used_e else "需近 3 月发过 >=85 分新品或海外净利达标。"),
			}
		"vc_boost":
			var vc_ok: bool = not state.strategic_vc.is_empty() and String(state.strategic_vc.get("status", "")) in ["active", "exited_ipo"]
			var vc_id: String = String(state.strategic_vc.get("id", ""))
			if vc_ok and state.inst_trust < 20 and vc_id != "vc_pacific":
				vc_ok = false
			var used_v: bool = bool(sw.get("vc_used", false))
			var avail_v: bool = active and (not used_v) and vc_ok
			return {
				"id": "vc_boost", "title": "战略 VC 增持声明", "cost": 0,
				"suppress_range": "-%d" % int(round(35.0 * mult_c)),
				"available": avail_v, "audit_backfire_risk": false,
				"reason": "" if avail_v else ("本场已动用 VC 驰援。" if used_v else "需在履约战略 VC 且未被拒绝。"),
			}
	return {"id": card_id, "available": false, "reason": "未知底牌。"}


static func play_short_war_card(state: GameState, data: DataLoader, card_id: String) -> Dictionary:
	var pv: Dictionary = short_war_card_preview(state, data, card_id)
	if not bool(pv.get("available", false)):
		return {"ok": false, "msg": String(pv.get("reason", "当前不可执行该操作。"))}
	var sw: Dictionary = state.short_war
	var mult_c: float = _short_clear_mult(state)
	var cost: int = int(pv.get("cost", 0))
	if cost > 0:
		state.cash -= cost
		state.record_ledger("financing_out" if card_id == "buyback" else "operating_expense", cost)
	var delta_p: int = 0
	var msg: String = ""
	if card_id == "buyback":
		var bb_mult_p: float = mult_c * float(V38StrategySim.mandate_modifiers(state).get("buyback_eff_mult", 1.0))
		delta_p = -int(round(40.0 * bb_mult_p))
		sw["last_buyback_turn"] = state.turn_index
		state.inst_trust = mini(100, state.inst_trust + 4)
		state.buyback_reissue_lock_until = maxi(state.buyback_reissue_lock_until, state.turn_index + 12)
		var ps: Dictionary = StockSim._find_player_stock(state)
		if not ps.is_empty():
			var held_b: int = maxi(0, int(ps.get("held_shares", 10000)))
			var tot_b: int = maxi(held_b, int(ps.get("total_shares", 100000)))
			var float_b: int = maxi(0, tot_b - held_b)
			var shares_cancel: int = mini(float_b, maxi(200, int(round(float(maxi(1, float_b)) * 0.08)))) if bool(ps.get("float_scoped", false)) else mini(float_b, maxi(1200, int(round(float(maxi(10000, tot_b)) * 0.025))))
			ps["total_shares"] = maxi(held_b, tot_b - shares_cancel)
		msg = "执行战时回购（成交底价 ¥%.2f，股份直接注销），空头压制 %d，机构信任 +4。" % [float(pv.get("exec_price", 50.0)), delta_p]
	elif card_id == "audit":
		sw["audit_used"] = true
		if bool(pv.get("audit_backfire_risk", false)):
			delta_p = 20
			state.inst_trust = maxi(0, state.inst_trust - 15)
			msg = "独立审计查出高负债或缺陷隐患，报告反噬：空头压制 +20，机构信任 -15。"
		else:
			delta_p = -int(round(30.0 * mult_c))
			sw["clean_audited"] = true
			state.last_clean_audit_turn = state.turn_index
			msg = "独立审计出具无保留意见，空头压制 %d。" % delta_p
	elif card_id == "earnings":
		sw["earnings_used"] = true
		delta_p = -int(round(40.0 * mult_c))
		state.inst_trust = mini(100, state.inst_trust + 12)
		msg = "硬核业绩公告发布，空头压制 %d，机构信任 +12。" % delta_p
	elif card_id == "vc_boost":
		sw["vc_used"] = true
		delta_p = -int(round(35.0 * mult_c))
		msg = "【%s】宣布增持并承诺 24 个月不减持，空头压制 %d。" % [String(state.strategic_vc.get("name", "战略 VC")), delta_p]

	sw["pressure"] = maxi(0, int(sw.get("pressure", 100)) + delta_p)
	if int(sw["pressure"]) <= 0:
		return _finish_short_war_victory(state, sw)
	return {"ok": true, "victory": false, "pressure": int(sw["pressure"]), "msg": msg}


static func _finish_short_war_victory(state: GameState, sw: Dictionary) -> Dictionary:
	var pre60: float = float(sw.get("pre60_price", 60.0))
	var ps: Dictionary = StockSim._find_player_stock(state)
	if not ps.is_empty():
		ps["prev_price"] = float(ps.get("price", pre60))
		ps["price"] = snappedf(pre60, 0.01)
	sw["active"] = false
	sw["outcome"] = "victory"
	state.short_wars_won += 1
	state.last_short_war_end_turn = state.turn_index
	state.insider_blackout_until = maxi(state.insider_blackout_until, state.turn_index + 3)
	state.buyback_reissue_lock_until = maxi(state.buyback_reissue_lock_until, state.turn_index + 12)
	state.inst_trust = mini(100, state.inst_trust + 12)
	state.add_reputation(8)
	var sdef: Dictionary = SHORT_SELLERS.get(String(sw.get("seller_id", "short_deepwater")), SHORT_SELLERS["short_deepwater"]) as Dictionary
	var wnews: String = String(sdef["win_news"]) % [state.company_name]
	state.add_chronicle("反做空胜出", "击退【%s】，股价收复至战前均价 ¥%.2f，机构信任 +12、声望 +8。" % [String(sdef["name"]), pre60])
	return {"ok": true, "victory": true, "pressure": 0, "msg": "空头平仓离场，股价回到做空前的 ¥%.2f。%s" % [pre60, wnews]}


static func step_monthly_capital_short(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state == null:
		return
	var m_op_rev_snap: int = int(state.month_ledger.get("sales_revenue", 0)) + int(state.month_ledger.get("other_operating_rev", 0))
	if m_op_rev_snap <= 0:
		m_op_rev_snap = int(state.last_turn_breakdown.get("sales_revenue", 0)) + int(state.last_turn_breakdown.get("other_operating_rev", 0))
	var op_hist: Array = (state.story_flags.get("op_rev_hist_24m", []) as Array).duplicate()
	op_hist.append(maxi(0, m_op_rev_snap))
	while op_hist.size() > 24:
		op_hist.remove_at(0)
	state.story_flags["op_rev_hist_24m"] = op_hist
	if state.month == 1:
		state.story_flags["rev_12m_ago"] = maxi(0, m_op_rev_snap)
	if not state.offshore_structure and state.offshore_setup_until > 0 and state.turn_index >= state.offshore_setup_until:
		state.offshore_structure = true
		state.offshore_setup_until = 0
		events.append({"type": "offshore_ready", "room": "finance", "title": "离岸架构搭设完成", "text": "自筹离岸架构已通过备案，北美科技板上市通道现已就绪。"})
	if state.listing_venue in ["na", "dual", "zgc"]:
		var nw_t: int = maxi(1, state.net_worth(data))
		var dr_t: float = float(maxi(0, state.debt)) / float(nw_t)
		var rec: int = 3
		if (state.turn_index - state.last_clean_audit_turn) <= 12:
			rec += 2
		if dr_t < 0.20:
			rec += 1
		var trust_cap: int = 80 if state.strategic_mandate == "capital_steward" else 70
		var bonus_t: int = int(V38StrategySim.mandate_modifiers(state).get("trust_mo_bonus", 0))
		if state.inst_trust < trust_cap:
			state.inst_trust = mini(trust_cap, state.inst_trust + mini(6, rec) + bonus_t)
		elif state.inst_trust > trust_cap:
			state.inst_trust = maxi(trust_cap, state.inst_trust - 1)
		if state.inst_trust < 20:
			var ps_low: Dictionary = StockSim._find_player_stock(state)
			if not ps_low.is_empty():
				ps_low["price"] = snappedf(maxf(float(ps_low.get("low", 8.0)), float(ps_low.get("price", 40.0)) * 0.99), 0.01)
	if not state.strategic_vc.is_empty() and String(state.strategic_vc.get("status", "")) in ["active", "extended"]:
		var vc: Dictionary = state.strategic_vc
		var left_m: int = int(vc.get("due_turn", state.turn_index)) - state.turn_index
		var elapsed_vc: int = state.turn_index - int(vc.get("signed_turn", state.turn_index))
		# 砂丘极客基金对赌条款：签约满 24 月且营收增速不足 30% 时触发提前回购提醒
		if String(vc.get("id", "")) == "vc_dunegeek" and elapsed_vc == 24 and not bool(vc.get("growth_checked_24m", false)):
			vc["growth_checked_24m"] = true
			var base_rev12: int = maxi(100000, state.last_vc_round_rev12)
			var cur_rev12: int = _annual_operating_rev(state)
			if float(cur_rev12) < float(base_rev12) * 1.30:
				vc["due_turn"] = mini(int(vc.get("due_turn", state.turn_index + 12)), state.turn_index + 6)
				vc["due_pending"] = true
				events.append({"type": "vc_due_soon", "room": "finance", "title": "砂丘对赌条款触发", "text": "【砂丘极客基金】两年营收增速低于 30%，回购窗口提前至 6 个月后，请前往硅谷与资本面板选择现金回购或让股延期。"})
		if left_m == 6 and not bool(vc.get("reminded_6m", false)):
			vc["reminded_6m"] = true
			events.append({"type": "vc_due_soon", "room": "finance", "title": "战略 VC 回购窗口临近", "text": "距【%s】回购触发日还有 6 个月，可前往硅谷与资本面板主动现金回购、让股延期或完成挂牌。" % String(vc.get("name", "战略 VC"))})
		elif left_m <= 0 and not bool(vc.get("due_pending", false)):
			vc["due_pending"] = true
			events.append({"type": "vc_due_soon", "room": "finance", "title": "战略 VC 到期待裁决", "text": "【%s】对赌窗口已到期，请在 2 个月内于硅谷与资本面板选择现金回购或让股延期，逾期将自动延期。" % String(vc.get("name", "战略 VC"))})
		elif left_m <= -2:
			vc["due_pending"] = false
			var res_vc: Dictionary = resolve_vc_buyback(state, "extend")
			events.append({"type": "vc_due_resolved", "room": "finance", "title": "战略 VC 到期结算", "text": String(res_vc.get("msg", ""))})
	if bool(state.short_war.get("active", false)):
		var sw: Dictionary = state.short_war
		sw["months_elapsed"] = int(sw.get("months_elapsed", 0)) + 1
		var p_val: int = int(sw.get("pressure", 100))
		var bb_this: bool = int(sw.get("last_buyback_turn", -99)) == state.turn_index
		var drift: float = -0.04 * float(p_val) / 100.0 + (0.015 if bb_this else 0.0)
		var ps_w: Dictionary = StockSim._find_player_stock(state)
		if not ps_w.is_empty():
			ps_w["price"] = snappedf(maxf(float(ps_w.get("low", 8.0)), float(ps_w.get("price", 40.0)) * (1.0 + drift)), 0.01)
		if int(sw["months_elapsed"]) == 2 and p_val > 50 and (not bool(sw.get("clean_audited", false))) and (not bool(sw.get("second_strike_fired", false))):
			sw["second_strike_fired"] = true
			sw["pressure"] = p_val + 10
			if not ps_w.is_empty():
				ps_w["price"] = snappedf(maxf(float(ps_w.get("low", 8.0)), float(ps_w.get("price", 40.0)) * 0.95), 0.01)
			var sd2: Dictionary = SHORT_SELLERS.get(String(sw.get("seller_id", "short_deepwater")), SHORT_SELLERS["short_deepwater"]) as Dictionary
			events.append({"type": "short_second_strike", "room": "finance", "title": String(sd2["second_title"]), "text": "做空机构发出第二份补刀报告，压制值 +10、股价再承压 5%。"})
		if int(sw["months_elapsed"]) >= int(sw.get("months_limit", 3)) and int(sw.get("pressure", 0)) > 0:
			sw["active"] = false
			sw["outcome"] = "defeat"
			state.last_short_war_end_turn = state.turn_index
			state.inst_trust = mini(state.inst_trust, 30)
			state.buyback_reissue_lock_until = maxi(state.buyback_reissue_lock_until, state.turn_index + 12)
			state.add_reputation(-8)
			if not ps_w.is_empty():
				ps_w["price"] = snappedf(maxf(float(ps_w.get("low", 8.0)), float(ps_w.get("price", 40.0)) * 0.90), 0.01)
			var sdf: Dictionary = SHORT_SELLERS.get(String(sw.get("seller_id", "short_deepwater")), SHORT_SELLERS["short_deepwater"]) as Dictionary
			events.append({"type": "short_war_defeat", "room": "finance", "title": "做空保卫战失利", "text": "股价再跌 10%%，未来 12 个月投行融资通道冻结。%s" % (String(sdf["lose_news"]) % [state.company_name])})
		return
	var ym_now: int = state.year * 100 + state.month
	if ym_now >= 201106 and (state.listing_venue in ["na", "dual"]) and state.short_wars_total < 2 and (state.turn_index - state.last_short_war_end_turn) >= 36:
		var vuln: Dictionary = assess_vulnerabilities(state, data)
		var warn_st: int = int(state.story_flags.get("short_warn_stage", 0))
		if bool(vuln["at_risk"]):
			var sid: String = String(state.story_flags.get("short_warn_seller", vuln["preferred_seller"]))
			if warn_st == 0 and rng.randf() < 0.25:
				state.story_flags["short_warn_stage"] = 1
				state.story_flags["short_warn_seller"] = String(vuln["preferred_seller"])
				var sd_w1: Dictionary = SHORT_SELLERS[String(vuln["preferred_seller"])] as Dictionary
				events.append({"type": "short_rumor_t2", "room": "finance", "title": "坊间做空风声（T-2）", "text": String(sd_w1["rumor_t2"]).replace("%s", state.company_name)})
			elif warn_st == 1:
				state.story_flags["short_warn_stage"] = 2
				var sd_w2: Dictionary = SHORT_SELLERS.get(sid, SHORT_SELLERS["short_deepwater"]) as Dictionary
				events.append({"type": "short_rumor_t1", "room": "finance", "title": "做空调研证实（T-1）", "text": String(sd_w2["rumor_t1"]).replace("%s", state.company_name)})
			elif warn_st >= 2:
				state.story_flags["short_warn_stage"] = 0
				var started: Dictionary = start_short_war(state, data, sid)
				events.append({
					"type": "short_war_started",
					"room": "finance",
					"title": "海外做空报告发布 · %s" % String(started["report_title"]),
					"text": "【%s】发布沽空报告，初始压制值 %d，请在 3 个月内通过回购、审计、业绩或战略 VC 反击清零。" % [String(started["seller_name"]), int(started["pressure"])],
				})
		elif warn_st > 0:
			var sid_c: String = String(state.story_flags.get("short_warn_seller", "short_deepwater"))
			state.story_flags["short_warn_stage"] = 0
			var sd_ok: Dictionary = SHORT_SELLERS.get(sid_c, SHORT_SELLERS["short_deepwater"]) as Dictionary
			events.append({"type": "short_war_averted", "room": "finance", "title": "做空警报解除", "text": String(sd_ok["standdown"]) % [state.company_name]})
