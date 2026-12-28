class_name DomesticSimExt
extends RefCounted

# v3.7 国内中关村强化扩展：年度政企框架集采(4/10月)、自有大厦楼宇协同(8 活事件)、
# 中关村老将外派硅谷(6 封跨文化故事)、1990s NPC 水货压价(全合法对抗)与 2018-2023 供应链自主大考。

const GREY_MARKET_VARIANTS: Array = [
	{"id": "W-1", "title": "水货柜台低价抢客", "text": "中关村南口几家柜台摆出无正规税票的水货，标价比我方正规渠道低一成五。"},
	{"id": "W-2", "title": "渠道商转询水货价", "text": "两名二批商来电探口风，说隔壁批发的港版水货不要税票也能发货，问我方能否让利。"},
	{"id": "W-3", "title": "返修水货涌入售后", "text": "几名顾客抱着别处买的水货机器来门市修，售后人员忙了一上午，正规柜台排起队。"},
	{"id": "W-4", "title": "装机单被低价截流", "text": "月底几家网吧装机单临时改找低价水货商，我方当月硬件出货节奏受到挤压。"},
]

const BUILDING_EVENTS: Array = [
	{"id": "ev_bld_lend_engineer", "min_tenants": 1, "title": "楼上来借人", "text": "九层做网卡的那家赶一批外贸货，老板下楼问能不能借两位硬件工程师两周，工钱出双份。", "neutral_idx": 1, "cash_mult": 6000},
	{"id": "ev_bld_pantry_poach", "min_tenants": 2, "title": "茶水间里的名片", "text": "主程在茶水间接咖啡，三层那家公司的人事塞来一张名片，背面写着数字。主程把名片放到了你桌上。", "neutral_idx": 1, "cash_mult": 0},
	{"id": "ev_bld_joint_bid", "min_tenants": 2, "title": "拉我们进联合体", "text": "四层做系统集成的老韩来串门：下月政企集采要求整体方案，他缺一块自研软件，愿按三七分成。", "neutral_idx": 1, "cash_mult": 0},
	{"id": "ev_bld_elevator_word", "min_tenants": 1, "title": "电梯里听来的", "text": "电梯里十二层做板卡贸易的老钱提到，口岸下季度显存看涨，他已经开始提前备货。", "neutral_idx": 1, "cash_mult": -8000},
	{"id": "ev_bld_generator", "min_tenants": 1, "title": "夏天限电", "text": "供电局发了错峰通知，每周停两个白天。物业经理挨层敲门，商量几家按面积合买柴油发电机。", "neutral_idx": 1, "cash_mult": -5000},
	{"id": "ev_bld_rooftop_sign", "min_tenants": 2, "title": "楼顶那块牌子", "text": "六层刚融资的公司想在楼顶挂自家灯箱，愿意按月付一笔租金。", "neutral_idx": 0, "cash_mult": 1200},
	{"id": "ev_bld_canteen", "min_tenants": 2, "title": "合办一个食堂", "text": "三家租客的行政凑在一起，提议把二层空房改成合办食堂，减少午休排队时间。", "neutral_idx": 1, "cash_mult": -6000},
	{"id": "ev_bld_tiny_tenant", "min_tenants": 1, "title": "楼下的三人小公司", "text": "一层小隔间里的三名年轻人做的方向和我们接近，这个月房租晚了半个月，来问能否宽限几天。", "neutral_idx": 1, "cash_mult": -10000},
]

