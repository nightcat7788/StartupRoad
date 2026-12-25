class_name SiliconValleySim
extends RefCounted

# v3.7 双城硅谷核心模拟：中美收入/地产收敛倍率、2000-06 三档开城、2001-06..2003-06 泡沫抄底与跨洋蓝图接力。

const CONV_YEARS: Array[int] = [2000, 2005, 2010, 2015, 2020, 2026]
const CONV_WAGE: Array[float] = [4.0, 3.4, 2.8, 2.3, 2.0, 1.8]
const CONV_RENT: Array[float] = [3.0, 2.6, 2.2, 1.8, 1.6, 1.45]
const CONV_BUY: Array[float] = [2.2, 1.9, 1.6, 1.4, 1.3, 1.2]

const SV_DISTRICT_META: Dictionary = {
	"sv_palo_alto": {"name": "帕洛阿托学术走廊", "perk": "硅谷蓝图提速 +8%"},
	"sv_mountain_view": {"name": "山景城花园园区", "perk": "软件/云/AI 蓝图品质 +1"},
	"sv_sand_hill": {"name": "砂丘资本大道", "perk": "VC 估值与北美上市筹备加成"},
	"sv_san_jose": {"name": "圣何塞精密制造谷", "perk": "高端硬件样机成本 -4%"},
	"sv_bay_port": {"name": "旧金山湾港与金融展示区", "perk": "北美首发热度与媒体曝光加成"},
}


static func _lerp_conv(year: int, values: Array[float]) -> float:
	if year <= CONV_YEARS[0]:
		return values[0]
	var last_i: int = CONV_YEARS.size() - 1
	if year >= CONV_YEARS[last_i]:
		return values[last_i]
	for i in range(last_i):
		var y0: int = CONV_YEARS[i]
		var y1: int = CONV_YEARS[i + 1]
		if year >= y0 and year <= y1:
			var t: float = float(year - y0) / float(maxi(1, y1 - y0))
			return snappedf(lerpf(values[i], values[i + 1], t), 0.01)
	return values[last_i]


static func sv_wage_conv(year: int) -> float:
	return _lerp_conv(year, CONV_WAGE)


static func sv_rent_conv(year: int) -> float:
	return _lerp_conv(year, CONV_RENT)


static func sv_buy_conv(year: int) -> float:
	return _lerp_conv(year, CONV_BUY)


static func is_bubble_window(year: int, month: int) -> bool:
	var ym: int = year * 100 + month
	return ym >= 200106 and ym <= 200306


static func bubble_months_left(year: int, month: int) -> int:
	if not is_bubble_window(year, month):
		return 0
	return maxi(0, (2003 - year) * 12 + (6 - month) + 1)


static func sv_estate_price_mult(year: int, month: int) -> float:
	return sv_buy_conv(year) * (0.65 if is_bubble_window(year, month) else 1.0)


static func sv_estate_rent_mult(year: int, month: int) -> float:
	return sv_rent_conv(year) * (0.65 if is_bubble_window(year, month) else 1.0)


static func sv_sign_bonus_mult(year: int, month: int) -> float:
	return 0.60 if is_bubble_window(year, month) else 1.0


static func usd_cny_rate(year: int) -> float:
	if year < 1994:
		return 5.50
	if year < 2005:
		return 8.28
	if year < 2010:
		return 7.30
	if year < 2015:
		return 6.35
	if year < 2020:
		return 6.75
	return 7.15


static func sv_opening_quotes(state: GameState) -> Dictionary:
	var yr: int = state.year if state != null else 2000
	var ops: float = EstateSim.era_ops_mult(yr)
	return {
		"heavy_cost": int(round(180000.0 * ops / 1000.0)) * 1000,
		"garage_cost": int(round(40000.0 * ops / 1000.0)) * 1000,
		"later_cost": int(round(280000.0 * ops / 1000.0)) * 1000,
		"fx": usd_cny_rate(yr),
	}


static func sv_sites(state: GameState) -> Array:
	var out: Array = []
	if state == null:
		return out
	for s in state.owned_sites:
		var sd: Dictionary = s as Dictionary
		if String(sd.get("city", "zgc")) == "sv" and not EstateSim.is_site_inactive(String(sd.get("mode", "rent"))):
			out.append(sd)
	return out


