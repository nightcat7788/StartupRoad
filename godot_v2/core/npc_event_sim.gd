class_name NpcEventSim
extends RefCounted

# 致敬 1996 DOS《中关村启示录》NPC 体系：
# 1) 52 人风格普通员工招聘会（低月薪、高忠诚、实用型，对应 GAME.RSC 0x13D0 LOW 池）
# 2) 传奇人物性格标签与实战成长/夜校培训
# 3) 在职 NPC 主动敲门汇报职场对话事件（挖角挽留、技术突破、渠道公关、降本建议）

const GENERIC_POOL_NAMES: Array = [
	{"name": "窦雁翎", "gender": "女", "trait": "高校应届 · 细心稳重"},
	{"name": "韩永坚", "gender": "男", "trait": "机电厂老兵 · 硬件扎实"},
	{"name": "赵志强", "gender": "男", "trait": "中关村柜台熟手 · 善谈判"},
	{"name": "林小雅", "gender": "女", "trait": "财务计算机双修 · 极高忠诚"},
	{"name": "周明远", "gender": "男", "trait": "汇编爱好者 · 性价比高"},
	{"name": "孙海燕", "gender": "女", "trait": "海淀渠道能手 · 勤恳踏实"},
	{"name": "郑国华", "gender": "男", "trait": "研究所助理 · 调试严谨"},
	{"name": "陈晓峰", "gender": "男", "trait": "电子一条街跑单王"},
	{"name": "杨文静", "gender": "女", "trait": "文档排版能手 · 稳定性高"},
	{"name": "何志勇", "gender": "男", "trait": "主板焊修达人 · 吃苦耐劳"},
	{"name": "吴晓敏", "gender": "女", "trait": "高校采购对接专员"},
	{"name": "刘建军", "gender": "男", "trait": "微机组装老法师 · 极高忠诚"},
	{"name": "张秀兰", "gender": "女", "trait": "行政统筹能手 · 降耗增效"},
	{"name": "徐伟明", "gender": "男", "trait": "C语言新锐 · 成长迅速"},
	{"name": "郭建国", "gender": "男", "trait": "北方渠道老江湖"},
	{"name": "许嘉欣", "gender": "女", "trait": "软件测试专员 · 细致入微"},
]

const LEGEND_TRAITS: Dictionary = {
	"裘伯钧": "代码泰斗 · 研发攻坚之魂",
	"雷君": "极客劳模 · 警惕友商高薪挖角",
	"柳志远": "贸工技掌舵 · 渠道经营大师",
	"倪光华": "汉卡芯片泰斗 · 硬件品质加成",
	"万润涛": "实业元老 · 忠诚磐石",
	"段永基": "战略稳健 · 大局掌控者",
	"沈国钧": "全才高管 · 综合管理强手",
	"王志东": "软件奇才 · 需重点加薪稳心",
	"王先": "资深架构师 · 高阶技术中坚",
}


static func personality_tag(member: Dictionary) -> String:
	var nm: String = String(member.get("name", ""))
	if LEGEND_TRAITS.has(nm):
		return String(LEGEND_TRAITS[nm])
	var custom_t: String = String(member.get("trait", ""))
	if not custom_t.is_empty():
		return custom_t
	var tech: int = int(member.get("tech_skill", 65))
	var biz: int = int(member.get("biz_skill", 65))
	var loy: int = int(member.get("loyalty", 75))
	if loy >= 90:
		return "铁杆骨干 · 极高忠诚"
	if tech >= 85:
		return "核心极客 · 研发主力"
	if biz >= 85:
		return "王牌销冠 · 渠道奇兵"
	return "中关村实干派"


static func refresh_generic_candidates(state: GameState, rng: RandomNumberGenerator) -> void:
	# 每月招聘会提供 4 名高忠诚(82-98)、低月薪(¥280-¥540)普通实用人才（还原 DOS LOW 通用池）
	var hired_names: Dictionary = {}
	for m in state.staff:
		hired_names[String(m.get("name", ""))] = true

	var pool: Array = []
	for item in GENERIC_POOL_NAMES:
		if not hired_names.has(String(item["name"])):
			pool.append(item)
	if pool.is_empty():
		state.generic_candidates = []
		return

	var out: Array = []
	var used_idx: Dictionary = {}
	var target_n: int = mini(4, pool.size())
	var attempts: int = 0
	while out.size() < target_n and attempts < 24:
		attempts += 1
		var pick_i: int = rng.randi_range(0, pool.size() - 1)
		if used_idx.has(pick_i):
			continue
		used_idx[pick_i] = true
		var tmpl: Dictionary = pool[pick_i]
		var role_pick: int = rng.randi_range(0, 2)
		var role_s: String = "software" if role_pick == 0 else ("sales" if role_pick == 1 else "hardware")
		var tech: int = rng.randi_range(62, 78) if role_s != "sales" else rng.randi_range(48, 64)
		var biz: int = rng.randi_range(64, 80) if role_s == "sales" else rng.randi_range(48, 66)
		var sal: int = clampi(260 + (tech + biz - 100) * 4 + rng.randi_range(-20, 40), 260, 560)
		var loy: int = rng.randi_range(84, 98)
		out.append({
			"id": state.next_generic_talent_id,
			"name": String(tmpl["name"]),
			"gender": String(tmpl["gender"]),
			"age": rng.randi_range(22, 34),
			"role": role_s,
			"tech_skill": tech,
			"biz_skill": biz,
			"loyalty": loy,
			"monthly_salary": sal,
			"free_agent": true,
			"legendary": false,
			"is_generic": true,
			"trait": String(tmpl["trait"]),
		})
		state.next_generic_talent_id += 1
	state.generic_candidates = out


