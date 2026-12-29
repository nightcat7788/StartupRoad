class_name TalentSim
extends RefCounted

const ROOM_LABELS: Dictionary = {
	"lab": "研发实验室",
	"sales": "销售展厅",
	"mgmt": "战略管理部",
}
const EXECUTIVE_ORDER: Array[String] = ["cto", "coo", "cfo"]
const EXECUTIVE_STIPEND_RATE: float = 0.15
const EXECUTIVE_DEFS: Dictionary = {
	"cto": {
		"code": "CTO",
		"title": "首席技术官",
		"short": "CTO · 首席技术官",
		"full_desc": "研发进度 +10% · 自研品质 +3 · 硬件成本 -4%",
		"fit_desc": "契合：软件/硬件名将 或 技术 ≥ 88",
	},
	"coo": {
		"code": "COO",
		"title": "首席运营官",
		"short": "COO · 首席运营官",
		"full_desc": "全线销量 +8% · 分销带宽 +20% · 托管上限 +3",
		"fit_desc": "契合：销售/管理名将 或 商务 ≥ 88",
	},
	"cfo": {
		"code": "CFO",
		"title": "首席财务官",
		"short": "CFO · 首席财务官",
		"full_desc": "固定支出 -6% · 银行授信 +15% · 贷款月息 -15%",
		"fit_desc": "契合：管理名将 / 财务资本特质 或 商务 ≥ 85",
	},
}
const POACH_MIN_REP: int = 28
const POACH_MASTER_EXTRA_REP: int = 10
const POACH_SALARY_MULT: int = 12
const POACH_OFFER_MIN_WILLINGNESS: int = 50
const POACH_COOLDOWN_MONTHS: int = 2

const ALMA_MATER_POOL: Array = [
	"海淀理工学院计算机系",
	"燕京大学数理学院",
	"京城计算技术研究所",
	"北郊航空电子学院",
	"首都邮电工程学院",
	"华东科技大学",
	"松江工业大学",
	"江南大学计算机学院",
	"沪江交通大学电子系",
	"楚天科技大学",
	"电子部直属研究所",
	"中关村一线实干出身",
]

const LEGEND_REALWORLD_PROFILES: Dictionary = {
	"谢伯川": {"alma_mater": "岳麓理工学院计算机系", "specialty_cats": [0, 3], "specialty_label": "办公软件 · 系统工具"},
	"秦怀先": {"alma_mater": "燕京大学数理学院", "specialty_cats": [11, 0], "specialty_label": "汉卡排版 · 激光照排"},
	"严光华": {"alma_mater": "京城计算技术研究所", "specialty_cats": [11, 16, 15], "specialty_label": "自主芯片 · 汉卡硬件"},
	"陆承远": {"alma_mater": "京城计算所 · 雷达工程出身", "specialty_cats": [15, 7], "specialty_label": "微机渠道 · 贸工技治理"},
	"方凌霄": {"alma_mater": "江城大学计算机系", "specialty_cats": [3, 18, 0], "specialty_label": "系统工具 · 智能手机"},
	"宋志明": {"alma_mater": "燕京大学电子学系", "specialty_cats": [0, 17], "specialty_label": "中文平台 · 门户互联"},
	"顾明涛": {"alma_mater": "海淀理工学院自动化系", "specialty_cats": [1, 7], "specialty_label": "集团财务 · 实业管理"},
	"纪永安": {"alma_mater": "海淀理工学院工程系", "specialty_cats": [7, 10], "specialty_label": "政企渠道 · 资本运作"},
	"韩振钧": {"alma_mater": "京城系统科学研究所", "specialty_cats": [1, 5], "specialty_label": "大厂运营 · 组织降本"},
	"孙致和": {"alma_mater": "海淀一线电子渠道老兵", "specialty_cats": [7, 15], "specialty_label": "华北渠道 · 卖场冲量"},
	"高纪远": {"alma_mater": "松江工业大学精仪系", "specialty_cats": [9, 15], "specialty_label": "板卡工艺 · 硬件良率"},
	"程庆辰": {"alma_mater": "北郊航空电子学院", "specialty_cats": [13, 8], "specialty_label": "精密存储 · 产线工程"},
	"曲一帆": {"alma_mater": "津门大学软件工程系", "specialty_cats": [17, 6], "specialty_label": "推荐算法 · 内容生态"},
	"贺云川": {"alma_mater": "鹏城大学计算机系", "specialty_cats": [17, 2], "specialty_label": "即时通讯 · 互动产品"},
	"穆正言": {"alma_mater": "重庆建工 · 通信技术出身", "specialty_cats": [10, 16, 18], "specialty_label": "通信底座 · 自研芯片"},
	"岑启明": {"alma_mater": "海淀理工学院电子系", "specialty_cats": [20, 16], "specialty_label": "智算集群 · 大模型芯片"},
	"齐鸿宇": {"alma_mater": "长安交通大学计算机系", "specialty_cats": [3, 17], "specialty_label": "安全卫士 · 极致体验"},
	"钟海川": {"alma_mater": "蓉城电子信息学院", "specialty_cats": [2, 17], "specialty_label": "精品网游 · 门户产品"},
	"裴兴邦": {"alma_mater": "海淀理工学院电子系", "specialty_cats": [17, 18], "specialty_label": "本地生活 · 地推增长"},
	"程思远": {"alma_mater": "京华大学商学院", "specialty_cats": [18, 7], "specialty_label": "智能终端 · 全域营销"},
	"林致远": {"alma_mater": "申城大学管理学院", "specialty_cats": [19, 1], "specialty_label": "云计算战略 · 资本治理"},
	"卫南舟": {"alma_mater": "沪江交大 · 海外商学院", "specialty_cats": [19, 20], "specialty_label": "硬科技创投 · 战略并购"},
	"陆明川": {"alma_mater": "松江工业大学计算机系", "specialty_cats": [17, 19], "specialty_label": "高并发架构 · 即时通讯"},
	"苏清澜": {"alma_mater": "首都邮电工程学院", "specialty_cats": [2, 4], "specialty_label": "3D 引擎 · 互动内容"},
	"许景明": {"alma_mater": "沪江交通大学软件学院", "specialty_cats": [19, 5], "specialty_label": "云原生底座 · 容器架构"},
	"宋嘉禾": {"alma_mater": "申城大学传播学院", "specialty_cats": [2, 18], "specialty_label": "全球发行 · 爆款营销"},
	"谢长风": {"alma_mater": "京城微电子研究所", "specialty_cats": [16, 15], "specialty_label": "自主处理器 · 服务器架构"},
	"季书瑶": {"alma_mater": "燕京大学商学院", "specialty_cats": [1, 16], "specialty_label": "科创 IPO · 产业并购"},
	"陆星河": {"alma_mater": "江南大学荣誉学院", "specialty_cats": [20, 6], "specialty_label": "基础大模型 · AI 智能体"},
	"艾伦·卡特": {"alma_mater": "五大湖州立大学电机系", "specialty_cats": [16, 20], "specialty_label": "处理器版图 · 硅谷芯片蓝图"},
	"格蕾丝·陈": {"alma_mater": "伯克湾大学计算机系", "specialty_cats": [17, 3], "specialty_label": "浏览器内核 · 渲染引擎"},
	"马库斯·霍尔": {"alma_mater": "西海岸连锁零售一线老兵", "specialty_cats": [18, 7], "specialty_label": "北美连锁渠道 · 退货率管控"},
	"维多利亚·斯特林": {"alma_mater": "东岸理工学院金融工程系", "specialty_cats": [1, 19], "specialty_label": "资本市场 · 反做空攻防"},
	"维克多·奈尔": {"alma_mater": "斯坦湾大学计算机系", "specialty_cats": [19, 17], "specialty_label": "分布式协议 · 一致性存储"},
	"埃琳娜·罗西": {"alma_mater": "北意大利工学院管理工程系", "specialty_cats": [5, 1], "specialty_label": "欧洲合规 · 工业渠道"},
	"丹尼尔·金": {"alma_mater": "东岸理工学院材料与电子系", "specialty_cats": [9, 15], "specialty_label": "板级工艺 · 跨洋接力量产"},
	"莎拉·米勒": {"alma_mater": "西北海岸大学法学院", "specialty_cats": [1, 5], "specialty_label": "企业重组 · 危机并购谈判"},
	"大卫·奥康纳": {"alma_mater": "伯克湾大学计算机系（肄业）", "specialty_cats": [19, 3], "specialty_label": "开源云调度 · 海外数字部署"},
	"林凯文": {"alma_mater": "斯坦湾大学商学院", "specialty_cats": [18, 7], "specialty_label": "海外仓配 · 黑五大促"},
	"索菲亚·沃尔科娃": {"alma_mater": "涅瓦河数理学院数学系", "specialty_cats": [20, 6], "specialty_label": "大模型训练 · 推理压缩"},
	"诺亚·布鲁克斯": {"alma_mater": "五大湖州立大学微电子系", "specialty_cats": [20, 16], "specialty_label": "先进封装 · 多芯片互连"},
}


static func talent_profile(member: Dictionary) -> Dictionary:
	var nm: String = String(member.get("name", ""))
	if LEGEND_REALWORLD_PROFILES.has(nm):
		return (LEGEND_REALWORLD_PROFILES[nm] as Dictionary).duplicate(true)
	if not String(member.get("alma_mater", "")).is_empty() and not String(member.get("specialty_label", "")).is_empty():
		return {
			"alma_mater": String(member["alma_mater"]),
			"specialty_cats": member.get("specialty_cats", []),
			"specialty_label": String(member["specialty_label"]),
		}
	var seed_h: int = absi(int(member.get("id", 0)) * 31 + nm.hash())
	var role: String = String(member.get("role", "software"))
	var alma: String = String(ALMA_MATER_POOL[seed_h % ALMA_MATER_POOL.size()])
	var scats: Array = []
	var slbl: String = "综合软硬件开发"
	match role:
		"software":
			var sw_opts: Array = [
				{"cats": [0, 1], "lbl": "办公与企业财务软件"},
				{"cats": [2, 4], "lbl": "互动游戏与多媒体"},
				{"cats": [3, 5], "lbl": "系统工具与工业内核"},
				{"cats": [17, 19], "lbl": "互联网与云计算平台"},
				{"cats": [6, 20], "lbl": "智能算法与 AI 应用"},
			]
			var pick_sw: Dictionary = sw_opts[seed_h % sw_opts.size()]
			scats = pick_sw["cats"]
			slbl = String(pick_sw["lbl"])
		"hardware":
			var hw_opts: Array = [
				{"cats": [7, 8, 13], "lbl": "商用外设与高速存储"},
				{"cats": [9, 10, 12], "lbl": "图形板卡与网络通讯"},
				{"cats": [11, 15], "lbl": "汉卡排版与工业主板"},
				{"cats": [16, 18, 20], "lbl": "自主芯片与智能终端"},
			]
			var pick_hw: Dictionary = hw_opts[seed_h % hw_opts.size()]
			scats = pick_hw["cats"]
			slbl = String(pick_hw["lbl"])
		"sales":
			var sa_opts: Array = ["高校与部委政企集采", "电脑城与华北分销网络", "品牌渠道与大客户拓展", "线上生态与出海发行"]
			slbl = String(sa_opts[seed_h % sa_opts.size()])
		_:
			var mg_opts: Array = ["财务预算与成本精算", "供应链统筹与行政治理", "投融资与银企关系", "人才梯队与组织管理"]
			slbl = String(mg_opts[seed_h % mg_opts.size()])
	return {"alma_mater": alma, "specialty_cats": scats, "specialty_label": slbl}


static func is_lead_category_specialist(member: Dictionary, category_id: int) -> bool:
	if member.is_empty():
		return false
	var prof: Dictionary = talent_profile(member)
	var scats: Array = prof.get("specialty_cats", [])
	return scats.has(category_id)


static func mentorship_summary(state: GameState) -> Dictionary:
	# 真实中关村“黄埔军校”师徒传承：同部门有资历导师（传奇或核心能力>=88或年龄>=42）时，加速带教 <=34 岁新人成长
	var mentors_by_room: Dictionary = {"lab": 0, "sales": 0, "mgmt": 0}
	var mentee_ids: Dictionary = {}
	var mentor_cnt: int = 0
	for m in state.staff:
		var rm: String = String(m.get("room", "lab"))
		var is_mentor: bool = bool(m.get("legendary", false)) or int(m.get("tech_skill", 60)) >= 88 or int(m.get("biz_skill", 60)) >= 88 or int(m.get("age", 28)) >= 42
		if is_mentor:
			mentors_by_room[rm] = int(mentors_by_room.get(rm, 0)) + 1
			mentor_cnt += 1
	for m2 in state.staff:
		var rm2: String = String(m2.get("room", "lab"))
		if int(mentors_by_room.get(rm2, 0)) > 0 and int(m2.get("age", 28)) <= 34 and not bool(m2.get("legendary", false)):
			mentee_ids[int(m2.get("id", -1))] = true
	return {"mentor_count": mentor_cnt, "mentee_count": mentee_ids.size(), "mentee_ids": mentee_ids}


static func grant_equity_incentive(state: GameState, talent_id: int) -> Dictionary:
	# 真实科技公司核心骨干期权激励（ESOP）：一次性投入 3 倍月薪设立激励份额，忠诚 +20、默契 +15，12 个月免受自然忠诚衰减
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			var until_t: int = int(m.get("esop_until_turn", -1))
			if until_t > state.turn_index:
				return {"ok": false, "msg": "%s 的期权激励锁定期仍在生效中（剩余 %d 个月）。" % [String(m["name"]), until_t - state.turn_index]}
			var cost: int = maxi(2000, effective_monthly_salary(state, m) * 3)
			if state.cash < cost:
				return {"ok": false, "msg": "授予核心骨干期权激励需 ¥%d，当前现金不足。" % cost}
			state.cash -= cost
			state.record_ledger("operating_expense", cost)
			m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 20)
			m["affection"] = mini(100, int(m.get("affection", 40)) + 15)
			m["mood"] = mini(100, int(m.get("mood", 78)) + 20)
			m["needs_raise"] = false
			m["esop_until_turn"] = state.turn_index + 12
			return {"ok": true, "msg": "已授予 %s 核心骨干期权激励（支出 ¥%d）：忠诚 +20（现 %d）、情绪 +20、默契 +15，未来 12 个月锁定军心不衰减！" % [String(m["name"]), cost, int(m["loyalty"])]}
	return {"ok": false, "msg": "未找到该在职员工。"}


static func effective_poach_min_rep(state: GameState) -> int:
	var disc: int = int(EstateSim.office_tier_bonuses(state).get("poach_rep_discount", 0))
	var perk_disc: int = int(state.founder_talent().get("poach_rep_disc", 0))
	return maxi(0, POACH_MIN_REP - disc - perk_disc)


