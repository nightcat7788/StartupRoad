class_name TalentSim
extends RefCounted

const ROOM_LABELS: Dictionary = {
	"lab": "研发实验室",
	"sales": "销售展厅",
	"mgmt": "战略管理部",
}
const POACH_MIN_REP: int = 20
const POACH_SALARY_MULT: int = 8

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
			var cost: int = maxi(2000, int(m.get("monthly_salary", 600)) * 3)
			if state.cash < cost:
				return {"ok": false, "msg": "授予核心骨干期权激励需 ¥%d，当前现金不足。" % cost}
			state.cash -= cost
			m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 20)
			m["affection"] = mini(100, int(m.get("affection", 40)) + 15)
			m["esop_until_turn"] = state.turn_index + 12
			return {"ok": true, "msg": "已授予 %s 核心骨干期权激励（支出 ¥%d）：忠诚 +20（现 %d）、默契 +15，未来 12 个月锁定军心不衰减！" % [String(m["name"]), cost, int(m["loyalty"])]}
	return {"ok": false, "msg": "未找到该在职员工。"}


static func effective_poach_min_rep(state: GameState) -> int:
	var disc: int = int(EstateSim.office_tier_bonuses(state).get("poach_rep_discount", 0))
	return maxi(8, POACH_MIN_REP - disc)


static func _decorate_candidate(state: GameState, t: Dictionary) -> Dictionary:
	var tid: int = int(t.get("id", -1))
	var copy: Dictionary = t.duplicate(true)
	var is_free: bool = bool(t.get("free_agent", true))
	var base_sal: int = int(t.get("monthly_salary", 600))
	var sal: int = maxi(200, int(round(float(base_sal) * EstateSim.era_wage_mult(state.year) / 50.0)) * 50)
	copy["monthly_salary"] = sal
	var raw_poach: int = 0 if is_free else sal * POACH_SALARY_MULT
	if raw_poach > 0 and state.poach_discount_ids.has(str(tid)):
		raw_poach = int(round(float(raw_poach) * 0.5))
		copy["poach_discounted"] = true
	copy["poach_fee"] = raw_poach
	copy["min_rep"] = 0 if (is_free or bool(copy.get("poach_discounted", false))) else effective_poach_min_rep(state)
	var prof_c: Dictionary = talent_profile(copy)
	copy["alma_mater"] = String(prof_c.get("alma_mater", ""))
	copy["specialty_cats"] = prof_c.get("specialty_cats", [])
	copy["specialty_label"] = String(prof_c.get("specialty_label", ""))
	return copy


static func market_candidates(state: GameState, data: DataLoader) -> Array:
	# 海淀人才市场：仅收录自由职业/非传奇专才（传奇人物皆归属各自中关村公司，绝不蹲人才市场！）
	var out: Array = []
	for t in data.talents:
		var tid: int = int(t.get("id", -1))
		if state.hired_talent_ids.has(str(tid)):
			continue
		if int(t.get("appear_year", 1984)) > state.year:
			continue
		if not bool(t.get("free_agent", true)):
			continue
		out.append(_decorate_candidate(state, t))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (int(a.get("tech_skill", 0)) + int(a.get("biz_skill", 0))) > (int(b.get("tech_skill", 0)) + int(b.get("biz_skill", 0)))
	)
	return out


static func rival_legends(state: GameState, data: DataLoader) -> Array:
	# 中关村友商名将录：所有在职传奇人物均绑定各自真实公司，需满足声望或猎头渗透后重金挖角
	var out: Array = []
	for t in data.talents:
		var tid: int = int(t.get("id", -1))
		if state.hired_talent_ids.has(str(tid)):
			continue
		if int(t.get("appear_year", 1984)) > state.year:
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


static func upcoming_talents_info(state: GameState, data: DataLoader) -> Dictionary:
	var cnt: int = 0
	var next_y: int = 9999
	var next_leg: String = ""
	for t in data.talents:
		var ay: int = int(t.get("appear_year", 1984))
		if ay > state.year:
			cnt += 1
			if ay < next_y:
				next_y = ay
				next_leg = String(t.get("name", ""))
			elif ay == next_y and bool(t.get("legendary", false)):
				next_leg = String(t.get("name", ""))
	return {"count": cnt, "next_year": next_y if cnt > 0 else 0, "next_name": next_leg}


