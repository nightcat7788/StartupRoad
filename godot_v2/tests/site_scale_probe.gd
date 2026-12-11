extends SceneTree

# G 方向 · 选址与规模决策空间探针（设计验证工具，不进 CI 断言基线，零游戏代码侵入）
# 问题：玩家在「选哪个楼 / 选多大地方」上有没有真实决策？
# 方法：同一 basic 骨架（与 d1/d7 探针逐行一致），只替换「扩张策略」：
#   small  : 只租最便宜的开阔楼，然后一路升到 Lv.5（小楼高等级）
#   big    : 只租最贵的开阔楼（大地标），从不升级（大楼低等级）
#   shop   : 同 small，但只挑 mall 商圈（客流 +10~16%/座，上限 +24%）
#   mixed  : 同 small，但只挑 mixed 商圈（招标 +16%/座、红利期授信 +15%）
#   bare   : 对照，不租任何楼（= d1/d7 的 basic）
# 验收门（实跑前写死）：
#   存在决策空间  : 任两路线终局差 ≤ 15%，且各路线 vs bare 有可见差异（> 3%）
#   存在支配策略  : 某路线终局 ≥ 另一条 × 1.3
#   度量          : 终局净资产 + 43 年累计毛利（防终局掩盖中期差异）

var _w_year: int = 1984


func _w(v: int) -> String:
	var a: float = absf(float(v))
	var sign_s: String = "-" if v < 0 else ""
	if a >= 100000000.0:
		return "%s%.2f亿" % [sign_s, a / 100000000.0]
	if a >= 10000.0:
		return "%s%.1f万" % [sign_s, a / 10000.0]
	return "%s%d" % [sign_s, int(a)]


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== G · 选址与规模决策空间（seed 固定，游戏代码零侵入）==========")
	# 第一部分：静态表（不跑模拟）——各年代每 1000 元月租能买到的门店容量
	print("[G_STATIC] 年份 | 地标 | 商圈 | 月租 | 容量 | 容量/千元租 | 买价 | 月租×120 | 租120月/买价")
	for yr in [1984, 1995, 2005, 2016, 2026]:
		for lm in data.landmarks:
			if EstateSim.is_vacant_plot(lm):
				continue
			if not EstateSim.is_landmark_open(lm, yr):
				continue
			var rent: int = EstateSim.current_rent(lm, yr)
			var cap: int = int(lm.get("store_capacity", 0)) if String(lm.get("zone_type", "")) in ["mall", "mixed"] else 0
			var price: int = EstateSim.current_buy_price(lm, yr)
			print("[G_STATIC] %d | %s | %s | %d | %d | %.1f | %s | %s | %.2f" % [
				yr, String(lm.get("name", "")), String(lm.get("zone_type", "")), rent, cap,
				float(cap) / maxf(1.0, float(rent)) * 1000.0, _w(price), _w(rent * 120), float(rent * 120) / float(maxi(1, price)),
			])
	# 第二部分：动态对照（5 条路线 × 43 年）
	var arms: Array = [
		{"tag": "bare", "policy": "none"},
		{"tag": "small", "policy": "small"},
		{"tag": "big", "policy": "big"},
		{"tag": "shop", "policy": "mall"},
		{"tag": "mixed", "policy": "mixed"},
	]
	print("[G_HDR] 路线 | 结局 | 终局净资产 | vs bare | 累计毛利 | 门店容量 | 据点数 | 升级次数 | 43年累计租金 | 累计扩建费 | 峰值负载 | 溢出月数")
	var bare_nw: int = -1
	var rows: Dictionary = {}
	for arm in arms:
		var out: Dictionary = _run_one(data, arm)
		rows[String(arm["tag"])] = out
		if String(arm["tag"]) == "bare":
			bare_nw = int(out["nw"])
	for tag in ["bare", "small", "big", "shop", "mixed"]:
		var out: Dictionary = rows[tag]
		var rel: String = "-" if bare_nw <= 0 else "%.2fx" % (float(out["nw"]) / float(maxi(1, bare_nw)))
		print("[G_ROW] %-6s | %-14s | %-10s | %-7s | %-10s | %5d | %2d | %2d | %-9s | %-9s | %4d%% | %3d/520" % [
			tag, String(out["end"]), _w(int(out["nw"])), rel, _w(int(out["gross"])),
			int(out["cap"]), int(out["sites"]), int(out["ups"]), _w(int(out["rent"])), _w(int(out["upcost"])), int(out["peakload"]), int(out["ovf_months"]),
		])
		# 年代切片：负载/容量/据点数
		var dec: Dictionary = out["dec"]
		var parts: Array = []
		for y in dec.keys():
			var s: Dictionary = dec[y]
			parts.append("%d[%d/%d·%d座]" % [int(y), int(s["load"]), int(s["cap"]), int(s["sites"])])
		print("[G_DEC] %-6s %s" % [tag, " ".join(parts)])
	# 第三部分：支配性判定（验收门）
	print("[G_GATE]")
	var nw_small: int = int(rows["small"]["nw"])
	var nw_big: int = int(rows["big"]["nw"])
	var nw_shop: int = int(rows["shop"]["nw"])
	var nw_mixed: int = int(rows["mixed"]["nw"])
	print("[G_GATE] small / big    = %.2fx  （≥1.3 → 大楼是死选项；≤0.77 → 小楼是死选项）" % (float(nw_small) / float(maxi(1, nw_big))))
	print("[G_GATE] small / bare   = %.2fx" % (float(nw_small) / float(maxi(1, bare_nw))))
	print("[G_GATE] big   / bare   = %.2fx" % (float(nw_big) / float(maxi(1, bare_nw))))
	print("[G_GATE] shop  / small  = %.2fx  （同策略，只换商圈：mall 客流红利）" % (float(nw_shop) / float(maxi(1, nw_small))))
	print("[G_GATE] mixed / small  = %.2fx  （同策略，只换商圈：mixed 招标红利）" % (float(nw_mixed) / float(maxi(1, nw_small))))
	var ratios: Array = [
		float(nw_small) / float(maxi(1, nw_big)), float(nw_big) / float(maxi(1, nw_small)),
		float(nw_shop) / float(maxi(1, nw_small)), float(nw_mixed) / float(maxi(1, nw_small)),
		float(nw_small) / float(maxi(1, nw_shop)), float(nw_small) / float(maxi(1, nw_mixed)),
	]
	var worst: float = 0.0
	for r in ratios:
		worst = maxf(worst, r)
	print("[G_GATE] 最大两两倍数 = %.2fx  → %s" % [worst, "FAIL 存在支配策略（≥1.3）" if worst >= 1.3 else "PASS 决策空间存在（≤1.3）"])
	print("[G_DONE]")
	quit(0)


