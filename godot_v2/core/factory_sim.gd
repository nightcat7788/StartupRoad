class_name FactorySim
extends RefCounted

# 中关村生产工厂核心模拟：自有硬件低成本量产排产 + 承接中关村外部硬件代工（OEM）订单赚钱

const OEM_TEMPLATES_80S: Array = [
	{"name": "双排汉卡电路板焊接代工", "cat": 11, "units": 140, "fee": 95},
	{"name": "360K/720K 软驱外壳与组装", "cat": 8, "units": 160, "fee": 88},
	{"name": "针式打印机机械走纸组件", "cat": 7, "units": 120, "fee": 125},
	{"name": "8088/286 兼容机主板贴片", "cat": 15, "units": 180, "fee": 115},
]

const OEM_TEMPLATES_90S: Array = [
	{"name": "SVGA 加速显卡板卡代工", "cat": 9, "units": 200, "fee": 135},
	{"name": "4X/8X 光驱整机装配线", "cat": 13, "units": 220, "fee": 120},
	{"name": "586 兼容机机箱主板集成", "cat": 15, "units": 240, "fee": 150},
	{"name": "高速通讯 Modem 调制器代工", "cat": 12, "units": 180, "fee": 140},
]

const OEM_TEMPLATES_00S: Array = [
	{"name": "17寸液晶显示模组精密装配", "cat": 7, "units": 240, "fee": 280},
	{"name": "DVD/刻录光驱高速主轴装配", "cat": 13, "units": 260, "fee": 240},
	{"name": "企业级宽带路由与网卡主板贴片", "cat": 10, "units": 220, "fee": 310},
	{"name": "轻薄笔记本主板精密 SMT 产线", "cat": 15, "units": 200, "fee": 360},
]

const OEM_TEMPLATES_10S: Array = [
	{"name": "国产智能手机主板 SMT 精密贴片", "cat": 18, "units": 300, "fee": 460},
	{"name": "高速 SATA/NVMe 固态硬盘封测线", "cat": 13, "units": 280, "fee": 420},
	{"name": "数据中心云服务器机箱背板集成", "cat": 15, "units": 240, "fee": 540},
	{"name": "智能穿戴与无线蓝牙模组组装", "cat": 7, "units": 320, "fee": 380},
]

const OEM_TEMPLATES_20S: Array = [
	{"name": "国产旗舰手机整机精密总装线", "cat": 18, "units": 320, "fee": 680},
	{"name": "AI 算力加速卡液冷散热与板卡代工", "cat": 20, "units": 240, "fee": 980},
	{"name": "自主架构国产服务器主板测试线", "cat": 16, "units": 260, "fee": 820},
	{"name": "企业级 PCIe 5.0 固态存储封装线", "cat": 13, "units": 280, "fee": 720},
]


# 外部合作代工厂目录（前期无自有工厂时可直接委托生产，后期自建工厂仍享 15%~36% 降本与 OEM 接单优势）
const EXTERNAL_FOUNDRIES: Array = [
	{"id": "haidian_coop", "name": "海淀联营无线电代工厂", "min_year": 1984, "min_rep": 0, "cost_mult": 1.20, "base_cap": 120, "batch_small": 40, "batch_large": 80, "desc": "零门槛小批试产 · 随接随做"},
	{"id": "jingjin_smt", "name": "京津电子精密装配厂", "min_year": 1984, "min_rep": 20, "cost_mult": 1.14, "base_cap": 220, "batch_small": 60, "batch_large": 120, "desc": "声望≥20 · 规模装配比外协省6%"},
	{"id": "huanan_oem", "name": "华南精密电子代工集团", "min_year": 1994, "min_rep": 38, "cost_mult": 1.08, "base_cap": 360, "batch_small": 100, "batch_large": 200, "desc": "1994+ SMT 大厂 · 高产低溢价"},
	{"id": "wafer_pack", "name": "晶圆智造先进封测联盟", "min_year": 2010, "min_rep": 55, "cost_mult": 1.05, "base_cap": 520, "batch_small": 150, "batch_large": 300, "desc": "2010+ 尖端产线 · 支撑爆款走量"},
]