const EXPAT_LETTERS: Array = [
	{"month": 1, "title": "榨菜吃完了", "body": "老板：到帕洛阿托第五天。租的房子离%s开车二十分钟，驾照还没考下来，每天搭同事的车。这边一顿午饭顶国内一礼拜伙食费，带来的两包榨菜已经吃完了。开会全说英文，我能听懂七成，剩下三成靠猜。——%s"},
	{"month": 2, "title": "凌晨一点的电话会", "body": "老板：这边早上九点，北京是凌晨一点。为了和国内对进度，我把闹钟定在晚上十一点，开完会再睡。湾区同事建议把例会改到北京早八点对湾区下午五点。——%s"},
	{"month": 4, "title": "一行代码改了九遍", "body": "老板：这边审代码很严，三十行改动被提了二十条意见。后来同事格蕾丝给我讲了半小时为什么这么写一年后还能看懂。我把国内代码也翻出来看了，确实值得借鉴。——%s"},
	{"month": 6, "title": "感恩节的火鸡", "body": "老板：感恩节，组里同事请我去他家吃饭。他女儿问我北京有没有这个节，我说我们有中秋，也是一家人围着吃。来了半年，总算不像个外人了。——%s"},
	{"month": 9, "title": "二十四小时不熄灯", "body": "本报讯 %s实现北京与湾区接力开发：北京下班前提交代码，湾区上班后接着测试，次日清晨问题清单已回到北京，研发周期随之压缩。"},
	{"month": 18, "title": "两地都有自己人了", "body": "老板：湾区这边现在有十一个人，四个从北京过来，七个本地招的。上周发布会格蕾丝用中文说了句谢谢北京的同事，台下我们几个都没忍住笑。——%s"},
]


static func supply_chain_pressure(state: GameState, cat_id: int) -> Dictionary:
	# 2018-2023 高端硬件（cat 9,15,16,18,20）供应链自主大考
	if state == null or state.year < 2018 or state.year > 2023:
		return {"active": false, "cost_mult": 1.0, "cap_mult": 1.0, "status": "normal"}
	if not (cat_id in [9, 15, 16, 18, 20]):
		return {"active": false, "cost_mult": 1.0, "cap_mult": 1.0, "status": "normal"}
	if state.rd_tech_platforms.has("domestic_silicon"):
		return {"active": false, "cost_mult": 1.0, "cap_mult": 1.0, "status": "immune"}
	var sea_nd: Dictionary = state.global_trade_nodes.get("sea", {}) as Dictionary
	var has_sea_reroute: bool = bool(sea_nd.get("export_open", false)) and GlobalTradeSim.active_sourcing_discount(state, true) > 0.0
	if has_sea_reroute:
		return {"active": true, "cost_mult": 1.08, "cap_mult": 0.92, "status": "softened"}
	return {"active": true, "cost_mult": 1.18, "cap_mult": 0.82, "status": "strained"}


static func expat_sv_speed_bonus(state: GameState) -> float:
	if state == null or not state.sv_opened:
		return 0.0
	var bonus: float = 0.0
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		if not bool(md.get("expat_sv", false)):
			continue
		var elapsed: int = state.turn_index - int(md.get("expat_start_turn", state.turn_index))
		if bool(md.get("expat_exempt", false)) or elapsed >= 6:
			bonus += 0.08
		else:
			bonus += 0.02
	return minf(0.20, bonus)


static func building_synergy(state: GameState, data: DataLoader = null) -> Dictionary:
	# 自有大厦楼宇协同：活跃科技租客 >=2 研发 +4%，>=20层且满4家封顶 +8% 且外协/签约 -10%（单城取最高1栋）
	if state == null:
		return {"rd_bonus": 0.0, "outsource_disc": 0.0, "best_tenants": 0, "best_site": ""}
	var eff_data: DataLoader = EstateSim.resolve_data(data)
	var best_rd: float = 0.0
	var best_disc: float = 0.0
	var best_t: int = 0
	var best_nm: String = ""
	for s in state.owned_sites:
		var sd: Dictionary = s as Dictionary
		if String(sd.get("mode", "")) != "owned" or String(sd.get("city", "zgc")) != "zgc":
			continue
		var tenants: Array = sd.get("tenants", []) as Array
		var t_cnt: int = tenants.size()
		if t_cnt < 1:
			continue
		var lid: int = int(sd.get("landmark_id", -1))
		var lm: Dictionary = eff_data.landmarks_by_id.get(lid, {}) as Dictionary if eff_data != null else {}
		var floors: int = int(lm.get("floors", 12))
		var rd_b: float = 0.08 if (floors >= 20 and t_cnt >= 4) else (0.04 if t_cnt >= 2 else 0.0)
		var d_b: float = 0.10 if (floors >= 20 and t_cnt >= 4) else 0.0
		if rd_b > best_rd or (is_equal_approx(rd_b, best_rd) and t_cnt > best_t):
			best_rd = rd_b
			best_disc = d_b
			best_t = t_cnt
			best_nm = String(sd.get("name", "自有大厦"))
	return {"rd_bonus": best_rd, "outsource_disc": best_disc, "best_tenants": best_t, "best_site": best_nm}


