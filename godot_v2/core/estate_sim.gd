class_name EstateSim
extends RefCounted

static var _landmark_data_cache: DataLoader = null

const ROLE_LABELS: Dictionary = {
	"hq": "公司总部",
	"store": "专卖卖场",
	"lab": "研发中心",
	"factory": "生产工厂",
	"land": "储备空地",
}


const MACRO_YEARS: Array = [1984, 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2026]
# 综合经济体量基准（补贴/信贷上限/友商成长/股市持仓上限）：1984(1.0x) -> 2000(11.0x) -> 2026(82.0x)
const CURVE_ECONOMY: Array = [1.0, 2.3, 5.5, 11.0, 20.0, 35.0, 52.0, 68.0, 82.0]
# 中关村 IT 薪酬指数（1984 普通 ¥350 / 名将 ¥800 -> 2000 ¥3,700 / ¥8,500 -> 2026 ¥2.4万 / ¥6万）
const CURVE_WAGE: Array = [1.0, 2.2, 5.5, 10.5, 17.0, 28.0, 44.0, 58.0, 68.0]
# 商业物价与服务 CPI 指数（广宣/法务/公关/培训/团建/设施设备）：1984(1.0x) -> 2000(4.0x) -> 2026(16.0x)
const CURVE_OPS_CPI: Array = [1.0, 1.8, 3.2, 4.0, 5.2, 7.5, 10.5, 13.5, 16.0]
# 中关村核心地价指数（收敛至 48 倍对齐物业曲线，防前期加杠杆囤地套利同时保持 2026 地价占主）
const CURVE_LAND: Array = [1.0, 2.0, 4.4, 8.2, 14.5, 25.0, 36.0, 43.0, 48.0]
# 建安工程与装修改制造价指数（钢混/幕墙/电梯/机电/建筑人工，明显慢于核心地价涨幅）
const CURVE_CONSTRUCTION: Array = [1.0, 1.9, 3.5, 5.2, 7.5, 11.0, 14.5, 17.0, 18.5]
# 现成写字楼/商厦整栋产权市价指数（土地 + 建安自然加权，43 年升值约 30 倍；D5′ 自 55 倍回调，审计 §11）
const CURVE_PROPERTY: Array = [1.0, 1.8, 3.8, 7.0, 12.0, 20.0, 26.0, 28.5, 30.0]
# 中关村写字楼承租月租指数（与 CURVE_PROPERTY 同比例回调防租售比漂移；1984-2000 保护前期容错）
const CURVE_RENT: Array = [1.0, 1.7, 3.5, 5.8, 10.0, 15.0, 20.0, 23.5, 26.0]
# 中国科技市场单品需求与渠道吞吐规模倍率（与时代商品单价跃迁、多品类矩阵相乘后，总营收从 1984 几十万自然成长至 2026 数亿级）
const CURVE_MARKET_SCALE: Array = [0.45, 0.72, 1.25, 2.00, 3.00, 4.20, 5.60, 7.00, 8.50]
# 自研立项研发经费倍率（1984 软件 2.2万 -> 2010 手机 210万 -> 2026 AI 芯片/大模型 750万+）
const CURVE_RD_COST: Array = [1.0, 1.9, 3.8, 6.2, 9.5, 14.5, 20.5, 25.5, 29.0]
# 实体卖场吞吐扩容曲线：收窄与市场需求的后期剪刀差，同时仍低于工厂量产曲线以保持门店扩建策略价值
const CAPACITY_YEARS: Array = [1984, 1995, 2000, 2005, 2010, 2016, 2026]
const CURVE_CAPACITY: Array = [1.0, 1.45, 2.10, 3.00, 4.10, 5.10, 6.00]


static func resolve_data(data: DataLoader = null) -> DataLoader:
	if data != null:
		return data
	if _landmark_data_cache == null:
		_landmark_data_cache = DataLoader.load_all("res://data")
	return _landmark_data_cache


static func _data_or_default(data: DataLoader) -> DataLoader:
	return resolve_data(data)


static func effective_upgrade_base_cap(lm: Dictionary, role: String = "") -> float:
	var raw_cap: int = int(lm.get("store_capacity", 120)) if not lm.is_empty() else 120
	if raw_cap <= 0:
		return 85.0 if role == "hq" else 120.0
	return float(raw_cap)


static func hq_store_capacity_for_level(lm: Dictionary, lvl: int, is_self_built: bool = false) -> int:
	var raw_sc: int = int(lm.get("store_capacity", 0))
	var step_hq: float = effective_upgrade_base_cap(lm, "hq") * 0.15
	if lvl <= 1:
		return maxi(65, int(round(float(raw_sc) * 0.65))) if raw_sc > 0 else 65
	var floor_lv2: float = 120.0 if is_self_built else 95.0
	var lv2_base: float = floor_lv2 if raw_sc <= 0 else maxf(floor_lv2, float(raw_sc) * 0.80)
	return maxi(65, int(round(lv2_base + float(lvl - 2) * step_hq)))


static func _lerp_year_curve(year: int, values: Array) -> float:
	var n: int = mini(MACRO_YEARS.size(), values.size())
	if n <= 0:
		return 1.0
	if year <= int(MACRO_YEARS[0]):
		return float(values[0])
	if year >= int(MACRO_YEARS[n - 1]):
		return float(values[n - 1])
	for i in range(n - 1):
		var y0: int = int(MACRO_YEARS[i])
		var y1: int = int(MACRO_YEARS[i + 1])
		if year >= y0 and year <= y1:
			var t: float = float(year - y0) / float(maxi(1, y1 - y0))
			return lerpf(float(values[i]), float(values[i + 1]), t)
	return float(values[n - 1])


static func era_economy_mult(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_ECONOMY), 0.05)


static func era_wage_mult(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_WAGE), 0.05)


static func era_ops_mult(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_OPS_CPI), 0.05)


static func era_land_mult(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_LAND), 0.05)


static func era_construction_mult(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_CONSTRUCTION), 0.05)


static func era_rent_mult(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_RENT), 0.05)


static func era_market_scale(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_MARKET_SCALE), 0.05)


static func era_capacity_scale(year: int) -> float:
	var n: int = mini(CAPACITY_YEARS.size(), CURVE_CAPACITY.size())
	if year <= int(CAPACITY_YEARS[0]):
		return float(CURVE_CAPACITY[0])
	if year >= int(CAPACITY_YEARS[n - 1]):
		return float(CURVE_CAPACITY[n - 1])
	for i in range(n - 1):
		var y0: int = int(CAPACITY_YEARS[i])
		var y1: int = int(CAPACITY_YEARS[i + 1])
		if year >= y0 and year <= y1:
			var t: float = float(year - y0) / float(maxi(1, y1 - y0))
			return snappedf(lerpf(float(CURVE_CAPACITY[i]), float(CURVE_CAPACITY[i + 1]), t), 0.05)
	return float(CURVE_CAPACITY[n - 1])


static func era_factory_capacity_scale(year: int) -> float:
	return maxf(1.0, era_market_scale(year))


static func era_rd_cost_mult(year: int) -> float:
	return snappedf(_lerp_year_curve(year, CURVE_RD_COST), 0.05)


static func era_product_price_mult(year: int, unlock_month: int, kind: String) -> float:
	# 真实科技物价 CPI：以品类自身诞生年为 1.0x，软件/SaaS 随年代温和提价至最多 2.2x，硬件受摩尔定律平衡封顶 1.5x
	var unlock_yr: int = 1984 + int(unlock_month / 12)
	if year <= unlock_yr:
		return 1.0
	var base_ops: float = maxf(1.0, era_ops_mult(unlock_yr))
	var ratio: float = era_ops_mult(year) / base_ops
	if kind == "hardware":
		return snappedf(clampf(1.0 + (ratio - 1.0) * 0.14, 1.0, 1.50), 0.05)
	return snappedf(clampf(1.0 + (ratio - 1.0) * 0.28, 1.0, 2.20), 0.05)


static func macro_cycle_info(year: int, _month: int = 6) -> Dictionary:
	# 1984-2026 中国科技商业宏观周期：顺周期放量溢价、逆周期抄底买地/建楼/签约享真实折扣
	if year in [2001, 2008, 2022]:
		return {
			"code": "winter", "label": "资本寒冬", "short": "寒冬",
			"demand_mult": 0.88, "property_mult": 0.85, "sign_mult": 0.85, "price_bias": 0.96,
			"hint": "市场需求 -12%，但拍地/买楼/签约享 85 折逆周期抄底窗口！",
		}
	if year in [1989, 1990, 1997, 1998, 2011, 2012, 2018, 2019]:
		return {
			"code": "adjust", "label": "结构调整", "short": "调整",
			"demand_mult": 0.94, "property_mult": 0.92, "sign_mult": 0.90, "price_bias": 0.98,
			"hint": "市场需求 -6%，拍地/买楼 92 折、代理签约 9 折，适合蓄力研发与置业。",
		}
	if year in [1985, 1986, 1987, 1992, 1993, 1994, 1999, 2000, 2006, 2007, 2014, 2015, 2023, 2024, 2025]:
		return {
			"code": "boom", "label": "黄金景气", "short": "景气",
			"demand_mult": 1.12, "property_mult": 1.06, "sign_mult": 1.05, "price_bias": 1.04,
			"hint": "科技消费热潮（需求 +12%），适合投放广宣、冲刺爆款与高估值 IPO！",
		}
	return {
		"code": "steady", "label": "稳健扩张", "short": "稳健",
		"demand_mult": 1.00, "property_mult": 1.00, "sign_mult": 1.00, "price_bias": 1.00,
		"hint": "宏观物价与消费需求平稳，适合均衡扩产与稳步研发。",
	}


static func effective_buy_price(lm: Dictionary, year: int, month: int = 6) -> int:
	var base_p: int = current_buy_price(lm, year)
	var mult: float = float(macro_cycle_info(year, month).get("property_mult", 1.0))
	if is_equal_approx(mult, 1.0):
		return base_p
	var raw: float = float(base_p) * mult
	var step: float = 1000000.0 if raw >= 100000000.0 else (100000.0 if raw >= 10000000.0 else 10000.0)
	return maxi(100000, int(round(raw / step)) * int(step))


static func reindex_leased_rents(state: GameState, data: DataLoader, events: Array) -> void:
	# 每 5 年续签一次在租写字楼租约：温和向当年市价靠拢 45%，兼顾租户缓冲与买断产权的长期 ROI
	var adjusted: Array = []
	for s in state.owned_sites:
		if String(s.get("mode", "")) != "rent":
			continue
		var lid: int = int(s.get("landmark_id", -1))
		if not data.landmarks_by_id.has(lid):
			continue
		var market_r: int = current_rent(data.landmarks_by_id[lid], state.year)
		var cur_r: int = int(s.get("monthly_rent", market_r))
		if market_r > cur_r:
			var next_r: int = int(round((float(cur_r) * 0.55 + float(market_r) * 0.45) / 100.0)) * 100
			if next_r > cur_r:
				s["monthly_rent"] = next_r
				adjusted.append("%s(¥%d→¥%d)" % [String(s.get("name", "据点")), cur_r, next_r])
	if not adjusted.is_empty():
		events.append({
			"type": "rent_reindex",
			"room": "finance",
			"title": "写字楼五年期租约随行续调",
			"text": "中关村地价上涨，在租据点新租期月租微调：%s（买断自有产权可永久免租）。" % "、".join(adjusted.slice(0, 3)),
		})