# v3.7 自有工厂工艺良率（Lv0 -> Lv3）：成本 -4%/级（封顶 -12%，守 0.50 底线）、品质天花板 +1/级、隐患增速 -15%/级
const YIELD_UPGRADE_BASES: Array[int] = [80000, 220000, 520000]
const YIELD_LABELS: Array[String] = ["Lv.0 常规工艺", "Lv.1 精密质检", "Lv.2 自动化产线", "Lv.3 零缺陷标杆"]


static func yield_cost_discount(state: GameState) -> float:
	if state == null or EstateSim.total_factory_capacity(state) <= 0:
		return 0.0
	return minf(0.12, float(clampi(state.factory_yield_level, 0, 3)) * 0.04)


static func yield_quality_bonus(state: GameState) -> int:
	if state == null or EstateSim.total_factory_capacity(state) <= 0:
		return 0
	return clampi(state.factory_yield_level, 0, 3)


static func yield_bug_growth_mult(state: GameState) -> float:
	if state == null or EstateSim.total_factory_capacity(state) <= 0:
		return 1.0
	return maxf(0.55, 1.0 - float(clampi(state.factory_yield_level, 0, 3)) * 0.15)


static func factory_yield_info(state: GameState) -> Dictionary:
	var lv: int = clampi(state.factory_yield_level, 0, 3) if state != null else 0
	var has_fac: bool = state != null and EstateSim.total_factory_capacity(state) > 0
	var next_cost: int = 0
	if lv < 3 and state != null:
		var base_c: float = float(YIELD_UPGRADE_BASES[lv]) * EstateSim.era_construction_mult(state.year)
		if lv >= 1 and state.rd_tech_platforms.has("smt_yield"):
			base_c *= 0.85
		if bool(state.story_flags.get("fx_reform_yield", false)):
			base_c *= 0.85
		if bool(state.story_flags.get("v38_module_discount", false)):
			base_c *= 0.92
		next_cost = maxi(20000, int(round(base_c / 1000.0)) * 1000)
	return {
		"level": lv,
		"max_level": 3,
		"label": YIELD_LABELS[lv],
		"has_factory": has_fac,
		"cost_disc_pct": int(round(yield_cost_discount(state) * 100.0)),
		"quality_bonus": yield_quality_bonus(state),
		"bug_cut_pct": lv * 15,
		"next_cost": next_cost,
		"can_upgrade": has_fac and lv < 3 and state != null and state.cash >= next_cost,
	}


static func upgrade_factory_yield(state: GameState) -> Dictionary:
	var info: Dictionary = factory_yield_info(state)
	if not bool(info["has_factory"]):
		return {"ok": false, "msg": "请先在地图租建自有生产工厂，再升级工艺良率。"}
	var lv: int = int(info["level"])
	if lv >= 3:
		return {"ok": false, "msg": "自有工厂工艺良率已达最高 Lv.3。"}
	var cost: int = int(info["next_cost"])
	if state.cash < cost:
		return {"ok": false, "msg": "升级至 %s 需设备改造费 %s，现金不足。" % [YIELD_LABELS[lv + 1], ThemeFactory.fmt_compact_money(cost)]}
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	state.factory_yield_level = lv + 1
	state.add_reputation(2)
	state.add_chronicle("工艺升级", "自有工厂工艺良率升至【%s】（投入 %s），单件成本再降 4%%、硬件隐患增速降 15%%。" % [YIELD_LABELS[lv + 1], ThemeFactory.fmt_compact_money(cost)])
	return {"ok": true, "level": lv + 1, "cost": cost, "msg": "自有工厂已升级至【%s】（支出 %s）。" % [YIELD_LABELS[lv + 1], ThemeFactory.fmt_compact_money(cost)]}


