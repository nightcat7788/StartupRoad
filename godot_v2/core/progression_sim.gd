class_name ProgressionSim
extends RefCounted


const FEATURE_META: Dictionary = {
	"research": {"name": "研发中心", "hint": "1984年04月 或 招募首位研发人才后解锁"},
	"rivalry": {"name": "商战外交", "hint": "1985年04月 或 声望达到 24 / 首款自研上市后解锁"},
	"factory": {"name": "生产工厂", "hint": "1986年01月 或 立项首款硬件 / 租建工业基地后解锁"},
	"espionage_law": {"name": "商战暗战与法务", "hint": "1987年03月【中关村版权暗战】事件后解锁"},
	"stock_market": {"name": "科创股市", "hint": "1990年12月【沪深交易所鸣锣开市】后解锁"},
	"ipo": {"name": "企业 IPO 上市", "hint": "1992年04月【南巡春风与股份制改造】后解锁"},
	"ma": {"name": "战略并购 M&A", "hint": "1992年04月 或完成 IPO / 声望达到 45 后解锁"},
	"cat_internet": {"name": "互联网与即时通讯研发", "hint": "2000年01月 互联网与即时通讯赛道解锁"},
	"mega_chain": {"name": "全国连锁数码大卖场", "hint": "2001年01月 解锁多店连锁协同（≥2 处商办/卖场总吞吐 +15%）"},
	"cat_phone": {"name": "智能手机与移动终端研发", "hint": "2008年01月 智能手机与移动终端赛道解锁"},
	"ecom": {"name": "电商自营与全国分销", "hint": "2010年01月 解锁线上直营减负（自研实体客流负荷 -35%、分销带宽 +15%）"},
	"cat_cloud": {"name": "云计算与大数据平台研发", "hint": "2013年01月 云计算与大数据赛道解锁"},
	"xinchuang": {"name": "信创与政企自主生态", "hint": "2018年01月 解锁政企信创集采长单（招标频率 +18%、单量 +25%、单价 +16%）"},
	"cat_ai": {"name": "大模型与 AI 算力研发", "hint": "2020年01月 大模型与智能算力赛道解锁"},
}


static func is_unlocked(state: GameState, feat: String) -> bool:
	if state == null:
		return false
	if state.unlocked_features.has(feat):
		return true
	match feat:
		"research":
			if state.turn_index >= 3 or state.year > 1984 or (state.year == 1984 and state.month >= 4):
				return true
			if not state.active_projects.is_empty() or not state.own_products.is_empty():
				return true
			for m in state.staff:
				if String(m.get("room", "")) == "lab":
					return true
			return false
		"rivalry":
			return state.year > 1985 or (state.year == 1985 and state.month >= 4) or state.reputation >= 24 or state.self_developed_product_count() >= 1
		"factory":
			if state.year >= 1986 or EstateSim.total_factory_capacity(state) > 0:
				return true
			for pr_f in state.active_projects:
				if String(pr_f.get("kind", "")) == "hardware":
					return true
			for op_f in state.own_products:
				if String(op_f.get("kind", "")) == "hardware":
					return true
			return false
		"espionage_law":
			return state.year > 1987 or (state.year == 1987 and state.month >= 3)
		"stock_market":
			return state.year > 1990 or (state.year == 1990 and state.month >= 12)
		"ipo":
			return state.year > 1992 or (state.year == 1992 and state.month >= 4)
		"ma":
			return RivalrySim.can_acquire_rivals(state)
		"cat_internet":
			return state.turn_index >= 192
		"mega_chain":
			return state.turn_index >= 204
		"cat_phone":
			return state.turn_index >= 288
		"ecom":
			return state.turn_index >= 312
		"cat_cloud":
			return state.turn_index >= 348
		"xinchuang":
			return state.turn_index >= 408
		"cat_ai":
			return state.turn_index >= 432
	return true


static func unlock_feature(state: GameState, feat: String) -> bool:
	if state == null or feat.is_empty():
		return false
	if state.unlocked_features.has(feat):
		return false
	state.unlocked_features[feat] = state.date_string()
	return true


static func doctrine_has_affinity(doctrine: String, protagonist_id: String) -> bool:
	match doctrine:
		"industrial":
			return protagonist_id == "speculator"
		"tech":
			return protagonist_id in ["tsinghua", "researcher"]
		"capital":
			return protagonist_id in ["comeback", "heir"]
	return false


static func era_and_strategy_bonuses(state: GameState) -> Dictionary:
	# 聚合 2001+ 三大时代解锁（mega_chain / ecom / xinchuang）、高光战略抉择 Flag 与三大战略流派的单一数值出口
	if state == null:
		return {
			"mega_chain_active": false, "ecom_active": false, "xinchuang_active": false,
			"store_cap_mult": 1.0, "ecom_store_load_mult": 1.0, "dist_bw_mult": 1.0,
			"tender_prob_bonus": 0.0, "tender_qty_mult": 1.0, "tender_price_bonus": 0.0,
			"sales_mult_bonus": 0.0, "rd_quality_bonus": 0, "ops_cost_discount": 0.0,
			"ipo_raise_mult": 1.0, "ipo_price_mult": 1.0, "credit_mult_bonus": 0.0,
			"ma_discount": 0.0, "patent_mult_bonus": 0.0,
			"doctrine": "", "doctrine_affinity": false, "doctrine_ipo_raise_mult": 1.0,
			"hw_cost_mult": 1.0, "oem_profit_mult": 1.0, "agency_slot_bonus": 0,
			"stock_cap_mult": 1.0, "ma_cost_mult": 1.0, "credit_mult": 1.0,
			"rd_quality_add": 0, "ipo_dilution_add": 0.0, "capital_mandatory_div": false, "capital_mandatory_div_rate": 0.0,
			"patent_royalty_mult": 1.0, "std_war_mult": 1.0, "trait_th_delta": 0,
			"sales_vol_mult": 1.0, "factory_cap_mult": 1.0,
		}
	var sf: Dictionary = state.story_flags
	var doc: String = state.doctrine
	var has_affinity: bool = doctrine_has_affinity(doc, state.protagonist_id)
	var aff_mult: float = 1.5 if has_affinity else 1.0
	var commercial_sites: int = 0
	for s in state.owned_sites:
		var sd_mc: Dictionary = s as Dictionary
		if String(sd_mc.get("city", "zgc")) == "sv":
			continue
		var rl: String = String(sd_mc.get("role", ""))
		if rl == "hq" or rl == "store":
			commercial_sites += 1
	var mega_on: bool = is_unlocked(state, "mega_chain") and commercial_sites >= 2
	var ecom_on: bool = is_unlocked(state, "ecom")
	var xc_on: bool = is_unlocked(state, "xinchuang")

	var doc_store_cap_mult: float = 1.0
	var hw_cost_mult: float = 1.0
	var oem_profit_mult: float = 1.0
	var agency_slot_bonus: int = 0
	var doc_ipo_raise_mult: float = 1.0
	var stock_cap_mult: float = 1.0
	var ma_cost_mult: float = 1.0
	var credit_mult: float = 1.0
	var rd_quality_add: int = 0
	var ipo_dilution_add: float = 0.0
	var capital_mandatory_div: bool = false
	var capital_mandatory_div_rate: float = 0.0
	var patent_royalty_mult: float = 1.0
	var std_war_mult: float = 1.0
	var trait_th_delta: int = 0
	var sales_vol_mult: float = 1.0
	var factory_cap_mult: float = 1.0

	match doc:
		"industrial":
			doc_store_cap_mult = 1.0 + 0.20 * aff_mult
			# 硬件成本系数全局下限 0.50，与首发/补货公式一致；身世亲和不再跌破下限。
			hw_cost_mult = maxf(0.50, 1.0 - 0.35 * aff_mult)
			oem_profit_mult = 1.0 + 0.25 * aff_mult
			agency_slot_bonus = int(round(4.0 * aff_mult))
			# 当前设计：销量与工厂产能对非亲和主角同样生效（不按 aff_mult 缩放）。
			sales_vol_mult = 1.30
			factory_cap_mult = 1.25
			doc_ipo_raise_mult = 0.75
			stock_cap_mult = 0.50
		"capital":
			doc_ipo_raise_mult = 1.0 + 0.20 * aff_mult
			ma_cost_mult = 1.0 - 0.12 * aff_mult
			credit_mult = 1.0 + 0.25 * aff_mult
			stock_cap_mult = 1.0 + 0.30 * aff_mult
			rd_quality_add = -2
			ipo_dilution_add = 5.0
			capital_mandatory_div = true
			capital_mandatory_div_rate = 0.105
		"tech":
			rd_quality_add = int(round(3.0 * aff_mult))
			patent_royalty_mult = 1.0 + 0.30 * aff_mult
			std_war_mult = 1.0 + 0.35 * aff_mult
			trait_th_delta = -1
			sales_vol_mult = 0.92
			agency_slot_bonus = -4
			doc_store_cap_mult = 0.90

	var store_cap_mult: float = (1.15 if mega_on else 1.0) * doc_store_cap_mult
	var ecom_load_m: float = 0.65 if ecom_on else 1.0
	var dist_bw_m: float = (1.15 if ecom_on else 1.0) + (0.10 if bool(sf.get("crown_eco_expansion", false)) else 0.0)
	var tender_prob: float = 0.18 if xc_on else 0.0
	var tender_qty_m: float = 1.25 if xc_on else 1.0
	var tender_price: float = (0.16 if xc_on else 0.0) + (0.08 if bool(sf.get("sprint_allin", false)) else 0.0)
	var sales_b: float = (0.06 if bool(sf.get("crown_eco_expansion", false)) else 0.0) + (0.08 if bool(sf.get("sprint_allin", false)) else 0.0)
	var rd_q: int = (2 if bool(sf.get("strategy_organic_rd", false)) else 0) + (3 if bool(sf.get("crown_tech_moat", false)) else 0) + (2 if bool(sf.get("sprint_legacy", false)) else 0)
	var ops_d: float = (0.03 if bool(sf.get("route_industrial_steady", false)) else 0.0) + (0.04 if bool(sf.get("sprint_legacy", false)) else 0.0)
	var ipo_raise_m: float = (1.0 + (0.08 if (doc.is_empty() and bool(sf.get("route_capital_ipo", false))) else 0.0) + (0.06 if bool(sf.get("ipo_roadshow_done", false)) else 0.0)) * doc_ipo_raise_mult
	var ipo_price_m: float = 1.10 if bool(sf.get("ipo_roadshow_done", false)) else 1.0
	var credit_b: float = 0.10 if (doc.is_empty() and bool(sf.get("route_capital_ipo", false))) else 0.0
	var ma_disc: float = 0.08 if bool(sf.get("strategy_ma_focus", false)) else 0.0
	var pat_b: float = 0.10 if bool(sf.get("crown_tech_moat", false)) else 0.0
	return {
		"mega_chain_active": mega_on,
		"ecom_active": ecom_on,
		"xinchuang_active": xc_on,
		"store_cap_mult": store_cap_mult,
		"ecom_store_load_mult": ecom_load_m,
		"dist_bw_mult": dist_bw_m,
		"tender_prob_bonus": tender_prob,
		"tender_qty_mult": tender_qty_m,
		"tender_price_bonus": tender_price,
		"sales_mult_bonus": sales_b,
		"rd_quality_bonus": rd_q,
		"ops_cost_discount": ops_d,
		"ipo_raise_mult": ipo_raise_m,
		"ipo_price_mult": ipo_price_m,
		"credit_mult_bonus": credit_b,
		"ma_discount": ma_disc,
		"patent_mult_bonus": pat_b,
		"doctrine": doc,
		"doctrine_affinity": has_affinity,
		"doctrine_ipo_raise_mult": doc_ipo_raise_mult,
		"hw_cost_mult": hw_cost_mult,
		"oem_profit_mult": oem_profit_mult,
		"agency_slot_bonus": agency_slot_bonus,
		"stock_cap_mult": stock_cap_mult,
		"ma_cost_mult": ma_cost_mult,
		"credit_mult": credit_mult,
		"rd_quality_add": rd_quality_add,
		"ipo_dilution_add": ipo_dilution_add,
		"capital_mandatory_div": capital_mandatory_div,
		"capital_mandatory_div_rate": capital_mandatory_div_rate,
		"patent_royalty_mult": patent_royalty_mult,
		"std_war_mult": std_war_mult,
		"trait_th_delta": trait_th_delta,
		"sales_vol_mult": sales_vol_mult,
		"factory_cap_mult": factory_cap_mult,
	}