static func protagonist_perk_info(protagonist_id: String) -> Dictionary:
	match protagonist_id:
		"heir":
			return {"title": "海外供应网络", "desc": "代理签约费 -20%，代理补货进价 -8%", "agency_sign_disc": 0.20, "agency_restock_disc": 0.08}
		"speculator":
			return {"title": "资本渠道通达", "desc": "股市免手续费，政企招标成交价 +6%", "stock_fee_free": true, "tender_price_bonus": 0.06}
		"tsinghua":
			return {"title": "高校产学研协同", "desc": "自研产品品质 +3，员工进修学费 -40%", "rd_quality_bonus": 3, "train_disc": 0.40}
		"researcher":
			return {"title": "院所专利壁垒", "desc": "初代(V1)自研立项费 -30%，诉讼胜率 +10%，专利授权增收 +20%", "rd_v1_cost_disc": 0.30, "lawsuit_win_bonus": 0.10, "patent_bonus": 0.20}
		"comeback":
			return {"title": "老商海信用东山", "desc": "银行新贷款利率 75 折，战略并购享 9 折", "loan_rate_mult": 0.75, "ma_disc": 0.10}
	return {"title": "中关村创业精神", "desc": "稳健成长"}


static func is_site_inactive(mode: String) -> bool:
	return mode == "land_only" or mode == "constructing"


static func construction_months_for(role: String, rush: bool = false) -> int:
	var base_m: int = 6 if (role == "factory" or role == "store") else 9
	if rush:
		return maxi(3, int(round(float(base_m) * 0.67)))
	return base_m


static func max_tenant_slots(lm: Dictionary) -> int:
	return 2 if int(lm.get("floors", 12)) >= 16 else 1


static func sites_by_role(state: GameState, role: String) -> Array:
	var out: Array = []
	for s in state.owned_sites:
		if is_site_inactive(String(s.get("mode", ""))):
			continue
		if String(s.get("role", "")) == role:
			out.append(s)
	return out


static func max_rd_projects(state: GameState) -> int:
	# 起步总部自带 1 间初创研发室；在中关村地图建【研发中心】扩充并行立项槽位（最高 4 项）
	var slots: int = 1
	for s in state.owned_sites:
		var m_s: String = String(s.get("mode", ""))
		if is_site_inactive(m_s):
			continue
		if String(s.get("role", "")) == "lab":
			slots += 1
			if m_s == "owned" or int(s.get("level", 1)) >= 3:
				slots += 1
	return clampi(slots, 1, 4)


static func agency_slot_breakdown(state: GameState) -> Dictionary:
	# 起步总部展柜 4 款；总部档位(Lv.2 +2 / Lv.3 +4)、总部扩建(Lv.2+每级+1)、
	# 总部销售展厅设施(Lv.1-6 每级+3，最高+18，单靠基础+展厅即达 4+18=22 款)、
	# 专卖卖场(每座基础+2，扩建Lv.2+每级+2，买断产权额外+1)，总上限 36 款
	var base_slots: int = 4
	var tier_slots: int = int(office_tier_bonuses(state).get("extra_agency_slots", 0))
	var hq_upgrade_slots: int = 0
	var store_slots: int = 0
	for s in state.owned_sites:
		var mode: String = String(s.get("mode", ""))
		if is_site_inactive(mode):
			continue
		var role: String = String(s.get("role", ""))
		var lvl: int = maxi(1, int(s.get("level", 1)))
		if role == "store":
			store_slots += 2 + maxi(0, lvl - 1) * 2 + (1 if mode == "owned" else 0)
		elif role == "hq":
			hq_upgrade_slots += maxi(0, lvl - 1)
	var fac_slots: int = facility_level(state, "sales") * 3
	var doctrine_slots: int = int(ProgressionSim.era_and_strategy_bonuses(state).get("agency_slot_bonus", 0))
	var raw_total: int = base_slots + tier_slots + hq_upgrade_slots + fac_slots + store_slots + doctrine_slots
	return {
		"base": base_slots,
		"office_tier": tier_slots,
		"hq_upgrade": hq_upgrade_slots,
		"sales_facility": fac_slots,
		"stores": store_slots,
		"doctrine_bonus": doctrine_slots,
		"raw_total": raw_total,
		"total": clampi(raw_total, 2, 36),
		"cap": 36,
	}


static func max_agency_slots(state: GameState) -> int:
	return int(agency_slot_breakdown(state).get("total", 4))


const ZONE_LABELS: Dictionary = {
	"factory": "工业制造基地",
	"mall": "商业卖场用地",
	"rd_office": "科研办公写字楼",
	"mixed": "综合商办写字楼",
}

const DISTRICT_META: Dictionary = {
	"mall": {
		"name": "商业卖场金三角",
		"hot_start": 1984,
		"hot_end": 1997,
		"hot_title": "电子一条街黄金期",
		"base_perk": "门店客流需求 +10%/座（上限 +24%）",
		"hot_perk": "1984–1997 红利期单座升至 +16%",
	},
	"rd_office": {
		"name": "学院路科研园",
		"hot_start": 1996,
		"hot_end": 2012,
		"hot_title": "软硬件自主研发潮",
		"base_perk": "研发提速 +20% · 自研品质 +3/座（上限 +7）",
		"hot_perk": "1996–2012 红利期品质加成升至 +5/座",
	},
	"mixed": {
		"name": "中央商办大道",
		"hot_start": 2001,
		"hot_end": 2016,
		"hot_title": "互联网与资本热潮",
		"base_perk": "大客户招标单出现率 +18% · 声望增速",
		"hot_perk": "2001–2016 红利期大单溢价 +6% · 银行授信 +15%",
	},
	"factory": {
		"name": "西区制造基地",
		"hot_start": 2013,
		"hot_end": 2026,
		"hot_title": "智能硬件与算力制造期",
		"base_perk": "硬件制造成本额外 -6%（总降本封顶 -32%）",
		"hot_perk": "2013–2026 红利期工厂月产能 +18%",
	},
}

const FACILITY_DEFS: Dictionary = {
	"lab": {
		"dept_name": "研发实验室",
		"levels": [
			{"level": 1, "name": "示波器与原型架", "base_cost": 18000, "desc": "研发速度 +6%，自研品质 +2"},
			{"level": 2, "name": "局域网测试机房", "base_cost": 48000, "desc": "累计研发速度 +12%，自研品质 +4"},
			{"level": 3, "name": "智算仿真实验台", "base_cost": 115000, "desc": "累计研发速度 +18%，自研品质 +6"},
		],
	},
	"sales": {
		"dept_name": "销售展厅",
		"levels": [
			{"level": 1, "name": "样机体验柜台", "base_cost": 15000, "desc": "门店需求 +5%，总卖场容量 +15，代理柜位 +3"},
			{"level": 2, "name": "多媒体演示沙龙", "base_cost": 38000, "desc": "累计门店需求 +10%，总卖场容量 +30，代理柜位 +6"},
			{"level": 3, "name": "旗舰品牌展播厅", "base_cost": 80000, "desc": "累计门店需求 +15%，总卖场容量 +45，代理柜位 +9"},
			{"level": 4, "name": "中关村精品陈列馆", "base_cost": 140000, "desc": "累计门店需求 +20%，总卖场容量 +65，代理柜位 +12"},
			{"level": 5, "name": "全品类智慧零售中心", "base_cost": 220000, "desc": "累计门店需求 +25%，总卖场容量 +85，代理柜位 +15"},
			{"level": 6, "name": "海淀超级科技旗舰店", "base_cost": 340000, "desc": "累计门店需求 +30%，总卖场容量 +110，代理柜位 +18"},
		],
	},
	"mgmt": {
		"dept_name": "战略管理部",
		"levels": [
			{"level": 1, "name": "财务核算与制度墙", "base_cost": 15000, "desc": "固定运营杂费 -4%，互动默契 +2"},
			{"level": 2, "name": "员工茶水与夜校角", "base_cost": 40000, "desc": "累计固定运营杂费 -8%，互动默契 +4"},
			{"level": 3, "name": "合伙人股权荣誉墙", "base_cost": 96000, "desc": "累计固定运营杂费 -12%，互动默契 +6"},
		],
	},
}


static func is_zone_hotspot(zone_type: String, year: int) -> bool:
	var meta: Dictionary = DISTRICT_META.get(zone_type, DISTRICT_META["mixed"])
	return year >= int(meta["hot_start"]) and year <= int(meta["hot_end"])


static func landmark_district_info(lm: Dictionary, year: int) -> Dictionary:
	var zt: String = String(lm.get("zone_type", "mixed"))
	if not DISTRICT_META.has(zt):
		zt = "mixed"
	var meta: Dictionary = DISTRICT_META[zt]
	var hot: bool = is_zone_hotspot(zt, year)
	return {
		"zone_type": zt,
		"district_name": String(meta["name"]),
		"is_hotspot": hot,
		"hotspot_window": "%d–%d" % [int(meta["hot_start"]), int(meta["hot_end"])],
		"hotspot_title": String(meta["hot_title"]),
		"base_perk": String(meta["base_perk"]),
		"hotspot_perk": String(meta["hot_perk"]),
		"badge": ("时代红利风口 · %s" % String(meta["hot_title"])) if hot else String(meta["name"]),
	}


static func _infer_site_zone_type(site: Dictionary, data: DataLoader = null) -> String:
	var lid: int = int(site.get("landmark_id", -1))
	if data != null and data.landmarks_by_id.has(lid):
		return String((data.landmarks_by_id[lid] as Dictionary).get("zone_type", "mixed"))
	var stored_zt: String = String(site.get("zone_type", ""))
	if DISTRICT_META.has(stored_zt):
		return stored_zt
	var r: String = String(site.get("role", "hq"))
	if r == "factory":
		return "factory"
	if r == "store":
		return "mall"
	if r == "lab":
		return "rd_office"
	return "mixed"


static func district_bonus_summary(state: GameState, data: DataLoader = null) -> Dictionary:
	var mall_cnt: int = 0
	var rd_cnt: int = 0
	var mixed_cnt: int = 0
	var fac_cnt: int = 0
	for s in state.owned_sites:
		var mode_s: String = String(s.get("mode", "rent"))
		if is_site_inactive(mode_s):
			continue
		var zt: String = _infer_site_zone_type(s, data)
		# 起步 Lv.1 租赁小楼不白嫖“中央商办大道”红利（扩建至 Lv.2 或买断/另租商办后正式激活）
		if zt == "mixed" and String(s.get("role", "")) == "hq" and mode_s == "rent" and int(s.get("level", 1)) <= 1:
			continue
		match zt:
			"mall":
				mall_cnt += 1
			"rd_office":
				rd_cnt += 1
			"factory":
				fac_cnt += 1
			_:
				mixed_cnt += 1

	var yr: int = state.year
	var mall_hot: bool = is_zone_hotspot("mall", yr)
	var rd_hot: bool = is_zone_hotspot("rd_office", yr)
	var mixed_hot: bool = is_zone_hotspot("mixed", yr)
	var fac_hot: bool = is_zone_hotspot("factory", yr)

	var mall_bonus: float = minf(0.24, float(mall_cnt) * (0.16 if mall_hot else 0.10))
	var rd_q_bonus: int = mini(7, rd_cnt * (5 if rd_hot else 3))
	var tender_rate_bonus: float = minf(0.28, float(mixed_cnt) * 0.16)
	var tender_price_bonus: float = minf(0.10, float(mixed_cnt) * 0.06) if mixed_hot else 0.0
	var office_credit_bonus: float = minf(0.24, float(mixed_cnt) * 0.15) if mixed_hot else 0.0
	var fac_extra_disc: float = minf(0.10, float(fac_cnt) * 0.06)
	var fac_cap_mult: float = (1.0 + minf(0.28, float(fac_cnt) * 0.18)) if fac_hot else 1.0

	var hot_zones: Array = []
	var hot_parts: Array = []
	for zk in ["mall", "rd_office", "mixed", "factory"]:
		if is_zone_hotspot(zk, yr):
			hot_zones.append(zk)
			var dm: Dictionary = DISTRICT_META[zk]
			hot_parts.append("%s（%s）" % [String(dm["name"]), String(dm["hot_title"])])
	var hot_label: String = "时代风口：" + " / ".join(hot_parts) if not hot_parts.is_empty() else "中关村全区稳健发展期"

	return {
		"mall_count": mall_cnt,
		"rd_count": rd_cnt,
		"mixed_count": mixed_cnt,
		"factory_count": fac_cnt,
		"mall_traffic_bonus": mall_bonus,
		"mall_traffic_mult": 1.0 + mall_bonus,
		"rd_quality_bonus": rd_q_bonus,
		"office_tender_bonus": tender_rate_bonus,
		"office_tender_price_bonus": tender_price_bonus,
		"office_credit_bonus": office_credit_bonus,
		"factory_extra_discount": fac_extra_disc,
		"factory_cap_mult": fac_cap_mult,
		"hotspot_zones": hot_zones,
		"hotspot_label": hot_label,
	}