static func odm_reserved_capacity(state: GameState) -> int:
	if state == null or state.global_odm_active.is_empty():
		return 0
	var reserved: int = 0
	for act_v in state.global_odm_active:
		if int((act_v as Dictionary).get("last_settled_turn", -1)) != state.turn_index:
			reserved += maxi(0, int(act_v.get("monthly_units", 0)))
	return reserved


static func raw_available_capacity(state: GameState) -> int:
	var base_cap: int = EstateSim.total_factory_capacity(state)
	if state != null and state.trade_jpkr_quake_until > state.turn_index:
		base_cap = int(round(float(base_cap) * 0.80))
	return maxi(0, base_cap - (state.factory_used_this_month if state != null else 0))


static func available_capacity(state: GameState) -> int:
	# 扣除本月已排产与在约跨境 ODM 预留产能，避免自动补货/一键 OEM 挤占导致月末 ODM 违约
	return maxi(0, raw_available_capacity(state) - odm_reserved_capacity(state))


static func external_foundries_for_state(state: GameState) -> Array:
	var yr: int = state.year if state != null else 1984
	var rep: int = state.reputation if state != null else 0
	var cap_s: float = EstateSim.era_factory_capacity_scale(yr) if state != null else 1.0
	var used_by: Dictionary = state.outsource_used_by_foundry if state != null else {}
	var pool_cap: int = shared_outsource_pool_cap(state)
	var pool_used: int = state.outsource_used_this_month if state != null else 0
	var out: Array = []
	for f in _foundry_base_rows(yr, rep, cap_s):
		var m_cap: int = int(f["monthly_cap"])
		var req_rep: int = int(f["min_rep"])
		# 该厂本月自身已接单量（按厂分账，真实反映"这家厂这个月还能接多少"）
		var f_used: int = int(used_by.get(String(f["id"]), 0))
		# 两层限制同时成立：① 该厂自身产能上限 ② 共享总池上限（最高已解锁档月产能）
		var own_rem: int = maxi(0, m_cap - f_used)
		var pool_rem: int = maxi(0, pool_cap - pool_used)
		out.append({
			"id": String(f["id"]),
			"name": String(f["name"]),
			"min_year": int(f["min_year"]),
			"min_rep": req_rep,
			"unlocked": rep >= req_rep,
			"cost_mult": float(f["cost_mult"]),
			"markup_pct": int(round((float(f["cost_mult"]) - 1.0) * 100.0)),
			"monthly_cap": m_cap,
			"used_this_month": f_used,
			"remaining_cap": mini(own_rem, pool_rem),
			"own_remaining_cap": own_rem,
			"pool_remaining_cap": pool_rem,
			"batch_small": int(f["batch_small"]),
			"batch_large": int(f["batch_large"]),
			"desc": String(f["desc"]),
		})
	return out


# 代工厂基础行（年代/声望/年代缩放后的产能与批量），不含任何配额状态
static func _foundry_base_rows(yr: int, rep: int, cap_s: float) -> Array:
	var out: Array = []
	for f in EXTERNAL_FOUNDRIES:
		if yr < int(f["min_year"]):
			continue
		var m_cap: int = maxi(int(f["base_cap"]), int(round(float(int(f["base_cap"])) * cap_s / 10.0)) * 10)
		var b_s: int = maxi(int(f["batch_small"]), int(round(float(int(f["batch_small"])) * cap_s / 10.0)) * 10)
		var b_l: int = mini(m_cap, maxi(int(f["batch_large"]), int(round(float(int(f["batch_large"])) * cap_s / 10.0)) * 10))
		out.append({
			"id": String(f["id"]),
			"name": String(f["name"]),
			"min_year": int(f["min_year"]),
			"min_rep": int(f["min_rep"]),
			"unlocked": rep >= int(f["min_rep"]),
			"cost_mult": float(f["cost_mult"]),
			"monthly_cap": m_cap,
			"batch_small": b_s,
			"batch_large": b_l,
			"desc": String(f["desc"]),
		})
	return out