static func _signed_int(v: int) -> String:
	return ("+%d" % v) if v >= 0 else str(v)


static func _signed_pct(mult: float) -> String:
	return _signed_int(int(round((mult - 1.0) * 100.0))) + "%"


static func doctrine_summary(state: GameState) -> Dictionary:
	# 流派长期加成与代价的玩家可读出口。所有数值直接读 era_and_strategy_bonuses，
	# UI、抉择说明与测试共用，禁止在界面另写一份常量。
	if state == null or state.doctrine.is_empty():
		return {"title": "战略流派 · 尚未拍板", "lines": ["1993–1998 年【股份制改制与战略流派抉择】后，此处展示长期生效的流派加成与代价。"]}
	var b: Dictionary = era_and_strategy_bonuses(state)
	var doc_store: float = float(b.get("store_cap_mult", 1.0)) / (1.15 if bool(b.get("mega_chain_active", false)) else 1.0)
	var doc: String = state.doctrine
	var title: String = {"industrial": "实业制造", "capital": "资本运作", "tech": "技术标准"}.get(doc, doc)
	var lines: Array[String] = []
	match doc:
		"industrial":
			lines.append("硬件首发与补货成本 ×%s（0.50 下限）；自研与代理销量 ×%s" % [snappedf(b.get("hw_cost_mult", 1.0), 0.001), snappedf(b.get("sales_vol_mult", 1.0), 0.01)])
			lines.append("工厂产能 ×%s；门店容量 %s" % [snappedf(b.get("factory_cap_mult", 1.0), 0.01), _signed_pct(doc_store)])
			lines.append("OEM 代工利润 ×%s；代理柜位 %s" % [snappedf(b.get("oem_profit_mult", 1.0), 0.001), _signed_int(int(b.get("agency_slot_bonus", 0)))])
			lines.append("管理部运营费用 -3%%；IPO 募资 ×%s；单票持仓上限 ×%s" % [snappedf(b.get("doctrine_ipo_raise_mult", 1.0), 0.01), snappedf(b.get("stock_cap_mult", 1.0), 0.01)])
		"capital":
			lines.append("IPO 募资 ×%s；信贷额度 ×%s；并购费用 ×%s" % [snappedf(b.get("doctrine_ipo_raise_mult", 1.0), 0.01), snappedf(b.get("credit_mult", 1.0), 0.01), snappedf(b.get("ma_cost_mult", 1.0), 0.01)])
			lines.append("单票持仓上限 ×%s；研发品质 %s；IPO 外部稀释 +%s%%" % [snappedf(b.get("stock_cap_mult", 1.0), 0.01), _signed_int(int(b.get("rd_quality_add", 0))), snappedf(b.get("ipo_dilution_add", 0.0), 0.1)])
			lines.append("上市后每年 12 月按当年经营净利 %s%% 强制现金分红" % snappedf(float(b.get("capital_mandatory_div_rate", 0.0)) * 100.0, 0.1))
		"tech":
			lines.append("研发品质 %s；专利授权收益 ×%s；行业标准战收益 ×%s" % [_signed_int(int(b.get("rd_quality_add", 0))), snappedf(b.get("patent_royalty_mult", 1.0), 0.01), snappedf(b.get("std_war_mult", 1.0), 0.01)])
			lines.append("传奇人才声望门槛 %s；销量 ×%s；代理柜位 %s；门店容量 -10%%" % [_signed_int(int(b.get("trait_th_delta", 0))), snappedf(b.get("sales_vol_mult", 1.0), 0.01), _signed_int(int(b.get("agency_slot_bonus", 0)))])
	if bool(b.get("doctrine_affinity", false)):
		lines.append("身世亲和：硬件/门店/OEM/柜位等部分流派加成按 1.5× 计算")
	return {"title": "战略流派 · " + title, "lines": lines}


static func sync_feature_unlocks(state: GameState, events: Array) -> Array:
	var newly: Array = []
	for feat in ["research", "rivalry", "factory", "espionage_law", "stock_market", "ipo", "ma", "cat_internet", "mega_chain", "cat_phone", "ecom", "cat_cloud", "xinchuang", "cat_ai"]:
		if not state.unlocked_features.has(feat) and is_unlocked(state, feat):
			state.unlocked_features[feat] = state.date_string()
			newly.append(feat)
			var fm: Dictionary = FEATURE_META.get(feat, {})
			events.append({
				"type": "feature_unlocked",
				"room": "boss",
				"feature": feat,
				"title": "新系统解锁 · %s" % String(fm.get("name", feat)),
				"text": "随着时代演进与公司成长，【%s】现已正式开放！" % String(fm.get("name", feat)),
			})
	return newly


static func check_era_events(state: GameState, data: DataLoader, events: Array) -> void:
	# 产业决策可能先占用弹窗。先收集到期事件，展示时才发放解锁和市场加成。
	var ready: Dictionary = {}
	var new_exact: Array = []
	var new_catchup: Array = []
	var cur_ym: int = state.year * 12 + state.month
	for ev in data.era_events:
		var eid: String = String(ev.get("id", ""))
		if state.triggered_event_ids.has(eid):
			continue
		var req_protag: String = String(ev.get("protagonist_id", ""))
		if not req_protag.is_empty() and req_protag != state.protagonist_id:
			continue
		var req_flag: String = String(ev.get("requires_flag", ""))
		if not req_flag.is_empty() and not bool(state.story_flags.get(req_flag, false)):
			continue
		var ev_y: int = int(ev.get("year", 0))
		var ev_m: int = int(ev.get("month", 0))
		var ev_ym: int = ev_y * 12 + ev_m
		var is_conditional: bool = (not req_protag.is_empty()) or (not req_flag.is_empty())
		var is_dyn_win: bool = bool(ev.get("dynamic_window", false))
		var exact_match: bool = (ev_y == state.year and ev_m == state.month)
		var date_ok: bool = exact_match or (is_conditional and cur_ym >= ev_ym and (is_dyn_win or cur_ym <= ev_ym + 18))
		if date_ok or (cur_ym >= ev_ym and state.deferred_era_ids.has(eid)):
			ready[eid] = ev
			if not state.deferred_era_ids.has(eid):
				if exact_match:
					new_exact.append(eid)
				else:
					new_catchup.append(eid)
	for eid_ex in new_exact:
		state.deferred_era_ids.append(eid_ex)
	for eid_cu in new_catchup:
		state.deferred_era_ids.append(eid_cu)
	if not state.pending_era_event.is_empty():
		return
	while not state.deferred_era_ids.is_empty():
		var eid: String = str(state.deferred_era_ids.pop_front())
		if not ready.has(eid):
			continue
		var ev: Dictionary = ready[eid]
		state.triggered_event_ids[eid] = true
		state.pending_era_event = ev.duplicate(true)
		var ufeat: String = String(ev.get("unlock_feature", ""))
		if not ufeat.is_empty():
			unlock_feature(state, ufeat)
		var cat_id: int = int(ev.get("category_id", 0))
		var boost: float = float(ev.get("sector_boost", 0.0))
		if absf(boost) > 0.01:
			StockSim.boost_sector(state, cat_id, boost)
			# 同步作用于实体品类市场景气度，避免开市前/无股板块事件空放
			var ck_e: String = str(cat_id)
			if state.category_markets.has(ck_e):
				var rec_e: Dictionary = state.category_markets[ck_e]
				var cur_c_e: int = int(rec_e.get("capacity", 10000))
				var base_c_e: int = maxi(1000, int(rec_e.get("base", 10000)))
				rec_e["capacity"] = clampi(int(round(float(cur_c_e) * (1.0 + boost * 0.45))), int(round(float(base_c_e) * 0.45)), base_c_e * 12)
				rec_e["trend_pct"] = snappedf(float(rec_e.get("trend_pct", 0.0)) + boost * 10.0, 0.1)
				state.category_markets[ck_e] = rec_e
		var ev_out: Dictionary = {
			"type": "era_event",
			"room": "boss",
			"title": String(ev.get("title", "时代大事件")),
			"text": String(ev.get("desc", "")),
		}
		var ev_art_key: String = String(ev.get("art_key", ""))
		if not ev_art_key.is_empty():
			ev_out["art_key"] = ev_art_key
		var ev_chain_tag: String = String(ev.get("chain_tag", ""))
		if not ev_chain_tag.is_empty():
			ev_out["chain_tag"] = ev_chain_tag
		events.append(ev_out)
		return
	check_highlight_decisions(state, data, events)