static func office_tier_bonuses(state: GameState) -> Dictionary:
	var t: int = clampi(state.office_tier, 1, 3)
	if t >= 3:
		return {
			"tier": 3,
			"label": "中关村旗舰总部",
			"loyalty_shield": 2,
			"poach_rep_discount": 8,
			"extra_seats": 4,
			"extra_agency_slots": 4,
			"tender_price_bonus": 0.04,
		}
	if t == 2:
		return {
			"tier": 2,
			"label": "标准商办总部",
			"loyalty_shield": 1,
			"poach_rep_discount": 4,
			"extra_seats": 2,
			"extra_agency_slots": 2,
			"tender_price_bonus": 0.0,
		}
	return {
		"tier": 1,
		"label": "创业小楼",
		"loyalty_shield": 0,
		"poach_rep_discount": 0,
		"extra_seats": 0,
		"extra_agency_slots": 0,
		"tender_price_bonus": 0.0,
	}


static func facility_max_level(dept: String) -> int:
	if not FACILITY_DEFS.has(dept):
		return 3
	return (FACILITY_DEFS[dept]["levels"] as Array).size()


static func facility_level(state: GameState, dept: String) -> int:
	return clampi(int(state.office_facilities.get(dept, 0)), 0, facility_max_level(dept))


static func facility_upgrade_cost(state: GameState, dept: String, next_lvl: int = -1) -> int:
	if not FACILITY_DEFS.has(dept):
		return 0
	var max_l: int = facility_max_level(dept)
	var target_lvl: int = next_lvl if next_lvl > 0 else (facility_level(state, dept) + 1)
	if target_lvl < 1 or target_lvl > max_l:
		return 0
	var levels: Array = FACILITY_DEFS[dept]["levels"]
	var base_c: int = int((levels[target_lvl - 1] as Dictionary).get("base_cost", 20000))
	var era_m: float = era_ops_mult(state.year)
	var step: float = 10000.0 if float(base_c) * era_m >= 200000.0 else 1000.0
	return int(round(float(base_c) * era_m / step)) * int(step)


static func upgrade_office_facility(state: GameState, dept: String) -> Dictionary:
	if not FACILITY_DEFS.has(dept):
		return {"ok": false, "msg": "未知办公部门设施类型。"}
	var cur_lvl: int = facility_level(state, dept)
	var max_l: int = facility_max_level(dept)
	if cur_lvl >= max_l:
		return {"ok": false, "msg": "【%s】设施已升级至最高 Lv.%d 旗舰配置！" % [String(FACILITY_DEFS[dept]["dept_name"]), max_l]}
	var next_lvl: int = cur_lvl + 1
	var cost: int = facility_upgrade_cost(state, dept, next_lvl)
	if state.cash < cost:
		return {"ok": false, "msg": "购置该部门设施需 ¥%d，当前现金不足。" % cost}
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	state.office_facilities[dept] = next_lvl
	state.add_reputation(1)
	var lvl_def: Dictionary = (FACILITY_DEFS[dept]["levels"] as Array)[next_lvl - 1]
	var fac_name: String = String(lvl_def.get("name", "部门设施"))
	var fac_desc: String = String(lvl_def.get("desc", ""))
	return {
		"ok": true,
		"msg": "【%s】成功配置 Lv.%d「%s」（支出 ¥%d）：%s！" % [String(FACILITY_DEFS[dept]["dept_name"]), next_lvl, fac_name, cost, fac_desc],
		"dept": dept,
		"level": next_lvl,
		"cost": cost,
		"facility_name": fac_name,
	}


static func facility_bonuses(state: GameState) -> Dictionary:
	var lab_l: int = facility_level(state, "lab")
	var sales_l: int = facility_level(state, "sales")
	var mgmt_l: int = facility_level(state, "mgmt")
	var sales_cap: int = sales_l * 15 if sales_l <= 3 else (45 + (sales_l - 3) * 20 + (5 if sales_l >= 6 else 0))
	return {
		"lab_level": lab_l,
		"sales_level": sales_l,
		"mgmt_level": mgmt_l,
		"rd_speed_bonus": float(lab_l) * 0.06,
		"rd_quality_bonus": lab_l * 2,
		"sales_demand_bonus": float(sales_l) * 0.05,
		"extra_store_capacity": sales_cap,
		"extra_agency_slots": sales_l * 3,
		"fixed_cost_discount": float(mgmt_l) * 0.04,
		"affection_bonus": mgmt_l * 2,
	}


static func assign_site_manager(state: GameState, landmark_id: int, talent_id: int) -> Dictionary:
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty():
		return {"ok": false, "msg": "尚未入驻该网点。"}
	var role: String = String(site.get("role", ""))
	if is_site_inactive(String(site.get("mode", ""))) or (role != "store" and role != "hq"):
		return {"ok": false, "msg": "仅【公司总部】或【专卖卖场】可指派门店店长。"}
	if talent_id < 0:
		site.erase("manager_talent_id")
		return {"ok": true, "msg": "已取消【%s】的专任店长指派。" % String(site.get("name", "门店"))}
	var member: Dictionary = {}
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			member = m
			break
	if member.is_empty():
		return {"ok": false, "msg": "未找到该在职员工。"}
	if String(member.get("room", "")) != "sales":
		return {"ok": false, "msg": "%s 当前不在【销售展厅】，请先调岗至销售部再委任店长。" % String(member.get("name", ""))}
	# 一人仅坐镇一店，避免同一店长在多座卖场分身叠加
	for other in state.owned_sites:
		if int(other.get("landmark_id", -1)) != landmark_id and int(other.get("manager_talent_id", -1)) == talent_id:
			other.erase("manager_talent_id")
	site["manager_talent_id"] = talent_id
	return {
		"ok": true,
		"msg": "已委任 %s（商务 %d）坐镇【%s】店长！" % [String(member.get("name", "")), int(member.get("biz_skill", 60)), String(site.get("name", "门店"))],
		"site": site,
		"manager": member,
	}


static func get_site_manager(state: GameState, site: Dictionary) -> Dictionary:
	var tid: int = int(site.get("manager_talent_id", -1))
	if tid < 0:
		return {}
	for m in state.staff:
		if int(m.get("id", -1)) == tid:
			if String(m.get("room", "")) == "sales":
				return m
			break
	site.erase("manager_talent_id")
	return {}


static func allowed_roles_for_landmark(lm: Dictionary) -> Array:
	var zt: String = String(lm.get("zone_type", "mixed"))
	match zt:
		"factory":
			return ["factory", "lab"]
		"mall":
			return ["store", "hq"]
		"rd_office":
			return ["lab", "hq"]
		_:
			return ["store", "lab", "hq"]


static func era_property_multiplier(year: int) -> float:
	# 1984(1.0x) -> 1995(3.8x) -> 2000(7.0x) -> 2010(20.0x) -> 2026(30.0x)，D5′ 回调后年化约 8%
	return snappedf(_lerp_year_curve(year, CURVE_PROPERTY), 0.05)


static func _round_estate_money(raw: float) -> int:
	if raw >= 10000000.0:
		return int(round(raw / 100000.0)) * 100000
	if raw >= 1000000.0:
		return int(round(raw / 10000.0)) * 10000
	return int(round(raw / 1000.0)) * 1000


static func current_buy_price(lm: Dictionary, year: int) -> int:
	var base_p: int = int(lm.get("buy_price", 1200000))
	var mult: float = era_land_mult(year) if is_vacant_plot(lm) else era_property_multiplier(year)
	return _round_estate_money(float(base_p) * mult)


static func current_rent(lm: Dictionary, year: int) -> int:
	var base_r: int = int(lm.get("monthly_rent", 2400))
	var raw_r: float = float(base_r) * era_rent_mult(year)
	var step_r: float = 1000.0 if raw_r >= 50000.0 else 100.0
	return int(round(raw_r / step_r)) * int(step_r)


static func is_vacant_plot(lm: Dictionary) -> bool:
	return bool(lm.get("is_vacant_plot", false))


static func current_build_cost(lm: Dictionary, year: int, rush: bool = false) -> int:
	# 建安工程造价随建材、幕墙与人工稳步上行（1984=1.0x -> 2026=18.5x），明显慢于核心地价（70x）
	# 形成真实“早期买地囤地升值、后期地价远贵过建安、自建省下开发商利润”的商业逻辑
	var base_bc: int = int(lm.get("build_cost", 1500000))
	var cost: int = _round_estate_money(float(base_bc) * era_construction_mult(year))
	return _round_estate_money(float(cost) * 1.25) if rush else cost


static func site_market_value(lm: Dictionary, mode: String, year: int) -> int:
	if lm.is_empty():
		return _round_estate_money(1200000.0 * era_property_multiplier(year))
	var base_val: int = current_buy_price(lm, year)
	if mode == "owned" and is_vacant_plot(lm):
		return base_val + current_build_cost(lm, year)
	if mode == "constructing":
		return base_val + int(round(float(current_build_cost(lm, year)) * 0.65))
	return base_val


static func monthly_holding_cost(state: GameState, data: DataLoader, high_annual_rate: float = -1.0) -> int:
	# 按当前估值升序固定划定前 2 栋自用基础维护（0.4%/年）与第 3 栋起高档增值持有率，消除购楼/卖楼先后顺序造成的税负跳变。
	# 土地、在建与已建成物业均按当前估值计入，防止通过囤地或施工状态绕过持有成本。
	var high_rate: float = state.holding_high_annual_rate if high_annual_rate < 0.0 else high_annual_rate
	var eff_data: DataLoader = resolve_data(data)
	var entries: Array = []
	for s in state.owned_sites:
		var mode: String = String(s.get("mode", "rent"))
		if mode not in ["owned", "land_only", "constructing"]:
			continue
		var lid: int = int(s.get("landmark_id", -1))
		var lm: Dictionary = eff_data.landmarks_by_id.get(lid, {}) if eff_data != null else {}
		var value: float = float(site_market_value(lm, mode, state.year))
		var bought_turn: int = int(s.get("bought_turn", s.get("acquired_turn", s.get("leased_turn", state.turn_index if mode == "land_only" else 0))))
		entries.append({"lid": lid, "mode": mode, "lm": lm, "value": value, "bought_turn": bought_turn})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["value"]), float(b["value"])):
			return float(a["value"]) < float(b["value"])
		return int(a["lid"]) < int(b["lid"])
	)
	var total: float = 0.0
	for owned_count in range(entries.size()):
		var ent: Dictionary = entries[owned_count]
		var lm: Dictionary = ent["lm"]
		var mode: String = String(ent["mode"])
		var value: float = float(ent["value"])
		var annual_rate: float = 0.004 if owned_count < 2 else high_rate
		var taxable_value: float = value
		if owned_count >= 2 and not lm.is_empty():
			# 第 3 栋起仅对相对原始年代基准的增值部分累进，避免早期经营现金流尚弱时按全额估值重税致死。
			var base_value: float = float(current_buy_price(lm, 1984))
			if mode == "owned" and is_vacant_plot(lm):
				base_value += float(current_build_cost(lm, 1984))
			taxable_value = maxf(0.0, value - base_value)
		total += taxable_value * annual_rate / 12.0
		# A3-c M7：储备空地闲置超过 36 个月，按当前估值加收 2%/年土地闲置费（不动 CURVE_LAND）
		if mode == "land_only" and (state.turn_index - int(ent.get("bought_turn", 0))) > 36:
			total += value * 0.02 / 12.0
	return maxi(0, int(round(total)))


