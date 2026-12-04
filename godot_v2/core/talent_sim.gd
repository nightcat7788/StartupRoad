class_name TalentSim
extends RefCounted

const ROOM_LABELS: Dictionary = {
	"lab": "研发实验室",
	"sales": "销售展厅",
	"mgmt": "战略管理部",
}
const POACH_MIN_REP: int = 20
const POACH_SALARY_MULT: int = 8


static func _decorate_candidate(state: GameState, t: Dictionary) -> Dictionary:
	var tid: int = int(t.get("id", -1))
	var copy: Dictionary = t.duplicate(true)
	var is_free: bool = bool(t.get("free_agent", true))
	var sal: int = int(t.get("monthly_salary", 600))
	var raw_poach: int = 0 if is_free else sal * POACH_SALARY_MULT
	if raw_poach > 0 and state.poach_discount_ids.has(str(tid)):
		raw_poach = int(round(float(raw_poach) * 0.5))
		copy["poach_discounted"] = true
	copy["poach_fee"] = raw_poach
	copy["min_rep"] = 0 if (is_free or bool(copy.get("poach_discounted", false))) else POACH_MIN_REP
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
	var sal: int = int(t.get("monthly_salary", 600))
	var discounted: bool = state.poach_discount_ids.has(str(talent_id))
	var emp_name: String = String(t.get("employer_name", "中关村友商"))
	var emp_cid: int = int(t.get("employer_cid", 0))
	if not is_free and not discounted and state.reputation < POACH_MIN_REP:
		return {"ok": false, "msg": "【%s】目前任【%s】%s，须公司声望达到 %d（或在商战中心执行【猎头渗透】）才愿洽谈跳槽！" % [
			String(t.get("name", "")), emp_name, String(t.get("employer_title", "核心高管")), POACH_MIN_REP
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
	state.staff.append(member)
	state.hired_talent_ids[str(talent_id)] = true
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


static func reassign_room(state: GameState, talent_id: int, new_room: String) -> Dictionary:
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			if String(m.get("room", "")) == new_room:
				return {"ok": false, "msg": "%s 当前已在 %s。" % [String(m["name"]), ROOM_LABELS.get(new_room, new_room)]}
			if int(m.get("last_reassign_turn", -99)) == state.turn_index:
				return {"ok": false, "msg": "%s 本月已调动过岗位，请下月再调整。" % String(m["name"])}
			m["room"] = new_room
			m["last_reassign_turn"] = state.turn_index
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


static func settle_monthly_loyalty(state: GameState, rng: RandomNumberGenerator, events: Array) -> void:
	var leavers: Array = []
	var retirees: Array = []
	var is_new_year: bool = (state.month == 1 and state.turn_index > 0)
	for m in state.staff:
		if is_new_year:
			m["age"] = int(m.get("age", 28)) + 1
			if int(m["age"]) >= 62:
				retirees.append(int(m.get("id", -1)))
				state.reputation = mini(100, state.reputation + 4)
				events.append({
					"type": "staff_retired",
					"room": String(m.get("room", "mgmt")),
					"title": "功勋元老光荣退休",
					"text": "%s 年满 %d 岁功成身退、光荣退休！多年来为 %s 培养了大批新人，行业声望 +4。" % [String(m.get("name", "")), int(m["age"]), state.company_name],
				})
				continue
		var loy: int = int(m.get("loyalty", 75))
		var is_leg: bool = bool(m.get("legendary", false))
		# 传奇高能人才（如忠诚度偏低的雷君/王志东）若不关注容易被对手盯上；已成创业合伙人(affection>=80)绝不流失！
		var aff: int = int(m.get("affection", 40))
		var drift: int = 0 if aff >= 80 else (-1 if (is_leg and loy < 85) else (1 if state.cash > 250000 else 0))
		if state.cash < 0:
			drift -= 5
		loy = clampi(loy + drift, 10, 100)
		m["loyalty"] = loy
		if loy < 48 and rng.randf() < (0.18 if is_leg else 0.10):
			leavers.append(int(m.get("id", -1)))
			events.append({
				"type": "staff_left",
				"room": String(m.get("room", "lab")),
				"title": "人才流失警报",
				"text": "%s 因忠诚度偏低（%d）被中关村竞品高薪挖走！" % [String(m.get("name", "")), loy],
			})
	for rtid in retirees:
		for i in range(state.staff.size() - 1, -1, -1):
			if int(state.staff[i].get("id", -1)) == rtid:
				state.staff.remove_at(i)
				break
	for tid in leavers:
		fire_talent(state, tid)