static func pick_tender_for_date(data: DataLoader, year: int, month: int) -> Dictionary:
	if data == null or year < 1990 or not (month in [4, 10]):
		return {}
	var eff_y: int = mini(year, 2026)
	var pool: Array = []
	for t_v in data.domestic_tenders:
		var td: Dictionary = t_v as Dictionary
		if int(td.get("month", 0)) == month and eff_y >= int(td.get("year_start", 1990)) and eff_y <= int(td.get("year_end", 2026)):
			pool.append(td)
	if pool.is_empty():
		return {}
	var idx: int = posmod(year * 2 + (0 if month == 4 else 1), pool.size())
	return (pool[idx] as Dictionary).duplicate(true)


static func _eval_tender_extra_cond(state: GameState, prod: Dictionary, cond: String, discount_pct: float) -> bool:
	if cond.is_empty():
		return false
	match cond:
		"zgc_stores_2":
			return EstateSim.sites_by_role(state, "store").size() >= 2
		"zgc_stores_3":
			return EstateSim.sites_by_role(state, "store").size() >= 3
		"discount_30":
			return discount_pct >= 0.295
		"discount_20":
			return discount_pct >= 0.195
		"discount_15":
			return discount_pct >= 0.145
		"tech_cad_pcb":
			return state.rd_tech_platforms.has("cad_pcb")
		"tech_erp_workflow":
			return state.rd_tech_platforms.has("erp_workflow")
		"tech_net_protocol":
			return state.rd_tech_platforms.has("net_protocol")
		"tech_cjk_kernel":
			return state.rd_tech_platforms.has("cjk_kernel")
		"tech_mobile_integration":
			return state.rd_tech_platforms.has("mobile_integration")
		"tech_cloud_arch":
			return state.rd_tech_platforms.has("cloud_arch")
		"tech_domestic_silicon":
			return state.rd_tech_platforms.has("domestic_silicon")
		"own_cat_13":
			return _has_own_category(state, 13)
		"own_cat_19":
			return _has_own_category(state, 19)
		"domestic_own":
			return not bool(prod.get("acquired_from_rival", false))
		"export_open":
			return (not state.trade_export_license.is_empty() and state.trade_export_license != "none") or GlobalTradeSim.export_open_count(state) > 0
		"return_or_domestic":
			return state.listing_venue in ["zgc", "dual"] or state.rd_tech_platforms.has("domestic_silicon")
		"dim0_85":
			return _dim_score(prod, 0) >= 85
		"dim1_65":
			return _dim_score(prod, 1) >= 65
		"dim1_80":
			return _dim_score(prod, 1) >= 80
		"dim1_88":
			return _dim_score(prod, 1) >= 88
		"dim2_85":
			return _dim_score(prod, 2) >= 85
	return false


static func _has_own_category(state: GameState, cat_id: int) -> bool:
	for op in state.own_products:
		if int((op as Dictionary).get("category_id", -1)) == cat_id and not bool((op as Dictionary).get("obsolete", false)):
			return true
	return false


static func _dim_score(prod: Dictionary, idx: int) -> int:
	var ds: Array = prod.get("dim_scores", []) as Array
	return int(ds[idx]) if idx >= 0 and idx < ds.size() else int(prod.get("weighted_score", 60))