static func default_room_for_role(role: String) -> String:
	if role == "software" or role == "hardware":
		return "lab"
	if role == "sales":
		return "sales"
	return "mgmt"


static func hire_talent(state: GameState, data: DataLoader, talent_id: int, room: String = "") -> Dictionary:
	if state.hired_talent_ids.has(str(talent_id)):
		return {"ok": false, "msg": "该人才已在您麾下效力。"}
	if not data.talents_by_id.has(talent_id):
		return {"ok": false, "msg": "人才库中未找到此人。"}
	var cap: int = EstateSim.total_staff_capacity(state)
	if state.staff.size() >= cap:
		return {"ok": false, "msg": "办公工位已满（%d/%d），请先在大地图租楼或扩建。" % [state.staff.size(), cap]}

	var t: Dictionary = data.talents_by_id[talent_id]
	if int(t.get("appear_year", 1984)) > state.year:
		return {"ok": false, "msg": "%s 尚未踏入中关村（预计 %d 年登场）。" % [String(t.get("name", "")), int(t.get("appear_year", 1985))]}
	var is_free: bool = bool(t.get("free_agent", true))
	var base_sal: int = int(t.get("monthly_salary", 600))
	var sal: int = maxi(200, int(round(float(base_sal) * EstateSim.era_wage_mult(state.year) / 50.0)) * 50)
	var discounted: bool = state.poach_discount_ids.has(str(talent_id))
	var emp_name: String = String(t.get("employer_name", "中关村友商"))
	var emp_cid: int = int(t.get("employer_cid", 0))
	var min_poach_rep: int = effective_poach_min_rep(state)
	if not is_free and not discounted and state.reputation < min_poach_rep:
		return {"ok": false, "msg": "【%s】目前任【%s】%s，须公司声望达到 %d（或在商战中心执行【猎头渗透】）才愿洽谈跳槽！" % [
			String(t.get("name", "")), emp_name, String(t.get("employer_title", "核心高管")), min_poach_rep
		]}
	var fee: int = sal if is_free else (sal * (POACH_SALARY_MULT / 2) if discounted else sal * POACH_SALARY_MULT)
	if state.cash < fee:
		return {"ok": false, "msg": "%s需 ¥%d，当前现金不足。" % ["签约费用" if is_free else "重金挖角违约金", fee]}
	state.cash -= fee
	var assigned_room: String = room if not room.is_empty() else default_room_for_role(String(t.get("role", "software")))
	var member: Dictionary = {
		"id": talent_id,
		"name": String(t.get("name", "工程师")),
		"gender": String(t.get("gender", "男")),
		"age": int(t.get("age", 26)),
		"role": String(t.get("role", "software")),
		"room": assigned_room,
		"tech_skill": int(t.get("tech_skill", 70)),
		"biz_skill": int(t.get("biz_skill", 70)),
		"loyalty": int(t.get("loyalty", 75)),
		"monthly_salary": sal,
		"legendary": bool(t.get("legendary", false)),
		"former_company": emp_name if not is_free else "",
	}
	var prof_h: Dictionary = talent_profile(member)
	member["alma_mater"] = String(prof_h.get("alma_mater", ""))
	member["specialty_cats"] = prof_h.get("specialty_cats", [])
	member["specialty_label"] = String(prof_h.get("specialty_label", ""))
	state.staff.append(member)
	state.hired_talent_ids[str(talent_id)] = true
	if bool(member["legendary"]):
		state.add_chronicle("名将加盟", "延揽中关村传奇人物【%s】（%s）出任%s核心骨干！" % [String(member["name"]), String(member["alma_mater"]), String(ROOM_LABELS.get(assigned_room, assigned_room))])
	var rd_hint: String = ""
	if assigned_room == "lab" and ProgressionSim.unlock_feature(state, "research"):
		rd_hint = " 顶部【研发中心】同步解锁！"
	if not is_free and emp_cid > 0:
		RivalrySim.adjust_rival_relation(state, emp_cid, -18)
	if bool(member["legendary"]):
		state.reputation = mini(100, state.reputation + 3)
	EstateSim.refresh_office_tier(state)
	if is_free:
		return {"ok": true, "msg": "成功招募 %s 加入%s（支付签约费 ¥%d）。%s" % [String(member["name"]), ROOM_LABELS.get(assigned_room, assigned_room), fee, rd_hint], "member": member}
	return {"ok": true, "msg": "重金从【%s】挖角传奇名将 %s 加入%s（转会费 ¥%d · 与对方关系 -18）！%s" % [emp_name, String(member["name"]), ROOM_LABELS.get(assigned_room, assigned_room), fee, rd_hint], "member": member}


