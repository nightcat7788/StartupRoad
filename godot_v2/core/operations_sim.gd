class_name OperationsSim
extends RefCounted

# 1996 DOS《中关村启示录》风格三档研发预算投入（省钱保命 / 标准平衡 / 重金冲神作）
const BUDGET_TIERS: Array = [
	{"tier": 0, "name": "精简省钱", "cost_mult": 0.75, "speed_mod": -0.12, "quality_mod": -4, "desc": "预算 0.75× · 速度 -12% · 品质 -4（现金吃紧保命试水）"},
	{"tier": 1, "name": "标准投入", "cost_mult": 1.00, "speed_mod": 0.00, "quality_mod": 0, "desc": "预算 1.00× · 标准工期与品质（均衡稳健）"},
	{"tier": 2, "name": "重金攻坚", "cost_mult": 1.55, "speed_mod": 0.18, "quality_mod": 5, "desc": "预算 1.55× · 速度 +18% · 品质 +5（冲击 90+ 一代神作）"},
]


static func category_tech_req(cat: Dictionary) -> int:
	# 还原 DOS GAME.RSC 品类难度系数 coeff (1.4..9.2) 对应的建议主程技术门槛 (18..86)
	var coeff: float = float(cat.get("coeff", 2.0))
	return clampi(int(round(coeff * 10.5)), 18, 86)


static func estimate_project_cost(state: GameState, data: DataLoader, category_id: int, budget_tier: int = 1) -> int:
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
	return maxi(6000, int(round(float(base_dev_cost) * ver_mult * (1.0 - v1_disc) * b_mult / 500.0)) * 500)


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