static func owned_site_monthly_rental_income(lm: Dictionary, mode: String, year: int) -> int:
	# 买断/自建整栋中关村大厦后，除本公司自用楼层永久免租外，其余富余楼层对外招租产生稳健现金流（年化净租金约 2.16%，低于银行贷息防套利）
	if mode != "owned":
		return 0
	var val: int = site_market_value(lm, mode, year)
	var raw_inc: float = float(val) * 0.0018
	var step_i: float = 10000.0 if raw_inc >= 200000.0 else (1000.0 if raw_inc >= 20000.0 else 500.0)
	return maxi(1000, int(round(raw_inc / step_i)) * int(step_i))


static func npc_tenant_monthly_rent(lm: Dictionary, year: int, relation: int = 0) -> int:
	# 签约具名中关村 NPC 友商入驻富余楼层产生的溢价月租（满租总年化 <= 3.0%，仍严格低于银行贷款利率防套利）
	var base_r: int = owned_site_monthly_rental_income(lm, "owned", year)
	if base_r <= 0:
		return 0
	var slots: int = max_tenant_slots(lm)
	var slot_share: float = 0.28 if slots == 1 else 0.16
	var rel_mult: float = 1.00 if relation >= 15 else 1.10
	var raw_r: float = float(base_r) * slot_share * rel_mult
	var step_r: float = 5000.0 if raw_r >= 100000.0 else (1000.0 if raw_r >= 10000.0 else 500.0)
	return maxi(500, int(round(raw_r / step_r)) * int(step_r))


static func site_monthly_rental_breakdown(state: GameState, data: DataLoader, site: Dictionary) -> Dictionary:
	if state == null or data == null or site.is_empty() or String(site.get("mode", "")) != "owned":
		return {"base_rent": 0, "npc_rent": 0, "total": 0, "tenants": []}
	var lid: int = int(site.get("landmark_id", -1))
	var lm: Dictionary = data.landmarks_by_id.get(lid, {})
	var base_r: int = owned_site_monthly_rental_income(lm, "owned", state.year)
	var npc_r: int = 0
	var tenants: Array = site.get("tenants", []) as Array
	for t in tenants:
		npc_r += int((t as Dictionary).get("monthly_rent", 0))
	return {"base_rent": base_r, "npc_rent": npc_r, "total": base_r + npc_r, "tenants": tenants}


static func total_owned_rental_income(state: GameState, data: DataLoader) -> int:
	if state == null or data == null:
		return 0
	var total: int = 0
	for s in state.owned_sites:
		if String(s.get("mode", "")) != "owned":
			continue
		total += int(site_monthly_rental_breakdown(state, data, s)["total"])
	return total


static func available_npc_tenants(state: GameState, data: DataLoader, landmark_id: int) -> Array:
	var out: Array = []
	if state == null or data == null or not data.landmarks_by_id.has(landmark_id):
		return out
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty() or String(site.get("mode", "")) != "owned":
		return out
	var lm: Dictionary = data.landmarks_by_id[landmark_id]
	var cur_ids: Dictionary = {}
	for t in (site.get("tenants", []) as Array):
		cur_ids[int((t as Dictionary).get("rival_id", -1))] = true
	var pool: Array = []
	for rv in state.rivals:
		var rvd: Dictionary = rv as Dictionary
		var rid: int = int(rvd.get("id", -1))
		if rid < 0 or cur_ids.has(rid):
			continue
		if RivalrySim.is_rival_acquired(state, rid):
			continue
		if int(rvd.get("found_year", 1984)) > state.year:
			continue
		var rel: int = int(rvd.get("relation", 0))
		if rel < -45:
			continue
		var lease_m: int = 24 if rel >= 15 else 12
		var m_rent: int = npc_tenant_monthly_rent(lm, state.year, rel)
		pool.append({
			"rival_id": rid,
			"name": String(rvd.get("name", "科技企业")),
			"relation": rel,
			"rel_label": RivalrySim.relation_label(rel),
			"lease_months": lease_m,
			"monthly_rent": m_rent,
			"rel_bonus_per_month": 1,
		})
	if pool.size() <= 4:
		return pool
	var start_idx: int = posmod(state.year * 13 + state.month * 3 + landmark_id * 7, pool.size())
	for k in range(4):
		out.append(pool[(start_idx + k) % pool.size()])
	return out


static func lease_out_to_npc(state: GameState, data: DataLoader, landmark_id: int, rival_id: int) -> Dictionary:
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty() or String(site.get("mode", "")) != "owned":
		return {"ok": false, "msg": "仅自有产权已竣工大楼支持对外招租给中关村企业。"}
	var lm: Dictionary = data.landmarks_by_id.get(landmark_id, {})
	var max_s: int = max_tenant_slots(lm)
	if not site.has("tenants") or not (site["tenants"] is Array):
		site["tenants"] = []
	var tenants: Array = site["tenants"] as Array
	if tenants.size() >= max_s:
		return {"ok": false, "msg": "该大厦富余楼层招租席位已满（%d / %d 席）。" % [tenants.size(), max_s]}
	for t in tenants:
		if int((t as Dictionary).get("rival_id", -1)) == rival_id:
			return {"ok": false, "msg": "该企业已入驻本大厦，无需重复签约。"}
	var target_rv: Dictionary = {}
	for rv in state.rivals:
		if int((rv as Dictionary).get("id", -1)) == rival_id:
			target_rv = rv as Dictionary
			break
	if target_rv.is_empty():
		return {"ok": false, "msg": "未找到该中关村企业。"}
	if RivalrySim.is_rival_acquired(state, rival_id):
		return {"ok": false, "msg": "【%s】已被我方并购，不可作为外部租客签约。" % String(target_rv.get("name", ""))}
	if int(target_rv.get("found_year", 1984)) > state.year:
		return {"ok": false, "msg": "该企业尚未成立，暂不可签约。"}
	var rel: int = int(target_rv.get("relation", 0))
	if rel < -45:
		return {"ok": false, "msg": "与【%s】关系过于敌对（%d），对方拒绝承租我方大楼。" % [String(target_rv.get("name", "")), rel]}
	var lease_m: int = 24 if rel >= 15 else 12
	var m_rent: int = npc_tenant_monthly_rent(lm, state.year, rel)
	var t_name: String = String(target_rv.get("name", "科技企业"))
	tenants.append({
		"rival_id": rival_id,
		"name": t_name,
		"monthly_rent": m_rent,
		"months_left": lease_m,
		"since_date": state.date_string(),
	})
	RivalrySim.adjust_rival_relation(state, rival_id, 4)
	state.add_chronicle("楼宇招商", "将【%s】富余楼层招租给【%s】（月租 +%s · 租期 %d 月）！" % [String(site.get("name", "自有大厦")), t_name, ThemeFactory.fmt_compact_money(m_rent), lease_m])
	return {
		"ok": true,
		"msg": "招租签约成功！【%s】入驻【%s】（额外月租 +%s · 租期 %d 月 · 双方关系 +4，后续每月 +1）！" % [
			t_name, String(site.get("name", "自有大厦")), ThemeFactory.fmt_compact_money(m_rent), lease_m
		],
	}


static func evict_npc_tenant(state: GameState, landmark_id: int, rival_id: int) -> Dictionary:
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty() or not (site.get("tenants", []) is Array):
		return {"ok": false, "msg": "未找到该自有物业或租客记录。"}
	var tenants: Array = site["tenants"] as Array
	for i in range(tenants.size()):
		var t: Dictionary = tenants[i] as Dictionary
		if int(t.get("rival_id", -1)) == rival_id:
			var t_nm: String = String(t.get("name", "租客"))
			tenants.remove_at(i)
			RivalrySim.adjust_rival_relation(state, rival_id, -12)
			return {"ok": true, "msg": "已向【%s】发函提前解除租约并腾出招租席位（双方关系 -12）。" % t_nm}
	return {"ok": false, "msg": "该企业当前未入驻本大厦。"}


static func settle_monthly_tenants(state: GameState, data: DataLoader, events: Array) -> Dictionary:
	var base_total: int = 0
	var npc_total: int = 0
	var tenant_cnt: int = 0
	var moved_out: Array[String] = []
	var renewed: Array[String] = []
	for s in state.owned_sites:
		if String(s.get("mode", "")) != "owned":
			continue
		var lid: int = int(s.get("landmark_id", -1))
		var lm: Dictionary = data.landmarks_by_id.get(lid, {})
		base_total += owned_site_monthly_rental_income(lm, "owned", state.year)
		if not s.has("tenants") or not (s["tenants"] is Array):
			continue
		var tenants: Array = s["tenants"] as Array
		var keep: Array = []
		for raw_t in tenants:
			var t: Dictionary = raw_t as Dictionary
			var rid: int = int(t.get("rival_id", -1))
			if RivalrySim.is_rival_acquired(state, rid):
				continue
			npc_total += int(t.get("monthly_rent", 0))
			tenant_cnt += 1
			# 房东睦邻红利：在租 NPC 友商每月友好度 +1（上限 +65）
			var cur_rel: int = 0
			for rv in state.rivals:
				if int((rv as Dictionary).get("id", -1)) == rid:
					cur_rel = int((rv as Dictionary).get("relation", 0))
					if cur_rel < 65:
						rv["relation"] = mini(65, cur_rel + 1)
						cur_rel = int(rv["relation"])
					break
			var rem: int = int(t.get("months_left", 12)) - 1
			if rem <= 0:
				if cur_rel >= 0:
					t["months_left"] = 12
					t["monthly_rent"] = npc_tenant_monthly_rent(lm, state.year, cur_rel)
					renewed.append(String(t.get("name", "租客")))
					keep.append(t)
				else:
					moved_out.append(String(t.get("name", "租客")))
			else:
				t["months_left"] = rem
				keep.append(t)
		s["tenants"] = keep
	if not moved_out.is_empty():
		events.append({
			"type": "tenant_vacated",
			"room": "finance",
			"title": "楼宇租约到期退租",
			"text": "【%s】因关系冷淡，租约到期后已退租搬离，对应楼宇席位已重新开放招商。" % "、".join(moved_out.slice(0, 3)),
		})
	elif not renewed.is_empty():
		events.append({
			"type": "tenant_renewed",
			"room": "finance",
			"title": "NPC 租客顺利续约",
			"text": "入驻我方大厦的【%s】已按当年市价自动续签 12 个月租约，持续贡献稳健租金！" % "、".join(renewed.slice(0, 3)),
		})
	return {"base_rev": base_total, "npc_rev": npc_total, "total_rev": base_total + npc_total, "tenant_count": tenant_cnt}


static func is_landmark_open(lm: Dictionary, year: int) -> bool:
	return year >= int(lm.get("open_year", 1984))


static func get_site_by_landmark(state: GameState, landmark_id: int) -> Dictionary:
	for s in state.owned_sites:
		if int(s.get("landmark_id", -1)) == landmark_id:
			return s
	return {}