static func hire_generic_candidate(state: GameState, cand_id: int, room: String = "lab") -> Dictionary:
	var cap: int = EstateSim.total_staff_capacity(state)
	if state.staff.size() >= cap:
		return {"ok": false, "msg": "办公工位已满（%d/%d），请先在大地图租楼或扩建。" % [state.staff.size(), cap]}
	for i in range(state.generic_candidates.size()):
		var c: Dictionary = state.generic_candidates[i]
		if int(c.get("id", -1)) != cand_id:
			continue
		var sal: int = int(c.get("monthly_salary", 320))
		if state.cash < sal:
			return {"ok": false, "msg": "入职首月签约费需 ¥%d，当前现金不足。" % sal}
		state.cash -= sal
		var member: Dictionary = {
			"id": cand_id,
			"name": String(c["name"]),
			"gender": String(c.get("gender", "男")),
			"age": int(c.get("age", 25)),
			"role": String(c.get("role", "software")),
			"room": room,
			"tech_skill": int(c.get("tech_skill", 65)),
			"biz_skill": int(c.get("biz_skill", 65)),
			"loyalty": int(c.get("loyalty", 92)),
			"monthly_salary": sal,
			"legendary": false,
			"is_generic": true,
			"trait": String(c.get("trait", "中关村实干派")),
			"months_worked": 0,
		}
		state.staff.append(member)
		state.generic_candidates.remove_at(i)
		EstateSim.refresh_office_tier(state)
		return {"ok": true, "msg": "招聘会录用 %s（月薪 ¥%d · 忠诚 %d）加入%s！" % [String(member["name"]), sal, int(member["loyalty"]), String(TalentSim.ROOM_LABELS.get(room, room))], "member": member}
	return {"ok": false, "msg": "该应聘者已离场。"}


static func train_staff(state: GameState, talent_id: int) -> Dictionary:
	const TRAIN_COST: int = 3500
	if state.cash < TRAIN_COST:
		return {"ok": false, "msg": "中关村夜校/专项进修学费需 ¥%d，现金不足。" % TRAIN_COST}
	for m in state.staff:
		if int(m.get("id", -1)) != talent_id:
			continue
		if int(m.get("last_trained_turn", -99)) == state.turn_index:
			return {"ok": false, "msg": "%s 本月已参加过进修，请下月再安排。" % String(m["name"])}
		state.cash -= TRAIN_COST
		m["last_trained_turn"] = state.turn_index
		var room: String = String(m.get("room", "lab"))
		var msg_stat: String = ""
		if room == "sales":
			m["biz_skill"] = mini(99, int(m.get("biz_skill", 65)) + 4)
			msg_stat = "商务能力 +4 (现 %d)" % int(m["biz_skill"])
		else:
			m["tech_skill"] = mini(99, int(m.get("tech_skill", 65)) + 4)
			msg_stat = "技术能力 +4 (现 %d)" % int(m["tech_skill"])
		m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 6)
		return {"ok": true, "msg": "%s 完成中关村专项进修（学费 ¥%d）：%s，忠诚 +6！" % [String(m["name"]), TRAIN_COST, msg_stat]}
	return {"ok": false, "msg": "未找到该员工。"}