static func poach_min_rep_for_talent(state: GameState, t: Dictionary) -> int:
	var is_free: bool = bool(t.get("free_agent", true))
	if is_free:
		return 0
	var tid: int = int(t.get("id", -1))
	var emp_cid: int = int(t.get("employer_cid", 0))
	if state.poach_discount_ids.has(str(tid)) or (emp_cid > 0 and state.acquired_rival_ids.has(str(emp_cid))):
		return 0
	var base_r: int = effective_poach_min_rep(state)
	var skill_sum: int = int(t.get("tech_skill", 70)) + int(t.get("biz_skill", 70))
	if skill_sum >= 165:
		return base_r + POACH_MASTER_EXTRA_REP
	return base_r


static func poach_employer_info(state: GameState, t: Dictionary) -> Dictionary:
	var emp_cid: int = int(t.get("employer_cid", 0))
	var emp_name: String = String(t.get("employer_name", "")).strip_edges()
	if emp_name.is_empty() and emp_cid > 0:
		emp_name = "中关村友商"
	var tid: int = int(t.get("id", -1))
	var is_acquired: bool = emp_cid > 0 and state.acquired_rival_ids.has(str(emp_cid))
	var infiltrated: bool = state.poach_discount_ids.has(str(tid))
	var emp_cash: int = 600000
	var emp_rep: int = 40
	var emp_rel: int = 0
	for rv in state.rivals:
		if int(rv.get("id", -1)) == emp_cid:
			emp_cash = int(rv.get("cash", 600000))
			emp_rep = int(rv.get("reputation", 40))
			emp_rel = int(rv.get("relation", 0))
			if emp_name.is_empty():
				emp_name = String(rv.get("name", "中关村友商"))
			break
	if is_acquired:
		return {
			"employer_cid": emp_cid,
			"employer_name": emp_name,
			"is_acquired": true,
			"infiltrated": infiltrated,
			"emp_cash": emp_cash,
			"emp_rep": emp_rep,
			"emp_rel": emp_rel,
			"defense_score": 0,
			"defense_label": "已并购 · 可直编",
		}
	var em_def: float = EstateSim.era_economy_mult(state.year)
	var def: int = 12 if emp_cash >= int(round(1200000.0 * em_def)) else (7 if emp_cash >= int(round(650000.0 * em_def)) else 3)
	if emp_rep > state.reputation:
		def += clampi(int(round(float(emp_rep - state.reputation) * 0.45)), 0, 15)
	elif state.reputation > emp_rep + 10:
		def -= 5
	var leg_loy: int = int(t.get("loyalty", 75))
	def += clampi(int(round(float(leg_loy - 65) * 0.35)), 0, 12)
	if emp_rel <= -25:
		def += 5
	if infiltrated:
		def -= 14
	def = clampi(def, 4, 38)
	var def_lbl: String = "防守严密" if def >= 22 else ("防守稳固" if def >= 13 else "防线松动")
	return {
		"employer_cid": emp_cid,
		"employer_name": emp_name,
		"is_acquired": false,
		"infiltrated": infiltrated,
		"emp_cash": emp_cash,
		"emp_rep": emp_rep,
		"emp_rel": emp_rel,
		"defense_score": def,
		"defense_label": def_lbl,
	}


static func poach_preferred_strategy(t: Dictionary) -> Dictionary:
	var arch: String = NpcEventSim.staff_archetype(t)
	match arch:
		"tech_purist":
			return {"id": "vision", "label": "登门论道 · 共话技术蓝图", "hint": "极客看重硬核研发舞台与技术愿景，论道攻心事半功倍"}
		"profit_driven":
			return {"id": "banquet", "label": "私人晚宴 · 把酒深交", "hint": "实干干将重回报与一线话语权，私宴交心最易破冰"}
		"ambitious_star":
			return {"id": "headhunter", "label": "顶级猎头 · 匿名期权摸底", "hint": "野心干将看重高举高打的期权与回报，猎头密案最对胃口"}
		_:
			return {"id": "prestige", "label": "总部实景邀访 · 展现实力", "hint": "稳健老兵重视企业底蕴、商誉与稳固平台，登门邀访最能打动"}


static func get_poach_state(state: GameState, data: DataLoader, talent_id: int) -> Dictionary:
	return get_poach_state_for_dict(state, data.talents_by_id.get(talent_id, {}))


static func get_poach_state_for_dict(state: GameState, t: Dictionary) -> Dictionary:
	var talent_id: int = int(t.get("id", -1))
	var key: String = str(talent_id)
	var raw: Dictionary = state.poach_talks.get(key, {}) as Dictionary
	var emp: Dictionary = poach_employer_info(state, t)
	var is_acq: bool = bool(emp.get("is_acquired", false))
	var will_v: int = 100 if is_acq else clampi(int(raw.get("willingness", 0)), 0, 100)
	var alert_v: int = 0 if is_acq else clampi(int(raw.get("alertness", 0)), 0, 100)
	var last_t: int = int(raw.get("last_talk_turn", -99))
	var cd_until: int = int(raw.get("cooldown_until_turn", -1))
	var cd_left: int = 0 if is_acq else maxi(0, cd_until - state.turn_index)
	var talks_done: int = int(raw.get("talks_done", 0))
	var counters: int = int(raw.get("counter_offers", 0))
	var pref: Dictionary = poach_preferred_strategy(t)
	var fb: String = String(raw.get("last_feedback", ""))
	if fb.is_empty():
		var emp_nm: String = String(emp.get("employer_name", "原东家"))
		if is_acq:
			fb = "“贵司已并购 %s，我愿直接率队归编，共赴下一程！”" % emp_nm
		elif bool(emp.get("infiltrated", false)):
			fb = "“猎头朋友已帮您递过话了，我对贵司颇有兴趣，不妨详谈条件。”"
		elif will_v >= 75:
			fb = "“坦白说我心意已决，只要贵司给出像样的筹码和舞台，随时可以办交接！”"
		elif will_v >= 50:
			fb = "“贵司的诚意我看到了，但离开 %s 不是小事，正式邀约条件得够分量。”" % emp_nm
		elif will_v >= 25:
			fb = "“%s 对我不薄，咱们先保持联系，我还想再看看贵司的实力和布局。”" % emp_nm
		else:
			var custom_q: String = String(t.get("quote", "")).strip_edges()
			if not custom_q.is_empty():
				fb = custom_q
			elif emp_nm.is_empty():
				fb = "“我现在自由身干得挺顺心，没必要仓促加入。若无足够诚意和舞台，免开尊口。”"
			else:
				fb = "“我在 %s 干得好好的，没理由贸然跳槽。若无足够诚意，免开尊口。”" % emp_nm
	return {
		"talent_id": talent_id,
		"willingness": will_v,
		"alertness": alert_v,
		"talks_done": talks_done,
		"last_talk_turn": last_t,
		"talked_this_month": (last_t == state.turn_index),
		"cooldown_left": cd_left,
		"counter_offers": counters,
		"employer": emp,
		"preferred": pref,
		"min_rep": poach_min_rep_for_talent(state, t),
		"dialogue": fb,
	}


static func _is_sv_talent(t: Dictionary) -> bool:
	return String(t.get("city", "")) == "sv" or String(t.get("region", "")) == "sv"


static func _sv_sign_mult(state: GameState, t: Dictionary) -> float:
	if not _is_sv_talent(t):
		return 1.0
	var m: float = SiliconValleySim.sv_sign_bonus_mult(state.year, state.month)
	if String(state.strategic_vc.get("id", "")) == "vc_dunegeek" and String(state.strategic_vc.get("status", "")) in ["active", "exited_ipo"]:
		m *= 0.70
	return m


static func _poach_scaled_salary(state: GameState, t: Dictionary) -> int:
	var base_sal: int = int(t.get("monthly_salary", 600))
	if _is_sv_talent(t):
		var sv_b: int = int(t.get("sv_base_salary", base_sal))
		return maxi(400, int(round(float(sv_b) * EstateSim.era_wage_mult(state.year) * SiliconValleySim.sv_wage_conv(state.year) / 100.0)) * 100)
	return maxi(200, int(round(float(base_sal) * EstateSim.era_wage_mult(state.year) / 50.0)) * 50)


static func poach_base_fee(state: GameState, t: Dictionary) -> int:
	if bool(t.get("free_agent", true)):
		return 0
	var sal: int = _poach_scaled_salary(state, t)
	var tid: int = int(t.get("id", -1))
	var emp_cid: int = int(t.get("employer_cid", 0))
	var raw_talk: Dictionary = state.poach_talks.get(str(tid), {}) as Dictionary
	var counters: int = int(raw_talk.get("counter_offers", 0))
	var mult: float = float(POACH_SALARY_MULT) * (1.0 + float(counters) * 0.15) * _sv_sign_mult(state, t)
	var fee: int = int(round(float(sal) * mult / 100.0)) * 100
	if emp_cid > 0 and state.acquired_rival_ids.has(str(emp_cid)):
		return maxi(1000, int(round(float(fee) * 0.30 / 100.0)) * 100)
	if state.poach_discount_ids.has(str(tid)):
		return maxi(1500, int(round(float(fee) * 0.50 / 100.0)) * 100)
	return fee


static func poach_approach_preview(state: GameState, data: DataLoader, talent_id: int) -> Array:
	var t: Dictionary = data.talents_by_id.get(talent_id, {})
	if t.is_empty():
		return []
	var ps: Dictionary = get_poach_state(state, data, talent_id)
	var emp: Dictionary = ps["employer"] as Dictionary
	var pref_id: String = String((ps["preferred"] as Dictionary).get("id", "vision"))
	var em: float = EstateSim.era_ops_mult(state.year)
	var c_vis: int = maxi(1000, int(round(1500.0 * em / 100.0)) * 100)
	var c_ban: int = maxi(2500, int(round(4200.0 * em / 200.0)) * 200)
	var c_hh: int = maxi(5000, int(round(8500.0 * em / 500.0)) * 500)
	var c_pre: int = maxi(1500, int(round(2200.0 * em / 200.0)) * 200)
	var has_flagship: bool = false
	for op in state.own_products:
		if int(op.get("weighted_score", 0)) >= 78:
			has_flagship = true
			break
	var clout_ok: bool = state.reputation >= int(emp.get("emp_rep", 40)) or state.office_tier >= 3
	var def_s_p: int = int(emp.get("defense_score", 15))
	var vis_lo: int = 13 if def_s_p >= 22 else 16
	var vis_hi: int = 19 if def_s_p >= 22 else 22
	return [
		{
			"id": "vision",
			"title": "登门论道 · 共话技术蓝图",
			"cost": c_vis,
			"alert_delta": 8,
			"gain_hint": "+%d~%d 动心" % [vis_lo, vis_hi] + ("（自研旗舰+6）" if has_flagship else ""),
			"desc": "以产品理想与研发自主权相邀，花费低且不易打草惊蛇。",
			"preferred": (pref_id == "vision"),
			"btn": "登门论道",
		},
		{
			"id": "banquet",
			"title": "私人晚宴 · 把酒深度交心",
			"cost": c_ban,
			"alert_delta": 16,
			"gain_hint": "+22~29 动心" + ("（高档总部+5）" if state.office_tier >= 2 else ""),
			"desc": "海淀私宴拉近私交并探明对方在原公司的真实委屈，动心快但易传出风声。",
			"preferred": (pref_id == "banquet"),
			"btn": "设宴深谈",
		},
		{
			"id": "headhunter",
			"title": "顶级猎头 · 匿名密案接触",
			"cost": c_hh,
			"alert_delta": 5,
			"gain_hint": "+26~34 动心 · 极低警觉",
			"desc": "委托专业猎头私下递交高薪期权意向书，高投入换高推进且几乎不惊动原东家。",
			"preferred": (pref_id == "headhunter"),
			"btn": "派猎头密约",
		},
		{
			"id": "prestige",
			"title": "总部实景邀访 · 展现平台实力",
			"cost": c_pre,
			"alert_delta": 12,
			"gain_hint": "+24~32 动心（平台占优）" if clout_ok else "+11~17 动心（声望弱于原东家）",
			"desc": "邀请对方考察我司总部与研发阵容，声望超原东家或拥有 Lv.3 总部时效果倍增。",
			"preferred": (pref_id == "prestige"),
			"btn": "邀访总部",
		},
	]