static func low_loyalty_staff(state: GameState, threshold: int = 60) -> Array:
	var out: Array = []
	for m in state.staff:
		if int(m.get("loyalty", 75)) < threshold:
			out.append(m)
	return out


static func stabilize_low_loyalty_staff(state: GameState, threshold: int = 60, pct: float = 0.12) -> Dictionary:
	var low_list: Array = low_loyalty_staff(state, threshold)
	if low_list.is_empty():
		return {"ok": false, "msg": "当前全员忠诚度均良好（≥%d），暂无被挖角风险！" % threshold}
	var raised_cnt: int = 0
	var add_payroll: int = 0
	for m in low_list:
		var old_s: int = int(m.get("monthly_salary", 600))
		var r: Dictionary = raise_salary(state, int(m.get("id", -1)), pct)
		if bool(r.get("ok", false)):
			raised_cnt += 1
			add_payroll += maxi(0, int(m.get("monthly_salary", old_s)) - old_s)
	if raised_cnt <= 0:
		return {"ok": false, "msg": "低忠诚员工本月均已调过薪，建议前往办公室一对一谈心或举办全员团建稳军心！"}
	return {"ok": true, "msg": "已一键为 %d 名低忠诚员工加薪稳军心（月薪合计 +%s，忠诚度大幅回升）！" % [raised_cnt, ThemeFactory.fmt_compact_money(add_payroll)], "count": raised_cnt, "add_payroll": add_payroll}


static func raise_salary(state: GameState, talent_id: int, pct: float = 0.2) -> Dictionary:
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			if int(m.get("last_raise_turn", -99)) == state.turn_index:
				return {"ok": false, "msg": "%s 本月已调过薪，请下月再议。" % String(m["name"])}
			var old_s: int = int(m.get("monthly_salary", 600))
			var new_s: int = maxi(old_s + 100, int(round(float(old_s) * (1.0 + pct))))
			m["monthly_salary"] = new_s
			m["loyalty"] = mini(100, int(m.get("loyalty", 70)) + 14)
			m["last_raise_turn"] = state.turn_index
			return {"ok": true, "msg": "已为 %s 调薪至 ¥%d/月，忠诚度提升至 %d。" % [String(m["name"]), new_s, int(m["loyalty"])]}
	return {"ok": false, "msg": "未找到该员工。"}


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


static func reassign_room(state: GameState, talent_id: int, new_room: String) -> Dictionary:
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			if String(m.get("room", "")) == new_room:
				return {"ok": false, "msg": "%s 当前已在 %s。" % [String(m["name"]), ROOM_LABELS.get(new_room, new_room)]}
			if int(m.get("last_reassign_turn", -99)) == state.turn_index:
				return {"ok": false, "msg": "%s 本月已调动过岗位，请下月再调整。" % String(m["name"])}
			m["room"] = new_room
			m["last_reassign_turn"] = state.turn_index
			_clear_talent_assignments(state, talent_id, new_room)
			return {"ok": true, "msg": "%s 已调岗至 %s。" % [String(m["name"]), ROOM_LABELS.get(new_room, new_room)]}
	return {"ok": false, "msg": "未找到该员工。"}


static func fire_talent(state: GameState, talent_id: int) -> Dictionary:
	for i in range(state.staff.size()):
		if int(state.staff[i].get("id", -1)) == talent_id:
			var nm: String = String(state.staff[i].get("name", ""))
			var is_leg: bool = bool(state.staff[i].get("legendary", false))
			state.staff.remove_at(i)
			state.hired_talent_ids.erase(str(talent_id))
			state.poach_discount_ids.erase(str(talent_id))
			_clear_talent_assignments(state, talent_id, "")
			if is_leg:
				state.reputation = maxi(0, state.reputation - 3)
			return {"ok": true, "msg": "已解聘 %s。" % nm}
	return {"ok": false, "msg": "未找到该员工。"}


