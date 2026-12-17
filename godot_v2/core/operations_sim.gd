class_name OperationsSim
extends RefCounted

# 自研基础工期倍率（让早期产品约 7–9 月、中后期大作约 9–14 月完成，告别 2–3 月速成刷爆市场）
const RD_BASE_MONTH_SCALE: float = 1.65

# 1996 DOS《中关村启示录》风格三档研发预算投入（省钱保命 / 标准平衡 / 重金冲神作）
const BUDGET_TIERS: Array = [
	{"tier": 0, "name": "精简省钱", "cost_mult": 0.75, "speed_mod": -0.12, "quality_mod": -4, "desc": "预算 0.75× · 速度 -12% · 品质 -4（现金吃紧保命试水）"},
	{"tier": 1, "name": "标准投入", "cost_mult": 1.00, "speed_mod": 0.00, "quality_mod": 0, "desc": "预算 1.00× · 标准工期与品质（均衡稳健）"},
	{"tier": 2, "name": "重金攻坚", "cost_mult": 1.55, "speed_mod": 0.18, "quality_mod": 5, "desc": "预算 1.55× · 速度 +18% · 品质 +5（冲击 90+ 一代神作）"},
]

# 现实科技企业三类自研工程技术路线（敏捷量产 / 均衡旗舰 / 底层硬核自主内核）
const RD_ROUTES: Array = [
	{"route": 0, "name": "实用量产", "cost_mult": 0.90, "speed_mod": 0.15, "quality_mod": -2, "unit_cost_mult": 0.88, "stock_mult": 1.20, "extra_life": 0, "patent_mult": 0.90, "desc": "预算 0.90× · 提速 +15% · 单件成本 -12% · 首销铺货 +20% · 品质 -2（快速抢占性价比市场）"},
	{"route": 1, "name": "均衡旗舰", "cost_mult": 1.00, "speed_mod": 0.00, "quality_mod": 0, "unit_cost_mult": 1.00, "stock_mult": 1.00, "extra_life": 0, "patent_mult": 1.00, "desc": "标准均衡工程架构，兼顾工期、良率与口碑"},
	{"route": 2, "name": "底层硬核", "cost_mult": 1.22, "speed_mod": -0.08, "quality_mod": 4, "unit_cost_mult": 1.05, "stock_mult": 0.95, "extra_life": 10, "patent_mult": 1.25, "desc": "预算 1.22× · 品质 +4 · 寿命 +10月 · 专利估值 +25% · 工期微延（深筑自主内核护城河）"},
]

# 在研项目三态工作节奏（玩家可在研发过程中实时切档权衡工期/品质/隐患）
const RD_WORK_PACES: Array = [
	{"pace": 0, "name": "精雕打磨", "speed_mod": -0.14, "bug_delta": -2, "quality_bonus": 3, "lead_loyalty": 0, "desc": "速度 -14% · 每月隐患 -2% · 成品品质 +3（细磨精品，冲刺 S 级神作）"},
	{"pace": 1, "name": "常规稳健", "speed_mod": 0.00, "bug_delta": 0, "quality_bonus": 0, "lead_loyalty": 0, "desc": "标准节奏，进度、隐患与品质均衡稳健"},
	{"pace": 2, "name": "冲刺赶工", "speed_mod": 0.24, "bug_delta": 3, "quality_bonus": -1, "lead_loyalty": -1, "desc": "速度 +24% · 每月隐患 +3% · 品质 -1 · 主程月忠诚 -1（抢先卡位旺季或压制竞品）"},
]

# 6 大跨时代公司级自研底层技术栈（永久增益后续全线自研产品与研发效率）
const TECH_PLATFORMS: Array = [
	{
		"id": "cjk_kernel",
		"name": "自主中文点阵与字库引擎",
		"unlock_year": 1984,
		"base_cost": 32000,
		"min_lab": 1,
		"min_tech": 58,
		"scope": "软件底座",
		"effect_short": "软件自研品质 +2 · 软件研发提速 +8%",
		"desc": "沉淀自主汉字编码、点阵压缩与高速打印驱动底层库，全面拔升公司全线软件产品的稳定性与开发效率。",
	},
	{
		"id": "cad_pcb",
		"name": "高速 PCB 与公版板卡架构",
		"unlock_year": 1986,
		"base_cost": 48000,
		"min_lab": 1,
		"min_tech": 64,
		"scope": "硬件底座",
		"effect_short": "硬件自研品质 +2 · 硬件单件生产成本 -6%",
		"desc": "建立标准化硬件原理图与模块化电路板公版体系，降低打板试制损耗并显著压缩自有硬件量产成本。",
	},
	{
		"id": "gui_sdk",
		"name": "跨品图形交互与统一 SDK",
		"unlock_year": 1992,
		"base_cost": 88000,
		"min_lab": 2,
		"min_tech": 70,
		"scope": "全线体验",
		"effect_short": "立项初始隐患 -4% · 自研新品首发热度 +8",
		"desc": "统一图形界面控件与硬件驱动接口规范，大幅减少联调缺陷，让每款自研新品一经发布即具家族辨识度。",
	},
	{
		"id": "net_protocol",
		"name": "高并发协议栈与加密安全内核",
		"unlock_year": 1998,
		"base_cost": 150000,
		"min_lab": 2,
		"min_tech": 75,
		"scope": "安全与专利",
		"effect_short": "软件盗版分流再减半 · 专利授权估值 +15%",
		"desc": "自研高并发传输协议与硬件级鉴权内核，构筑正版防线并大幅提升对外专利授权议价能力。",
	},
	{
		"id": "cloud_arch",
		"name": "分布式云架构与多端协同框架",
		"unlock_year": 2010,
		"base_cost": 260000,
		"min_lab": 3,
		"min_tech": 80,
		"scope": "云端演进",
		"effect_short": "全线研发提速 +10% · 自研寿命 +6 月",
		"desc": "打通分布式集群与多端持续演进架构，让全系软硬件产品持续迭代升级并显著拉长黄金销售周期。",
	},
	{
		"id": "ai_foundation",
		"name": "国产大模型与智算推理底座",
		"unlock_year": 2020,
		"base_cost": 460000,
		"min_lab": 3,
		"min_tech": 85,
		"scope": "智算旗舰",
		"effect_short": "全线自研品质 +3 · 自研旗舰溢价 +6%",
		"desc": "将自研多模态大模型与端侧加速算子注入全部软硬件产品线，成就中关村硬科技定价霸权。",
	},
]

# 6 大中关村跨品类黄金生态套装（对应两组互补品类均有现货自研在售即激活高额专属销量加成）
const PRODUCT_SUITES: Array = [
	{"id": "suite_cjk_office", "name": "汉字办公双璧", "groups": [[0], [11]], "group_labels": ["文字处理", "汉卡/激光照排"], "bonus": 0.14, "desc": "文字处理软件 + 自主汉卡/照排硬件联动，机关报社打包采购销量 +14%！"},
	{"id": "suite_enterprise", "name": "企服数智套件", "groups": [[1], [3, 5]], "group_labels": ["财务管理", "系统工具/工业系统"], "bonus": 0.14, "desc": "财务软件 + 系统/工业底层协同部署，企业级复购销量 +14%！"},
	{"id": "suite_media_pc", "name": "影音娱乐黄金组合", "groups": [[2, 4], [9, 10]], "group_labels": ["游戏/多媒体", "图形显卡/声网卡"], "bonus": 0.15, "desc": "热门文娱软件 + 自研显卡/声网卡捆绑装机，玩家口碑销量 +15%！"},
	{"id": "suite_pc_core", "name": "全栈整机硬件底座", "groups": [[15], [16, 8, 13]], "group_labels": ["工业主板", "微处理器/存储驱动"], "bonus": 0.16, "desc": "自主主板 + 国产 CPU/高速存储整机协同，硬件套装销量 +16%！"},
	{"id": "suite_mobile_net", "name": "移动互联双核生态", "groups": [[17], [18]], "group_labels": ["互联网服务", "智能手机"], "bonus": 0.16, "desc": "国民级互联网平台 + 自主智能手机预装闭环，双品销量 +16%！"},
	{"id": "suite_ai_cloud", "name": "国产智算全栈底座", "groups": [[19], [20]], "group_labels": ["云计算大数据", "人工智能大模型"], "bonus": 0.18, "desc": "自主云底座 + 国产大模型软硬一体交付，智算全栈销量 +18%！"},
]


static func tech_platform_cost(state: GameState, def: Dictionary) -> int:
	var base_c: int = int(def.get("base_cost", 40000))
	var mult: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	var raw_c: float = float(base_c) * mult
	var step: float = 50000.0 if raw_c >= 1000000.0 else (10000.0 if raw_c >= 200000.0 else 1000.0)
	return maxi(15000, int(round(raw_c / step)) * int(step))


static func tech_platform_bonuses(state: GameState, kind: String = "") -> Dictionary:
	var res: Dictionary = {
		"count": 0,
		"quality_bonus": 0,
		"rd_speed_bonus": 0.0,
		"hw_cost_disc": 0.0,
		"init_bug_cut": 0,
		"awareness_bonus": 0.0,
		"piracy_mult": 1.0,
		"patent_mult": 1.0,
		"extra_life": 0,
		"price_mult": 1.0,
	}
	if state == null or state.rd_tech_platforms.is_empty():
		return res
	res["count"] = state.rd_tech_platforms.size()
	for pid_raw in state.rd_tech_platforms:
		var pid: String = String(pid_raw)
		match pid:
			"cjk_kernel":
				if kind == "software":
					res["quality_bonus"] = int(res["quality_bonus"]) + 2
					res["rd_speed_bonus"] = float(res["rd_speed_bonus"]) + 0.08
			"cad_pcb":
				if kind == "hardware":
					res["quality_bonus"] = int(res["quality_bonus"]) + 2
				res["hw_cost_disc"] = float(res["hw_cost_disc"]) + 0.06
			"gui_sdk":
				res["init_bug_cut"] = int(res["init_bug_cut"]) + 4
				res["awareness_bonus"] = float(res["awareness_bonus"]) + 8.0
			"net_protocol":
				res["piracy_mult"] = float(res["piracy_mult"]) * 0.50
				res["patent_mult"] = float(res["patent_mult"]) * 1.15
			"cloud_arch":
				res["rd_speed_bonus"] = float(res["rd_speed_bonus"]) + 0.10
				res["extra_life"] = int(res["extra_life"]) + 6
			"ai_foundation":
				res["quality_bonus"] = int(res["quality_bonus"]) + 3
				res["price_mult"] = float(res["price_mult"]) * 1.06
	return res


static func unlock_tech_platform(state: GameState, platform_id: String) -> Dictionary:
	var def: Dictionary = {}
	for tp in TECH_PLATFORMS:
		if String(tp["id"]) == platform_id:
			def = tp
			break
	if def.is_empty():
		return {"ok": false, "msg": "未找到该底层技术栈定义。"}
	if state.rd_tech_platforms.has(platform_id):
		return {"ok": false, "msg": "【%s】已完成自研攻关，无需重复投入。" % String(def["name"])}
	var req_yr: int = int(def.get("unlock_year", 1984))
	if state.year < req_yr:
		return {"ok": false, "msg": "【%s】将于 %d 年随产业代际演进开放攻关。" % [String(def["name"]), req_yr]}
	var lab_cnt: int = 0
	var max_t: int = 0
	for m in state.staff:
		if String(m.get("room", "")) == "lab":
			lab_cnt += 1
			max_t = maxi(max_t, int(m.get("tech_skill", 50)))
	var min_lab: int = int(def.get("min_lab", 1))
	var min_tech: int = int(def.get("min_tech", 55))
	if lab_cnt < min_lab:
		return {"ok": false, "msg": "攻关【%s】需研发室至少 %d 名在职工程师（当前 %d 人）。" % [String(def["name"]), min_lab, lab_cnt]}
	if max_t < min_tech:
		return {"ok": false, "msg": "攻关【%s】需研发室主程技术达到 %d（当前最高 %d）。" % [String(def["name"]), min_tech, max_t]}
	var cost: int = tech_platform_cost(state, def)
	if state.cash < cost:
		return {"ok": false, "msg": "攻关【%s】需专项研发投入 ¥%d，现金不足。" % [String(def["name"]), cost]}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.rd_tech_platforms.append(platform_id)
	state.add_reputation(3)
	state.add_chronicle("核心技术栈", "攻克公司级底层平台【%s】（%s）！" % [String(def["name"]), String(def["effect_short"])])
	return {
		"ok": true,
		"msg": "成功攻克底层技术栈【%s】（支出 ¥%d）：%s，行业声望 %s！" % [String(def["name"]), cost, String(def["effect_short"]), GameState.fmt_rep_delta(state.rep_last_delta)],
		"platform_id": platform_id,
		"cost": cost,
	}


static func active_product_suites(state: GameState) -> Dictionary:
	var owned_cats: Dictionary = {}
	if state != null:
		for op in state.own_products:
			if int(op.get("stock", 0)) > 0:
				owned_cats[int(op.get("category_id", -1))] = true
	var suites_out: Array = []
	var cat_bonus_map: Dictionary = {}
	var active_cnt: int = 0
	var active_names: Array = []
	for s in PRODUCT_SUITES:
		var groups: Array = s["groups"]
		var hit_g0: bool = false
		var hit_g1: bool = false
		for c0 in groups[0]:
			if owned_cats.has(int(c0)):
				hit_g0 = true
				break
		for c1 in groups[1]:
			if owned_cats.has(int(c1)):
				hit_g1 = true
				break
		var is_act: bool = hit_g0 and hit_g1
		var bonus_v: float = float(s["bonus"])
		if is_act:
			active_cnt += 1
			active_names.append(String(s["name"]))
			for g_arr in groups:
				for cid_v in g_arr:
					var ci_k: int = int(cid_v)
					cat_bonus_map[ci_k] = maxf(float(cat_bonus_map.get(ci_k, 0.0)), bonus_v)
		suites_out.append({
			"id": String(s["id"]),
			"name": String(s["name"]),
			"groups": groups,
			"group_labels": s["group_labels"],
			"bonus": bonus_v,
			"desc": String(s["desc"]),
			"hit_0": hit_g0,
			"hit_1": hit_g1,
			"active": is_act,
		})
	return {
		"suites": suites_out,
		"active_count": active_cnt,
		"active_names": active_names,
		"cat_bonus_map": cat_bonus_map,
	}


static func potential_suites_for_category(state: GameState, category_id: int) -> Array:
	var info: Dictionary = active_product_suites(state)
	var out: Array = []
	for s in info["suites"]:
		var groups: Array = s["groups"]
		var in_0: bool = (groups[0] as Array).has(category_id)
		var in_1: bool = (groups[1] as Array).has(category_id)
		if not in_0 and not in_1:
			continue
		var other_hit: bool = bool(s["hit_1"]) if in_0 else bool(s["hit_0"])
		out.append({
			"name": String(s["name"]),
			"bonus_pct": int(round(float(s["bonus"]) * 100.0)),
			"ready_to_activate": other_hit and not bool(s["active"]),
			"already_active": bool(s["active"]),
			"partner_label": String((s["group_labels"] as Array)[1 if in_0 else 0]),
		})
	return out


static func set_project_work_pace(state: GameState, proj_id: int, pace: int) -> Dictionary:
	var p_clamped: int = clampi(pace, 0, RD_WORK_PACES.size() - 1)
	for proj in state.active_projects:
		if int(proj.get("id", -1)) == proj_id:
			proj["work_pace"] = p_clamped
			var pd: Dictionary = RD_WORK_PACES[p_clamped]
			return {
				"ok": true,
				"msg": "【%s】研发节奏已切换为「%s」（%s）" % [String(proj.get("name", "")), String(pd["name"]), String(pd["desc"])],
				"work_pace": p_clamped,
			}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func effective_base_dev_months(cat: Dictionary) -> int:
	return maxi(6, int(round(float(cat.get("dev_months", 4)) * RD_BASE_MONTH_SCALE)))