static func has_sv_district(state: GameState, data: DataLoader, district_id: String) -> bool:
	var eff_data: DataLoader = EstateSim.resolve_data(data)
	for s in sv_sites(state):
		var lid: int = int((s as Dictionary).get("landmark_id", -1))
		var lm: Dictionary = eff_data.landmarks_by_id.get(lid, {}) as Dictionary if eff_data != null else {}
		if String(lm.get("district", "")) == district_id:
			return true
	return false


static func record_bubble_deal(state: GameState, deal_key: String) -> bool:
	if state == null or not is_bubble_window(state.year, state.month):
		return false
	var flag_k: String = "sv_bubble_" + deal_key
	if state.sv_bubble_dealt_ids.has(flag_k):
		return false
	state.sv_bubble_dealt_ids[flag_k] = state.date_string()
	state.sv_bubble_deals += 1
	return true


static func defer_silicon_valley(state: GameState) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态无效。"}
	if state.sv_opened:
		return {"ok": true, "msg": "硅谷据点已经开通。"}
	state.sv_open_mode = "deferred"
	return {"ok": true, "msg": "暂留中关村深耕，后续可随时在左下角双城胶囊补开硅谷据点。"}


static func open_silicon_valley(state: GameState, data: DataLoader, mode: String = "garage") -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态无效。"}
	if state.sv_opened:
		return {"ok": true, "msg": "硅谷据点已启用，可直接切换湾区沙盘。"}
	var quotes: Dictionary = sv_opening_quotes(state)
	var cost: int = int(quotes["garage_cost"])
	var free_months: int = 6
	var label: String = "轻资产车库入湾"
	if mode == "heavy":
		cost = int(quotes["heavy_cost"])
		free_months = 12
		label = "独立重资产进驻硅谷"
	elif mode == "later":
		cost = int(quotes["later_cost"])
		free_months = 3
		label = "补开硅谷据点"
	if state.cash < cost:
		return {"ok": false, "msg": "现金不足，%s 需 %s。" % [label, ThemeFactory.fmt_compact_money(cost)]}
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	state.sv_opened = true
	state.sv_open_mode = mode
	state.sv_free_rent_until = state.turn_index + free_months
	if mode == "heavy":
		state.story_flags["sv_free_bp_vouchers"] = int(state.story_flags.get("sv_free_bp_vouchers", 0)) + 1
	var eff_data: DataLoader = EstateSim.resolve_data(data)
	# 重资产模式配租 108 号山景城园区工坊（或回退 100 号车库）享 12 月免租 + 首张蓝图免费券；轻资产配租 100 号车库享 6 月免租
	var start_lid: int = 108 if (mode == "heavy" and eff_data != null and eff_data.landmarks_by_id.has(108)) else 100
	var start_nm_def: String = "山景城研发园" if start_lid == 108 else "榆树街车库工坊"
	if EstateSim.get_site_by_landmark(state, start_lid).is_empty() and eff_data != null and eff_data.landmarks_by_id.has(start_lid):
		var lm: Dictionary = eff_data.landmarks_by_id[start_lid] as Dictionary
		var m_rent: int = EstateSim.current_rent(lm, state.year, state.month)
		state.owned_sites.append({
			"landmark_id": start_lid,
			"name": String(lm.get("name", start_nm_def)),
			"zone_type": String(lm.get("zone_type", "mixed")),
			"city": "sv",
			"col": 0,
			"row": 0,
			"mode": "rent",
			"role": "lab",
			"level": 2 if mode == "heavy" else 1,
			"monthly_rent": m_rent,
			"deposit": 0,
			"leased_turn": state.turn_index,
			"free_rent_until": state.turn_index + free_months,
			"staff_capacity": int(lm.get("staff_capacity", 24 if mode == "heavy" else 12)),
			"store_capacity": 0,
			"rd_speed_bonus": 0.0,
			"factory_capacity": 0,
		})
	# 开通北美贸易节点并 1:1 同步至 overseas_markets
	var nodes_d: Dictionary = GlobalTradeSim.ensure_nodes(state)
	var na_nd: Dictionary = nodes_d["na"] as Dictionary
	na_nd["export_open"] = true
	if String(na_nd.get("tier", "none")) in ["", "none", "locked", "import"]:
		na_nd["tier"] = "self"
	na_nd["pre_unlocked"] = false
	GlobalTradeSim.sync_overseas_markets(state)
	state.add_reputation(6 if mode == "heavy" else 2)
	var extra_note: String = "（含 12 月免租与首张跨洋蓝图免单券）" if mode == "heavy" else "（含 %d 个月免租缓冲）" % free_months
	state.add_chronicle("双城启幕", "%s（投入 %s），%s挂牌%s，北美节点同步开通。" % [label, ThemeFactory.fmt_compact_money(cost), start_nm_def, extra_note])
	return {"ok": true, "msg": "%s完成，已入驻%s%s，可点击左下角胶囊切换硅谷沙盘。" % [label, start_nm_def, extra_note]}