static func approach_poach_target(state: GameState, data: DataLoader, talent_id: int, strategy: String, rng: RandomNumberGenerator) -> Dictionary:
	if state.hired_talent_ids.has(str(talent_id)):
		return {"ok": false, "msg": "该名将已在您麾下效力。"}
	if not data.talents_by_id.has(talent_id):
		return {"ok": false, "msg": "人才库中未找到此人。"}
	var t: Dictionary = data.talents_by_id[talent_id]
	if bool(t.get("free_agent", true)):
		return {"ok": false, "msg": "该人才为在野专才，可直接招募无需挖角谈判。"}
	if int(t.get("appear_year", 1984)) > state.year:
		return {"ok": false, "msg": "%s 尚未踏入中关村。" % String(t.get("name", ""))}
	if current_talent_age(state, t) >= 62:
		return {"ok": false, "msg": "%s 已年满 62 岁退隐江湖，不再出山应聘。" % String(t.get("name", ""))}
	var ps: Dictionary = get_poach_state(state, data, talent_id)
	var min_r: int = int(ps["min_rep"])
	var emp: Dictionary = ps["employer"] as Dictionary
	var emp_nm: String = String(emp.get("employer_name", "中关村友商"))
	if state.reputation < min_r:
		return {"ok": false, "msg": "【%s】目前任【%s】%s，须公司声望达到 %d（或商战【猎头渗透】）才愿私下见面！" % [
			String(t.get("name", "")), emp_nm, String(t.get("employer_title", "核心高管")), min_r
		]}
	if bool(emp.get("is_acquired", false)):
		return {"ok": false, "msg": "【%s】已被我司并购，无需攻心，可直接发签约书归编！" % emp_nm}
	if int(ps["cooldown_left"]) > 0:
		return {"ok": false, "msg": "【%s】刚婉拒邀约且原东家正在严防，须等待 %d 个月冷静期后再接触。" % [String(t.get("name", "")), int(ps["cooldown_left"])]}
	if bool(ps["talked_this_month"]):
		return {"ok": false, "msg": "本月已与【%s】私下接触过 1 次，过于频繁会直接暴露，请下月再约（若动心度已达 50%% 可直接递交签约书）。" % String(t.get("name", ""))}

	var opts: Array = poach_approach_preview(state, data, talent_id)
	var chosen: Dictionary = {}
	for o in opts:
		if String((o as Dictionary).get("id", "")) == strategy:
			chosen = o as Dictionary
			break
	if chosen.is_empty():
		return {"ok": false, "msg": "未知的挖角公关策略。"}
	var cost: int = int(chosen.get("cost", 0))
	if state.cash < cost:
		return {"ok": false, "msg": "执行【%s】需经费 ¥%d，当前现金不足。" % [String(chosen["title"]), cost]}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)

	var is_pref: bool = bool(chosen.get("preferred", false))
	var def_s: int = int(emp.get("defense_score", 15))
	var gain: int = 0
	var alert_add: int = int(chosen.get("alert_delta", 10))
	match strategy:
		"vision":
			gain = rng.randi_range(16, 22)
			for op in state.own_products:
				if int(op.get("weighted_score", 0)) >= 78:
					gain += 6
					break
			if def_s >= 22:
				gain -= 3
		"banquet":
			gain = rng.randi_range(22, 29)
			if state.office_tier >= 2:
				gain += 5
		"headhunter":
			gain = rng.randi_range(26, 34)
			if bool(emp.get("infiltrated", false)):
				gain += 6
		"prestige":
			if state.reputation >= int(emp.get("emp_rep", 40)) or state.office_tier >= 3:
				gain = rng.randi_range(24, 32)
			else:
				gain = rng.randi_range(11, 17)
	if is_pref:
		gain += 10
	gain = maxi(8, gain)

	var key: String = str(talent_id)
	var rec: Dictionary = (state.poach_talks.get(key, {}) as Dictionary).duplicate(true)
	var old_w: int = int(rec.get("willingness", 0))
	var new_w: int = mini(100, old_w + gain)
	var new_a: int = mini(100, int(rec.get("alertness", 0)) + alert_add)
	rec["willingness"] = new_w
	rec["alertness"] = new_a
	rec["talks_done"] = int(rec.get("talks_done", 0)) + 1
	rec["last_talk_turn"] = state.turn_index

	var pref_tag: String = "（投其所好 +10！）" if is_pref else ""
	var alert_warn: String = ""
	if new_a >= 65:
		var emp_cid: int = int(emp.get("employer_cid", 0))
		if emp_cid > 0:
			RivalrySim.adjust_rival_relation(state, emp_cid, -6)
		alert_warn = " 警报：【%s】已察觉风声并加强盯防（关系 -6），建议先停手避风头或改用高阶期权包！" % emp_nm
		rec["last_feedback"] = "“咱们动静有点大了，%s 老板刚才特意找我谈话探口风……接下来得更谨慎！”" % emp_nm
	elif is_pref:
		rec["last_feedback"] = "“您这番安排真是说到我心坎里了！%s 久不给我施展空间，咱们可以进一步谈具体条件了。”" % emp_nm
	elif new_w >= 75:
		rec["last_feedback"] = "“经过这几轮深谈，我基本认可贵司的前景了。只要正式签约条件到位，我可以动身。”"
	elif new_w >= POACH_OFFER_MIN_WILLINGNESS:
		rec["last_feedback"] = "“听完您的方案我确实动了心思，可以开始谈正式待遇了——不过筹码太薄我可不敢冒这个险。”"
	else:
		rec["last_feedback"] = "“多谢盛情款待，贵司确实有些想法，但我还需要再观察观察。”"
	state.poach_talks[key] = rec
	return {
		"ok": true,
		"msg": "【%s】推进成功（支出 %s）：%s 跳槽动心度 +%d%s → %d%%，原东家警觉 +%d → %d%%。%s" % [
			String(chosen["title"]), ThemeFactory.fmt_compact_money(cost), String(t.get("name", "")),
			gain, pref_tag, new_w, alert_add, new_a, alert_warn
		],
		"willingness": new_w,
		"alertness": new_a,
	}


static func poach_offer_preview(state: GameState, data: DataLoader, talent_id: int, package_tier: String = "standard") -> Dictionary:
	var t: Dictionary = data.talents_by_id.get(talent_id, {})
	if t.is_empty():
		return {"can_offer": false, "reason": "未找到人才"}
	var ps: Dictionary = get_poach_state(state, data, talent_id)
	var emp: Dictionary = ps["employer"] as Dictionary
	var is_acq: bool = bool(emp.get("is_acquired", false))
	var sal: int = _poach_scaled_salary(state, t)
	var base_fee: int = poach_base_fee(state, t)
	var arch: String = NpcEventSim.staff_archetype(t)

	var fee_mult: float = 1.0
	var sal_mult: float = 1.15
	var pkg_bonus: float = 0.0
	var init_loy: int = 70
	var title_s: String = "标准挖角签约包"
	var perk_s: String = "常规违约转会 + 1.15× 跳槽月薪"
	if package_tier == "premium":
		fee_mult = 1.45
		sal_mult = 1.35
		pkg_bonus = 22.0
		init_loy = 78
		title_s = "重金高薪挖角包"
		perk_s = "成功率 +22% · 1.35× 高薪入职 · 初始忠诚 78"
	elif package_tier == "partner":
		fee_mult = 1.90
		sal_mult = 1.25
		pkg_bonus = 36.0 + (8.0 if arch in ["ambitious_star", "tech_purist"] else 0.0)
		init_loy = 86
		title_s = "合伙人期权挖角包"
		perk_s = "成功率 +%d%% · 12月期权锁 · 忠诚 86 / 默契 55" % int(pkg_bonus)

	var fee: int = maxi(1000, int(round(float(base_fee) * fee_mult / 100.0)) * 100)
	var new_sal: int = maxi(sal, int(round(float(sal) * sal_mult / 50.0)) * 50)
	var deposit: int = maxi(500, int(round(float(fee) * 0.25 / 100.0)) * 100)
	var will_v: int = int(ps["willingness"])
	var alert_v: int = int(ps["alertness"])
	var def_s: int = int(emp.get("defense_score", 15))
	var inf_bonus: float = 15.0 if bool(emp.get("infiltrated", false)) else 0.0

	var chance: int = 100
	if not is_acq:
		var raw_c: float = (float(will_v) - 35.0) * 1.05 + pkg_bonus - float(def_s) * 0.75 - float(alert_v) * 0.40 + inf_bonus
		var cap_c: int = 98 if (will_v >= 100 and package_tier == "partner" and alert_v <= 45) else 95
		chance = clampi(int(round(raw_c)), 10, cap_c)

	var can_offer: bool = true
	var reason: String = ""
	var min_r: int = int(ps["min_rep"])
	if state.reputation < min_r:
		can_offer = false
		reason = "需声望 ≥ %d" % min_r
	elif int(ps["cooldown_left"]) > 0:
		can_offer = false
		reason = "冷静期余 %d 月" % int(ps["cooldown_left"])
	elif not is_acq and will_v < POACH_OFFER_MIN_WILLINGNESS:
		can_offer = false
		reason = "动心度需 ≥ %d%%（先攻心公关）" % POACH_OFFER_MIN_WILLINGNESS
	elif state.staff.size() >= EstateSim.total_staff_capacity(state):
		can_offer = false
		reason = "工位已满"
	elif state.cash < fee:
		can_offer = false
		reason = "现金不足"

	return {
		"tier": package_tier,
		"title": title_s,
		"perk": perk_s,
		"fee": fee,
		"deposit_if_fail": deposit,
		"new_salary": new_sal,
		"sal_mult": sal_mult,
		"init_loyalty": init_loy,
		"success_pct": chance,
		"can_offer": can_offer,
		"reason": reason,
		"is_acquired": is_acq,
	}


static func submit_poach_offer(state: GameState, data: DataLoader, talent_id: int, room: String, package_tier: String, rng: RandomNumberGenerator) -> Dictionary:
	if state.hired_talent_ids.has(str(talent_id)):
		return {"ok": false, "msg": "该名将已在您麾下效力。"}
	if not data.talents_by_id.has(talent_id):
		return {"ok": false, "msg": "人才库中未找到此人。"}
	var t: Dictionary = data.talents_by_id[talent_id]
	if _is_sv_talent(t) and not state.sv_opened:
		return {"ok": false, "msg": "请先开通硅谷据点后再洽谈招募湾区人才。"}
	if bool(t.get("free_agent", true)):
		return hire_talent(state, data, talent_id, room)
	if int(t.get("appear_year", 1984)) > state.year:
		return {"ok": false, "msg": "%s 尚未踏入中关村。" % String(t.get("name", ""))}
	if current_talent_age(state, t) >= 62:
		return {"ok": false, "msg": "%s 已年满 62 岁退隐江湖，不再出山应聘。" % String(t.get("name", ""))}
	var cap: int = EstateSim.total_staff_capacity(state)
	if state.staff.size() >= cap:
		return {"ok": false, "msg": "办公工位已满（%d/%d），请先扩建写字楼。" % [state.staff.size(), cap]}

	var prev: Dictionary = poach_offer_preview(state, data, talent_id, package_tier)
	if not bool(prev.get("can_offer", false)):
		return {"ok": false, "msg": "当前无法递交签约书：%s。" % String(prev.get("reason", "条件不足"))}

	var ps: Dictionary = get_poach_state(state, data, talent_id)
	var emp: Dictionary = ps["employer"] as Dictionary
	var emp_nm: String = String(emp.get("employer_name", "中关村友商"))
	var emp_cid: int = int(emp.get("employer_cid", 0))
	var is_acq: bool = bool(prev.get("is_acquired", false))
	var fee: int = int(prev["fee"])
	var chance: int = int(prev["success_pct"])
	var roll: int = 0 if is_acq else rng.randi_range(1, 100)
	var key: String = str(talent_id)

	if not is_acq and roll > chance:
		# 谈崩：损失 25% 猎头定金 + 原东家加薪截胡（警觉+35、动心-20、冷静期2月、关系-12）
		var dep: int = mini(state.cash, int(prev["deposit_if_fail"]))
		state.cash -= dep
		state.record_ledger("operating_expense", dep)
		var rec: Dictionary = (state.poach_talks.get(key, {}) as Dictionary).duplicate(true)
		var nxt_w: int = maxi(15, int(rec.get("willingness", int(ps["willingness"]))) - 20)
		var nxt_a: int = mini(100, int(rec.get("alertness", int(ps["alertness"]))) + 35)
		rec["willingness"] = nxt_w
		rec["alertness"] = nxt_a
		rec["counter_offers"] = int(rec.get("counter_offers", 0)) + 1
		rec["cooldown_until_turn"] = state.turn_index + POACH_COOLDOWN_MONTHS
		rec["last_talk_turn"] = state.turn_index
		rec["last_feedback"] = "“实在抱歉，%s 董事长连夜加薪升职强留，我一时走不开。等风头过去再谈吧！”" % emp_nm
		state.poach_talks[key] = rec
		if emp_cid > 0:
			RivalrySim.adjust_rival_relation(state, emp_cid, -12)
		var fail_msg_p: String = "挖角受挫！【%s】婉拒了本次【%s】（把握 %d%%）！原东家【%s】连夜加薪截胡，损失定金 %s，对方警觉飙至 %d%%、动心回落至 %d%%，进入 %d 个月冷静期。" % [
			String(t.get("name", "")), String(prev["title"]), chance, emp_nm,
			ThemeFactory.fmt_compact_money(dep), nxt_a, nxt_w, POACH_COOLDOWN_MONTHS
		]
		state.add_inbox_message("talent", "挖角受挫", "挖角 %s 受挫" % String(t.get("name", "")), fail_msg_p, "danger")
		return {"ok": false, "poach_failed": true, "msg": fail_msg_p}

	# 签约成功！
	state.cash -= fee
	state.record_ledger("operating_expense", fee)
	var non_compete_note: String = ""
	if not is_acq and int(ps["alertness"]) >= 50:
		if state.legal_shield_active:
			non_compete_note = " 原东家试图发竞业律师函截胡，被我司【企业法务防火墙】当场挡回！"
		else:
			var nc_fee: int = mini(maxi(0, state.cash), int(round(float(fee) * 0.20 / 100.0)) * 100)
			state.cash -= nc_fee
			state.record_ledger("operating_expense", nc_fee)
			non_compete_note = " 因原东家警觉偏高，额外支付竞业和解金 %s！" % ThemeFactory.fmt_compact_money(nc_fee)

	var assigned_room: String = room if not room.is_empty() else default_room_for_role(String(t.get("role", "software")))
	var member: Dictionary = {
		"id": talent_id,
		"name": String(t.get("name", "工程师")),
		"gender": String(t.get("gender", "男")),
		"age": current_talent_age(state, t),
		"role": String(t.get("role", "software")),
		"room": assigned_room,
		"tech_skill": int(t.get("tech_skill", 70)),
		"biz_skill": int(t.get("biz_skill", 70)),
		"loyalty": int(prev["init_loyalty"]),
		"mood": 82,
		"affection": 55 if package_tier == "partner" else 42,
		"monthly_salary": int(prev["new_salary"]),
		"legendary": bool(t.get("legendary", false)),
		"former_company": emp_nm,
		"region": "sv" if _is_sv_talent(t) else "zgc",
		"city": "sv" if _is_sv_talent(t) else "zgc",
		"sv_base_salary": int(t.get("sv_base_salary", t.get("monthly_salary", 0))) if _is_sv_talent(t) else 0,
		"sv_salary_mult": float(prev.get("sal_mult", 1.0)) if _is_sv_talent(t) else 1.0,
	}
	if _is_sv_talent(t):
		SiliconValleySim.record_bubble_deal(state, "talent_%d" % talent_id)
	if package_tier == "partner":
		member["esop_until_turn"] = state.turn_index + 12
	var prof_h: Dictionary = talent_profile(member)
	member["alma_mater"] = String(prof_h.get("alma_mater", ""))
	member["specialty_cats"] = prof_h.get("specialty_cats", [])
	member["specialty_label"] = String(prof_h.get("specialty_label", ""))
	state.staff.append(member)
	if not state.staff_backfill.is_empty():
		_prune_backfill(state)
	state.hired_talent_ids[key] = true
	state.poach_talks.erase(key)
	state.poach_discount_ids.erase(key)

	if bool(member["legendary"]):
		state.add_chronicle("名将加盟", "历经多轮密约攻心，延揽中关村传奇【%s】（原 %s）出任%s核心骨干！" % [String(member["name"]), emp_nm, String(ROOM_LABELS.get(assigned_room, assigned_room))])
		state.add_reputation(3)
	else:
		state.add_inbox_message("talent", "挖角成功", "成功挖角 %s" % String(member["name"]), "从【%s】延揽 %s 加入%s（转会费 %s · 月薪 ¥%d）。" % [emp_nm, String(member["name"]), String(ROOM_LABELS.get(assigned_room, assigned_room)), ThemeFactory.fmt_compact_money(fee), int(member["monthly_salary"])], "gold")
	var rd_hint: String = ""
	if assigned_room == "lab" and ProgressionSim.unlock_feature(state, "research"):
		rd_hint = " 顶部【研发中心】同步解锁！"
	if not is_acq and emp_cid > 0:
		RivalrySim.adjust_rival_relation(state, emp_cid, -25)
	EstateSim.refresh_office_tier(state)
	var rel_tag: String = "并购归编" if is_acq else "与【%s】关系 -25" % emp_nm
	return {
		"ok": true,
		"poach_success": true,
		"msg": "挖角成功！%s 接受【%s】加盟%s（转会费 %s · 入职月薪 ¥%d · %s）！%s%s" % [
			String(member["name"]), String(prev["title"]), String(ROOM_LABELS.get(assigned_room, assigned_room)),
			ThemeFactory.fmt_compact_money(fee), int(member["monthly_salary"]), rel_tag, non_compete_note, rd_hint
		],
		"member": member,
	}