static func step_monthly_growth_and_events(state: GameState, rng: RandomNumberGenerator, events: Array) -> void:
	# 1. 在职员工实战自然成长（每满 6 个月按岗位提升能力）
	for m in state.staff:
		var mw: int = int(m.get("months_worked", 0)) + 1
		m["months_worked"] = mw
		if mw % 6 == 0:
			var r: String = String(m.get("room", "lab"))
			if r == "lab" and int(m.get("tech_skill", 65)) < 98:
				m["tech_skill"] = mini(98, int(m.get("tech_skill", 65)) + 1)
			elif r == "sales" and int(m.get("biz_skill", 65)) < 98:
				m["biz_skill"] = mini(98, int(m.get("biz_skill", 65)) + 1)
			elif r == "mgmt":
				m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 2)

	# 2. 每月刷新招聘会普通人才池
	refresh_generic_candidates(state, rng)

	# 3. 触发在职 NPC 职场互动对话事件（不与时代大事件抢弹窗，约每 4 个月触发一次）
	if not state.pending_era_event.is_empty() or not state.pending_npc_event.is_empty():
		return
	if state.staff.is_empty() or state.turn_index < 6:
		return
	if state.turn_index % 4 != 2:
		return

	# 优先检查是否有低忠诚(<72)传奇员工触发“友商重金挖角”真实危机
	var target_m: Dictionary = {}
	var ev_kind: String = ""
	for m in state.staff:
		if bool(m.get("legendary", false)) and int(m.get("loyalty", 80)) < 72:
			target_m = m
			ev_kind = "poach_crisis"
			break

	if target_m.is_empty():
		target_m = state.staff[rng.randi_range(0, state.staff.size() - 1)]
		var room_s: String = String(target_m.get("room", "lab"))
		if room_s == "lab" and not state.active_projects.is_empty():
			ev_kind = "tech_breakthrough"
		elif room_s == "sales" and (not state.agencies.is_empty() or not state.own_products.is_empty()):
			ev_kind = "sales_pitch"
		else:
			ev_kind = "morale_proposal"

	var tid: int = int(target_m.get("id", -1))
	var tname: String = String(target_m.get("name", "核心员工"))
	var rv_name: String = String(state.rivals[rng.randi_range(0, state.rivals.size() - 1)]["name"]) if not state.rivals.is_empty() else "中关村友商"

	match ev_kind:
		"poach_crisis":
			var bonus_cost: int = maxi(4000, int(target_m.get("monthly_salary", 600)) * 4)
			state.pending_npc_event = {
				"kind": "poach_crisis",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【核心人才告急】%s 遭 %s 重金挖角！" % [tname, rv_name],
				"dialogue": "“老板，%s 刚刚私下找到我，开出翻倍月薪邀请我过去带队。我心里其实还想留在 %s 干一番大事业，您看……”" % [rv_name, state.company_name],
				"choices": [
					{
						"label": "立刻加薪 +20%% 并发留任奖金（¥%d）" % bonus_cost,
						"desc": "支付 ¥%d 奖金并涨薪，%s 忠诚度大涨 +22，彻底打消跳槽念头。" % [bonus_cost, tname],
						"action": "retain_paid",
						"cost": bonus_cost,
					},
					{
						"label": "谈创业愿景与未来股权（不花现金）",
						"desc": "以情动人：声望高时可省钱稳住（忠诚 +6），但若对方忠诚过低可能当场离职！",
						"action": "retain_talk",
						"cost": 0,
					},
				],
			}
		"tech_breakthrough":
			var pr_name: String = String(state.active_projects[0].get("name", "主力新品"))
			state.pending_npc_event = {
				"kind": "tech_breakthrough",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【研发室捷报】%s 提出架构突破构想！" % tname,
				"dialogue": "“老板，我连夜重写了【%s】的底层模块，如果能批一笔 ¥6,000 设备与联调经费，项目进度能直接提前一大截，顺便还能沉淀新技术！”" % pr_name,
				"choices": [
					{
						"label": "特批 ¥6,000 研发攻坚经费",
						"desc": "【%s】研发进度 +22%%，%s 技术实力 +2、忠诚 +8！" % [pr_name, tname],
						"action": "boost_rd",
						"cost": 6000,
					},
					{
						"label": "口头嘉奖，按既定预算稳步推进",
						"desc": "节省资金，%s 研发进度稳步 +6%%、忠诚 +3。" % tname,
						"action": "steady_rd",
						"cost": 0,
					},
				],
			}
		"sales_pitch":
			state.pending_npc_event = {
				"kind": "sales_pitch",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【渠道前线】%s 带来高校与部委联展良机" % tname,
				"dialogue": "“老板，海淀高校信息中心下月要办联合产品观摩会。咱们出 ¥4,500 搭个精品展台，我保证把客流和口碑都打出来！”",
				"choices": [
					{
						"label": "批准 ¥4,500 展台公关预算",
						"desc": "接下来 2 个月全渠道销量 +16%%、声望 +3，%s 商务能力 +2！" % tname,
						"action": "boost_sales",
						"cost": 4500,
					},
					{
						"label": "派员参会交流即可（零预算）",
						"desc": "零支出积累口碑，公司声望 +1，%s 忠诚 +4。" % tname,
						"action": "steady_sales",
						"cost": 0,
					},
				],
			}
		_:
			state.pending_npc_event = {
				"kind": "morale_proposal",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【团队建言】%s 提议举办中关村技术沙龙" % tname,
				"dialogue": "“老板，最近大家加班挺辛苦。花 ¥3,000 办一场内部技术交流会加聚餐，既能凝聚全员士气，又能吸引中关村同行口碑！”",
				"choices": [
					{
						"label": "慷慨批准 ¥3,000 团队沙龙",
						"desc": "全体在职员工忠诚度 +8，公司行业声望 +2！",
						"action": "team_salon",
						"cost": 3000,
					},
					{
						"label": "感谢建议，发加班补贴慰问个人（¥800）",
						"desc": "仅花费 ¥800，%s 忠诚度 +10。" % tname,
						"action": "personal_care",
						"cost": 800,
					},
				],
			}

	events.append({
		"type": "npc_event",
		"room": String(target_m.get("room", "mgmt")),
		"title": String(state.pending_npc_event["title"]),
		"text": "%s 正在办公室等你拍板决策！" % tname,
	})