# 共享外协总池月产能上限：取当前已解锁（年代与声望均满足）的最高档代工厂产能。
# 理由：代工厂价格严格递减、产能严格递增，若各厂配额完全独立，玩家永远只用最便宜那家，
# 档位选择退化为伪选择；共享池才让"用满就得换厂或等下月"成为真实决策。
static func shared_outsource_pool_cap(state: GameState) -> int:
	var yr: int = state.year if state != null else 1984
	var rep: int = state.reputation if state != null else 0
	var cap_s: float = EstateSim.era_factory_capacity_scale(yr) if state != null else 1.0
	var best_cap: int = 0
	for f in _foundry_base_rows(yr, rep, cap_s):
		if bool(f["unlocked"]):
			best_cap = maxi(best_cap, int(f["monthly_cap"]))
	return best_cap


static func resolve_external_foundry(state: GameState, foundry_id: String = "") -> Dictionary:
	var list: Array = external_foundries_for_state(state)
	if not foundry_id.is_empty():
		for f in list:
			if String(f["id"]) == foundry_id and bool(f["unlocked"]):
				return f
	var best: Dictionary = {}
	for f in list:
		if bool(f["unlocked"]):
			best = f
	return best


static func foundry_unit_cost(state: GameState, prod: Dictionary, foundry_id: String = "", fab_override: float = -1.0) -> Dictionary:
	var f: Dictionary = resolve_external_foundry(state, foundry_id)
	var mult: float = float(f.get("cost_mult", 1.20))
	var leg_hw_disc: float = 0.0
	for m in state.staff:
		if String(m.get("room", "")) == "lab":
			leg_hw_disc = maxf(leg_hw_disc, float(TalentSim.legend_trait_bonus(m, "hardware").get("hw_cost_discount", 0.0)))
	var plat_hw_disc: float = float(OperationsSim.tech_platform_bonuses(state, "hardware").get("hw_cost_disc", 0.0))
	var src_hw_disc: float = GlobalTradeSim.active_sourcing_discount(state, false)
	var cto_hw_disc: float = float(TalentSim.executive_bonus_summary(state).get("hw_cost_discount", 0.0)) + (fab_override if fab_override >= 0.0 else IndustrySim.wonder_hw_discount(state))
	var cur_hw_m: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("hw_cost_mult", 1.0))
	var applied_hw_m: float = maxf(0.5, float(prod.get("hw_cost_mult_applied", 1.0)))
	var hw_doc_ratio: float = cur_hw_m / applied_hw_m
	var bld_disc: float = float(DomesticSimExt.building_synergy(state).get("outsource_disc", 0.0))
	var mod_disc: float = 0.05 if bool(state.story_flags.get("v38_module_discount", false)) else 0.0
	var noah_disc_f: float = float(TalentSim.team_sv_perks(state).get("compute_chip_cost_disc", 0.0)) if (state.year >= 2020 and int(prod.get("category_id", -1)) in [16, 20]) else 0.0
	var sc_p: Dictionary = DomesticSimExt.supply_chain_pressure(state, int(prod.get("category_id", -1)))
	# 外部代工折扣下限锁在 0.68（高于自有工厂下限 0.50），再叠加 2018-2023 供应链自主大考成本压力
	mult = maxf(0.68, (mult - leg_hw_disc - plat_hw_disc - src_hw_disc - cto_hw_disc - bld_disc - mod_disc - noah_disc_f) * hw_doc_ratio) * float(sc_p.get("cost_mult", 1.0))
	var unit_c: int = maxi(40, int(round(float(int(prod.get("unit_cost", 100))) * mult)))
	return {"unit_cost": unit_c, "mult": mult, "foundry": f}