static func _calc_project_monthly_gain(
	state: GameState,
	data: DataLoader,
	proj: Dictionary,
	avg_tech: float,
	lab_count: int,
	partner_rd: float,
	share_div: float,
	proj_count: int = -1
) -> float:
	var cat_id: int = int(proj.get("category_id", 0))
	var cat: Dictionary = data.categories_by_id.get(cat_id, {})
	var kind: String = String(proj.get("kind", cat.get("kind", "software")))
	var lead_m: Dictionary = _resolve_project_lead(state, proj, kind)
	var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
	var role_spd: float = 0.06 if (not lead_m.is_empty() and String(lead_m.get("role", "")) == kind) else 0.0
	var spec_spd: float = 0.06 if TalentSim.is_lead_category_specialist(lead_m, cat_id) else 0.0
	var leg_spd: float = float(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_speed", 0.0)) * 0.65 if not lead_m.is_empty() else 0.0
	var eff_spd_tech: float = lead_tech * 0.65 + avg_tech * 0.35
	var bt_idx: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
	var bt_spd: float = float((BUDGET_TIERS[bt_idx] as Dictionary).get("speed_mod", 0.0)) * 0.80
	var rt_idx: int = clampi(int(proj.get("rd_route", 1)), 0, RD_ROUTES.size() - 1)
	var rt_spd: float = float((RD_ROUTES[rt_idx] as Dictionary).get("speed_mod", 0.0)) * 0.80
	var pace_idx: int = clampi(int(proj.get("work_pace", 1)), 0, RD_WORK_PACES.size() - 1)
	var pace_spd: float = float((RD_WORK_PACES[pace_idx] as Dictionary).get("speed_mod", 0.0)) * 0.80
	var plat_b: Dictionary = tech_platform_bonuses(state, kind)
	var plat_spd: float = float(plat_b.get("rd_speed_bonus", 0.0)) * 0.80
	var tech_req: int = category_tech_req(cat)
	var req_spd_pen: float = -clampf(float(tech_req - int(round(eff_spd_tech))) * 0.008, 0.0, 0.24) if eff_spd_tech < float(tech_req) else 0.0
	var cto_spd: float = float(TalentSim.executive_bonus_summary(state).get("rd_speed_bonus", 0.0))
	var raw_spd: float = clampf(
		0.44 + (eff_spd_tech / 210.0) + minf(0.24, float(maxi(0, lab_count - 1)) * 0.08) + EstateSim.total_rd_bonus(state) * 0.55 + minf(0.14, partner_rd * 0.60) + role_spd + spec_spd + leg_spd + cto_spd + bt_spd + rt_spd + pace_spd + plat_spd + req_spd_pen,
		0.42, 1.55 + cto_spd
	)
	var prio_mult: float = 1.0
	# proj_count < 0 时取当前在研数；工期预估预览“即将立项”的项目时传入立项后的数量，优先级系数才与月结一致
	if (proj_count if proj_count >= 0 else state.active_projects.size()) >= 2:
		prio_mult = 1.20 if bool(proj.get("is_priority", false)) else 0.85
	var cliff_spd_mult: float = 1.20 if (bool(proj.get("cliff_pivot", false)) or not _find_active_cliff_pivot(state, cat_id).is_empty()) else 1.0
	var speed_mult: float = clampf(raw_spd * prio_mult * cliff_spd_mult, 0.38, 1.75 * cliff_spd_mult)
	return maxf(0.35, speed_mult / share_div)


static func estimate_project_monthly_step(state: GameState, data: DataLoader, proj: Dictionary, count_extra: int = 0) -> Dictionary:
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var lab_count: int = int(lab_info.get("count", 0))
	if lab_count <= 0:
		return {"step_pct": 0.0, "months_left": 99}
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var partner_rd: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "lab")) * 0.08)
	# count_extra：预览“即将立项”的新项目时传 1，把立项后的并行分摊与非优先级减速都算进去（同 settle_monthly_research），
	# 否则已有项目在跑时预估工期会明显偏短
	var proj_cnt: int = maxi(1, state.active_projects.size() + maxi(0, count_extra))
	var share_div: float = 1.0 + float(maxi(0, proj_cnt - 1)) * 0.40
	var monthly_gain: float = _calc_project_monthly_gain(state, data, proj, avg_tech, lab_count, partner_rd, share_div, proj_cnt)
	var total_m: float = maxf(4.0, float(proj.get("total_months", 7)))
	var step_pct: float = (monthly_gain / total_m) * 100.0
	var rem_pct: float = maxf(0.0, 100.0 - float(proj.get("progress", 0.0)))
	var months_left: int = maxi(1, int(ceil(rem_pct / maxf(1.0, step_pct))))
	return {"step_pct": step_pct, "months_left": months_left}


static func category_era_benchmark(cat_id: int, year: int) -> String:
	match cat_id:
		0:
			return "早期字符排版与点阵字库时代" if year < 1995 else ("图形视窗 WYSIWYG 办公套件浪潮" if year < 2008 else ("跨端文档协同与政企信创适配" if year < 2021 else "AI 辅助写作与云端智能办公底座"))
		1:
			return "电算化单机总账替代手工记账" if year < 1998 else ("集团级财务与 ERP 产供销一体" if year < 2012 else "云端 SaaS 财税与智能业财融合")
		2:
			return "中文单机 RPG 与策略黄金启蒙" if year < 2001 else ("宽带 3D 网络游戏与点卡大潮" if year < 2012 else "跨端精品手游与 3A 引擎自研")
		3:
			return "单机系统优化与杀毒防护刚需" if year < 2002 else ("全网联防杀毒与极速装机工具" if year < 2015 else "零信任云安全与全栈开发者工具链")
		4:
			return "光盘百科与互动语音教学兴起" if year < 2004 else ("宽带互动音视频与远程教学套件" if year < 2013 else "高清流媒体、在线慕课与数字内容引擎")
		5:
			return "工控实时监控与国产操作系统探索" if year < 2008 else "工业互联网 PLC 与自主可控信创内核"
		6:
			return "专家知识库与中文语音识别探索" if year < 2015 else "深度学习视觉质检与企业级 AI Agent"
		7, 8, 13:
			return "商用针打、软驱与磁存储普及潮" if year < 2002 else ("光驱、液晶与企业级高速存储阵列" if year < 2014 else "PCIe NVMe 固态阵列与智算中心外设")
		9:
			return "SVGA 2D 加速与多媒体视频解压" if year < 2000 else ("3D 硬件渲染与游戏显卡竞赛" if year < 2018 else "光线追踪与国产通用 GPU 算力卡")
		10, 12:
			return "拨号 Modem 与局域网声网卡普及" if year < 2002 else ("千兆宽带 VPN 网关与企业级无线" if year < 2016 else "高速光互联与 5G 边缘通信模组")
		11:
			return "汉字系统硬件加速与报社激光照排黄金期" if year < 1996 else "专业出版排版与特种行业嵌入式字库卡"
		15:
			return "386/586 兼容机主板与国产整机崛起" if year < 2005 else "双路数据中心高密服务器与国产信创主板"
		16:
			return "x86 兼容架构探索与商用微处理器" if year < 2008 else ("多核自主指令集 CPU 与国产替代攻坚" if year < 2019 else "先进制程自主处理器与端云异构算力芯")
		17:
			return "门户网站、即时通讯与宽带搜索爆发" if year < 2012 else "超级 App 协同生态与实时音视频平台"
		18:
			return "3G/4G 触控智能手机全民换机潮" if year < 2019 else "5G 折叠屏旗舰与端侧 AI 智能终端"
		19:
			return "虚拟化私有云与分布式大数据起步" if year < 2018 else "云原生容器、湖仓一体与国产信创云底座"
		20:
			return "千亿参数大模型训练与国产万卡智算集群" if year < 2024 else "多模态通用智能体与具身智能算力平台"
	return "中关村核心软硬件自主创新赛道"


# 按真实历史年代门槛分档的自研产品默认命名（[解锁年份, 名称]，杜绝 2008 折叠屏 / 2012 5G与光追 / 2020 具身大脑等穿越命名）
const CATEGORY_NAME_PRESETS: Dictionary = {
	0: [[1984, "文星汉字排版"], [1996, "鸿文办公套件"], [2016, "海淀云文档"]],
	1: [[1984, "金算盘财务"], [1998, "通达集团 ERP"], [2016, "智汇云财税"]],
	2: [[1986, "中州剑侠"], [2001, "星海江湖网游"], [2013, "长安幻想手游"], [2022, "星穹 3A 大作"]],
	3: [[1985, "神盾工具箱"], [1999, "海淀安全卫士"], [2016, "极速云防引擎"]],
	4: [[1990, "启迪多媒体"], [2004, "博闻远程课堂"], [2014, "视界在线慕课台"]],
	5: [[1988, "昆仑实时内核"], [2006, "天工工控 OS"], [2019, "星核信创系统"]],
	6: [[1994, "灵犀专家系统"], [2015, "智瞳视觉引擎"], [2023, "星枢智能体"]],
	7: [[1984, "飞鸿商用针打"], [1995, "飞鸿激光外设"], [2015, "极光智显终端"]],
	8: [[1985, "天马高速软驱"], [1995, "金盾便携磁碟"]],
	9: [[1986, "凌云图形加速卡"], [1998, "赤霄 3D 显卡"], [2018, "苍穹光追卡"]],
	10: [[1988, "千里声网通"], [2003, "鲲鹏千兆网关"], [2019, "极速光联卡"]],
	11: [[1986, "龙文高速汉卡"], [1989, "华章激光排版卡"], [1993, "紫光字库卡"]],
	12: [[1990, "疾风调制解调器"], [1999, "飞翼宽带猫"]],
	13: [[1992, "曜石倍速光驱"], [2011, "星驰高速固态盘"], [2016, "极光 NVMe 盘"]],
	15: [[1992, "泰山兼容主板"], [2004, "麒麟工作站主板"], [2016, "磐石双路服务器"]],
	16: [[1994, "龙跃微处理器"], [2006, "天枢多核 CPU"], [2020, "星河智算芯"]],
	17: [[2000, "飞鸽即时通"], [2005, "中关村门户网"], [2014, "星云协同平台"]],
	18: [[2008, "星曜触控手机"], [2014, "极光 4G 旗舰"], [2019, "凌霄 5G 折叠旗舰"]],
	19: [[2013, "天枢分布式云"], [2017, "星河容器底座"], [2021, "海淀信创云"]],
	20: [[2020, "昆仑智算加速卡"], [2023, "启明星大模型"], [2025, "灵犀具身大脑"]],
}


static func suggest_product_name(state: GameState, cat: Dictionary, next_ver: int) -> String:
	var cid: int = int(cat.get("id", 0))
	var presets: Array = CATEGORY_NAME_PRESETS.get(cid, [])
	if not presets.is_empty():
		var chosen: String = String((presets[0] as Array)[1])
		for entry in presets:
			var pair: Array = entry as Array
			if state.year >= int(pair[0]):
				chosen = String(pair[1])
		return "%s %d.0" % [chosen, next_ver]
	var short_co: String = state.company_name.left(2)
	var short_cat: String = String(cat.get("name", "自研产品")).split("/")[0].split("(")[0].strip_edges().left(4)
	return "%s%s %d.0" % [short_co, short_cat, next_ver]


static func category_tech_req(cat: Dictionary) -> int:
	# 还原 DOS GAME.RSC 品类难度系数 coeff (1.4..9.2) 对应的建议主程技术门槛 (18..86)
	var coeff: float = float(cat.get("coeff", 2.0))
	return clampi(int(round(coeff * 10.5)), 18, 86)


static func estimate_project_cost(state: GameState, data: DataLoader, category_id: int, budget_tier: int = 1, rd_route: int = 1) -> int:
	var cat: Dictionary = data.categories_by_id.get(category_id, {})
	if cat.is_empty():
		return 20000
	var pred: Dictionary = predecessor_preview(state, category_id)
	var next_ver: int = int(pred.get("next_version", 1))
	var base_dev_cost: int = int(cat.get("dev_cost", 20000))
	var ver_mult: float = 1.0 + float(next_ver - 1) * 0.28
	var perk_rd: Dictionary = EstateSim.protagonist_perk_info(state.protagonist_id)
	var v1_disc: float = float(perk_rd.get("rd_v1_cost_disc", 0.0)) if next_ver == 1 else 0.0
	var bt: Dictionary = BUDGET_TIERS[clampi(budget_tier, 0, BUDGET_TIERS.size() - 1)]
	var b_mult: float = float(bt.get("cost_mult", 1.0))
	var rt: Dictionary = RD_ROUTES[clampi(rd_route, 0, RD_ROUTES.size() - 1)]
	var r_mult: float = float(rt.get("cost_mult", 1.0))
	# 立项成本随年代研发通胀曲线增长（1984=1.0x -> 2000=6.2x -> 2015=20.5x -> 2026=29.0x），与真实科研投入及市场规模对齐
	var era_rd_mult: float = EstateSim.era_rd_cost_mult(state.year)
	var raw_dev: float = float(base_dev_cost) * ver_mult * era_rd_mult * (1.0 - v1_disc) * b_mult * r_mult
	var step_dev: float = 50000.0 if raw_dev >= 1000000.0 else (10000.0 if raw_dev >= 200000.0 else 500.0)
	return maxi(6000, int(round(raw_dev / step_dev)) * int(step_dev))


static func suggest_upgrade_name(old_name: String, next_ver: int) -> String:
	var clean: String = old_name.strip_edges()
	var parts: PackedStringArray = clean.split(" ")
	if parts.size() >= 2 and (parts[parts.size() - 1].ends_with(".0") or parts[parts.size() - 1].begins_with("V")):
		parts.resize(parts.size() - 1)
		return "%s %d.0" % [" ".join(parts), next_ver]
	return "%s %d.0" % [clean, next_ver]