static func tick_monthly_poach_talks(state: GameState) -> void:
	if state == null or state.poach_talks.is_empty():
		return
	var to_clean: Array = []
	for k in state.poach_talks.keys():
		if state.hired_talent_ids.has(String(k)):
			to_clean.append(k)
			continue
		var rec: Dictionary = state.poach_talks[k] as Dictionary
		var alert_v: int = maxi(0, int(rec.get("alertness", 0)) - 12)
		var will_v: int = int(rec.get("willingness", 0))
		var last_t: int = int(rec.get("last_talk_turn", -99))
		if will_v > 0 and (state.turn_index - last_t) >= 2:
			will_v = maxi(0, will_v - 6)
		rec["alertness"] = alert_v
		rec["willingness"] = will_v
		state.poach_talks[k] = rec
	for ck in to_clean:
		state.poach_talks.erase(ck)


static func current_talent_age(state: GameState, t: Dictionary) -> int:
	var base_a: int = int(t.get("age", 28))
	if state == null:
		return base_a
	var app_y: int = int(t.get("appear_year", state.year))
	return base_a + maxi(0, state.year - app_y)


static func expected_fair_salary(state: GameState, m: Dictionary) -> int:
	var peak_sk: int = maxi(int(m.get("tech_skill", 65)), int(m.get("biz_skill", 65)))
	var is_leg: bool = bool(m.get("legendary", false))
	var base_w: float = (300.0 + float(maxi(0, peak_sk - 55)) * 14.0) * (1.45 if is_leg else 1.0)
	var yr: int = state.year if state != null else 1984
	var mult_w: float = EstateSim.era_wage_mult(yr) if state != null else 1.0
	if _is_sv_talent(m):
		var sv_b: int = int(m.get("sv_base_salary", 0))
		if sv_b > 0:
			base_w = maxf(base_w, float(sv_b))
		return maxi(400, int(round(base_w * mult_w * SiliconValleySim.sv_wage_conv(yr) / 100.0)) * 100)
	return maxi(300, int(round(base_w * mult_w / 50.0)) * 50)


static func staff_mood_info(state: GameState, m: Dictionary) -> Dictionary:
	var mood_v: int = clampi(int(m.get("mood", 78)), 0, 100)
	var cur_s: int = current_base_salary(state, m)
	var fair_s: int = expected_fair_salary(state, m)
	var underpaid: bool = cur_s < int(round(float(fair_s) * 0.85))
	var needs_r: bool = bool(m.get("needs_raise", false)) or (underpaid and mood_v < 68)
	var lbl: String = "状态平稳"
	var col: Color = ThemeFactory.COL_TEXT_SUB
	if mood_v >= 82 and not needs_r:
		lbl = "干劲十足"; col = ThemeFactory.COL_GREEN_DARK
	elif mood_v < 42:
		lbl = "急需加薪" if needs_r else "情绪低落"; col = ThemeFactory.COL_RED_DARK
	elif needs_r:
		lbl = "期望加薪"; col = ThemeFactory.COL_AMBER_HOVER
	elif mood_v < 58:
		lbl = "略显疲惫"; col = ThemeFactory.COL_AMBER_HOVER
	return {"mood": mood_v, "label": lbl, "color": col, "fair_salary": fair_s, "underpaid": underpaid, "needs_raise": needs_r}


static func _decorate_candidate(state: GameState, t: Dictionary) -> Dictionary:
	var tid: int = int(t.get("id", -1))
	var copy: Dictionary = t.duplicate(true)
	copy["age"] = current_talent_age(state, t)
	var is_free: bool = bool(t.get("free_agent", true))
	var sal: int = _poach_scaled_salary(state, t)
	copy["monthly_salary"] = sal
	var raw_poach: int = 0 if is_free else poach_base_fee(state, t)
	if raw_poach > 0 and state.poach_discount_ids.has(str(tid)):
		copy["poach_discounted"] = true
	copy["poach_fee"] = raw_poach
	copy["min_rep"] = poach_min_rep_for_talent(state, t)
	if not is_free:
		var ps_d: Dictionary = get_poach_state_for_dict(state, t)
		copy["poach_willingness"] = int(ps_d["willingness"])
		copy["poach_alertness"] = int(ps_d["alertness"])
		copy["poach_cooldown_left"] = int(ps_d["cooldown_left"])
		copy["employer_defense_label"] = String((ps_d["employer"] as Dictionary).get("defense_label", "防守稳固"))
		copy["employer_acquired"] = bool((ps_d["employer"] as Dictionary).get("is_acquired", false))
	var prof_c: Dictionary = talent_profile(copy)
	copy["alma_mater"] = String(prof_c.get("alma_mater", ""))
	copy["specialty_cats"] = prof_c.get("specialty_cats", [])
	copy["specialty_label"] = String(prof_c.get("specialty_label", ""))
	return copy


static func market_candidates(state: GameState, data: DataLoader) -> Array:
	# 海淀人才市场（开通硅谷后同步合入湾区自由专才；传奇人物归属各自公司）
	var out: Array = []
	var pool: Array = []
	pool.append_array(data.talents)
	if state.sv_opened and not data.sv_talents.is_empty():
		pool.append_array(data.sv_talents)
	for t in pool:
		var tid: int = int(t.get("id", -1))
		if state.hired_talent_ids.has(str(tid)):
			continue
		if int(t.get("appear_year", 1984)) > state.year:
			continue
		if current_talent_age(state, t) >= 62:
			continue
		if not bool(t.get("free_agent", true)):
			continue
		out.append(_decorate_candidate(state, t))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (int(a.get("tech_skill", 0)) + int(a.get("biz_skill", 0))) > (int(b.get("tech_skill", 0)) + int(b.get("biz_skill", 0)))
	)
	return out


static func rival_legends(state: GameState, data: DataLoader) -> Array:
	# 友商名将录（开通硅谷后合入 12 位湾区传奇，需满足声望或猎头渗透后挖角）
	var out: Array = []
	var pool: Array = []
	pool.append_array(data.talents)
	if state.sv_opened and not data.sv_talents.is_empty():
		pool.append_array(data.sv_talents)
	for t in pool:
		var tid: int = int(t.get("id", -1))
		if state.hired_talent_ids.has(str(tid)):
			continue
		if int(t.get("appear_year", 1984)) > state.year:
			continue
		if current_talent_age(state, t) >= 62:
			continue
		if bool(t.get("free_agent", true)):
			continue
		out.append(_decorate_candidate(state, t))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = 1 if bool(a.get("poach_discounted", false)) else 0
		var db: int = 1 if bool(b.get("poach_discounted", false)) else 0
		if da != db:
			return da > db
		return (int(a.get("tech_skill", 0)) + int(a.get("biz_skill", 0))) > (int(b.get("tech_skill", 0)) + int(b.get("biz_skill", 0)))
	)
	return out


static func legends_for_company(state: GameState, data: DataLoader, company_id: int) -> Array:
	var out: Array = []
	for leg in rival_legends(state, data):
		if int(leg.get("employer_cid", -1)) == company_id:
			out.append(leg)
	return out


static func available_candidates(state: GameState, data: DataLoader) -> Array:
	var out: Array = market_candidates(state, data)
	out.append_array(rival_legends(state, data))
	return out


static func default_room_for_role(role: String) -> String:
	if role == "software" or role == "hardware":
		return "lab"
	if role == "sales":
		return "sales"
	return "mgmt"


static func _signing_fee(state: GameState, t: Dictionary, salary: int) -> int:
	return maxi(200, roundi(float(salary) * _sv_sign_mult(state, t) / 100.0) * 100)


static func hire_talent(state: GameState, data: DataLoader, talent_id: int, room: String = "", bypass_poach_guard: bool = false) -> Dictionary:
	if state.hired_talent_ids.has(str(talent_id)):
		return {"ok": false, "msg": "该人才已在您麾下效力。"}
	if not data.talents_by_id.has(talent_id):
		return {"ok": false, "msg": "人才库中未找到此人。"}
	var cap: int = EstateSim.total_staff_capacity(state)
	if state.staff.size() >= cap:
		return {"ok": false, "msg": "办公工位已满（%d/%d），请先在大地图租楼或扩建。" % [state.staff.size(), cap]}

	var t: Dictionary = data.talents_by_id[talent_id]
	if _is_sv_talent(t) and not state.sv_opened:
		return {"ok": false, "msg": "请先开通硅谷据点后再招募湾区人才。"}
	if int(t.get("appear_year", 1984)) > state.year:
		return {"ok": false, "msg": "%s 尚未踏入中关村（预计 %d 年登场）。" % [String(t.get("name", "")), int(t.get("appear_year", 1985))]}
	if current_talent_age(state, t) >= 62:
		return {"ok": false, "msg": "%s 已年满 62 岁退隐江湖，不再出山应聘。" % String(t.get("name", ""))}
	var is_free: bool = bool(t.get("free_agent", true))
	var sal: int = _poach_scaled_salary(state, t)
	var emp_name: String = String(t.get("employer_name", "中关村友商"))
	var emp_cid: int = int(t.get("employer_cid", 0))
	var min_poach_rep: int = poach_min_rep_for_talent(state, t)
	if not is_free and not bypass_poach_guard:
		if state.reputation < min_poach_rep:
			return {"ok": false, "msg": "【%s】目前任【%s】%s，须公司声望达到 %d（或在商战中心执行【猎头渗透】）才愿私下接洽！" % [
				String(t.get("name", "")), emp_name, String(t.get("employer_title", "核心高管")), min_poach_rep
			]}
		if not (emp_cid > 0 and state.acquired_rival_ids.has(str(emp_cid))):
			return {"ok": false, "msg": "【%s】现任【%s】核心骨干，无法直接一步挖走！请点击【密约洽谈挖角】分轮攻心并递交签约筹码。" % [
				String(t.get("name", "")), emp_name
			]}
	var fee: int = _signing_fee(state, t, sal) if is_free else poach_base_fee(state, t)
	if state.cash < fee:
		return {"ok": false, "msg": "%s需 ¥%d，当前现金不足。" % ["签约费用" if is_free else "重金挖角违约金", fee]}
	state.cash -= fee
	state.record_ledger("operating_expense", fee)
	var assigned_room: String = room if not room.is_empty() else default_room_for_role(String(t.get("role", "software")))
	var member: Dictionary = {
		"id": talent_id,
		"name": String(t.get("name", "工程师")),
		"gender": String(t.get("gender", "男")),
		"age": current_talent_age(state, t),
		"role": String(t.get("role", "software")),
		"room": assigned_room,
		"tech_skill": int(t.get("tech_skill", 70)),
		"biz_skill": int(t.get("biz_skill", 70)),
		"loyalty": int(t.get("loyalty", 75)),
		"monthly_salary": sal,
		"legendary": bool(t.get("legendary", false)),
		"former_company": emp_name if not is_free else "",
		"region": "sv" if _is_sv_talent(t) else "zgc",
		"city": "sv" if _is_sv_talent(t) else "zgc",
		"sv_base_salary": int(t.get("sv_base_salary", t.get("monthly_salary", 0))) if _is_sv_talent(t) else 0,
	}
	if _is_sv_talent(t):
		SiliconValleySim.record_bubble_deal(state, "talent_%d" % talent_id)
	var prof_h: Dictionary = talent_profile(member)
	member["alma_mater"] = String(prof_h.get("alma_mater", ""))
	member["specialty_cats"] = prof_h.get("specialty_cats", [])
	member["specialty_label"] = String(prof_h.get("specialty_label", ""))
	state.staff.append(member)
	if not state.staff_backfill.is_empty():
		_prune_backfill(state)
	state.hired_talent_ids[str(talent_id)] = true
	state.poach_talks.erase(str(talent_id))
	if bool(member["legendary"]):
		state.add_chronicle("名将加盟", "延揽中关村传奇人物【%s】（%s）出任%s核心骨干！" % [String(member["name"]), String(member["alma_mater"]), String(ROOM_LABELS.get(assigned_room, assigned_room))])
	var rd_hint: String = ""
	if assigned_room == "lab" and ProgressionSim.unlock_feature(state, "research"):
		rd_hint = " 顶部【研发中心】同步解锁！"
	var is_acquired_emp: bool = emp_cid > 0 and state.acquired_rival_ids.has(str(emp_cid))
	if not is_free and emp_cid > 0 and not is_acquired_emp:
		RivalrySim.adjust_rival_relation(state, emp_cid, -25)
	if bool(member["legendary"]):
		state.add_reputation(3)
	EstateSim.refresh_office_tier(state)
	if is_free:
		return {"ok": true, "msg": "成功招募 %s 加入%s（支付签约费 ¥%d）。%s" % [String(member["name"]), ROOM_LABELS.get(assigned_room, assigned_room), fee, rd_hint], "member": member}
	if is_acquired_emp:
		return {"ok": true, "msg": "顺利接收已并购子公司【%s】名将 %s 加入%s（安家费 ¥%d）！%s" % [emp_name, String(member["name"]), ROOM_LABELS.get(assigned_room, assigned_room), fee, rd_hint], "member": member}
	return {"ok": true, "msg": "重金从【%s】挖角传奇名将 %s 加入%s（转会费 ¥%d · 与对方关系 -25）！%s" % [emp_name, String(member["name"]), ROOM_LABELS.get(assigned_room, assigned_room), fee, rd_hint], "member": member}


static func low_loyalty_staff(state: GameState, threshold: int = 60) -> Array:
	var out: Array = []
	for m in state.staff:
		if int(m.get("loyalty", 75)) < threshold:
			out.append(m)
	return out


static func underpaid_staff_summary(state: GameState) -> Dictionary:
	var list: Array = []
	var add_sum: int = 0
	# 月结已按原薪资计费。这里只预估本月还能批准的加薪及其对工资总额的影响。
	for i in state.staff.size():
		var m: Dictionary = state.staff[i]
		if int(m.get("last_raise_turn", -99)) == state.turn_index:
			continue
		var mi: Dictionary = staff_mood_info(state, m)
		if bool(mi["needs_raise"]):
			var cur_s: int = current_base_salary(state, m)
			var tgt_s: int = maxi(cur_s + 100, int(mi["fair_salary"]))
			var tid := int(m.get("id", -1))
			var delta := _effective_salary_for_base(state, m, tgt_s) - effective_monthly_salary(state, m)
			list.append({"id": tid, "index": i, "target": tgt_s, "delta": delta})
			add_sum += delta
	return {"list": list, "count": list.size(), "add_payroll": add_sum}