static func score_tender_bid(state: GameState, tender: Dictionary, prod: Dictionary, bid_discount_pct: float = 0.10) -> Dictionary:
	# 综合分 = 品质*0.45 + 报价竞争力*0.30 + 自研可控(+12) + 声望*0.13 + erp(+6) + 2021回流(+5) + domestic_silicon(+10) + 特色加权(<=+6)
	# 防改价骗标：报价竞争力与结算价均锚定 min(sell_price, base_price)
	var q: float = float(int(prod.get("weighted_score", 60)))
	var disc: float = clampf(bid_discount_pct, 0.0, 0.35)
	var base_p: int = maxi(100, int(prod.get("base_price", prod.get("sell_price", 1500))))
	var sell_p: int = maxi(100, int(prod.get("sell_price", base_p)))
	var ref_p: int = mini(sell_p, base_p)
	var eff_bid_p: int = int(round(float(ref_p) * (1.0 - disc)))
	var eff_disc: float = clampf(1.0 - float(eff_bid_p) / float(base_p), 0.0, 0.40)
	var price_comp: float = clampf(55.0 + eff_disc * 130.0, 40.0, 100.0)
	var own_pts: float = 12.0 if not bool(prod.get("acquired_from_rival", false)) else 0.0
	var rep_pts: float = float(clampi(state.reputation, 0, 100)) * 0.13
	var sys_bonus: float = 0.0
	if state.rd_tech_platforms.has("erp_workflow"):
		sys_bonus += 6.0
	if state.year >= 2021 and state.listing_venue in ["zgc", "dual"]:
		sys_bonus += 5.0
	if state.rd_tech_platforms.has("domestic_silicon"):
		sys_bonus += 10.0
	var feat_bonus: float = 0.0
	var d_idx: int = int(tender.get("dim_idx", 0))
	if _dim_score(prod, d_idx) >= int(tender.get("dim_min", 60)):
		feat_bonus += float(int(tender.get("dim_bonus", 0)))
	if _eval_tender_extra_cond(state, prod, String(tender.get("extra_cond", "")), disc):
		feat_bonus += float(int(tender.get("extra_bonus", 0)))
	feat_bonus = minf(6.0, feat_bonus)
	var total: float = q * 0.45 + price_comp * 0.30 + own_pts + rep_pts + sys_bonus + feat_bonus
	var threshold: float = 64.0 + clampf(float(state.year - 1990) * 0.42, 0.0, 18.0)
	return {
		"score": snappedf(total, 0.1),
		"threshold": snappedf(threshold, 0.1),
		"will_win": total >= threshold,
		"sys_bonus": sys_bonus,
		"feat_bonus": feat_bonus,
	}


static func preview_tender_payout(state: GameState, data: DataLoader, prod: Dictionary, bid_discount_pct: float = 0.10) -> Dictionary:
	var base_p: int = maxi(100, int(prod.get("base_price", prod.get("sell_price", 1500))))
	var sell_p: int = mini(maxi(100, int(prod.get("sell_price", base_p))), base_p)
	var unit_cost: int = int(prod.get("unit_cost", 500))
	var dist_o: Dictionary = EstateSim.district_bonus_summary(state, data) if state != null else {}
	var tier_o: Dictionary = EstateSim.office_tier_bonuses(state) if state != null else {}
	var strat_o: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var is_own_t: bool = not bool(prod.get("acquired_from_rival", false))
	var xc_qty_m: float = float(strat_o.get("tender_qty_mult", 1.0)) if is_own_t else 1.0
	var xc_price_b: float = float(strat_o.get("tender_price_bonus", 0.0)) if is_own_t else 0.0
	var meet_m: float = ExecMeeting.demand_factor(state, true) if (state != null and is_own_t) else 1.0
	var f_perk_b: float = float(state.founder_talent().get("tender_price_bonus", 0.0)) if state != null else 0.0
	var tender_price_mult: float = 1.0 + float(dist_o.get("office_tender_price_bonus", 0.0)) + float(tier_o.get("tender_price_bonus", 0.0)) + f_perk_b + xc_price_b
	# 锚定 base_p 做客单价档位套数折算，既保证低单价基础软件采购套数合理，又严防改高 sell_price 刷集采套利
	var price_tier_m: float = clampf(pow(2600.0 / float(maxi(280, base_p)), 0.52), 0.80, 3.00)
	var bid_p: int = maxi(unit_cost + 80, int(round(float(sell_p) * (1.0 - clampf(bid_discount_pct, 0.0, 0.35)) * tender_price_mult)))
	var yr: int = state.year if state != null else 1995
	var monthly_units: int = maxi(18, int(round(28.0 * EstateSim.era_market_scale(yr) * price_tier_m * xc_qty_m * meet_m)))
	var monthly_net: int = maxi(5000, monthly_units * maxi(50, bid_p - unit_cost))
	return {
		"bid_price": bid_p,
		"unit_cost": unit_cost,
		"monthly_units": monthly_units,
		"monthly_net": monthly_net,
		"total_6m_net": monthly_net * 6,
	}