static func check_highlight_decisions(state: GameState, data: DataLoader, events: Array) -> void:
	# v3.1 高光拍板节点（提案 §3.4）：在全托管长跑的关键战略分水岭强制交回人手拍板，拍板后保留原托管设置
	if not state.pending_era_event.is_empty():
		return
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var hl_ev: Dictionary = {}
	var hl_key: String = ""
	if state.doctrine.is_empty() and ((state.year >= 1993 and state.year <= 1998) or state.start_year >= 1999) and not bool(state.story_flags.get("hl_1993_corp", false)):
		hl_key = "hl_1993_corp"
		var corp_fee: int = int(round(25000.0 * ops_m / 1000.0)) * 1000
		var doc_desc: String = "公司已进入规模经营阶段。作为掌门人，你要拍板下一个阶段的战略流派：" if state.start_year >= 1999 else "1990 年代中关村迎来现代企业改制大潮。作为掌门人，你要拍板公司下一个十年的战略流派："
		hl_ev = {
			"id": hl_key,
			"is_highlight": true,
			"neutral_idx": 0,
			"year": state.year,
			"month": state.month,
			"title": "【高光拍板】股份制改制与战略流派抉择",
			"desc": doc_desc,
			"choices": [
				{"label": "实业制造：硬件成本×0.50~0.65、销量×1.30、工厂产能×1.25、柜位+4~6、管理部费用-3%；代价：IPO募资×0.75、炒股仓位×0.5（¥0，忠诚+8，声望+3）", "cash": 0, "rep": 3, "loyalty_all": 8, "doctrine": "industrial", "set_flag": "route_industrial_steady"},
				{"label": "资本运作：IPO募资/信贷/并购优化、持仓上限+30%%~45%%；代价：研发品质-2、外部稀释+5%%、上市后每年强制分红10.5%%（-%s，声望+6，研发+2%%）" % ThemeFactory.fmt_compact_money(corp_fee), "cash": -corp_fee, "rep": 6, "rd_perm": 0.02, "doctrine": "capital", "set_flag": "route_capital_ipo"},
				{"label": "技术标准：研发品质+3~5、专利与标准战加成、人才门槛-1；代价：销量×0.92、代理柜位-4、门店容量-10%%（-%s，研发+4%%，声望+4）" % ThemeFactory.fmt_compact_money(corp_fee), "cash": -corp_fee, "rep": 4, "rd_perm": 0.04, "doctrine": "tech", "set_flag": "route_tech_standard"},
			],
		}
	elif not state.ipo_completed and not bool(state.story_flags.get("hl_ipo_ready", false)) and bool(StockSim.ipo_requirements(state, data).get("eligible", false)):
		hl_key = "hl_ipo_ready"
		var roadshow_c: int = int(round(40000.0 * ops_m / 1000.0)) * 1000
		hl_ev = {
			"id": hl_key,
			"is_highlight": true,
			"art_key": "event_ipo_gong",
			"year": state.year,
			"month": state.month,
			"title": "【高光拍板】公司已达%s IPO 敲钟门槛！" % listing_board_label(state.year, state.month),
			"desc": "保荐券商与中关村管委会发来上市辅导通过函：公司净资产、声望与自研产品线已全面达标，请你亲自定调上市节奏！",
			"choices": [
				{"label": "启动全国路演预热，准备择机敲钟（-%s，声望+7，销量+12%%）" % ThemeFactory.fmt_compact_money(roadshow_c), "cash": -roadshow_c, "rep": 7, "sales_temp": 0.12, "set_flag": "ipo_roadshow_done"},
				{"label": "先打磨王牌新品再登台，不急于一时（¥0，在研+22%%，声望+3）", "cash": 0, "rep": 3, "rd_progress": 22.0},
			],
		}
	elif state.year >= 1996 and state.ma_deals_done == 0 and not bool(state.story_flags.get("hl_ma_titan", false)) and RivalrySim.can_acquire_rivals(state) and state.net_worth(data) >= int(round(1200000.0 * ops_m)):
		hl_key = "hl_ma_titan"
		var ma_prep: int = int(round(35000.0 * ops_m / 1000.0)) * 1000
		hl_ev = {
			"id": hl_key,
			"is_highlight": true,
			"year": state.year,
			"month": state.month,
			"title": "【高光拍板】行业洗牌期：外部并购还是内生深耕？",
			"desc": "多家老牌中关村友商在技术换代中显露疲态，投资银行送来并购标的清单。你要如何定调公司的扩张战略？",
			"choices": [
				{"label": "成立战略投资部，布局行业并购（-%s，研发+2%%，声望+5）" % ThemeFactory.fmt_compact_money(ma_prep), "cash": -ma_prep, "rep": 5, "rd_perm": 0.02, "set_flag": "strategy_ma_focus"},
				{"label": "拒绝资本诱惑，重注内部自研攻关（¥0，在研+24%%，全员忠诚+6）", "cash": 0, "rep": 3, "rd_progress": 24.0, "loyalty_all": 6, "set_flag": "strategy_organic_rd"},
			],
		}
	elif state.turn_index >= 36 and not bool(state.story_flags.get("hl_top3_crown", false)) and int(RivalAiSim.company_rankings(state, data).get("player_rank", 99)) <= 3:
		hl_key = "hl_top3_crown"
		hl_ev = {
			"id": hl_key,
			"is_highlight": true,
			"year": state.year,
			"month": state.month,
			"title": "【高光拍板】跻身中关村前三甲：生态扩张还是技术封神？",
			"desc": "%s 正式杀入中关村企业实力榜前三！全行业都在看你下一步怎么出牌：" % state.company_name,
			"choices": [
				{"label": "打响全国生态品牌战役（销量+16%% 持续4月，声望+6）", "cash": 0, "rep": 6, "sales_temp": 0.16, "set_flag": "crown_eco_expansion"},
				{"label": "沉淀底层核心技术护城河（永久研发+3%%，全员忠诚+6）", "cash": 0, "rep": 4, "rd_perm": 0.03, "loyalty_all": 6, "set_flag": "crown_tech_moat"},
			],
		}
	elif state.year >= 2024 and not state.completed_43_years and not bool(state.story_flags.get("hl_2024_sprint", false)):
		hl_key = "hl_2024_sprint"
		var sprint_c: int = int(round(60000.0 * ops_m / 1000.0)) * 1000
		hl_ev = {
			"id": hl_key,
			"is_highlight": true,
			"art_key": "event_ai_compute",
			"year": state.year,
			"month": state.month,
			"title": "【高光拍板】最后三年终局冲刺：定鼎 43 年传奇！",
			"desc": "距离 2026 年底 43 年时代答卷只剩最后三年。站在 AI 算力浪潮之巅，请你亲自拍板收官战略：",
			"choices": [
				{"label": "All-in 冲刺时代王座（-%s，全渠道销量+18%%，研发+3%%，声望+8）" % ThemeFactory.fmt_compact_money(sprint_c), "cash": -sprint_c, "rep": 8, "rd_perm": 0.03, "sales_temp": 0.18, "set_flag": "sprint_allin"},
				{"label": "稳守百年基业与团队传承（¥0，全员忠诚+10，声望+5）", "cash": 0, "rep": 5, "loyalty_all": 10, "set_flag": "sprint_legacy"},
			],
		}
	if not hl_ev.is_empty():
		state.story_flags[hl_key] = true
		state.pending_era_event = hl_ev
		var hl_out: Dictionary = {
			"type": "highlight_decision",
			"room": "boss",
			"title": String(hl_ev["title"]),
			"text": String(hl_ev["desc"]),
		}
		var hl_art_key: String = String(hl_ev.get("art_key", ""))
		if not hl_art_key.is_empty():
			hl_out["art_key"] = hl_art_key
		events.append(hl_out)


static func protagonist_goal_info(state: GameState, data: DataLoader) -> Dictionary:
	# 5 位主角各自的专属创业目标（达成一次获声望+6、编年史纪念与终局 +2 附加荣誉分；中后期开局剧本按开局经济倍率校准金额门槛）
	var pid: String = state.protagonist_id
	var nw: int = state.net_worth(data) if data != null else state.cash
	var scen_m: float = 1.0
	if state != null and state.start_year > 1984:
		var sdef_g: Dictionary = TurnEngine.SCENARIO_DEFS.get(state.scenario_id, {}) as Dictionary
		scen_m = maxf(1.0, float(sdef_g.get("cash_mult", 1.0)) * 0.60)
	match pid:
		"comeback":
			var bar_c: int = int(round(500000.0 * scen_m / 100000.0)) * 100000
			var done_c: bool = state.debt == 0 and nw >= bar_c
			return {"id": "comeback_clear", "title": "雪耻清债·东山再起", "desc": "彻底还清全部债务且公司净资产突破 %s" % ThemeFactory.fmt_compact_money(bar_c), "done": state.protag_goal_done or done_c, "cond_met": done_c}
		"tsinghua":
			var done_t: bool = state.total_premium_products >= 2
			return {"id": "tsinghua_ace", "title": "学院派技术标杆", "desc": "累计打造 2 款 80 分以上的自研精品", "done": state.protag_goal_done or done_t, "cond_met": done_t}
		"researcher":
			var bar_r: int = int(round(80000.0 * maxf(1.0, scen_m * 0.50) / 10000.0)) * 10000
			var done_r: bool = state.total_patent_income >= bar_r or state.rd_tech_platforms.size() >= 2
			return {"id": "researcher_patent", "title": "院所成果产业化", "desc": "累计专利/授权收入达 %s，或建成 2 项核心技术底座" % ThemeFactory.fmt_compact_money(bar_r), "done": state.protag_goal_done or done_r, "cond_met": done_r}
		"heir":
			var owned_cnt: int = 0
			for s in state.owned_sites:
				if String((s as Dictionary).get("mode", "")) == "owned":
					owned_cnt += 1
			var done_h: bool = owned_cnt >= 2 or state.ma_deals_done >= 1
			return {"id": "heir_empire", "title": "中关村实业新地标", "desc": "拥有 2 处全产权地标，或完成 1 起战略并购", "done": state.protag_goal_done or done_h, "cond_met": done_h}
		_:
			var bar_s: int = int(round(5000000.0 * scen_m / 500000.0)) * 500000
			var done_s: bool = state.ipo_completed or state.total_revenue >= bar_s
			return {"id": "speculator_boom", "title": "商海弄潮·敲钟破局", "desc": "累计总营收突破 %s，或成功完成 IPO 上市" % ThemeFactory.fmt_compact_money(bar_s), "done": state.protag_goal_done or done_s, "cond_met": done_s}


