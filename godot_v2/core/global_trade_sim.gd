class_name GlobalTradeSim
extends RefCounted

# 《创业之路》v3.7 全球贸易 6 节点全合法引擎（零走私）
# 接管全部海外贸易/数字出海结算，1:1 同步 state.overseas_markets（禁止与 IndustrySim._step_overseas_monthly 双算）

const NODE_ORDER: Array[String] = ["hk_sz", "jp_kr_tw", "sea", "latam_me", "eu", "na"]

const NODES: Dictionary = {
	"hk_sz": {
		"id": "hk_sz", "name": "港深口岸", "short": "港深",
		"import_year": 1984, "export_year": 1994, "brand_year": 1999,
		"req_rep": 10, "base_open_cost": 18000,
		"eta_ocean": 1, "eta_air": 0, "eta_bonded": 1,
		"tariff_base": 0.05, "tariff_wto": 0.04,
		"pi": 1.06, "mu": 0.12,
		"desc": "1984–1993 仅开放进口淘货与批文采购，1994 外汇并轨后开通双向出口。",
	},
	"jp_kr_tw": {
		"id": "jp_kr_tw", "name": "日韩台供应链", "short": "日韩台",
		"import_year": 1984, "export_year": 1994, "brand_year": 2001,
		"req_rep": 28, "base_open_cost": 32000,
		"eta_ocean": 2, "eta_air": 0, "eta_bonded": 1,
		"tariff_base": 0.08, "tariff_wto": 0.05,
		"pi": 1.12, "mu": 0.14,
		"desc": "1984 起经港转口采购器件，1992-08 中韩建交后直采降本，1994 开通出口。",
	},
	"sea": {
		"id": "sea", "name": "东南亚枢纽", "short": "东南亚",
		"import_year": 9999, "export_year": 1994, "brand_year": 2016,
		"req_rep": 42, "base_open_cost": 48000,
		"eta_ocean": 2, "eta_air": 1, "eta_bonded": 1,
		"tariff_base": 0.07, "tariff_wto": 0.04,
		"pi": 1.14, "mu": 0.20,
		"desc": "高性价比走量枢纽；2018 后开通本枢纽可为北美硬件出口减半关税。",
	},
	"latam_me": {
		"id": "latam_me", "name": "中东拉美区", "short": "中东拉美",
		"import_year": 9999, "export_year": 2001, "brand_year": 2004,
		"req_rep": 52, "base_open_cost": 65000,
		"eta_ocean": 3, "eta_air": 1, "eta_bonded": 2,
		"tariff_base": 0.10, "tariff_wto": 0.07,
		"pi": 1.18, "mu": 0.15,
		"desc": "2001 入世后开通贸易出口，2008 金融危机期间抗跌能力突出。",
	},
	"eu": {
		"id": "eu", "name": "欧洲合规区", "short": "欧洲",
		"import_year": 9999, "export_year": 1994, "brand_year": 2008,
		"req_rep": 62, "base_open_cost": 95000,
		"eta_ocean": 3, "eta_air": 1, "eta_bonded": 2,
		"tariff_base": 0.11, "tariff_wto": 0.08,
		"pi": 1.24, "mu": 0.25,
		"desc": "高溢价合规市场；2018-05 欧陆数据保护条例生效后需配置合规或区域定制。",
	},
	"na": {
		"id": "na", "name": "北美核心区", "short": "北美",
		"import_year": 9999, "export_year": 2004, "brand_year": 2012,
		"req_rep": 68, "base_open_cost": 125000,
		"eta_ocean": 3, "eta_air": 1, "eta_bonded": 2,
		"tariff_base": 0.10, "tariff_wto": 0.07,
		"pi": 1.32, "mu": 0.35,
		"desc": "全球最高溢价与最大容量的核心市场；2000-06 开硅谷可提前对接，2018-07 起硬件关税升至 22%。",
	},
}

const LANE_LABELS: Dictionary = {
	"ocean": "海运集装箱",
	"air": "国际空运",
	"bonded": "保税快线",
	"digital": "海外数字发行",
}

const MAX_UNIT_RHO: float = 0.85
const MAX_COMPANY_EXPORT_GP_RATIO: float = 0.85
const WAREHOUSE_BASE_COST: int = 18000
const CUSTOMIZE_BASE_COST: int = 18000
const SELF_EXPORT_LICENSE_BASE_COST: int = 35000


static func usd_cny_rate(year: int) -> float:
	# 史实人民币兑美元参考汇率（仅用于硅谷副标签与报关参考，全账本仍按人民币记账）
	if year < 1994:
		return 5.40
	if year < 2005:
		return 8.28
	if year < 2010:
		return lerpf(8.11, 6.83, clampf(float(year - 2005) / 5.0, 0.0, 1.0))
	if year < 2015:
		return lerpf(6.77, 6.23, clampf(float(year - 2010) / 5.0, 0.0, 1.0))
	if year < 2020:
		return lerpf(6.50, 6.90, clampf(float(year - 2015) / 5.0, 0.0, 1.0))
	return lerpf(6.90, 7.20, clampf(float(year - 2020) / 6.0, 0.0, 1.0))


static func export_fx_mult(year: int, month: int, state: GameState = null) -> float:
	# 史实固定汇率折算系数（1994 并轨 -8%、2005-07 汇改 -4%、2015-08 +3%，下单锁定，不可投机）
	var ym: int = year * 100 + month
	if ym < 199401:
		return 1.00
	if ym < 200507:
		return 0.92
	if state != null and bool(state.story_flags.get("fx_reform_hedge", false)) and ym >= 200507 and ym <= 200606:
		return 0.90
	if ym < 201508:
		return 0.88
	return 0.91


static func init_for_scenario(state: GameState) -> void:
	if state == null:
		return
	var nodes_d: Dictionary = state.global_trade_nodes
	for nid in NODE_ORDER:
		if not nodes_d.has(nid):
			nodes_d[nid] = _default_node_state(nid)
	# 1984 预开港深进口；1995 预开港深/日韩台；2000 预开至东南亚；2010 预开至欧洲
	(nodes_d["hk_sz"] as Dictionary)["import_open"] = true
	if state.start_year >= 1995:
		state.trade_export_license = "proxy"
		for nid_95 in ["hk_sz", "jp_kr_tw"]:
			var nd95: Dictionary = nodes_d[nid_95] as Dictionary
			nd95["import_open"] = true
			nd95["export_open"] = true
			nd95["tier"] = "proxy"
			nd95["pre_unlocked"] = true
	if state.start_year >= 2000:
		state.trade_export_license = "self"
		for nid_00 in ["hk_sz", "jp_kr_tw", "sea"]:
			var nd00: Dictionary = nodes_d[nid_00] as Dictionary
			nd00["export_open"] = true
			nd00["tier"] = "self"
			nd00["pre_unlocked"] = true
	if state.start_year >= 2010:
		state.trade_export_license = "self"
		for nid_10 in ["hk_sz", "jp_kr_tw", "sea", "latam_me", "eu"]:
			var nd10: Dictionary = nodes_d[nid_10] as Dictionary
			nd10["export_open"] = true
			nd10["tier"] = "self"
			nd10["pre_unlocked"] = true
	state.global_trade_nodes = nodes_d
	sync_overseas_markets(state)


static func _default_node_state(node_id: String) -> Dictionary:
	return {
		"id": node_id,
		"import_open": node_id == "hk_sz",
		"export_open": false,
		"tier": "import" if node_id == "hk_sz" else "none",
		"warehouse": false,
		"custom_done": false,
		"custom_gen": 0,
		"contract_ocean": false,
		"mu_penalty_until": 0,
		"eu_cert_disc_until": 0,
		"last_net": 0,
		"last_gross": 0,
		"last_units": 0,
	}


static func ensure_nodes(state: GameState) -> Dictionary:
	if state == null:
		return {}
	for nid in NODE_ORDER:
		if not state.global_trade_nodes.has(nid):
			state.global_trade_nodes[nid] = _default_node_state(nid)
	# 兼容旧档：已在 state.overseas_markets 中的区域自动映射为 export_open
	for rid_v in state.overseas_markets:
		var rid: String = String(rid_v)
		if state.global_trade_nodes.has(rid):
			var nd: Dictionary = state.global_trade_nodes[rid] as Dictionary
			if not bool(nd.get("export_open", false)):
				nd["export_open"] = true
				nd["tier"] = "brand"
	return state.global_trade_nodes


static func sync_overseas_markets(state: GameState) -> void:
	# 单源同步：将玩家主动开通或已达品牌驻地（brand）的节点 1:1 映射进 state.overseas_markets；
	# 多剧本开局预开的纯贸易通道（pre_unlocked = true 且未升 brand）不白送后期生态/SSS 支柱分。
	if state == null:
		return
	var nodes_d: Dictionary = ensure_nodes(state)
	var synced: Array = []
	for nid in NODE_ORDER:
		var nd: Dictionary = nodes_d.get(nid, {}) as Dictionary
		if bool(nd.get("export_open", false)) and (String(nd.get("tier", "")) == "brand" or not bool(nd.get("pre_unlocked", false))):
			synced.append(nid)
	state.overseas_markets = synced


static func export_open_count(state: GameState) -> int:
	if state == null:
		return 0
	var nodes_d: Dictionary = ensure_nodes(state)
	var cnt: int = 0
	for nid in NODE_ORDER:
		if bool((nodes_d.get(nid, {}) as Dictionary).get("export_open", false)):
			cnt += 1
	return cnt


static func effective_export_license(state: GameState) -> String:
	if state == null or state.year < 1994:
		return ""
	var ym: int = state.year * 100 + state.month
	if ym >= 200407:
		return "self"
	if state.trade_export_license == "self":
		return "self"
	return "proxy"


