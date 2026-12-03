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


static func start_project(
	state: GameState,
	data: DataLoader,
	category_id: int,
	custom_name: String = "",
	focus_alloc: Array = [4, 3, 3]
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

	# 计算同一品类的迭代版本号（同时扫描在售、在研及历史最高版本，杜绝并发同名 1.0 或下架丢迭代分）
	var cat_k: String = str(category_id)
	var prev_max_v: int = int(state.category_max_version.get(cat_k, 0))
	var next_ver: int = prev_max_v + 1
	for p in state.own_products:
		if int(p.get("category_id", -1)) == category_id:
			next_ver = maxi(next_ver, int(p.get("version", 1)) + 1)
	for ap in state.active_projects:
		if int(ap.get("category_id", -1)) == category_id:
			next_ver = maxi(next_ver, int(ap.get("version", 1)) + 1)
	state.category_max_version[cat_k] = next_ver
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
		"version": next_ver,
		"focus": [f0, f1, f2],
		"progress": 0.0,
		"total_months": int(cat.get("dev_months", 4)),
		"budget": dev_cost,
	}
	state.next_project_id += 1
	state.active_projects.append(proj)
	ProgressionSim.unlock_feature(state, "research")
	var fac_hint: String = ""
	if String(cat.get("kind", "software")) == "hardware" and ProgressionSim.unlock_feature(state, "factory"):
		fac_hint = " 硬件赛道同步解锁顶部【工厂】！"
	return {"ok": true, "msg": "已立项自研【%s】，投入研发经费 ¥%d，预计 %d 个月完成。%s" % [proj_name, dev_cost, int(proj["total_months"]), fac_hint], "project": proj}


static func settle_monthly_research(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state.active_projects.is_empty():
		return
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var lab_count: int = int(lab_info.get("count", 0))
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var partner_rd: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "lab")) * 0.08)
	var speed_mult: float = 0.72 + (avg_tech / 110.0) + minf(0.45, float(lab_count - 1) * 0.14) + EstateSim.total_rd_bonus(state) + partner_rd
	var share_div: float = 1.0 + float(state.active_projects.size() - 1) * 0.35
	var monthly_gain: float = maxf(0.45, speed_mult / share_div)

	var remaining: Array = []
	for proj in state.active_projects:
		if lab_count <= 0:
			remaining.append(proj)
			continue
		var total_m: float = maxf(2.0, float(proj.get("total_months", 4)))
		var next_p: float = float(proj.get("progress", 0.0)) + (monthly_gain / total_m) * 100.0
		proj["progress"] = minf(100.0, next_p)
		if float(proj["progress"]) >= 100.0:
			var launched: Dictionary = _finalize_product(state, data, proj, avg_tech, lab_count, rng)
			state.own_products.append(launched)
			state.total_own_products_launched += 1
			state.reputation = mini(100, state.reputation + 5)
			events.append({
				"type": "research_completed",
				"room": "lab",
				"title": "自研新品发布！",
				"text": "【%s】正式上市！三维加权评分 %d 分（初始铺货 %d 套，零售价 ¥%d）。" % [
					String(launched["name"]),
					int(launched["weighted_score"]),
					int(launched["stock"]),
					int(launched["sell_price"]),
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
	var dims: Array = cat.get("dims", [])
	var focus: Array = proj.get("focus", [4, 3, 3])
	var ver: int = int(proj.get("version", 1))

	var base_q: float = avg_tech * 0.62 + float(mini(lab_count, 6)) * 3.2 + float(ver - 1) * 5.0 + EstateSim.total_rd_bonus(state) * 28.0
	var dim_scores: Array = []
	var weighted_sum: float = 0.0
	for i in range(3):
		var w_market: int = int(dims[i].get("weight", 3)) if i < dims.size() else 3
		var f_player: int = int(focus[i]) if i < focus.size() else 3
		# 玩家研发投入侧重与原版三维权重契合度越高，该维度爆发分越高！
		var align_bonus: float = 10.0 - absf(float(f_player - w_market)) * 2.4
		var raw_s: float = base_q + align_bonus + rng.randf_range(-4.0, 6.0)
		var sc: int = clampi(int(round(raw_s)), 32, 99)
		dim_scores.append(sc)
		weighted_sum += float(sc * w_market)

	var weighted_score: int = clampi(int(round(weighted_sum / 10.0)), 35, 99)
	var base_unit_price: int = int(cat.get("base_unit_price", 800))
	var cost_ratio: float = float(cat.get("unit_cost_ratio", 0.22))
	var sell_price: int = maxi(280, int(round(float(base_unit_price) * (0.85 + float(weighted_score) / 115.0) / 10.0)) * 10)
	var unit_cost: int = maxi(80, int(round(float(sell_price) * cost_ratio)))
	var init_stock: int = 120 if String(cat.get("kind", "software")) == "software" else 60

	var dim_names: Array = []
	for i in range(3):
		dim_names.append(String(dims[i].get("name", "指标%d" % (i + 1))) if i < dims.size() else "指标%d" % (i + 1))

	var prod: Dictionary = {
		"id": state.next_product_id,
		"name": String(proj.get("name", "自研新品")),
		"category_id": cat_id,
		"category_name": String(cat.get("name", "")),
		"kind": String(cat.get("kind", "software")),
		"version": ver,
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
			# 合理化软硬件生产成本：软件压盘按 1.0x；硬件无自有工厂走外协需加价 +20%，有自有工厂直降 -15%~-28%！
			var mult: float = (EstateSim.hardware_cost_multiplier(state) if fcap > 0 else 1.20) if is_hw else 1.0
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
			var nm: String = String(state.own_products[i].get("name", "自研产品"))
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