static func raise_underpaid_to_market(state: GameState) -> Dictionary:
	var sum_d: Dictionary = underpaid_staff_summary(state)
	var list: Array = sum_d["list"] as Array
	if list.is_empty():
		return {"ok": false, "msg": "本月暂无待处理的加薪诉求。"}
	for item in list:
		var m: Dictionary = state.staff[item.index]
		apply_member_base_salary(state, m, int(item.target))
		m["loyalty"] = mini(100, int(m.get("loyalty", 70)) + 14)
		m["mood"] = mini(100, int(m.get("mood", 70)) + 24)
		m["needs_raise"] = false
		m["last_raise_turn"] = state.turn_index
	var msg := "已为 %d 人加薪，月薪总额增加 %s。调薪员工情绪 +24、忠诚 +14。" % [list.size(), ThemeFactory.fmt_money(sum_d.add_payroll)]
	return {"ok": true, "msg": msg, "count": list.size(), "add_payroll": sum_d.add_payroll}


static func salary_raise_preview(state: GameState, member: Dictionary, pct: float) -> Dictionary:
	var base := current_base_salary(state, member)
	var target := maxi(base + 100, roundi(base * (1.0 + pct)))
	var delta := _effective_salary_for_base(state, member, target) - effective_monthly_salary(state, member)
	return {"target": target, "delta": delta}


static func stabilization_preview(state: GameState, low_list: Array) -> Dictionary:
	var count := 0
	var delta := 0
	for member in low_list:
		if int(member.get("last_raise_turn", -99)) != state.turn_index:
			count += 1
			delta += int(salary_raise_preview(state, member, 0.12).delta)
	return {"count": count, "delta": delta}


static func stabilize_low_loyalty_staff(state: GameState, threshold: int = 60, pct: float = 0.12) -> Dictionary:
	var low_list: Array = low_loyalty_staff(state, threshold)
	if low_list.is_empty():
		return {"ok": false, "msg": "当前全员忠诚度均良好（≥%d），暂无被挖角风险！" % threshold}
	var raised_cnt: int = 0
	var add_payroll: int = 0
	for m in low_list:
		var r: Dictionary = raise_salary(state, int(m.get("id", -1)), pct)
		if bool(r.get("ok", false)):
			raised_cnt += 1
			add_payroll += int(r.delta)
	if raised_cnt <= 0:
		return {"ok": false, "msg": "低忠诚员工本月均已调过薪，建议前往办公室一对一谈心或举办全员团建稳军心！"}
	return {"ok": true, "msg": "已一键为 %d 名低忠诚员工加薪稳军心（月薪合计 +%s，忠诚度大幅回升）！" % [raised_cnt, ThemeFactory.fmt_compact_money(add_payroll)], "count": raised_cnt, "add_payroll": add_payroll}


static func raise_salary(state: GameState, talent_id: int, pct: float = 0.2) -> Dictionary:
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			if int(m.get("last_raise_turn", -99)) == state.turn_index:
				return {"ok": false, "msg": "%s 本月已调过薪，请下月再议。" % String(m["name"])}
			var preview := salary_raise_preview(state, m, pct)
			var before_eff := effective_monthly_salary(state, m)
			apply_member_base_salary(state, m, int(preview.target))
			var new_s := current_base_salary(state, m)
			var real_delta := effective_monthly_salary(state, m) - before_eff
			m["loyalty"] = mini(100, int(m.get("loyalty", 70)) + 14)
			m["mood"] = mini(100, int(m.get("mood", 78)) + 24)
			m["needs_raise"] = false
			m["last_raise_turn"] = state.turn_index
			return {"ok": true, "delta": real_delta, "msg": "%s 底薪调至 ¥%d/月，含津贴月支出增加 ¥%d。忠诚 %d，情绪 %d。" % [String(m["name"]), new_s, real_delta, int(m["loyalty"]), int(m["mood"])]}
	return {"ok": false, "msg": "未找到该员工。"}


static func _describe_vacated_roles(state: GameState, tid: int) -> Dictionary:
	var notes: PackedStringArray = PackedStringArray()
	var ap: String = "talent"; var aa: int = 0; var al: String = "查看团队 →"
	var ex_r: String = executive_role_of(state, tid)
	if not ex_r.is_empty():
		var code: String = ex_r.to_upper()
		notes.append("高管职位【%s】已空缺" % code)
		ap = "talent"; aa = 0; al = "任命新%s →" % code
	for p in state.active_projects:
		var pd: Dictionary = p as Dictionary
		if int(pd.get("lead_talent_id", -1)) == tid:
			notes.append("在研项目【%s】主程空缺" % String(pd.get("name", "项目")))
			if ex_r.is_empty():
				ap = "research"; aa = 0; al = "指派新主程 →"
	for s in state.owned_sites:
		var sd: Dictionary = s as Dictionary
		if int(sd.get("manager_talent_id", -1)) == tid:
			notes.append("据点【%s】店长空缺" % String(sd.get("name", "卖场")))
			if notes.size() == 1:
				ap = "estate"; aa = 0; al = "安排新店长 →"
	return {"note": (" ⚠ %s，请尽快安排接班人！" % "、".join(notes)) if not notes.is_empty() else "", "panel": ap, "arg": aa, "label": al}


static func _clear_talent_assignments(state: GameState, talent_id: int, new_room: String = "") -> void:
	if new_room != "sales":
		for s in state.owned_sites:
			if int(s.get("manager_talent_id", -1)) == talent_id:
				s.erase("manager_talent_id")
	if new_room != "lab":
		for p in state.active_projects:
			if int(p.get("lead_talent_id", -1)) == talent_id:
				p["lead_talent_id"] = -1
				p["lead_name"] = ""
	if new_room.is_empty():
		for rk in EXECUTIVE_ORDER:
			if int(state.executives.get(rk, -1)) == talent_id:
				ExecBriefSim.revoke_delegation(state, rk)
				state.executives[rk] = -1
		state.mentor_links.erase(str(talent_id))
		for mk in state.mentor_links.keys().duplicate():
			if int(state.mentor_links.get(mk, -1)) == talent_id:
				state.mentor_links.erase(mk)


static func mentor_candidates(state: GameState, mentor_id: int) -> Array:
	var out: Array = []
	if state == null:
		return out
	var mentor: Dictionary = {}
	for m_v in state.staff:
		if int((m_v as Dictionary).get("id", -1)) == mentor_id:
			mentor = m_v as Dictionary
			break
	if mentor.is_empty():
		return out
	var room_s: String = String(mentor.get("room", "lab"))
	for m_v in state.staff:
		var md: Dictionary = m_v as Dictionary
		var mid: int = int(md.get("id", -1))
		if mid == mentor_id or String(md.get("room", "lab")) != room_s or int(md.get("age", 28)) >= 60:
			continue
		out.append(md)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka: String = "tech_skill" if room_s == "lab" else "biz_skill"
		return int(a.get(ka, 60)) > int(b.get(ka, 60))
	)
	return out


static func designate_successor(state: GameState, mentor_id: int, apprentice_id: int) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态未就绪。"}
	var mentor: Dictionary = {}
	var app: Dictionary = {}
	for m_v in state.staff:
		var md: Dictionary = m_v as Dictionary
		var mid: int = int(md.get("id", -1))
		if mid == mentor_id:
			mentor = md
		elif mid == apprentice_id:
			app = md
	if mentor.is_empty():
		return {"ok": false, "msg": "未找到该老将。"}
	if int(mentor.get("age", 28)) < 60:
		return {"ok": false, "msg": "员工年满 60 岁后可指定传帮带接班人。"}
	if apprentice_id < 0:
		state.mentor_links.erase(str(mentor_id))
		return {"ok": true, "msg": "已取消【%s】的手动接班绑定（退休时仍将自动传承）。" % String(mentor.get("name", ""))}
	if app.is_empty() or apprentice_id == mentor_id:
		return {"ok": false, "msg": "请选择同部门年轻在职员工作为接班人。"}
	if String(app.get("room", "")) != String(mentor.get("room", "")):
		return {"ok": false, "msg": "接班人须与老将处于同一部门。"}
	if int(app.get("age", 28)) >= 60:
		return {"ok": false, "msg": "接班人须为未满 60 岁的年轻在职员工。"}
	state.mentor_links[str(mentor_id)] = apprentice_id
	return {"ok": true, "msg": "已指定【%s】为【%s】传帮带接班人（退休时额外 +3 技能传承）！" % [String(app.get("name", "")), String(mentor.get("name", ""))]}


static func _apply_retirement_mentorship(state: GameState, mentor: Dictionary, skip_ids: Dictionary = {}) -> String:
	var m_id: int = int(mentor.get("id", -1))
	var room_s: String = String(mentor.get("room", "lab"))
	var is_leg: bool = bool(mentor.get("legendary", false))
	var is_partner: bool = int(mentor.get("affection", 40)) >= 80
	var is_manual: bool = false
	var target: Dictionary = {}
	var bound_id: int = int(state.mentor_links.get(str(m_id), -1))
	if bound_id >= 0 and not skip_ids.has(bound_id):
		for m_v in state.staff:
			var md: Dictionary = m_v as Dictionary
			if int(md.get("id", -1)) == bound_id and String(md.get("room", "")) == room_s and int(md.get("age", 28)) < 62:
				target = md
				is_manual = true
				break
	if target.is_empty():
		var cands: Array = mentor_candidates(state, m_id)
		for c_v in cands:
			var cd: Dictionary = c_v as Dictionary
			if not skip_ids.has(int(cd.get("id", -1))) and int(cd.get("age", 28)) < 62:
				target = cd
				break
	var gain_sk: int = mini(10, (7 if (is_leg or is_partner) else 4) + (3 if is_manual else 0))
	var parts: Array[String] = []
	var app_nm: String = ""
	if not target.is_empty():
		app_nm = String(target.get("name", "新锐"))
		var sk_key: String = "tech_skill" if room_s == "lab" else "biz_skill"
		var sk_lbl: String = "技术" if room_s == "lab" else "商务"
		var old_v: int = int(target.get(sk_key, 60))
		target[sk_key] = mini(99, old_v + gain_sk)
		target["loyalty"] = mini(100, int(target.get("loyalty", 75)) + 8)
		parts.append("传帮带：%s %s +%d（%d→%d）、忠诚 +8%s" % [
			app_nm, sk_lbl, int(target[sk_key]) - old_v, old_v, int(target[sk_key]),
			" [师徒精传]" if is_manual else ""
		])
		gain_sk = int(target[sk_key]) - old_v
		var assignment := "负责渠道补货与续约"
		if room_s == "lab":
			assignment = "担任下一款新品主程"
			for project in state.active_projects:
				if int(project.get("lead_talent_id", -1)) in [-1, m_id]:
					assignment = "接手「%s」主程" % String(project.get("name", "在研项目"))
					break
		parts.append("建议安排%s%s" % [app_nm, assignment])
	var aura_s: String = ""
	if is_leg or is_partner:
		if room_s == "lab":
			state.rd_bonus = minf(GameState.RD_BONUS_CAP, state.rd_bonus + 0.01)
			aura_s = "永久研发 +1%"
		elif room_s == "sales":
			state.sales_bonus = minf(GameState.SALES_BONUS_CAP, state.sales_bonus + 0.01)
			aura_s = "永久销量 +1%"
		else:
			state.add_reputation(2)
			aura_s = "声望额外 +2"
		parts.append("元老底蕴：%s" % aura_s)
	var rec: Dictionary = {
		"name": String(mentor.get("name", "")),
		"age": int(mentor.get("age", 62)),
		"room": room_s,
		"year": state.year,
		"legendary": is_leg,
		"successor": app_nm,
		"gain": gain_sk if not target.is_empty() else 0,
		"aura": aura_s,
	}
	state.retired_legacy.push_front(rec)
	if state.retired_legacy.size() > 12:
		state.retired_legacy.resize(12)
	return (" " + " · ".join(parts) + "。") if not parts.is_empty() else ""


static func reassign_room(state: GameState, talent_id: int, new_room: String) -> Dictionary:
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			if String(m.get("room", "")) == new_room:
				return {"ok": false, "msg": "%s 当前已在 %s。" % [String(m["name"]), ROOM_LABELS.get(new_room, new_room)]}
			if int(m.get("last_reassign_turn", -99)) == state.turn_index:
				return {"ok": false, "msg": "%s 本月已调动过岗位，请下月再调整。" % String(m["name"])}
			_reduce_backfill_target(state, String(m.get("room", "")), false)
			m["room"] = new_room
			if not state.staff_backfill.is_empty():
				_prune_backfill(state)
			m["last_reassign_turn"] = state.turn_index
			_clear_talent_assignments(state, talent_id, new_room)
			return {"ok": true, "msg": "%s 已调岗至 %s。" % [String(m["name"]), ROOM_LABELS.get(new_room, new_room)]}
	return {"ok": false, "msg": "未找到该员工。"}


static func fire_talent(state: GameState, talent_id: int) -> Dictionary:
	for i in range(state.staff.size()):
		if int(state.staff[i].get("id", -1)) == talent_id:
			var nm: String = String(state.staff[i].get("name", ""))
			var is_leg: bool = bool(state.staff[i].get("legendary", false))
			_reduce_backfill_target(state, String(state.staff[i].get("room", "")), true)
			state.staff.remove_at(i)
			state.hired_talent_ids.erase(str(talent_id))
			state.poach_discount_ids.erase(str(talent_id))
			state.poach_talks.erase(str(talent_id))
			_clear_talent_assignments(state, talent_id, "")
			if is_leg:
				state.add_reputation(-3)
			return {"ok": true, "msg": "已解聘 %s。" % nm}
	return {"ok": false, "msg": "未找到该员工。"}


static func executive_role_of(state: GameState, talent_id: int) -> String:
	if state == null or talent_id < 0:
		return ""
	for rk in EXECUTIVE_ORDER:
		if int(state.executives.get(rk, -1)) == talent_id:
			return rk
	return ""


static func executive_member(state: GameState, role_key: String) -> Dictionary:
	if state == null or not EXECUTIVE_DEFS.has(role_key):
		return {}
	var tid: int = int(state.executives.get(role_key, -1))
	if tid < 0:
		return {}
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		if int(md.get("id", -1)) == tid and bool(md.get("legendary", false)):
			return md
	return {}


static func executive_fit_info(member: Dictionary, role_key: String) -> Dictionary:
	var role: String = String(member.get("role", ""))
	var tech: int = int(member.get("tech_skill", 0))
	var biz: int = int(member.get("biz_skill", 0))
	var matched: bool = false
	match role_key:
		"cto":
			matched = (role == "software" or role == "hardware" or tech >= 88)
		"coo":
			matched = (role == "sales" or role == "mgmt" or role == "management" or biz >= 88)
		"cfo":
			var tb: Dictionary = legend_trait_bonus(member, "mgmt")
			var has_fin_trait: bool = float(tb.get("credit_bonus", 0.0)) > 0.0 or float(tb.get("mgmt_cost_mult", 1.0)) > 1.0
			matched = (role == "mgmt" or role == "management" or has_fin_trait or biz >= 85)
		_:
			return {"matched": false, "scale": 0.0, "label": "未知席位", "effect_summary": ""}
	var scale: float = 1.0 if matched else 0.6
	var label: String = "专长契合 100%" if matched else "跨界暂代 60%"
	var summary: String = ""
	match role_key:
		"cto":
			summary = "研发进度 +%d%% · 自研品质 +%d · 硬件成本 -%d%%" % [
				10 if matched else 6,
				3 if matched else 2,
				4 if matched else 2,
			]
		"coo":
			summary = "全线销量 +%d%% · 分销带宽 +%d%% · 托管上限 +%d" % [
				8 if matched else 5,
				20 if matched else 12,
				3 if matched else 2,
			]
		"cfo":
			summary = "固定支出 -%d%% · 银行授信 +%d%% · 贷款月息 -%d%%" % [
				6 if matched else 4,
				15 if matched else 9,
				15 if matched else 9,
			]
	return {
		"matched": matched,
		"scale": scale,
		"label": label,
		"effect_summary": summary,
	}