static func check_protagonist_goal(state: GameState, data: DataLoader, events: Array) -> void:
	if state.protag_goal_done:
		return
	var gi: Dictionary = protagonist_goal_info(state, data)
	if bool(gi.get("cond_met", false)):
		state.protag_goal_done = true
		state.add_reputation(6)
		state.add_chronicle("主角夙愿", "达成【%s】专属创业目标：%s（声望 %s）！" % [String(gi["title"]), String(gi["desc"]), GameState.fmt_rep_delta(state.rep_last_delta)])
		events.append({
			"type": "protagonist_goal",
			"room": "boss",
			"title": "达成专属目标 · %s" % String(gi["title"]),
			"text": "完成【%s】专属人生目标（%s），行业声望 %s！" % [state.protagonist_title, String(gi["desc"]), GameState.fmt_rep_delta(state.rep_last_delta)],
		})


static func _scale_era_choice_amount(state: GameState, raw_amt: int) -> int:
	if raw_amt == 0 or state == null or state.year < 2005:
		return raw_amt
	var mult: float = clampf(EstateSim.era_economy_mult(state.year) / 15.0, 1.0, 4.5)
	if mult <= 1.05:
		return raw_amt
	var scaled: int = int(round(float(absi(raw_amt)) * mult / 10000.0)) * 10000
	return maxi(10000, scaled) * (1 if raw_amt > 0 else -1)


static func effective_era_choice_cash(state: GameState, ch: Dictionary) -> int:
	return _scale_era_choice_amount(state, int(ch.get("cash", 0)))


static func effective_era_choice_debt(state: GameState, ch: Dictionary) -> int:
	return maxi(0, _scale_era_choice_amount(state, int(ch.get("debt", 0))))


static func era_choice_affordability(state: GameState, choices: Array, choice_idx: int) -> Dictionary:
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"allowed": false, "emergency_debt": 0, "reason": "无效抉择项"}
	var ch: Dictionary = choices[choice_idx]
	if state.challenge_mode == "no_loan" and int(ch.get("debt", 0)) > 0:
		return {"allowed": false, "emergency_debt": 0, "reason": "【零借贷纯净挑战】已开启：禁止选择新增借贷方案！"}
	var c_delta: int = effective_era_choice_cash(state, ch)
	var extra_outlay: int = maxi(0, int(ch.get("fund", 0))) + maxi(0, int(ch.get("pivot_cost", 0))) + maxi(0, int(ch.get("late_cost", 0)))
	var need: int = maxi(0, -c_delta) + extra_outlay
	if need <= 0:
		return {"allowed": true, "emergency_debt": 0, "reason": ""}
	var min_need: int = need
	for other in choices:
		var od: Dictionary = other as Dictionary
		if state.challenge_mode == "no_loan" and int(od.get("debt", 0)) > 0:
			continue
		var oc: int = effective_era_choice_cash(state, od)
		var o_extra: int = maxi(0, int(od.get("fund", 0))) + maxi(0, int(od.get("pivot_cost", 0))) + maxi(0, int(od.get("late_cost", 0)))
		min_need = mini(min_need, maxi(0, -oc) + o_extra)
	if state.cash >= need:
		return {"allowed": true, "emergency_debt": 0, "reason": ""}
	if need > min_need:
		return {
			"allowed": false,
			"emergency_debt": 0,
			"reason": "现金不足（需 %s · 当前 %s），请改选低成本方案" % [ThemeFactory.fmt_compact_money(need), ThemeFactory.fmt_compact_money(state.cash)],
		}
	# 若所有选项均需支出且现金均不足：允许最低成本保底方案；零借贷模式不自动生成债务，其余模式缺口转为应急过桥贷（保护线高于破产线）
	if state.challenge_mode == "no_loan":
		return {"allowed": true, "emergency_debt": 0, "reason": ""}
	var floor_base: float = 25000.0 if state.hardcore_mode else 45000.0
	var safe_floor: int = -int(round(floor_base * EstateSim.era_ops_mult(state.year)))
	var max_cash_pay: int = maxi(0, state.cash - safe_floor)
	var bridge: int = maxi(0, need - max_cash_pay)
	return {"allowed": true, "emergency_debt": bridge, "reason": ""}


static func apply_era_choice(state: GameState, choice_idx: int, data: DataLoader = null) -> Dictionary:
	if state.pending_era_event.is_empty():
		return {"ok": false, "msg": "当前无待处理的时代事件。"}
	var choices: Array = state.pending_era_event.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "msg": "无效的抉择项。"}
	# 商业现场有独立的执行与失败重试语义，不走通用时代现金缩放与紧急过桥逻辑。
	if bool(state.pending_era_event.get("is_commercial", false)):
		return CommercialSim.apply_choice(state, choice_idx, data)
	var aff: Dictionary = era_choice_affordability(state, choices, choice_idx)
	if not bool(aff.get("allowed", false)):
		return {"ok": false, "msg": String(aff.get("reason", "当前现金不足，无法执行该高成本战略！"))}
	var ch: Dictionary = choices[choice_idx]
	var bridge_debt: int = int(aff.get("emergency_debt", 0))
	# 若依赖过桥债满足高成本抉择，必须在 apply_choice_action 扣款校验前先入账，失败则完整回滚
	if bridge_debt > 0:
		state.cash += bridge_debt
	var action_name: String = String(ch.get("action", ""))
	var action_res: Dictionary = {}
	if not action_name.is_empty():
		action_res = IndustrySim.apply_choice_action(state, EstateSim.resolve_data(data), ch)
		if not bool(action_res.get("ok", true)):
			if bridge_debt > 0:
				state.cash -= bridge_debt
			return action_res
	var title: String = String(state.pending_era_event.get("title", "时代事件"))
	var c_delta: int = effective_era_choice_cash(state, ch)
	var r_delta: int = int(ch.get("rep", 0))
	if bridge_debt > 0:
		state.cash += c_delta
		state.add_debt(bridge_debt, 0.008)
		state.record_ledger("financing_in", bridge_debt)
	else:
		state.cash += c_delta
	var add_ed: int = effective_era_choice_debt(state, ch)
	if add_ed > 0:
		var ed_rate: float = float(ch.get("debt_rate", 0.0045))
		state.add_debt(add_ed, ed_rate)
	var fin_part: int = mini(c_delta, add_ed) if (c_delta > 0 and add_ed > 0) else 0
	var non_op_part: int = c_delta - fin_part
	if fin_part > 0:
		state.record_ledger("financing_in", fin_part)
	if non_op_part != 0:
		state.record_ledger("non_operating", non_op_part)
	state.add_reputation(r_delta)
	var rd_p: float = float(ch.get("rd_perm", 0.0)) + float(ch.get("rd_boost", 0.0))
	if rd_p > 0.0:
		state.add_rd_bonus(rd_p)
	if float(ch.get("sales_perm", 0.0)) > 0.0:
		# 与读档端同一上限（GameState.SALES_BONUS_CAP），运行时与存读往返保持对称
		state.sales_bonus = minf(GameState.SALES_BONUS_CAP, state.sales_bonus + float(ch["sales_perm"]))
	if absf(float(ch.get("sales_temp", 0.0))) > 0.001:
		var st_v: float = float(ch["sales_temp"])
		if st_v > 0.0:
			state.temp_sales_boost = maxf(state.temp_sales_boost, st_v)
			state.temp_sales_months = maxi(state.temp_sales_months, 4)
		else:
			# 负向惩罚写入独立槽位并用 minf 合并（取最重的一个），
			# 不再与正向增益共用一格——否则下一次正向 maxf 合并会把惩罚直接抹掉。
			state.temp_sales_penalty = minf(state.temp_sales_penalty, st_v)
			state.temp_sales_penalty_months = 4
	if int(ch.get("loyalty_all", 0)) != 0:
		var dl: int = int(ch["loyalty_all"])
		for m in state.staff:
			m["loyalty"] = clampi(int(m.get("loyalty", 75)) + dl, 10, 100)
	if float(ch.get("rd_progress", 0.0)) > 0.0 and not state.active_projects.is_empty():
		var pr_e: Dictionary = OperationsSim.primary_project(state)
		if not pr_e.is_empty():
			pr_e["progress"] = minf(98.0, float(pr_e.get("progress", 0.0)) + float(ch["rd_progress"]))
	if int(ch.get("rival_rel", 0)) != 0:
		var d_rel: int = int(ch["rival_rel"])
		for rv_e in RivalAiSim.active_rivals(state):
			rv_e["relation"] = clampi(int(rv_e.get("relation", 0)) + d_rel, -100, 100)
	var set_f: String = String(ch.get("set_flag", ""))
	if not set_f.is_empty():
		state.story_flags[set_f] = true
		if set_f == "overseas_wh_shared":
			state.story_flags["overseas_wh_shared_until"] = state.turn_index + 12
	var set_doc: String = String(ch.get("doctrine", ""))
	if set_doc in ["industrial", "capital", "tech"]:
		state.doctrine = set_doc
	var was_highlight: bool = bool(state.pending_era_event.get("is_highlight", false))
	var ev_chain_tag_done: String = String(state.pending_era_event.get("chain_tag", ""))
	state.pending_era_event = {}
	var ch_short: String = String(ch.get("label", "")).split("（")[0].split("(")[0].strip_edges()
	var chron_cat: String = "高光拍板" if was_highlight else ("商战连续剧" if not ev_chain_tag_done.is_empty() else "时代抉择")
	state.add_chronicle(chron_cat, "面对【%s】，拍板执行「%s」" % [title, ch_short])
	state.record_decision("highlight" if was_highlight else "era_event", title, ch_short, {
		"summary": "拍板「%s」（声望 %s）" % [ch_short, GameState.fmt_rep_delta(state.rep_last_delta)],
		"tone": "good" if r_delta >= 0 else "warn",
	})
	var auto_restore_note: String = ""
	if was_highlight and state.auto_ops_mode > 0:
		var mode_names: Array = ["手动经营", "自动补货", "供销托管", "全权托管"]
		auto_restore_note = " 已自动保持【%s】运行。" % String(mode_names[clampi(state.auto_ops_mode, 0, 3)])
	var ret_msg: String = "【%s】战略决策已落地生效！%s" % [title, auto_restore_note]
	if bridge_debt > 0:
		ret_msg = "【%s】已启动应急过桥贷 %s 渡过资金缺口，决策落地生效！%s" % [title, ThemeFactory.fmt_compact_money(bridge_debt), auto_restore_note]
	elif not String(action_res.get("msg", "")).is_empty():
		ret_msg = "%s%s" % [String(action_res.get("msg", "")), auto_restore_note]
	var out_ret: Dictionary = {"ok": true, "msg": ret_msg}
	for ak in action_res.keys():
		var aks: String = String(ak)
		if aks != "ok" and aks != "msg":
			out_ret[aks] = action_res[ak]
	return out_ret