static func submit_tender_bid(state: GameState, data: DataLoader, product_id: int, bid_discount_pct: float = 0.10) -> Dictionary:
	if state == null or state.domestic_tender_offer.is_empty():
		return {"ok": false, "msg": "当前无在开期的年度政企框架集采标段。"}
	if not state.domestic_tender_active.is_empty():
		return {"ok": false, "msg": "当前尚有履约中的政企框架集采协议（余 %d 月），请待结案后再投新标。" % int(state.domestic_tender_active.get("months_left", 1))}
	var tender: Dictionary = state.domestic_tender_offer
	var target_cat: int = int(tender.get("category_id", -1))
	var prod: Dictionary = {}
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if int(od.get("id", -1)) == product_id and int(od.get("category_id", -1)) == target_cat and not bool(od.get("obsolete", false)):
			prod = od
			break
	if prod.is_empty():
		return {"ok": false, "msg": "仅限在售同品类自研产品参与政企框架集采投标。"}
	var eval: Dictionary = score_tender_bid(state, tender, prod, bid_discount_pct)
	var won: bool = bool(eval["will_win"])
	state.domestic_tender_offer = {}
	if not won:
		return {"ok": false, "won": false, "score": eval["score"], "threshold": eval["threshold"], "msg": "综合评分 %.1f（基准 %.1f）未能中标。%s" % [float(eval["score"]), float(eval["threshold"]), String(tender.get("lose_note", ""))]}
	var pay_pv: Dictionary = preview_tender_payout(state, data, prod, bid_discount_pct)
	var unit_cost: int = int(pay_pv["unit_cost"])
	var monthly_units: int = int(pay_pv["monthly_units"])
	var monthly_net: int = int(pay_pv["monthly_net"])
	state.domestic_tender_active = {
		"id": String(tender.get("id", "")),
		"buyer": String(tender.get("buyer", "政企采购办")),
		"product_name": String(prod.get("name", "自研产品")),
		"kind": String(prod.get("kind", "software")),
		"monthly_units": monthly_units,
		"unit_cost": unit_cost,
		"months_left": 6,
		"monthly_net": monthly_net,
		"last_settled_turn": -1,
	}
	state.tender_wins_count += 1
	state.add_reputation(3)
	OperationsSim.boost_active_tech_progress(state, 8.0)
	for sw in state.standard_wars:
		var swd: Dictionary = sw as Dictionary
		if String(swd.get("status", "")) == "active":
			var p_sc: float = float(swd.get("p_score", 0.0))
			var r_sc: float = float(swd.get("r_score", 0.0))
			p_sc += maxf(12.0, (p_sc + r_sc) * 0.10)
			swd["p_score"] = snappedf(p_sc, 0.01)
			swd["share"] = snappedf(clampf(p_sc / maxf(1.0, p_sc + r_sc), 0.0, 1.0), 0.001)
			break
	state.add_chronicle("框架集采中标", "%s中标【%s】6个月框架协议（综合分 %.1f），月稳定净利 %s。" % [String(prod.get("name", "")), String(tender.get("buyer", "")), float(eval["score"]), ThemeFactory.fmt_compact_money(monthly_net)])
	return {"ok": true, "won": true, "score": eval["score"], "monthly_net": monthly_net, "msg": "%s 锁定 6 个月供货（月净利 %s，标准进度 +8%%，声望 +3）。" % [String(tender.get("win_news", "中标成功。")), ThemeFactory.fmt_compact_money(monthly_net)]}