static func max_concurrent_blueprints(state: GameState) -> int:
	if state == null or not state.sv_opened:
		return 0
	return 2 if sv_sites(state).size() >= 2 else 1


static func estimate_blueprint_cost(state: GameState, data: DataLoader, category_id: int) -> Dictionary:
	var eff_data: DataLoader = EstateSim.resolve_data(data)
	var cat: Dictionary = eff_data.categories_by_id.get(category_id, {}) as Dictionary if eff_data != null else {}
	var base_rd: int = int(cat.get("rd_base_cost", 36000))
	var cost: int = maxi(15000, int(round(float(base_rd) * EstateSim.era_rd_cost_mult(state.year) * 0.55 / 1000.0)) * 1000)
	var has_voucher: bool = int(state.story_flags.get("sv_free_bp_vouchers", 0)) > 0
	if has_voucher:
		cost = 0
	var base_months: float = 5.0
	var spd_mult: float = 1.0
	if has_sv_district(state, eff_data, "sv_palo_alto"):
		spd_mult += 0.08
	if state.rd_tech_platforms.has("sv_compiler_os"):
		spd_mult += 0.15
	var sv_perks: Dictionary = TalentSim.team_sv_perks(state)
	spd_mult += float(sv_perks.get("sv_blueprint_speed", 0.0))
	spd_mult += DomesticSimExt.expat_sv_speed_bonus(state)
	var has_us_eng: bool = false
	for st_i in state.staff:
		var sd: Dictionary = st_i as Dictionary
		if String(sd.get("region", "")) == "sv" and String(sd.get("role", "")) in ["software", "hardware"]:
			has_us_eng = true
			break
	if has_us_eng:
		spd_mult += 0.12
	var months: int = clampi(int(round(base_months / spd_mult)), 2, 5)
	var is_sw: bool = String(cat.get("kind", "software")) == "software"
	var q_cap_bonus: int = 3
	if has_sv_district(state, eff_data, "sv_mountain_view") and is_sw:
		q_cap_bonus += 1
	if state.rd_tech_platforms.has("sv_compiler_os") and is_sw:
		q_cap_bonus = maxi(q_cap_bonus, 3) + 1
	q_cap_bonus += int(sv_perks.get("relay_quality_cap_bonus", 0))
	var hw_disc: float = 0.08 + (0.04 if has_sv_district(state, eff_data, "sv_san_jose") and not is_sw else 0.0)
	return {
		"cost": cost,
		"free_voucher": has_voucher,
		"months": months,
		"quality_cap_bonus": mini(5, q_cap_bonus),
		"init_progress_bonus": 15,
		"hw_cost_discount": minf(0.12, hw_disc),
		"cat_name": String(cat.get("name", "科技品类")),
	}


static func start_sv_blueprint(state: GameState, data: DataLoader, category_id: int) -> Dictionary:
	if state == null or not state.sv_opened:
		return {"ok": false, "msg": "尚未开通硅谷据点，无法启动跨洋蓝图。"}
	if sv_sites(state).is_empty():
		return {"ok": false, "msg": "请先在硅谷地图租入或购置一处据点。"}
	var active_n: int = 0
	for bp in state.sv_blueprints:
		if not bool((bp as Dictionary).get("ready", false)):
			active_n += 1
	if active_n >= max_concurrent_blueprints(state):
		return {"ok": false, "msg": "当前硅谷蓝图槽位已满（最多并行 %d 项）。" % max_concurrent_blueprints(state)}
	var q: Dictionary = estimate_blueprint_cost(state, data, category_id)
	var cost: int = int(q["cost"])
	if state.cash < cost:
		return {"ok": false, "msg": "现金不足，立项硅谷蓝图需 %s。" % ThemeFactory.fmt_compact_money(cost)}
	if bool(q.get("free_voucher", false)):
		state.story_flags["sv_free_bp_vouchers"] = maxi(0, int(state.story_flags.get("sv_free_bp_vouchers", 1)) - 1)
	elif cost > 0:
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
	var bp_id: int = state.turn_index * 100 + state.sv_blueprints.size() + 1
	var entry: Dictionary = {
		"id": bp_id,
		"category_id": category_id,
		"cat_name": String(q["cat_name"]),
		"months_total": int(q["months"]),
		"months_left": int(q["months"]),
		"quality_cap_bonus": int(q["quality_cap_bonus"]),
		"init_progress_bonus": int(q["init_progress_bonus"]),
		"hw_cost_discount": float(q["hw_cost_discount"]),
		"ready": false,
		"created_turn": state.turn_index,
	}
	state.sv_blueprints.append(entry)
	return {"ok": true, "msg": "硅谷【%s】蓝图立项（投入 %s，预计 %d 个月回传中关村）。" % [String(q["cat_name"]), ThemeFactory.fmt_compact_money(cost), int(q["months"])], "blueprint": entry}