static func check_milestones(state: GameState, data: DataLoader, events: Array) -> void:
	var nw: int = state.net_worth(data)
	state.peak_net_worth = maxi(state.peak_net_worth, nw)

	var has_owned_tower: bool = false
	for s in state.owned_sites:
		if String(s.get("mode", "")) == "owned":
			has_owned_tower = true
			break
	var max_score: int = 0
	var has_patent_lic: bool = not state.active_patent_royalties.is_empty()
	var has_modern_flagship: bool = false
	for op in state.own_products:
		max_score = maxi(max_score, int(op.get("weighted_score", 0)))
		if int(op.get("patent_income_total", 0)) > 0 or not (op.get("patent_licensed_rivals", []) as Array).is_empty():
			has_patent_lic = true
		if int(op.get("category_id", 0)) in [18, 19, 20]:
			has_modern_flagship = true
	var has_partner: bool = false
	for st_p in state.staff:
		if int(st_p.get("affection", 40)) >= 80:
			has_partner = true
			break
	var cur_rank_ms: int = int(RivalAiSim.company_rankings(state, data).get("player_rank", 99))
	if cur_rank_ms == 1 and not state.achieved_milestones.has("ms_village_no1"):
		state.add_chronicle("问鼎中关村", "公司估值登顶中关村财富榜第 1 名，成就一代科技霸主！")

	var ms_scen_m: float = 1.0
	if state.start_year > 1984:
		var sdef_ms: Dictionary = TurnEngine.SCENARIO_DEFS.get(state.scenario_id, {}) as Dictionary
		ms_scen_m = maxf(1.0, float(sdef_ms.get("cash_mult", 1.0)) * 0.45)
	var bar_1m: int = int(round(1000000.0 * ms_scen_m / 100000.0)) * 100000
	var bar_10m: int = int(round(10000000.0 * minf(ms_scen_m, 6.0) / 1000000.0)) * 1000000
	var bar_100m: int = int(round(100000000.0 * minf(maxf(1.0, ms_scen_m * 0.25), 3.0) / 10000000.0)) * 10000000
	var bar_stk: int = int(round(100000.0 * minf(ms_scen_m, 8.0) / 10000.0)) * 10000
	var bar_oem: int = int(round(100000.0 * minf(ms_scen_m, 6.0) / 10000.0)) * 10000
	var conds: Dictionary = {
		"ms_first_team": state.staff.size() >= 2,
		"ms_first_product": state.self_developed_product_count() >= 1,
		"ms_million_club": nw >= bar_1m,
		"ms_own_tower": has_owned_tower,
		"ms_ace_product": max_score >= 85,
		"ms_stock_profit": state.stock_realized_profit >= bar_stk,
		"ms_spy_law": (state.spy_ops_done >= 1 or state.lawsuits_won >= 1),
		"ms_ipo": state.ipo_completed,
		"ms_ten_million": nw >= bar_10m,
		"ms_empire": (nw >= bar_100m or (state.has_completed_scenario() and state.start_year <= int(TurnEngine.SCENARIO_DEFS["1984"]["year"]) and TurnEngine.scenario_end_year(state) >= int(TurnEngine.SCENARIO_DEFS["1984"]["end_year"]))),
		"ms_oem_master": state.total_oem_profit >= bar_oem,
		"ms_patent_lord": has_patent_lic,
		"ms_ma_tycoon": state.ma_deals_done >= 1,
		"ms_founding_partner": has_partner,
		"ms_village_no1": cur_rank_ms == 1,
		"ms_modern_flagship": has_modern_flagship,
	}

	var ms_reward_mult: float = 1.0 if state.year < 2000 else clampf(EstateSim.era_ops_mult(state.year) / 2.8, 1.0, 5.5)
	for ms in data.milestones:
		var mid: String = String(ms.get("id", ""))
		if state.achieved_milestones.has(mid):
			continue
		if bool(conds.get(mid, false)):
			state.achieved_milestones[mid] = state.date_string()
			var raw_rc: int = int(ms.get("reward_cash", 0))
			var rc: int = raw_rc if ms_reward_mult <= 1.02 else (int(round(float(raw_rc) * ms_reward_mult / 5000.0)) * 5000)
			var rr: int = int(ms.get("reward_rep", 0))
			state.cash += rc
			state.record_ledger("non_operating", rc)
			state.add_reputation(rr)
			state.add_chronicle("里程碑", "达成创业里程碑【%s】（%s）" % [String(ms.get("title", "")), String(ms.get("desc", ""))])
			events.append({
				"type": "milestone_reached",
				"room": "boss",
				"title": "成就里程碑 · %s" % String(ms.get("title", "")),
				"amount": rc,
				"text": "达成【%s】！奖励资金 ¥%d、声望 %s！" % [String(ms.get("title", "")), rc, GameState.fmt_rep_delta(state.rep_last_delta)],
			})
	check_era_quests(state, data, events)


static func check_era_quests(state: GameState, data: DataLoader, events: Array) -> void:
	var v28_quests_active: bool = data != null and not data.era_quests.is_empty()
	for q in GuideSteps.era_quests(state, data):
		var qid: String = String(q.get("id", ""))
		if state.start_year > int(q.get("end_year", 2026)):
			continue
		if int(q.get("unlock_year", 1984)) > state.year or state.completed_era_quests.has(qid):
			continue
		if bool(q.get("done", false)):
			state.completed_era_quests[qid] = state.date_string()
			# V2.8 启用 QuestSim 四时代目标链时仅同步旧版完成键以兼容旧查询，声望、编年史与弹窗统一归口 QuestSim。
			if v28_quests_active:
				continue
			var rr: int = int(q.get("reward_rep", 2))
			state.add_reputation(rr)
			var honor: String = String(q.get("honor_title", ""))
			state.add_chronicle("时代主线", "完成【%s · %s】，获颁称号「%s」" % [String(q.get("era_label", "")), String(q.get("title", "")), honor])
			events.append({
				"type": "era_quest_done",
				"room": "boss",
				"title": "时代主线达成 · %s" % String(q.get("title", "")),
				"text": "完成【%s】主线目标！获颁称号「%s」、声望 %s！" % [String(q.get("era_label", "")), honor, GameState.fmt_rep_delta(state.rep_last_delta)],
			})


static func annual_award_thresholds(yr: int) -> Dictionary:
	return {
		"score_bar": clampi(75 + (yr - 1984) / 5, 75, 84),
		"min_emp": 3 if yr < 1995 else (5 if yr < 2008 else 8),
	}


static func evaluate_annual_awards(state: GameState, data: DataLoader, events: Array) -> void:
	# 每年 12 月举办“中关村年度科技峰会评奖”，赋予长线经营极强仪式感与荣誉目标
	if state.month != 12:
		return
	var yr: int = state.year
	for existing in state.annual_awards:
		if int(existing.get("year", 0)) == yr:
			return

	var won_titles: Array = []
	var bonus_cash: int = 0
	var bonus_rep: int = 0
	var era_m: float = EstateSim.era_ops_mult(yr)
	var thr: Dictionary = annual_award_thresholds(yr)
	var score_bar: int = int(thr["score_bar"])

	# 1. 年度最佳自研科技奖（评分门槛与奖金随年代动态提升）
	var best_own: Dictionary = {}
	for op in state.own_products:
		if bool(op.get("obsolete", false)) or bool(op.get("acquired_from_rival", false)):
			continue
		if int(op.get("weighted_score", 0)) >= score_bar and int(op.get("weighted_score", 0)) > int(best_own.get("weighted_score", 0)):
			best_own = op
	if not best_own.is_empty():
		won_titles.append("年度最佳自研科技奖（%s）" % String(best_own["name"]))
		bonus_cash += int(round(30000.0 * era_m / 1000.0)) * 1000
		bonus_rep += 4

	# 2. 中关村最佳雇主奖
	var min_emp: int = int(thr["min_emp"])
	if state.staff.size() >= min_emp:
		var loy_sum: int = 0
		for m in state.staff:
			loy_sum += int(m.get("loyalty", 75))
		if float(loy_sum) / float(state.staff.size()) >= 80.0:
			won_titles.append("中关村最佳雇主奖")
			bonus_rep += 2
			for m2 in state.staff:
				m2["loyalty"] = mini(100, int(m2.get("loyalty", 75)) + 5)
				m2["affection"] = mini(100, int(m2.get("affection", 40)) + 6)

	# 3. 中关村商业领航者奖（跻身全村前三或已完成 IPO）
	var rk: Dictionary = RivalAiSim.company_rankings(state, data)
	var my_rank: int = int(rk.get("player_rank", 31))
	if my_rank <= 3 or state.ipo_completed:
		won_titles.append("中关村商业领航者（全村第 %d 名）" % my_rank)
		bonus_cash += int(round(25000.0 * era_m / 1000.0)) * 1000
		bonus_rep += 4
	elif state.total_revenue >= int(round(250000.0 * era_m)) and won_titles.is_empty():
		won_titles.append("中关村年度新锐成长奖")
		bonus_cash += int(round(15000.0 * era_m / 1000.0)) * 1000
		bonus_rep += 2

	if won_titles.is_empty():
		return

	state.cash += bonus_cash
	# 年度峰会奖金属偶发非经营流入（刻意不进 other_operating_rev，避免抬高股价估值）
	state.record_ledger("non_operating", bonus_cash)
	state.add_reputation(bonus_rep)
	var rec: Dictionary = {
		"year": yr,
		"awards": won_titles,
		"rank": my_rank,
		"bonus_cash": bonus_cash,
	}
	state.annual_awards.insert(0, rec)
	if state.annual_awards.size() > 20:
		state.annual_awards.resize(20)
	state.add_chronicle("峰会荣誉", "%d 年度中关村科技峰会荣膺【%s】（全村第 %d 名）" % [yr, "、".join(won_titles), my_rank])

	events.append({
		"type": "annual_award",
		"room": "boss",
		"award_year": yr,
		"title": "%d 年度中关村峰会大奖" % yr,
		"amount": bonus_cash,
		"text": "荣膺【%s】！峰会颁发奖金 ¥%d、声望 %s（当前全村排名第 %d 名）！" % ["、".join(won_titles), bonus_cash, GameState.fmt_rep_delta(state.rep_last_delta), my_rank],
	})