static func available_categories(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	for c in data.categories:
		if int(c.get("unlock_month", 0)) <= state.turn_index:
			out.append(c)
	return out


# 品类生命周期（现实科技史）：成长 → 巅峰 → 退潮 → 退市。
# peak_month = 需求开始下滑的月份；sunset_month = 正式退市月份（需求钉在余温档，禁止新立项）。
# 无 sunset_month 的品类视为长青赛道（软件类转型不死）。
static func category_lifecycle(state: GameState, cat: Dictionary) -> Dictionary:
	var sunset_m: int = int(cat.get("sunset_month", -1))
	if sunset_m < 0:
		return {"phase": "alive", "mult": 1.0, "months_left": -1, "peak_month": -1, "sunset_month": -1, "note": ""}
	var peak_m: int = int(cat.get("peak_month", sunset_m - 24))
	var note: String = String(cat.get("sunset_note", ""))
	var t: int = state.turn_index if state != null else 0
	if t >= sunset_m:
		return {"phase": "sunset", "mult": 0.25, "months_left": 0, "peak_month": peak_m, "sunset_month": sunset_m, "note": note}
	if t >= peak_m:
		var span: int = maxi(1, sunset_m - peak_m)
		var prog: float = clampf(float(t - peak_m) / float(span), 0.0, 1.0)
		# 线性滑落到余温档 ×0.25（汉卡 1994 峰值 → 1995 腰斩 → 1996 清仓，与史实销量曲线吻合）
		return {"phase": "decline", "mult": lerpf(1.0, 0.25, prog), "months_left": sunset_m - t, "peak_month": peak_m, "sunset_month": sunset_m, "note": note}
	return {"phase": "alive", "mult": 1.0, "months_left": sunset_m - t, "peak_month": peak_m, "sunset_month": sunset_m, "note": note}


# 可立项赛道 = 已解锁且未退市。available_categories 保持「已解锁」语义（科技树计数/历史完整性），
# 退市品类从立项卡槽移除，但仍在 available_categories 中可见（用于图鉴与存量产品展示）。
static func rd_open_categories(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	for c in available_categories(state, data):
		if String(category_lifecycle(state, c).get("phase", "alive")) != "sunset":
			out.append(c)
	return out


static func retired_categories(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	for c in available_categories(state, data):
		if String(category_lifecycle(state, c).get("phase", "alive")) == "sunset":
			out.append(c)
	return out


# 自研产品年代化基准寿命（按上市年冻结，旧档按 current_year - age_months/12 回推）
# 温和梯度：硬件 60 -> 56 -> 52 -> 48；软件 66 -> 63 -> 60 -> 56，兼顾年代加速与后期双线现金流衔接
static func product_base_life(prod: Dictionary, current_year: int = 1984) -> int:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var launch_y: int = int(prod.get("launch_year", 0))
	if launch_y <= 0:
		launch_y = maxi(1984, current_year - int(prod.get("age_months", 0)) / 12)
	if launch_y <= 1993:
		return 60 if is_hw else 66
	if launch_y <= 2003:
		return 56 if is_hw else 63
	if launch_y <= 2013:
		return 52 if is_hw else 60
	return 48 if is_hw else 56


static func product_max_life(prod: Dictionary, current_year: int = 1984) -> int:
	return product_base_life(prod, current_year) + int(prod.get("focus_extra_life", 0))


static func product_obsolete_age(max_life: int) -> int:
	return maxi(max_life - 12, int(round(float(max_life) * 0.80)))


static func iteration_quality_floor(prev_best_q: int) -> int:
	# 保留适度前代底蕴但留出 -6 分失误空间，防 V2+ 无脑零风险贴满 99
	return clampi(prev_best_q - 6, 40, 88)


static func focus_trait_threshold(ver: int) -> int:
	return 5 if ver <= 2 else (6 if ver <= 4 else 7)


static func effective_focus_benchmarks(cat_d: Dictionary, version: int = 1, budget: int = -1) -> Array:
	var dims: Array = cat_d.get("dims", []) as Array
	var w: Array[int] = [
		clampi(int((dims[0] as Dictionary).get("weight", 4)) if dims.size() > 0 else 4, 1, 8),
		clampi(int((dims[1] as Dictionary).get("weight", 3)) if dims.size() > 1 else 3, 1, 8),
		clampi(int((dims[2] as Dictionary).get("weight", 3)) if dims.size() > 2 else 3, 1, 8),
	]
	var eff_budget: int = budget if budget > 0 else focus_budget_for_version(version)
	var lift: int = int(floor(float(maxi(0, eff_budget - 10)) * 0.75))
	if lift <= 0:
		return [w[0], w[1], w[2]]
	var orig_sum: int = maxi(1, w[0] + w[1] + w[2])
	var target_sum: int = mini(24, orig_sum + lift)
	var scale: float = float(target_sum) / float(orig_sum)
	var out: Array[int] = [0, 0, 0]
	var rems: Array[float] = [0.0, 0.0, 0.0]
	var cur_sum: int = 0
	for i in range(3):
		var exact_v: float = float(w[i]) * scale
		var fl: int = clampi(int(floor(exact_v)), 1, 8)
		out[i] = fl
		rems[i] = exact_v - float(fl)
		cur_sum += fl
	while cur_sum < target_sum:
		var best_i: int = -1
		var best_rem: float = -9999.0
		for i in range(3):
			if out[i] >= 8:
				continue
			if best_i < 0 or rems[i] > best_rem + 0.0001 or (absf(rems[i] - best_rem) <= 0.0001 and w[i] > w[best_i]):
				best_i = i
				best_rem = rems[i]
		if best_i < 0:
			break
		out[best_i] += 1
		rems[best_i] -= 1.0
		cur_sum += 1
	return [out[0], out[1], out[2]]


static func focus_trait_bonuses(focus_alloc: Array, ver: int = 1, cat_d: Dictionary = {}, state: GameState = null, budget_override: int = -1) -> Dictionary:
	var th: int = focus_trait_threshold(ver)
	var eff_budget: int = budget_override if budget_override > 0 else focus_budget_for_version(ver)
	var w_eff: Array = effective_focus_benchmarks(cat_d, ver, eff_budget)
	var d_th: int = 0
	if ver >= 3 and state != null:
		var eb_t: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
		d_th = int(eb_t.get("trait_th_delta", 0))
		if d_th == 0:
			var doc_v: Variant = state.get("doctrine")
			if doc_v != null and String(doc_v) == "tech":
				d_th = -1
		d_th = clampi(d_th, -1, 0)
	var f0_v: int = int(focus_alloc[0]) if focus_alloc.size() > 0 else 4
	var f1_v: int = int(focus_alloc[1]) if focus_alloc.size() > 1 else 3
	var f2_v: int = int(focus_alloc[2]) if focus_alloc.size() > 2 else 3
	var over_req: int = maxi(1, 2 + d_th)
	var base_th: int = maxi(4, th + d_th)
	var req0: int = maxi(base_th, int(w_eff[0]) + over_req)
	var req1: int = maxi(base_th, int(w_eff[1]) + over_req)
	var req2: int = maxi(base_th, int(w_eff[2]) + over_req)
	var d0: int = maxi(0, f0_v - (req0 - 1)) if f0_v >= req0 else 0
	var d1: int = maxi(0, f1_v - (req1 - 1)) if f1_v >= req1 else 0
	var d2: int = maxi(0, f2_v - (req2 - 1)) if f2_v >= req2 else 0
	var hype_b: float = clampf(float(d0) * 0.055, 0.0, 0.18) if f0_v >= req0 else 0.0
	var perf_m: float = 1.0 + (clampf(float(d1) * 0.04, 0.0, 0.14) if f1_v >= req1 else 0.0)
	var life_b: int = mini(14, d2 * 4) if f2_v >= req2 else 0
	var trait_cnt: int = (1 if f0_v >= req0 else 0) + (1 if f1_v >= req1 else 0) + (1 if f2_v >= req2 else 0)
	var axis_th: Array = [req0, req1, req2]
	return {
		"threshold": base_th,
		"axis_thresholds": axis_th,
		"benchmarks": w_eff,
		"trait_count": trait_cnt,
		"hype_months": 3 if f0_v >= req0 else 0,
		"hype_boost": hype_b,
		"perf_price_mult": perf_m,
		"extra_life": life_b,
		"trait_text": format_focus_traits(f0_v, f1_v, f2_v, hype_b, perf_m, life_b, base_th, axis_th),
	}


const ITERATION_ALIGN_OFFSET: float = 11.0


static func expected_base_q(team_raw: float, ver: int, prev_best_q: int = 0, route_budget_mod: float = 0.0, cliff_inherit: bool = false) -> float:
	var base_q: float = team_raw
	if (ver >= 2 or cliff_inherit) and prev_best_q > 0:
		var step_bonus: float = 2.0 if (ver < 2 and cliff_inherit) else clampf(4.0 - 0.5 * float(ver - 1), 0.5, 3.5)
		var prev_base_q: float = float(prev_best_q) - ITERATION_ALIGN_OFFSET
		var team_core: float = team_raw - route_budget_mod
		if team_core < prev_base_q - 12.0:
			# 团队实力相对前代基准断层超过 12 分时不给代际递进加分，防裁撤主力后无成本叠满 99
			base_q = lerpf(team_raw, prev_base_q, 0.5)
		else:
			# 软收敛上限：前代执行加成（加班/重金/品控）不可脱离真实研发班底在多代迭代中无限棘轮上推
			var soft_cap: float = team_raw + 7.5
			var inherited_base: float = minf(prev_base_q + 0.5 * route_budget_mod, soft_cap)
			base_q = minf(90.0, maxf(team_raw, inherited_base) + step_bonus)
	return base_q


static func focus_budget_for_version(ver: int) -> int:
	return clampi(10 + maxi(0, ver - 1) * 2, 10, 18)


static func normalize_focus_alloc(focus_alloc: Array, budget: int = 10) -> Array:
	var target: int = clampi(budget, 3, 24)
	var out: Array = [
		clampi(int(focus_alloc[0]) if focus_alloc.size() > 0 else 4, 1, 8),
		clampi(int(focus_alloc[1]) if focus_alloc.size() > 1 else 3, 1, 8),
		clampi(int(focus_alloc[2]) if focus_alloc.size() > 2 else 3, 1, 8),
	]
	var total: int = int(out[0]) + int(out[1]) + int(out[2])
	while total < target:
		var pick: int = -1
		for i in range(3):
			if int(out[i]) < 8 and (pick < 0 or int(out[i]) < int(out[pick])):
				pick = i
		if pick < 0:
			break
		out[pick] = int(out[pick]) + 1
		total += 1
	while total > target:
		var pick: int = -1
		for i in range(2, -1, -1):
			if int(out[i]) > 1 and (pick < 0 or int(out[i]) > int(out[pick])):
				pick = i
		if pick < 0:
			break
		out[pick] = int(out[pick]) - 1
		total -= 1
	return out


static func recommended_focus_for_category(cat: Dictionary, budget: int = 10, ver: int = -1) -> Array:
	var dims: Array = cat.get("dims", []) as Array
	var w_orig: Array[int] = [
		clampi(int((dims[0] as Dictionary).get("weight", 4)) if dims.size() > 0 else 4, 1, 8),
		clampi(int((dims[1] as Dictionary).get("weight", 3)) if dims.size() > 1 else 3, 1, 8),
		clampi(int((dims[2] as Dictionary).get("weight", 3)) if dims.size() > 2 else 3, 1, 8),
	]
	var target: int = clampi(budget, 3, 24)
	var eff_ver: int = ver if ver > 0 else clampi(1 + maxi(0, (target - 10) / 2), 1, 5)
	var w_eff: Array = effective_focus_benchmarks(cat, eff_ver, target)
	var out: Array = w_eff.duplicate()
	var th: int = focus_trait_threshold(eff_ver)
	var total: int = int(out[0]) + int(out[1]) + int(out[2])
	# 优先将有限超配集中投向一条可触发卖点特质的轴，达成「零缺口 + 1 特质」
	var rem_pts: int = maxi(0, target - total)
	if rem_pts > 0:
		var focus_axis: int = -1
		var best_w: int = -1
		for i in range(3):
			var req_i: int = maxi(th, int(w_eff[i]) + 2)
			var need_i: int = maxi(0, req_i - int(out[i]))
			if req_i <= 8 and need_i <= rem_pts:
				if focus_axis < 0 or w_orig[i] > best_w:
					focus_axis = i
					best_w = w_orig[i]
		if focus_axis >= 0:
			var add_v: int = mini(rem_pts, 8 - int(out[focus_axis]))
			out[focus_axis] = int(out[focus_axis]) + add_v
			total += add_v
	while total < target:
		var best_i: int = -1
		var best_score: float = -9999.0
		for i in range(3):
			if int(out[i]) >= 8:
				continue
			var sc: float = float(w_orig[i]) * 2.0 - float(int(out[i]) - int(w_eff[i])) * 2.5
			if best_i < 0 or sc > best_score + 0.001 or (absf(sc - best_score) <= 0.001 and w_orig[i] > w_orig[best_i]):
				best_i = i
				best_score = sc
		if best_i < 0:
			break
		out[best_i] = int(out[best_i]) + 1
		total += 1
	return normalize_focus_alloc(out, target)


static func adjust_focus_alloc(focus_alloc: Array, idx: int, delta_v: int, budget: int = 10) -> Array:
	var cur: Array = normalize_focus_alloc(focus_alloc, budget)
	if idx < 0 or idx > 2 or delta_v == 0:
		return cur
	var nxt: int = clampi(int(cur[idx]) + delta_v, 1, 8)
	if nxt == int(cur[idx]):
		return cur
	var other: int = (idx + 1) % 3
	if int(cur[other]) - delta_v < 1 or int(cur[other]) - delta_v > 8:
		other = (idx + 2) % 3
	if int(cur[other]) - delta_v < 1 or int(cur[other]) - delta_v > 8:
		return cur
	cur[idx] = nxt
	cur[other] = int(cur[other]) - delta_v
	return cur


static func focus_dim_align_bonus(f_player: int, w_market: int) -> float:
	if f_player < w_market:
		return 10.0 - float(w_market - f_player) * 3.0
	return 10.0 + minf(1.8, float(f_player - w_market) * 0.40)


static func focus_grade_label(dims: Array, focus_alloc: Array, ver: int = -1, state: GameState = null, budget_override: int = -1) -> String:
	var f_sum: int = 0
	for k in range(mini(3, focus_alloc.size())):
		f_sum += int(focus_alloc[k])
	var eff_budget: int = budget_override if budget_override > 0 else (focus_budget_for_version(ver) if ver > 0 else clampi(f_sum, 10, 18))
	var eff_ver: int = ver if ver > 0 else clampi(1 + maxi(0, (eff_budget - 10) / 2), 1, 5)
	var cat_stub: Dictionary = {"dims": dims}
	var w_eff: Array = effective_focus_benchmarks(cat_stub, eff_ver, eff_budget)
	var deficit: int = 0
	var surplus: int = 0
	for i in range(mini(3, dims.size())):
		var mw: int = int(w_eff[i]) if i < w_eff.size() else int((dims[i] as Dictionary).get("weight", 3))
		var fp: int = int(focus_alloc[i]) if i < focus_alloc.size() else 3
		deficit += maxi(0, mw - fp)
		surplus += maxi(0, fp - mw)
	var tb_g: Dictionary = focus_trait_bonuses(focus_alloc, eff_ver, cat_stub, state, eff_budget)
	var trait_cnt: int = int(tb_g.get("trait_count", 0))
	if deficit == 0:
		if trait_cnt >= 1:
			return "S+级·旗舰超标"
		return "S级·全面超标" if surplus >= 2 else "S级·完美契合"
	return "A级·精准切入" if deficit <= 1 else "B级·差异定位"


static func _find_active_cliff_pivot(state: GameState, successor_cat_id: int) -> Dictionary:
	if state == null:
		return {}
	var cd_v: Variant = state.get("cliff_decisions")
	if not (cd_v is Dictionary):
		return {}
	var cd: Dictionary = cd_v as Dictionary
	var best_entry: Dictionary = {}
	var best_q: int = -1
	for k in cd.keys():
		var ev: Variant = cd[k]
		if not (ev is Dictionary):
			continue
		var entry: Dictionary = ev as Dictionary
		if int(entry.get("choice", 0)) != 1:
			continue
		if int(entry.get("successor_id", -1)) != successor_cat_id:
			continue
		if bool(entry.get("resolved", false)) or bool(entry.get("inherit_consumed", false)):
			continue
		var obq: int = int(entry.get("old_best_q", 0))
		if best_entry.is_empty() or obq > best_q:
			best_q = obq
			best_entry = entry
	return best_entry


static func predecessor_preview(state: GameState, category_id: int) -> Dictionary:
	var cat_k: String = str(category_id)
	var next_ver: int = int(state.category_max_version.get(cat_k, 0)) + 1
	var prev_best_q: int = 0
	var prev_units: int = 0
	var prev_ids: Array = []
	var prev_names: Array = []

	var mkt_rec: Dictionary = state.category_markets.get(cat_k, {})
	if not mkt_rec.is_empty():
		prev_best_q = maxi(prev_best_q, int(mkt_rec.get("prev_best_q", 0)))
		prev_units = maxi(prev_units, int(mkt_rec.get("prev_units", 0)))

	var active_units_sum: int = 0
	var shipped_ver: int = int(state.category_max_version.get(cat_k, 0))
	for p in state.own_products:
		if int(p.get("category_id", -1)) == category_id:
			var pv_i: int = int(p.get("version", 1))
			next_ver = maxi(next_ver, pv_i + 1)
			if bool(p.get("acquired_from_rival", false)):
				# 买断品只保证版本号连续，不算「正式上市前代」：不得继承起步进度 / 换机潮 / 品质保底
				continue
			shipped_ver = maxi(shipped_ver, pv_i)
			prev_best_q = maxi(prev_best_q, int(p.get("weighted_score", 0)))
			active_units_sum += int(p.get("total_sold", 0))
			prev_ids.append(int(p.get("id", -1)))
			prev_names.append(String(p.get("name", "")))
	for ap in state.active_projects:
		if int(ap.get("category_id", -1)) == category_id:
			next_ver = maxi(next_ver, int(ap.get("version", 1)) + 1)
	prev_units = maxi(prev_units, active_units_sum)

	# 仅当该品类已有正式上市前代时才继承起步进度与换机潮（防止同品类并发立项白嫖未完工前代加成）
	var has_pred: bool = shipped_ver >= 1
	var cliff_entry: Dictionary = _find_active_cliff_pivot(state, category_id)
	var has_cliff: bool = not cliff_entry.is_empty()
	if has_cliff:
		var old_q_c: int = int(cliff_entry.get("old_best_q", 0))
		prev_best_q = maxi(prev_best_q, maxi(0, old_q_c - 8))
	var init_prog: float = (20.0 if next_ver >= 3 else 10.0) if has_pred else 0.0
	var q_floor: int = iteration_quality_floor(prev_best_q) if ((has_pred or has_cliff) and prev_best_q > 0) else 0
	var wave_months: int = 4 if (has_pred or has_cliff) else 0
	var wave_boost: float = clampf(0.16 + float(prev_units) / 4500.0, 0.16, 0.34) if has_pred else (0.20 if has_cliff else 0.0)
	if has_cliff:
		wave_boost = maxf(wave_boost, 0.20)
	var focus_budget: int = focus_budget_for_version(next_ver) if has_pred else 10
	var badge: String = "初代全新立项（V1.0）"
	if has_cliff and not has_pred:
		badge = "技术断崖跨品类继承：继承口碑 %d 分 · 研发 +20%% · 4月换机潮 +%d%%" % [prev_best_q, int(round(wave_boost * 100.0))]
	elif has_pred:
		if q_floor > 0:
			badge = "V%d 代际继承：起步 +%d%% · 保底 %d 分 · 4月换机潮 +%d%%" % [next_ver, int(init_prog), q_floor, int(round(wave_boost * 100.0))]
		else:
			badge = "V%d 代际迭代：起步 +%d%% · 4月换机潮 +%d%%" % [next_ver, int(init_prog), int(round(wave_boost * 100.0))]
		if has_cliff:
			badge += " · 断崖研发 +20%"
	return {
		"category_id": category_id,
		"next_version": next_ver,
		"has_predecessor": has_pred,
		"cliff_pivot": has_cliff,
		"prev_best_q": prev_best_q,
		"prev_units": prev_units,
		"active_predecessor_ids": prev_ids,
		"active_predecessor_names": prev_names,
		"init_progress": init_prog,
		"quality_floor": q_floor,
		"wave_months": wave_months,
		"wave_boost": wave_boost,
		"focus_budget": focus_budget,
		"badge": badge,
	}


static func assign_project_lead(state: GameState, proj_id: int, talent_id: int) -> Dictionary:
	for proj in state.active_projects:
		if int(proj.get("id", -1)) != proj_id:
			continue
		if talent_id < 0:
			var auto_m: Dictionary = TalentSim.best_rd_lead(state, String(proj.get("kind", "software")))
			if auto_m.is_empty():
				proj["lead_talent_id"] = -1
				proj["lead_name"] = ""
				return {"ok": true, "msg": "已清空【%s】主程指派。" % String(proj.get("name", ""))}
			proj["lead_talent_id"] = int(auto_m.get("id", -1))
			proj["lead_name"] = String(auto_m.get("name", ""))
			return {"ok": true, "msg": "已自动委任 %s 出任【%s】项目主程！" % [String(proj["lead_name"]), String(proj.get("name", ""))]}
		for m in state.staff:
			if int(m.get("id", -1)) == talent_id:
				if String(m.get("room", "")) != "lab":
					return {"ok": false, "msg": "%s 当前不在【研发实验室】，无法担任项目主程。" % String(m.get("name", ""))}
				proj["lead_talent_id"] = talent_id
				proj["lead_name"] = String(m.get("name", ""))
				return {"ok": true, "msg": "已委任 %s（技术 %d）出任【%s】项目主程！" % [String(m.get("name", "")), int(m.get("tech_skill", 65)), String(proj.get("name", ""))], "project": proj}
		return {"ok": false, "msg": "未找到该在职员工。"}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func _resolve_project_lead(state: GameState, proj: Dictionary, kind: String) -> Dictionary:
	var lid: int = int(proj.get("lead_talent_id", -1))
	if lid >= 0:
		for m in state.staff:
			if int(m.get("id", -1)) == lid and String(m.get("room", "")) == "lab":
				return m
	var fallback: Dictionary = TalentSim.best_rd_lead(state, kind)
	if not fallback.is_empty():
		proj["lead_talent_id"] = int(fallback.get("id", -1))
		proj["lead_name"] = String(fallback.get("name", ""))
	return fallback


static func _record_category_heritage(state: GameState, category_id: int, score: int, units: int) -> void:
	var cat_k: String = str(category_id)
	if not state.category_markets.has(cat_k):
		state.category_markets[cat_k] = {"capacity": 10000, "base": 10000, "trend_pct": 2.0}
	var rec: Dictionary = state.category_markets[cat_k]
	rec["prev_best_q"] = maxi(int(rec.get("prev_best_q", 0)), score)
	rec["prev_units"] = maxi(int(rec.get("prev_units", 0)), units)


static func start_project(
	state: GameState,
	data: DataLoader,
	category_id: int,
	custom_name: String = "",
	focus_alloc: Array = [4, 3, 3],
	lead_talent_id: int = -1,
	retire_predecessor: bool = false,
	budget_tier: int = 1,
	rd_route: int = 1
) -> Dictionary:
	if not data.categories_by_id.has(category_id):
		return {"ok": false, "msg": "无效的软硬件品类。"}
	var cat: Dictionary = data.categories_by_id[category_id]
	if int(cat.get("unlock_month", 0)) > state.turn_index:
		return {"ok": false, "msg": "该品类尚未解锁（需第 %d 月）。" % int(cat.get("unlock_month", 0))}
	var lc_gate: Dictionary = category_lifecycle(state, cat)
	if String(lc_gate.get("phase", "alive")) == "sunset":
		var sm: int = int(lc_gate.get("sunset_month", 0))
		return {"ok": false, "msg": "【%s】赛道已于 %d 年退出市场——%s。请转向新赛道立项迭代产品。" % [String(cat.get("name", "")), 1984 + sm / 12, String(lc_gate.get("note", "技术已被替代"))]}
	var max_slots: int = EstateSim.max_rd_projects(state)
	if state.active_projects.size() >= max_slots:
		return {"ok": false, "msg": "当前研发中心并行槽位已满（%d/%d），请前往【地图】租建独立【研发中心】扩充实验室！" % [state.active_projects.size(), max_slots]}
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	if int(lab_info.get("count", 0)) <= 0:
		return {"ok": false, "msg": "研发实验室暂无技术人员，请先在人才市场招募研发人才！"}

	var kind: String = String(cat.get("kind", "software"))
	var pred: Dictionary = predecessor_preview(state, category_id)
	var cat_k: String = str(category_id)
	var next_ver: int = int(pred.get("next_version", 1))
	var tier_clamped: int = clampi(budget_tier, 0, BUDGET_TIERS.size() - 1)
	var route_clamped: int = clampi(rd_route, 0, RD_ROUTES.size() - 1)
	var dev_cost: int = estimate_project_cost(state, data, category_id, tier_clamped, route_clamped)
	if state.cash < dev_cost:
		return {"ok": false, "msg": "立项研发经费需 ¥%d，现金不足。" % dev_cost}
	state.cash -= dev_cost
	state.record_ledger("operating_expense", dev_cost)
	var ag_exp: Dictionary = MarketSim.agency_category_expertise(state, category_id)
	var init_prog_total: float = minf(24.0, float(pred.get("init_progress", 0.0)) + float(ag_exp.get("init_progress", 0.0)))

	var lead_member: Dictionary = {}
	if lead_talent_id >= 0:
		for m in state.staff:
			if int(m.get("id", -1)) == lead_talent_id and String(m.get("room", "")) == "lab":
				lead_member = m
				break
	if lead_member.is_empty():
		lead_member = TalentSim.best_rd_lead(state, kind)
	var eff_lead_id: int = int(lead_member.get("id", -1))
	var eff_lead_name: String = String(lead_member.get("name", ""))

	var proj_name: String = custom_name.strip_edges()
	if proj_name.is_empty():
		proj_name = suggest_product_name(state, cat, next_ver)

	# 规范化三项玩家侧重分配（按代际配额 V1=10 / V2=12 / V3=14 / V4=16 / V5+=18，每维 1..8）
	var focus_budget: int = int(pred.get("focus_budget", 10))
	var norm_f: Array = normalize_focus_alloc(focus_alloc, focus_budget)
	var f0: int = int(norm_f[0])
	var f1: int = int(norm_f[1])
	var f2: int = int(norm_f[2])

	var tech_req_init: int = category_tech_req(cat)
	var lead_tech_init: int = int(lead_member.get("tech_skill", 55)) if not lead_member.is_empty() else 55
	var init_bugs: int = 10
	if route_clamped == 0:
		init_bugs += 8
	elif route_clamped == 2:
		init_bugs -= 4
	if tier_clamped == 0:
		init_bugs += 6
	elif tier_clamped == 2:
		init_bugs -= 4
	if lead_tech_init < tech_req_init:
		init_bugs += mini(10, int(round(float(tech_req_init - lead_tech_init) * 0.45)))
	var plat_init: Dictionary = tech_platform_bonuses(state, kind)
	init_bugs -= int(plat_init.get("init_bug_cut", 0))
	init_bugs = clampi(init_bugs, 2, 34)

	var proj: Dictionary = {
		"id": state.next_project_id,
		"name": proj_name,
		"category_id": category_id,
		"category_name": String(cat.get("name", "")),
		"kind": kind,
		"version": next_ver,
		"focus": [f0, f1, f2],
		"progress": init_prog_total,
		"total_months": effective_base_dev_months(cat),
		"budget": dev_cost,
		"budget_tier": tier_clamped,
		"rd_route": route_clamped,
		"work_pace": 1,
		"pace_q_weighted_sum": 0.0,
		"pace_q_weight": 0.0,
		"agency_q_bonus": int(ag_exp.get("quality_bonus", 0)),
		"bug_risk": init_bugs,
		"qa_passes": 0,
		"qa_quality_bonus": 0,
		"extra_funded": false,
		"is_priority": state.active_projects.is_empty(),
		"lead_talent_id": eff_lead_id,
		"lead_name": eff_lead_name,
		"retire_predecessor": retire_predecessor,
		"prev_best_q": int(pred.get("prev_best_q", 0)),
		"prev_units": int(pred.get("prev_units", 0)),
		"cliff_pivot": bool(pred.get("cliff_pivot", false)),
		"focus_budget": int(pred.get("focus_budget", 10)),
	}
	if bool(pred.get("cliff_pivot", false)):
		var cliff_use: Dictionary = _find_active_cliff_pivot(state, category_id)
		if not cliff_use.is_empty():
			cliff_use["inherit_consumed"] = true
	state.next_project_id += 1
	state.active_projects.append(proj)
	ProgressionSim.unlock_feature(state, "research")
	var fac_hint: String = ""
	if kind == "hardware" and ProgressionSim.unlock_feature(state, "factory"):
		fac_hint = " 硬件赛道同步解锁顶部【工厂】！"
	var lead_hint: String = "（主程：%s）" % eff_lead_name if not eff_lead_name.is_empty() else ""
	var tier_lbl: String = String((BUDGET_TIERS[tier_clamped] as Dictionary)["name"])
	var inherit_hint: String = " 继承前代底蕴起步 +%d%%！" % int(proj["progress"]) if float(proj["progress"]) > 0.0 else ""
	state.record_decision("start_rd", proj_name, "自研立项", {"proj_id": int(proj["id"]), "cost": dev_cost, "prog_after": float(proj["progress"])})
	return {"ok": true, "msg": "已立项自研【%s】%s（%s ¥%d），预计 %d 个月完成。%s%s" % [proj_name, lead_hint, tier_lbl, dev_cost, int(proj["total_months"]), inherit_hint, fac_hint], "project": proj}


static func set_priority_project(state: GameState, proj_id: int) -> Dictionary:
	var target_name: String = ""
	for proj in state.active_projects:
		var is_hit: bool = int(proj.get("id", -1)) == proj_id
		proj["is_priority"] = is_hit
		if is_hit:
			target_name = String(proj.get("name", "项目"))
	if target_name.is_empty():
		return {"ok": false, "msg": "未找到该在研项目。"}
	return {"ok": true, "msg": "已将【%s】设为研发室头号重点项目（多项目并行时人手倾斜提速 +20%%，其余项目 -15%%）！" % target_name}


static func inject_project_funding(state: GameState, proj_id: int) -> Dictionary:
	for proj in state.active_projects:
		if int(proj.get("id", -1)) != proj_id:
			continue
		if bool(proj.get("extra_funded", false)):
			return {"ok": false, "msg": "【%s】本轮已追加过攻坚经费，无法重复追加。" % String(proj.get("name", ""))}
		var add_cost: int = maxi(4000, int(round(float(int(proj.get("budget", 20000))) * 0.35 / 500.0)) * 500)
		if state.cash < add_cost:
			return {"ok": false, "msg": "追加研发攻坚经费需 ¥%d，现金不足。" % add_cost}
		state.cash -= add_cost
		state.record_ledger("operating_expense", add_cost)
		proj["extra_funded"] = true
		proj["budget"] = int(proj.get("budget", 0)) + add_cost
		# 进度封顶 96% 且只增不减：临近完工的项目追加经费只买品质 +3，不得倒扣进度
		var prog_before: float = float(proj.get("progress", 0.0))
		proj["progress"] = maxf(prog_before, minf(96.0, prog_before + 10.0))
		var prog_gain: int = int(round(float(proj["progress"]) - prog_before))
		state.record_decision("rd_sprint", String(proj["name"]), "研发攻坚注资", {"proj_id": proj_id, "cost": add_cost, "prog_after": float(proj["progress"]), "prog_gain": prog_gain})
		return {"ok": true, "msg": "已为【%s】追加攻坚经费 ¥%d：进度立刻 +%d%%，成品品质额外 +3！" % [String(proj["name"]), add_cost, prog_gain], "cost": add_cost}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func project_qa_cost(proj: Dictionary) -> int:
	return maxi(2500, int(round(float(int(proj.get("budget", 20000))) * 0.14 / 500.0)) * 500)


static func run_project_qa(state: GameState, proj_id: int) -> Dictionary:
	# DOS 经典封测除虫 / 样机联调：在上市前压低 Bug 隐患并打磨成品品质（每项目最多 2 轮）
	for proj in state.active_projects:
		if int(proj.get("id", -1)) != proj_id:
			continue
		var prog: float = float(proj.get("progress", 0.0))
		if int(round(prog)) < 25:
			return {"ok": false, "msg": "【%s】研发进度需达到 25%% 以上才能启动封测除虫。" % String(proj.get("name", ""))}
		var passes: int = int(proj.get("qa_passes", 0))
		if passes >= 2:
			return {"ok": false, "msg": "【%s】已完成全部 2 轮封测除虫。" % String(proj.get("name", ""))}
		var bugs: int = int(proj.get("bug_risk", 0))
		if bugs <= 0:
			return {"ok": false, "msg": "【%s】当前已零隐患，无需额外除虫测试。" % String(proj.get("name", ""))}
		var qa_cost: int = project_qa_cost(proj)
		if state.cash < qa_cost:
			return {"ok": false, "msg": "启动封测除虫需测试经费 ¥%d，现金不足。" % qa_cost}
		state.cash -= qa_cost
		state.record_ledger("operating_expense", qa_cost)
		var lab_lvl: int = EstateSim.facility_level(state, "lab")
		var cut: int = 30 if lab_lvl >= 2 else 24
		var new_bugs: int = maxi(0, bugs - cut)
		proj["bug_risk"] = new_bugs
		proj["qa_passes"] = passes + 1
		proj["qa_quality_bonus"] = int(proj.get("qa_quality_bonus", 0)) + 2
		proj["progress"] = minf(99.0, prog + 4.0)
		var is_hw: bool = String(proj.get("kind", "software")) == "hardware"
		var act_lbl: String = "样机压力联调" if is_hw else "封测除虫"
		state.record_decision("rd_qa", String(proj["name"]), act_lbl, {"proj_id": proj_id, "cost": qa_cost, "bug_before": bugs, "bug_after": new_bugs})
		return {
			"ok": true,
			"msg": "【%s】完成第 %d 轮%s（支出 ¥%d）：隐患 %d%% → %d%%，品质打磨 +2，进度 +4%%！" % [
				String(proj["name"]), passes + 1, act_lbl, qa_cost, bugs, new_bugs
			],
			"cost": qa_cost,
			"bug_risk": new_bugs,
		}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func early_release_project(
	state: GameState,
	data: DataLoader,
	proj_id: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	# DOS 经典 RC 抢先发售博弈：进度 >= 80% 可提前 1-2 月卡位旺季或压制竞品，但带少量未修隐患（后续可用 SP/OTA 补丁根治）
	for i in range(state.active_projects.size()):
		var proj: Dictionary = state.active_projects[i]
		if int(proj.get("id", -1)) != proj_id:
			continue
		var prog: float = float(proj.get("progress", 0.0))
		if prog < 80.0:
			return {"ok": false, "msg": "【%s】进度仅 %d%%，需达到 80%% 候选发布（RC）阶段方可抢先上市！" % [String(proj.get("name", "")), int(round(prog))]}
		var lab_info: Dictionary = TalentSim.room_power(state, "lab")
		var lab_count: int = maxi(1, int(lab_info.get("count", 1)))
		var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
		var eff_rng: RandomNumberGenerator = rng
		if eff_rng == null:
			eff_rng = RandomNumberGenerator.new()
			eff_rng.seed = state.rng_seed + state.turn_index * 3571 + proj_id * 97
		state.active_projects.remove_at(i)
		_ensure_priority_project(state)
		var evs: Array = []
		var launched: Dictionary = _launch_finished_project(state, data, proj, avg_tech, lab_count, eff_rng, evs, true)
		var l_stk: int = int(launched["stock"])
		var l_uc: int = int(launched.get("unit_cost", 0))
		var l_val: int = int(launched.get("init_stock_cost", l_stk * l_uc))
		var msg_s: String = "【%s】已提前抢发上市！评分 %d 分（隐患 %d%%，后续可发补丁根治），首批铺货 %d 套（单位成本 ¥%d · 计入库存货值 %s，已由研发立项经费承担）！" % [
			String(launched["name"]),
			int(launched["weighted_score"]),
			int(launched.get("bug_risk", 0)),
			l_stk,
			l_uc,
			ThemeFactory.fmt_compact_money(l_val),
		]
		state.record_decision("launch_own", String(launched["name"]), "RC 抢先发售", {"prod_id": int(launched.get("id", -1)), "score": int(launched["weighted_score"])})
		return {
			"ok": true,
			"msg": msg_s,
			"product": launched,
			"events": evs,
			"init_stock": l_stk,
			"unit_cost": l_uc,
			"init_stock_cost": l_val,
			"cost_bearer": "研发立项经费承担",
		}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func project_launch_forecast(
	state: GameState,
	data: DataLoader,
	category_id: int,
	focus_alloc: Array,
	lead_talent_id: int = -1,
	budget_tier: int = 1,
	rd_route: int = 1
) -> Dictionary:
	# DOS 经典立项前市场调研与品质预估：实时计算赛道竞品态势、预期评分区间与预计售价/毛利
	var cat: Dictionary = data.categories_by_id.get(category_id, {})
	if cat.is_empty():
		return {}
	var kind: String = String(cat.get("kind", "software"))
	var dims: Array = cat.get("dims", [])
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var lead_m: Dictionary = {}
	if lead_talent_id >= 0:
		for m in state.staff:
			if int(m.get("id", -1)) == lead_talent_id and String(m.get("room", "")) == "lab":
				lead_m = m
				break
	if lead_m.is_empty():
		lead_m = TalentSim.best_rd_lead(state, kind)
	var lead_id: int = int(lead_m.get("id", -1))
	var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
	var support_sum: float = 0.0
	var support_cnt: int = 0
	for m2 in state.staff:
		if String(m2.get("room", "")) == "lab" and int(m2.get("id", -1)) != lead_id:
			support_sum += float(int(m2.get("tech_skill", 55)))
			support_cnt += 1
	var support_avg: float = maxf(55.0, (support_sum / float(support_cnt)) if support_cnt > 0 else 55.0)
	var eff_tech: float = 0.68 * lead_tech + 0.32 * support_avg

	var pred: Dictionary = predecessor_preview(state, category_id)
	var next_ver: int = int(pred.get("next_version", 1))
	var ag_exp: Dictionary = MarketSim.agency_category_expertise(state, category_id)
	var bt_i: int = clampi(budget_tier, 0, BUDGET_TIERS.size() - 1)
	var rt_i: int = clampi(rd_route, 0, RD_ROUTES.size() - 1)
	var rt_d: Dictionary = RD_ROUTES[rt_i]
	var role_b: float = 4.0 if (not lead_m.is_empty() and String(lead_m.get("role", "")) == kind) else 0.0
	var spec_b: float = 3.0 if TalentSim.is_lead_category_specialist(lead_m, category_id) else 0.0
	var leg_b: float = float(int(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_quality", 0))) if not lead_m.is_empty() else 0.0
	var dist_b: float = float(int(EstateSim.district_bonus_summary(state, data).get("rd_quality_bonus", 0)))
	var fac_b: float = float(int(EstateSim.facility_bonuses(state).get("rd_quality_bonus", 0)))
	var protag_b: float = float(int(EstateSim.protagonist_perk_info(state.protagonist_id).get("rd_quality_bonus", 0)))
	var rd_b: float = minf(10.0, EstateSim.total_rd_bonus(state) * 12.0)
	var support_syn: float = minf(10.0, float(support_cnt) * 2.2)
	var req_delta: float = clampf((eff_tech - float(category_tech_req(cat))) * 0.25, -8.0, 4.0)
	var plat_fc: Dictionary = tech_platform_bonuses(state, kind)
	var plat_q_fc: float = float(int(plat_fc.get("quality_bonus", 0)))
	var bt_q_fc: float = float(int((BUDGET_TIERS[bt_i] as Dictionary).get("quality_mod", 0)))
	var rt_q_fc: float = float(int(rt_d.get("quality_mod", 0)))
	var route_q_mod_fc: float = bt_q_fc + rt_q_fc
	var cto_q_fc: float = float(int(TalentSim.executive_bonus_summary(state).get("rd_quality_bonus", 0)))
	var strat_fc: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var strat_q_fc: float = float(int(strat_fc.get("rd_quality_bonus", 0))) + float(strat_fc.get("rd_quality_add", 0.0))
	var team_raw: float = eff_tech * 0.60 + 2.0 + support_syn + rd_b + role_b + spec_b + leg_b + cto_q_fc + dist_b + fac_b + protag_b + strat_q_fc + plat_q_fc + route_q_mod_fc + float(int(ag_exp.get("quality_bonus", 0))) + req_delta
	var cliff_fc: bool = bool(pred.get("cliff_pivot", false))
	var base_q: float = expected_base_q(team_raw, next_ver, int(pred.get("prev_best_q", 0)), route_q_mod_fc, cliff_fc)

	var fc_budget: int = int(pred.get("focus_budget", 10))
	var eff_focus_fc: Array = normalize_focus_alloc(focus_alloc, fc_budget)
	var w_eff_fc: Array = effective_focus_benchmarks(cat, next_ver, fc_budget)
	var align_sum: float = 0.0
	for i in range(3):
		var wm: int = int(dims[i].get("weight", 3)) if i < dims.size() else 3
		var we: int = int(w_eff_fc[i]) if i < w_eff_fc.size() else wm
		var fp: int = int(eff_focus_fc[i]) if i < eff_focus_fc.size() else 3
		align_sum += focus_dim_align_bonus(fp, we) * float(wm)
	var mid_score: int = clampi(int(round(base_q + align_sum / 10.0 + 1.0)), 36, 98)
	var q_floor: int = int(pred.get("quality_floor", 0))
	if (next_ver >= 2 or cliff_fc) and q_floor > 0:
		mid_score = clampi(maxi(mid_score, q_floor), 36, 98)
	var est_low: int = clampi(mid_score - 3, 35, 97)
	var est_high: int = clampi(mid_score + 4, est_low + 1, 99)

	var base_p: int = int(cat.get("base_unit_price", 800))
	var tb_fc: Dictionary = focus_trait_bonuses(eff_focus_fc, next_ver, cat, state, fc_budget)
	var perf_m: float = float(tb_fc.get("perf_price_mult", 1.0))
	var plat_price_m_fc: float = float(plat_fc.get("price_mult", 1.0))
	var cpi_price_m_fc: float = EstateSim.era_product_price_mult(state.year, int(cat.get("unlock_month", 0)), kind)
	var est_price: int = maxi(280, int(round(float(base_p) * cpi_price_m_fc * (0.85 + float(mid_score) / 115.0) * perf_m * plat_price_m_fc / 10.0)) * 10)
	var hw_m_fc: float = float(strat_fc.get("hw_cost_mult", 1.0)) if kind == "hardware" else 1.0
	var est_cost: int = maxi(70, int(round(float(est_price) * float(cat.get("unit_cost_ratio", 0.22)) * float(rt_d.get("unit_cost_mult", 1.0)) * hw_m_fc)))
	var est_margin: int = maxi(0, est_price - est_cost)

	# 统计同赛道在售友商竞品情报
	var rival_cnt: int = 0
	var top_rp: Dictionary = {}
	for rp in state.rival_products:
		if int(rp.get("category_id", -1)) != category_id:
			continue
		rival_cnt += 1
		if top_rp.is_empty() or int(rp.get("quality", 0)) > int(top_rp.get("quality", 0)):
			top_rp = rp

	var mkt_hint: String = "空白蓝海赛道（无友商竞品 · 首发红利 +12%）"
	var beat_top: bool = true
	if rival_cnt > 0:
		var top_q: int = int(top_rp.get("quality", 60))
		var top_p: int = int(top_rp.get("price", 800))
		beat_top = mid_score >= top_q
		var edge_s: String = "有望正面超越" if beat_top else "落后 %d 分·建议强主程或重金" % (top_q - mid_score)
		mkt_hint = "在售竞品 %d 款 · 头号【%s·%s】（%d分 / ¥%d）· %s" % [
			rival_cnt,
			String(top_rp.get("rival_name", "友商")),
			String(top_rp.get("name", "竞品")),
			top_q,
			top_p,
			edge_s,
		]
	return {
		"est_low": est_low,
		"est_high": est_high,
		"mid_score": mid_score,
		"est_price": est_price,
		"est_cost": est_cost,
		"est_margin": est_margin,
		"rival_count": rival_cnt,
		"top_rival_name": String(top_rp.get("rival_name", "")),
		"top_rival_prod": String(top_rp.get("name", "")),
		"top_rival_score": int(top_rp.get("quality", 0)),
		"top_rival_price": int(top_rp.get("price", 0)),
		"beat_top": beat_top,
		"market_hint": mkt_hint,
	}


static func primary_project(state: GameState) -> Dictionary:
	if state.active_projects.is_empty():
		return {}
	for p in state.active_projects:
		if bool(p.get("is_priority", false)):
			return p
	return state.active_projects[0]


static func _ensure_priority_project(state: GameState) -> void:
	if state.active_projects.is_empty():
		return
	for p in state.active_projects:
		if bool(p.get("is_priority", false)):
			return
	state.active_projects[0]["is_priority"] = true


static func _purge_orders_for_own_product(state: GameState, prod_id: int) -> void:
	var target_key: String = "own:%d" % prod_id
	var kept_od: Array = []
	for od in state.pending_orders:
		if String(od.get("product_key", "")) != target_key:
			kept_od.append(od)
	state.pending_orders = kept_od


static func cancel_project(state: GameState, proj_id: int) -> Dictionary:
	for i in range(state.active_projects.size()):
		var proj: Dictionary = state.active_projects[i]
		if int(proj.get("id", -1)) != proj_id:
			continue
		var nm: String = String(proj.get("name", "项目"))
		var prog: float = clampf(float(proj.get("progress", 0.0)), 0.0, 99.0)
		var rem_ratio: float = maxf(0.0, (100.0 - prog) / 100.0)
		var refund: int = int(round(float(int(proj.get("budget", 0))) * rem_ratio * 0.40 / 100.0)) * 100
		state.active_projects.remove_at(i)
		_ensure_priority_project(state)
		state.cash += refund
		# 研发经费退款冲回原支出，属偶发非经营损益
		state.record_ledger("non_operating", refund)
		return {"ok": true, "msg": "已中止在研项目【%s】及时止损，收回剩余研发经费 ¥%d。" % [nm, refund], "refund": refund}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func settle_monthly_research(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state.active_projects.is_empty():
		return
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var lab_count: int = int(lab_info.get("count", 0))
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var partner_rd: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "lab")) * 0.08)
	var share_div: float = 1.0 + float(maxi(0, state.active_projects.size() - 1)) * 0.40

	var remaining: Array = []
	for proj in state.active_projects:
		if lab_count <= 0:
			remaining.append(proj)
			continue
		var cat_id: int = int(proj.get("category_id", 0))
		var cat: Dictionary = data.categories_by_id.get(cat_id, {})
		var kind: String = String(proj.get("kind", cat.get("kind", "software")))
		var lead_m: Dictionary = _resolve_project_lead(state, proj, kind)
		var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
		var eff_spd_tech: float = lead_tech * 0.65 + avg_tech * 0.35
		var bt_idx: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
		var rt_idx: int = clampi(int(proj.get("rd_route", 1)), 0, RD_ROUTES.size() - 1)
		var pace_idx: int = clampi(int(proj.get("work_pace", 1)), 0, RD_WORK_PACES.size() - 1)
		var pace_d: Dictionary = RD_WORK_PACES[pace_idx]
		var tech_req: int = category_tech_req(cat)
		var monthly_gain: float = _calc_project_monthly_gain(state, data, proj, avg_tech, lab_count, partner_rd, share_div)

		var total_m: float = maxf(4.0, float(proj.get("total_months", effective_base_dev_months(cat))))
		var prev_p: float = float(proj.get("progress", 0.0))
		var next_p: float = minf(100.0, prev_p + (monthly_gain / total_m) * 100.0)
		var prog_delta: float = maxf(0.0, next_p - prev_p)
		proj["progress"] = next_p
		# 按月度实际推进进度加权累计节奏品质修正，封死「前 85% 冲刺、末月切精雕」白嫖漏洞
		if prog_delta > 0.001:
			var pace_q_m: float = float(int(pace_d.get("quality_bonus", 0)))
			proj["pace_q_weighted_sum"] = float(proj.get("pace_q_weighted_sum", 0.0)) + pace_q_m * prog_delta
			proj["pace_q_weight"] = float(proj.get("pace_q_weight", 0.0)) + prog_delta
		# 每月编码/硬件试制累积少量复杂度隐患（高技术、精雕打磨与底层硬核路线隐患更低；冲刺赶工会增隐患并小幅消耗主程精力）
		var bug_add: int = 3 + int(pace_d.get("bug_delta", 0))
		if rt_idx == 0:
			bug_add += 2
		elif rt_idx == 2:
			bug_add -= 1
		if eff_spd_tech >= float(tech_req + 10):
			bug_add -= 1
		elif eff_spd_tech < float(tech_req):
			bug_add += 2
		proj["bug_risk"] = clampi(int(proj.get("bug_risk", 10)) + bug_add, 0, 58)
		var lead_loy_d: int = int(pace_d.get("lead_loyalty", 0))
		if lead_loy_d != 0 and not lead_m.is_empty():
			lead_m["loyalty"] = clampi(int(lead_m.get("loyalty", 75)) + lead_loy_d, 20, 100)
		# DOS 研发期突发灵感突破 / 工程联调卡壳（每项目至多触发一次，增强研发过程临场决策感）
		var p_now: float = float(proj["progress"])
		if p_now >= 22.0 and p_now < 92.0 and not bool(proj.get("lab_event_triggered", false)):
			var roll_lab: float = rng.randf()
			var brk_prob: float = 0.24 if (eff_spd_tech >= float(tech_req) or bt_idx == 2) else 0.12
			var hrd_prob: float = 0.22 if (eff_spd_tech < float(tech_req) or rt_idx == 0) else 0.08
			if roll_lab < brk_prob:
				proj["lab_event_triggered"] = true
				proj["progress"] = minf(96.0, p_now + 7.0)
				proj["bug_risk"] = maxi(0, int(proj["bug_risk"]) - 6)
				proj["qa_quality_bonus"] = int(proj.get("qa_quality_bonus", 0)) + 2
				var ln_b: String = String(lead_m.get("name", "研发团队")) if not lead_m.is_empty() else "研发团队"
				events.append({
					"type": "rd_breakthrough",
					"room": "lab",
					"title": "研发灵感突破",
					"text": "%s 在【%s】核心模块攻关中灵光乍现：进度 +7%%、隐患 -6%%、成品品质 +2！" % [ln_b, String(proj["name"])],
				})
			elif roll_lab < brk_prob + hrd_prob:
				proj["lab_event_triggered"] = true
				proj["bug_risk"] = clampi(int(proj["bug_risk"]) + 7, 0, 62)
				var hurdle_txt: String = "样机板卡布线出现信号串扰" if kind == "hardware" else "底层内存与边界兼容出现异常"
				events.append({
					"type": "rd_hurdle",
					"room": "lab",
					"title": "工程联调预警",
					"text": "【%s】研发中遭遇%s（隐患 +7%%），建议在研发中心执行「封测除虫 / 样机联调」及时化解。" % [String(proj["name"]), hurdle_txt],
				})
		if float(proj["progress"]) >= 100.0:
			# 完整走完 100% 研发周期自带收尾集成联调，自动清除 14% 隐患
			proj["bug_risk"] = maxi(0, int(proj.get("bug_risk", 10)) - 14)
			_launch_finished_project(state, data, proj, avg_tech, lab_count, rng, events, false)
		else:
			events.append({
				"type": "research_progress",
				"room": "lab",
				"title": "研发推进",
				"text": "【%s】研发进度 %d%%（隐患 %d%%）" % [String(proj["name"]), int(round(float(proj["progress"]))), int(proj.get("bug_risk", 0))],
			})
			remaining.append(proj)
	state.active_projects = remaining
	_ensure_priority_project(state)


static func _launch_finished_project(
	state: GameState,
	data: DataLoader,
	proj: Dictionary,
	avg_tech: float,
	lab_count: int,
	rng: RandomNumberGenerator,
	events: Array,
	early_ship: bool = false
) -> Dictionary:
	var cat_id: int = int(proj.get("category_id", 0))
	var launched: Dictionary = _finalize_product(state, data, proj, avg_tech, lab_count, rng, early_ship)
	var retired_old_names: Array = []
	if bool(proj.get("retire_predecessor", false)) and int(launched["version"]) >= 2:
		var kept_p: Array = []
		for old_p in state.own_products:
			if int(old_p.get("category_id", -1)) == cat_id and int(old_p.get("version", 1)) < int(launched["version"]):
				if not bool(old_p.get("acquired_from_rival", false)):
					_record_category_heritage(state, cat_id, int(old_p.get("weighted_score", 0)), int(old_p.get("total_sold", 0)))
				salvage_own_product_stock(state, old_p)
				_purge_orders_for_own_product(state, int(old_p.get("id", -1)))
				retired_old_names.append(String(old_p.get("name", "")))
			else:
				kept_p.append(old_p)
		state.own_products = kept_p
	var cat_k_fin: String = str(cat_id)
	state.category_max_version[cat_k_fin] = maxi(int(state.category_max_version.get(cat_k_fin, 0)), int(launched["version"]))
	state.own_products.append(launched)
	state.total_own_products_launched += 1
	if int(launched.get("weighted_score", 0)) >= 80:
		state.total_premium_products += 1
	state.add_reputation(3 if early_ship else 5)
	if state.total_own_products_launched == 1 or int(launched["version"]) >= 2 or int(launched["weighted_score"]) >= 78:
		state.add_chronicle("自研发布", "正式发布自研产品【%s】（%d分 · %s%s）" % [
			String(launched["name"]),
			int(launched["weighted_score"]),
			String(launched.get("media_rating", "")),
			" · 抢发版" if early_ship else "",
		])
	var wave_note: String = "（V%d 换机潮启动：4个月销量 +%d%%）" % [int(launched["version"]), int(round(float(launched.get("upgrade_wave_boost", 0.0)) * 100.0))] if int(launched.get("upgrade_wave_months", 0)) > 0 else ""
	var ret_note: String = " 前代【%s】已自动退役换代。" % "、".join(retired_old_names) if not retired_old_names.is_empty() else ""
	var lead_txt: String = "（主程 %s 领衔）" % String(launched.get("lead_name", "")) if not String(launched.get("lead_name", "")).is_empty() else ""
	var bug_note: String = " 残留隐患 %d%%（建议发补丁修复）。" % int(launched.get("bug_risk", 0)) if int(launched.get("bug_risk", 0)) >= 18 else ""
	var media_note: String = " %s「%s」" % [String(launched.get("media_rating", "")), String(launched.get("media_review", ""))]
	var init_stk_n: int = int(launched.get("init_stock", launched.get("stock", 0)))
	var init_uc_n: int = int(launched.get("unit_cost", 0))
	var init_val_n: int = int(launched.get("init_stock_cost", init_stk_n * init_uc_n))
	events.append({
		"type": "research_completed",
		"room": "lab",
		"title": "自研新品抢先上市！" if early_ship else "自研新品发布！",
		"lead_name": String(launched.get("lead_name", "")),
		"product_name": String(launched["name"]),
		"category_id": cat_id,
		"version": int(launched["version"]),
		"weighted_score": int(launched["weighted_score"]),
		"early_ship": early_ship,
		"retired_old_names": retired_old_names.duplicate(),
		"init_stock": init_stk_n,
		"unit_cost": init_uc_n,
		"init_stock_cost": init_val_n,
		"cost_bearer": "研发立项经费承担",
		"text": "【%s】%s正式上市！三维加权评分 %d 分（零售价 ¥%d；首批试产铺货 %d 套，单位成本 ¥%d，计入库存货值 %s，已由研发立项经费承担）。%s%s%s%s" % [
			String(launched["name"]),
			lead_txt,
			int(launched["weighted_score"]),
			int(launched["sell_price"]),
			init_stk_n,
			init_uc_n,
			ThemeFactory.fmt_compact_money(init_val_n),
			wave_note,
			ret_note,
			bug_note,
			media_note,
		],
		"product_id": int(launched["id"]),
	})
	return launched


static func format_focus_traits(f0_v: int, f1_v: int, f2_v: int, hype_boost: float, perf_price_mult: float, extra_life: int, threshold: int = 5, axis_thresholds: Array = []) -> String:
	var th0: int = int(axis_thresholds[0]) if axis_thresholds.size() > 0 else threshold
	var th1: int = int(axis_thresholds[1]) if axis_thresholds.size() > 1 else threshold
	var th2: int = int(axis_thresholds[2]) if axis_thresholds.size() > 2 else threshold
	var traits: PackedStringArray = PackedStringArray()
	if f0_v >= th0:
		traits.append("爆款易用（首销3月+%d%%）" % int(round(hype_boost * 100.0)))
	if f1_v >= th1:
		traits.append("性能旗舰（溢价+%d%%）" % int(round((perf_price_mult - 1.0) * 100.0)))
	if f2_v >= th2:
		traits.append("长寿品质（寿命+%d月）" % extra_life)
	return " · ".join(traits)


static func _finalize_product(
	state: GameState,
	data: DataLoader,
	proj: Dictionary,
	avg_tech: float,
	lab_count: int,
	rng: RandomNumberGenerator,
	early_ship: bool = false
) -> Dictionary:
	var cat_id: int = int(proj.get("category_id", 0))
	var cat: Dictionary = data.categories_by_id.get(cat_id, {})
	var kind: String = String(cat.get("kind", "software"))
	var dims: Array = cat.get("dims", [])
	var focus: Array = proj.get("focus", [4, 3, 3])
	var ver: int = int(proj.get("version", 1))

	# 主程主导品质公式（彻底防稀释：配低级辅助工程师只增协同，绝不拉低主程品质）
	var lead_m: Dictionary = _resolve_project_lead(state, proj, kind)
	var lead_id: int = int(lead_m.get("id", -1))
	var lead_name: String = String(lead_m.get("name", ""))
	var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
	var support_sum: float = 0.0
	var support_cnt: int = 0
	for m in state.staff:
		if String(m.get("room", "")) == "lab" and int(m.get("id", -1)) != lead_id:
			support_sum += float(int(m.get("tech_skill", 55)))
			support_cnt += 1
	var raw_support_avg: float = (support_sum / float(support_cnt)) if support_cnt > 0 else 55.0
	var support_avg_tech: float = maxf(55.0, raw_support_avg)
	var effective_tech: float = 0.68 * lead_tech + 0.32 * support_avg_tech

	var role_q_bonus: float = 4.0 if (not lead_m.is_empty() and String(lead_m.get("role", "")) == kind) else 0.0
	var spec_q_bonus: float = 3.0 if TalentSim.is_lead_category_specialist(lead_m, cat_id) else 0.0
	var leg_q_bonus: float = float(int(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_quality", 0))) if not lead_m.is_empty() else 0.0
	var dist_q_bonus: float = float(int(EstateSim.district_bonus_summary(state, data).get("rd_quality_bonus", 0)))
	var fac_q_bonus: float = float(int(EstateSim.facility_bonuses(state).get("rd_quality_bonus", 0)))
	var support_syn: float = minf(10.0, float(support_cnt) * 2.2)

	var protag_q_bonus: float = float(int(EstateSim.protagonist_perk_info(state.protagonist_id).get("rd_quality_bonus", 0)))
	var rd_q_from_bonus: float = minf(10.0, EstateSim.total_rd_bonus(state) * 12.0)
	var bt_idx_q: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
	var bt_q_mod: float = float(int((BUDGET_TIERS[bt_idx_q] as Dictionary).get("quality_mod", 0)))
	var rt_idx_q: int = clampi(int(proj.get("rd_route", 1)), 0, RD_ROUTES.size() - 1)
	var rt_def_q: Dictionary = RD_ROUTES[rt_idx_q]
	var rt_q_mod: float = float(int(rt_def_q.get("quality_mod", 0)))
	var ag_q_bonus: float = float(int(proj.get("agency_q_bonus", 0)))
	var extra_fund_q: float = 3.0 if bool(proj.get("extra_funded", false)) else 0.0
	var qa_q_bonus: float = float(int(proj.get("qa_quality_bonus", 0)))
	var final_bugs: int = clampi(int(proj.get("bug_risk", 8)) + (14 if early_ship else 0), 0, 65)
	var early_gap_pen: float = 0.0
	if early_ship:
		var prog_gap: float = maxf(0.0, 100.0 - float(proj.get("progress", 85.0)))
		early_gap_pen = -clampf(2.5 + prog_gap * 0.22, 2.5, 6.5)
	var bug_q_mod: float = 2.0 if final_bugs <= 8 else (-clampf(float(final_bugs - 22) * 0.16, 0.0, 5.5) if final_bugs >= 24 else 0.0)
	var tech_req_q: int = category_tech_req(cat)
	var req_q_delta: float = clampf((effective_tech - float(tech_req_q)) * 0.25, -8.0, 4.0)
	var pace_idx_q: int = clampi(int(proj.get("work_pace", 1)), 0, RD_WORK_PACES.size() - 1)
	var pace_q_weight: float = float(proj.get("pace_q_weight", 0.0))
	var pace_q_mod: float = (float(proj.get("pace_q_weighted_sum", 0.0)) / pace_q_weight) if pace_q_weight > 0.01 else float(int((RD_WORK_PACES[pace_idx_q] as Dictionary).get("quality_bonus", 0)))
	var plat_fin: Dictionary = tech_platform_bonuses(state, kind)
	var plat_q_fin: float = float(int(plat_fin.get("quality_bonus", 0)))
	var prev_best_q: int = int(proj.get("prev_best_q", 0))
	var prev_units: int = int(proj.get("prev_units", 0))
	# 「正式上市前代」与 predecessor_preview 同一规则：买断品（acquired_from_rival）只保证版本号连续，
	# 其评分 / 销量不算前代底蕴，也不得让下一代仅凭版本号白拿换机潮
	var has_pred_fin: bool = int(state.category_max_version.get(str(cat_id), 0)) >= 1
	for existing_p in state.own_products:
		if int(existing_p.get("category_id", -1)) != cat_id or bool(existing_p.get("acquired_from_rival", false)):
			continue
		has_pred_fin = true
		prev_best_q = maxi(prev_best_q, int(existing_p.get("weighted_score", 0)))
		prev_units = maxi(prev_units, int(existing_p.get("total_sold", 0)))
	var cto_q_bonus: float = float(int(TalentSim.executive_bonus_summary(state).get("rd_quality_bonus", 0)))
	var strat_fin: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var strat_q_fin: float = float(int(strat_fin.get("rd_quality_bonus", 0))) + float(strat_fin.get("rd_quality_add", 0.0))
	var has_cliff_fin: bool = bool(proj.get("cliff_pivot", false))
	if not has_cliff_fin:
		var cliff_late: Dictionary = _find_active_cliff_pivot(state, cat_id)
		if not cliff_late.is_empty():
			has_cliff_fin = true
			prev_best_q = maxi(prev_best_q, maxi(0, int(cliff_late.get("old_best_q", 0)) - 8))
			cliff_late["inherit_consumed"] = true
	var setup_raw: float = effective_tech * 0.60 + 2.0 + support_syn + rd_q_from_bonus + role_q_bonus + spec_q_bonus + leg_q_bonus + cto_q_bonus + dist_q_bonus + fac_q_bonus + protag_q_bonus + strat_q_fin + plat_q_fin + bt_q_mod + rt_q_mod + ag_q_bonus + req_q_delta
	var dev_exec_mod: float = pace_q_mod + extra_fund_q + qa_q_bonus + bug_q_mod + early_gap_pen
	var base_q: float = expected_base_q(setup_raw, ver, prev_best_q, bt_q_mod + rt_q_mod, has_cliff_fin) + dev_exec_mod
	var dim_scores: Array = []
	var weighted_sum: float = 0.0
	var f0_v: int = int(focus[0]) if focus.size() > 0 else 4
	var f1_v: int = int(focus[1]) if focus.size() > 1 else 3
	var f2_v: int = int(focus[2]) if focus.size() > 2 else 3
	var proj_budget: int = int(proj.get("focus_budget", focus_budget_for_version(ver) if has_pred_fin else 10))
	var w_eff_fin: Array = effective_focus_benchmarks(cat, ver, proj_budget)
	for i in range(3):
		var w_market: int = int(dims[i].get("weight", 3)) if i < dims.size() else 3
		var w_eff_i: int = int(w_eff_fin[i]) if i < w_eff_fin.size() else w_market
		var f_player: int = int(focus[i]) if i < focus.size() else 3
		# 玩家研发投入：按代际抬升有效标尺 w_eff 判定对齐，低于标尺扣分、达标满分、超配解锁特质
		var align_bonus: float = focus_dim_align_bonus(f_player, w_eff_i)
		var raw_s: float = base_q + align_bonus + rng.randf_range(-3.0, 5.0)
		var sc: int = clampi(int(round(raw_s)), 32, 99)
		dim_scores.append(sc)
		weighted_sum += float(sc * w_market)

	var weighted_score: int = clampi(int(round(weighted_sum / 10.0)), 35, 99)

	# 三轴定位差异化真实权衡（每轴需 >= max(th, w_eff + 2)，技术流派 V3+ 减 1，保留旗舰流派取舍）
	var tb_fin: Dictionary = focus_trait_bonuses([f0_v, f1_v, f2_v], ver, cat, state, proj_budget)
	var hype_months: int = int(tb_fin.get("hype_months", 0))
	var hype_boost: float = float(tb_fin.get("hype_boost", 0.0))
	var perf_price_mult: float = float(tb_fin.get("perf_price_mult", 1.0))
	var extra_life: int = int(tb_fin.get("extra_life", 0))
	var focus_trait: String = String(tb_fin.get("trait_text", ""))

	# V2+ 或技术断崖跨品类继承：品质保底与 4 个月换机潮
	if (ver >= 2 or has_cliff_fin) and prev_best_q > 0:
		var q_floor: int = iteration_quality_floor(prev_best_q)
		if weighted_score < q_floor:
			var lift: int = q_floor - weighted_score
			weighted_score = q_floor
			for i in range(dim_scores.size()):
				dim_scores[i] = clampi(int(dim_scores[i]) + lift, 35, 99)

	var iter_wave: bool = (ver >= 2 and has_pred_fin) or has_cliff_fin
	var wave_months: int = 4 if iter_wave else 0
	var wave_boost: float = clampf(0.16 + float(prev_units) / 4500.0, 0.16, 0.34) if iter_wave else 0.0
	if has_cliff_fin:
		wave_boost = maxf(wave_boost, 0.20)
	_record_category_heritage(state, cat_id, weighted_score, prev_units)

	var base_unit_price: int = int(cat.get("base_unit_price", 800))
	var cpi_price_m: float = EstateSim.era_product_price_mult(state.year, int(cat.get("unlock_month", 0)), kind)
	var cost_ratio: float = float(cat.get("unit_cost_ratio", 0.22))
	var plat_price_m: float = float(plat_fin.get("price_mult", 1.0))
	var sell_price: int = maxi(280, int(round(float(base_unit_price) * cpi_price_m * (0.85 + float(weighted_score) / 115.0) * perf_price_mult * plat_price_m / 10.0)) * 10)
	var hw_cost_m_fin: float = float(strat_fin.get("hw_cost_mult", 1.0)) if kind == "hardware" else 1.0
	var unit_cost: int = maxi(70, int(round(float(sell_price) * cost_ratio * float(rt_def_q.get("unit_cost_mult", 1.0)) * hw_cost_m_fin)))
	var init_scale: float = maxf(1.0, EstateSim.era_market_scale(state.year) * 0.75)
	var raw_init_stock: int = int(round(float(70 if kind == "software" else (45 if EstateSim.total_factory_capacity(state) > 0 else 30)) * init_scale))
	var init_stock: int = maxi(20, int(round(float(raw_init_stock) * float(rt_def_q.get("stock_mult", 1.0)) / 5.0)) * 5)
	extra_life += int(rt_def_q.get("extra_life", 0)) + int(plat_fin.get("extra_life", 0))

	var dim_names: Array = []
	for i in range(3):
		dim_names.append(String(dims[i].get("name", "指标%d" % (i + 1))) if i < dims.size() else "指标%d" % (i + 1))

	# 随年代演进的行业媒体评审星级与评语（80s/90s 经典纸媒 -> 00s IT 报刊 -> 10s 极客移动 -> 20s 硬科技评测）
	var best_dim_idx: int = 0
	for di_m in range(1, dim_scores.size()):
		if int(dim_scores[di_m]) > int(dim_scores[best_dim_idx]):
			best_dim_idx = di_m
	var best_dim_nm: String = String(dim_names[best_dim_idx]) if best_dim_idx < dim_names.size() else "核心性能"
	var m_top: String = "《华夏电子周刊》"
	var m_hi: String = "《微机前沿评鉴》"
	var m_mid: String = "《软件生活月刊》"
	var m_low: String = "《海淀科技报》"
	if state.year >= 2020:
		m_top = "《前沿硬科技评论》"
		m_hi = "《国产算力评测室》"
		m_mid = "《硅谷与中关村内参》"
		m_low = "《科技新品快评》"
	elif state.year >= 2010:
		m_top = "《极客科技周刊》"
		m_hi = "《云端架构观察》"
		m_mid = "《移动互联评测》"
		m_low = "《海淀数码简评》"
	elif state.year >= 1998:
		m_top = "《数字商业评论》"
		m_hi = "《科技数码报》"
		m_mid = "《软件生活月刊》"
		m_low = "《数码市场导刊》"
	var media_rating: String = "★★★★★ 殿堂神作" if weighted_score >= 90 else ("★★★★☆ 行业标杆" if weighted_score >= 82 else ("★★★★ 精品力作" if weighted_score >= 72 else ("★★★ 实用之选" if weighted_score >= 60 else "★★ 尚待打磨")))
	var media_review: String = ""
	if weighted_score >= 88:
		media_review = "%s盛赞：%s登峰造极，堪称本代中关村现象级王牌！" % [m_top, best_dim_nm]
	elif weighted_score >= 78:
		media_review = "%s评测：%s表现惊艳，具备冲击赛道头把交椅的硬实力！" % [m_hi, best_dim_nm]
	elif weighted_score >= 68:
		media_review = "%s短评：整体水准扎实，%s尤为突出，性价比颇受渠道青睐。" % [m_mid, best_dim_nm]
	else:
		media_review = "%s简评：已具备商用交付能力，建议下代强化主程配置与研发投入。" % m_low

	var prod: Dictionary = {
		"id": state.next_product_id,
		"name": String(proj.get("name", "自研新品")),
		"category_id": cat_id,
		"category_name": String(cat.get("name", "")),
		"kind": kind,
		"version": ver,
		"budget_tier": bt_idx_q,
		"rd_route": rt_idx_q,
		"rd_route_name": String(rt_def_q.get("name", "均衡旗舰")),
		"patent_mult": float(rt_def_q.get("patent_mult", 1.0)),
		"lead_talent_id": lead_id,
		"lead_name": lead_name,
		"dim_names": dim_names,
		"dim_scores": dim_scores,
		"weighted_score": weighted_score,
		"media_rating": media_rating,
		"media_review": media_review,
		"unit_cost": unit_cost,
		"hw_cost_mult_applied": hw_cost_m_fin,
		"base_price": sell_price,
		"sell_price": sell_price,
		"stock": init_stock,
		"init_stock": init_stock,
		"init_stock_cost": init_stock * unit_cost,
		"stock_cost": init_stock * unit_cost,
		"dev_cost": maxi(1000, int(proj.get("budget", 0))),
		"total_gross_profit": 0,
		"roi_break_even_notified": false,
		"blockbuster_notified": false,
		"age_months": 0,
		"launch_year": state.year,
		"total_sold": 0,
		"total_revenue": 0,
		"upgrade_wave_months": wave_months,
		"upgrade_wave_boost": wave_boost,
		"launch_hype_months": hype_months,
		"launch_hype_boost": hype_boost,
		"focus_extra_life": extra_life,
		"focus_trait": focus_trait,
		"patent_licensed_rivals": [],
		"patent_income_total": 0,
		"last_patent_turn": -99,
		"packaging_upgraded": false,
		"bug_risk": final_bugs,
		"early_shipped": early_ship,
		"protection_level": 0,
		"sales_channel": 0,
		"awareness": clampf(36.0 + float(state.reputation) * 0.35 + float(weighted_score) * 0.18 + float(plat_fin.get("awareness_bonus", 0.0)), 36.0, 82.0),
		"last_launch_promo_turn": -99,
	}
	state.next_product_id += 1
	return prod


static func restock_unit_cost(state: GameState, prod: Dictionary) -> Dictionary:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var hw_doc_ratio: float = 1.0
	if is_hw:
		var cur_hw_m: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("hw_cost_mult", 1.0))
		var applied_hw_m: float = maxf(0.5, float(prod.get("hw_cost_mult_applied", 1.0)))
		hw_doc_ratio = cur_hw_m / applied_hw_m
	var fcap: int = EstateSim.total_factory_capacity(state)
	if is_hw and fcap <= 0:
		# 无自有工厂时统一走 FactorySim 当前最高已解锁外部代工厂口径（消除卖场补货与代工中心双轨定价）
		var fc: Dictionary = FactorySim.foundry_unit_cost(state, prod, "")
		var fc_mult: float = float(fc["mult"]) * hw_doc_ratio
		var fc_unit: int = maxi(40, int(round(float(int(fc["unit_cost"])) * hw_doc_ratio)))
		return {
			"unit_cost": fc_unit,
			"mult": fc_mult,
			"is_hw": true,
			"has_factory": false,
			"foundry": fc.get("foundry", {}),
		}
	var mult: float = EstateSim.hardware_cost_multiplier(state) if (is_hw and fcap > 0) else 1.0
	if is_hw:
		var leg_hw_disc: float = 0.0
		for m in state.staff:
			if String(m.get("room", "")) == "lab":
				leg_hw_disc = maxf(leg_hw_disc, float(TalentSim.legend_trait_bonus(m, "hardware").get("hw_cost_discount", 0.0)))
		var plat_hw_disc: float = float(tech_platform_bonuses(state, "hardware").get("hw_cost_disc", 0.0))
		var cto_hw_disc: float = float(TalentSim.executive_bonus_summary(state).get("hw_cost_discount", 0.0))
		mult = maxf(0.50, (mult - leg_hw_disc - plat_hw_disc - cto_hw_disc) * hw_doc_ratio)
	var unit_c: int = maxi(40, int(round(float(int(prod.get("unit_cost", 100))) * mult)))
	return {"unit_cost": unit_c, "mult": mult, "is_hw": is_hw, "has_factory": fcap > 0}


static func outsource_limits(state: GameState) -> Dictionary:
	var cap_s: float = EstateSim.era_factory_capacity_scale(state.year) if state != null else 1.0
	var best_f: Dictionary = FactorySim.resolve_external_foundry(state) if state != null else {}
	# 月度总产能上限 = 共享外协总池（最高已解锁档产能），与工厂面板口径完全同源
	var m_cap: int = int(best_f.get("monthly_cap", maxi(120, int(round(120.0 * cap_s / 10.0)) * 10)))
	# 单批上限保持年代缩放基线口径（80 台基数），不随已解锁代工厂档位浮动：
	# 该上限的语义是"单笔补货不得吃掉整月产能"，属于节奏控制而非产能定价；
	# 若跟随代工厂档位放开，会在 1984 年凭空放大单笔批量（口径蔓延）。
	var b_cap: int = mini(m_cap, maxi(80, int(round(80.0 * cap_s / 10.0)) * 10))
	return {
		"monthly_cap": m_cap,
		"batch_cap": b_cap,
		"foundry_name": String(best_f.get("name", "外协代工")),
		"foundry_id": String(best_f.get("id", "")),
	}


static func restock_own_product(state: GameState, prod_id: int, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "生产/复制数量必须大于 0。"}
	for p in state.own_products:
		if int(p.get("id", -1)) == prod_id:
			var is_hw: bool = String(p.get("kind", "software")) == "hardware"
			var fcap: int = EstateSim.total_factory_capacity(state)
			var eff_qty: int = qty
			var out_lim: Dictionary = outsource_limits(state)
			var out_mcap: int = int(out_lim["monthly_cap"])
			var out_bcap: int = int(out_lim["batch_cap"])
			if is_hw and fcap <= 0:
				var out_rem: int = maxi(0, out_mcap - state.outsource_used_this_month)
				if out_rem <= 0:
					return {"ok": false, "msg": "本月无厂外协加工配额（%d台/月）已用尽，请下月再补或租建自有工厂！" % out_mcap}
				eff_qty = mini(eff_qty, mini(out_bcap, out_rem))
			elif is_hw and fcap > 0:
				var fac_rem: int = FactorySim.available_capacity(state)
				if fac_rem < eff_qty:
					return {"ok": false, "msg": "本月自有工厂剩余产能不足（需 %d / 剩 %d 台），请调小批量或扩建工厂。" % [eff_qty, fac_rem]}
			# 统一走 restock_unit_cost 计算软硬件单件生产成本（工厂与研发室传奇硬件名将折扣完全对齐）
			var cost_info: Dictionary = restock_unit_cost(state, p)
			var mult: float = float(cost_info["mult"])
			var unit_c: int = int(cost_info["unit_cost"])
			var cost: int = unit_c * eff_qty
			if state.cash < cost:
				return {"ok": false, "msg": "生产/压盘成本需 ¥%d，现金不足。" % cost}
			state.cash -= cost
			if is_hw and fcap <= 0:
				state.outsource_used_this_month += eff_qty
				# 按厂分账（与工厂面板代工同一口径）：卖场补货默认走当前最高已解锁代工厂
				var ofid: String = String(out_lim.get("foundry_id", ""))
				if not ofid.is_empty():
					state.outsource_used_by_foundry[ofid] = int(state.outsource_used_by_foundry.get(ofid, 0)) + eff_qty
			elif is_hw and fcap > 0:
				state.factory_used_this_month += eff_qty
			GameState.add_stock_with_cost(p, false, eff_qty, cost)
			state.record_ledger("inventory_purchase", cost)
			var extra_tip: String = ""
			if is_hw and fcap > 0:
				extra_tip = "（自有工厂降本 -%d%%）" % int(round((1.0 - mult) * 100.0))
			elif is_hw and fcap <= 0:
				var f_lbl: String = String(out_lim.get("foundry_name", "外部代工"))
				var mk_pct: int = int(round((mult - 1.0) * 100.0))
				var mk_s: String = ("+%d%%" % mk_pct) if mk_pct >= 0 else ("%d%%" % mk_pct)
				extra_tip = "（%s代工 %s，单批上限 %d，建工厂更省钱）" % [f_lbl, mk_s, out_bcap]
			return {"ok": true, "msg": "【%s】补货 %d 套（单价 ¥%d，总成本 ¥%d）%s，当前库存 %d。" % [String(p["name"]), eff_qty, unit_c, cost, extra_tip, int(p["stock"])], "cost": cost}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func salvage_own_product_stock(state: GameState, op: Dictionary) -> int:
	var rem_stk: int = maxi(0, int(op.get("stock", 0)))
	if rem_stk <= 0:
		return 0
	var salv_unit: int = maxi(1, int(round(float(int(op.get("unit_cost", 100))) * 0.50)))
	var salv_cash: int = rem_stk * salv_unit
	var salv_cogs: int = GameState.consume_stock_cost(op, false, rem_stk)
	state.cash += salv_cash
	state.total_revenue += salv_cash
	state.record_ledger("sales_revenue", salv_cash)
	state.record_ledger("sales_cogs", salv_cogs)
	return salv_cash


static func retire_own_product(state: GameState, prod_id: int) -> Dictionary:
	for i in range(state.own_products.size()):
		if int(state.own_products[i].get("id", -1)) == prod_id:
			var p_ret: Dictionary = state.own_products[i]
			var nm: String = String(p_ret.get("name", "自研产品"))
			var rem_stk: int = maxi(0, int(p_ret.get("stock", 0)))
			var salv: int = salvage_own_product_stock(state, p_ret)
			if not bool(p_ret.get("acquired_from_rival", false)):
				_record_category_heritage(state, int(p_ret.get("category_id", 0)), int(p_ret.get("weighted_score", 0)), int(p_ret.get("total_sold", 0)))
			_purge_orders_for_own_product(state, prod_id)
			state.own_products.remove_at(i)
			state.record_off_shelf("own", nm, rem_stk, salv, "主动下架")
			var salv_s: String = "（余货按 5 折回收 ¥%d）" % salv if salv > 0 else ""
			return {"ok": true, "msg": "已将老一代自研产品【%s】主动下架停产%s，腾出货架聚焦新品。" % [nm, salv_s], "salvage": salv}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func set_own_product_price(state: GameState, prod_id: int, new_price: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) == prod_id:
			var min_p: int = int(p.get("unit_cost", 100)) + 40
			var ref_p: int = int(p.get("base_price", p.get("sell_price", 1000)))
			var max_p: int = maxi(min_p + 200, int(round(float(ref_p) * 2.5)))
			var clamped: int = clampi(new_price, min_p, max_p)
			var old_p: int = int(p.get("sell_price", clamped))
			var cancelled_flash: bool = false
			if int(p.get("flash_sale_months", 0)) > 0 and clamped > old_p:
				p["flash_sale_months"] = 0
				cancelled_flash = true
			p["sell_price"] = clamped
			if cancelled_flash:
				MarketSim.finish_flash_sale(p)
			var fl_note: String = "（提价已提前结束限时特卖）" if cancelled_flash else ""
			return {"ok": true, "msg": "【%s】零售价已调整为 ¥%d（合理区间 ¥%d–¥%d）%s。" % [String(p["name"]), clamped, min_p, max_p, fl_note]}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func estimate_patent_license_offer(state: GameState, data: DataLoader, prod: Dictionary) -> Dictionary:
	var score: int = int(prod.get("weighted_score", 0))
	var licensed: Array = prod.get("patent_licensed_rivals", [])
	var can_lic: bool = score >= 72 and licensed.size() < 2 and (state.turn_index - int(prod.get("last_patent_turn", -99))) >= 3
	var cat: Dictionary = data.categories_by_id.get(int(prod.get("category_id", 0)), {})
	var coeff: float = float(cat.get("coeff", 2.0))
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	# 锚定产品自身立项年代与原始研发投入，堵死“1984 古董产品囤到 2024 按 29 倍卖专利”套利漏洞
	var ref_year: int = int(prod.get("launch_year", state.year))
	var ops_m: float = EstateSim.era_ops_mult(ref_year)
	var q_factor: float = clampf(float(score - 60) / 25.0, 0.45, 1.45)
	var recorded_dev: int = int(prod.get("dev_cost", 0))
	var base_dev_ref: float = float(recorded_dev) if recorded_dev > 0 else float(int(cat.get("dev_cost", 20000))) * EstateSim.era_rd_cost_mult(ref_year)
	var strat_pat_b: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var pat_perk: float = (1.0 + float(EstateSim.protagonist_perk_info(state.protagonist_id).get("patent_bonus", 0.0)) + float(strat_pat_b.get("patent_mult_bonus", 0.0))) * float(strat_pat_b.get("patent_royalty_mult", 1.0))
	var route_pat_m: float = float(prod.get("patent_mult", 1.0)) * float(tech_platform_bonuses(state).get("patent_mult", 1.0))
	# 倍率乘在封顶之前，单次首付锚定原始研发投入 0.65x（院所专家身份可放宽至 0.65x * pat_perk），杜绝零销售白嫖 4-14x 暴利
	var raw_upfront: int = int(round(float(base_p) * (8.0 + coeff * 1.8) * q_factor * maxf(1.0, ops_m * 0.75) * pat_perk * route_pat_m / 1000.0)) * 1000
	var max_upfront: int = maxi(12000, int(round(base_dev_ref * 0.65 * pat_perk / 1000.0)) * 1000)
	var min_upfront: int = mini(max_upfront, maxi(8000, int(round(base_dev_ref * 0.25 / 1000.0)) * 1000))
	var upfront: int = clampi(raw_upfront, min_upfront, max_upfront)
	var monthly_royalty: int = maxi(1500, int(round(float(upfront) * 0.05 / 500.0)) * 500)
	return {
		"can_license": can_lic,
		"licensed_count": licensed.size(),
		"max_licenses": 2,
		"upfront": upfront,
		"monthly_royalty": monthly_royalty,
		"months": 6,
		"total_est": upfront + monthly_royalty * 6,
	}


static func license_out_product_patent(state: GameState, data: DataLoader, prod_id: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		var score: int = int(p.get("weighted_score", 0))
		if score < 72:
			return {"ok": false, "msg": "【%s】评分仅 %d 分，对外技术授权需达到 72 分以上行业水准！" % [String(p["name"]), score]}
		var licensed: Array = p.get("patent_licensed_rivals", [])
		if licensed.size() >= 2:
			return {"ok": false, "msg": "【%s】已对外授权给 2 家中关村厂商，达到单品专利授权上限。" % String(p["name"])}
		if state.turn_index - int(p.get("last_patent_turn", -99)) < 3:
			return {"ok": false, "msg": "【%s】近期刚签过专利授权，3 个月后可再次对外开放授权。" % String(p["name"])}
		var offer: Dictionary = estimate_patent_license_offer(state, data, p)
		var upfront: int = int(offer["upfront"])
		var monthly_r: int = int(offer["monthly_royalty"])
		var roy_months: int = int(offer.get("months", 6))
		var best_rv: Dictionary = {}
		var fallback_rv: Dictionary = {}
		for rv in RivalAiSim.active_rivals(state):
			var rid: int = int(rv.get("id", -1))
			if licensed.has(rid) or int(rv.get("relation", 0)) < -10:
				continue
			if fallback_rv.is_empty() or int(rv.get("cash", 0)) > int(fallback_rv.get("cash", 0)):
				fallback_rv = rv
			if int(rv.get("cash", 0)) >= upfront and (best_rv.is_empty() or int(rv.get("cash", 0)) > int(best_rv.get("cash", 0))):
				best_rv = rv
		if best_rv.is_empty():
			if fallback_rv.is_empty():
				return {"ok": false, "msg": "当前暂无符合合作关系（关系 ≥ -10）的潜在被授权友商，请先举办茶话会缓和关系。"}
			return {"ok": false, "msg": "潜在合作友商现金流紧张，暂无法承担首期授权费 %s。" % ThemeFactory.fmt_compact_money(upfront)}
		var rvid: int = int(best_rv["id"])
		var rv_name: String = String(best_rv["name"])
		best_rv["cash"] = maxi(0, int(best_rv.get("cash", 0)) - upfront)
		licensed.append(rvid)
		p["patent_licensed_rivals"] = licensed
		p["last_patent_turn"] = state.turn_index
		p["patent_income_total"] = int(p.get("patent_income_total", 0)) + upfront
		state.total_patent_income += upfront
		state.cash += upfront
		state.total_revenue += upfront
		state.record_ledger("other_operating_rev", upfront)
		state.add_reputation(3)
		RivalrySim.adjust_rival_relation(state, rvid, 15)
		best_rv["reputation"] = mini(99, int(best_rv.get("reputation", 25)) + 2)
		state.active_patent_royalties.append({
			"product_id": prod_id,
			"product_name": String(p["name"]),
			"rival_id": rvid,
			"rival_name": rv_name,
			"monthly_fee": monthly_r,
			"months_left": roy_months,
		})
		state.add_chronicle("专利授权", "向【%s】对外授权《%s》核心专利（首期 %s + %d月版税）" % [rv_name, String(p["name"]), ThemeFactory.fmt_compact_money(upfront), roy_months])
		return {
			"ok": true,
			"msg": "成功向【%s】授权《%s》核心专利！首期授权费 ¥%d 即刻到账，未来 %d 个月每月再收专利版税 ¥%d（关系 +15 · 声望 %s · 自销稀释 -14%%）！" % [rv_name, String(p["name"]), upfront, roy_months, monthly_r, GameState.fmt_rep_delta(state.rep_last_delta)],
			"upfront": upfront,
			"monthly_royalty": monthly_r,
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func settle_monthly_patent_royalties(state: GameState, events: Array) -> int:
	if state.active_patent_royalties.is_empty():
		return 0
	var total_paid: int = 0
	var kept: Array = []
	var names: Array = []
	for roy in state.active_patent_royalties:
		if RivalrySim.is_rival_acquired(state, int(roy.get("rival_id", -1))):
			continue
		var fee: int = int(roy.get("monthly_fee", 0))
		if fee > 0:
			total_paid += fee
			names.append(String(roy.get("product_name", "专利")))
			var pid_r: int = int(roy.get("product_id", -1))
			for op in state.own_products:
				if int(op.get("id", -1)) == pid_r:
					op["patent_income_total"] = int(op.get("patent_income_total", 0)) + fee
					break
		var left: int = int(roy.get("months_left", 1)) - 1
		if left > 0:
			roy["months_left"] = left
			kept.append(roy)
	state.active_patent_royalties = kept
	if total_paid > 0:
		state.total_patent_income += total_paid
		state.cash += total_paid
		state.total_revenue += total_paid
		state.record_ledger("other_operating_rev", total_paid)
		events.append({
			"type": "patent_royalty",
			"room": "lab",
			"title": "自研专利版税到账",
			"amount": total_paid,
			"text": "对外技术授权本月收回专利版税 ¥%d（%d 项合约持续创收）！" % [total_paid, names.size()],
		})
	return total_paid


static func packaging_upgrade_cost(state: GameState, prod: Dictionary) -> int:
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	var raw_pk: float = float(base_p) * 14.0 * EstateSim.era_ops_mult(state.year)
	var step_pk: float = 10000.0 if raw_pk >= 200000.0 else 1000.0
	return maxi(10000, int(round(raw_pk / step_pk)) * int(step_pk))


static func upgrade_product_packaging(state: GameState, prod_id: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		if bool(p.get("packaging_upgraded", false)):
			return {"ok": false, "msg": "【%s】已发布过精装典藏改版，建议直接研发下一代 V%d！" % [String(p["name"]), int(p.get("version", 1)) + 1]}
		var cost: int = packaging_upgrade_cost(state, p)
		if state.cash < cost:
			return {"ok": false, "msg": "精装典藏改版投入需 ¥%d，现金不足。" % cost}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		p["packaging_upgraded"] = true
		var old_score: int = int(p.get("weighted_score", 70))
		p["weighted_score"] = mini(99, old_score + 3)
		if not bool(p.get("acquired_from_rival", false)):
			state.record_premium_threshold_crossing(old_score, int(p["weighted_score"]))
		p["focus_extra_life"] = int(p.get("focus_extra_life", 0)) + 8
		p["launch_hype_months"] = maxi(int(p.get("launch_hype_months", 0)), 3)
		p["launch_hype_boost"] = maxf(float(p.get("launch_hype_boost", 0.0)), 0.14)
		state.add_reputation(2)
		return {"ok": true, "msg": "【%s】精装典藏改版上市（投入 ¥%d）：评分 +3（现 %d 分）、寿命 +8 月、焕新热销 3 月（+14%%）！" % [String(p["name"]), cost, int(p["weighted_score"])]}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func maintenance_patch_label(state: GameState, prod: Dictionary) -> String:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	if state.year >= 2012:
		return "OTA 固件升级" if is_hw else "OTA 云端迭代"
	if state.year >= 2000:
		return "Rev.B 硬件修订" if is_hw else "在线 SP 补丁"
	return "工艺改良版" if is_hw else "SP1 补丁盘"


static func maintenance_patch_cost(state: GameState, prod: Dictionary) -> int:
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	return maxi(6000, int(round(float(base_p) * 8.5 * EstateSim.era_ops_mult(state.year) / 500.0)) * 500)


static func release_maintenance_patch(state: GameState, prod_id: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		var lbl: String = maintenance_patch_label(state, p)
		if bool(p.get("sp_patched", false)):
			return {"ok": false, "msg": "【%s】已完成过%s维护迭代，建议规划下一代 V%d！" % [String(p["name"]), lbl, int(p.get("version", 1)) + 1]}
		var cost: int = maintenance_patch_cost(state, p)
		if state.cash < cost:
			return {"ok": false, "msg": "发布%s需研发维护经费 ¥%d，现金不足。" % [lbl, cost]}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		var prev_bugs: int = int(p.get("bug_risk", 0))
		p["sp_patched"] = true
		p["bug_risk"] = 0
		var score_gain: int = 4 if prev_bugs >= 18 else 2
		var old_score: int = int(p.get("weighted_score", 70))
		p["weighted_score"] = mini(99, old_score + score_gain)
		if not bool(p.get("acquired_from_rival", false)):
			state.record_premium_threshold_crossing(old_score, int(p["weighted_score"]))
		p["focus_extra_life"] = int(p.get("focus_extra_life", 0)) + 8
		p["launch_hype_months"] = maxi(int(p.get("launch_hype_months", 0)), 2)
		p["launch_hype_boost"] = maxf(float(p.get("launch_hype_boost", 0.0)), 0.10)
		state.add_reputation(2 if prev_bugs >= 18 else 1)
		var bug_fix_txt: String = "彻底根治 %d%% 隐患、" % prev_bugs if prev_bugs > 0 else ""
		return {"ok": true, "msg": "【%s】成功推送%s（支出 ¥%d）：%s评分 +%d（现 %d 分）、寿命 +8 月、口碑回暖 2 月（+10%%）！" % [String(p["name"]), lbl, cost, bug_fix_txt, score_gain, int(p["weighted_score"])]}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func protection_tier_info(state: GameState, prod: Dictionary, level: int) -> Dictionary:
	# DOS 经典差异化护城河：软件反盗版加密（序列号 -> 加密狗/云鉴权） vs 硬件品控认证（行业安规 -> 全国联保）
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var lv: int = clampi(level, 0, 2)
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	var ops_m: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	if is_hw:
		if lv == 0:
			return {"level": 0, "name": "出厂常规检验", "cost": 0, "trust_bonus": 0.0, "tender_bonus": 0.0, "desc": "基础出厂质检，无额外渠道认证加成"}
		if lv == 1:
			var c1h: int = maxi(5000, int(round(float(base_p) * 5.5 * ops_m / 500.0)) * 500)
			return {"level": 1, "name": "安规质检认证", "cost": c1h, "trust_bonus": 0.05, "tender_bonus": 0.04, "desc": "返修损耗 -60% · 渠道信任销量 +5% · 政企招标 +4%"}
		var c2h: int = maxi(9000, int(round(float(base_p) * 9.5 * ops_m / 500.0)) * 500)
		return {"level": 2, "name": "全国联保认证", "cost": c2h, "trust_bonus": 0.10, "tender_bonus": 0.08, "desc": "返修损耗归零 · 渠道信任销量 +10% · 政企招标 +8% · 声望 +2"}
	if lv == 0:
		return {"level": 0, "name": "未加密裸版", "cost": 0, "piracy_cut": 0.0, "tender_bonus": 0.0, "desc": "热门正版软件易遭街边盗版拷贝分流"}
	if lv == 1:
		var c1s: int = maxi(4000, int(round(float(base_p) * 5.0 * ops_m / 500.0)) * 500)
		var nm1: String = "软盘密钥校验" if (state != null and state.year < 1998) else ("序列号激活" if (state != null and state.year < 2012) else "本地授权校验")
		return {"level": 1, "name": nm1, "cost": c1s, "piracy_cut": 0.60, "tender_bonus": 0.03, "desc": "削减 60% 盗版分流损耗 · 政企采购信任 +3%"}
	var c2s: int = maxi(8000, int(round(float(base_p) * 9.0 * ops_m / 500.0)) * 500)
	var nm2: String = "硬件加密狗" if (state != null and state.year < 2000) else ("光盘联网加密" if (state != null and state.year < 2012) else "云端账号鉴权")
	return {"level": 2, "name": nm2, "cost": c2s, "piracy_cut": 0.92, "tender_bonus": 0.08, "desc": "削减 92% 盗版分流损耗 · 政企采购溢价 +8% · 声望 +2"}


static func upgrade_product_protection(state: GameState, prod_id: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		var cur_lv: int = clampi(int(p.get("protection_level", 0)), 0, 2)
		if cur_lv >= 2:
			return {"ok": false, "msg": "【%s】已达到最高防护/认证等级 Lv.2。" % String(p.get("name", ""))}
		var nxt_lv: int = cur_lv + 1
		var info: Dictionary = protection_tier_info(state, p, nxt_lv)
		var cost: int = int(info.get("cost", 5000))
		if state.cash < cost:
			return {"ok": false, "msg": "升级「%s」需投入 ¥%d，现金不足。" % [String(info["name"]), cost]}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		p["protection_level"] = nxt_lv
		state.add_reputation(2 if nxt_lv == 2 else 1)
		return {
			"ok": true,
			"msg": "【%s】已升级为「%s」Lv.%d（支出 ¥%d）：%s！" % [
				String(p["name"]), String(info["name"]), nxt_lv, cost, String(info["desc"])
			],
			"cost": cost,
			"protection_level": nxt_lv,
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func product_piracy_and_defect_drag(state: GameState, prod: Dictionary) -> Dictionary:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var prot_lv: int = clampi(int(prod.get("protection_level", 0)), 0, 2)
	var prot_info: Dictionary = protection_tier_info(state, prod, prot_lv)
	var bugs: int = clampi(int(prod.get("bug_risk", 0)), 0, 65)
	var defect_pct: float = 0.0
	if bugs >= 14:
		defect_pct = clampf(float(bugs - 10) * 0.0032, 0.0, 0.14)
	if is_hw:
		if prot_lv == 1:
			defect_pct *= 0.40
		elif prot_lv >= 2:
			defect_pct = 0.0
		var trust_b: float = float(prot_info.get("trust_bonus", 0.0))
		var lbl_h: String = "返修损耗 -%d%%" % int(round(defect_pct * 100.0)) if defect_pct >= 0.01 else ("品控加成 +%d%%" % int(round(trust_b * 100.0)) if trust_b > 0.0 else "品控平稳")
		return {
			"piracy_pct": 0.0,
			"defect_pct": defect_pct,
			"trust_bonus": trust_b,
			"tender_bonus": float(prot_info.get("tender_bonus", 0.0)),
			"net_mult": clampf(1.0 + trust_b - defect_pct, 0.80, 1.12),
			"prot_name": String(prot_info["name"]),
			"status_label": lbl_h,
		}
	# 软件盗版分流：高人气热销单机软件（尤其 1986-2012 实体盘时代）易受街边盗版冲击
	var piracy_pct: float = 0.0
	var age_m: int = int(prod.get("age_months", 0))
	var sold_tot: int = int(prod.get("total_sold", 0))
	var score: int = int(prod.get("weighted_score", 60))
	if age_m >= 2 and score >= 65 and sold_tot >= 35:
		var era_piracy_base: float = 0.12 if (state != null and state.year <= 2012) else 0.05
		var pop_scale: float = clampf(0.65 + float(score - 65) * 0.012 + float(mini(300, sold_tot)) / 1000.0, 0.65, 1.25)
		var cut: float = float(prot_info.get("piracy_cut", 0.0))
		var plat_pm: float = float(tech_platform_bonuses(state, "software").get("piracy_mult", 1.0))
		piracy_pct = clampf(era_piracy_base * pop_scale * (1.0 - cut) * plat_pm, 0.0, 0.15)
	var total_drag: float = clampf(piracy_pct + defect_pct, 0.0, 0.22)
	var lbl_s: String = ""
	if piracy_pct >= 0.03 and defect_pct >= 0.02:
		lbl_s = "盗版 -%d%% · Bug -%d%%" % [int(round(piracy_pct * 100.0)), int(round(defect_pct * 100.0))]
	elif piracy_pct >= 0.03:
		lbl_s = "盗版分流 -%d%%" % int(round(piracy_pct * 100.0))
	elif defect_pct >= 0.02:
		lbl_s = "Bug 退货 -%d%%" % int(round(defect_pct * 100.0))
	else:
		lbl_s = "正版护航" if prot_lv >= 1 else "口碑平稳"
	return {
		"piracy_pct": piracy_pct,
		"defect_pct": defect_pct,
		"trust_bonus": 0.0,
		"tender_bonus": float(prot_info.get("tender_bonus", 0.0)),
		"net_mult": clampf(1.0 - total_drag, 0.78, 1.0),
		"prot_name": String(prot_info["name"]),
		"status_label": lbl_s,
	}


static func own_product_competitiveness(state: GameState, _data: DataLoader, prod: Dictionary) -> Dictionary:
	# 自研产品综合竞争力引擎：产品力(品质/防护/补丁/改版) + 性价比(定价对比基准与对手) + 品牌渠道势能(热度/渠道/生态)
	var cat_id: int = int(prod.get("category_id", 0))
	var score: int = int(prod.get("weighted_score", 65))
	var sell_p: int = maxi(1, int(prod.get("sell_price", 1000)))
	var base_p: int = maxi(1, int(prod.get("base_price", sell_p)))
	var age_m: int = int(prod.get("age_months", 0))
	var max_life: int = product_max_life(prod, state.year)
	var is_obs: bool = bool(prod.get("obsolete", age_m >= product_obsolete_age(max_life)))

	var comp: Dictionary = RivalAiSim.category_competition_info(state, cat_id, score, sell_p)
	var r_cnt: int = int(comp.get("rival_count", 0))
	var top_rq: int = int(comp.get("top_rival_quality", 0))
	var share_pct: int = int(comp.get("share_pct", 50))
	var q_delta: int = (score - top_rq) if r_cnt > 0 else (score - clampi(52 + state.turn_index / 24, 52, 78))

	var drag: Dictionary = product_piracy_and_defect_drag(state, prod)
	var drag_loss: float = float(drag.get("piracy_pct", 0.0)) + float(drag.get("defect_pct", 0.0))
	var prot_lv: int = clampi(int(prod.get("protection_level", 0)), 0, 2)
	var ver: int = maxi(1, int(prod.get("version", 1)))

	# 1. 产品力 (0..100)
	var prod_f: float = float(score)
	prod_f += clampf(float(q_delta) * 0.65, -10.0, 10.0)
	prod_f += float(prot_lv) * 2.5
	if bool(prod.get("packaging_upgraded", false)):
		prod_f += 2.0
	if bool(prod.get("sp_patched", false)):
		prod_f += 2.0
	prod_f -= drag_loss * 70.0
	if is_obs:
		prod_f -= 14.0
	var prod_idx: int = clampi(int(round(prod_f)), 18, 100)

	# 2. 性价比 (0..100)
	var ratio: float = float(sell_p) / float(base_p)
	var val_f: float = 82.0 - (ratio - 1.0) * 85.0
	if ratio > 1.18:
		val_f -= (ratio - 1.18) * 65.0
	elif ratio < 0.96:
		val_f += minf(12.0, (0.96 - ratio) * 45.0)
	var avg_rp: int = int(comp.get("avg_rival_price", 0))
	if r_cnt > 0 and avg_rp > 0:
		var vs_rv_p: float = float(sell_p) / float(avg_rp)
		val_f += clampf((1.05 - vs_rv_p) * 24.0, -10.0, 10.0)
	var value_idx: int = clampi(int(round(val_f)), 20, 100)

	# 3. 品牌与渠道势能 (0..100)
	var aw: float = float(prod.get("awareness", 45.0))
	var ch_idx: int = clampi(int(prod.get("sales_channel", 0)), 0, 2)
	var suite_map: Dictionary = active_product_suites(state).get("cat_bonus_map", {}) as Dictionary
	var has_suite: bool = float(suite_map.get(cat_id, 0.0)) > 0.0
	var has_eco: bool = bool(MarketSim.ecosystem_synergy_info(state).get("active", false))
	var brand_f: float = 28.0 + aw * 0.48 + float(ch_idx) * 7.0 + float(state.company_ad_tier) * 4.5 + float(mini(3, ver - 1)) * 3.5
	if has_suite:
		brand_f += 7.0
	if has_eco:
		brand_f += 5.0
	if not state.distributors.is_empty():
		brand_f += minf(10.0, float(state.distributors.size()) * 2.5)
	var brand_idx: int = clampi(int(round(brand_f)), 20, 100)

	var index: int = clampi(int(round(float(prod_idx) * 0.50 + float(value_idx) * 0.25 + float(brand_idx) * 0.25)), 15, 100)
	var tier: String = "even"
	var label: String = "旗鼓相当"
	var price_tol_bonus: float = 0.0
	var demand_mult: float = 1.00
	var order_weight: float = 1.20
	var dist_pull_mult: float = 0.88
	if not is_obs and index >= 80 and (r_cnt == 0 or share_pct >= 50 or q_delta >= 4):
		tier = "leader"
		label = "品类领跑"
		price_tol_bonus = 0.09
		demand_mult = 1.12
		order_weight = 2.60
		dist_pull_mult = 1.28
	elif not is_obs and index >= 66:
		tier = "strong"
		label = "强势角逐"
		price_tol_bonus = 0.04
		demand_mult = 1.04
		order_weight = 1.80
		dist_pull_mult = 1.06
	elif index < 52 or is_obs:
		tier = "under_pressure"
		label = "承压待改"
		price_tol_bonus = -0.02
		demand_mult = 0.90
		order_weight = 0.75
		dist_pull_mult = 0.60

	# 精准 1 行短板诊断与行动指引
	var advice: String = ""
	if is_obs:
		advice = "产品已老化，建议立项迭代 V%d 或限时清仓回笼现金" % (ver + 1)
	elif drag_loss >= 0.04:
		advice = "%s，建议在【研发→自研图鉴】升级加密/认证或发补丁" % String(drag.get("status_label", "存在盗版或缺陷损耗"))
	elif ratio > 1.18 + price_tol_bonus:
		advice = "当前溢价偏高（公允价 %.0f%%），建议回调公允价拉动转化" % (ratio * 100.0)
	elif r_cnt > 0 and q_delta <= -4:
		advice = "评分落后榜首 %s %d 分，建议发补丁/精装改版或研发 V%d" % [String(comp.get("top_rival_name", "友商")), -q_delta, ver + 1]
	elif aw < 48.0:
		advice = "市场热度偏低（%d），建议开启广宣或办发布会打响口碑" % int(round(aw))
	elif tier == "leader":
		var leader_cost_r: float = float(maxi(1, int(prod.get("unit_cost", 200)))) / float(maxi(1, base_p))
		var leader_fee_r: float = float((MarketSim.SALES_CHANNELS[ch_idx] as Dictionary).get("fee_rate", 0.0))
		advice = "已确立品类领跑：最优售价可上探至公允价 %d%%（定价权）、压制同赛道友商 -24%% 销量，适合扩招下游代理商放量！" % int(round(MarketSim.best_price_ratio(1.15 + price_tol_bonus, leader_cost_r, leader_fee_r) * 100.0))
	else:
		advice = "表现稳健，补齐软硬生态/行业套装或拓展下游代理商可冲击品类领跑"

	return {
		"index": index,
		"tier": tier,
		"label": label,
		"prod_idx": prod_idx,
		"value_idx": value_idx,
		"brand_idx": brand_idx,
		"q_delta": q_delta,
		"share_pct": share_pct,
		"rival_count": r_cnt,
		"top_rival_name": String(comp.get("top_rival_name", "")),
		"top_rival_quality": top_rq,
		"price_tol_bonus": price_tol_bonus,
		"demand_mult": demand_mult,
		"order_weight": order_weight,
		"dist_pull_mult": dist_pull_mult,
		"advice": advice,
	}