static func lease_landmark(state: GameState, data: DataLoader, landmark_id: int, role: String = "store") -> Dictionary:
	if not data.landmarks_by_id.has(landmark_id):
		return {"ok": false, "msg": "未找到该中关村写字楼。"}
	if not get_site_by_landmark(state, landmark_id).is_empty():
		return {"ok": false, "msg": "您已入驻该大楼，可直接扩建或买断。"}
	var lid_k_l: String = str(landmark_id)
	var co_rival_nm: String = ""
	if state.rival_sites.has(lid_k_l):
		co_rival_nm = String((state.rival_sites[lid_k_l] as Dictionary).get("rival_name", "友商"))
	var lm: Dictionary = data.landmarks_by_id[landmark_id]
	if is_vacant_plot(lm):
		return {"ok": false, "msg": "【%s】为待拍储备空地，不可租赁，请直接拍下土地产权囤地或开工自建大楼！" % String(lm.get("name", ""))}
	if not is_landmark_open(lm, state.year):
		return {"ok": false, "msg": "【%s】目前仍在规划建设中（预计 %d 年竣工招商），敬请期待！" % [String(lm.get("name", "")), int(lm.get("open_year", 1987))]}
	var allowed: Array = allowed_roles_for_landmark(lm)
	if not allowed.has(role):
		var zlbl: String = String(lm.get("zone_label", ZONE_LABELS.get(String(lm.get("zone_type", "mixed")), "写字楼")))
		return {"ok": false, "msg": "【%s】属于「%s」，按海淀规划不可开设【%s】！" % [String(lm.get("name", "")), zlbl, String(ROLE_LABELS.get(role, role))]}
	var monthly_rent: int = current_rent(lm, state.year)
	# 仅预收 1 个月可退押金，首月租金统一交由月末固定支出结算，避免签约当月被重复扣租
	var deposit: int = monthly_rent
	if state.cash < deposit:
		return {"ok": false, "msg": "现金不足，入驻押金需 ¥%d。" % deposit}
	state.cash -= deposit
	state.record_ledger("investing_out", deposit)
	var base_fcap: int = int(lm.get("factory_capacity", 0))
	var site: Dictionary = {
		"landmark_id": landmark_id,
		"name": String(lm.get("name", "中关村写字楼")),
		"zone_type": String(lm.get("zone_type", "mixed")),
		"col": int(lm.get("col", 10)),
		"row": int(lm.get("row", 10)),
		"mode": "rent",
		"role": role,
		"level": 1,
		"monthly_rent": monthly_rent,
		"deposit": deposit,
		"leased_turn": state.turn_index,
		"staff_capacity": int(lm.get("staff_capacity", 16)),
		"store_capacity": int(lm.get("store_capacity", 90)) if role == "store" else (hq_store_capacity_for_level(lm, 1) if role == "hq" else 0),
		"rd_speed_bonus": (0.20 if String(lm.get("zone_type", "")) == "rd_office" else 0.16) if role == "lab" else 0.0,
		"factory_capacity": maxi(420, base_fcap) if role == "factory" else 0,
	}
	state.owned_sites.append(site)
	if role == "factory":
		ProgressionSim.unlock_feature(state, "factory")
	elif role == "lab":
		ProgressionSim.unlock_feature(state, "research")
	if not state.leased_rep_awarded.has(lid_k_l):
		state.leased_rep_awarded[lid_k_l] = true
		state.add_reputation(2)
	refresh_office_tier(state)
	state.record_decision("expand_estate", String(site["name"]), "租入%s" % String(ROLE_LABELS.get(role, role)), {"landmark_id": landmark_id, "role": role, "cost": deposit, "rent": monthly_rent})
	var co_tip: String = (" · 与【%s】同楼合租" % co_rival_nm) if not co_rival_nm.is_empty() else ""
	return {"ok": true, "msg": "成功租入 %s（%s%s），支付可退押金 ¥%d（月租 ¥%d 将于月末结算，可继续扩建楼层）。" % [site["name"], ROLE_LABELS.get(role, role), co_tip, deposit, monthly_rent], "site": site}


static func buy_landmark(state: GameState, data: DataLoader, landmark_id: int, role: String = "hq") -> Dictionary:
	if not data.landmarks_by_id.has(landmark_id):
		return {"ok": false, "msg": "未找到该中关村大楼。"}
	var lm: Dictionary = data.landmarks_by_id[landmark_id]
	if is_vacant_plot(lm):
		return {"ok": false, "msg": "【%s】属于待拍储备空地，请使用【拍地囤地】或【拍地并开工自建】。" % String(lm.get("name", ""))}
	if not is_landmark_open(lm, state.year):
		return {"ok": false, "msg": "【%s】目前仍在规划建设中（预计 %d 年竣工招商），暂不可购置！" % [String(lm.get("name", "")), int(lm.get("open_year", 1987))]}
	var eff_role: String = role
	var allowed_b: Array = allowed_roles_for_landmark(lm)
	if not allowed_b.has(eff_role):
		eff_role = String(allowed_b[0]) if not allowed_b.is_empty() else "hq"
	var buy_price: int = effective_buy_price(lm, state.year, state.month)
	var base_buy_ref: int = current_buy_price(lm, state.year)
	if state.cash < buy_price:
		return {"ok": false, "msg": "现金不足，按 %d 年中关村市价购置该大楼需要 ¥%d。" % [state.year, buy_price]}
	var cyc_save_note: String = "（逆周期抄底省 %s）" % ThemeFactory.fmt_compact_money(base_buy_ref - buy_price) if buy_price < base_buy_ref else ""
	var existing: Dictionary = get_site_by_landmark(state, landmark_id)
	if not existing.is_empty() and String(existing.get("mode", "")) == "owned":
		return {"ok": false, "msg": "您已拥有该大楼产权。"}
	state.cash -= buy_price
	state.record_ledger("investing_out", buy_price)
	var evicted_msg: String = ""
	var lid_key: String = str(landmark_id)
	var rep_sum: float = 0.0
	if state.rival_sites.has(lid_key):
		var ev_rv: Dictionary = state.rival_sites[lid_key]
		state.rival_sites.erase(lid_key)
		RivalrySim.adjust_rival_relation(state, int(ev_rv.get("rival_id", -1)), -25)
		state.add_reputation(3)
		rep_sum += state.rep_last_delta
		evicted_msg = "，同步清空原入驻友商【%s】（双方关系 -25）并额外获得声望 %s" % [String(ev_rv.get("rival_name", "友商")), GameState.fmt_rep_delta(state.rep_last_delta)]
	if not existing.is_empty():
		var was_lv: int = int(existing.get("level", 1))
		var refund_dep: int = int(existing.get("deposit", 0))
		if refund_dep > 0:
			state.cash += refund_dep
			state.record_ledger("investing_in", refund_dep)
			existing["deposit"] = 0
		existing["mode"] = "owned"
		existing["monthly_rent"] = 0
		state.record_owned_landmark(landmark_id)
		if was_lv < 2:
			existing["level"] = 2
			existing["staff_capacity"] = int(existing.get("staff_capacity", 16)) + 8
			var ex_r: String = String(existing.get("role", "hq"))
			if ex_r == "store" or ex_r == "hq":
				var buy_gain: int = maxi(13, int(round(effective_upgrade_base_cap(lm, ex_r) * (0.25 if ex_r == "store" else 0.15))))
				existing["store_capacity"] = int(existing.get("store_capacity", 65)) + buy_gain
			elif ex_r == "lab":
				existing["rd_speed_bonus"] = float(existing.get("rd_speed_bonus", 0.16)) + 0.12
			elif ex_r == "factory":
				existing["factory_capacity"] = int(round(float(int(existing.get("factory_capacity", 420))) * 1.25))
		var buy_rep_k1: String = "buy:%d" % landmark_id
		if not state.leased_rep_awarded.has(buy_rep_k1):
			state.leased_rep_awarded[buy_rep_k1] = true
			state.add_reputation(8)
			rep_sum += state.rep_last_delta
		refresh_office_tier(state)
		state.record_decision("expand_estate", String(existing["name"]), "买断产权", {"landmark_id": landmark_id, "role": String(existing.get("role", "hq")), "cost": buy_price, "rent": 0})
		state.add_chronicle("置业地标", "全款买断【%s】整栋产权（成交价 %s），从此免缴月租！" % [String(existing["name"]), ThemeFactory.fmt_compact_money(buy_price)])
		var dep_note: String = "（同步退还租赁押金 ¥%d）" % refund_dep if refund_dep > 0 else ""
		var rep_txt1: String = ("，声望 %s" % GameState.fmt_rep_delta(rep_sum)) if not is_zero_approx(rep_sum) else ""
		return {"ok": true, "msg": "成功买断 %s 产权%s%s，今后免缴月租并升级至 Lv.%d%s%s！" % [String(existing["name"]), dep_note, cyc_save_note, int(existing["level"]), rep_txt1, evicted_msg], "site": existing}
	var base_fc: int = int(lm.get("factory_capacity", 0))
	var site: Dictionary = {
		"landmark_id": landmark_id,
		"name": String(lm.get("name", "中关村大楼")),
		"zone_type": String(lm.get("zone_type", "mixed")),
		"col": int(lm.get("col", 10)),
		"row": int(lm.get("row", 10)),
		"mode": "owned",
		"role": eff_role,
		"level": 2,
		"monthly_rent": 0,
		"staff_capacity": int(lm.get("staff_capacity", 24)) + 8,
		"store_capacity": int(lm.get("store_capacity", 120)) if eff_role == "store" else (hq_store_capacity_for_level(lm, 2) if eff_role == "hq" else 0),
		"rd_speed_bonus": 0.25 if eff_role == "lab" else 0.0,
		"factory_capacity": maxi(560, int(round(float(base_fc) * 1.25))) if eff_role == "factory" else 0,
	}
	state.owned_sites.append(site)
	state.record_owned_landmark(landmark_id)
	if eff_role == "factory":
		ProgressionSim.unlock_feature(state, "factory")
	elif eff_role == "lab":
		ProgressionSim.unlock_feature(state, "research")
	var buy_rep_k2: String = "buy:%d" % landmark_id
	if not state.leased_rep_awarded.has(buy_rep_k2):
		state.leased_rep_awarded[buy_rep_k2] = true
		state.add_reputation(8)
		rep_sum += state.rep_last_delta
	refresh_office_tier(state)
	state.record_decision("expand_estate", String(site["name"]), "全款购入地标", {"landmark_id": landmark_id, "role": eff_role, "cost": buy_price, "rent": 0})
	state.add_chronicle("置业地标", "全款购入【%s】整栋产权（成交价 %s）作为企业自有资产！" % [String(site["name"]), ThemeFactory.fmt_compact_money(buy_price)])
	var rep_txt2: String = ("，声望 %s" % GameState.fmt_rep_delta(rep_sum)) if not is_zero_approx(rep_sum) else ""
	return {"ok": true, "msg": "成功购置 %s%s%s%s！" % [String(site["name"]), cyc_save_note, rep_txt2, evicted_msg], "site": site}


static func buy_vacant_land(state: GameState, data: DataLoader, landmark_id: int) -> Dictionary:
	if not data.landmarks_by_id.has(landmark_id):
		return {"ok": false, "msg": "未找到该储备地块。"}
	var lm: Dictionary = data.landmarks_by_id[landmark_id]
	if not is_vacant_plot(lm):
		return {"ok": false, "msg": "该地标为现成大厦，请使用买断或租赁功能。"}
	if not is_landmark_open(lm, state.year):
		return {"ok": false, "msg": "【%s】将于 %d 年正式挂牌出让，敬请期待！" % [String(lm.get("name", "")), int(lm.get("open_year", 1986))]}
	if not get_site_by_landmark(state, landmark_id).is_empty():
		return {"ok": false, "msg": "您已拥有该地块产权，可直接开工自建大楼！"}
	var land_price: int = effective_buy_price(lm, state.year, state.month)
	var base_land_ref: int = current_buy_price(lm, state.year)
	if state.cash < land_price:
		return {"ok": false, "msg": "现金不足，%d 年拍下【%s】需 %s。" % [state.year, String(lm.get("name", "")), ThemeFactory.fmt_compact_money(land_price)]}
	var land_cyc_note: String = "，逆周期抄底省 %s" % ThemeFactory.fmt_compact_money(base_land_ref - land_price) if land_price < base_land_ref else ""
	state.cash -= land_price
	state.record_ledger("investing_out", land_price)
	var site: Dictionary = {
		"landmark_id": landmark_id,
		"name": String(lm.get("name", "中关村储备地")),
		"zone_type": String(lm.get("zone_type", "mixed")),
		"col": int(lm.get("col", 10)),
		"row": int(lm.get("row", 10)),
		"mode": "land_only",
		"role": "land",
		"level": 0,
		"monthly_rent": 0,
		"staff_capacity": 0,
		"store_capacity": 0,
		"rd_speed_bonus": 0.0,
		"factory_capacity": 0,
		"is_vacant_plot": true,
		"bought_turn": state.turn_index,
	}
	state.owned_sites.append(site)
	var land_rep_k: String = "buy:%d" % landmark_id
	var land_rep_txt: String = ""
	if not state.leased_rep_awarded.has(land_rep_k):
		state.leased_rep_awarded[land_rep_k] = true
		state.add_reputation(4)
		land_rep_txt = "，声望 %s" % GameState.fmt_rep_delta(state.rep_last_delta)
	refresh_office_tier(state)
	return {"ok": true, "msg": "成功拍下【%s】土地产权（%s%s，免月租且逐年升值）%s！随时可开工建楼。" % [site["name"], ThemeFactory.fmt_compact_money(land_price), land_cyc_note, land_rep_txt], "site": site}