static func dispatch_zgc_expat(state: GameState, talent_id: int) -> Dictionary:
	if state == null or not state.sv_opened:
		return {"ok": false, "msg": "请先开通硅谷据点后再外派中关村老将。"}
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		if int(md.get("id", -1)) != talent_id:
			continue
		if bool(md.get("expat_sv", false)):
			return {"ok": false, "msg": "%s 已在硅谷任职。" % String(md.get("name", "员工"))}
		var loyal: int = int(md.get("loyalty", 60))
		var exempt: bool = loyal >= 80 or bool(md.get("partner", false))
		md["expat_sv"] = true
		md["expat_start_turn"] = state.turn_index
		md["expat_exempt"] = exempt
		md["expat_letters_sent"] = []
		return {"ok": true, "msg": "已外派 %s 赴硅谷驻点（津贴 +15%%，%s）。" % [String(md.get("name", "员工")), "老将免 6 月磨合惩罚" if exempt else "前 6 月进入跨文化磨合"]}
	return {"ok": false, "msg": "未找到该在职员工。"}


static func settle_active_tender_monthly(state: GameState) -> void:
	if state == null or state.domestic_tender_active.is_empty():
		return
	var act: Dictionary = state.domestic_tender_active
	if int(act.get("last_settled_turn", -1)) == state.turn_index:
		return
	var left: int = int(act.get("months_left", 0))
	if left <= 0:
		state.domestic_tender_active = {}
		return
	act["last_settled_turn"] = state.turn_index
	var net_t: int = int(act.get("monthly_net", 0))
	if String(act.get("kind", "software")) == "hardware":
		var u_need: int = maxi(0, int(act.get("monthly_units", 0)))
		var u_cost_t: int = maxi(100, int(act.get("unit_cost", 500)))
		if u_need > 0:
			var take_fac: int = mini(u_need, FactorySim.available_capacity(state))
			if take_fac > 0:
				state.factory_used_this_month += take_fac
			var rem_u: int = u_need - take_fac
			if rem_u > 0:
				state.outsource_used_this_month += rem_u
				var ext_f: Dictionary = FactorySim.resolve_external_foundry(state)
				var fid_t: String = String(ext_f.get("id", ""))
				if not fid_t.is_empty():
					state.outsource_used_by_foundry[fid_t] = int(state.outsource_used_by_foundry.get(fid_t, 0)) + rem_u
				var surcharge: int = int(round(float(rem_u * u_cost_t) * 0.18))
				net_t = maxi(2000, net_t - surcharge)
	if net_t > 0:
		state.cash += net_t
		state.record_ledger("other_operating_rev", net_t)
	act["months_left"] = left - 1
	if left - 1 <= 0:
		state.domestic_tender_active = {}