static func commission_external_foundry(state: GameState, prod_id: int, foundry_id: String, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "委托代工数量必须大于 0。"}
	var f_match: Dictionary = {}
	for f in external_foundries_for_state(state):
		if String(f["id"]) == foundry_id:
			f_match = f
			break
	if f_match.is_empty():
		return {"ok": false, "msg": "当前年代尚无该外部代工厂可选。"}
	if not bool(f_match["unlocked"]):
		return {"ok": false, "msg": "【%s】需要公司声望达到 %d 方可承接委托（当前声望 %d）。" % [String(f_match["name"]), int(f_match["min_rep"]), state.reputation]}
	var rem_cap: int = int(f_match["remaining_cap"])
	if rem_cap <= 0:
		var own_rem_n: int = int(f_match.get("own_remaining_cap", 0))
		var pool_rem_n: int = int(f_match.get("pool_remaining_cap", 0))
		var why: String = ""
		if own_rem_n <= 0:
			why = "【%s】本月自身产能（%d 台/月）已接满" % [String(f_match["name"]), int(f_match["monthly_cap"])]
		else:
			why = "本月外协总产能（%d 台）已用尽" % shared_outsource_pool_cap(state)
		return {"ok": false, "msg": "%s，可切换更高档代工厂、下月再委产或自建工厂！" % why}
	var eff_qty: int = mini(qty, mini(int(f_match["batch_large"]), rem_cap))
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		if String(p.get("kind", "software")) != "hardware":
			return {"ok": false, "msg": "【%s】属于软件产品，请在【卖场】直接压盘分发，无需硬件代工。" % String(p.get("name", ""))}
		var cinfo: Dictionary = foundry_unit_cost(state, p, foundry_id)
		var unit_c: int = int(cinfo["unit_cost"])
		var total_c: int = unit_c * eff_qty
		if state.cash < total_c:
			return {"ok": false, "msg": "委托【%s】代工 %d 台需 ¥%d，现金不足。" % [String(f_match["name"]), eff_qty, total_c]}
		state.cash -= total_c
		state.outsource_used_this_month += eff_qty
		# 按厂分账：记录该厂本月已接单量，使"这家厂这个月还能接多少"成为真实数字
		var fid: String = String(f_match["id"])
		state.outsource_used_by_foundry[fid] = int(state.outsource_used_by_foundry.get(fid, 0)) + eff_qty
		GameState.add_stock_with_cost(p, false, eff_qty, total_c)
		state.record_ledger("inventory_purchase", total_c)
		return {
			"ok": true,
			"msg": "已委托【%s】代工【%s】×%d 台（单价 ¥%d，总成本 ¥%d，当前库存 %d 台）！" % [
				String(f_match["name"]), String(p["name"]), eff_qty, unit_c, total_c, int(p["stock"])
			],
			"cost": total_c,
			"qty": eff_qty,
		}
	return {"ok": false, "msg": "未找到该自研硬件产品。"}