static func upcoming_categories(state: GameState, data: DataLoader, limit: int = 4) -> Array:
	var locked: Array = []
	for c in data.categories:
		var um: int = int(c.get("unlock_month", 0))
		if um > state.turn_index:
			locked.append({
				"id": int(c.get("id", 0)),
				"name": String(c.get("name", "")),
				"kind": String(c.get("kind", "software")),
				"unlock_month": um,
				"unlock_year": 1984 + (um / 12),
				"unlock_m": (um % 12) + 1,
			})
	locked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["unlock_month"]) < int(b["unlock_month"]))
	if locked.size() > limit:
		locked.resize(limit)
	return locked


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
	for p in state.own_products:
		if int(p.get("category_id", -1)) == category_id:
			next_ver = maxi(next_ver, int(p.get("version", 1)) + 1)
			prev_best_q = maxi(prev_best_q, int(p.get("weighted_score", 0)))
			active_units_sum += int(p.get("total_sold", 0))
			prev_ids.append(int(p.get("id", -1)))
			prev_names.append(String(p.get("name", "")))
	for ap in state.active_projects:
		if int(ap.get("category_id", -1)) == category_id:
			next_ver = maxi(next_ver, int(ap.get("version", 1)) + 1)
	prev_units = maxi(prev_units, active_units_sum)

	var has_pred: bool = next_ver >= 2
	var init_prog: float = (20.0 if next_ver >= 3 else 10.0) if has_pred else 0.0
	var q_floor: int = clampi(int(round(float(prev_best_q) * 0.75 + 4.0)), 40, 92) if (has_pred and prev_best_q > 0) else 0
	var wave_months: int = 4 if has_pred else 0
	var wave_boost: float = clampf(0.16 + float(prev_units) / 4500.0, 0.16, 0.34) if has_pred else 0.0
	var badge: String = "初代全新立项（V1.0）"
	if has_pred:
		if q_floor > 0:
			badge = "V%d 代际继承：起步 +%d%% · 保底 %d 分 · 4月换机潮 +%d%%" % [next_ver, int(init_prog), q_floor, int(round(wave_boost * 100.0))]
		else:
			badge = "V%d 代际迭代：起步 +%d%% · 4月换机潮 +%d%%" % [next_ver, int(init_prog), int(round(wave_boost * 100.0))]
	return {
		"category_id": category_id,
		"next_version": next_ver,
		"has_predecessor": has_pred,
		"prev_best_q": prev_best_q,
		"prev_units": prev_units,
		"active_predecessor_ids": prev_ids,
		"active_predecessor_names": prev_names,
		"init_progress": init_prog,
		"quality_floor": q_floor,
		"wave_months": wave_months,
		"wave_boost": wave_boost,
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
	budget_tier: int = 1
) -> Dictionary:
	if not data.categories_by_id.has(category_id):
		return {"ok": false, "msg": "无效的软硬件品类。"}
	var cat: Dictionary = data.categories_by_id[category_id]
	if int(cat.get("unlock_month", 0)) > state.turn_index:
		return {"ok": false, "msg": "该品类尚未解锁（需第 %d 月）。" % int(cat.get("unlock_month", 0))}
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
	var dev_cost: int = estimate_project_cost(state, data, category_id, tier_clamped)
	if state.cash < dev_cost:
		return {"ok": false, "msg": "立项研发经费需 ¥%d，现金不足。" % dev_cost}
	state.cash -= dev_cost
	state.category_max_version[cat_k] = next_ver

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
		var short_co: String = state.company_name.left(2)
		var short_cat: String = String(cat.get("name", "自研产品")).split("/")[0].split("(")[0].strip_edges().left(4)
		proj_name = "%s%s %d.0" % [short_co, short_cat, next_ver]

	# 规范化三项玩家侧重分配（严格保证每维 1..8 且总和恒等于 10）
	var f0: int = clampi(int(focus_alloc[0]) if focus_alloc.size() > 0 else 4, 1, 8)
	var f1: int = clampi(int(focus_alloc[1]) if focus_alloc.size() > 1 else 3, 1, 9 - f0)
	var f2: int = 10 - f0 - f1

	var proj: Dictionary = {
		"id": state.next_project_id,
		"name": proj_name,
		"category_id": category_id,
		"category_name": String(cat.get("name", "")),
		"kind": kind,
		"version": next_ver,
		"focus": [f0, f1, f2],
		"progress": float(pred.get("init_progress", 0.0)),
		"total_months": int(cat.get("dev_months", 4)),
		"budget": dev_cost,
		"budget_tier": tier_clamped,
		"extra_funded": false,
		"is_priority": state.active_projects.is_empty(),
		"lead_talent_id": eff_lead_id,
		"lead_name": eff_lead_name,
		"retire_predecessor": retire_predecessor,
		"prev_best_q": int(pred.get("prev_best_q", 0)),
		"prev_units": int(pred.get("prev_units", 0)),
	}
	state.next_project_id += 1
	state.active_projects.append(proj)
	ProgressionSim.unlock_feature(state, "research")
	var fac_hint: String = ""
	if kind == "hardware" and ProgressionSim.unlock_feature(state, "factory"):
		fac_hint = " 硬件赛道同步解锁顶部【工厂】！"
	var lead_hint: String = "（主程：%s）" % eff_lead_name if not eff_lead_name.is_empty() else ""
	var tier_lbl: String = String((BUDGET_TIERS[tier_clamped] as Dictionary)["name"])
	var inherit_hint: String = " 继承前代底蕴起步 +%d%%！" % int(proj["progress"]) if float(proj["progress"]) > 0.0 else ""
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
	return {"ok": true, "msg": "已将【%s】设为研发室头号重点项目（多项目并行时人手倾斜提速 +28%%）！" % target_name}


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
		proj["extra_funded"] = true
		proj["budget"] = int(proj.get("budget", 0)) + add_cost
		proj["progress"] = minf(98.0, float(proj.get("progress", 0.0)) + 16.0)
		return {"ok": true, "msg": "已为【%s】追加攻坚经费 ¥%d：进度立刻 +16%%，成品品质额外 +3！" % [String(proj["name"]), add_cost], "cost": add_cost}
	return {"ok": false, "msg": "未找到该在研项目。"}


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
		state.cash += refund
		return {"ok": true, "msg": "已中止在研项目【%s】及时止损，收回剩余研发经费 ¥%d。" % [nm, refund], "refund": refund}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func settle_monthly_research(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state.active_projects.is_empty():
		return
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var lab_count: int = int(lab_info.get("count", 0))
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var partner_rd: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "lab")) * 0.08)
	var share_div: float = 1.0 + float(state.active_projects.size() - 1) * 0.35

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
		var role_spd: float = 0.10 if (not lead_m.is_empty() and String(lead_m.get("role", "")) == kind) else 0.0
		var leg_spd: float = float(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_speed", 0.0)) if not lead_m.is_empty() else 0.0
		var eff_spd_tech: float = lead_tech * 0.65 + avg_tech * 0.35
		var bt_idx: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
		var bt_spd: float = float((BUDGET_TIERS[bt_idx] as Dictionary).get("speed_mod", 0.0))
		var tech_req: int = category_tech_req(cat)
		var req_spd_pen: float = -clampf(float(tech_req - int(round(eff_spd_tech))) * 0.008, 0.0, 0.24) if eff_spd_tech < float(tech_req) else 0.0
		var prio_mult: float = 1.0
		if state.active_projects.size() >= 2:
			prio_mult = 1.28 if bool(proj.get("is_priority", false)) else 0.88
		var speed_mult: float = maxf(0.45, (0.72 + (eff_spd_tech / 115.0) + minf(0.45, float(lab_count - 1) * 0.14) + EstateSim.total_rd_bonus(state) + partner_rd + role_spd + leg_spd + bt_spd + req_spd_pen) * prio_mult)
		var monthly_gain: float = maxf(0.42, speed_mult / share_div)

		var total_m: float = maxf(2.0, float(proj.get("total_months", 4)))
		var next_p: float = float(proj.get("progress", 0.0)) + (monthly_gain / total_m) * 100.0
		proj["progress"] = minf(100.0, next_p)
		if float(proj["progress"]) >= 100.0:
			var launched: Dictionary = _finalize_product(state, data, proj, avg_tech, lab_count, rng)
			var retired_old_names: Array = []
			if bool(proj.get("retire_predecessor", false)) and int(launched["version"]) >= 2:
				var kept_p: Array = []
				for old_p in state.own_products:
					if int(old_p.get("category_id", -1)) == cat_id and int(old_p.get("version", 1)) < int(launched["version"]):
						_record_category_heritage(state, cat_id, int(old_p.get("weighted_score", 0)), int(old_p.get("total_sold", 0)))
						retired_old_names.append(String(old_p.get("name", "")))
					else:
						kept_p.append(old_p)
				state.own_products = kept_p
			state.own_products.append(launched)
			state.total_own_products_launched += 1
			state.reputation = mini(100, state.reputation + 5)
			if state.total_own_products_launched == 1 or int(launched["version"]) >= 2 or int(launched["weighted_score"]) >= 78:
				state.add_chronicle("自研发布", "正式发布自研产品【%s】（%d分 · %s）" % [String(launched["name"]), int(launched["weighted_score"]), String(launched.get("media_rating", ""))])
			var wave_note: String = "（V%d 换机潮启动：4个月销量 +%d%%）" % [int(launched["version"]), int(round(float(launched.get("upgrade_wave_boost", 0.0)) * 100.0))] if int(launched.get("upgrade_wave_months", 0)) > 0 else ""
			var ret_note: String = " 前代【%s】已自动退役换代。" % "、".join(retired_old_names) if not retired_old_names.is_empty() else ""
			var lead_txt: String = "（主程 %s 领衔）" % String(launched.get("lead_name", "")) if not String(launched.get("lead_name", "")).is_empty() else ""
			var media_note: String = " %s「%s」" % [String(launched.get("media_rating", "")), String(launched.get("media_review", ""))]
			events.append({
				"type": "research_completed",
				"room": "lab",
				"title": "自研新品发布！",
				"lead_name": String(launched.get("lead_name", "")),
				"product_name": String(launched["name"]),
				"text": "【%s】%s正式上市！三维加权评分 %d 分（初始铺货 %d 套，零售价 ¥%d）。%s%s%s" % [
					String(launched["name"]),
					lead_txt,
					int(launched["weighted_score"]),
					int(launched["stock"]),
					int(launched["sell_price"]),
					wave_note,
					ret_note,
					media_note,
				],
				"product_id": int(launched["id"]),
			})
		else:
			events.append({
				"type": "research_progress",
				"room": "lab",
				"title": "研发推进",
				"text": "【%s】研发进度 %d%%" % [String(proj["name"]), int(round(float(proj["progress"])))],
			})
			remaining.append(proj)
	state.active_projects = remaining


static func _finalize_product(
	state: GameState,
	data: DataLoader,
	proj: Dictionary,
	avg_tech: float,
	lab_count: int,
	rng: RandomNumberGenerator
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
	var leg_q_bonus: float = float(int(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_quality", 0))) if not lead_m.is_empty() else 0.0
	var dist_q_bonus: float = float(int(EstateSim.district_bonus_summary(state, data).get("rd_quality_bonus", 0)))
	var fac_q_bonus: float = float(int(EstateSim.facility_bonuses(state).get("rd_quality_bonus", 0)))
	var support_syn: float = minf(10.0, float(support_cnt) * 2.2)

	var protag_q_bonus: float = float(int(EstateSim.protagonist_perk_info(state.protagonist_id).get("rd_quality_bonus", 0)))
	var rd_q_from_bonus: float = minf(10.0, EstateSim.total_rd_bonus(state) * 12.0)
	var bt_idx_q: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
	var bt_q_mod: float = float(int((BUDGET_TIERS[bt_idx_q] as Dictionary).get("quality_mod", 0)))
	var extra_fund_q: float = 3.0 if bool(proj.get("extra_funded", false)) else 0.0
	var tech_req_q: int = category_tech_req(cat)
	var req_q_delta: float = clampf((effective_tech - float(tech_req_q)) * 0.25, -8.0, 4.0)
	var base_q: float = effective_tech * 0.60 + 2.0 + support_syn + minf(14.0, float(ver - 1) * 4.0) + rd_q_from_bonus + role_q_bonus + leg_q_bonus + dist_q_bonus + fac_q_bonus + protag_q_bonus + bt_q_mod + extra_fund_q + req_q_delta
	var dim_scores: Array = []
	var weighted_sum: float = 0.0
	var f0_v: int = int(focus[0]) if focus.size() > 0 else 4
	var f1_v: int = int(focus[1]) if focus.size() > 1 else 3
	var f2_v: int = int(focus[2]) if focus.size() > 2 else 3
	for i in range(3):
		var w_market: int = int(dims[i].get("weight", 3)) if i < dims.size() else 3
		var f_player: int = int(focus[i]) if i < focus.size() else 3
		# 玩家研发投入侧重与三维权重契合度带来爆发分，同时允许偏科换取真实差异化定位收益
		var align_bonus: float = 10.0 - absf(float(f_player - w_market)) * 2.0
		var raw_s: float = base_q + align_bonus + rng.randf_range(-3.0, 5.0)
		var sc: int = clampi(int(round(raw_s)), 32, 99)
		dim_scores.append(sc)
		weighted_sum += float(sc * w_market)

	var weighted_score: int = clampi(int(round(weighted_sum / 10.0)), 35, 99)

	# 三轴定位差异化真实权衡：
	# 轴0(外观/易用) >= 5 -> 3个月首销爆发加成；轴1(性能/技术) >= 5 -> 旗舰溢价定价 +6%~12%；轴2(稳定/品质) >= 5 -> 生命周期 +6~12月且延缓老化
	var hype_months: int = 3 if f0_v >= 5 else 0
	var hype_boost: float = clampf(float(f0_v - 4) * 0.055, 0.0, 0.18) if f0_v >= 5 else 0.0
	var perf_price_mult: float = 1.0 + (clampf(float(f1_v - 4) * 0.04, 0.0, 0.14) if f1_v >= 5 else 0.0)
	var extra_life: int = mini(14, (f2_v - 4) * 4) if f2_v >= 5 else 0
	var focus_trait: String = ""
	if f0_v >= 5:
		focus_trait = "爆款易用（首销3月+%d%%）" % int(round(hype_boost * 100.0))
	elif f1_v >= 5:
		focus_trait = "性能旗舰（溢价+%d%%）" % int(round((perf_price_mult - 1.0) * 100.0))
	elif f2_v >= 5:
		focus_trait = "长寿品质（寿命+%d月）" % extra_life

	# V2/V3 代际品质保底与 4 个月换机潮
	var prev_best_q: int = int(proj.get("prev_best_q", 0))
	var prev_units: int = int(proj.get("prev_units", 0))
	for existing_p in state.own_products:
		if int(existing_p.get("category_id", -1)) == cat_id:
			prev_best_q = maxi(prev_best_q, int(existing_p.get("weighted_score", 0)))
			prev_units = maxi(prev_units, int(existing_p.get("total_sold", 0)))
	if ver >= 2 and prev_best_q > 0:
		var q_floor: int = clampi(int(round(float(prev_best_q) * 0.75 + 4.0)), 40, 92)
		if weighted_score < q_floor:
			var lift: int = q_floor - weighted_score
			weighted_score = q_floor
			for i in range(dim_scores.size()):
				dim_scores[i] = clampi(int(dim_scores[i]) + lift, 35, 99)

	var wave_months: int = 4 if ver >= 2 else 0
	var wave_boost: float = clampf(0.16 + float(prev_units) / 4500.0, 0.16, 0.34) if ver >= 2 else 0.0
	_record_category_heritage(state, cat_id, weighted_score, prev_units)

	var base_unit_price: int = int(cat.get("base_unit_price", 800))
	var cost_ratio: float = float(cat.get("unit_cost_ratio", 0.22))
	var sell_price: int = maxi(280, int(round(float(base_unit_price) * (0.85 + float(weighted_score) / 115.0) * perf_price_mult / 10.0)) * 10)
	var unit_cost: int = maxi(80, int(round(float(sell_price) * cost_ratio)))
	var init_stock: int = 120 if kind == "software" else (60 if EstateSim.total_factory_capacity(state) > 0 else 40)

	var dim_names: Array = []
	for i in range(3):
		dim_names.append(String(dims[i].get("name", "指标%d" % (i + 1))) if i < dims.size() else "指标%d" % (i + 1))

	# DOS 经典行业媒体评审星级与评语（《微电脑世界》/《大众软件》/《中国计算机报》风味）
	var best_dim_idx: int = 0
	for di_m in range(1, dim_scores.size()):
		if int(dim_scores[di_m]) > int(dim_scores[best_dim_idx]):
			best_dim_idx = di_m
	var best_dim_nm: String = String(dim_names[best_dim_idx]) if best_dim_idx < dim_names.size() else "核心性能"
	var media_rating: String = "★★★★★ 殿堂神作" if weighted_score >= 90 else ("★★★★☆ 行业标杆" if weighted_score >= 82 else ("★★★★ 精品力作" if weighted_score >= 72 else ("★★★ 实用之选" if weighted_score >= 60 else "★★ 尚待打磨")))
	var media_review: String = ""
	if weighted_score >= 88:
		media_review = "《中国计算机报》盛赞：%s登峰造极，堪称本代中关村现象级王牌！" % best_dim_nm
	elif weighted_score >= 78:
		media_review = "《微电脑世界》评测：%s表现惊艳，具备冲击赛道头把交椅的硬实力！" % best_dim_nm
	elif weighted_score >= 68:
		media_review = "《大众软件》短评：整体水准扎实，%s尤为突出，性价比颇受渠道青睐。" % best_dim_nm
	else:
		media_review = "《海淀科技报》简评：已具备商用交付能力，建议下代强化主程配置与研发投入。"

	var prod: Dictionary = {
		"id": state.next_product_id,
		"name": String(proj.get("name", "自研新品")),
		"category_id": cat_id,
		"category_name": String(cat.get("name", "")),
		"kind": kind,
		"version": ver,
		"budget_tier": bt_idx_q,
		"lead_talent_id": lead_id,
		"lead_name": lead_name,
		"dim_names": dim_names,
		"dim_scores": dim_scores,
		"weighted_score": weighted_score,
		"media_rating": media_rating,
		"media_review": media_review,
		"unit_cost": unit_cost,
		"base_price": sell_price,
		"sell_price": sell_price,
		"stock": init_stock,
		"age_months": 0,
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
	}
	state.next_product_id += 1
	return prod


static func restock_own_product(state: GameState, prod_id: int, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "生产/复制数量必须大于 0。"}
	for p in state.own_products:
		if int(p.get("id", -1)) == prod_id:
			var is_hw: bool = String(p.get("kind", "software")) == "hardware"
			var fcap: int = EstateSim.total_factory_capacity(state)
			var eff_qty: int = qty
			if is_hw and fcap <= 0:
				var out_rem: int = maxi(0, 120 - state.outsource_used_this_month)
				if out_rem <= 0:
					return {"ok": false, "msg": "本月无厂外协加工配额（120台/月）已用尽，请下月再补或租建自有工厂！"}
				eff_qty = mini(eff_qty, mini(80, out_rem))
			elif is_hw and fcap > 0:
				var fac_rem: int = FactorySim.available_capacity(state)
				if fac_rem < eff_qty:
					return {"ok": false, "msg": "本月自有工厂剩余产能不足（需 %d / 剩 %d 台），请调小批量或扩建工厂。" % [eff_qty, fac_rem]}
			# 合理化软硬件生产成本：软件压盘按 1.0x；硬件无自有工厂走外协需加价 +20%，有自有工厂直降 -15%~-32%（传奇硬件名将再降本）
			var mult: float = (EstateSim.hardware_cost_multiplier(state) if fcap > 0 else 1.20) if is_hw else 1.0
			if is_hw:
				var leg_hw_disc: float = 0.0
				for m in state.staff:
					if String(m.get("room", "")) == "lab":
						leg_hw_disc = maxf(leg_hw_disc, float(TalentSim.legend_trait_bonus(m, "hardware").get("hw_cost_discount", 0.0)))
				mult = maxf(0.65, mult - leg_hw_disc)
			var unit_c: int = maxi(40, int(round(float(int(p.get("unit_cost", 100))) * mult)))
			var cost: int = unit_c * eff_qty
			if state.cash < cost:
				return {"ok": false, "msg": "生产/压盘成本需 ¥%d，现金不足。" % cost}
			state.cash -= cost
			if is_hw and fcap <= 0:
				state.outsource_used_this_month += eff_qty
			elif is_hw and fcap > 0:
				state.factory_used_this_month += eff_qty
			p["stock"] = int(p.get("stock", 0)) + eff_qty
			var extra_tip: String = "（自有工厂降本 -%d%%）" % int(round((1.0 - mult) * 100.0)) if (is_hw and fcap > 0) else ("（外协加价 +20%% 且单批上限 80，建工厂更省钱）" if (is_hw and fcap <= 0) else "")
			return {"ok": true, "msg": "【%s】补货 %d 套（单价 ¥%d，总成本 ¥%d）%s，当前库存 %d。" % [String(p["name"]), eff_qty, unit_c, cost, extra_tip, int(p["stock"])]}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func retire_own_product(state: GameState, prod_id: int) -> Dictionary:
	for i in range(state.own_products.size()):
		if int(state.own_products[i].get("id", -1)) == prod_id:
			var p_ret: Dictionary = state.own_products[i]
			var nm: String = String(p_ret.get("name", "自研产品"))
			_record_category_heritage(state, int(p_ret.get("category_id", 0)), int(p_ret.get("weighted_score", 0)), int(p_ret.get("total_sold", 0)))
			state.own_products.remove_at(i)
			return {"ok": true, "msg": "已将老一代自研产品【%s】主动下架停产，腾出货架聚焦新品。" % nm}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func set_own_product_price(state: GameState, prod_id: int, new_price: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) == prod_id:
			var min_p: int = int(p.get("unit_cost", 100)) + 40
			var ref_p: int = int(p.get("base_price", p.get("sell_price", 1000)))
			var max_p: int = maxi(min_p + 200, int(round(float(ref_p) * 2.5)))
			var clamped: int = clampi(new_price, min_p, max_p)
			p["sell_price"] = clamped
			return {"ok": true, "msg": "【%s】零售价已调整为 ¥%d（合理区间 ¥%d–¥%d）。" % [String(p["name"]), clamped, min_p, max_p]}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func estimate_patent_license_offer(state: GameState, data: DataLoader, prod: Dictionary) -> Dictionary:
	var score: int = int(prod.get("weighted_score", 0))
	var licensed: Array = prod.get("patent_licensed_rivals", [])
	var can_lic: bool = score >= 72 and licensed.size() < 2 and (state.turn_index - int(prod.get("last_patent_turn", -99))) >= 3
	var cat: Dictionary = data.categories_by_id.get(int(prod.get("category_id", 0)), {})
	var coeff: float = float(cat.get("coeff", 2.0))
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	var era_m: float = EstateSim.era_economy_mult(state.year)
	var q_factor: float = clampf(float(score - 60) / 25.0, 0.45, 1.60)
	var upfront: int = maxi(25000, int(round(float(base_p) * (18.0 + coeff * 4.5) * q_factor * minf(3.5, 0.8 + era_m * 0.25) / 1000.0)) * 1000)
	var monthly_royalty: int = maxi(3500, int(round(float(upfront) * 0.14 / 500.0)) * 500)
	return {
		"can_license": can_lic,
		"licensed_count": licensed.size(),
		"max_licenses": 2,
		"upfront": upfront,
		"monthly_royalty": monthly_royalty,
		"months": 12,
		"total_est": upfront + monthly_royalty * 12,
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
		var best_rv: Dictionary = {}
		for rv in RivalAiSim.active_rivals(state):
			var rid: int = int(rv.get("id", -1))
			if licensed.has(rid) or int(rv.get("relation", 0)) < -10:
				continue
			if best_rv.is_empty() or int(rv.get("cash", 0)) > int(best_rv.get("cash", 0)):
				best_rv = rv
		if best_rv.is_empty():
			return {"ok": false, "msg": "当前暂无符合合作关系（关系 ≥ -10）的潜在被授权友商，请先举办茶话会缓和关系。"}
		var offer: Dictionary = estimate_patent_license_offer(state, data, p)
		var upfront: int = int(offer["upfront"])
		var monthly_r: int = int(offer["monthly_royalty"])
		var rvid: int = int(best_rv["id"])
		var rv_name: String = String(best_rv["name"])
		licensed.append(rvid)
		p["patent_licensed_rivals"] = licensed
		p["last_patent_turn"] = state.turn_index
		p["patent_income_total"] = int(p.get("patent_income_total", 0)) + upfront
		state.cash += upfront
		state.total_revenue += upfront
		state.reputation = mini(100, state.reputation + 3)
		RivalrySim.adjust_rival_relation(state, rvid, 15)
		best_rv["reputation"] = mini(99, int(best_rv.get("reputation", 25)) + 2)
		state.active_patent_royalties.append({
			"product_id": prod_id,
			"product_name": String(p["name"]),
			"rival_id": rvid,
			"rival_name": rv_name,
			"monthly_fee": monthly_r,
			"months_left": 12,
		})
		state.add_chronicle("专利授权", "向【%s】对外授权《%s》核心专利（首期 %s + 12月版税）" % [rv_name, String(p["name"]), ThemeFactory.fmt_compact_money(upfront)])
		return {
			"ok": true,
			"msg": "成功向【%s】授权《%s》核心专利！首期授权费 ¥%d 即刻到账，未来 12 个月每月再收专利版税 ¥%d（关系 +15 · 声望 +3）！" % [rv_name, String(p["name"]), upfront, monthly_r],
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
		state.cash += total_paid
		state.total_revenue += total_paid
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
	return maxi(10000, int(round(float(base_p) * 14.0 * minf(3.0, 0.85 + EstateSim.era_economy_mult(state.year) * 0.20) / 1000.0)) * 1000)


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
		p["packaging_upgraded"] = true
		p["weighted_score"] = mini(99, int(p.get("weighted_score", 70)) + 3)
		p["focus_extra_life"] = int(p.get("focus_extra_life", 0)) + 8
		p["launch_hype_months"] = maxi(int(p.get("launch_hype_months", 0)), 3)
		p["launch_hype_boost"] = maxf(float(p.get("launch_hype_boost", 0.0)), 0.14)
		state.reputation = mini(100, state.reputation + 2)
		return {"ok": true, "msg": "【%s】精装典藏改版上市（投入 ¥%d）：评分 +3（现 %d 分）、寿命 +8 月、焕新热销 3 月（+14%%）！" % [String(p["name"]), cost, int(p["weighted_score"])]}
	return {"ok": false, "msg": "未找到该自研产品。"}