static func apply_self_export_license(state: GameState) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态无效。"}
	if state.year < 1999:
		return {"ok": false, "msg": "自营进出口权申领窗口将于 1999 年开放，当前由外贸公司代理出口（抽佣 8%）。"}
	if effective_export_license(state) == "self":
		return {"ok": false, "msg": "公司已具备自营进出口资格，无需重复办理。"}
	if state.reputation < 40:
		return {"ok": false, "msg": "申领自营进出口权需企业声望达到 40（当前 %d）。" % state.reputation}
	var cost: int = int(round(float(SELF_EXPORT_LICENSE_BASE_COST) * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
	if state.cash < cost:
		return {"ok": false, "msg": "办理自营进出口权需备案及资质费 %s，现金不足。" % ThemeFactory.fmt_compact_money(cost)}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.trade_export_license = "self"
	state.add_reputation(2)
	state.add_chronicle("外贸资质", "获批自营进出口经营权（费用 %s），外贸代理 8%% 抽佣与 1 月回款压期即刻免除。" % ThemeFactory.fmt_compact_money(cost))
	return {"ok": true, "cost": cost, "msg": "已获批自营进出口经营权，后续出口免除外贸代理 8% 抽佣与压期。"}


static func _node_export_unlock_year(state: GameState, node_id: String) -> int:
	var def: Dictionary = NODES.get(node_id, {}) as Dictionary
	var base_y: int = int(def.get("export_year", 1994))
	if node_id == "na" and state != null and state.sv_opened:
		base_y = mini(base_y, 2000)
	var early_y: int = int(state.founder_talent().get("early_overseas_years", 0)) if state != null else 0
	# 海外供应网络天赋可提前 2 年解锁节点，但受 1994 外汇并轨出口总闸约束
	return maxi(1994, base_y - early_y)


static func node_effective_tariff(state: GameState, node_id: String, lane: String = "ocean") -> float:
	if lane == "digital":
		return 0.0
	var def: Dictionary = NODES.get(node_id, {}) as Dictionary
	var ym: int = state.year * 100 + state.month if state != null else 199401
	var t: float = float(def.get("tariff_wto", 0.05)) if ym >= 200111 else float(def.get("tariff_base", 0.08))
	if node_id == "na" and ym >= 201807:
		t = 0.22
		# 2018+ 开通东南亚枢纽可转口北美，硬件关税减半
		if state != null and bool((ensure_nodes(state).get("sea", {}) as Dictionary).get("export_open", false)):
			t *= 0.50
	if state != null and node_id == "na" and String(state.strategic_vc.get("id", "")) == "vc_pacific" and String(state.strategic_vc.get("status", "")) in ["active", "extended"]:
		# 太平洋产业资本年度关税游说对冲：北美关税减免 30%
		t *= 0.70
	if state != null and node_id == "sea" and bool(state.story_flags.get("late_sea_direct", false)):
		t *= 0.85
	if state != null and node_id == "eu" and bool(state.story_flags.get("late_eu_compliance", false)):
		t *= 0.80
	if lane == "bonded":
		t *= 0.50
		if state != null and state.legal_shield_active:
			t *= 0.80
	return t


static func has_unlockable_node(state: GameState) -> bool:
	if state == null:
		return false
	for info in node_overview_list(state):
		var d: Dictionary = info as Dictionary
		if not bool(d.get("export_open", false)) and bool(d.get("can_open_export", false)):
			return true
	return false


static func has_q4_batch_in_transit(state: GameState) -> bool:
	if state == null:
		return false
	for b_v in state.trade_batches:
		var b: Dictionary = b_v as Dictionary
		var eta_m: int = (int(b.get("eta_turn", 0)) % 12) + 1
		if eta_m in [10, 11, 12]:
			return true
	return false


static func node_overview_list(state: GameState) -> Array:
	var out: Array = []
	if state == null:
		return out
	var nodes_d: Dictionary = ensure_nodes(state)
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var ym: int = state.year * 100 + state.month
	for nid in NODE_ORDER:
		var def: Dictionary = NODES[nid] as Dictionary
		var nd: Dictionary = nodes_d[nid] as Dictionary
		var exp_open: bool = bool(nd.get("export_open", false))
		var imp_open: bool = bool(nd.get("import_open", false))
		var unlock_y: int = _node_export_unlock_year(state, nid)
		var req_rep: int = int(def["req_rep"])
		var open_cost: int = int(round(float(int(def["base_open_cost"])) * ops_m / 1000.0)) * 1000
		var can_open: bool = false
		var block_reason: String = ""
		if exp_open:
			block_reason = "已开通出口"
		elif state.year < unlock_y:
			block_reason = "将于 %d 年开放出口" % unlock_y
		elif nid == "latam_me" and ym < 200111 and int(state.founder_talent().get("early_overseas_years", 0)) <= 0:
			block_reason = "需 2001 年 11 月入世后开放"
		elif state.reputation < req_rep:
			block_reason = "声望不足（需 %d，当前 %d）" % [req_rep, state.reputation]
		elif state.cash < open_cost:
			block_reason = "现金不足（需 %s）" % ThemeFactory.fmt_compact_money(open_cost)
		else:
			can_open = true
		var wh_cost: int = int(round(float(WAREHOUSE_BASE_COST) * ops_m * float(TalentSim.team_sv_perks(state).get("overseas_wh_build_mult", 1.0)) / 1000.0)) * 1000
		if bool(state.story_flags.get("overseas_wh_unlocked", false)) and not bool(state.story_flags.get("overseas_wh_first_disc_used", false)):
			wh_cost = maxi(10000, int(round(float(wh_cost) * 0.80 / 1000.0)) * 1000)
		var cust_cost: int = _customize_cost(state, nid)
		out.append({
			"id": nid,
			"name": String(def["name"]),
			"short": String(def["short"]),
			"desc": String(def["desc"]),
			"import_open": imp_open,
			"export_open": exp_open,
			"tier": String(nd.get("tier", "none")),
			"unlock_year": unlock_y,
			"req_rep": req_rep,
			"open_cost": open_cost,
			"can_open_export": can_open,
			"block_reason": block_reason,
			"tariff_ocean": node_effective_tariff(state, nid, "ocean"),
			"tariff_bonded": node_effective_tariff(state, nid, "bonded"),
			"pi": float(def["pi"]),
			"mu": float(def["mu"]),
			"eta_ocean": int(def["eta_ocean"]),
			"eta_air": int(def["eta_air"]),
			"eta_bonded": int(def["eta_bonded"]),
			"warehouse": bool(nd.get("warehouse", false)),
			"warehouse_unlocked": ym >= 201503 and exp_open,
			"warehouse_cost": wh_cost,
			"custom_done": bool(nd.get("custom_done", false)),
			"custom_cost": cust_cost,
			"contract_ocean": bool(nd.get("contract_ocean", false)),
			"last_net": int(nd.get("last_net", 0)),
			"last_gross": int(nd.get("last_gross", 0)),
			"last_units": int(nd.get("last_units", 0)),
		})
	return out


static func open_export_node(state: GameState, node_id: String) -> Dictionary:
	if state == null or not NODES.has(node_id):
		return {"ok": false, "msg": "未知的海外节点。"}
	var target: Dictionary = {}
	for row in node_overview_list(state):
		if String((row as Dictionary).get("id", "")) == node_id:
			target = row as Dictionary
			break
	if not bool(target.get("can_open_export", false)):
		return {"ok": false, "msg": String(target.get("block_reason", "暂不满足开通条件。"))}
	var cost: int = int(target["open_cost"])
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	var nodes_d: Dictionary = ensure_nodes(state)
	var nd: Dictionary = nodes_d[node_id] as Dictionary
	nd["export_open"] = true
	nd["pre_unlocked"] = false
	var lic: String = effective_export_license(state)
	nd["tier"] = "self" if lic == "self" else "proxy"
	sync_overseas_markets(state)
	state.add_reputation(2)
	var nm: String = String(target["name"])
	state.add_chronicle("全球商网", "斥资 %s 开通【%s】出口通道。" % [ThemeFactory.fmt_compact_money(cost), nm])
	return {"ok": true, "node_id": node_id, "cost": cost, "msg": "已开通【%s】出口通道（支出 %s）。" % [nm, ThemeFactory.fmt_compact_money(cost)]}


static func build_overseas_warehouse(state: GameState, node_id: String) -> Dictionary:
	if state == null or not NODES.has(node_id):
		return {"ok": false, "msg": "未知节点。"}
	var ym: int = state.year * 100 + state.month
	if ym < 201503:
		return {"ok": false, "msg": "跨境综试区海外仓升级将于 2015 年 3 月解锁。"}
	var nodes_d: Dictionary = ensure_nodes(state)
	var nd: Dictionary = nodes_d[node_id] as Dictionary
	if not bool(nd.get("export_open", false)):
		return {"ok": false, "msg": "请先开通该节点的出口通道。"}
	if bool(nd.get("warehouse", false)):
		return {"ok": false, "msg": "该节点已建成海外仓。"}
	var cost: int = int(round(float(WAREHOUSE_BASE_COST) * EstateSim.era_ops_mult(state.year) * float(TalentSim.team_sv_perks(state).get("overseas_wh_build_mult", 1.0)) / 1000.0)) * 1000
	var used_wh_disc: bool = false
	if bool(state.story_flags.get("overseas_wh_unlocked", false)) and not bool(state.story_flags.get("overseas_wh_first_disc_used", false)):
		cost = maxi(10000, int(round(float(cost) * 0.80 / 1000.0)) * 1000)
		used_wh_disc = true
	if state.cash < cost:
		return {"ok": false, "msg": "建仓需 %s，现金不足。" % ThemeFactory.fmt_compact_money(cost)}
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	if used_wh_disc:
		state.story_flags["overseas_wh_first_disc_used"] = true
	nd["warehouse"] = true
	nd["tier"] = "brand"
	sync_overseas_markets(state)
	state.add_reputation(2)
	var nm: String = String((NODES[node_id] as Dictionary)["name"])
	state.add_chronicle("海外建仓", "在【%s】建成跨境海外仓（%s），前置备货零延误。" % [nm, ThemeFactory.fmt_compact_money(cost)])
	return {"ok": true, "cost": cost, "msg": "【%s】海外仓已建成，单批上限升至 3.0 倍且享保税报关费减免。" % nm}


static func _customize_cost(state: GameState, node_id: String) -> int:
	var base: float = float(CUSTOMIZE_BASE_COST) * EstateSim.era_ops_mult(state.year)
	var nd: Dictionary = ensure_nodes(state).get(node_id, {}) as Dictionary
	if int(nd.get("custom_gen", 0)) > 0:
		base *= 0.50
	if state.sv_opened and _has_us_talent(state):
		base *= 0.50
	if node_id == "na" and TalentSim.has_sv_talent_perk(state, "na_custom_half"):
		base *= 0.50
	if node_id == "eu" and bool(state.story_flags.get("bubble_auc_114_lab", false)):
		base *= 0.75
	return maxi(4000, int(round(base / 1000.0)) * 1000)


static func reset_custom_on_new_gen(state: GameState) -> void:
	if state == null:
		return
	var nodes_d: Dictionary = ensure_nodes(state)
	for nid in NODE_ORDER:
		var nd: Dictionary = nodes_d.get(nid, {}) as Dictionary
		if bool(nd.get("custom_done", false)):
			nd["custom_done"] = false


static func _has_us_talent(state: GameState) -> bool:
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		if String(md.get("region", "")) == "sv" or String(md.get("city", "zgc")) == "sv" or String(md.get("origin", "")) == "sv":
			return true
	return false


static func customize_node(state: GameState, node_id: String) -> Dictionary:
	if state == null or not NODES.has(node_id):
		return {"ok": false, "msg": "未知节点。"}
	var nodes_d: Dictionary = ensure_nodes(state)
	var nd: Dictionary = nodes_d[node_id] as Dictionary
	if not bool(nd.get("export_open", false)):
		return {"ok": false, "msg": "请先开通该节点出口通道。"}
	if bool(nd.get("custom_done", false)):
		return {"ok": false, "msg": "该节点已完成本代区域正向定制。"}
	var cost: int = _customize_cost(state, node_id)
	if state.cash < cost:
		return {"ok": false, "msg": "区域正向定制需 %s，现金不足。" % ThemeFactory.fmt_compact_money(cost)}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	nd["custom_done"] = true
	nd["custom_gen"] = int(nd.get("custom_gen", 0)) + 1
	var nm: String = String((NODES[node_id] as Dictionary)["name"])
	return {"ok": true, "cost": cost, "msg": "已完成【%s】区域正向定制（支出 %s）。" % [nm, ThemeFactory.fmt_compact_money(cost)]}


static func toggle_ocean_contract(state: GameState, node_id: String) -> Dictionary:
	if state == null or not NODES.has(node_id):
		return {"ok": false, "msg": "未知节点。"}
	var nd: Dictionary = ensure_nodes(state)[node_id] as Dictionary
	var next_v: bool = not bool(nd.get("contract_ocean", false))
	nd["contract_ocean"] = next_v
	return {"ok": true, "contract_ocean": next_v, "msg": "已开启海运长约锁定旺季舱位。" if next_v else "已取消海运长约，恢复随行就市订舱。"}


static func set_autopilot_tier(state: GameState, tier: int) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态无效。"}
	var t: int = clampi(tier, 0, 2)
	if t == 2:
		var has_coo: bool = int(state.executives.get("coo", -1)) >= 0
		if not has_coo and state.auto_ops_mode < 3:
			return {"ok": false, "msg": "开启【全球全托管（95% 效率）】需先任命 COO 或开启公司全托管。"}
	state.trade_autopilot_tier = t
	var labels: Array[String] = ["全手动调度（100% 效率）", "常规补船托管（85% 效率，保留 3 月安全垫）", "全球全托管（95% 效率，自动淘货与稳妥处理突发）"]
	return {"ok": true, "tier": t, "msg": "全球贸易调度已切换为：%s。" % labels[t]}


# ---------- 1984-1993 反向进口淘货（含声望批文额度与调剂汇率） ----------

static func import_sourcing_info(state: GameState, node_id: String) -> Dictionary:
	if state == null or not (node_id in ["hk_sz", "jp_kr_tw"]):
		return {"ok": false, "msg": "该节点不提供进口淘货。"}
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var ym: int = state.year * 100 + state.month
	var buff: Dictionary = state.trade_sourcing_buffs.get(node_id, {}) as Dictionary
	var already_this_month: bool = int(buff.get("last_buy_turn", -99)) == state.turn_index
	var active_left: int = maxi(0, int(buff.get("until_turn", 0)) - state.turn_index)
	var has_factory: bool = EstateSim.total_factory_capacity(state) > 0
	var disc: float = 0.06
	if state.year >= 1986:
		disc = (0.15 if node_id == "jp_kr_tw" else 0.12) if has_factory else (0.08 if node_id == "jp_kr_tw" else 0.06)
		if node_id == "jp_kr_tw" and ym >= 199208:
			disc = 0.18 if has_factory else 0.09
	var base_fee: float = (12000.0 if node_id == "hk_sz" else 16000.0) * ops_m
	if node_id == "hk_sz" and bool(state.story_flags.get("hk_office_active", false)):
		base_fee *= 0.88
	if node_id == "jp_kr_tw" and state.trade_jpkr_alt_until > state.turn_index:
		base_fee *= 0.90
	# 1984-1992-07 日韩台经港转口 +8%
	if node_id == "jp_kr_tw" and ym < 199208:
		base_fee *= 1.08
	# 1984-1993 声望批文额度判定（声望 >= 25 享官价，否则走外汇调剂中心 +22%）
	var quota_mode: String = "并轨后市场价"
	if state.year <= 1993:
		if state.reputation >= (22 if node_id == "hk_sz" else 35):
			quota_mode = "外汇批文官价"
		else:
			quota_mode = "外汇调剂价（+22%）"
			base_fee *= 1.22
	var cost: int = maxi(3000, int(round(base_fee / 500.0)) * 500)
	var can_buy: bool = (not already_this_month) and state.cash >= cost
	var reason: String = "本月该口岸已完成采购" if already_this_month else ("现金不足（需 %s）" % ThemeFactory.fmt_compact_money(cost) if state.cash < cost else "")
	return {
		"ok": true,
		"node_id": node_id,
		"name": String((NODES[node_id] as Dictionary)["name"]),
		"cost": cost,
		"disc_pct": int(round(disc * 100.0)),
		"disc": disc,
		"quota_mode": quota_mode,
		"active_months_left": active_left,
		"can_buy": can_buy,
		"block_reason": reason,
	}


static func execute_import_sourcing(state: GameState, node_id: String) -> Dictionary:
	var info: Dictionary = import_sourcing_info(state, node_id)
	if not bool(info.get("ok", false)) or not bool(info.get("can_buy", false)):
		return {"ok": false, "msg": String(info.get("block_reason", info.get("msg", "当前无法采购。")))}
	var cost: int = int(info["cost"])
	var disc: float = float(info["disc"])
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.trade_sourcing_buffs[node_id] = {
		"until_turn": state.turn_index + 3,
		"disc": disc,
		"last_buy_turn": state.turn_index,
	}
	var nm: String = String(info["name"])
	return {
		"ok": true,
		"cost": cost,
		"disc": disc,
		"msg": "已完成【%s】器件采购（%s · %s），未来 3 个月硬件生产/代理成本降 %d%%（严守工厂降本底线）。" % [
			nm, ThemeFactory.fmt_compact_money(cost), String(info["quota_mode"]), int(info["disc_pct"])
		],
	}


static func active_sourcing_discount(state: GameState, is_own_factory: bool = true) -> float:
	if state == null or state.trade_sourcing_buffs.is_empty():
		return 0.0
	var best: float = 0.0
	for nid in state.trade_sourcing_buffs.keys():
		var b: Dictionary = state.trade_sourcing_buffs[nid] as Dictionary
		if int(b.get("until_turn", 0)) > state.turn_index:
			var d: float = float(b.get("disc", 0.0))
			if not is_own_factory:
				d *= 0.5
			best = maxf(best, d)
	return best


# ---------- 单源路线报价 API（UI 与托管严格共用，禁止 UI 自算） ----------

static func _domestic_3m_avg_units(prod: Dictionary) -> float:
	var last_m: int = int(prod.get("last_month_sold", 0))
	var total_s: int = int(prod.get("total_sold", 0))
	var age: int = maxi(1, int(prod.get("age_months", 1)))
	var avg_all: float = float(total_s) / float(age)
	return maxf(10.0, maxf(float(last_m), avg_all))


static func _overseas_rival_pressure_mult(state: GameState, node_id: String) -> float:
	var eff_data: DataLoader = EstateSim.resolve_data(null)
	if eff_data == null or eff_data.overseas_companies.is_empty():
		return 1.0
	var active_cnt: int = 0
	for co_v in eff_data.overseas_companies:
		var co: Dictionary = co_v as Dictionary
		if String(co.get("node", co.get("region", ""))) != node_id:
			continue
		var fy: int = int(co.get("found_year", co.get("founded_year", 1984)))
		var ey: int = int(co.get("exit_year", 0))
		if ey <= 0:
			var ex_note: String = String(co.get("exit_note", "")).strip_edges()
			if ex_note.length() >= 4 and ex_note.substr(0, 4).is_valid_int():
				ey = int(ex_note.substr(0, 4))
		if state.year >= fy and (ey <= 0 or state.year <= ey):
			active_cnt += 1
	return clampf(1.0 - float(mini(active_cnt, 5)) * 0.015, 0.90, 1.0)


static func _node_saturation_cap(state: GameState, node_id: String, prod: Dictionary) -> float:
	var def: Dictionary = NODES.get(node_id, {}) as Dictionary
	var nd: Dictionary = ensure_nodes(state).get(node_id, {}) as Dictionary
	var mu: float = float(def.get("mu", 0.15))
	var tier_m: float = 1.0 if String(nd.get("tier", "proxy")) == "brand" else 0.50
	if int(nd.get("mu_penalty_until", 0)) > state.turn_index:
		mu *= 0.90
	if bool(nd.get("custom_done", false)):
		match node_id:
			"sea":
				mu *= 1.22
			"hk_sz":
				mu *= 1.14
			"jp_kr_tw":
				mu *= 1.08
			"na":
				mu *= 1.08
			"latam_me":
				mu *= 1.18
	if node_id == "na" and SiliconValleySim.has_sv_district(state, null, "sv_bay_port"):
		mu *= 1.12
	if node_id == "na" and state.rd_tech_platforms.has("sv_ai_kernel") and int(prod.get("category_id", -1)) == 20:
		mu *= 1.15
	if bool(prod.get("sv_joint_signed", false)) and (node_id in ["na", "eu"]):
		mu *= 1.10
	if node_id == "na" and int(state.story_flags.get("bubble_na_net_until", 0)) > state.turn_index and int(prod.get("age_months", 99)) <= 3 and String(prod.get("kind", "software")) == "software":
		mu *= 1.18
	mu *= float(V38StrategySim.mandate_modifiers(state).get("export_sat_mult", 1.0))
	mu *= _overseas_rival_pressure_mult(state, node_id)
	return maxf(6.0, mu * tier_m * _domestic_3m_avg_units(prod))


static func _software_digital_stage(state: GameState) -> Dictionary:
	var ym: int = state.year * 100 + state.month
	var cut: float = 0.25
	var deploy_base: float = 6000.0
	var stage_name: String = "海外授权母盘"
	if ym >= 201301:
		stage_name = "云订阅数字出海"
		cut = 0.27
		deploy_base = 14000.0
	elif ym >= 200807:
		stage_name = "数字商店分发"
		cut = 0.30
		deploy_base = 14000.0
	if state.rd_tech_platforms.has("saas_engine"):
		cut = maxf(0.15, cut - 0.02)
	return {"stage_name": stage_name, "cut": cut, "deploy_base": deploy_base}


static func quote_all_lanes(state: GameState, prod_id: int, node_id: String, qty: int) -> Dictionary:
	if state == null or not NODES.has(node_id):
		return {"ok": false, "msg": "节点无效。", "lanes": []}
	var prod: Dictionary = {}
	for op in state.own_products:
		if int((op as Dictionary).get("id", -1)) == prod_id:
			prod = op as Dictionary
			break
	if prod.is_empty():
		return {"ok": false, "msg": "未找到该自研产品。", "lanes": []}
	var nd: Dictionary = ensure_nodes(state)[node_id] as Dictionary
	if not bool(nd.get("export_open", false)):
		return {"ok": false, "msg": "该节点尚未开通出口通道。", "lanes": []}
	var def: Dictionary = NODES[node_id] as Dictionary
	var kind: String = String(prod.get("kind", "software"))
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var fx: float = export_fx_mult(state.year, state.month, state)
	# 防改价套利：海外单价锚定 min(sell_price, base_price)，禁止回合内拉高售价至 2.5x 刷暴利
	var base_p: float = float(maxi(100, int(prod.get("base_price", prod.get("sell_price", 500)))))
	var p_price: float = minf(float(maxi(100, int(prod.get("sell_price", 500)))), base_p)
	var u_cost: float = float(maxi(40, int(prod.get("unit_cost", 100))))
	var dom_unit_gp: float = maxf(10.0, p_price - u_cost)
	var dom_avg: float = _domestic_3m_avg_units(prod)
	var m_cap: float = _node_saturation_cap(state, node_id, prod)
	var pi_m: float = float(def["pi"])
	if bool(nd.get("custom_done", false)):
		match node_id:
			"eu":
				pi_m *= 1.15
			"jp_kr_tw":
				pi_m *= 1.10
			"na":
				pi_m *= 1.06
			"hk_sz", "latam_me":
				pi_m *= 1.05
	if kind == "software" and (node_id == "eu" or node_id == "na") and state.rd_tech_platforms.has("sv_global_cloud"):
		pi_m *= 1.06
	if node_id == "sea" and bool(state.story_flags.get("late_sea_direct", false)):
		pi_m *= 1.03
	elif node_id == "eu" and bool(state.story_flags.get("late_eu_compliance", false)):
		pi_m *= 1.02
	var w_ov_q: float = IndustrySim.wonder_overseas_bonus(state)
	if w_ov_q > 0.0:
		pi_m *= (1.0 + w_ov_q)
	var loan_r: float = StockSim.effective_bank_loan_monthly_rate(state)
	var lic: String = effective_export_license(state)
	var proxy_comm: float = 0.08 if lic == "proxy" else 0.0
	var proxy_delay: int = 1 if lic == "proxy" else 0
	var ym: int = state.year * 100 + state.month
	var auto_eff: int = 95 if state.trade_autopilot_tier == 2 else (85 if state.trade_autopilot_tier == 1 else 100)

	var lane_ids: Array = ["digital"] if kind == "software" else ["ocean", "air", "bonded"]
	var lanes_out: Array = []
	var best_lane: String = ""
	var best_net: int = -999999999

	for lid in lane_ids:
		var unlocked: bool = true
		var block_reason: String = ""
		var eta: int = 0
		var var_rate: float = 0.0
		var fixed_fee: int = 0
		var cap_qty: int = maxi(5, int(round(dom_avg * 2.5)))
		var delay_pct: int = 0
		var ch_cut: float = 0.12
		var label: String = String(LANE_LABELS.get(lid, lid))

		if lid == "digital":
			var sw_st: Dictionary = _software_digital_stage(state)
			label = String(sw_st["stage_name"])
			ch_cut = float(sw_st["cut"])
			if bool(nd.get("custom_done", false)) and ym >= 200807 and ym < 201301:
				ch_cut = maxf(0.18, ch_cut - 0.05)
			var dep_f: float = float(sw_st["deploy_base"]) * ops_m
			if state.sv_opened and (node_id == "eu" or node_id == "na"):
				dep_f *= 0.50
			if state.rd_tech_platforms.has("sv_global_cloud"):
				dep_f *= 0.65
			dep_f *= float(TalentSim.team_sv_perks(state).get("digital_deploy_cost_mult", 1.0))
			fixed_fee = int(round(dep_f / 500.0)) * 500
			cap_qty = maxi(10, int(round(m_cap * 2.5)))
			eta = 0
		elif lid == "ocean":
			eta = int(def["eta_ocean"])
			var_rate = 0.06
			if ym >= 202011 and ym <= 202112:
				var surge_m: float = 1.6 if (bool(state.story_flags.get("container_longterm_2020", false)) or bool(nd.get("contract_ocean", false))) else 2.2
				var_rate *= surge_m
				delay_pct = 12 if surge_m < 2.0 else 25
			else:
				delay_pct = 10
			fixed_fee = int(round(1200.0 * ops_m / 100.0)) * 100
			cap_qty = maxi(5, int(round(dom_avg * (3.0 if bool(nd.get("warehouse", false)) else 2.5))))
			if bool(nd.get("warehouse", false)):
				delay_pct = 0
		elif lid == "air":
			eta = int(def["eta_air"])
			var_rate = 0.16
			delay_pct = 1
			fixed_fee = int(round(3500.0 * ops_m / 100.0)) * 100
			cap_qty = maxi(5, int(round(dom_avg * 1.0)))
		elif lid == "bonded":
			if state.year < 1995:
				unlocked = false
				block_reason = "保税快线将于 1995 年解锁"
			eta = int(def["eta_bonded"])
			var_rate = 0.11
			delay_pct = 0
			var bf: float = 2200.0 * ops_m
			if bool(nd.get("warehouse", false)):
				bf *= 0.75
			fixed_fee = int(round(bf / 100.0)) * 100
			cap_qty = maxi(5, int(round(dom_avg * 1.6)))
		if node_id == "hk_sz" and int(state.story_flags.get("hk_waive_until", 0)) > state.turn_index:
			fixed_fee = 0
		if lid in ["ocean", "bonded"] and int(state.story_flags.get("overseas_wh_shared_until", 0)) > state.turn_index:
			var_rate *= 0.85

		var eff_qty: int = clampi(qty if qty > 0 else mini(cap_qty, int(round(m_cap))), 1, cap_qty)
		var arrive_turn: int = state.turn_index + eta
		var arrive_y: int = 1984 + arrive_turn / 12
		var arrive_m: int = (arrive_turn % 12) + 1
		var q4_hit: bool = arrive_m in [10, 11, 12] and (node_id in ["na", "eu", "latam_me"])
		var q4_mult: float = 1.0
		var mand_trade: Dictionary = V38StrategySim.mandate_modifiers(state)
		var q4_extra: float = float(mand_trade.get("q4_extra_bonus", 0.0))
		var fee_add: float = float(mand_trade.get("overseas_fee_add", 0.0))
		if q4_hit:
			q4_mult = (1.25 if node_id == "na" else 1.20) + float(TalentSim.team_sv_perks(state).get("q4_overseas_bonus", 0.0))
		var is_new_launch: bool = int(prod.get("age_months", 99)) <= 3
		if is_new_launch and (lid == "air" or lid == "digital"):
			q4_mult *= 1.20
		if q4_hit or is_new_launch:
			q4_mult += q4_extra

		# 可见饱和度模型：实销 = M * (1 - exp(-Q / M))
		var est_sold_f: float = m_cap * (1.0 - exp(-float(eff_qty) / maxf(1.0, m_cap)))
		var est_sold: int = clampi(int(round(est_sold_f)), 1, eff_qty)
		var sat_pct: int = clampi(int(round(est_sold_f / maxf(1.0, m_cap) * 100.0)), 0, 100)

		var tariff_r: float = node_effective_tariff(state, node_id, lid)
		var unit_rev_gross: float = pi_m * p_price * fx * q4_mult
		var unit_rev_net_ch: float = unit_rev_gross * (1.0 - ch_cut - proxy_comm - fee_add)
		var unit_freight: float = u_cost * var_rate
		var unit_tariff: float = tariff_r * pi_m * p_price
		var lock_months: int = (1 if lid == "air" else (eta + 1)) + proxy_delay
		var unit_lock: float = 0.0 if lid == "digital" else (u_cost * loan_r * float(lock_months))
		var raw_unit_m: float = unit_rev_net_ch - u_cost - unit_freight - unit_tariff - unit_lock
		# 铁律：任一节点任一月单台海外净毛利比 ρ <= 0.85
		var capped_unit_m: float = minf(raw_unit_m, dom_unit_gp * MAX_UNIT_RHO)
		var rho: float = clampf(capped_unit_m / dom_unit_gp, -1.0, MAX_UNIT_RHO)

		var freight_total: int = int(round(unit_freight * float(eff_qty)))
		var unsold_freight: int = int(round(unit_freight * float(maxi(0, eff_qty - est_sold))))
		var tariff_total: int = int(round(unit_tariff * float(est_sold)))
		var lock_total: int = int(round(unit_lock * float(eff_qty)))
		var est_gross: int = int(round(capped_unit_m * float(est_sold)))
		var est_net: int = est_gross - fixed_fee - unsold_freight

		var entry: Dictionary = {
			"lane": lid,
			"label": label,
			"unlocked": unlocked,
			"block_reason": block_reason,
			"qty": eff_qty,
			"cap_qty": cap_qty,
			"eta_months": eta,
			"arrive_year": arrive_y,
			"arrive_month": arrive_m,
			"q4_window": q4_hit,
			"delay_pct": delay_pct,
			"freight_cost": freight_total,
			"fixed_fee": fixed_fee,
			"tariff_rate": tariff_r,
			"tariff_cost": tariff_total,
			"cash_lock_cost": lock_total,
			"est_units_sold": est_sold,
			"saturation_cap": int(round(m_cap)),
			"saturation_pct": sat_pct,
			"unit_margin": int(round(capped_unit_m)),
			"rho": snappedf(rho, 0.01),
			"est_gross": est_gross,
			"est_net": est_net,
			"recommended": false,
		}
		lanes_out.append(entry)
		if unlocked and est_net > best_net:
			best_net = est_net
			best_lane = lid

	for le_v in lanes_out:
		var le: Dictionary = le_v as Dictionary
		if String(le["lane"]) == best_lane and int(le["est_net"]) > 0:
			le["recommended"] = true

	return {
		"ok": true,
		"kind": kind,
		"node_id": node_id,
		"node_name": String(def["name"]),
		"prod_id": prod_id,
		"prod_name": String(prod.get("name", "")),
		"auto_eff_pct": auto_eff,
		"recommended_lane": best_lane,
		"lanes": lanes_out,
	}


static func dispatch_shipment(state: GameState, prod_id: int, node_id: String, lane: String, qty: int, is_autopilot: bool = false) -> Dictionary:
	var q: Dictionary = quote_all_lanes(state, prod_id, node_id, qty)
	if not bool(q.get("ok", false)):
		return {"ok": false, "msg": String(q.get("msg", "无法报价。"))}
	var chosen: Dictionary = {}
	for le_v in (q.get("lanes", []) as Array):
		var le: Dictionary = le_v as Dictionary
		if String(le["lane"]) == lane:
			chosen = le
			break
	if chosen.is_empty() or not bool(chosen.get("unlocked", false)):
		return {"ok": false, "msg": String(chosen.get("block_reason", "所选通道暂未解锁。"))}

	var prod: Dictionary = {}
	for op in state.own_products:
		if int((op as Dictionary).get("id", -1)) == prod_id:
			prod = op as Dictionary
			break
	var eff_qty: int = int(chosen["qty"])
	var kind: String = String(q["kind"])
	var eta: int = int(chosen["eta_months"])
	if lane == "digital":
		var dig_key: String = "%d:%s" % [prod_id, node_id]
		var dig_t: int = int(state.story_flags.get("trade_turn_digital_t", -1))
		var dig_map: Dictionary = (state.story_flags.get("trade_turn_digital_keys", {}) as Dictionary) if dig_t == state.turn_index else {}
		if dig_map.has(dig_key):
			return {"ok": false, "msg": "【%s】本月已向%s完成数字发行，请下月再发。" % [String(prod.get("name", "")), String(q["node_name"])]}
	if eta <= 0 and not is_autopilot:
		var dom_gp_pre: int = _domestic_own_monthly_gp(state)
		if dom_gp_pre <= 0:
			return {"ok": false, "msg": "需先在国内产生自研产品月度毛利基数后，方可开启当月直结海外数字发行。"}
		var same_t_pre: int = int(state.story_flags.get("trade_turn_gp_v", 0)) if int(state.story_flags.get("trade_turn_gp_t", -1)) == state.turn_index else 0
		var cap_pre: int = maxi(0, int(round(float(dom_gp_pre) * MAX_COMPANY_EXPORT_GP_RATIO)))
		if same_t_pre >= cap_pre:
			return {"ok": false, "msg": "本月海外出口毛利已达国内自研基数 85%% 上限，请下月再发。"}
	if kind == "hardware" and int(prod.get("stock", 0)) < eff_qty:
		return {"ok": false, "msg": "国内成品库存不足（需 %d 台，当前仅 %d 台），请先在工厂排产备货。" % [eff_qty, int(prod.get("stock", 0))]}

	var upfront: int = int(chosen["fixed_fee"]) + int(chosen["freight_cost"])
	if state.cash < upfront:
		return {"ok": false, "msg": "本批报关及头程运费需 %s，现金不足。" % ThemeFactory.fmt_compact_money(upfront)}
	state.cash -= upfront
	state.record_ledger("operating_expense", upfront)
	var consumed_cogs: int = 0
	if kind == "hardware":
		consumed_cogs = GameState.consume_stock_cost(prod, false, eff_qty)

	# 软件数字发行 0 船期当月直结；硬件 0 月空运或 >=1 月海运/保税进入批次队列
	var bid: int = state.trade_next_batch_id
	state.trade_next_batch_id += 1
	var label_str: String = "%02d-%02d 第 %d 批" % [state.year % 100, state.month, bid]
	var u_cost: int = maxi(40, int(prod.get("unit_cost", 100)))
	var batch: Dictionary = {
		"id": bid,
		"label": label_str,
		"product_id": prod_id,
		"product_name": String(prod.get("name", "")),
		"category_id": int(prod.get("category_id", 0)),
		"kind": kind,
		"node_id": node_id,
		"lane": lane,
		"qty": eff_qty,
		"unit_cost": u_cost,
		"cost_value": consumed_cogs if consumed_cogs > 0 else (u_cost * eff_qty),
		"consumed_cogs": consumed_cogs,
		"ship_turn": state.turn_index,
		"eta_turn": state.turn_index + eta,
		"orig_eta_turn": state.turn_index + eta,
		"fx_locked": export_fx_mult(state.year, state.month, state),
		"freight_cost": int(chosen["freight_cost"]),
		"fixed_fee": int(chosen["fixed_fee"]),
		"tariff_rate": float(chosen["tariff_rate"]),
		"est_net": int(chosen["est_net"]),
		"est_gross": int(chosen["est_gross"]),
		"est_units_sold": int(chosen["est_units_sold"]),
		"eff_mult": (0.95 if state.trade_autopilot_tier == 2 else 0.85) if is_autopilot else 1.00,
		"incident_hit": false,
		"incident_id": "",
		"broken_qty": 0,
		"redirect_domestic": false,
		"force_no_q4": false,
		"chip_immune_after": false,
	}
	if eta <= 0:
		# 0 月立即完成本批结算（软件数字或当月近港空运）
		var sr: Dictionary = _settle_single_batch(state, batch, [])
		var pg: int = int(sr["profit_gross"])
		var rc: int = int(sr["reimb_cash"])
		var cr: int = int(sr["cogs_reimb"])
		if not is_autopilot:
			var same_t_gp: int = int(state.story_flags.get("trade_turn_gp_v", 0)) if int(state.story_flags.get("trade_turn_gp_t", -1)) == state.turn_index else 0
			var dom_gp_im: int = _domestic_own_monthly_gp(state)
			var rem_cap: int = maxi(0, int(round(float(dom_gp_im) * MAX_COMPANY_EXPORT_GP_RATIO)) - same_t_gp)
			pg = mini(pg, rem_cap)
			var cash_in: int = pg + rc
			if cash_in > 0:
				state.cash += cash_in
				state.total_revenue += cash_in
			if pg > 0:
				state.overseas_revenue_total += pg
				state.story_flags["trade_turn_gp_t"] = state.turn_index
				state.story_flags["trade_turn_gp_v"] = same_t_gp + pg
				state.trade_last_month_gross = same_t_gp + pg
				state.trade_last_month_net = same_t_gp + pg
			if cr > 0:
				state.record_ledger("sales_revenue", cr)
				state.record_ledger("sales_cogs", cr)
			var other_in: int = pg + maxi(0, rc - cr)
			if other_in > 0:
				state.record_ledger("other_operating_rev", other_in)
		if lane == "digital":
			var dk_save: Dictionary = (state.story_flags.get("trade_turn_digital_keys", {}) as Dictionary).duplicate() if int(state.story_flags.get("trade_turn_digital_t", -1)) == state.turn_index else {}
			dk_save["%d:%s" % [prod_id, node_id]] = true
			state.story_flags["trade_turn_digital_t"] = state.turn_index
			state.story_flags["trade_turn_digital_keys"] = dk_save
		var net_show: int = pg - int(chosen["fixed_fee"])
		return {
			"ok": true,
			"batch_id": bid,
			"immediate": true,
			"profit_gross": pg,
			"reimb_cash": rc,
			"cogs_reimb": cr,
			"net": net_show,
			"msg": "【%s】%s 已发往%s（%d 件，预计净结算 %s）。" % [
				label_str, String(chosen["label"]), String(q["node_name"]), eff_qty, ThemeFactory.fmt_compact_money(net_show)
			],
		}
	state.trade_batches.append(batch)
	return {
		"ok": true,
		"batch_id": bid,
		"immediate": false,
		"eta_months": eta,
		"msg": "【%s】《%s》已按%s发往%s（%d 台 · 预计 %d 个月到港）。" % [
			label_str, String(prod.get("name", "")), String(chosen["label"]), String(q["node_name"]), eff_qty, eta
		],
	}


# ---------- 月度结算、全司总闸、3 档托管与 8 条在途突发 ----------

static func _domestic_own_monthly_gp(state: GameState) -> int:
	var gp: int = 0
	for op in state.own_products:
		var d: Dictionary = op as Dictionary
		if bool(d.get("obsolete", false)):
			continue
		if d.has("last_month_gross_profit"):
			gp += maxi(0, int(d.get("last_month_gross_profit", 0)))
		else:
			var sold: int = int(d.get("last_month_sold", 0))
			var sp: int = mini(int(d.get("sell_price", 0)), int(d.get("base_price", d.get("sell_price", 0))))
			var margin: int = maxi(0, sp - int(d.get("unit_cost", 0)))
			gp += sold * margin
	return gp


static func _settle_single_batch(state: GameState, batch: Dictionary, events: Array) -> Dictionary:
	var nid: String = String(batch.get("node_id", "hk_sz"))
	var nd: Dictionary = ensure_nodes(state).get(nid, {}) as Dictionary
	var eff_qty: int = maxi(0, int(batch.get("qty", 0)) - int(batch.get("broken_qty", 0)))
	if eff_qty <= 0:
		return {"profit_gross": 0, "reimb_cash": 0, "cogs_reimb": 0}
	var prod: Dictionary = {}
	for op in state.own_products:
		if int((op as Dictionary).get("id", -1)) == int(batch.get("product_id", -1)):
			prod = op as Dictionary
			break
	var kind: String = String(batch.get("kind", "hardware"))
	var q_ratio: float = float(eff_qty) / maxf(1.0, float(int(batch.get("qty", 1))))
	var gross_settle: int = 0
	var cogs_reimb: int = 0
	var reimb_cash: int = 0
	if bool(batch.get("redirect_domestic", false)):
		# 管制退回转国内销售：按国内基准封顶价不含海外溢价，返还已付库存成本避免双重扣减
		var def_p: int = int(batch.get("unit_cost", 100)) * 2
		var dom_p: int = mini(int(prod.get("sell_price", def_p)), int(prod.get("base_price", prod.get("sell_price", def_p)))) if not prod.is_empty() else def_p
		gross_settle = int(round(float(eff_qty * maxi(0, dom_p - int(batch.get("unit_cost", 100)))) * 0.80))
		if kind == "hardware":
			cogs_reimb = int(round(float(int(batch.get("consumed_cogs", int(batch.get("cost_value", 0))))) * q_ratio * 0.80))
			reimb_cash = cogs_reimb
	else:
		var base_g: float = float(int(batch.get("est_gross", 0))) * q_ratio * float(batch.get("eff_mult", 1.0))
		# 若晚到错过 Q4 旺季（原定 10-12 月而实际到港不在 10-12 月）扣回旺季溢价
		var orig_m: int = (int(batch.get("orig_eta_turn", 0)) % 12) + 1
		var act_m: int = state.month
		if (orig_m in [10, 11, 12]) and not (act_m in [10, 11, 12]):
			base_g *= 0.82
		elif bool(batch.get("force_no_q4", false)):
			base_g *= 0.82
		# 2018-05+ 欧洲数据保护条例未做定制且未点亮 open_platform_kit / 欧洲合规中心扣合规折损
		if nid == "eu" and (state.year * 100 + state.month) >= 201805 and not bool(nd.get("custom_done", false)) and not state.rd_tech_platforms.has("open_platform_kit") and not bool(state.story_flags.get("late_eu_compliance", false)):
			base_g *= 0.86
		gross_settle = maxi(0, int(round(base_g)))
		if kind == "hardware":
			var batch_qty: int = maxi(1, int(batch.get("qty", 1)))
			var est_sold_b: int = clampi(int(round(float(int(batch.get("est_units_sold", eff_qty))) * q_ratio)), 0, eff_qty)
			var sold_ratio: float = clampf(float(est_sold_b) / float(batch_qty), 0.0, 1.0)
			var total_cogs_b: int = int(batch.get("consumed_cogs", int(batch.get("cost_value", 0))))
			var eff_cogs_b: int = int(round(float(total_cogs_b) * q_ratio))
			cogs_reimb = int(round(float(total_cogs_b) * sold_ratio))
			var freight_reimb: int = int(round(float(int(batch.get("freight_cost", 0))) * sold_ratio))
			reimb_cash = cogs_reimb + freight_reimb
			var unsold_qty: int = maxi(0, eff_qty - est_sold_b)
			var unsold_cogs: int = maxi(0, eff_cogs_b - cogs_reimb)
			if unsold_qty > 0:
				if not prod.is_empty():
					GameState.add_stock_with_cost(prod, false, unsold_qty, unsold_cogs)
				else:
					var salv_u: int = maxi(1, int(round(float(int(batch.get("unit_cost", 100))) * 0.50)))
					var salv_cash: int = unsold_qty * salv_u
					state.cash += salv_cash
					state.total_revenue += salv_cash
					state.record_ledger("sales_revenue", salv_cash)
					state.record_ledger("sales_cogs", unsold_cogs)

	if kind == "hardware":
		state.trade_settled_batches += 1
	if bool(batch.get("chip_immune_after", false)) and not prod.is_empty():
		prod["chip_control_immune"] = true
	if gross_settle > 0:
		nd["last_gross"] = int(nd.get("last_gross", 0)) + gross_settle
		nd["last_net"] = int(nd.get("last_net", 0)) + gross_settle - int(batch.get("fixed_fee", 0))
		nd["last_units"] = int(nd.get("last_units", 0)) + int(batch.get("est_units_sold", eff_qty))
	if not events.is_empty() or gross_settle > 0:
		pass
	return {"profit_gross": gross_settle, "reimb_cash": reimb_cash, "cogs_reimb": cogs_reimb}


static func step_monthly(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> int:
	if state == null:
		return 0
	var nodes_d: Dictionary = ensure_nodes(state)
	var ym: int = state.year * 100 + state.month
	if ym >= 200407 and state.trade_export_license != "self":
		state.trade_export_license = "self"
	sync_overseas_markets(state)

	# 1. 重置各节点当月统计
	for nid in NODE_ORDER:
		var nd0: Dictionary = nodes_d[nid] as Dictionary
		nd0["last_gross"] = 0
		nd0["last_net"] = 0
		nd0["last_units"] = 0

	# 2. 到期退税入账（如鹿特丹海关退税 6 月后返还 70%）
	var kept_ref: Array = []
	for rf_v in state.trade_pending_refunds:
		var rf: Dictionary = rf_v as Dictionary
		if int(rf.get("due_turn", 999999)) <= state.turn_index:
			var amt_r: int = int(rf.get("amount", 0))
			if amt_r > 0:
				state.cash += amt_r
				state.record_ledger("non_operating", amt_r)
				events.append({"type": "trade_notice", "tier": 1, "room": "sales", "title": "海外退税到账", "text": "%s退税 %s 已汇入公司账户。" % [String(rf.get("label", "海关")), ThemeFactory.fmt_compact_money(amt_r)]})
		else:
			kept_ref.append(rf)
	state.trade_pending_refunds = kept_ref

	# 3. 处理超时未决的 T2 突发（3 个月或到达结算步按默认稳妥项自动结案）
	var active_inc: Array = []
	for inc_v in state.trade_incidents:
		var inc: Dictionary = inc_v as Dictionary
		if state.turn_index >= int(inc.get("settle_turn", 0)) or state.trade_autopilot_tier == 2:
			_apply_incident_choice_internal(state, inc, int(inc.get("default_idx", 0)), events, true)
		else:
			active_inc.append(inc)
	state.trade_incidents = active_inc

	# 4. 在途硬件批次到港与常规晚到检定 & 每月最多 1 条新 T2 突发
	var month_gross: int = 0
	var month_reimb_cash: int = 0
	var month_cogs_reimb: int = 0
	var kept_batches: Array = []
	var spawned_incident_this_month: bool = false
	for b_v in state.trade_batches:
		var b: Dictionary = b_v as Dictionary
		if not spawned_incident_this_month and not bool(b.get("incident_hit", false)) and int(b.get("eta_turn", 0)) > state.turn_index:
			if _maybe_spawn_batch_incident(state, b, rng, events):
				spawned_incident_this_month = true
		if int(b.get("eta_turn", 0)) <= state.turn_index:
			# 海运自然晚到概率（保税/海外仓为 0）
			var lane_b: String = String(b.get("lane", "ocean"))
			var nid_b: String = String(b.get("node_id", "hk_sz"))
			var nd_b: Dictionary = nodes_d.get(nid_b, {}) as Dictionary
			var late_p: float = 0.0
			if lane_b == "ocean" and not bool(nd_b.get("warehouse", false)) and int(b.get("late_months", 0)) == 0:
				late_p = 0.25 if (ym >= 202011 and ym <= 202112) else 0.10
			elif lane_b == "air" and int(b.get("late_months", 0)) == 0:
				late_p = 0.01
			if late_p > 0.0 and rng.randf() < late_p:
				b["eta_turn"] = state.turn_index + 1
				b["late_months"] = int(b.get("late_months", 0)) + 1
				kept_batches.append(b)
				continue
			var sr_b: Dictionary = _settle_single_batch(state, b, events)
			month_gross += int(sr_b["profit_gross"])
			month_reimb_cash += int(sr_b["reimb_cash"])
			month_cogs_reimb += int(sr_b["cogs_reimb"])
		else:
			kept_batches.append(b)
	state.trade_batches = kept_batches

	# 5. 非依附批次的 I-7 器件震情突发（1992-08+）
	if not spawned_incident_this_month:
		_maybe_spawn_quake_incident(state, rng, events)

	# 6. 3 档智能托管自动排船/发数字/淘货
	if state.trade_autopilot_tier >= 1 and state.year >= 1994:
		var ap_r: Dictionary = _run_autopilot_monthly(state, data, events)
		month_gross += int(ap_r["profit_gross"])
		month_reimb_cash += int(ap_r["reimb_cash"])
		month_cogs_reimb += int(ap_r["cogs_reimb"])

	# 6b. 品牌驻地节点（tier == "brand"，含通过后期出海开拓或已建海外仓的节点）常规授权/数字渠道基准月结
	var dom_gp: int = _domestic_own_monthly_gp(state)
	if dom_gp > 0:
		var fx_m: float = export_fx_mult(state.year, state.month, state)
		var br_fee_add: float = float(V38StrategySim.mandate_modifiers(state).get("overseas_fee_add", 0.0))
		var br_sat_m: float = float(V38StrategySim.mandate_modifiers(state).get("export_sat_mult", 1.0))
		var w_ov_br: float = IndustrySim.wonder_overseas_bonus(state)
		for nid_b in NODE_ORDER:
			var nd_br: Dictionary = nodes_d[nid_b] as Dictionary
			if String(nd_br.get("tier", "")) != "brand" or int(nd_br.get("last_gross", 0)) > 0:
				continue
			var def_br: Dictionary = NODES[nid_b] as Dictionary
			var late_br_b: float = (0.03 if bool(state.story_flags.get("late_sea_direct", false)) else 0.0) if nid_b == "sea" else ((0.02 if bool(state.story_flags.get("late_eu_compliance", false)) else 0.0) if nid_b == "eu" else 0.0)
			var base_br: int = roundi(float(dom_gp) * float(def_br.get("mu", 0.15)) * br_sat_m * 0.40 * fx_m * (1.0 - br_fee_add) * (1.0 + w_ov_br + late_br_b))
			if base_br > 0:
				nd_br["last_gross"] = base_br
				nd_br["last_net"] = base_br
				month_gross += base_br

	# 7. 全司海外毛利总闸：月海外净毛利（含同回合手动 0 船期直结）<= 国内在售自研月毛利基数 × 0.85
	var manual_same_t_gp: int = int(state.story_flags.get("trade_turn_gp_v", 0)) if int(state.story_flags.get("trade_turn_gp_t", -1)) == state.turn_index else 0
	var cap_total: int = maxi(0, int(round(float(dom_gp) * MAX_COMPANY_EXPORT_GP_RATIO)))
	var rem_step_cap: int = maxi(0, cap_total - manual_same_t_gp)
	if month_gross > rem_step_cap:
		month_gross = rem_step_cap

	var total_cash_in: int = month_gross + month_reimb_cash
	if total_cash_in > 0:
		state.cash += total_cash_in
		state.total_revenue += total_cash_in
	if month_gross > 0:
		state.overseas_revenue_total += month_gross
	if month_cogs_reimb > 0:
		state.record_ledger("sales_revenue", month_cogs_reimb)
		state.record_ledger("sales_cogs", month_cogs_reimb)
	var other_op_in: int = month_gross + maxi(0, month_reimb_cash - month_cogs_reimb)
	if other_op_in > 0:
		state.record_ledger("other_operating_rev", other_op_in)
	var total_month_gp: int = manual_same_t_gp + month_gross
	state.trade_last_month_gross = total_month_gp
	state.trade_last_month_net = total_month_gp

	# 8. 更新 Q4 黑五成就指标（仅 10-12 月且国内自研毛利 >= 10,000 * ops）
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	if state.month in [10, 11, 12] and dom_gp >= int(round(10000.0 * ops_m)) and total_month_gp > 0:
		var ratio_q4: float = float(total_month_gp) / float(dom_gp)
		if ratio_q4 > state.q4_overseas_best_ratio:
			state.q4_overseas_best_ratio = ratio_q4

	return total_month_gp


static func _run_autopilot_monthly(state: GameState, data: DataLoader, events: Array) -> Dictionary:
	# 留足 3 月固定支出安全垫
	var safe_reserve: int = TurnEngine.estimate_monthly_fixed_cost(state, data) * 3
	var immediate_gross: int = 0
	var immediate_reimb: int = 0
	var immediate_cogs: int = 0
	# 档位 2 自动淘货（港深 / 日韩台）
	if state.trade_autopilot_tier >= 2:
		for src_id in ["jp_kr_tw", "hk_sz"]:
			var s_info: Dictionary = import_sourcing_info(state, src_id)
			if bool(s_info.get("can_buy", false)) and int(s_info.get("active_months_left", 0)) <= 0:
				if state.cash - int(s_info["cost"]) >= safe_reserve:
					execute_import_sourcing(state, src_id)
					break
	# 选出预期单批净利最高的 (自研在售品 × 已开通出口节点) 组合自动排船/数字发行（每月最多发 2 批防刷爆）
	var sent_cnt: int = 0
	var nodes_d: Dictionary = ensure_nodes(state)
	var candidates: Array = []
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if bool(op.get("obsolete", false)) or int(op.get("weighted_score", 0)) < 72:
			continue
		var kind_c: String = String(op.get("kind", "software"))
		if kind_c == "hardware" and int(op.get("stock", 0)) < 20:
			continue
		for nid in NODE_ORDER:
			if not bool((nodes_d[nid] as Dictionary).get("export_open", false)):
				continue
			var q: Dictionary = quote_all_lanes(state, int(op["id"]), nid, 0)
			var rec_lane: String = String(q.get("recommended_lane", ""))
			if rec_lane.is_empty():
				continue
			var lane_d: Dictionary = {}
			for le_v in (q.get("lanes", []) as Array):
				if String((le_v as Dictionary)["lane"]) == rec_lane:
					lane_d = le_v as Dictionary
					break
			var est_net: int = int(lane_d.get("est_net", 0))
			if est_net > 0:
				candidates.append({
					"est_net": est_net,
					"op": op,
					"nid": nid,
					"rec_lane": rec_lane,
					"lane_d": lane_d,
				})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["est_net"]) > int(b["est_net"])
	)
	for cand_v in candidates:
		if sent_cnt >= 2:
			break
		var cand: Dictionary = cand_v as Dictionary
		var op: Dictionary = cand["op"] as Dictionary
		var kind: String = String(op.get("kind", "software"))
		if kind == "hardware" and int(op.get("stock", 0)) < 20:
			continue
		var lane_d: Dictionary = cand["lane_d"] as Dictionary
		var upfront: int = int(lane_d.get("fixed_fee", 0)) + int(lane_d.get("freight_cost", 0))
		if state.cash - upfront >= safe_reserve:
			var qty_send: int = int(lane_d.get("qty", 10))
			if kind == "hardware":
				qty_send = mini(qty_send, maxi(1, int(op.get("stock", 0)) / 2))
			var res: Dictionary = dispatch_shipment(state, int(op["id"]), String(cand["nid"]), String(cand["rec_lane"]), qty_send, true)
			if bool(res.get("ok", false)):
				sent_cnt += 1
				if bool(res.get("immediate", false)):
					immediate_gross += maxi(0, int(res.get("profit_gross", 0)))
					immediate_reimb += maxi(0, int(res.get("reimb_cash", 0)))
					immediate_cogs += maxi(0, int(res.get("cogs_reimb", 0)))
	if sent_cnt > 0:
		events.append({"type": "trade_notice", "tier": 1, "room": "sales", "title": "全球贸易托管发运", "text": "托管系统本月自动完成 %d 批海外排船与数字发行（保留 3 月运营安全垫）。" % sent_cnt})
	return {"profit_gross": immediate_gross, "reimb_cash": immediate_reimb, "cogs_reimb": immediate_cogs}


# ---------- 8 条在途突发事件（T2 抽屉，文案严格来自 v3.7 活世界内容包） ----------

static func _on_cooldown(state: GameState, kind: String) -> bool:
	return int(state.trade_incident_cooldowns.get(kind, 0)) > state.turn_index


static func _maybe_spawn_batch_incident(state: GameState, batch: Dictionary, rng: RandomNumberGenerator, events: Array) -> bool:
	var lane: String = String(batch.get("lane", "ocean"))
	if lane == "digital":
		return false
	var nid: String = String(batch.get("node_id", "hk_sz"))
	var nd: Dictionary = ensure_nodes(state).get(nid, {}) as Dictionary
	var ym: int = state.year * 100 + state.month
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var v_cost: int = int(batch.get("cost_value", 10000))
	var b_lbl: String = String(batch.get("label", "本批"))
	var p_nm: String = String(batch.get("product_name", "自研品"))
	var b_pid: int = int(batch.get("product_id", -1))
	var b_chip_immune: bool = false
	for op_ic in state.own_products:
		if int((op_ic as Dictionary).get("id", -1)) == b_pid:
			b_chip_immune = bool((op_ic as Dictionary).get("chip_control_immune", false))
			break
	var inc: Dictionary = {}

	# I-1 台风绕不过去（7-10 月经港深/东南亚）
	if inc.is_empty() and (lane == "ocean" or lane == "bonded") and (nid == "hk_sz" or nid == "sea") and (state.month in [7, 8, 9, 10]) and not _on_cooldown(state, "inc_v37_typhoon_hk_divert") and rng.randf() < 0.06:
		inc = {
			"id": "inc_%d_%d" % [state.turn_index, int(batch["id"])],
			"kind": "inc_v37_typhoon_hk_divert",
			"batch_id": int(batch["id"]),
			"node_id": nid,
			"title": "台风绕不过去",
			"body": "气象台把台风路径往西挪了两百公里。船公司来电，%s这批《%s》原定靠香港中转，现在港口停了作业，船要么在外海等，要么改靠南边的港口再转驳。货代老许说：“等是不花钱的，就是谁也说不准要等几天。”" % [b_lbl, p_nm],
			"default_idx": 0,
			"choices": [
				{"label": "原船锚地等候", "hint": "老许：台风一过，码头要先清前面的船。", "effect_note": "¥0 · 本批晚到概率 +35%"},
				{"label": "改靠南边港口转驳", "hint": "老许：多倒一次手，箱子里总会碎一两件。", "effect_note": "转驳费 %s · 准时到港 · 件损 1%%" % ThemeFactory.fmt_compact_money(roundi(v_cost * 0.03))},
				{"label": "拆一半改空运", "hint": "物流小樊：急的那一半先飞，剩下的跟船走。", "effect_note": "半批空运 %s · 准时抢档" % ThemeFactory.fmt_compact_money(roundi(v_cost * 0.08 + 3500.0 * ops_m))},
			],
		}
	# I-2 美西码头排到了下个月
	elif inc.is_empty() and lane == "ocean" and nid == "na" and not _on_cooldown(state, "inc_v37_na_port_congestion"):
		var p_cong: float = 0.12 if ((ym >= 200209 and ym <= 200212) or (ym >= 201410 and ym <= 201502) or (ym >= 202101 and ym <= 202112)) else 0.04
		if rng.randf() < p_cong:
			inc = {
				"id": "inc_%d_%d" % [state.turn_index, int(batch["id"])],
				"kind": "inc_v37_na_port_congestion",
				"batch_id": int(batch["id"]),
				"node_id": nid,
				"title": "码头排到了下个月",
				"body": "美西的码头工人和船东谈合同谈崩了，装卸慢了一半。%s那批《%s》已经在锚地漂了九天。当地分销商老汤打来越洋电话：“柜台已经空了。再不到货，我只能先进别人家的。”" % [b_lbl, p_nm],
				"default_idx": 0,
				"choices": [
					{"label": "跟着排队", "hint": "物流小樊：排队不花钱，就是晚一个月。", "effect_note": "¥0 · 到港 +1 月 · 北美下季吸纳 -10%"},
					{"label": "改走北边港口再陆运", "hint": "小樊：多一段卡车，钱多花一点，月份保住。", "effect_note": "改港费 %s · 按原定月到港 · 件损 0.5%%" % ThemeFactory.fmt_compact_money(roundi(v_cost * 0.05))},
					{"label": "贴补老汤，请他先别换货", "hint": "财务小吴：花点钱稳住经销商，比丢了渠道便宜。", "effect_note": "补贴 %s · 到港 +1 月 · 吸纳不降" % ThemeFactory.fmt_compact_money(roundi(1500.0 * ops_m))},
				],
			}
	# I-3 鹿特丹原产地证日期早了一天
	elif inc.is_empty() and nid == "eu" and not _on_cooldown(state, "inc_v37_eu_origin_cert_date"):
		var p_cert: float = 0.015 if (state.rd_tech_platforms.has("open_platform_kit") or int(nd.get("eu_cert_disc_until", 0)) > state.turn_index) else 0.03
		if rng.randf() < p_cert:
			var has_eu_spec: bool = state.rd_tech_platforms.has("open_platform_kit")
			for m in state.staff:
				if int((m as Dictionary).get("id", -1)) == 206:
					has_eu_spec = true
					break
			var ch_eu: Array = [
				{"label": "申请更正证书，货在保税区等", "hint": "小葛：更正件两到三周能下来，就是要多付仓租。", "effect_note": "仓储 %s · 到港 +1 月" % ThemeFactory.fmt_compact_money(roundi(600.0 * ops_m))},
				{"label": "先按普通税率清关，事后申请退税", "hint": "财务小吴：先把税垫上，货先卖，钱半年后回来一大半。", "effect_note": "垫付 %s · 准时 · 6 月后退 70%%" % ThemeFactory.fmt_compact_money(roundi(v_cost * 0.04))},
			]
			if has_eu_spec:
				ch_eu.append({"label": "请欧洲合规专员当场补件", "hint": "合规专员：这类错误我们每个月都处理，下次我先帮你看单子。", "effect_note": "合规费 %s · 准时 · 单证瑕疵减半 12 月" % ThemeFactory.fmt_compact_money(roundi(1200.0 * ops_m))})
			inc = {
				"id": "inc_%d_%d" % [state.turn_index, int(batch["id"])],
				"kind": "inc_v37_eu_origin_cert_date",
				"batch_id": int(batch["id"]),
				"node_id": nid,
				"title": "证书上的日期早了一天",
				"body": "鹿特丹海关退回了%s的原产地证。证书签发日期比提单早了一天，按规矩要么补一份更正证明，要么按普通税率补缴关税。单证员小葛在电话那头不说话，过了一会儿说：“是我填的。”" % b_lbl,
				"default_idx": 0,
				"choices": ch_eu,
			}
	# I-4 2018-07+ 出口管制退运
	elif inc.is_empty() and ym >= 201807 and (nid == "na" or nid == "eu") and (int(batch.get("category_id", -1)) in [9, 15, 16, 20]) and not state.rd_tech_platforms.has("domestic_silicon") and not b_chip_immune and not _on_cooldown(state, "inc_v37_us_chip_control_return") and rng.randf() < 0.05:
		inc = {
			"id": "inc_%d_%d" % [state.turn_index, int(batch["id"])],
			"kind": "inc_v37_us_chip_control_return",
			"batch_id": int(batch["id"]),
			"node_id": nid,
			"title": "这批板子被退回来了",
			"body": "对方海关说，《%s》里有一颗芯片在新的出口管制清单上，收货方需要补一份最终用途声明。收货方不愿意签，货已经装上回程的船。法务刘律师说：“这件事没有通融的余地，只能按规矩来。”" % p_nm,
			"default_idx": 0,
			"choices": [
				{"label": "全部运回，转国内销售", "hint": "刘律师：运回来是最干净的办法。", "effect_note": "回程 %s · 按国内价转销" % ThemeFactory.fmt_compact_money(roundi(v_cost * 0.04))},
				{"label": "改用国产芯片版本重新报关", "hint": "厂长：板子要改一版，两个月后能重新发。", "effect_note": "改版 %s · 到港 +2 月 · 此后该品免疫" % ThemeFactory.fmt_compact_money(roundi(v_cost * 0.06))},
				{"label": "申请出口许可，货在保税仓等", "hint": "刘律师：材料我来准备，批不批要看对方。", "effect_note": "申办 %s · 60%% 获批按原价交付" % ThemeFactory.fmt_compact_money(roundi(1500.0 * ops_m))},
			],
		}
	# I-5 Q4 舱位加价单
	elif inc.is_empty() and lane == "ocean" and (nid in ["na", "eu", "latam_me"]) and (state.month in [8, 9, 10]) and not bool(nd.get("contract_ocean", false)) and not _on_cooldown(state, "inc_v37_q4_peak_surcharge"):
		var p_q4: float = 0.30 if (ym >= 202011 and ym <= 202112) else (0.15 if state.year >= 2015 else 0.10)
		if rng.randf() < p_q4:
			var late_m: int = ((int(batch.get("eta_turn", 0)) + 1) % 12) + 1
			var extra_f: int = roundi(float(int(batch.get("freight_cost", 1000))) * 0.60)
			var net_a: int = int(batch.get("est_net", 0)) - extra_f
			var net_b: int = roundi(float(int(batch.get("est_net", 0))) * 0.78)
			inc = {
				"id": "inc_%d_%d" % [state.turn_index, int(batch["id"])],
				"kind": "inc_v37_q4_peak_surcharge",
				"batch_id": int(batch["id"]),
				"node_id": nid,
				"title": "舱位加价单",
				"body": "货代传真过来一张加价单：年底旺季附加费，每只箱子再加一笔，不加就排到下一班船。下一班船 %d 月才靠港，那时北美感恩节后的那个周末已经过了。财务小吴算了一下：“加价，这批货还能赚 %s。不加，赶不上档期，大概赚 %s。”" % [late_m, ThemeFactory.fmt_compact_money(net_a), ThemeFactory.fmt_compact_money(net_b)],
				"default_idx": 1,
				"choices": [
					{"label": "交附加费保舱位", "hint": "小吴：贵是贵，旺季就这一个月。", "effect_note": "加付 %s · 保住年底旺季档期" % ThemeFactory.fmt_compact_money(extra_f)},
					{"label": "不加价，排下一班", "hint": "小樊：明年签长约，就不用看货代的脸色了。", "effect_note": "¥0 · 到港 +1 月 · 按平价结算"},
					{"label": "拆一半走空运赶档期", "hint": "小樊：贵的那一半赶节日，便宜的那一半慢慢卖。", "effect_note": "半批空运 %s · 一半赶旺季" % ThemeFactory.fmt_compact_money(roundi(v_cost * 0.08))},
				],
			}
	# I-8 欧线绕行好望角
	elif inc.is_empty() and lane == "ocean" and (nid == "eu" or nid == "latam_me") and not _on_cooldown(state, "inc_v37_ocean_route_detour"):
		var p_det: float = (0.12 if (ym >= 202401 and ym <= 202506) else 0.03) * (0.5 if nid == "latam_me" else 1.0)
		if rng.randf() < p_det:
			var ch_det: Array = [
				{"label": "照常装船，接受绕行", "hint": "小樊：船公司都在绕，晚一点总能到。", "effect_note": "加付 %s · 到港 +1 月" % ThemeFactory.fmt_compact_money(roundi(float(int(batch.get("freight_cost", 1000))) * 0.35))},
			]
			if ym >= 201103:
				ch_det.append({"label": "改走中欧班列", "hint": "小樊：火车快，一列装不了多少。", "effect_note": "运费按 11% · 按原定月到港"})
			ch_det.append({"label": "推迟一个月再看", "hint": "小吴：货放仓库里，占的钱照样要算利息。", "effect_note": "¥0 · 延后一月排船"})
			inc = {
				"id": "inc_%d_%d" % [state.turn_index, int(batch["id"])],
				"kind": "inc_v37_ocean_route_detour",
				"batch_id": int(batch["id"]),
				"node_id": nid,
				"title": "船要绕远路",
				"body": "船公司通知，因航道安全形势，去欧洲的船改走好望角，航程多出十二天，燃油附加费另算。%s这批《%s》还没装船。小樊把地图摊在桌上：“绕一圈，到港就是下下个月了。”" % [b_lbl, p_nm],
				"default_idx": 0,
				"choices": ch_det,
			}

	if inc.is_empty():
		return false
	batch["incident_hit"] = true
	batch["incident_id"] = String(inc["id"])
	inc["spawn_turn"] = state.turn_index
	inc["settle_turn"] = mini(int(batch.get("eta_turn", state.turn_index + 1)), state.turn_index + 3)
	state.trade_incident_cooldowns[String(inc["kind"])] = state.turn_index + 18
	if state.trade_autopilot_tier == 2:
		_apply_incident_choice_internal(state, inc, int(inc["default_idx"]), events, true)
	else:
		state.trade_incidents.append(inc)
		events.append({"type": "trade_incident", "tier": 2, "room": "sales", "incident_id": String(inc["id"]), "title": String(inc["title"]), "text": String(inc["body"])})
	return true


static func _maybe_spawn_quake_incident(state: GameState, rng: RandomNumberGenerator, events: Array) -> void:
	var ym: int = state.year * 100 + state.month
	if ym < 199208 or _on_cooldown(state, "inc_v37_jpkr_quake_shortage"):
		return
	var has_fac: bool = EstateSim.total_factory_capacity(state) > 0
	var has_jp_buff: bool = int((state.trade_sourcing_buffs.get("jp_kr_tw", {}) as Dictionary).get("until_turn", 0)) > state.turn_index
	if not has_fac and not has_jp_buff:
		return
	if rng.randf() >= 0.004:
		return
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var inc: Dictionary = {
		"id": "inc_quake_%d" % state.turn_index,
		"kind": "inc_v37_jpkr_quake_shortage",
		"batch_id": -1,
		"node_id": "jp_kr_tw",
		"title": "那边的工厂停了",
		"body": "凌晨的新闻说，海那边东北部近海发生强震，几家电容和晶振工厂停产检修。采购老彭一早就站在财务门口：“库存只够 1 个月。现在下单，价格是上周的一倍半。”",
		"default_idx": 1,
		"spawn_turn": state.turn_index,
		"settle_turn": state.turn_index + 3,
		"choices": [
			{"label": "按一倍半的价格先锁三个月料", "hint": "老彭：贵，但产线不用停。", "effect_note": "锁料 %s · 产能不降" % ThemeFactory.fmt_compact_money(roundi(18000.0 * ops_m))},
			{"label": "减产，等那边恢复", "hint": "厂长：先保老客户的单，新单往后排。", "effect_note": "¥0 · 自有工厂产能 0.80× 持续 3 月"},
			{"label": "换港深的替代料", "hint": "老彭：替代料便宜，就是批次之间不太稳。", "effect_note": "替代料 %s · 硬件隐患增速 +20%% 持续 3 月" % ThemeFactory.fmt_compact_money(roundi(6000.0 * ops_m))},
		],
	}
	state.trade_incident_cooldowns["inc_v37_jpkr_quake_shortage"] = state.turn_index + 60
	if state.trade_autopilot_tier == 2:
		_apply_incident_choice_internal(state, inc, 1, events, true)
	else:
		state.trade_incidents.append(inc)
		events.append({"type": "trade_incident", "tier": 2, "room": "factory", "incident_id": String(inc["id"]), "title": String(inc["title"]), "text": String(inc["body"])})


static func resolve_trade_incident(state: GameState, incident_id: String, choice_idx: int) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态无效。"}
	var target_idx: int = -1
	for i in range(state.trade_incidents.size()):
		if String((state.trade_incidents[i] as Dictionary).get("id", "")) == incident_id:
			target_idx = i
			break
	if target_idx < 0:
		return {"ok": false, "msg": "该突发事件已结案。"}
	var inc: Dictionary = state.trade_incidents[target_idx] as Dictionary
	state.trade_incidents.remove_at(target_idx)
	var evs: Array = []
	var msg: String = _apply_incident_choice_internal(state, inc, choice_idx, evs, false)
	return {"ok": true, "msg": msg, "events": evs}


static func _find_batch(state: GameState, batch_id: int) -> Dictionary:
	for b_v in state.trade_batches:
		if int((b_v as Dictionary).get("id", -1)) == batch_id:
			return b_v as Dictionary
	return {}


static func _apply_incident_choice_internal(state: GameState, inc: Dictionary, choice_idx: int, events: Array, is_auto: bool) -> String:
	var kind: String = String(inc.get("kind", ""))
	var bid: int = int(inc.get("batch_id", -1))
	var batch: Dictionary = _find_batch(state, bid)
	var nid: String = String(inc.get("node_id", "hk_sz"))
	var nd: Dictionary = ensure_nodes(state).get(nid, {}) as Dictionary
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var v_cost: int = int(batch.get("cost_value", 10000))
	var p_nm: String = String(batch.get("product_name", "产品"))
	var close_line: String = "突发处置完成。"

	match kind:
		"inc_v37_typhoon_hk_divert":
			if choice_idx == 1:
				var fee_b: int = roundi(float(v_cost) * 0.03)
				var broken: int = maxi(1, roundi(float(int(batch.get("qty", 10))) * 0.01))
				state.cash -= fee_b
				state.record_ledger("operating_expense", fee_b)
				batch["broken_qty"] = int(batch.get("broken_qty", 0)) + broken
				close_line = "《%s》从南边港口转驳上岸，碎了 %d 件，其余按期到港。" % [p_nm, broken]
			elif choice_idx == 2:
				var fee_c: int = roundi(float(v_cost) * 0.08 + 3500.0 * ops_m)
				state.cash -= fee_c
				state.record_ledger("operating_expense", fee_c)
				close_line = "先飞的那一半已经上架，船上那一半按航期推进。"
			else:
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 1
				close_line = "台风过境，《%s》随原船靠港，晚到一个月。" % p_nm
		"inc_v37_na_port_congestion":
			if choice_idx == 1:
				var fee_n: int = roundi(float(v_cost) * 0.05)
				state.cash -= fee_n
				state.record_ledger("operating_expense", fee_n)
				batch["broken_qty"] = int(batch.get("broken_qty", 0)) + maxi(0, roundi(float(int(batch.get("qty", 10))) * 0.005))
				close_line = "货从北边港口上了卡车，按期送到老汤的仓库。"
			elif choice_idx == 2:
				var sub_n: int = roundi(1500.0 * ops_m)
				state.cash -= sub_n
				state.record_ledger("operating_expense", sub_n)
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 1
				close_line = "老汤收了补贴，柜台上先摆了样机，等货的客户登记了一本。"
			else:
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 1
				nd["mu_penalty_until"] = state.turn_index + 3
				close_line = "码头复工，《%s》晚了一个月上架。老汤说，柜台空了三个礼拜。" % p_nm
		"inc_v37_eu_origin_cert_date":
			if choice_idx == 1:
				var pay_e: int = roundi(float(v_cost) * 0.04)
				state.cash -= pay_e
				state.record_ledger("operating_expense", pay_e)
				state.trade_pending_refunds.append({"due_turn": state.turn_index + 6, "amount": roundi(float(pay_e) * 0.70), "label": "鹿特丹海关"})
				close_line = "货已清关上架，补缴的关税记在应收退税里。"
			elif choice_idx == 2:
				var fee_spec: int = roundi(1200.0 * ops_m)
				state.cash -= fee_spec
				state.record_ledger("operating_expense", fee_spec)
				nd["eu_cert_disc_until"] = state.turn_index + 12
				close_line = "合规专员当天补完了件。她给小葛留了一份填单样本。"
			else:
				var fee_wh: int = roundi(600.0 * ops_m)
				state.cash -= fee_wh
				state.record_ledger("operating_expense", fee_wh)
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 1
				close_line = "更正证书下来了，《%s》在保税区多住了一个月。小葛把单证核对表贴在了自己显示器边上。" % p_nm
		"inc_v37_us_chip_control_return":
			if choice_idx == 1:
				var fee_chg: int = roundi(float(v_cost) * 0.06)
				state.cash -= fee_chg
				state.record_ledger("operating_expense", fee_chg)
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 2
				batch["chip_immune_after"] = true
				close_line = "换芯版《%s》重新报关放行。厂长说，这一版以后就是标准版。" % p_nm
			elif choice_idx == 2:
				var fee_lic: int = roundi(1500.0 * ops_m)
				state.cash -= fee_lic
				state.record_ledger("operating_expense", fee_lic)
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 2
				close_line = "出口许可申请已递交，货物暂存保税仓等待批复。"
			else:
				var fee_ret: int = roundi(float(v_cost) * 0.04)
				state.cash -= fee_ret
				state.record_ledger("operating_expense", fee_ret)
				batch["redirect_domestic"] = true
				close_line = "《%s》运回了国内仓库，进了下个月的国内铺货单。" % p_nm
		"inc_v37_q4_peak_surcharge":
			if choice_idx == 0:
				var add_f: int = roundi(float(int(batch.get("freight_cost", 1000))) * 0.60)
				state.cash -= add_f
				state.record_ledger("operating_expense", add_f)
				close_line = "加了价的那批货赶上了旺季，北美仓库报来出货单。"
			elif choice_idx == 2:
				var air_h: int = roundi(float(v_cost) * 0.08)
				state.cash -= air_h
				state.record_ledger("operating_expense", air_h)
				close_line = "空运那一半赶上了节日，海运那一半下个月到。"
			else:
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 1
				batch["force_no_q4"] = true
				close_line = "《%s》排上了下一班船，到港时旺季已过，按平价上架。" % p_nm
		"inc_v37_ocean_route_detour":
			if choice_idx == 1 and (state.year * 100 + state.month) >= 201103:
				var rail_f: int = roundi(float(v_cost) * 0.05)
				state.cash -= rail_f
				state.record_ledger("operating_expense", rail_f)
				close_line = "班列准点到站，这批货按期上架。"
			elif choice_idx >= 1:
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 1
				close_line = "《%s》回了仓库，下个月重新排船。" % p_nm
			else:
				var det_f: int = roundi(float(int(batch.get("freight_cost", 1000))) * 0.35)
				state.cash -= det_f
				state.record_ledger("operating_expense", det_f)
				batch["eta_turn"] = int(batch.get("eta_turn", state.turn_index)) + 1
				close_line = "船绕过好望角，《%s》晚了一个月到欧洲。" % p_nm
		"inc_v37_jpkr_quake_shortage":
			if choice_idx == 0:
				var lock_f: int = roundi(18000.0 * ops_m)
				state.cash -= lock_f
				state.record_ledger("operating_expense", lock_f)
				close_line = "三个月的料锁定了，产线照常开。"
			elif choice_idx == 2:
				var alt_f: int = roundi(6000.0 * ops_m)
				state.cash -= alt_f
				state.record_ledger("operating_expense", alt_f)
				state.trade_jpkr_alt_until = state.turn_index + 3
				close_line = "替代料到了。质检组把抽检比例提到了一成。"
			else:
				state.trade_jpkr_quake_until = state.turn_index + 3
				close_line = "减产三个月，那边的工厂陆续复工了。"

	var prefix: String = "（自动稳妥处理）" if is_auto else ""
	events.append({"type": "trade_notice", "tier": 1, "room": "sales", "title": String(inc.get("title", "贸易结案")), "text": prefix + close_line})
	return close_line