static func listing_board_label(year: int, month: int = 1) -> String:
	# v3.7 P0 史实板块名年代函数：消除 1992 起硬编码「科创板」穿帮
	if year < 2004 or (year == 2004 and month < 5):
		return "沪深主板"
	if year < 2009 or (year == 2009 and month < 10):
		return "中小企业板"
	if year < 2019 or (year == 2019 and month < 7):
		return "创业板"
	return "科创板"


static func milestone_score(done_count: int) -> int:
	# 前 8 项每项 2 分（16 分），第 9–16 项高难目标均分剩余 10 分（满 16 项封顶 26 分），消除第 9 项后零边际加分
	var n: int = clampi(done_count, 0, 16)
	if n <= 8:
		return n * 2
	return mini(26, 16 + int(round(float(n - 8) * 10.0 / 8.0)))


# 终局评级阈值。满分 110（净资产绝对+排名 34 + 里程碑 26 + 自研 18 + IPO/自持 8 + 声望 8 + 实业根基 9 + 生态 7）。
# 标定依据（tests/grade_distribution_probe.gd 20 局 43 年长跑实测，2026-12-29 重取）：
#   · casual（代理+适度自研+基础扩张）：72–75 分 → 稳落 A（海淀科技领军巨头）
#   · basic（主业代理+自研+IPO，不升设施不并购）：79–85 分 → 稳落 S（中关村产业领袖）
#   · partial（主业 + 设施满级 + 2 栋自有地标，不并购）：88–93 分 → 稳落 SS（中关村传奇教父）
#   · full（主业 + 设施 + 理性并购 3 家 + 出海）：96–99 分 → 稳落 SSS（中国科技时代缔造者），距 110 满分保留 11 分大师冲榜空间
#   · 相邻档最小间距：casual↔basic = 4 分、basic↔partial = 3 分、partial↔full = 3 分（均 >=3）；2010→2026 爬坡均值 +11.63 分（>=+5）
# 2026-12-29 变更：新增「实业根基」分项（自有产权与设施），原先这两项只算 3 分设施且买楼花掉的钱压低净资产分，
#   导致 basic 与 partial 同为 82 分、档位轴失效。加入分项后先按实测分布重标定阈值，再跑探针验证。
# 改阈值前必须先跑 grade_distribution_probe.gd 重取分布，不要凭感觉调。
const GRADE_SSS: int = 94
const GRADE_SS: int = 86
const GRADE_S: int = 76
const GRADE_A: int = 61
const GRADE_B: int = 42
const SSS_PILLARS_NEED: int = 2

# 终局综合得分上限（净资产 34 + 里程碑 26 + 自研 18 + IPO 8 + 声望 8 + 生态 10）。
# UI 展示「得分 / SCORE_MAX」必须读这个常量，不要硬编码 100。
# 七维上限：净资产 34 + 里程碑 26 + 自研 18 + IPO 8 + 声望 8 + 实业根基 9 + 生态 7 = 110。
const SCORE_MAX: int = 110

# 破产局的得分折算系数。破产只代表现金断裂，地产、库存、股票与已完成的里程碑
# 都真实存在，所以 score 不清零；但这些资产要打折变现、经营也已中断，
# 不折算会出现「97 分 + 评级 D」这种自相矛盾的展示（实测 full bot 跑出 97 分）。
# 0.5 让破产局分数落在 D 评级应有的量级，同时保留破产局之间的相对次序。
const BANKRUPT_SCORE_RATIO: float = 0.5


static func net_worth_absolute_score(nw: int, end_year: int = 2026) -> int:
	# 拉长高净资产对数爬坡：1万→2、10万→5、100万→8、1000万→11、1亿→14、2.5亿→16、8亿→17、10亿→18、25亿→19、50亿→20
	# 早收官短剧本（如 1995—2010）按收官年代与 2026 终局购买力比值等比折算等效净资产
	if nw <= 0:
		return 0
	var era_eq_mult: float = 1.0 if end_year >= 2026 else clampf(82.0 / maxf(1.0, EstateSim.era_economy_mult(end_year)), 1.0, 4.0)
	var eff_nw: float = float(nw) * era_eq_mult
	var log_nw: float = log(maxf(10000.0, eff_nw)) / log(10.0)
	return clampi(int(round((log_nw - 3.5) * 3.2)), 1, 20)


static func rank_score(player_rank: int, rank_total: int) -> int:
	# v3.7 A3 平滑头部阶梯：消除第 1→第 2 掉 2 分抽签感，同时保持高分段清晰梯度
	var n: int = maxi(2, rank_total)
	var r: int = clampi(player_rank, 1, n)
	if r == 1:
		return 14
	if r == n:
		return 1
	if r == 2:
		return 13
	if r == 3:
		return 12
	if r == 4:
		return 11
	if r == 5:
		return 10
	if r <= 7:
		return 9
	if r <= 10:
		return 8
	if r <= 15:
		return 7
	if r <= 20:
		return 6
	if r <= 30:
		return 5
	if r <= 45:
		return 4
	if r <= 60:
		return 3
	return 2


static func own_rd_score(total_own_hist: int, total_premium: int, scenario_months: int = 516) -> int:
	# v3.7 A4 自研分重配：降低精品抽卡方差，奖励持续立项且刷低质款最多 9 分；短剧本按局时长等效折算研发产出密度
	var dur_mult: float = 1.0 if scenario_months >= 516 else clampf(sqrt(516.0 / float(maxi(120, scenario_months))), 1.0, 1.65)
	var h: float = minf(20.0, float(maxi(0, total_own_hist)) * dur_mult)
	var p: float = minf(18.0, float(maxi(0, total_premium)) * dur_mult)
	return mini(18, int(floor(h * 0.45 + p * 0.50)))


static func grade_rank_index(grade: String) -> int:
	match grade:
		"D":
			return 0
		"C":
			return 1
		"B":
			return 2
		"A":
			return 3
		"S":
			return 4
		"SS":
			return 5
		"SSS":
			return 6
		_:
			return 0


static func check_grade_promotion(state: GameState, data: DataLoader, events: Array) -> void:
	if state == null or state.bankrupt or state.turn_index < 1:
		return
	var ev_score: Dictionary = evaluate_final_score(state, data)
	state.ach_cache_score = int(ev_score.get("score", 0))
	state.ach_cache_grade = String(ev_score.get("grade", "C"))
	state.ach_cache_pillars = int(ev_score.get("sss_pillars_met", 0))
	var g: String = String(ev_score.get("grade", "C"))
	var cur_idx: int = grade_rank_index(g)
	if state.highest_grade_rank < 0:
		# 旧存档首次加载：按当前局评估评级静默初始化，不误发历史晋升提示
		state.highest_grade_rank = cur_idx
		return
	if cur_idx > state.highest_grade_rank and cur_idx >= 3:
		state.highest_grade_rank = cur_idx
		var title: String = String(ev_score.get("rank_title", ""))
		var sc: int = int(ev_score.get("score", 0))
		state.add_chronicle("评级晋升", "综合实力首次跨入【%s级 · %s】（%d/%d分）！" % [g, title, sc, SCORE_MAX])
		events.append({
			"type": "grade_promoted",
			"room": "boss",
			"grade": g,
			"rank_title": title,
			"score": sc,
			"score_max": SCORE_MAX,
			"title": "企业评级晋升 · %s级" % g,
			"text": "综合实力跨入【%s级 · %s】（%d/%d分）！" % [g, title, sc, SCORE_MAX],
		})


# 将净资产项中的 10 分留给资产持续创造现金的能力，保留历史里程碑和精品荣誉。
# 按真实月账滚动统计，不将物业重估、融资、变卖、一次性奖励算作主营回款。
static func recent_operations(history: Array, worth: int) -> Dictionary:
	var pending := {"ready": false, "sustained": true, "deduction": 0, "note": ""}
	if history.size() < 36:
		return pending
	var total := 0
	var current := 0
	var receipts := 0
	var recent_sales := 0
	var active_months := 0
	for offset in range(1, 37):
		var row: Dictionary = history[-offset]
		if not row.has("sales_revenue") or not row.has("inventory_purchase"):
			return pending
		var income := int(row.sales_revenue) + int(row.get("other_operating_rev", 0))
		var net := income - int(row.inventory_purchase) - int(row.get("fixed_cost", 0)) - int(row.get("operating_expense", 0))
		total += net
		if income > 0:
			active_months += 1
		if offset <= 12:
			current += net
			receipts += income
			recent_sales += int(row.get("recent_product_sales", 0))
	var fresh := receipts > 0 and recent_sales * 5 >= receipts
	# 成熟产品、渠道和租赁型公司也可通过经营现金回报率达标（v3.7 对齐真实成本后 2.5% 经营现金回报线）。
	var productive := current > 0 and (fresh or current * 40 >= worth)
	var track := total > 0 and active_months >= 24
	var deduction := (0 if track else 4) + (0 if current > 0 else 3) + (0 if productive else 3)
	var note := "近三年经营净现金 %s · 近一年 %s" % [ThemeFactory.fmt_compact_money(total), ThemeFactory.fmt_compact_money(current)]
	if not track:
		note += " · 三年需有至少24个月收入且累计净流入"
	if current <= 0:
		note += " · 近一年经营需净流入"
	elif not productive:
		note += " · 近一年新品占营收需达20%或经营现金回报达2.5%"
	return {"ready": true, "sustained": deduction == 0, "deduction": deduction, "note": note,
		"cash_36": total, "cash_12": current, "recent_sales": recent_sales, "active_months": active_months}