static func apply_npc_choice(state: GameState, choice_idx: int) -> Dictionary:
	if state.pending_npc_event.is_empty():
		return {"ok": false, "msg": "当前无待处理的员工汇报。"}
	var ev: Dictionary = state.pending_npc_event
	var choices: Array = ev.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "msg": "无效选项。"}
	var ch: Dictionary = choices[choice_idx]
	var cost: int = int(ch.get("cost", 0))
	var action: String = String(ch.get("action", ""))
	var tid: int = int(ev.get("staff_id", -1))
	var tname: String = String(ev.get("staff_name", "员工"))

	if cost > 0 and state.cash < cost:
		return {"ok": false, "msg": "执行该决策需要 ¥%d，当前现金不足（可选择零成本或低成本方案）。" % cost}

	var member: Dictionary = {}
	for m in state.staff:
		if int(m.get("id", -1)) == tid:
			member = m
			break

	state.cash -= cost
	state.pending_npc_event = {}
	state.npc_events_resolved += 1

	match action:
		"retain_paid":
			if not member.is_empty():
				var old_s: int = int(member.get("monthly_salary", 600))
				member["monthly_salary"] = maxi(old_s + 100, int(round(float(old_s) * 1.2)))
				member["loyalty"] = mini(100, int(member.get("loyalty", 70)) + 22)
			return {"ok": true, "msg": "成功高薪稳住 %s！忠诚度大幅提升至 %d，干劲十足！" % [tname, int(member.get("loyalty", 90))]}
		"retain_talk":
			if not member.is_empty() and (state.reputation >= 25 or int(member.get("loyalty", 60)) >= 58):
				member["loyalty"] = mini(100, int(member.get("loyalty", 60)) + 6)
				return {"ok": true, "msg": "%s 被你的创业宏图打动，决定留下共创中关村辉煌（忠诚 +6）！" % tname}
			if not member.is_empty():
				TalentSim.fire_talent(state, tid)
			return {"ok": true, "msg": "%s 婉拒了挽留，遗憾离职跳槽友商……（下次建议备足留任预算）" % tname}
		"boost_rd":
			if not state.active_projects.is_empty():
				state.active_projects[0]["progress"] = minf(98.0, float(state.active_projects[0].get("progress", 0.0)) + 22.0)
			if not member.is_empty():
				member["tech_skill"] = mini(99, int(member.get("tech_skill", 70)) + 2)
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			return {"ok": true, "msg": "研发攻坚大捷！主力项目进度 +22%%，%s 技术实力提升至 %d！" % [tname, int(member.get("tech_skill", 72))]}
		"steady_rd":
			if not state.active_projects.is_empty():
				state.active_projects[0]["progress"] = minf(98.0, float(state.active_projects[0].get("progress", 0.0)) + 6.0)
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 3)
			return {"ok": true, "msg": "稳妥采纳 %s 建议，研发进度 +6%%，团队士气平稳。" % tname}
		"boost_sales":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.16)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			state.reputation = mini(100, state.reputation + 3)
			if not member.is_empty():
				member["biz_skill"] = mini(99, int(member.get("biz_skill", 70)) + 2)
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 6)
			return {"ok": true, "msg": "海淀高校联合展台人气爆棚！未来 2 月销量 +16%%、声望 +3，%s 商务能力 +2！" % tname}
		"steady_sales":
			state.reputation = mini(100, state.reputation + 1)
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 4)
			return {"ok": true, "msg": "%s 代表公司参会交流，公司声望 +1。" % tname}
		"team_salon":
			for m2 in state.staff:
				m2["loyalty"] = mini(100, int(m2.get("loyalty", 75)) + 8)
			state.reputation = mini(100, state.reputation + 2)
			return {"ok": true, "msg": "中关村技术沙龙圆满举办！全员忠诚度 +8，行业声望 +2！" }
		_:
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 10)
			return {"ok": true, "msg": "已发放慰问补贴，%s 深受鼓舞（忠诚 +10）。" % tname}