static func step_monthly_domestic(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state == null:
		return
	# 1. 在途政企框架集采月结（主循环已在产能复位前调用，此处幂等兜底直接单元测试调用）
	settle_active_tender_monthly(state)
	# 2. 每年 4/10 月刷新年度政企框架集采标段
	if state.year >= 1990 and (state.month == 4 or state.month == 10):
		var new_t: Dictionary = pick_tender_for_date(data, state.year, state.month)
		if not new_t.is_empty():
			state.domestic_tender_offer = new_t
			events.append({
				"type": "domestic_tender_open",
				"room": "sales",
				"title": "年度政企框架集采开标",
				"text": "【%s】发布半年期框架集采，面向同品类在售自研品开放投标。" % String(new_t.get("buyer", "政企采购办")),
			})
	# 3. 中关村老将外派硅谷 6 封连贯跨文化来信
	if state.sv_opened:
		var sv_lot_nm: String = "榆树街车库工坊"
		var sv_s: Array = SiliconValleySim.sv_sites(state)
		if not sv_s.is_empty():
			sv_lot_nm = String((sv_s[0] as Dictionary).get("name", sv_lot_nm))
		for m in state.staff:
			var md: Dictionary = m as Dictionary
			if not bool(md.get("expat_sv", false)):
				continue
			var elapsed: int = state.turn_index - int(md.get("expat_start_turn", state.turn_index))
			var sent: Array = md.get("expat_letters_sent", []) as Array
			for lt in EXPAT_LETTERS:
				var ltd: Dictionary = lt as Dictionary
				var lm_m: int = int(ltd["month"])
				if elapsed == lm_m and not sent.has(lm_m):
					sent.append(lm_m)
					md["expat_letters_sent"] = sent
					var body_s: String = String(ltd["body"])
					var nm_e: String = String(md.get("name", "老将"))
					if lm_m == 1:
						body_s = body_s % [sv_lot_nm, nm_e]
					elif lm_m == 9:
						body_s = body_s % [state.company_name]
					else:
						body_s = body_s % [nm_e]
					if lm_m == 6:
						md["loyalty"] = mini(100, int(md.get("loyalty", 75)) + 4)
					events.append({
						"type": "expat_letter",
						"room": "lab",
						"title": "硅谷来信 · %s" % String(ltd["title"]),
						"text": body_s,
					})
	# 4. 1990s NPC 水货压价随机压力（全合法：读取难度曲线 grey_freq/grey_depth，自研品牌减半受创并反促技术迭代，1998-07 打私后归零）
	if state.year >= 1990 and state.year <= 1999 and not bool(state.story_flags.get("anti_smuggling_1998", false)):
		var prof_gm: Dictionary = TurnEngine.difficulty_profile(state.npc_difficulty)
		var diff_freq: float = float(prof_gm.get("grey_freq", 1.0))
		var diff_depth: float = float(prof_gm.get("grey_depth", 0.08))
		if (state.turn_index - int(state.story_flags.get("last_grey_market_turn", -99))) >= 14 and rng.randf() < (0.08 * diff_freq):
			state.story_flags["last_grey_market_turn"] = state.turn_index
			var gm_pool: Array = []
			for gv_v in GREY_MARKET_VARIANTS:
				var gvd: Dictionary = gv_v as Dictionary
				if String(gvd["id"]) == "W-4" and state.year < 1998:
					continue
				gm_pool.append(gvd)
			var v: Dictionary = gm_pool[rng.randi_range(0, gm_pool.size() - 1)] as Dictionary
			var has_own_shield: bool = state.self_developed_product_count() > 0
			var eff_pen: float = -(diff_depth * (0.35 if has_own_shield else 0.65))
			state.temp_sales_penalty = minf(state.temp_sales_penalty, eff_pen)
			state.temp_sales_penalty_months = maxi(state.temp_sales_penalty_months, 2)
			var gm_tail: String = "（渠道短期承压 %.1f%% · 2个月；坚持正规保修并加速自研可抵御水货冲击）" % (absf(eff_pen) * 100.0)
			if has_own_shield:
				OperationsSim.boost_active_tech_progress(state, 3.0)
				gm_tail = "（自有品牌口碑护城河将水货分流压至 %.1f%%，倒逼在研技术进度 +3%%）" % (absf(eff_pen) * 100.0)
			events.append({
				"type": "npc_grey_market_pressure",
				"room": "sales",
				"title": String(v["title"]),
				"text": "%s %s" % [String(v["text"]), gm_tail],
			})
	# 5. 自有大厦楼宇生态协同活事件（每 6 月最多 1 次，8 类事件各自匹配真实叙事效果）
	var syn: Dictionary = building_synergy(state, data)
	if int(syn["best_tenants"]) >= 1 and (state.turn_index - int(state.story_flags.get("last_bld_event_turn", -99))) >= 6:
		if rng.randf() < 0.22:
			state.story_flags["last_bld_event_turn"] = state.turn_index
			var elig: Array = []
			for be in BUILDING_EVENTS:
				var bed: Dictionary = be as Dictionary
				if int(syn["best_tenants"]) >= int(bed["min_tenants"]):
					elig.append(bed)
			if not elig.is_empty():
				var picked: Dictionary = elig[rng.randi_range(0, elig.size() - 1)] as Dictionary
				var eid_b: String = String(picked.get("id", ""))
				var ops_b: float = EstateSim.era_ops_mult(state.year)
				var delta_note: String = ""
				match eid_b:
					"ev_bld_lend_engineer", "ev_bld_rooftop_sign":
						var bonus_c: int = maxi(500, int(round(float(int(picked.get("cash_mult", 1200))) * ops_b / 500.0)) * 500)
						state.cash += bonus_c
						state.record_ledger("other_operating_rev", bonus_c)
						delta_note = "（楼宇协作收益 +%s）" % ThemeFactory.fmt_compact_money(bonus_c)
					"ev_bld_pantry_poach":
						var best_m: Dictionary = {}
						for sm in state.staff:
							var smd: Dictionary = sm as Dictionary
							if best_m.is_empty() or int(smd.get("tech_skill", 0)) > int(best_m.get("tech_skill", 0)):
								best_m = smd
						if not best_m.is_empty():
							best_m["loyalty"] = mini(100, int(best_m.get("loyalty", 75)) + 5)
						state.add_reputation(1)
						delta_note = "（核心骨干亮明心迹忠心 +5，声望 +1）"
					"ev_bld_joint_bid":
						var jb_cash: int = maxi(1500, int(round(4500.0 * ops_b / 500.0)) * 500)
						state.cash += jb_cash
						state.record_ledger("other_operating_rev", jb_cash)
						state.add_reputation(1)
						delta_note = "（联合体软件分成 +%s，声望 +1）" % ThemeFactory.fmt_compact_money(jb_cash)
					"ev_bld_elevator_word":
						var cur_hk: Dictionary = state.trade_sourcing_buffs.get("hk_sz", {}) as Dictionary
						state.trade_sourcing_buffs["hk_sz"] = {
							"until_turn": maxi(int(cur_hk.get("until_turn", 0)), state.turn_index + 3),
							"disc": maxf(float(cur_hk.get("disc", 0.0)), 0.06),
						}
						state.add_reputation(1)
						delta_note = "（提前锁价获 3 个月元器件采购成本 -6%，声望 +1）"
					"ev_bld_generator":
						var gen_c: int = maxi(1000, int(round(2500.0 * ops_b / 500.0)) * 500)
						if state.cash > gen_c * 4:
							state.cash -= gen_c
							state.record_ledger("operating_expense", gen_c)
							OperationsSim.boost_active_tech_progress(state, 4.0)
							state.add_reputation(2)
							delta_note = "（合购备用电源 -%s，保障不断电研发进度 +4%%、声望 +2）" % ThemeFactory.fmt_compact_money(gen_c)
						else:
							state.add_reputation(1)
							delta_note = "（协调错峰排班互助，声望 +1）"
					"ev_bld_canteen":
						for sm in state.staff:
							var smd: Dictionary = sm as Dictionary
							smd["loyalty"] = mini(100, int(smd.get("loyalty", 75)) + 2)
						state.add_reputation(1)
						delta_note = "（合办园区食堂全员忠心 +2，声望 +1）"
					"ev_bld_tiny_tenant":
						OperationsSim.boost_active_tech_progress(state, 4.0)
						state.add_reputation(2)
						delta_note = "（宽限初创租客获技术交流反哺 +4%%，园区口碑声望 +2）"
					_:
						state.add_reputation(1)
						delta_note = "（大厦园区协同声望 +1）"
				events.append({
					"type": "building_synergy_event",
					"room": "finance",
					"title": "楼宇协同 · %s" % String(picked["title"]),
					"text": "【%s】%s%s" % [String(syn["best_site"]), String(picked["text"]), delta_note],
				})
