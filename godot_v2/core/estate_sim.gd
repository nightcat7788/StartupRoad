class_name EstateSim
extends RefCounted

const ROLE_LABELS: Dictionary = {
	"hq": "公司总部",
	"store": "专卖卖场",
	"lab": "研发中心",
	"factory": "生产工厂",
	"land": "储备空地",
}


static func sites_by_role(state: GameState, role: String) -> Array:
	var out: Array = []
	for s in state.owned_sites:
		if String(s.get("role", "")) == role:
			out.append(s)
	return out


static func max_rd_projects(state: GameState) -> int:
	# 起步总部自带 1 间初创研发室；在中关村地图建【研发中心】扩充并行立项槽位（最高 4 项）
	var slots: int = 1
	for s in state.owned_sites:
		if String(s.get("role", "")) == "lab":
			slots += 1
			if String(s.get("mode", "")) == "owned" or int(s.get("level", 1)) >= 3:
				slots += 1
	return clampi(slots, 1, 4)


static func max_agency_slots(state: GameState) -> int:
	# 起步总部展柜支持 4 款代理；在中关村地图开【专卖卖场】扩充货架柜位（最高 10 款）
	var slots: int = 4
	for s in state.owned_sites:
		if String(s.get("role", "")) == "store":
			slots += 2
	return clampi(slots, 4, 10)


const ZONE_LABELS: Dictionary = {
	"factory": "工业制造基地",
	"mall": "商业卖场用地",
	"rd_office": "科研办公写字楼",
	"mixed": "综合商办写字楼",
}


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
	# 1984(1.0x) -> 1994(1.95x) -> 2004(2.90x) -> 2024(4.80x)，真实还原中关村 40 年核心地产升值
	return 1.0 + clampf(float(maxi(0, year - 1984)) / 10.5, 0.0, 3.8)


static func current_buy_price(lm: Dictionary, year: int) -> int:
	var base_p: int = int(lm.get("buy_price", 200000))
	return int(round(float(base_p) * era_property_multiplier(year) / 1000.0)) * 1000


static func current_rent(lm: Dictionary, year: int) -> int:
	var base_r: int = int(lm.get("monthly_rent", 2400))
	var mult: float = 1.0 + clampf(float(maxi(0, year - 1984)) / 26.0, 0.0, 1.6)
	return int(round(float(base_r) * mult / 100.0)) * 100


static func is_vacant_plot(lm: Dictionary) -> bool:
	return bool(lm.get("is_vacant_plot", false))