static func step_monthly_blueprints(state: GameState, data: DataLoader, events: Array) -> void:
	if state == null or not state.sv_opened or state.sv_blueprints.is_empty():
		return
	var eff_data: DataLoader = EstateSim.resolve_data(data)
	var palo_fast: bool = has_sv_district(state, eff_data, "sv_palo_alto")
	for bp_v in state.sv_blueprints:
		var bp: Dictionary = bp_v as Dictionary
		if bool(bp.get("ready", false)):
			continue
		var step_m: int = 1
		if palo_fast and (state.turn_index % 12 == 0):
			step_m = 2
		bp["months_left"] = maxi(0, int(bp.get("months_left", 1)) - step_m)
		if int(bp["months_left"]) <= 0:
			bp["ready"] = true
			state.sv_blueprints_done += 1
			events.append({
				"type": "sv_blueprint_ready",
				"room": "lab",
				"title": "硅谷蓝图完成 · 待回传中关村",
				"text": "湾区【%s】技术蓝图已验收封包，可在中关村研发立项时回传接力（品质上限 +%d、起步进度 +15%%）。" % [String(bp.get("cat_name", "技术")), int(bp.get("quality_cap_bonus", 3))],
			})


static func consume_ready_blueprint_for_category(state: GameState, category_id: int) -> Dictionary:
	# 中关村立项该品类时自动吸收 1 份已完成的同品类硅谷蓝图，返回一次性接力加成字典。
	if state == null or state.sv_blueprints.is_empty():
		return {}
	for i in range(state.sv_blueprints.size()):
		var bp: Dictionary = state.sv_blueprints[i] as Dictionary
		if bool(bp.get("ready", false)) and int(bp.get("category_id", -1)) == category_id:
			state.sv_blueprints.remove_at(i)
			state.sv_relay_launches += 1
			return {
				"quality_cap_bonus": int(bp.get("quality_cap_bonus", 3)),
				"init_progress_bonus": int(bp.get("init_progress_bonus", 15)),
				"hw_cost_discount": float(bp.get("hw_cost_discount", 0.08)),
				"cat_name": String(bp.get("cat_name", "")),
			}
	return {}


static func ready_blueprint_for_category(state: GameState, category_id: int) -> Dictionary:
	if state == null:
		return {}
	for bp_v in state.sv_blueprints:
		var bp: Dictionary = bp_v as Dictionary
		if bool(bp.get("ready", false)) and int(bp.get("category_id", -1)) == category_id:
			return bp
	return {}


static func capsule_summary(state: GameState) -> Dictionary:
	if state == null:
		return {"visible": false}
	var is_def: bool = (state.sv_open_mode == "deferred") and not state.sv_opened
	var can_show: bool = state.sv_opened or is_def or (state.year > 2000 or (state.year == 2000 and state.month >= 6))
	var fx: float = usd_cny_rate(state.year)
	var sv_cnt: int = sv_sites(state).size()
	var ready_bp: int = 0
	var active_bp: int = 0
	for bp_v in state.sv_blueprints:
		if bool((bp_v as Dictionary).get("ready", false)):
			ready_bp += 1
		else:
			active_bp += 1
	var na_net: int = int((state.global_trade_nodes.get("na", {}) as Dictionary).get("last_net", 0))
	return {
		"visible": can_show,
		"sv_opened": state.sv_opened,
		"sv_deferred": is_def,
		"active_city": state.active_city if state.sv_opened else "zgc",
		"fx": fx,
		"sv_site_count": sv_cnt,
		"active_blueprints": active_bp,
		"ready_blueprints": ready_bp,
		"na_last_net": na_net,
		"is_bubble": is_bubble_window(state.year, state.month),
		"bubble_months": bubble_months_left(state.year, state.month),
	}