static func develop_vacant_land(state: GameState, data: DataLoader, landmark_id: int, role: String = "hq", rush: bool = false) -> Dictionary:
	if not data.landmarks_by_id.has(landmark_id):
		return {"ok": false, "msg": "未找到该储备地块。"}
	var lm: Dictionary = data.landmarks_by_id[landmark_id]
	if not is_vacant_plot(lm):
		return buy_landmark(state, data, landmark_id, role)
	if not is_landmark_open(lm, state.year):
		return {"ok": false, "msg": "【%s】将于 %d 年正式挂牌出让！" % [String(lm.get("name", "")), int(lm.get("open_year", 1986))]}
	var allowed: Array = allowed_roles_for_landmark(lm)
	var eff_role: String = role if allowed.has(role) else (String(allowed[0]) if not allowed.is_empty() else "hq")
	var existing: Dictionary = get_site_by_landmark(state, landmark_id)
	if not existing.is_empty() and String(existing.get("mode", "")) == "owned":
		return {"ok": false, "msg": "该地块已完成自建大楼，可直接升级扩建或对外招租。"}
	if not existing.is_empty() and String(existing.get("mode", "")) == "constructing":
		return {"ok": false, "msg": "该地块正在火热施工中（剩余 %d 个月竣工），可点击赶工提速。" % int(existing.get("build_months_left", 1))}

	var build_cost: int = current_build_cost(lm, state.year, rush)
	var land_price: int = 0 if not existing.is_empty() else effective_buy_price(lm, state.year, state.month)
	var total_cost: int = land_price + build_cost
	if state.cash < total_cost:
		return {"ok": false, "msg": "资金不足，需 %s（%s）。" % [ThemeFactory.fmt_compact_money(total_cost), "施工造价" if land_price == 0 else "拍地+建楼"]}
	state.cash -= total_cost
	state.record_ledger("investing_out", total_cost)

	var months_total: int = construction_months_for(eff_role, rush)
	var role_title: String = String(ROLE_LABELS.get(eff_role, "大厦"))
	var built_name: String = "%s·%s" % [String(lm.get("name", "自建地标")).replace("储备地", "").replace("空地", "").replace("地王", "未来城"), role_title]
	var rep_total: int = 6 if land_price == 0 else 10

	if not existing.is_empty():
		existing["name"] = String(lm.get("name", "自建工地"))
		existing["mode"] = "constructing"
		existing["role"] = "land"
		existing["target_role"] = eff_role
		existing["target_name"] = built_name
		existing["build_months_total"] = months_total
		existing["build_months_left"] = months_total
		existing["build_rush"] = rush
		existing["build_rep_gain"] = maxi(2, rep_total - 2)
		existing["level"] = 0
		existing["monthly_rent"] = 0
		existing["staff_capacity"] = 0
		existing["store_capacity"] = 0
		existing["rd_speed_bonus"] = 0.0
		existing["factory_capacity"] = 0
	else:
		existing = {
			"landmark_id": landmark_id,
			"name": String(lm.get("name", "自建工地")),
			"zone_type": String(lm.get("zone_type", "mixed")),
			"col": int(lm.get("col", 10)),
			"row": int(lm.get("row", 10)),
			"mode": "constructing",
			"role": "land",
			"target_role": eff_role,
			"target_name": built_name,
			"build_months_total": months_total,
			"build_months_left": months_total,
			"build_rush": rush,
			"build_rep_gain": maxi(2, rep_total - 2),
			"level": 0,
			"monthly_rent": 0,
			"staff_capacity": 0,
			"store_capacity": 0,
			"rd_speed_bonus": 0.0,
			"factory_capacity": 0,
			"is_vacant_plot": true,
		}
		state.owned_sites.append(existing)

	state.add_reputation(2)
	var rush_note: String = "（赶工提速）" if rush else ""
	state.add_chronicle("破土动工", "在【%s】破土开建自有【%s】，预计 %d 个月后竣工%s！" % [String(lm.get("name", "")), built_name, months_total, rush_note])
	return {
		"ok": true,
		"msg": "破土动工！已在【%s】开工建设【%s】（投入 %s · 预计 %d 个月竣工%s · 声望 %s）！" % [
			String(lm.get("name", "")), built_name, ThemeFactory.fmt_compact_money(total_cost), months_total, rush_note, GameState.fmt_rep_delta(state.rep_last_delta)
		],
		"site": existing,
	}


static func rush_constructing_site(state: GameState, data: DataLoader, landmark_id: int) -> Dictionary:
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty() or String(site.get("mode", "")) != "constructing":
		return {"ok": false, "msg": "该地块当前不在施工状态。"}
	if bool(site.get("build_rush", false)):
		return {"ok": false, "msg": "该工程已开启三班倒赶工模式，无法重复加速。"}
	var rem: int = int(site.get("build_months_left", 1))
	if rem <= 1:
		return {"ok": false, "msg": "工程下个月即将封顶竣工，无需再追加赶工费。"}
	var lm: Dictionary = data.landmarks_by_id.get(landmark_id, {})
	var rush_fee: int = maxi(10000, current_build_cost(lm, state.year, true) - current_build_cost(lm, state.year, false))
	if state.cash < rush_fee:
		return {"ok": false, "msg": "追加赶工工程款需 %s，现金不足。" % ThemeFactory.fmt_compact_money(rush_fee)}
	state.cash -= rush_fee
	state.record_ledger("investing_out", rush_fee)
	var saved_m: int = maxi(1, int(floor(float(rem) * 0.35)))
	site["build_rush"] = true
	site["build_months_left"] = maxi(1, rem - saved_m)
	return {
		"ok": true,
		"msg": "已投入赶工款 %s，【%s】三班倒提速，工期缩短 %d 个月（剩余 %d 个月竣工）！" % [
			ThemeFactory.fmt_compact_money(rush_fee), String(site.get("target_name", "自建大楼")), saved_m, int(site["build_months_left"])
		],
	}


static func settle_monthly_construction(state: GameState, data: DataLoader, events: Array) -> void:
	if state == null or data == null:
		return
	var finished_any: bool = false
	for s in state.owned_sites:
		if String(s.get("mode", "")) != "constructing":
			continue
		var rem: int = int(s.get("build_months_left", 1)) - 1
		s["build_months_left"] = maxi(0, rem)
		if rem > 0:
			continue
		var lid: int = int(s.get("landmark_id", -1))
		var lm: Dictionary = data.landmarks_by_id.get(lid, {})
		var eff_role: String = String(s.get("target_role", "hq"))
		var built_name: String = String(s.get("target_name", "%s·大厦" % String(lm.get("name", "自建地标"))))
		var base_fc: int = int(lm.get("factory_capacity", 0))
		s["name"] = built_name
		s["mode"] = "owned"
		s["role"] = eff_role
		state.record_owned_landmark(lid)
		s["level"] = 2
		s["monthly_rent"] = 0
		s["staff_capacity"] = int(lm.get("staff_capacity", 90)) + 10
		s["store_capacity"] = int(lm.get("store_capacity", 220)) if eff_role == "store" else (hq_store_capacity_for_level(lm, 2, true) if eff_role == "hq" else 0)
		s["rd_speed_bonus"] = 0.28 if eff_role == "lab" else 0.0
		s["factory_capacity"] = maxi(640, base_fc) if eff_role == "factory" else 0
		if not s.has("tenants"):
			s["tenants"] = []
		var rep_add: int = int(s.get("build_rep_gain", 6))
		state.add_reputation(rep_add)
		var rep_str: String = GameState.fmt_rep_delta(state.rep_last_delta)
		s.erase("target_role")
		s.erase("target_name")
		s.erase("build_months_total")
		s.erase("build_months_left")
		s.erase("build_rush")
		s.erase("build_rep_gain")
		if eff_role == "factory":
			ProgressionSim.unlock_feature(state, "factory")
		elif eff_role == "lab":
			ProgressionSim.unlock_feature(state, "research")
		state.add_chronicle("大楼竣工", "自建【%s】盛大封顶竣工并投入使用，富余楼层现已开放对外招租！" % built_name)
		events.append({
			"type": "building_completed",
			"room": "mgmt",
			"title": "自建大楼盛大竣工！",
			"text": "【%s】圆满封顶交付（永久免租，声望 %s），现已投入运营并开放富余楼层对外招租！" % [built_name, rep_str],
		})
		finished_any = true
	if finished_any:
		refresh_office_tier(state)


static func current_upgrade_cost(state: GameState, cur_lvl: int, lm: Dictionary = {}, role: String = "") -> int:
	# 扩建费用随真实容量增量缩放：科研/制造地标设为总部时回退 85 基础吞吐基准，避免 0 容量地标扩建失效。
	var base_cap: float = effective_upgrade_base_cap(lm, role)
	var increment: float = base_cap * 0.25 if role == "store" else (base_cap * 0.15 if role == "hq" else 85.0)
	var capacity_price_mult: float = maxf(0.20, increment / 85.0)
	var raw_u: float = float(15000 * maxi(1, cur_lvl)) * era_construction_mult(state.year) * capacity_price_mult
	var step_u: float = 10000.0 if raw_u >= 200000.0 else 1000.0
	return int(round(raw_u / step_u)) * int(step_u)


static func upgrade_site(state: GameState, landmark_id: int, data: DataLoader = null) -> Dictionary:
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty():
		return {"ok": false, "msg": "尚未入驻该大楼。"}
	if String(site.get("mode", "")) == "land_only":
		return {"ok": false, "msg": "该地块尚未开工建楼，请先选择建筑用途开工建设！"}
	if String(site.get("mode", "")) == "constructing":
		return {"ok": false, "msg": "该大楼正在施工建设中（剩余 %d 个月），竣工后即可扩建升级。" % int(site.get("build_months_left", 1))}
	var cur_lvl: int = int(site.get("level", 1))
	if cur_lvl >= 5:
		return {"ok": false, "msg": "该网点已达到最高 5 级规模。"}
	var role: String = String(site.get("role", "hq"))
	data = _data_or_default(data)
	var lm: Dictionary = data.landmarks_by_id.get(landmark_id, {})
	var cost: int = current_upgrade_cost(state, cur_lvl, lm, role)
	if state.cash < cost:
		return {"ok": false, "msg": "扩建装修费用需 ¥%d，现金不足。" % cost}
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	site["level"] = cur_lvl + 1
	site["staff_capacity"] = int(site.get("staff_capacity", 16)) + 8
	if role == "store" or role == "hq":
		var base_cap: float = effective_upgrade_base_cap(lm, role)
		var cap_gain: int = maxi(1, int(round(base_cap * (0.25 if role == "store" else 0.15))))
		site["store_capacity"] = int(site.get("store_capacity", 65)) + cap_gain
	if role == "lab":
		site["rd_speed_bonus"] = float(site.get("rd_speed_bonus", 0.16)) + 0.12
	if role == "factory":
		site["factory_capacity"] = int(site.get("factory_capacity", 360)) + 260
	if String(site.get("mode", "rent")) == "rent":
		site["monthly_rent"] = int(round(float(site.get("monthly_rent", 2000)) * 1.25))
	state.add_reputation(2)
	refresh_office_tier(state)
	var slot_tip: String = "、代理柜位 +2" if role == "store" else ("、代理柜位 +1" if role == "hq" else "")
	return {"ok": true, "msg": "%s 已扩建至 Lv.%d，产能、工位%s全面提升！" % [String(site["name"]), int(site["level"]), slot_tip]}