static func spawn_monthly_oem_contracts(state: GameState, _data: DataLoader, rng: RandomNumberGenerator) -> void:
	state.oem_contracts.clear()
	var pool: Array = OEM_TEMPLATES_80S
	if state.year >= 2018:
		pool = OEM_TEMPLATES_20S
	elif state.year >= 2009:
		pool = OEM_TEMPLATES_10S
	elif state.year >= 2000:
		pool = OEM_TEMPLATES_00S
	elif state.year >= 1993:
		pool = OEM_TEMPLATES_90S
	var used_idx: Dictionary = {}
	var target_n: int = mini(3, pool.size())
	var attempts: int = 0
	while state.oem_contracts.size() < target_n and attempts < 16:
		attempts += 1
		var pi: int = rng.randi_range(0, pool.size() - 1)
		if used_idx.has(pi):
			continue
		used_idx[pi] = true
		var tmpl: Dictionary = pool[pi]
		var client: String = "海淀机电研究所"
		var act_rvs: Array = RivalAiSim.active_rivals(state)
		if not act_rvs.is_empty():
			client = String(act_rvs[rng.randi_range(0, act_rvs.size() - 1)]["name"])
		var cap_scale: float = EstateSim.era_factory_capacity_scale(state.year)
		var units: int = int(round(float(int(tmpl["units"])) * cap_scale * rng.randf_range(0.85, 1.25) / 10.0)) * 10
		var gross_fee: int = int(round(float(int(tmpl["fee"])) * rng.randf_range(0.92, 1.16)))
		var gross_total: int = units * gross_fee
		# 硬件 OEM 净利率回归真实代工水平（约 24%，防首月租厂靠 45% 暴利碾压主业），叠加实业流派 oem_profit_mult
		var oem_m: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("oem_profit_mult", 1.0))
		var mat_cost: int = int(round(float(gross_total) * 0.76))
		var base_profit: int = maxi(1500, gross_total - mat_cost)
		var profit: int = maxi(1500, int(round(float(base_profit) * oem_m)))
		var eff_gross: int = mat_cost + profit
		state.oem_contracts.append({
			"id": state.next_oem_id,
			"client_name": client,
			"item_name": String(tmpl["name"]),
			"category_id": int(tmpl["cat"]),
			"units": units,
			"fee_per_unit": gross_fee,
			"gross_total": eff_gross,
			"material_cost": mat_cost,
			"total_profit": profit,
			"oem_mult_applied": oem_m,
			"rep_gain": 1,
		})
		state.next_oem_id += 1


static func accept_oem_contract(state: GameState, contract_id: int) -> Dictionary:
	var total_cap: int = EstateSim.total_factory_capacity(state)
	if total_cap <= 0:
		return {"ok": false, "msg": "您尚未在中关村工业制造基地开设【生产工厂】，请先在【地图】租建工厂！"}
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var lab_cnt_f: int = int(lab_info.get("count", 0))
	if lab_cnt_f <= 0:
		return {"ok": false, "msg": "硬件 OEM 代工至少需要 1 名工程技术人员（研发室）把关品控与工艺，请先招募技术人员！"}
	for i in range(state.oem_contracts.size()):
		var c: Dictionary = state.oem_contracts[i]
		if int(c.get("id", -1)) != contract_id:
			continue
		var units: int = int(c.get("units", 100))
		var avail: int = available_capacity(state)
		if avail < units:
			return {"ok": false, "msg": "本月工厂空闲产能不足（需 %d / 仅剩 %d 台），请扩建工厂或下月再接！" % [units, avail]}
		# 按研发工程师人数限制月度 OEM 品控承载力（每名工程师把关 350*era_scale 台；1986 前早期最多月承接 2 单防首月滚雪球）
		var qc_cap_per_eng: int = maxi(350, int(round(350.0 * EstateSim.era_factory_capacity_scale(state.year))))
		var qc_total_cap: int = lab_cnt_f * qc_cap_per_eng
		if state.factory_used_this_month + odm_reserved_capacity(state) + units > qc_total_cap:
			return {"ok": false, "msg": "当前研发室工程品控承载上限为 %d 台/月（%d 名工程师 × %d 台），请先增聘研发人员再扩接代工！" % [qc_total_cap, lab_cnt_f, qc_cap_per_eng]}
		var cur_oem_m: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("oem_profit_mult", 1.0))
		var applied_oem_m: float = maxf(0.1, float(c.get("oem_mult_applied", 1.0)))
		var base_p: int = int(c.get("total_profit", 0))
		var profit: int = maxi(1, int(round(float(base_p) * (cur_oem_m / applied_oem_m)))) if absf(cur_oem_m - applied_oem_m) > 0.001 else base_p
		var mat_cost: int = int(c.get("material_cost", maxi(0, int(c.get("gross_total", profit)) - base_p)))
		var gross_total: int = mat_cost + profit
		# 每月通过 OEM 代工最多累积 +1 声望（首单生效），避免单月接 3 单高速刷满声望
		var rep_g: int = int(c.get("rep_gain", 1)) if state.factory_used_this_month == 0 else 0
		state.factory_used_this_month += units
		state.cash += profit
		state.total_revenue += gross_total
		state.total_oem_profit += profit
		state.record_ledger("other_operating_rev", gross_total)
		if mat_cost > 0:
			state.record_ledger("operating_expense", mat_cost)
		if rep_g > 0:
			state.add_reputation(rep_g)
		state.oem_contracts.remove_at(i)
		var rep_txt: String = "，声望 %s" % GameState.fmt_rep_delta(state.rep_last_delta) if rep_g > 0 else ""
		return {
			"ok": true,
			"msg": "工厂圆满完成 %s【%s】×%d 代工，净赚加工费 ¥%d%s！" % [String(c["client_name"]), String(c["item_name"]), units, profit, rep_txt],
			"profit": profit,
		}
	return {"ok": false, "msg": "该代工委托已被其他厂商接走。"}