static func current_build_cost(lm: Dictionary, year: int) -> int:
	var base_bc: int = int(lm.get("build_cost", 80000))
	var mult: float = 1.0 + clampf(float(maxi(0, year - 1984)) / 28.0, 0.0, 1.4)
	return int(round(float(base_bc) * mult / 1000.0)) * 1000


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
	if state.rival_sites.has(lid_k_l):
		var occ_nm: String = String((state.rival_sites[lid_k_l] as Dictionary).get("rival_name", "友商"))
		return {"ok": false, "msg": "该楼目前由【%s】整租使用中，无法租赁；如需进驻请直接买断产权清空对方！" % occ_nm}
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
	var base_fcap: int = int(lm.get("factory_capacity", 0))
	var site: Dictionary = {
		"landmark_id": landmark_id,
		"name": String(lm.get("name", "中关村写字楼")),
		"col": int(lm.get("col", 10)),
		"row": int(lm.get("row", 10)),
		"mode": "rent",
		"role": role,
		"level": 1,
		"monthly_rent": monthly_rent,
		"deposit": deposit,
		"staff_capacity": int(lm.get("staff_capacity", 16)),
		"store_capacity": int(lm.get("store_capacity", 90)) if role == "store" else (65 if role == "hq" else 0),
		"rd_speed_bonus": (0.20 if String(lm.get("zone_type", "")) == "rd_office" else 0.16) if role == "lab" else 0.0,
		"factory_capacity": maxi(420, base_fcap) if role == "factory" else 0,
	}
	state.owned_sites.append(site)
	if role == "factory":
		ProgressionSim.unlock_feature(state, "factory")
	elif role == "lab":
		ProgressionSim.unlock_feature(state, "research")
	state.reputation = mini(100, state.reputation + 2)
	refresh_office_tier(state)
	return {"ok": true, "msg": "成功租入 %s（%s），支付可退押金 ¥%d（月租 ¥%d 将于月末结算）。" % [site["name"], ROLE_LABELS.get(role, role), deposit, monthly_rent], "site": site}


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
	var buy_price: int = current_buy_price(lm, state.year)
	if state.cash < buy_price:
		return {"ok": false, "msg": "现金不足，按 %d 年中关村市价购置该大楼需要 ¥%d。" % [state.year, buy_price]}
	var existing: Dictionary = get_site_by_landmark(state, landmark_id)
	if not existing.is_empty() and String(existing.get("mode", "")) == "owned":
		return {"ok": false, "msg": "您已拥有该大楼产权。"}
	state.cash -= buy_price
	var evicted_msg: String = ""
	var lid_key: String = str(landmark_id)
	if state.rival_sites.has(lid_key):
		var ev_rv: Dictionary = state.rival_sites[lid_key]
		state.rival_sites.erase(lid_key)
		RivalrySim.adjust_rival_relation(state, int(ev_rv.get("rival_id", -1)), -25)
		state.reputation = mini(100, state.reputation + 3)
		evicted_msg = "，同步清空原入驻友商【%s】（双方关系 -25）并额外获得声望 +3" % String(ev_rv.get("rival_name", "友商"))
	if not existing.is_empty():
		var was_lv: int = int(existing.get("level", 1))
		existing["mode"] = "owned"
		existing["monthly_rent"] = 0
		if was_lv < 2:
			existing["level"] = 2
			existing["staff_capacity"] = int(existing.get("staff_capacity", 16)) + 8
			var ex_r: String = String(existing.get("role", "hq"))
			if ex_r == "store" or ex_r == "hq":
				existing["store_capacity"] = int(existing.get("store_capacity", 60)) + 30
			elif ex_r == "lab":
				existing["rd_speed_bonus"] = float(existing.get("rd_speed_bonus", 0.16)) + 0.08
			elif ex_r == "factory":
				existing["factory_capacity"] = int(round(float(int(existing.get("factory_capacity", 420))) * 1.25))
		state.reputation = mini(100, state.reputation + 8)
		refresh_office_tier(state)
		return {"ok": true, "msg": "成功买断 %s 产权，今后免缴月租并升级至 Lv.%d，声望 +8%s！" % [String(existing["name"]), int(existing["level"]), evicted_msg], "site": existing}
	var base_fc: int = int(lm.get("factory_capacity", 0))
	var site: Dictionary = {
		"landmark_id": landmark_id,
		"name": String(lm.get("name", "中关村大楼")),
		"col": int(lm.get("col", 10)),
		"row": int(lm.get("row", 10)),
		"mode": "owned",
		"role": eff_role,
		"level": 2,
		"monthly_rent": 0,
		"staff_capacity": int(lm.get("staff_capacity", 24)) + 8,
		"store_capacity": int(lm.get("store_capacity", 120)) if eff_role == "store" else (95 if eff_role == "hq" else 0),
		"rd_speed_bonus": 0.25 if eff_role == "lab" else 0.08,
		"factory_capacity": maxi(560, int(round(float(base_fc) * 1.25))) if eff_role == "factory" else 0,
	}
	state.owned_sites.append(site)
	if eff_role == "factory":
		ProgressionSim.unlock_feature(state, "factory")
	elif eff_role == "lab":
		ProgressionSim.unlock_feature(state, "research")
	state.reputation = mini(100, state.reputation + 8)
	refresh_office_tier(state)
	return {"ok": true, "msg": "成功购置 %s，声望 +8%s！" % [String(site["name"]), evicted_msg], "site": site}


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
	var land_price: int = current_buy_price(lm, state.year)
	if state.cash < land_price:
		return {"ok": false, "msg": "现金不足，%d 年拍下【%s】需 ¥%d。" % [state.year, String(lm.get("name", "")), land_price]}
	state.cash -= land_price
	var site: Dictionary = {
		"landmark_id": landmark_id,
		"name": String(lm.get("name", "中关村储备地")),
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
	}
	state.owned_sites.append(site)
	state.reputation = mini(100, state.reputation + 4)
	refresh_office_tier(state)
	return {"ok": true, "msg": "成功拍下【%s】土地产权（%s，免月租且逐年升值），声望 +4！随时可开工建楼。" % [site["name"], ThemeFactory.fmt_compact_money(land_price)], "site": site}