static func terminate_lease(state: GameState, landmark_id: int) -> Dictionary:
	if state.owned_sites.size() <= 1:
		return {"ok": false, "msg": "这是公司唯一的总部办公据点，无法退租。"}
	for i in range(state.owned_sites.size()):
		var s: Dictionary = state.owned_sites[i]
		if int(s.get("landmark_id", -1)) != landmark_id:
			continue
		if String(s.get("mode", "rent")) != "rent":
			return {"ok": false, "msg": "该大楼为自有产权，无需退租。"}
		if String(s.get("role", "")) == "hq" and sites_by_role(state, "hq").size() <= 1:
			return {"ok": false, "msg": "公司总部主址不可直接退租。"}
		var cap_after: int = total_staff_capacity(state) - int(s.get("staff_capacity", 0))
		if state.staff.size() > cap_after:
			return {"ok": false, "msg": "退租后剩余工位（%d）不足以容纳现有 %d 名员工，请先扩建其他据点或精简团队。" % [cap_after, state.staff.size()]}
		var deposit: int = int(s.get("deposit", int(s.get("monthly_rent", 0))))
		var held_months: int = state.turn_index - int(s.get("leased_turn", -99))
		var early_breach: bool = held_months < 3
		var penalty: int = (deposit / 2) if early_breach else 0
		var refund: int = deposit - penalty
		var nm: String = String(s.get("name", "写字楼"))
		state.owned_sites.remove_at(i)
		state.cash += refund
		state.record_ledger("investing_in", refund)
		# 退租属于资产处置：档位按剩余据点与现金重算（提前解约的惩罚仍由押金违约金承担）
		refresh_office_tier(state)
		if early_breach:
			return {"ok": true, "msg": "已提前解约【%s】（租期未满 3 个月扣 50%% 违约金 ¥%d），退还剩余押金 ¥%d。" % [nm, penalty, refund], "refund": refund, "penalty": penalty}
		return {"ok": true, "msg": "已办结【%s】退租解约，全额退还押金 ¥%d，月度固定租金压力已减轻。" % [nm, refund], "refund": refund, "penalty": 0}
	return {"ok": false, "msg": "未找到该在租写字楼。"}


static func total_monthly_rent(state: GameState) -> int:
	var total: int = 0
	for s in state.owned_sites:
		if String(s.get("mode", "rent")) == "rent":
			total += int(s.get("monthly_rent", 0))
	return total


static func total_staff_capacity(state: GameState) -> int:
	var cap: int = 6 + int(office_tier_bonuses(state).get("extra_seats", 0))
	for s in state.owned_sites:
		cap += int(s.get("staff_capacity", 0))
	return cap


static func total_store_capacity(state: GameState) -> int:
	var cap: int = 0
	for s in state.owned_sites:
		cap += int(s.get("store_capacity", 0))
	var fac_extra: int = int(facility_bonuses(state).get("extra_store_capacity", 0))
	var base_cap: int = maxi(65, cap) + fac_extra
	var era_b: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	return int(round(float(base_cap) * era_capacity_scale(state.year) * float(era_b.get("store_cap_mult", 1.0))))


static func total_rd_bonus(state: GameState) -> float:
	var bonus: float = minf(GameState.RD_BONUS_CAP, state.rd_bonus) + float(facility_bonuses(state).get("rd_speed_bonus", 0.0))
	for s in state.owned_sites:
		bonus += float(s.get("rd_speed_bonus", 0.0))
	return minf(0.85, bonus)


static func estimate_repurpose_cost(state: GameState) -> int:
	return _round_estate_money(30000.0 * era_construction_mult(state.year))


static func estimate_sale_price(lm: Dictionary, mode: String, year: int, month: int = 6) -> int:
	# 以当期含宏观周期折价的实付买价为基准再乘 0.85，杜绝寒冬期同回合买低卖高套利
	var mkt_val: int = effective_buy_price(lm, year, month) if not lm.is_empty() else _round_estate_money(1200000.0 * era_property_multiplier(year) * float(macro_cycle_info(year, month).get("property_mult", 1.0)))
	if mode == "owned" and is_vacant_plot(lm):
		mkt_val += int(round(float(current_build_cost(lm, year)) * 0.80))
	elif mode == "constructing":
		mkt_val += int(round(float(current_build_cost(lm, year)) * 0.50))
	return _round_estate_money(float(mkt_val) * 0.85)


static func repurpose_owned_site(state: GameState, data: DataLoader, landmark_id: int, new_role: String) -> Dictionary:
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty():
		return {"ok": false, "msg": "未持有该地标物业。"}
	if String(site.get("mode", "")) != "owned":
		return {"ok": false, "msg": "仅自有产权大楼支持业态改造，租赁楼请先买断或退租。"}
	var cur_role: String = String(site.get("role", "hq"))
	if cur_role == new_role:
		return {"ok": false, "msg": "当前已是该业态，无需重复改造。"}
	if cur_role == "hq" and new_role != "hq" and sites_by_role(state, "hq").size() <= 1:
		return {"ok": false, "msg": "这是公司唯一总部主址，不可改作其他业态（请先将另一处物业设为总部）。"}
	var lm: Dictionary = data.landmarks_by_id.get(landmark_id, {})
	var allowed: Array = allowed_roles_for_landmark(lm) if not lm.is_empty() else ["store", "lab", "hq"]
	if not allowed.has(new_role):
		return {"ok": false, "msg": "该地块规划不允许改造为【%s】。" % String(ROLE_LABELS.get(new_role, new_role))}
	var cost: int = estimate_repurpose_cost(state)
	if state.cash < cost:
		return {"ok": false, "msg": "业态装修改造费需 ¥%d，现金不足。" % cost}
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	var lvl: int = maxi(2, int(site.get("level", 2)))
	site["role"] = new_role
	var base_site_cap: float = effective_upgrade_base_cap(lm, new_role)
	site["store_capacity"] = int(round(base_site_cap * (1.0 + float(lvl - 2) * 0.25))) if new_role == "store" else (hq_store_capacity_for_level(lm, lvl, bool(site.get("is_vacant_plot", false))) if new_role == "hq" else 0)
	site["rd_speed_bonus"] = (0.25 + float(lvl - 2) * 0.12) if new_role == "lab" else 0.0
	var base_fc: int = int(lm.get("factory_capacity", 480))
	site["factory_capacity"] = (maxi(560, int(round(float(base_fc) * 1.25))) + (lvl - 2) * 260) if new_role == "factory" else 0
	if new_role != "store" and new_role != "hq":
		site.erase("manager_talent_id")
	if new_role == "factory":
		ProgressionSim.unlock_feature(state, "factory")
	elif new_role == "lab":
		ProgressionSim.unlock_feature(state, "research")
	return {"ok": true, "msg": "【%s】已成功改造为【%s】（费用 ¥%d），产能与功能即时生效！" % [String(site["name"]), String(ROLE_LABELS.get(new_role, new_role)), cost]}


static func sell_owned_site(state: GameState, data: DataLoader, landmark_id: int) -> Dictionary:
	if state.owned_sites.size() <= 1:
		return {"ok": false, "msg": "这是公司唯一据点，无法出售。"}
	for i in range(state.owned_sites.size()):
		var s: Dictionary = state.owned_sites[i]
		if int(s.get("landmark_id", -1)) != landmark_id:
			continue
		if String(s.get("mode", "")) == "rent":
			return {"ok": false, "msg": "在租物业请使用退租解约。"}
		if String(s.get("role", "")) == "hq" and sites_by_role(state, "hq").size() <= 1:
			return {"ok": false, "msg": "公司总部主址不可出售。"}
		var cap_after: int = total_staff_capacity(state) - int(s.get("staff_capacity", 0))
		if state.staff.size() > cap_after:
			return {"ok": false, "msg": "出售后剩余工位（%d）不足以容纳现有 %d 名员工。" % [cap_after, state.staff.size()]}
		var lm: Dictionary = data.landmarks_by_id.get(landmark_id, {})
		var sale_price: int = estimate_sale_price(lm, String(s.get("mode", "")), state.year, state.month)
		var nm: String = String(s.get("name", "物业"))
		state.owned_sites.remove_at(i)
		state.cash += sale_price
		state.record_ledger("investing_in", sale_price)
		refresh_office_tier(state)
		return {"ok": true, "msg": "已挂牌售出【%s】，变现回笼资金 ¥%d！" % [nm, sale_price], "payout": sale_price}
	return {"ok": false, "msg": "未找到该自有物业。"}


static func emergency_liquidation_plan(state: GameState, data: DataLoader, target_cash: int, sale_factor: float = 0.80) -> Dictionary:
	# A3-b M8 单源预览：先按现价 -3% 清仓非自有股票，再按估值从低到高变卖非唯一总部自有物业（到账 estimate_sale_price * sale_factor）
	var eff_data: DataLoader = resolve_data(data)
	var needed: int = maxi(0, target_cash - state.cash)
	var planned_stocks: Array = []
	var planned_sites: Array = []
	var proceeds: int = 0
	if needed <= 0:
		return {
			"sites": planned_sites,
			"stocks": planned_stocks,
			"proceeds": 0,
			"needed": 0,
			"after_cash": state.cash,
			"sale_factor": sale_factor,
			"target_cash": target_cash,
		}

	# 1. 优先清仓非自有股票（现价 -3%）
	var stock_cands: Array = []
	for st_raw in state.stocks:
		var st: Dictionary = st_raw as Dictionary
		var sid: int = int(st.get("id", -1))
		if bool(st.get("is_player", false)) or sid == 999:
			continue
		var held: int = int(st.get("held_shares", 0))
		if held <= 0:
			continue
		var price: float = maxf(0.01, float(st.get("price", 10.0)))
		var sell_price: float = price * 0.97
		var net_recv: int = maxi(0, int(floor(sell_price * float(held))))
		if net_recv <= 0:
			continue
		stock_cands.append({
			"stock_id": sid,
			"code": String(st.get("code", "")),
			"name": String(st.get("name", "股票")),
			"shares": held,
			"unit_price": sell_price,
			"proceeds": net_recv,
		})
	stock_cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: int = int(a.get("proceeds", 0))
		var pb: int = int(b.get("proceeds", 0))
		if pa != pb:
			return pa < pb
		return int(a.get("stock_id", -1)) < int(b.get("stock_id", -1))
	)
	for sc_raw in stock_cands:
		if state.cash + proceeds >= target_cash:
			break
		var sc: Dictionary = sc_raw as Dictionary
		planned_stocks.append(sc)
		proceeds += int(sc.get("proceeds", 0))

	# 2. 若股票清仓后仍不足，按估值从低到高变卖非唯一总部自有物业（含 land_only / constructing / owned）
	if state.cash + proceeds < target_cash:
		var site_cands: Array = []
		for s_raw in state.owned_sites:
			var s: Dictionary = s_raw as Dictionary
			var mode: String = String(s.get("mode", "rent"))
			if mode not in ["owned", "land_only", "constructing"]:
				continue
			var lid: int = int(s.get("landmark_id", -1))
			var lm: Dictionary = eff_data.landmarks_by_id.get(lid, {}) if eff_data != null else {}
			var market_val: int = site_market_value(lm, mode, state.year)
			var base_sale: int = estimate_sale_price(lm, mode, state.year, state.month)
			var payout: int = maxi(0, int(round(float(base_sale) * sale_factor)))
			if payout <= 0:
				continue
			site_cands.append({
				"landmark_id": lid,
				"name": String(s.get("name", "自有物业")),
				"mode": mode,
				"role": String(s.get("role", "")),
				"market_value": market_val,
				"base_sale_price": base_sale,
				"payout": payout,
			})
		site_cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var va: int = int(a.get("market_value", 0))
			var vb: int = int(b.get("market_value", 0))
			if va != vb:
				return va < vb
			return int(a.get("landmark_id", -1)) < int(b.get("landmark_id", -1))
		)
		var remaining_sites: int = state.owned_sites.size()
		var remaining_hqs: int = sites_by_role(state, "hq").size()
		for sc_site_raw in site_cands:
			if state.cash + proceeds >= target_cash:
				break
			var sc_site: Dictionary = sc_site_raw as Dictionary
			if remaining_sites <= 1:
				continue
			var s_mode: String = String(sc_site.get("mode", ""))
			var s_role: String = String(sc_site.get("role", ""))
			var is_active_hq: bool = (not is_site_inactive(s_mode)) and s_role == "hq"
			if is_active_hq and remaining_hqs <= 1:
				continue
			planned_sites.append(sc_site)
			proceeds += int(sc_site.get("payout", 0))
			remaining_sites -= 1
			if is_active_hq:
				remaining_hqs -= 1

	return {
		"sites": planned_sites,
		"stocks": planned_stocks,
		"proceeds": proceeds,
		"needed": needed,
		"after_cash": state.cash + proceeds,
		"sale_factor": sale_factor,
		"target_cash": target_cash,
	}