static func accept_best_oem_fill(state: GameState) -> Dictionary:
	var total_cap: int = EstateSim.total_factory_capacity(state)
	if total_cap <= 0:
		return {"ok": false, "msg": "请先在【地图】租建【生产工厂】！"}
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	if int(lab_info.get("count", 0)) <= 0:
		return {"ok": false, "msg": "硬件 OEM 代工至少需要 1 名研发技术人员把关品控。"}
	var sorted_c: Array = state.oem_contracts.duplicate()
	sorted_c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: float = float(int(a.get("total_profit", 0))) / maxf(1.0, float(int(a.get("units", 100))))
		var rb: float = float(int(b.get("total_profit", 0))) / maxf(1.0, float(int(b.get("units", 100))))
		return ra > rb
	)
	var done_n: int = 0
	var total_p: int = 0
	for c in sorted_c:
		if available_capacity(state) >= int(c.get("units", 100)):
			var res: Dictionary = accept_oem_contract(state, int(c.get("id", -1)))
			if bool(res.get("ok", false)):
				done_n += 1
				total_p += int(res.get("profit", 0))
	if done_n <= 0:
		return {"ok": false, "msg": "本月工厂空闲产能（剩 %d 台）已不足以承接剩余 OEM 委托。" % available_capacity(state)}
	return {"ok": true, "msg": "一键排满产线：已承接 %d 笔高利 OEM 代工，合计净赚 ¥%d！" % [done_n, total_p], "profit": total_p}


static func produce_own_hardware(state: GameState, prod_id: int, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "排产数量必须大于 0。"}
	var total_cap: int = EstateSim.total_factory_capacity(state)
	var avail: int = available_capacity(state)
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		if String(p.get("kind", "software")) != "hardware":
			return {"ok": false, "msg": "【%s】属于软件产品，请在【卖场】直接压盘分发，无需占用硬件工厂产线。" % String(p.get("name", ""))}
		var sc_cap: Dictionary = DomesticSimExt.supply_chain_pressure(state, int(p.get("category_id", -1)))
		var eff_avail: int = int(round(float(avail) * float(sc_cap.get("cap_mult", 1.0))))
		if total_cap > 0 and eff_avail < qty:
			var sc_note: String = "（2018-2023 供应链限产 %.0f%%，点亮「自主芯片/先进封装」可免疫）" % [float(sc_cap.get("cap_mult", 1.0)) * 100.0] if bool(sc_cap.get("active", false)) else ""
			return {"ok": false, "msg": "本月自有工厂可用产能不足（需 %d / 剩 %d 台）%s，可调小批量或扩建工厂。" % [qty, eff_avail, sc_note]}
		return OperationsSim.restock_own_product(state, prod_id, qty)
	return {"ok": false, "msg": "未找到该自研产品。"}