static func executive_bonus_summary(state: GameState) -> Dictionary:
	var res: Dictionary = {
		"cto_id": -1,
		"coo_id": -1,
		"cfo_id": -1,
		"cto_scale": 0.0,
		"coo_scale": 0.0,
		"cfo_scale": 0.0,
		"rd_speed_bonus": 0.0,
		"rd_quality_bonus": 0,
		"hw_cost_discount": 0.0,
		"sales_mult_bonus": 0.0,
		"dist_bw_bonus": 0.0,
		"auto_ops_bonus": 0,
		"fixed_cost_discount": 0.0,
		"credit_bonus": 0.0,
		"loan_rate_discount": 0.0,
	}
	if state == null:
		return res
	var cto_m: Dictionary = executive_member(state, "cto")
	if not cto_m.is_empty():
		var fit_cto: Dictionary = executive_fit_info(cto_m, "cto")
		var m_cto: bool = bool(fit_cto["matched"])
		res["cto_id"] = int(cto_m.get("id", -1))
		res["cto_scale"] = float(fit_cto["scale"])
		res["rd_speed_bonus"] = 0.10 if m_cto else 0.06
		res["rd_quality_bonus"] = 3 if m_cto else 2
		res["hw_cost_discount"] = 0.04 if m_cto else 0.02
	var coo_m: Dictionary = executive_member(state, "coo")
	if not coo_m.is_empty():
		var fit_coo: Dictionary = executive_fit_info(coo_m, "coo")
		var m_coo: bool = bool(fit_coo["matched"])
		res["coo_id"] = int(coo_m.get("id", -1))
		res["coo_scale"] = float(fit_coo["scale"])
		res["sales_mult_bonus"] = 0.08 if m_coo else 0.05
		res["dist_bw_bonus"] = 0.20 if m_coo else 0.12
		res["auto_ops_bonus"] = 3 if m_coo else 2
	var cfo_m: Dictionary = executive_member(state, "cfo")
	if not cfo_m.is_empty():
		var fit_cfo: Dictionary = executive_fit_info(cfo_m, "cfo")
		var m_cfo: bool = bool(fit_cfo["matched"])
		res["cfo_id"] = int(cfo_m.get("id", -1))
		res["cfo_scale"] = float(fit_cfo["scale"])
		res["fixed_cost_discount"] = 0.06 if m_cfo else 0.04
		res["credit_bonus"] = 0.15 if m_cfo else 0.09
		res["loan_rate_discount"] = 0.15 if m_cfo else 0.09
	return res


static func _sv_indexed_base_salary(state: GameState, member: Dictionary, mult_override: float = -1.0) -> int:
	var sv_b: int = int(member.get("sv_base_salary", 0))
	var m: float = mult_override if mult_override > 0.0 else maxf(0.5, float(member.get("sv_salary_mult", 1.0)))
	return maxi(400, int(round(float(sv_b) * m * EstateSim.era_wage_mult(state.year) * SiliconValleySim.sv_wage_conv(state.year) / 100.0)) * 100)


static func current_base_salary(state: GameState, member: Dictionary) -> int:
	if state != null and String(member.get("region", "")) == "sv" and int(member.get("sv_base_salary", 0)) > 0:
		return _sv_indexed_base_salary(state, member)
	return int(member.get("monthly_salary", 0))


static func _effective_salary_for_base(state: GameState, member: Dictionary, target_base: int) -> int:
	if state == null or member.is_empty():
		return target_base
	var tid: int = int(member.get("id", -1))
	var eff: int = _salary_with_stipend(state, tid, target_base)
	if bool(member.get("expat_sv", false)):
		eff = int(round(float(eff) * 1.15))
	return eff


static func apply_member_base_salary(state: GameState, member: Dictionary, new_base: int) -> void:
	var old_base: int = maxi(100, current_base_salary(state, member))
	var tgt: int = maxi(old_base, new_base)
	if state != null and String(member.get("region", "")) == "sv" and int(member.get("sv_base_salary", 0)) > 0:
		var old_m: float = maxf(0.5, float(member.get("sv_salary_mult", 1.0)))
		member["sv_salary_mult"] = clampf(old_m * (float(tgt) / float(old_base)), 0.5, 4.0)
		member["monthly_salary"] = _sv_indexed_base_salary(state, member)
	else:
		member["monthly_salary"] = tgt


static func effective_monthly_salary(state: GameState, member: Dictionary) -> int:
	if state == null or member.is_empty():
		return int(member.get("monthly_salary", 0))
	return _effective_salary_for_base(state, member, current_base_salary(state, member))


static func _salary_with_stipend(state: GameState, tid: int, base: int) -> int:
	if not executive_role_of(state, tid).is_empty():
		return int(round(float(base) * (1.0 + EXECUTIVE_STIPEND_RATE)))
	return base


static func appoint_executive(state: GameState, talent_id: int, role_key: String) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "游戏状态无效。"}
	if not EXECUTIVE_DEFS.has(role_key):
		return {"ok": false, "msg": "未知的高管席位：%s。" % role_key}
	var target_m: Dictionary = {}
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		if int(md.get("id", -1)) == talent_id:
			target_m = md
			break
	if target_m.is_empty():
		return {"ok": false, "msg": "未找到该在职员工。"}
	if not bool(target_m.get("legendary", false)):
		return {"ok": false, "msg": "仅限已入职传奇名将可任命为公司高管。"}
	for rk in EXECUTIVE_ORDER:
		if not state.executives.has(rk):
			state.executives[rk] = -1
	var def: Dictionary = EXECUTIVE_DEFS[role_key] as Dictionary
	var short_title: String = String(def.get("short", role_key.to_upper()))
	var nm: String = String(target_m.get("name", "名将"))
	var old_role: String = executive_role_of(state, talent_id)
	if old_role == role_key:
		return {"ok": false, "msg": "%s 当前已任 %s。" % [nm, short_title]}

	# 若本人已任他职，自动移任（清空原席位）
	if not old_role.is_empty():
		ExecBriefSim.revoke_delegation(state, old_role)
		state.executives[old_role] = -1

	# 若目标席位已有人，自动换任并使被顶替者忠诚 -6（下限 20）
	var replaced_name: String = ""
	var prev_tid: int = int(state.executives.get(role_key, -1))
	if prev_tid >= 0 and prev_tid != talent_id:
		for m_prev in state.staff:
			var mpd: Dictionary = m_prev as Dictionary
			if int(mpd.get("id", -1)) == prev_tid:
				mpd["loyalty"] = maxi(20, int(mpd.get("loyalty", 75)) - 6)
				replaced_name = String(mpd.get("name", ""))
				break

	ExecBriefSim.revoke_delegation(state, role_key)
	state.executives[role_key] = talent_id
	var got_boost: bool = false
	if int(target_m.get("last_exec_boost_turn", -99)) != state.turn_index and (state.turn_index - int(target_m.get("last_exec_dismiss_turn", -99))) >= 3:
		target_m["loyalty"] = mini(100, int(target_m.get("loyalty", 75)) + 12)
		target_m["last_exec_boost_turn"] = state.turn_index
		got_boost = true

	var fit: Dictionary = executive_fit_info(target_m, role_key)
	var first_flag: String = "exec_first_%s" % role_key
	if not bool(state.story_flags.get(first_flag, false)):
		state.story_flags[first_flag] = true
		state.add_chronicle(
			"高管内阁",
			"任命传奇名将【%s】出任%s首任 %s（%s）！" % [
				nm,
				state.company_name,
				short_title,
				String(fit["label"]),
			]
		)

	var notes: PackedStringArray = PackedStringArray()
	if not old_role.is_empty():
		var old_code: String = String((EXECUTIVE_DEFS[old_role] as Dictionary).get("code", old_role.to_upper()))
		notes.append("由原 %s 移任" % old_code)
	if not replaced_name.is_empty():
		notes.append("原任 %s 卸任（忠诚 -6）" % replaced_name)
	if got_boost:
		notes.append("忠诚 +12（现 %d）" % int(target_m["loyalty"]))
	else:
		notes.append("本月高管任命激励已领取")
	notes.append("职务津贴 +15%%（月薪 ¥%d）" % effective_monthly_salary(state, target_m))
	return {
		"ok": true,
		"msg": "已任命 %s 出任 %s（%s · %s；%s）。" % [
			nm,
			short_title,
			String(fit["label"]),
			String(fit["effect_summary"]),
			"，".join(notes),
		],
		"role": role_key,
		"member": target_m,
		"fit": fit,
		"moved_from": old_role,
		"replaced_name": replaced_name,
		"loyalty_boosted": got_boost,
	}


static func dismiss_executive(state: GameState, role_key: String) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "游戏状态无效。"}
	if not EXECUTIVE_DEFS.has(role_key):
		return {"ok": false, "msg": "未知的高管席位：%s。" % role_key}
	var def: Dictionary = EXECUTIVE_DEFS[role_key] as Dictionary
	var short_title: String = String(def.get("short", role_key.to_upper()))
	var tid: int = int(state.executives.get(role_key, -1))
	if tid < 0:
		return {"ok": false, "msg": "%s 席位当前空缺。" % short_title}
	ExecBriefSim.revoke_delegation(state, role_key)
	state.executives[role_key] = -1
	var nm: String = "该高管"
	var loy_after: int = 0
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		if int(md.get("id", -1)) == tid:
			nm = String(md.get("name", nm))
			md["loyalty"] = maxi(20, int(md.get("loyalty", 75)) - 6)
			md["last_exec_dismiss_turn"] = state.turn_index
			loy_after = int(md["loyalty"])
			break
	return {
		"ok": true,
		"msg": "已解除 %s 的 %s 职务（忠诚 -6%s，月薪恢复基础档）。" % [
			nm,
			short_title,
			" → %d" % loy_after if loy_after > 0 else "",
		],
		"role": role_key,
		"talent_id": tid,
	}


static func total_monthly_payroll(state: GameState) -> int:
	var total: int = 0
	for m in state.staff:
		total += effective_monthly_salary(state, m as Dictionary)
	return total


static func room_power(state: GameState, room: String) -> Dictionary:
	var count: int = 0
	var tech_sum: int = 0
	var biz_sum: int = 0
	for m in state.staff:
		if String(m.get("room", "")) == room:
			count += 1
			tech_sum += int(m.get("tech_skill", 60))
			biz_sum += int(m.get("biz_skill", 60))
	return {
		"count": count,
		"tech_sum": tech_sum,
		"biz_sum": biz_sum,
		"avg_tech": (float(tech_sum) / float(count)) if count > 0 else 55.0,
		"avg_biz": (float(biz_sum) / float(count)) if count > 0 else 55.0,
	}