static func execute_emergency_liquidation(state: GameState, data: DataLoader, target_cash: int, sale_factor: float = 0.80) -> Dictionary:
	# 完全复用 emergency_liquidation_plan 执行真实清仓与变卖（不扣声望，由调用方按 Stage 1/2 口径扣减）
	var plan: Dictionary = emergency_liquidation_plan(state, data, target_cash, sale_factor)
	var sold_stocks: Array = []
	var sold_sites: Array = []
	var actual_proceeds: int = 0

	for sp_raw in (plan.get("stocks", []) as Array):
		var sp: Dictionary = sp_raw as Dictionary
		var sid: int = int(sp.get("stock_id", -1))
		var plan_shares: int = int(sp.get("shares", 0))
		if plan_shares <= 0:
			continue
		for st_raw in state.stocks:
			var st: Dictionary = st_raw as Dictionary
			if int(st.get("id", -1)) != sid:
				continue
			var held: int = int(st.get("held_shares", 0))
			var sell_n: int = mini(held, plan_shares)
			if sell_n <= 0:
				break
			var payout_st: int = int(sp.get("proceeds", 0)) if sell_n == plan_shares else maxi(0, int(floor(float(sp.get("unit_price", 0.0)) * float(sell_n))))
			var avg_c: float = float(st.get("avg_cost", 0.0))
			var pnl: int = payout_st - int(round(avg_c * float(sell_n)))
			state.cash += payout_st
			state.record_ledger("investing_in", payout_st)
			state.stock_realized_profit += pnl
			st["held_shares"] = held - sell_n
			if int(st.get("bought_this_turn_idx", -99)) == state.turn_index:
				st["bought_this_turn_shares"] = maxi(0, int(st.get("bought_this_turn_shares", 0)) - sell_n)
			if int(st["held_shares"]) == 0:
				st["avg_cost"] = 0.0
			actual_proceeds += payout_st
			sold_stocks.append({
				"stock_id": sid,
				"name": String(sp.get("name", "股票")),
				"shares": sell_n,
				"proceeds": payout_st,
			})
			break

	var removed_any_site: bool = false
	for site_p_raw in (plan.get("sites", []) as Array):
		var site_p: Dictionary = site_p_raw as Dictionary
		var lid: int = int(site_p.get("landmark_id", -1))
		var payout_s: int = int(site_p.get("payout", 0))
		for i in range(state.owned_sites.size()):
			var s_item: Dictionary = state.owned_sites[i] as Dictionary
			if int(s_item.get("landmark_id", -1)) == lid:
				state.owned_sites.remove_at(i)
				state.cash += payout_s
				state.record_ledger("investing_in", payout_s)
				actual_proceeds += payout_s
				removed_any_site = true
				sold_sites.append({
					"landmark_id": lid,
					"name": String(site_p.get("name", "自有物业")),
					"mode": String(site_p.get("mode", "")),
					"payout": payout_s,
				})
				break

	if removed_any_site:
		refresh_office_tier(state)
	if state.get("liquidity_crisis") != null:
		state.set("liquidity_crisis", {})

	var parts: Array[String] = []
	if not sold_stocks.is_empty():
		parts.append("清仓 %d 只股票" % sold_stocks.size())
	if not sold_sites.is_empty():
		var s_names: Array[String] = []
		for ss_raw in sold_sites.slice(0, 3):
			s_names.append("【%s】" % String((ss_raw as Dictionary).get("name", "物业")))
		parts.append("变卖 %s" % "、".join(s_names))
	var summary_txt: String = "、".join(parts) if not parts.is_empty() else "无可处置资产"
	if actual_proceeds > 0:
		state.add_chronicle("紧急变卖止血", "资金链告急之际紧急处置资产（%s），回笼现金 %s（处置后现金 %s）。" % [summary_txt, ThemeFactory.fmt_compact_money(actual_proceeds), ThemeFactory.fmt_compact_money(state.cash)])
	return {
		"ok": actual_proceeds > 0,
		"sites": sold_sites,
		"stocks": sold_stocks,
		"proceeds": actual_proceeds,
		"needed": int(plan.get("needed", 0)),
		"after_cash": state.cash,
		"msg": ("已完成紧急变卖（%s），回笼资金 %s，当前现金 %s。" % [summary_txt, ThemeFactory.fmt_compact_money(actual_proceeds), ThemeFactory.fmt_compact_money(state.cash)]) if actual_proceeds > 0 else "当前名下无可变卖的非总部自有资产或股票。",
	}


static func available_bridge_loan_cap(state: GameState, data: DataLoader, deficit: int, fixed_c: int) -> int:
	if state == null or state.challenge_mode == "no_loan":
		return 0
	var freeze_v: Variant = state.get("bridge_loan_freeze_until")
	if freeze_v != null and int(freeze_v) > state.turn_index:
		return 0
	var eff_data: DataLoader = resolve_data(data)
	var total_estate_value: int = int(state.asset_breakdown(eff_data).get("estate_value", 0))
	var free_collateral: int = maxi(0, int(floor(float(total_estate_value) * 0.50)) - maxi(0, state.debt))
	if free_collateral <= 0:
		return 0
	var want_loan: int = maxi(0, deficit) + maxi(0, fixed_c) * 3
	return mini(want_loan, free_collateral)


static func execute_bridge_loan(state: GameState, data: DataLoader, deficit: int, fixed_c: int) -> Dictionary:
	# A3-b M8 资产抵押过桥贷：冻结期内禁再贷，额度扣除未还负债防止资不抵债无限续借
	if state.challenge_mode == "no_loan":
		return {"ok": false, "amount": 0, "msg": "【零借贷纯净挑战】已开启：禁止申请抵押过桥贷，请改选紧急变卖资产。"}
	var freeze_v: Variant = state.get("bridge_loan_freeze_until")
	if freeze_v != null and int(freeze_v) > state.turn_index:
		return {"ok": false, "amount": 0, "msg": "尚处过桥贷冻结期内（还剩 %d 个月），无法重复申请抵押过桥贷。" % (int(freeze_v) - state.turn_index)}
	var loan_amt: int = available_bridge_loan_cap(state, data, deficit, fixed_c)
	if loan_amt <= 0:
		return {"ok": false, "amount": 0, "msg": "名下净抵押空间不足（已扣减现有未还负债），无法获批资产抵押过桥贷。"}
	state.cash += loan_amt
	state.add_debt(loan_amt, 0.016)
	state.record_ledger("financing_in", loan_amt)
	state.add_reputation(-4)
	var freeze_until: int = state.turn_index + 12
	if state.get("bridge_loan_freeze_until") != null:
		state.set("bridge_loan_freeze_until", freeze_until)
	if state.get("liquidity_crisis") != null:
		state.set("liquidity_crisis", {})
	state.add_chronicle("抵押过桥救命", "以名下不动产抵押获批过桥贷 %s（月息 1.6%% · 12 月期 · 声望 %s），暂缓资金链危机。" % [ThemeFactory.fmt_compact_money(loan_amt), GameState.fmt_rep_delta(state.rep_last_delta)])
	return {
		"ok": true,
		"amount": loan_amt,
		"monthly_rate": 0.016,
		"term_months": 12,
		"freeze_until": freeze_until,
		"after_cash": state.cash,
		"msg": "已获批资产抵押过桥贷 %s（月息 1.6%% · 12 月期 · 冻结新增银行授信 12 个月 · 声望 %s）。" % [ThemeFactory.fmt_compact_money(loan_amt), GameState.fmt_rep_delta(state.rep_last_delta)],
	}


static func total_factory_capacity(state: GameState) -> int:
	var cap: int = 0
	for s in state.owned_sites:
		cap += int(s.get("factory_capacity", 0))
	if cap <= 0:
		return 0
	var fac_mult: float = float(district_bonus_summary(state).get("factory_cap_mult", 1.0))
	# 工厂已接近既有产能契约，按 G1 前置检查保留独立自动化扩容曲线。
	return int(round(float(cap) * fac_mult * era_factory_capacity_scale(state.year)))


static func site_factory_capacity(state: GameState, base_cap: int) -> int:
	# 单座工厂的实际月产能：与 total_factory_capacity 同一公式（年代扩产曲线 × 风口区加成），供逐厂展示用
	var fac_mult: float = float(district_bonus_summary(state).get("factory_cap_mult", 1.0))
	return int(round(float(base_cap) * fac_mult * era_factory_capacity_scale(state.year)))


static func hardware_cost_multiplier(state: GameState) -> float:
	var fcap: int = 0
	for s in state.owned_sites:
		fcap += int(s.get("factory_capacity", 0))
	if fcap <= 0:
		return 1.0
	# 拥有自有生产基地可显著降低硬件生产成本；西区制造基地额外降本，扩产可阶梯压低至 -36%（0.64x）
	var dist_disc: float = float(district_bonus_summary(state).get("factory_extra_discount", 0.0))
	return clampf(0.86 - float(fcap) / 11000.0 - dist_disc, 0.64, 0.86)


static func office_tier_requirements(state: GameState) -> Dictionary:
	var has_owned: bool = false
	var built_cnt: int = 0
	for s in state.owned_sites:
		var m_s: String = String(s.get("mode", ""))
		if not is_site_inactive(m_s):
			built_cnt += 1
		if m_s == "owned":
			has_owned = true
	var ops_m: float = era_ops_mult(state.year)
	return {
		"built_cnt": built_cnt,
		"has_owned": has_owned,
		"tier2_cash": int(round(300000.0 * ops_m)),
		"tier3_cash": int(round(1000000.0 * ops_m)),
	}


static func refresh_office_tier(state: GameState, allow_downgrade: bool = true) -> void:
	# 档位必须实时反映当前资产与现金：默认允许降档。
	# 旧实现默认只升不降（maxi），导致卖光地产、花光现金后仍永久保留 Lv.3 的 +4 工位 / +4 代理位 / 忠诚护盾 / 招标加价。
	var req: Dictionary = office_tier_requirements(state)
	var has_owned: bool = bool(req["has_owned"])
	var built_cnt: int = int(req["built_cnt"])
	var target_tier: int = 1
	if has_owned or built_cnt >= 3 or state.cash >= int(req["tier3_cash"]):
		target_tier = 3
	elif built_cnt >= 2 or state.staff.size() >= 5 or state.cash >= int(req["tier2_cash"]):
		target_tier = 2
	if allow_downgrade:
		state.office_tier = target_tier
	else:
		state.office_tier = maxi(clampi(state.office_tier, 1, 3), target_tier)