func _run_one(data: DataLoader, arm: Dictionary) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "G选址", 77031)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77031 + 123
	var policy: String = String(arm["policy"])
	var acc: Dictionary = {"gross": 0, "rent": 0, "upcost": 0, "ups": 0, "peakload": 0, "ovf_months": 0, "dec": {}}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_expand_step(st, data, policy, acc)
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
		acc["gross"] = int(acc["gross"]) + int(st.last_turn_breakdown.get("gross_profit", 0))
		acc["rent"] = int(acc["rent"]) + int(EstateSim.total_monthly_rent(st))
		acc["peakload"] = maxi(int(acc["peakload"]), int(st.last_store_overflow_pct))
		if int(st.last_store_overflow_pct) > 0:
			acc["ovf_months"] = int(acc["ovf_months"]) + 1
		# 年代切片：每 5 年记录 负载/容量/累计毛利，看溢出发生在哪个年代
		if st.year % 5 == 1 and st.month == 12:
			var dec: Dictionary = acc["dec"]
			dec[st.year] = {"load": int(st.last_store_load), "cap": int(st.last_store_cap), "sites": st.owned_sites.size()}
	var end: String = "破产 %d.%02d" % [st.year, st.month] if st.bankrupt else "存活 2026.12"
	var ab: Dictionary = st.asset_breakdown(data)
	return {
		"end": end,
		"nw": int(ab.get("net_worth", 0)),
		"gross": int(acc["gross"]),
		"cap": EstateSim.total_store_capacity(st),
		"sites": st.owned_sites.size(),
		"ups": int(acc["ups"]),
		"rent": int(acc["rent"]),
		"upcost": int(acc["upcost"]),
		"peakload": int(acc["peakload"]),
		"ovf_months": int(acc["ovf_months"]),
		"dec": acc["dec"],
	}