static func legend_trait_bonus(member: Dictionary, context: String = "") -> Dictionary:
	var nm: String = String(member.get("name", ""))
	var is_leg: bool = bool(member.get("legendary", false))
	var role: String = String(member.get("role", "software"))
	var res: Dictionary = {
		"has_trait": false,
		"label": "",
		"rd_quality": 0,
		"rd_speed": 0.0,
		"hw_cost_discount": 0.0,
		"sales_mult_bonus": 0.0,
		"mgmt_cost_mult": 1.0,
		"tender_bonus": 0.0,
		"credit_bonus": 0.0,
		"sv_blueprint_speed": 0.0,
		"no_ramp_penalty": false,
		"region_custom_cost_mult": {},
		"short_clear_mult": 1.0,
		"tech_node_affinity": [],
		"eu_fine_mult": 1.0,
		"relay_quality_cap_bonus": 0,
		"crisis_sign_fee_mult": 1.0,
		"digital_deploy_cost_mult": 1.0,
		"q4_overseas_bonus": 0.0,
		"overseas_wh_build_mult": 1.0,
	}
	match nm:
		"谢伯川":
			res["has_trait"] = true
			res["label"] = "软件泰斗：软件主程品质 +5 / 研发提速 +8%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.08
		"秦怀先":
			res["has_trait"] = true
			res["label"] = "照排泰斗：软件主程品质 +5 / 研发提速 +6%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.06
		"宋志明":
			res["has_trait"] = true
			res["label"] = "软件奇才：软件主程品质 +4 / 研发提速 +10%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 4
				res["rd_speed"] = 0.10
		"方凌霄":
			res["has_trait"] = true
			res["label"] = "极客劳模：软件主程品质 +4 / 提速 +8% / 渠道 +5%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 4
				res["rd_speed"] = 0.08
			if context == "" or context == "sales":
				res["sales_mult_bonus"] = 0.05
		"严光华":
			res["has_trait"] = true
			res["label"] = "芯片泰斗：硬件主程品质 +6 / 硬件制造成本 -5%"
			if context == "" or context == "hardware" or context == "rd":
				res["rd_quality"] = 6
				res["rd_speed"] = 0.06
				res["hw_cost_discount"] = 0.05
		"高纪远", "程庆辰":
			res["has_trait"] = true
			res["label"] = "硬件名将：硬件主程品质 +5 / 硬件制造成本 -4%"
			if context == "" or context == "hardware" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.05
				res["hw_cost_discount"] = 0.04
		"陆承远":
			res["has_trait"] = true
			res["label"] = "贸工技掌舵：渠道带货 +10% / 管理降本 ×1.25"
			if context == "" or context == "sales":
				res["sales_mult_bonus"] = 0.10
			if context == "" or context == "mgmt":
				res["mgmt_cost_mult"] = 1.25
			if context == "" or context == "hardware":
				res["hw_cost_discount"] = 0.03
		"孙致和":
			res["has_trait"] = true
			res["label"] = "渠道大师：门店/销售渠道带货 +10%"
			if context == "" or context == "sales":
				res["sales_mult_bonus"] = 0.10
		"纪永安":
			res["has_trait"] = true
			res["label"] = "战略稳健：渠道带货 +8% / 政企招标率 +6%"
			if context == "" or context == "sales":
				res["sales_mult_bonus"] = 0.08
			if context == "" or context == "mgmt":
				res["tender_bonus"] = 0.06
		"顾明涛":
			res["has_trait"] = true
			res["label"] = "实业元老：管理部降本效果 1.5×"
			if context == "" or context == "mgmt":
				res["mgmt_cost_mult"] = 1.5
		"韩振钧":
			res["has_trait"] = true
			res["label"] = "全才高管：管理部降本 1.35× / 银行授信 +5%"
			if context == "" or context == "mgmt":
				res["mgmt_cost_mult"] = 1.35
				res["credit_bonus"] = 0.05
		"曲一帆", "贺云川":
			res["has_trait"] = true
			res["label"] = "互联算法架构：软件主程品质 +5 / 研发提速 +10%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.10
		"穆正言", "岑启明":
			res["has_trait"] = true
			res["label"] = "自研芯片架构：硬件主程品质 +6 / 硬件制造成本 -5%"
			if context == "" or context == "hardware" or context == "rd":
				res["rd_quality"] = 6
				res["rd_speed"] = 0.08
				res["hw_cost_discount"] = 0.05
		"齐鸿宇", "钟海川":
			res["has_trait"] = true
			res["label"] = "爆款产品经理：软件品质 +4 / 渠道带货 +8%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 4
				res["rd_speed"] = 0.06
			if context == "" or context == "sales":
				res["sales_mult_bonus"] = 0.08
		"裴兴邦", "程思远":
			res["has_trait"] = true
			res["label"] = "地推与生态增长：渠道带货 +11% / 招标率 +5%"
			if context == "" or context == "sales":
				res["sales_mult_bonus"] = 0.11
			if context == "" or context == "mgmt":
				res["tender_bonus"] = 0.05
		"林致远", "卫南舟":
			res["has_trait"] = true
			res["label"] = "资本与云战略：管理降本 1.4× / 授信 +8%"
			if context == "" or context == "mgmt":
				res["mgmt_cost_mult"] = 1.40
				res["credit_bonus"] = 0.08
		"陆明川", "许景明":
			res["has_trait"] = true
			res["label"] = "云原生高并发架构：软件主程品质 +5 / 研发提速 +9%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.09
		"苏清澜":
			res["has_trait"] = true
			res["label"] = "引擎与互动名匠：软件主程品质 +5 / 研发提速 +8%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.08
		"宋嘉禾":
			res["has_trait"] = true
			res["label"] = "全球发行舵手：销售渠道带货 +11% / 招标率 +4%"
			if context == "" or context == "sales":
				res["sales_mult_bonus"] = 0.11
			if context == "" or context == "mgmt":
				res["tender_bonus"] = 0.04
		"谢长风":
			res["has_trait"] = true
			res["label"] = "自主芯片总师：硬件主程品质 +6 / 硬件制造成本 -5%"
			if context == "" or context == "hardware" or context == "rd":
				res["rd_quality"] = 6
				res["rd_speed"] = 0.07
				res["hw_cost_discount"] = 0.05
		"季书瑶":
			res["has_trait"] = true
			res["label"] = "科创资本专家：管理降本 1.45× / 银行授信 +9%"
			if context == "" or context == "mgmt":
				res["mgmt_cost_mult"] = 1.45
				res["credit_bonus"] = 0.09
		"陆星河":
			res["has_trait"] = true
			res["label"] = "大模型架构宗师：软件主程品质 +6 / 研发提速 +12%"
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 6
				res["rd_speed"] = 0.12
		"艾伦·卡特":
			res["has_trait"] = true
			res["label"] = "芯片蓝图：硅谷芯片蓝图提速 +25% / 硬件主程品质 +4"
			if context == "" or context == "hardware" or context == "rd":
				res["rd_quality"] = 4
				res["rd_speed"] = 0.06
			if context == "" or context == "sv_rd":
				res["sv_blueprint_speed"] = 0.25
		"格蕾丝·陈":
			res["has_trait"] = true
			res["label"] = "天生免磨合：入职即满效率 / 软件主程品质 +4"
			res["no_ramp_penalty"] = true
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 4
				res["rd_speed"] = 0.08
		"马库斯·霍尔":
			res["has_trait"] = true
			res["label"] = "北美渠道：北美区域定制半价 / 海外带货 +6%"
			res["region_custom_cost_mult"] = {"na": 0.5}
			if context == "" or context == "sales" or context == "overseas":
				res["sales_mult_bonus"] = 0.06
		"维多利亚·斯特林":
			res["has_trait"] = true
			res["label"] = "华尔街老兵：反做空清减效力 +20% / 授信 +5%"
			if context == "" or context == "mgmt":
				res["mgmt_cost_mult"] = 1.20
				res["credit_bonus"] = 0.05
			if context == "" or context == "short_war":
				res["short_clear_mult"] = 1.20
		"维克多·奈尔":
			res["has_trait"] = true
			res["label"] = "分布式协议：软件主程品质 +5 / 云科技节点工期 -20%"
			res["tech_node_affinity"] = ["sv_global_cloud", "cloud_arch"]
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.08
		"埃琳娜·罗西":
			res["has_trait"] = true
			res["label"] = "欧洲合规：欧洲罚单减半 / 欧洲带货 +5%"
			res["eu_fine_mult"] = 0.50
			if context == "" or context == "sales" or context == "overseas":
				res["sales_mult_bonus"] = 0.05
		"丹尼尔·金":
			res["has_trait"] = true
			res["label"] = "接力工艺：跨洋接力品质上限 +1 / 硬件主程品质 +4 / 硬件成本 -3%"
			res["relay_quality_cap_bonus"] = 1
			if context == "" or context == "hardware" or context == "rd":
				res["rd_quality"] = 4
				res["hw_cost_discount"] = 0.03
		"莎拉·米勒":
			res["has_trait"] = true
			res["label"] = "危机谈判：2008 危机签字费六折 / 管理降本 ×1.3"
			res["crisis_sign_fee_mult"] = 0.60
			if context == "" or context == "mgmt":
				res["mgmt_cost_mult"] = 1.30
		"大卫·奥康纳":
			res["has_trait"] = true
			res["label"] = "云部署：海外数字部署费 -30% / 软件主程品质 +5"
			res["digital_deploy_cost_mult"] = 0.70
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 5
				res["rd_speed"] = 0.06
		"林凯文":
			res["has_trait"] = true
			res["label"] = "黑五操盘：Q4 海外实销 +8% / 海外仓建仓费 -20%"
			res["q4_overseas_bonus"] = 0.08
			res["overseas_wh_build_mult"] = 0.80
			if context == "" or context == "sales" or context == "overseas":
				res["sales_mult_bonus"] = 0.04
		"索菲亚·沃尔科娃":
			res["has_trait"] = true
			res["label"] = "大模型研究：软件主程品质 +6 / 提速 +10% / AI 节点工期 -20%"
			res["tech_node_affinity"] = ["sv_ai_kernel", "ai_foundation"]
			if context == "" or context == "software" or context == "rd":
				res["rd_quality"] = 6
				res["rd_speed"] = 0.10
		"诺亚·布鲁克斯":
			res["has_trait"] = true
			res["label"] = "算力封装：2020+ 算力芯片成本 -6%（在职全局）/ 硬件主程品质 +5"
			res["compute_chip_cost_disc"] = 0.06
			if context == "" or context == "hardware" or context == "rd":
				res["rd_quality"] = 5
		_:
			if is_leg:
				res["has_trait"] = true
				if role == "software" or role == "hardware":
					res["label"] = "中关村名将：主程品质 +2 / 研发提速 +4%"
					if context == "" or context == role or context == "rd":
						res["rd_quality"] = 2
						res["rd_speed"] = 0.04
				elif role == "sales":
					res["label"] = "中关村名将：渠道带货 +5%"
					if context == "" or context == "sales":
						res["sales_mult_bonus"] = 0.05
				else:
					res["label"] = "中关村名将：管理部降本 1.2×"
					if context == "" or context == "mgmt":
						res["mgmt_cost_mult"] = 1.20
	return res


static func team_sv_perks(state: GameState) -> Dictionary:
	var out: Dictionary = {
		"sv_blueprint_speed": 0.0,
		"na_custom_half": false,
		"eu_fine_mult": 1.0,
		"relay_quality_cap_bonus": 0,
		"digital_deploy_cost_mult": 1.0,
		"q4_overseas_bonus": 0.0,
		"overseas_wh_build_mult": 1.0,
		"crisis_sign_fee_mult": 1.0,
		"compute_chip_cost_disc": 0.0,
		"tech_node_affinity": [],
	}
	if state == null:
		return out
	var aff: Array = []
	for m in state.staff:
		var tb: Dictionary = legend_trait_bonus(m as Dictionary, "")
		out["sv_blueprint_speed"] = maxf(float(out["sv_blueprint_speed"]), float(tb.get("sv_blueprint_speed", 0.0)))
		var rcm: Dictionary = tb.get("region_custom_cost_mult", {}) as Dictionary
		if float(rcm.get("na", 1.0)) < 0.99:
			out["na_custom_half"] = true
		out["eu_fine_mult"] = minf(float(out["eu_fine_mult"]), float(tb.get("eu_fine_mult", 1.0)))
		out["relay_quality_cap_bonus"] = maxi(int(out["relay_quality_cap_bonus"]), int(tb.get("relay_quality_cap_bonus", 0)))
		out["digital_deploy_cost_mult"] = minf(float(out["digital_deploy_cost_mult"]), float(tb.get("digital_deploy_cost_mult", 1.0)))
		out["q4_overseas_bonus"] = maxf(float(out["q4_overseas_bonus"]), float(tb.get("q4_overseas_bonus", 0.0)))
		out["overseas_wh_build_mult"] = minf(float(out["overseas_wh_build_mult"]), float(tb.get("overseas_wh_build_mult", 1.0)))
		out["crisis_sign_fee_mult"] = minf(float(out["crisis_sign_fee_mult"]), float(tb.get("crisis_sign_fee_mult", 1.0)))
		out["compute_chip_cost_disc"] = maxf(float(out["compute_chip_cost_disc"]), float(tb.get("compute_chip_cost_disc", 0.0)))
		for nid in (tb.get("tech_node_affinity", []) as Array):
			if not aff.has(String(nid)):
				aff.append(String(nid))
	out["tech_node_affinity"] = aff
	return out


static func has_sv_talent_perk(state: GameState, perk_key: String) -> bool:
	return bool(team_sv_perks(state).get(perk_key, false))


static func mgmt_bonus_summary(state: GameState) -> Dictionary:
	var pwr: Dictionary = room_power(state, "mgmt")
	var cnt: int = int(pwr.get("count", 0))
	var avg_biz: float = float(pwr.get("avg_biz", 55.0))
	var cost_mult: float = 1.0
	var extra_credit: float = 0.0
	var extra_tender: float = 0.0
	for m in state.staff:
		if String(m.get("room", "")) == "mgmt":
			var tb: Dictionary = legend_trait_bonus(m, "mgmt")
			cost_mult = maxf(cost_mult, float(tb.get("mgmt_cost_mult", 1.0)))
			extra_credit += float(tb.get("credit_bonus", 0.0))
			extra_tender += float(tb.get("tender_bonus", 0.0))
	var cost_discount: float = 0.0
	var credit_bonus: float = 0.0
	var tender_bonus: float = 0.0
	var loyalty_shield_mult: float = 1.0
	if cnt > 0:
		var mgmt_partners: int = NpcEventSim.partner_bonus_count(state, "mgmt")
		var per_head_disc: float = 0.032 + clampf((avg_biz - 55.0) * 0.0008, 0.0, 0.032)
		# 相同客户与供应商的议价、招标线索会重叠。托管名额仍按实际人数增加。
		var reach := 2.0 - 1.0 / float(cnt)
		cost_discount = clampf(reach * per_head_disc * cost_mult + float(mgmt_partners) * 0.02, 0.0, 0.18)
		if avg_biz >= 70.0:
			loyalty_shield_mult = 0.5
		credit_bonus = clampf(float(cnt) * (0.045 + clampf((avg_biz - 55.0) * 0.001, 0.0, 0.035)) + extra_credit + float(mgmt_partners) * 0.03, 0.0, 0.24)
		tender_bonus = clampf(reach * (0.050 + clampf((avg_biz - 55.0) * 0.001, 0.0, 0.035)) + extra_tender, 0.0, 0.22)
	var exec_b: Dictionary = executive_bonus_summary(state)
	cost_discount = clampf(cost_discount + float(exec_b.get("fixed_cost_discount", 0.0)), 0.0, 0.24)
	credit_bonus = clampf(credit_bonus + float(exec_b.get("credit_bonus", 0.0)), 0.0, 0.39)
	var per_mgmt_cap: int = 4 if (cnt > 0 and avg_biz >= 72.0) else 3
	# 连锁总部共享进销存系统。业务扩大后逐步接手常规货品，保留管理岗的完整名额。
	var network_slots := clampi(state.office_tier - 1, 0, 2) * clampi((state.year - 1985) / 5, 0, 3)
	var store_slots := mini(6, EstateSim.sites_by_role(state, "store").size() * 2) + EstateSim.facility_level(state, "mgmt")
	var auto_ops_cap: int = 3 + network_slots + store_slots + cnt * per_mgmt_cap + int(exec_b.get("auto_ops_bonus", 0))
	return {
		"count": cnt,
		"avg_biz": avg_biz,
		"cost_discount": cost_discount,
		"loyalty_shield_mult": loyalty_shield_mult,
		"credit_bonus": credit_bonus,
		"tender_bonus": tender_bonus,
		"auto_ops_cap": auto_ops_cap,
		"network_slots": network_slots,
	}


static func best_rd_lead(state: GameState, kind: String = "software", exclude_ids: Array = []) -> Dictionary:
	var busy_leads: Dictionary = {}
	for ap in state.active_projects:
		var lid: int = int(ap.get("lead_talent_id", -1))
		if lid >= 0:
			busy_leads[lid] = true
	var best_free: Dictionary = {}
	var best_free_score: float = -1.0
	var best_any: Dictionary = {}
	var best_any_score: float = -1.0
	for m in state.staff:
		if String(m.get("room", "")) != "lab":
			continue
		var mid: int = int(m.get("id", -1))
		if exclude_ids.has(mid):
			continue
		var tb: Dictionary = legend_trait_bonus(m, kind)
		var role_match: float = 8.0 if String(m.get("role", "")) == kind else 0.0
		var sc: float = float(int(m.get("tech_skill", 60))) + role_match + float(int(tb.get("rd_quality", 0))) * 1.5
		if sc > best_any_score:
			best_any_score = sc
			best_any = m
		if not busy_leads.has(mid) and sc > best_free_score:
			best_free_score = sc
			best_free = m
	return best_free if not best_free.is_empty() else best_any


static func best_store_manager(state: GameState, exclude_ids: Array = []) -> Dictionary:
	var busy_mgrs: Dictionary = {}
	for s in state.owned_sites:
		var mid_s: int = int(s.get("manager_talent_id", -1))
		if mid_s >= 0:
			busy_mgrs[mid_s] = true
	var best_free: Dictionary = {}
	var best_free_score: float = -1.0
	var best_any: Dictionary = {}
	var best_any_score: float = -1.0
	for m in state.staff:
		if String(m.get("room", "")) != "sales":
			continue
		var mid: int = int(m.get("id", -1))
		if exclude_ids.has(mid):
			continue
		var tb: Dictionary = legend_trait_bonus(m, "sales")
		var sc: float = float(int(m.get("biz_skill", 60))) + float(tb.get("sales_mult_bonus", 0.0)) * 80.0
		if sc > best_any_score:
			best_any_score = sc
			best_any = m
		if not busy_mgrs.has(mid) and sc > best_free_score:
			best_free_score = sc
			best_free = m
	return best_free if not best_free.is_empty() else best_any