static func develop_vacant_land(state: GameState, data: DataLoader, landmark_id: int, role: String = "hq") -> Dictionary:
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
		return {"ok": false, "msg": "该地块已完成自建大楼，可直接升级扩建。"}

	var build_cost: int = current_build_cost(lm, state.year)
	var land_price: int = 0 if not existing.is_empty() else current_buy_price(lm, state.year)
	var total_cost: int = land_price + build_cost
	if state.cash < total_cost:
		return {"ok": false, "msg": "资金不足，需 %s（%s）。" % [ThemeFactory.fmt_compact_money(total_cost), "施工造价" if land_price == 0 else "拍地+建楼"]}
	state.cash -= total_cost

	var base_fc: int = int(lm.get("factory_capacity", 0))
	var built_staff: int = int(lm.get("staff_capacity", 90)) + 10
	var built_store: int = int(lm.get("store_capacity", 220)) if eff_role == "store" else (120 if eff_role == "hq" else 0)
	var built_rd: float = 0.28 if eff_role == "lab" else 0.10
	var built_fac: int = maxi(640, base_fc) if eff_role == "factory" else 0
	var role_title: String = String(ROLE_LABELS.get(eff_role, "大厦"))
	var built_name: String = "%s·%s" % [String(lm.get("name", "自建地标")).replace("储备地", "").replace("空地", "").replace("地王", "未来城"), role_title]

	if not existing.is_empty():
		existing["name"] = built_name
		existing["mode"] = "owned"
		existing["role"] = eff_role
		existing["level"] = 2
		existing["monthly_rent"] = 0
		existing["staff_capacity"] = built_staff
		existing["store_capacity"] = built_store
		existing["rd_speed_bonus"] = built_rd
		existing["factory_capacity"] = built_fac
	else:
		existing = {
			"landmark_id": landmark_id,
			"name": built_name,
			"col": int(lm.get("col", 10)),
			"row": int(lm.get("row", 10)),
			"mode": "owned",
			"role": eff_role,
			"level": 2,
			"monthly_rent": 0,
			"staff_capacity": built_staff,
			"store_capacity": built_store,
			"rd_speed_bonus": built_rd,
			"factory_capacity": built_fac,
			"is_vacant_plot": true,
		}
		state.owned_sites.append(existing)

	if eff_role == "factory":
		ProgressionSim.unlock_feature(state, "factory")
	elif eff_role == "lab":
		ProgressionSim.unlock_feature(state, "research")
	var rep_gain: int = 6 if land_price == 0 else 10
	state.reputation = mini(100, state.reputation + rep_gain)
	refresh_office_tier(state)
	return {"ok": true, "msg": "盛大竣工！已在【%s】建成自有【%s】（花费 %s，永久免租，声望 +%d）！" % [String(lm.get("name", "")), built_name, ThemeFactory.fmt_compact_money(total_cost), rep_gain], "site": existing}


static func current_upgrade_cost(state: GameState, cur_lvl: int) -> int:
	return int(round(float(18000 * maxi(1, cur_lvl)) * era_property_multiplier(state.year) / 1000.0)) * 1000


static func upgrade_site(state: GameState, landmark_id: int) -> Dictionary:
	var site: Dictionary = get_site_by_landmark(state, landmark_id)
	if site.is_empty():
		return {"ok": false, "msg": "尚未入驻该大楼。"}
	if String(site.get("mode", "")) == "land_only":
		return {"ok": false, "msg": "该地块尚未开工建楼，请先选择建筑用途开工建设！"}
	var cur_lvl: int = int(site.get("level", 1))
	if cur_lvl >= 5:
		return {"ok": false, "msg": "该网点已达到最高 5 级规模。"}
	var cost: int = current_upgrade_cost(state, cur_lvl)
	if state.cash < cost:
		return {"ok": false, "msg": "扩建装修费用需 ¥%d，现金不足。" % cost}
	state.cash -= cost
	site["level"] = cur_lvl + 1
	site["staff_capacity"] = int(site.get("staff_capacity", 16)) + 8
	var role: String = String(site.get("role", "hq"))
	if role == "store" or role == "hq":
		site["store_capacity"] = int(site.get("store_capacity", 65)) + (85 if role == "store" else 45)
	if role == "lab":
		site["rd_speed_bonus"] = float(site.get("rd_speed_bonus", 0.16)) + 0.12
	if role == "factory":
		site["factory_capacity"] = int(site.get("factory_capacity", 360)) + 260
	if String(site.get("mode", "rent")) == "rent":
		site["monthly_rent"] = int(round(float(site.get("monthly_rent", 2000)) * 1.25))
	state.reputation = mini(100, state.reputation + 2)
	refresh_office_tier(state)
	return {"ok": true, "msg": "%s 已扩建至 Lv.%d，产能与工位全面提升！" % [String(site["name"]), int(site["level"])]}