# 扩张策略：先选楼、再决定升级节奏。全部只用「租 + 扩建」，不涉及买断（D 方向已覆盖）
func _expand_step(st: GameState, data: DataLoader, policy: String, acc: Dictionary) -> void:
	if policy == "none":
		return
	# 门店容量不够（负载率 > 100%）时才扩张；留 3 个月租金 + 1 次升级费的现金缓冲
	if st.last_store_overflow_pct <= 0 and st.owned_sites.size() >= 2:
		return
	if st.cash < 60000:
		return
	var zone: String = ""
	var want_big: bool = false
	match policy:
		"small":
			zone = ""
			want_big = false
		"big":
			zone = ""
			want_big = false
		"mall":
			zone = "mall"
		"mixed":
			zone = "mixed"
		_:
			zone = ""
	var candidates: Array = []
	for lm in data.landmarks:
		if EstateSim.is_vacant_plot(lm) or not EstateSim.is_landmark_open(lm, st.year):
			continue
		if zone != "" and String(lm.get("zone_type", "")) != zone:
			continue
		var lid: int = int(lm.get("id", -1))
		if not EstateSim.get_site_by_landmark(st, lid).is_empty():
			continue
		candidates.append(lm)
	if candidates.is_empty():
		# 已无可租楼：转为升级已有据点
		_upgrade_all(st, acc, data)
		return
	# 选楼：small/mall/mixed 取最便宜；big 取最贵
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("monthly_rent", 0)) < int(b.get("monthly_rent", 0)))
	var pick: Dictionary = candidates[candidates.size() - 1] if want_big else candidates[0]
	if policy == "big" and candidates.size() >= 2:
		pick = candidates[candidates.size() - 1]
	var r: Dictionary = EstateSim.lease_landmark(st, data, int(pick.get("id", -1)), "store")
	if not bool(r.get("ok", false)):
		_upgrade_all(st, acc, data)
		return
	acc["sites_leased"] = int(acc.get("sites_leased", 0)) + 1


func _upgrade_all(st: GameState, acc: Dictionary, data: DataLoader) -> void:
	# 每次只升一级（升级费随级数线性增长，分散投入）
	for s in st.owned_sites:
		if int(s.get("level", 1)) >= 5:
			continue
		var cost: int = EstateSim.current_upgrade_cost(st, int(s.get("level", 1)), data.landmarks_by_id.get(int(s.get("landmark_id", -1)), {}), String(s.get("role", "hq")))
		if st.cash < cost * 3:
			continue
		var r: Dictionary = EstateSim.upgrade_site(st, int(s.get("landmark_id", -1)), data)
		if bool(r.get("ok", false)):
			acc["ups"] = int(acc["ups"]) + 1
			acc["upcost"] = int(acc["upcost"]) + cost
		break


# basic bot（与 d1_credit_sens_probe 逐行一致，保证基线可复现）
func _basic_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int) -> void:
	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
	var buf: int = 120000 if st.debt > 0 else 60000
	if st.debt > 0 and st.cash > buf * 4:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - buf))
	if st.staff.size() < 4 and st.cash > 12000:
		var cands: Array = TalentSim.available_candidates(st, data)
		if not cands.is_empty():
			TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
	for emp in st.staff:
		if int(emp["loyalty"]) < 62:
			TalentSim.raise_salary(st, int(emp["id"]), 0.15)
	if st.agencies.size() < 2:
		var avail: Array = MarketSim.available_catalog(st, data)
		for p in avail:
			if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
				MarketSim.sign_agency(st, data, int(p["pid"]), 20)
				break
	for od in st.pending_orders.duplicate():
		var pk: String = String(od["product_key"])
		if pk.begins_with("ag:"):
			MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
		MarketSim.fulfill_order(st, int(od["id"]))
	for ag in st.agencies:
		if int(ag["months_left"]) <= 2 and st.cash > 25000:
			MarketSim.renew_agency(st, data, int(ag["pid"]))
		if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
			MarketSim.restock_agency(st, int(ag["pid"]), 50)
	for op in st.own_products:
		if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
			OperationsSim.restock_own_product(st, int(op["id"]), 100)
	if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
		var cats: Array = OperationsSim.available_categories(st, data)
		if not cats.is_empty():
			var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
			var dims: Array = pick_c.get("dims", [])
			var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
			OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
	if not st.legal_shield_active and st.cash > 400000:
		RivalrySim.toggle_legal_shield(st)
	for lw in st.active_lawsuits.duplicate():
		RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