static func run_auto_stabilize_if_enabled(state: GameState, events: Array) -> void:
	if not state.auto_raise_active() or state.staff.is_empty():
		return
	var monthly_fixed: int = TurnEngine.estimate_monthly_fixed_cost(state)
	var safe_reserve: int = maxi(int(round(25000.0 * EstateSim.era_ops_mult(state.year))), int(round(float(monthly_fixed) * 1.5)))
	if state.cash < safe_reserve:
		return
	var res: Dictionary = stabilize_low_loyalty_staff(state, 60, 0.12)
	if bool(res.get("ok", false)):
		var cnt_r: int = int(res.get("count", 0))
		var add_p: int = int(res.get("add_payroll", 0))
		events.append({
			"type": "auto_raise",
			"room": "mgmt",
			"title": "全托管加薪稳忠",
			"count": cnt_r,
			"add_payroll": add_p,
			"text": "已为 %d 名低忠诚员工调薪，底薪上调 12%%，每人至少增加 ¥100。含津贴月薪合计增加 %s。" % [cnt_r, ThemeFactory.fmt_money(add_p)],
		})


# 仅在自然流失前快照原有编制。保留部门与公司两道上限，玩家手动跨部门补人也不会扩编。
static func _record_vacancy(state: GameState, member: Dictionary) -> void:
	var room := String(member.get("room", ""))
	if not state.auto_staffing_active() or not ROOM_LABELS.has(room):
		return
	var targets := state.staff_backfill
	targets["total"] = maxi(int(targets.get("total", 0)), state.staff.size())
	targets[room] = maxi(int(targets.get(room, 0)), int(room_power(state, room).count))


static func _reduce_backfill_target(state: GameState, room: String, leaving: bool) -> void:
	var targets := state.staff_backfill
	if targets.is_empty():
		return
	if leaving:
		targets["total"] = int(targets.total) - 1
	if targets.has(room):
		targets[room] = int(targets[room]) - 1


static func _prune_backfill(state: GameState) -> int:
	var targets := state.staff_backfill
	var gaps := 0
	for room in ROOM_LABELS:
		if targets.has(room):
			var need := int(targets[room]) - int(room_power(state, room).count)
			if need > 0:
				gaps += need
			else:
				targets.erase(room)
	gaps = mini(gaps, int(targets.get("total", 0)) - state.staff.size())
	if gaps <= 0:
		targets.clear()
		return 0
	return gaps


static func run_auto_staffing(state: GameState, data: DataLoader, events: Array) -> void:
	if state.staff_backfill.is_empty() or not state.auto_staffing_active() or state.last_staffing_turn == state.turn_index:
		return
	if _prune_backfill(state) == 0:
		return
	state.last_staffing_turn = state.turn_index
	var pool := market_candidates(state, data)
	var hired: Array[String] = []
	var before := state.cash
	for room in ["lab", "sales", "mgmt"]:
		while state.staff_backfill.has(room) and hired.size() < 3 and state.staff.size() < EstateSim.total_staff_capacity(state):
			var tid := _backfill_candidate(state, data, pool, room)
			var res: Dictionary
			if tid >= 0:
				res = hire_talent(state, data, tid, room)
			else:
				# 名册中没有合适人选时，只用当月现成的招聘会名额，不付费刷新。
				tid = _backfill_candidate(state, data, state.generic_candidates, room, true)
				if tid < 0:
					break
				res = NpcEventSim.hire_generic_candidate(state, tid, room)
				_prune_backfill(state)
			if not res.ok:
				break
			hired.append("%s · %s" % [ROOM_LABELS[room], res.member.name])
	var pending := _prune_backfill(state)
	var msg := "已补员 %d 人（%s），签约费 %s。" % [hired.size(), "、".join(hired), ThemeFactory.fmt_money(before - state.cash)] if not hired.is_empty() else ""
	if pending > 0:
		msg += "待补 %d 人，待周转金、工位和人选满足后自动重试。" % pending
	events.append({"type": "auto_staffing", "room": "mgmt", "title": "人事托管", "count": hired.size(), "pending": pending, "amount": state.cash - before, "text": msg})


static func _backfill_candidate(state: GameState, data: DataLoader, pool: Array, room: String, generic: bool = false) -> int:
	var fixed := TurnEngine.estimate_monthly_fixed_cost(state, data)
	var salary_mult := maxf(1.0, float(V38StrategySim.mandate_modifiers(state).get("payroll_mult", 1.0)))
	var floor_cash := roundi(25000.0 * EstateSim.era_ops_mult(state.year))
	var wage_index := EstateSim.era_wage_mult(state.year)
	var best := -1
	var best_score := -INF
	for cand in pool:
		var tid := int(cand.get("id", -1))
		if tid < 0 or not cand.has("name") or bool(cand.get("legendary", false)) or _is_sv_talent(cand) or int(cand.get("age", 62)) >= 60 or state.hired_talent_ids.has(str(tid)):
			continue
		if default_room_for_role(String(cand.get("role", ""))) != room:
			continue
		var salary := int(cand.get("monthly_salary", 0))
		if salary <= 0:
			continue
		var fee := salary if generic else _signing_fee(state, cand, salary)
		if state.cash - fee < maxi(floor_cash, ceili(1.5 * (fixed + salary * salary_mult))):
			continue
		var skill := int(cand.get("tech_skill" if room == "lab" else "biz_skill", 0))
		var score := skill - float(salary) / (45.0 * wage_index)
		if score > best_score:
			best_score = score
			best = tid
	return best


static func remove_poached_talent(state: GameState, tid: int) -> void:
	# 被挖角离职保留 hired_talent_ids（防止即刻回流可再招池）且不触发主动解聘的 -3 声望罚扣
	for i in range(state.staff.size() - 1, -1, -1):
		if int(state.staff[i].get("id", -1)) == tid:
			_record_vacancy(state, state.staff[i])
			state.staff.remove_at(i)
			break
	state.poach_discount_ids.erase(str(tid))
	state.poach_talks.erase(str(tid))
	_clear_talent_assignments(state, tid, "")


static func settle_monthly_loyalty(state: GameState, rng: RandomNumberGenerator, events: Array) -> void:
	var leavers: Array = []
	var retirees: Array = []
	var is_new_year: bool = (state.month == 1 and state.turn_index > 0)
	var tier_b: Dictionary = EstateSim.office_tier_bonuses(state)
	var tier_shield: int = int(tier_b.get("loyalty_shield", 0))
	var mgmt_b: Dictionary = mgmt_bonus_summary(state)
	var mgmt_shield_mult: float = float(mgmt_b.get("loyalty_shield_mult", 1.0))

	var retiring_this_tick: Dictionary = {}
	if is_new_year:
		for pre_m in state.staff:
			var pm_d: Dictionary = pre_m as Dictionary
			if int(pm_d.get("age", 28)) + 1 >= 62:
				retiring_this_tick[int(pm_d.get("id", -1))] = true
	for m in state.staff:
		if is_new_year:
			m["age"] = int(m.get("age", 28)) + 1
			if _is_sv_talent(m) and int(m.get("sv_base_salary", 0)) > 0:
				m["monthly_salary"] = _sv_indexed_base_salary(state, m)
			else:
				# 随中关村 IT 薪酬市场涨幅同步年度普调（锚定真实行情约 72% 增速，保留中后期主动加薪与挖角博弈空间）
				var cur_ms: int = int(m.get("monthly_salary", 600))
				var wage_step: float = EstateSim.era_wage_mult(state.year) / maxf(0.1, EstateSim.era_wage_mult(state.year - 1))
				var eff_raise: float = clampf(1.0 + (wage_step - 1.0) * 0.72, 1.015, 1.15)
				var step_sal: float = 100.0 if cur_ms >= 3000 else 10.0
				m["monthly_salary"] = maxi(cur_ms + 20, int(round(float(cur_ms) * eff_raise / step_sal)) * int(step_sal))
			if int(m["age"]) >= 62:
				var r_tid: int = int(m.get("id", -1))
				retirees.append(r_tid)
				var vac_r: Dictionary = _describe_vacated_roles(state, r_tid)
				var legacy_note: String = _apply_retirement_mentorship(state, m, retiring_this_tick)
				state.add_reputation(4)
				var ret_txt: String = "%s 年满 %d 岁功成身退、光荣退休！多年来为 %s 培养了大批新人，行业声望 %s。%s%s" % [String(m.get("name", "")), int(m["age"]), state.company_name, GameState.fmt_rep_delta(state.rep_last_delta), String(vac_r["note"]), legacy_note]
				if bool(m.get("legendary", false)):
					state.add_chronicle("功勋荣退", "传奇元老【%s】年满 %d 岁功成身退，为%s薪火相传留下宝贵底蕴！%s" % [String(m.get("name", "")), int(m["age"]), state.company_name, String(vac_r["note"]) + legacy_note])
				state.add_inbox_message("talent", "功勋荣退", "%s 光荣退休（%d岁）" % [String(m.get("name", "")), int(m["age"])], ret_txt, "gold", String(vac_r["panel"]), int(vac_r["arg"]), String(vac_r["label"]))
				events.append({
					"type": "staff_retired",
					"room": String(m.get("room", "mgmt")),
					"title": "功勋元老光荣退休",
					"text": ret_txt,
				})
				continue
			elif int(m["age"]) >= 60:
				var rem_y: int = maxi(1, 62 - int(m["age"]))
				state.add_inbox_message("talent", "临近退休", "%s 临近退休（%d岁）" % [String(m.get("name", "")), int(m["age"])], "在职老将 %s 已年满 %d 岁，预计 %d 年后退休，建议提前物色接班人做好传帮带。" % [String(m.get("name", "")), int(m["age"]), rem_y], "info")
		# 基础月薪与市场行情的差距影响加薪诉求，赶工和现金为负会额外降低情绪。
		var cur_mood: int = clampi(int(m.get("mood", 78)), 0, 100)
		var cur_sal_m: int = current_base_salary(state, m)
		var fair_sal_m: int = expected_fair_salary(state, m)
		var is_crunch_m: bool = false
		var mid_m: int = int(m.get("id", -1))
		for ap_m in state.active_projects:
			var ap_d: Dictionary = ap_m as Dictionary
			if int(ap_d.get("work_pace", 1)) == 2 and (String(m.get("room", "")) == "lab" or int(ap_d.get("lead_talent_id", -1)) == mid_m):
				is_crunch_m = true
				break
		var mood_d: int = 0
		if cur_sal_m < int(round(float(fair_sal_m) * 0.85)):
			mood_d -= 5
			m["needs_raise"] = true
		elif cur_sal_m >= int(round(float(fair_sal_m) * 1.05)):
			mood_d += 3
			m["needs_raise"] = false
		else:
			if cur_mood < 74 and not is_crunch_m:
				mood_d += 2
			if cur_sal_m >= int(round(float(fair_sal_m) * 0.92)):
				m["needs_raise"] = false
		if is_crunch_m:
			mood_d -= 5
		if state.cash < 0:
			mood_d -= 8
		cur_mood = clampi(cur_mood + mood_d, 10, 100)
		m["mood"] = cur_mood
		if cur_mood < 48 and bool(m.get("needs_raise", false)) and (state.turn_index - int(m.get("last_mood_alert_turn", -99))) >= 6:
			m["last_mood_alert_turn"] = state.turn_index
			state.add_inbox_message("talent", "情绪预警", "%s 情绪低落并期望加薪" % String(m.get("name", "")), "%s 当前情绪 %d、月薪 ¥%d（同档行情约 ¥%d），建议尽快调薪或谈心稳军心，谨防被竞品挖角！" % [String(m.get("name", "")), cur_mood, cur_sal_m, fair_sal_m], "danger")
		var loy: int = int(m.get("loyalty", 75))
		var is_leg: bool = bool(m.get("legendary", false))
		# 传奇高能人才若不关注容易被对手盯上；已成创业合伙人(affection>=80)绝不自然流失！
		var aff: int = int(m.get("affection", 40))
		var arch_drift: int = NpcEventSim.staff_archetype_loyalty_drift(state, m)
		var cash_comfort: int = int(round(250000.0 * EstateSim.era_economy_mult(state.year)))
		var esop_active: bool = int(m.get("esop_until_turn", -1)) > state.turn_index
		var is_exec: bool = not executive_role_of(state, mid_m).is_empty()
		var mood_loy_d: int = -2 if cur_mood < 45 else (1 if cur_mood >= 85 else 0)
		var raw_drift: int = (-1 if (is_leg and loy < 85) else (1 if state.cash > cash_comfort else 0)) + arch_drift + mood_loy_d
		var drift: int = maxi(0, raw_drift) if (aff >= 80 or esop_active or is_exec) else raw_drift
		# 总部阶梯护盾 + 战略管理部组织护盾缓解自然流失
		if drift < 0 and state.cash >= 0:
			drift = mini(0, drift + tier_shield)
			if drift < 0 and mgmt_shield_mult < 0.99:
				if drift == -1:
					drift = -1 if (state.turn_index % 2 == 0) else 0
				else:
					drift = int(round(float(drift) * mgmt_shield_mult))
		if state.cash < 0:
			drift -= 5
		loy = clampi(loy + drift, 10, 100)
		m["loyalty"] = loy
		var poach_prob: float = (0.18 if is_leg else 0.10) * (1.25 if NpcEventSim.staff_archetype(m) == "ambitious_star" else 1.0)
		var protected_m: bool = (aff >= 80 or esop_active or is_exec)
		if (not protected_m) and loy < 48 and rng.randf() < poach_prob:
			var l_tid: int = int(m.get("id", -1))
			leavers.append(l_tid)
			var vac_l: Dictionary = _describe_vacated_roles(state, l_tid)
			var left_txt: String = "%s 因忠诚度偏低（%d · 情绪 %d）被中关村竞品高薪挖走！%s" % [String(m.get("name", "")), loy, cur_mood, String(vac_l["note"])]
			state.add_inbox_message("talent", "员工跳槽", "%s 被竞品高薪挖走" % String(m.get("name", "")), left_txt, "danger", String(vac_l["panel"]), int(vac_l["arg"]), String(vac_l["label"]))
			events.append({
				"type": "staff_left",
				"room": String(m.get("room", "lab")),
				"staff_name": String(m.get("name", "")),
				"title": "人才流失警报",
				"text": left_txt,
			})
	for rtid in retirees:
		for i in range(state.staff.size() - 1, -1, -1):
			if int(state.staff[i].get("id", -1)) == rtid:
				_record_vacancy(state, state.staff[i])
				state.staff.remove_at(i)
				break
		_clear_talent_assignments(state, rtid, "")
	for tid in leavers:
		remove_poached_talent(state, tid)