static func terminate_lease(state: GameState, landmark_id: int) -> Dictionary:
	if state.owned_sites.size() <= 1:
		return {"ok": false, "msg": "这是公司唯一的总部办公据点，无法退租。"}
	for i in range(state.owned_sites.size()):
		var s: Dictionary = state.owned_sites[i]
		if int(s.get("landmark_id", -1)) != landmark_id:
			continue
		if String(s.get("mode", "rent")) != "rent":
			return {"ok": false, "msg": "该大楼为自有产权，无需退租。"}
		if String(s.get("role", "")) == "hq" and i == 0:
			return {"ok": false, "msg": "公司总部主址不可直接退租。"}
		var cap_after: int = total_staff_capacity(state) - int(s.get("staff_capacity", 0))
		if state.staff.size() > cap_after:
			return {"ok": false, "msg": "退租后剩余工位（%d）不足以容纳现有 %d 名员工，请先扩建其他据点或精简团队。" % [cap_after, state.staff.size()]}
		var refund: int = int(s.get("deposit", int(s.get("monthly_rent", 0))))
		var nm: String = String(s.get("name", "写字楼"))
		state.owned_sites.remove_at(i)
		state.cash += refund
		refresh_office_tier(state)
		return {"ok": true, "msg": "已办结【%s】退租解约，退还押金 ¥%d，月度固定租金压力已减轻。" % [nm, refund]}
	return {"ok": false, "msg": "未找到该在租写字楼。"}


static func total_monthly_rent(state: GameState) -> int:
	var total: int = 0
	for s in state.owned_sites:
		if String(s.get("mode", "rent")) == "rent":
			total += int(s.get("monthly_rent", 0))
	return total


static func total_staff_capacity(state: GameState) -> int:
	var cap: int = 6
	for s in state.owned_sites:
		cap += int(s.get("staff_capacity", 0))
	return cap


static func total_store_capacity(state: GameState) -> int:
	var cap: int = 0
	for s in state.owned_sites:
		cap += int(s.get("store_capacity", 0))
	return maxi(65, cap)


static func total_rd_bonus(state: GameState) -> float:
	var bonus: float = state.rd_bonus
	for s in state.owned_sites:
		bonus += float(s.get("rd_speed_bonus", 0.0))
	return bonus


static func total_factory_capacity(state: GameState) -> int:
	var cap: int = 0
	for s in state.owned_sites:
		cap += int(s.get("factory_capacity", 0))
	return cap


static func hardware_cost_multiplier(state: GameState) -> float:
	var fcap: int = total_factory_capacity(state)
	if fcap <= 0:
		return 1.0
	# 拥有自有生产基地可显著降低硬件生产成本（最高 -28%，还原 DOS 建厂降本增效核心经济循环）
	return clampf(0.85 - float(fcap) / 6000.0, 0.72, 0.85)


static func refresh_office_tier(state: GameState) -> void:
	var has_owned: bool = false
	var built_cnt: int = 0
	for s in state.owned_sites:
		var m_s: String = String(s.get("mode", ""))
		if m_s != "land_only":
			built_cnt += 1
		if m_s == "owned":
			has_owned = true
	if has_owned or built_cnt >= 3 or state.cash >= 1000000:
		state.office_tier = 3
	elif built_cnt >= 2 or state.staff.size() >= 5 or state.cash >= 300000:
		state.office_tier = 2
	else:
		state.office_tier = 1