static func total_monthly_payroll(state: GameState) -> int:
	var total: int = 0
	for m in state.staff:
		total += int(m.get("monthly_salary", 0))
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
		cost_discount = clampf(float(cnt) * per_head_disc * cost_mult + float(mgmt_partners) * 0.02, 0.0, 0.18)
		if avg_biz >= 70.0:
			loyalty_shield_mult = 0.5
		credit_bonus = clampf(float(cnt) * (0.045 + clampf((avg_biz - 55.0) * 0.001, 0.0, 0.035)) + extra_credit + float(mgmt_partners) * 0.03, 0.0, 0.24)
		tender_bonus = clampf(float(cnt) * (0.050 + clampf((avg_biz - 55.0) * 0.001, 0.0, 0.035)) + extra_tender, 0.0, 0.22)
	return {
		"count": cnt,
		"avg_biz": avg_biz,
		"cost_discount": cost_discount,
		"loyalty_shield_mult": loyalty_shield_mult,
		"credit_bonus": credit_bonus,
		"tender_bonus": tender_bonus,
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


static func settle_monthly_loyalty(state: GameState, rng: RandomNumberGenerator, events: Array) -> void:
	var leavers: Array = []
	var retirees: Array = []
	var is_new_year: bool = (state.month == 1 and state.turn_index > 0)
	var tier_b: Dictionary = EstateSim.office_tier_bonuses(state)
	var tier_shield: int = int(tier_b.get("loyalty_shield", 0))
	var mgmt_b: Dictionary = mgmt_bonus_summary(state)
	var mgmt_shield_mult: float = float(mgmt_b.get("loyalty_shield_mult", 1.0))

	for m in state.staff:
		if is_new_year:
			m["age"] = int(m.get("age", 28)) + 1
			# 温和年度薪酬通胀（+3.5%/年），防止在职员工月薪 40 年纹丝不动
			var cur_ms: int = int(m.get("monthly_salary", 600))
			m["monthly_salary"] = maxi(cur_ms + 20, int(round(float(cur_ms) * 1.035 / 10.0)) * 10)
			if int(m["age"]) >= 62:
				retirees.append(int(m.get("id", -1)))
				state.reputation = mini(100, state.reputation + 4)
				if bool(m.get("legendary", false)):
					state.add_chronicle("功勋荣退", "传奇元老【%s】年满 %d 岁功成身退，为%s薪火相传留下宝贵底蕴！" % [String(m.get("name", "")), int(m["age"]), state.company_name])
				events.append({
					"type": "staff_retired",
					"room": String(m.get("room", "mgmt")),
					"title": "功勋元老光荣退休",
					"text": "%s 年满 %d 岁功成身退、光荣退休！多年来为 %s 培养了大批新人，行业声望 +4。" % [String(m.get("name", "")), int(m["age"]), state.company_name],
				})
				continue
		var loy: int = int(m.get("loyalty", 75))
		var is_leg: bool = bool(m.get("legendary", false))
		# 传奇高能人才若不关注容易被对手盯上；已成创业合伙人(affection>=80)绝不自然流失！
		var aff: int = int(m.get("affection", 40))
		var arch_drift: int = NpcEventSim.staff_archetype_loyalty_drift(state, m)
		var cash_comfort: int = int(round(250000.0 * EstateSim.era_economy_mult(state.year)))
		var esop_active: bool = int(m.get("esop_until_turn", -1)) > state.turn_index
		var drift: int = 0 if (aff >= 80 or esop_active) else ((-1 if (is_leg and loy < 85) else (1 if state.cash > cash_comfort else 0)) + arch_drift)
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
		if loy < 48 and rng.randf() < poach_prob:
			leavers.append(int(m.get("id", -1)))
			events.append({
				"type": "staff_left",
				"room": String(m.get("room", "lab")),
				"staff_name": String(m.get("name", "")),
				"title": "人才流失警报",
				"text": "%s 因忠诚度偏低（%d）被中关村竞品高薪挖走！" % [String(m.get("name", "")), loy],
			})
	for rtid in retirees:
		for i in range(state.staff.size() - 1, -1, -1):
			if int(state.staff[i].get("id", -1)) == rtid:
				state.staff.remove_at(i)
				break
		_clear_talent_assignments(state, rtid, "")
	for tid in leavers:
		fire_talent(state, tid)