static func evaluate_final_score(state: GameState, data: DataLoader) -> Dictionary:
	var nw: int = state.net_worth(data)
	var score: int = 0
	# 平衡多维度权重：净资产(20+14) + 里程碑(26) + 自研实业(18) + IPO(8) + 声望(8) + 生态(10)
	var scen_end_y: int = TurnEngine.scenario_end_year(state)
	var scen_months: int = maxi(120, (scen_end_y - state.start_year + 1) * 12)
	var nw_absolute: int = net_worth_absolute_score(nw, scen_end_y)
	var rank_info: Dictionary = RivalAiSim.company_rankings(state, data)
	var rank_n: int = maxi(2, int(rank_info.get("total", 2)))
	var player_rank: int = clampi(int(rank_info.get("player_rank", rank_n)), 1, rank_n)
	var nw_rank: int = rank_score(player_rank, rank_n)
	var operations := recent_operations(state.history, nw)
	var nw_pts := nw_rank + maxi(0, nw_absolute - int(operations.deduction))
	score += nw_pts
	var ms_pts: int = milestone_score(state.achieved_milestones.size())
	score += ms_pts
	var total_own_hist: int = state.self_developed_product_count()
	var own_score: int = own_rd_score(total_own_hist, state.total_premium_products, scen_months)
	score += own_score
	var ab_eval: Dictionary = state.asset_breakdown(data)
	var founder_eq_pct: float = float(ab_eval.get("founder_equity_pct", 1.0)) * 100.0
	var owned_towers: int = 0
	for s_e in state.owned_sites:
		if String((s_e as Dictionary).get("mode", "")) == "owned":
			owned_towers += 1
	var econ_m_eval: float = EstateSim.era_economy_mult(state.year)
	var ind_self_hold_bar: int = int(200000000.0 * econ_m_eval / 82.0)
	var ind_self_hold_ok: bool = (not state.ipo_completed) and state.doctrine == "industrial" and founder_eq_pct >= 99.5 and owned_towers >= 1 and nw >= ind_self_hold_bar
	var ipo_pts: int = 8 if (state.ipo_completed or ind_self_hold_ok) else 0
	score += ipo_pts
	# 声望 85 以上存在月度软上限衰减，89+ 即视为行业口碑满分（8/8），避免 93/94 边界抖动。
	var rep_pts: int = mini(8, int(round(float(state.reputation) * 0.085)))
	score += rep_pts
	var fac_sum: int = EstateSim.facility_level(state, "lab") + EstateSim.facility_level(state, "sales") + EstateSim.facility_level(state, "mgmt")
	var award_pts: int = mini(1, state.annual_awards.size() / 4)
	var protag_bonus_pts: int = 2 if state.protag_goal_done else 0
	var challenge_bonus_pts: int = 2 if not state.challenge_mode.is_empty() else 0
	var std_eco_pts: int = state.standards_held.size() * 2 + state.cliff_success_count
	var ma_eco_pts: int = mini(3, state.ma_deals_done)
	var late_eco_pts: int = mini(3, state.ecosystem_level) + mini(3, state.overseas_markets.size())
	var wonder_pts: int = mini(6, state.wonders_built.size() * 2)
	# 实业根基分项：自有产权大厦与三部门设施升级。此前这两项只在生态维度里算 3 分设施，
	# 且买楼花掉的钱会拉低净资产分，导致「重资产实业路线」反而低于「轻资产路线」——
	# 中档与高档经营者的分数段因此重叠（basic 与 partial 同为 82），档位轴失效。
	# 这里给自有产权与设施独立计分位：厂房是实业根基，与并购/出海这类生态动作分属两条线。
	# 每栋自有大厦 3 分：资产越重实业根基越厚，也补上「买楼把钱花在存货上」的净值损失。
	var hold_pts: int = mini(9, owned_towers * 3 + fac_sum / 4)
	var eco_pts: int = mini(7, ma_eco_pts + award_pts + (1 if state.total_oem_profit >= 100000 else 0) + protag_bonus_pts + challenge_bonus_pts + std_eco_pts + late_eco_pts + wonder_pts)
	score += hold_pts + eco_pts
	# 破产局的分数按 BANKRUPT_SCORE_RATIO 折算：分项都真实发生过，但经营中断、
	# 资产需打折变现，不折算会出现「97 分 + 评级 D」的自相矛盾展示。
	var raw_score: int = score
	if state.bankrupt:
		score = int(floor(float(score) * BANKRUPT_SCORE_RATIO))

	# SSS 帝国双柱硬门槛：即使总分 >= GRADE_SSS，也须满足 4 项帝国支柱中至少 2 项，否则封顶 SS
	var sss_pillar_rank: bool = player_rank == 1
	var sss_pillar_std: bool = state.standards_held.size() >= 1
	var sss_pillar_late: bool = state.ecosystem_level >= 2 or state.overseas_markets.size() >= 1 or not state.wonders_built.is_empty()
	var sss_pillar_cap: bool = state.ma_deals_done >= 2 or ind_self_hold_ok
	var sss_pillars: Array = [
		{"id": "rank_no1", "title": "行业估值登顶第 1 名", "done": sss_pillar_rank},
		{"id": "standard_leader", "title": "主导至少 1 项行业标准", "done": sss_pillar_std},
		{"id": "late_expansion", "title": "建成后期平台生态(Lv2+)、全球出海或战略奇观", "done": sss_pillar_late},
		{"id": "capital_or_ind", "title": "资本并购整合(≥2家)或独立自持巨头", "done": sss_pillar_cap},
	]
	var sss_pillars_met: int = (1 if sss_pillar_rank else 0) + (1 if sss_pillar_std else 0) + (1 if sss_pillar_late else 0) + (1 if sss_pillar_cap else 0)
	var sss_pillar_capped: bool = (not state.bankrupt) and score >= GRADE_SSS and sss_pillars_met < SSS_PILLARS_NEED
	var sss_diagnosis: String = ""
	if sss_pillar_capped:
		var miss_titles: PackedStringArray = PackedStringArray()
		for p_v in sss_pillars:
			var p_d: Dictionary = p_v as Dictionary
			if not bool(p_d["done"]):
				miss_titles.append(String(p_d["title"]))
		sss_diagnosis = "评分已达 SSS 线（%d/%d），但帝国支柱仅满足 %d/%d 项（需补齐：%s），评级封顶 SS。" % [
			score, GRADE_SSS, sss_pillars_met, SSS_PILLARS_NEED, " / ".join(miss_titles)
		]

	var operations_capped := not state.bankrupt and score >= GRADE_SSS and not bool(operations.sustained)
	if operations_capped:
		sss_diagnosis += "持续经营尚未达标，最高 SS。" + String(operations.note)

	var grade: String = "C"
	var rank_title: String = "中关村拓荒行者"
	var comment: String = "你亲历了中关村电子一条街的风云变幻，留下了宝贵的创业足迹。"
	var next_grade: String = "B"
	var next_grade_threshold: int = GRADE_B
	if state.bankrupt:
		grade = "D"
		rank_title = "折戟商海的追梦人"
		comment = "资金链的残酷考验让你遗憾止步，但中关村永远欢迎东山再起的创业者。"
		next_grade = ""
		next_grade_threshold = 0
	elif score >= GRADE_SSS and not sss_pillar_capped and not operations_capped:
		grade = "SSS"
		rank_title = "中国科技时代缔造者"
		comment = "从 1984 年中关村一间写字楼起步，你横跨 PC、互联网、移动互联与 AI 算力四代浪潮，铸就了载入史册的科技帝国！"
		next_grade = ""
		next_grade_threshold = 0
	elif score >= GRADE_SS:
		grade = "SS"
		rank_title = "中关村传奇教父"
		comment = sss_diagnosis if not sss_diagnosis.is_empty() else "实业自研与资本运作双轮驱动，敲钟上市并打造多款现象级产品，你的名字已镌刻在中关村名人堂！"
		next_grade = "SSS"
		next_grade_threshold = GRADE_SSS
	elif score >= GRADE_S:
		grade = "S"
		rank_title = "海淀科技领军巨头"
		comment = "稳扎稳打跨越时代周期，拥有强大的研发团队与地标资产，是一方科技霸主。"
		next_grade = "SS"
		next_grade_threshold = GRADE_SS
	elif score >= GRADE_A:
		grade = "A"
		rank_title = "中关村实力实业家"
		comment = "经营稳健、盈利丰厚，在中关村激烈商战中站稳了脚跟。"
		next_grade = "S"
		next_grade_threshold = GRADE_S
	elif score >= GRADE_B:
		grade = "B"
		rank_title = "中关村成长创业者"
		comment = "已经建立起健康的业务与团队，再多布局自研与资本市场即可实现跨越！"
		next_grade = "A"
		next_grade_threshold = GRADE_A
	var points_to_next_grade: int = maxi(0, next_grade_threshold - score) if not next_grade.is_empty() else 0

	# 动态计算商业流派称号与专属终局评语，赋予多周目差异化叙事成就感
	var patent_total: int = state.total_patent_income
	var pat_active_sum: int = 0
	var high_q_cnt: int = 0
	for op_e in state.own_products:
		pat_active_sum += int(op_e.get("patent_income_total", 0))
		if int(op_e.get("weighted_score", 0)) >= 82:
			high_q_cnt += 1
	patent_total = maxi(patent_total, pat_active_sum)
	var patent_bar: int = int(round(5000000.0 * EstateSim.era_ops_mult(state.year) / 16.0))
	var tech_qualifies: bool = state.standards_held.size() >= 1 or state.total_premium_products >= 8 or high_q_cnt >= 6 or patent_total >= patent_bar
	var archetype_tag: String = "稳健开拓派"
	var epilogue: String = ""
	if state.bankrupt:
		archetype_tag = "商海折戟者"
		epilogue = "中关村不以一次成败论英雄，复盘现金流与节奏即可再战 1984。"
	elif state.ipo_completed and state.standards_held.size() >= 1 and state.ma_deals_done >= 2 and owned_towers >= 3:
		archetype_tag = "全能科技帝国"
		epilogue = "自研产品、行业标准、地标产权、资本上市与并购整合全面开花，走出一条完整的中关村商业历程。"
	elif state.doctrine == "industrial":
		if ind_self_hold_ok:
			archetype_tag = "独立自持实业巨头"
			epilogue = "坚持不上市、不稀释创始人股权，凭自有实业产能与渠道筑起 %s 净资产的独立产业格局。" % ThemeFactory.fmt_compact_money(nw)
		elif owned_towers >= 3:
			archetype_tag = "海淀地产霸主"
			epilogue = "坐拥 %d 座中关村自有产权大厦与自建地标，见证海淀地价周期跃升，实业根基稳固。" % owned_towers
		elif state.total_oem_profit >= 200000 and EstateSim.total_factory_capacity(state) > 0:
			archetype_tag = "中国制造实业家"
			epilogue = "深耕自有硬件产线与 OEM 制造基地（代工创利 %s），铸就扎实硬科技产业链护城河。" % ThemeFactory.fmt_compact_money(state.total_oem_profit)
		else:
			archetype_tag = "中关村实业实干家"
			epilogue = "坚守实业自持与稳健渠道经营，在时代浪潮中走出一条脚踏实地的实体商业之路。"
	elif state.doctrine == "capital":
		if state.ma_deals_done >= 2:
			archetype_tag = "产业并购巨擘"
			epilogue = "累计完成 %d 场战略并购，完成资本与实业的纵深整合。" % state.ma_deals_done
		elif state.stock_realized_profit >= 3000000:
			archetype_tag = "科创股海奇才"
			epilogue = "在科创股市累计落袋 %s，精准踩中中国科技股时代周期，以资本反哺实业扩张。" % ThemeFactory.fmt_compact_money(state.stock_realized_profit)
		elif state.ipo_completed:
			archetype_tag = "资本运作领袖"
			epilogue = "借助股份制改制与%s上市撬动杠杆与估值红利，在中关村资本舞台纵横捭阖。" % listing_board_label(state.ipo_year if state.ipo_year > 0 else state.year, 1)
		else:
			archetype_tag = "中关村资本新锐"
			epilogue = "以资本视角审视产业周期，善用信贷、股权与投资工具开拓企业边界。"
	elif state.doctrine == "tech":
		if tech_qualifies:
			archetype_tag = "硬核自研宗师"
			epilogue = "坚持自主知识产权立身，累计发布 %d 款自研力作（持标 %d 项、专利创收 %s），以硬技术赢得行业尊重。" % [total_own_hist, state.standards_held.size(), ThemeFactory.fmt_compact_money(patent_total)]
		else:
			archetype_tag = "自主研发先行者"
			epilogue = "以技术标准与核心研发为旗帜，在一次次技术断崖与迭代浪潮中打磨自主产品力。"
	elif state.ma_deals_done >= 2:
		archetype_tag = "产业并购巨擘"
		epilogue = "累计完成 %d 场战略并购，完成资本与实业的纵深整合。" % state.ma_deals_done
	elif state.stock_realized_profit >= 3000000:
		archetype_tag = "科创股海奇才"
		epilogue = "在科创股市累计落袋 %s，精准踩中中国科技股时代周期，以资本反哺实业扩张。" % ThemeFactory.fmt_compact_money(state.stock_realized_profit)
	elif tech_qualifies:
		archetype_tag = "硬核自研宗师"
		epilogue = "坚持自主知识产权立身，累计发布 %d 款自研力作（专利授权创收 %s），以硬技术赢得行业尊重。" % [total_own_hist, ThemeFactory.fmt_compact_money(patent_total)]
	elif owned_towers >= 3:
		archetype_tag = "海淀地产霸主"
		epilogue = "坐拥 %d 座中关村自有产权大厦与自建地标，见证海淀地价周期跃升，实业根基稳固。" % owned_towers
	elif state.total_oem_profit >= 200000 and EstateSim.total_factory_capacity(state) > 0:
		archetype_tag = "中国制造实业家"
		epilogue = "深耕自有硬件产线与 OEM 制造基地（代工创利 %s），铸就扎实硬科技产业链护城河。" % ThemeFactory.fmt_compact_money(state.total_oem_profit)
	else:
		archetype_tag = "中关村渠道能手"
		epilogue = "依托敏锐的市场嗅觉与高效卖场周转，在时代浪潮中走出一条务实稳健的商业之路。"

	if not state.bankrupt:
		var origin_tail: String = ""
		match state.protagonist_id:
			"heir":
				origin_tail = "昔日归国投资人已将海外视野化作扎根海淀的实业根基。"
			"speculator":
				origin_tail = "当年南下搏击风口的实业家，最终在中关村完成了从商贸到硬科技的蜕变。"
			"tsinghua":
				origin_tail = "辞别部委机关投身中关村的技术才女，用一行行自主代码写就了中国软件的底色。"
			"researcher":
				origin_tail = "当年辞职下海的院所骨干，以独立专利与硬核研发证明了技术人的远见。"
			"comeback":
				origin_tail = "背负十万旧债背水一战的老商海，终以信用与韧性在中关村完成了东山再起。"
		if not origin_tail.is_empty():
			epilogue += "\n" + origin_tail
	var ex_info: Dictionary = EndgameChronicle.evaluate_ex_tag(state, grade, archetype_tag)
	var v37_closers: String = EndgameChronicle.build_chronicle_closers(state, grade)
	if not v37_closers.is_empty():
		epilogue += v37_closers

	return {
		"score": score,
		"raw_score": raw_score,
		"score_max": SCORE_MAX,
		"grade": grade,
		"next_grade": next_grade,
		"next_grade_threshold": next_grade_threshold,
		"points_to_next_grade": points_to_next_grade,
		"recent_operations": operations,
		"operations_capped": operations_capped,
		"sss_pillars": sss_pillars,
		"sss_pillars_met": sss_pillars_met,
		"sss_pillars_need": SSS_PILLARS_NEED,
		"sss_pillar_capped": sss_pillar_capped,
		"sss_diagnosis": sss_diagnosis,
		"rank_title": rank_title,
		"archetype_tag": archetype_tag,
		"archetype_ex_tag": String(ex_info.get("archetype_ex_tag", "")),
		"archetype_ex_line": String(ex_info.get("archetype_ex_line", "")),
		"headline_promote": bool(ex_info.get("headline_promote", false)),
		"epilogue": epilogue,
		"comment": comment,
		"net_worth": nw,
		"company_value": int(rank_info.get("player_value", nw)),
		"peak_net_worth": maxi(nw, state.peak_net_worth),
		"total_revenue": state.total_revenue,
		"own_products": total_own_hist,
		"premium_products": state.total_premium_products,
		"nw_absolute": nw_absolute,
		"nw_rank": nw_rank,
		"own_score": own_score,
		"ipo_score": ipo_pts,
		"eco_score": eco_pts,
		"ind_self_hold": ind_self_hold_ok,
		"doctrine": state.doctrine,
		"owned_towers": owned_towers,
		"ma_deals": state.ma_deals_done,
		"patent_income": patent_total,
		"stock_profit": state.stock_realized_profit,
		"milestones_done": state.achieved_milestones.size(),
		"milestones_total": data.milestones.size(),
		"ipo": state.ipo_completed,
		"ipo_year": state.ipo_year if state.ipo_year > 0 else (state.year if state.ipo_completed else 0),
		"years_played": maxi(1, state.year - state.start_year + (1 if state.month >= 12 else 0)),
		"breakdown": [
			{
				"id": "net_worth",
				"title": "净资产、排名与持续经营" if operations.ready else "净资产绝对值+排名",
				"subtitle": "净资产 %s · 估值排名 %d/%d" % [ThemeFactory.fmt_compact_money(nw), player_rank, rank_n] + (" · 经营扣%d分" % int(operations.deduction) if operations.deduction else ""),
				"score": nw_pts,
				"max": 34,
			},
			{
				"id": "milestones",
				"title": "时代里程碑",
				"subtitle": "已达成 %d / %d 项时代印记" % [state.achieved_milestones.size(), data.milestones.size()],
				"score": ms_pts,
				"max": 26,
			},
			{
				"id": "own_rd",
				"title": "自研实业与精品",
				"subtitle": "累计自研 %d 款 · 精品 %d 款" % [total_own_hist, state.total_premium_products],
				"score": own_score,
				"max": 18,
			},
			{
				"id": "ipo",
				"title": "独立自持 / IPO" if ind_self_hold_ok else "敲钟上市IPO",
				"subtitle": ("已成功敲钟上市 (%d年)" % (state.ipo_year if state.ipo_year > 0 else state.year)) if state.ipo_completed else ("独立自持实业巨头 · 全资未上市替代满分" if ind_self_hold_ok else "尚未完成主板敲钟上市"),
				"score": ipo_pts,
				"max": 8,
			},
			{
				"id": "reputation",
				"title": "企业声望",
				"subtitle": "当前行业声望 %d / 100" % state.reputation,
				"score": rep_pts,
				"max": 8,
			},
			{
				"id": "estate_hold",
				"title": "实业根基与自有产权",
				"subtitle": "自有大厦 %d 座 · 三部门设施 %d 级" % [owned_towers, fac_sum],
				"score": hold_pts,
				"max": 9,
			},
			{
				"id": "ecosystem",
				"title": "并购与制造生态",
				"subtitle": "并购 %d 家 · 峰会大奖 %d%s%s%s%s%s%s" % [
					state.ma_deals_done,
					state.annual_awards.size(),
					" · 生态Lv%d" % state.ecosystem_level if state.ecosystem_level > 0 else "",
					" · 出海%d区" % state.overseas_markets.size() if not state.overseas_markets.is_empty() else "",
					" · 标%d/崖%d" % [state.standards_held.size(), state.cliff_success_count] if (state.standards_held.size() > 0 or state.cliff_success_count > 0) else "",
					" · 奇观+%d" % wonder_pts if wonder_pts > 0 else "",
					" · 夙愿+2" if state.protag_goal_done else "",
					" · 挑战+%d" % challenge_bonus_pts if challenge_bonus_pts > 0 else "",
				],
				"score": eco_pts,
				"max": 7,
			},
		],
	}
