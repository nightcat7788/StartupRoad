class_name OperationsSim
extends RefCounted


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
	retire_predecessor: bool = false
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

	var dev_cost: int = int(cat.get("dev_cost", 20000))
	if state.cash < dev_cost:
		return {"ok": false, "msg": "立项研发经费需 ¥%d，现金不足。" % dev_cost}
	state.cash -= dev_cost

	var kind: String = String(cat.get("kind", "software"))
	var pred: Dictionary = predecessor_preview(state, category_id)
	var cat_k: String = str(category_id)
	var next_ver: int = int(pred.get("next_version", 1))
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
	var inherit_hint: String = " 继承前代底蕴起步 +%d%%！" % int(proj["progress"]) if float(proj["progress"]) > 0.0 else ""
	return {"ok": true, "msg": "已立项自研【%s】%s，投入研发经费 ¥%d，预计 %d 个月完成。%s%s" % [proj_name, lead_hint, dev_cost, int(proj["total_months"]), inherit_hint, fac_hint], "project": proj}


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
		var speed_mult: float = 0.72 + (eff_spd_tech / 115.0) + minf(0.45, float(lab_count - 1) * 0.14) + EstateSim.total_rd_bonus(state) + partner_rd + role_spd + leg_spd
		var monthly_gain: float = maxf(0.45, speed_mult / share_div)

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
			var wave_note: String = "（V%d 换机潮启动：4个月销量 +%d%%）" % [int(launched["version"]), int(round(float(launched.get("upgrade_wave_boost", 0.0)) * 100.0))] if int(launched.get("upgrade_wave_months", 0)) > 0 else ""
			var ret_note: String = " 前代【%s】已自动退役换代。" % "、".join(retired_old_names) if not retired_old_names.is_empty() else ""
			var lead_txt: String = "（主程 %s 领衔）" % String(launched.get("lead_name", "")) if not String(launched.get("lead_name", "")).is_empty() else ""
			events.append({
				"type": "research_completed",
				"room": "lab",
				"title": "自研新品发布！",
				"lead_name": String(launched.get("lead_name", "")),
				"product_name": String(launched["name"]),
				"text": "【%s】%s正式上市！三维加权评分 %d 分（初始铺货 %d 套，零售价 ¥%d）。%s%s" % [
					String(launched["name"]),
					lead_txt,
					int(launched["weighted_score"]),
					int(launched["stock"]),
					int(launched["sell_price"]),
					wave_note,
					ret_note,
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

	var base_q: float = effective_tech * 0.60 + 2.0 + support_syn + minf(14.0, float(ver - 1) * 4.0) + EstateSim.total_rd_bonus(state) * 18.0 + role_q_bonus + leg_q_bonus + dist_q_bonus + fac_q_bonus
	var dim_scores: Array = []
	var weighted_sum: float = 0.0
	for i in range(3):
		var w_market: int = int(dims[i].get("weight", 3)) if i < dims.size() else 3
		var f_player: int = int(focus[i]) if i < focus.size() else 3
		# 玩家研发投入侧重与原版三维权重契合度越高，该维度爆发分越高！
		var align_bonus: float = 10.0 - absf(float(f_player - w_market)) * 2.4
		var raw_s: float = base_q + align_bonus + rng.randf_range(-3.0, 5.0)
		var sc: int = clampi(int(round(raw_s)), 32, 99)
		dim_scores.append(sc)
		weighted_sum += float(sc * w_market)

	var weighted_score: int = clampi(int(round(weighted_sum / 10.0)), 35, 99)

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
	var sell_price: int = maxi(280, int(round(float(base_unit_price) * (0.85 + float(weighted_score) / 115.0) / 10.0)) * 10)
	var unit_cost: int = maxi(80, int(round(float(sell_price) * cost_ratio)))
	var init_stock: int = 120 if kind == "software" else 60

	var dim_names: Array = []
	for i in range(3):
		dim_names.append(String(dims[i].get("name", "指标%d" % (i + 1))) if i < dims.size() else "指标%d" % (i + 1))

	var prod: Dictionary = {
		"id": state.next_product_id,
		"name": String(proj.get("name", "自研新品")),
		"category_id": cat_id,
		"category_name": String(cat.get("name", "")),
		"kind": kind,
		"version": ver,
		"lead_talent_id": lead_id,
		"lead_name": lead_name,
		"dim_names": dim_names,
		"dim_scores": dim_scores,
		"weighted_score": weighted_score,
		"unit_cost": unit_cost,
		"base_price": sell_price,
		"sell_price": sell_price,
		"stock": init_stock,
		"age_months": 0,
		"total_sold": 0,
		"total_revenue": 0,
		"upgrade_wave_months": wave_months,
		"upgrade_wave_boost": wave_boost,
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
