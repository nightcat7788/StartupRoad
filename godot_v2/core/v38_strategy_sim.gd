class_name V38StrategySim
extends RefCounted

const OperatingReview := preload("res://core/operating_review.gd")

# 《创业之路》v3.8.0 战略统御、产品微迭代（SP）与跨境 ODM 全球代工核心模拟

const MANDATE_ORDER: Array[String] = [
	"balanced",
	"cash_discipline",
	"rd_surge",
	"global_blitz",
	"capital_steward",
]

const MANDATE_DEFS: Dictionary = {
	"balanced": {
		"id": "balanced",
		"title": "均衡稳健",
		"short_tag": "均衡基准",
		"icon_key": "mandate_balanced",
		"pros_text": "各项经营参数保持 1.00× 标准基线，兼顾稳健成长与零额外成本。",
		"cons_text": "无特定战略倾斜增益。",
		"modifiers": {
			"ga_mult": 1.00,
			"rd_speed_mult": 1.00,
			"bug_growth_mult": 1.00,
			"patent_val_mult": 1.00,
			"payroll_mult": 1.00,
			"export_sat_mult": 1.00,
			"q4_extra_bonus": 0.00,
			"overseas_fee_add": 0.00,
			"store_load_mult": 1.00,
			"trust_qtr_bonus": 0,
			"trust_mo_bonus": 0,
			"buyback_eff_mult": 1.00,
			"short_drop_mult": 1.00,
			"retail_hype_mult": 1.00,
		},
	},
	"cash_discipline": {
		"id": "cash_discipline",
		"title": "现金筑底",
		"short_tag": "稳现金",
		"icon_key": "mandate_cash",
		"pros_text": "扩张管理费率 ×0.88 · 基层人效 +0.06 · 透支月息 ×0.85 · 季末机构信任 +2。",
		"cons_text": "自研项目与科技树推进速度 ×0.92（放缓 8%）。",
		"modifiers": {
			"ga_mult": 0.88,
			"rd_speed_mult": 0.92,
			"bug_growth_mult": 1.00,
			"patent_val_mult": 1.00,
			"payroll_mult": 1.00,
			"export_sat_mult": 1.00,
			"q4_extra_bonus": 0.00,
			"overseas_fee_add": 0.00,
			"store_load_mult": 1.00,
			"trust_qtr_bonus": 2,
			"trust_mo_bonus": 0,
			"buyback_eff_mult": 1.00,
			"short_drop_mult": 1.00,
			"retail_hype_mult": 1.00,
		},
	},
	"rd_surge": {
		"id": "rd_surge",
		"title": "技术攻坚",
		"short_tag": "强研发",
		"icon_key": "mandate_rd",
		"pros_text": "自研与科技树进度 ×1.14 · 研发隐患增速 -15% · 专利估值 ×1.10。",
		"cons_text": "研发室与基层运营人工月薪 +10%。",
		"modifiers": {
			"ga_mult": 1.00,
			"rd_speed_mult": 1.14,
			"bug_growth_mult": 0.85,
			"patent_val_mult": 1.10,
			"payroll_mult": 1.10,
			"export_sat_mult": 1.00,
			"q4_extra_bonus": 0.00,
			"overseas_fee_add": 0.00,
			"store_load_mult": 1.00,
			"trust_qtr_bonus": 0,
			"trust_mo_bonus": 0,
			"buyback_eff_mult": 1.00,
			"short_drop_mult": 1.00,
			"retail_hype_mult": 1.00,
		},
	},
	"global_blitz": {
		"id": "global_blitz",
		"title": "全球抢滩",
		"short_tag": "拓海外",
		"icon_key": "mandate_global",
		"pros_text": "海外节点吸纳上限 ×1.12 · Q4 与首发窗溢价额外 +8%。",
		"cons_text": "海外渠道营销费率 +2pp · 国内实体门店负载 +6%。",
		"modifiers": {
			"ga_mult": 1.00,
			"rd_speed_mult": 1.00,
			"bug_growth_mult": 1.00,
			"patent_val_mult": 1.00,
			"payroll_mult": 1.00,
			"export_sat_mult": 1.12,
			"q4_extra_bonus": 0.08,
			"overseas_fee_add": 0.02,
			"store_load_mult": 1.06,
			"trust_qtr_bonus": 0,
			"trust_mo_bonus": 0,
			"buyback_eff_mult": 1.00,
			"short_drop_mult": 1.00,
			"retail_hype_mult": 1.00,
		},
	},
	"capital_steward": {
		"id": "capital_steward",
		"title": "市值护航",
		"short_tag": "护市值",
		"icon_key": "mandate_capital",
		"pros_text": "机构信任月恢复 +2（上限提至 80）· 回购压制 +12% · 做空首发跌幅 -20%。",
		"cons_text": "本土终端零售热度增速 -6%。",
		"modifiers": {
			"ga_mult": 1.00,
			"rd_speed_mult": 1.00,
			"bug_growth_mult": 1.00,
			"patent_val_mult": 1.00,
			"payroll_mult": 1.00,
			"export_sat_mult": 1.00,
			"q4_extra_bonus": 0.00,
			"overseas_fee_add": 0.00,
			"store_load_mult": 1.00,
			"trust_qtr_bonus": 0,
			"trust_mo_bonus": 2,
			"buyback_eff_mult": 1.12,
			"short_drop_mult": 0.80,
			"retail_hype_mult": 0.94,
		},
	},
}

const SP_COOLDOWN_MONTHS: int = 6
const SP_LIFE_STEP: int = 4
const SP_LIFE_MAX: int = 12
const SP_SCORE_SOFT_CAP: int = 92
const SP_MAX_SCORE_GAIN: int = 6
const SP_REP_MAX_COUNT: int = 2


# ---------- 1. 季度经营总纲（Quarterly Strategic Mandate） ----------

static func current_quarter_index(state: GameState) -> int:
	if state == null:
		return 0
	return state.year * 4 + int((state.month - 1) / 3)


static func is_mandate_unlocked(state: GameState, mandate_id: String) -> Dictionary:
	if not MANDATE_DEFS.has(mandate_id):
		return {"unlocked": false, "reason": "未知季度经营总纲。"}
	if mandate_id == "balanced" or mandate_id == "cash_discipline":
		return {"unlocked": true, "reason": ""}
	if state == null:
		return {"unlocked": false, "reason": "状态未就绪。"}
	match mandate_id:
		"rd_surge":
			if ProgressionSim.is_unlocked(state, "research"):
				return {"unlocked": true, "reason": ""}
			return {"unlocked": false, "reason": "需先解锁【研发中心】"}
		"global_blitz":
			if state.year >= 1994 and GlobalTradeSim.export_open_count(state) >= 1:
				return {"unlocked": true, "reason": ""}
			return {"unlocked": false, "reason": "需 1994 年起且已开通至少 1 个海外出口节点"}
		"capital_steward":
			if state.ipo_completed or (state.listing_venue in ["zgc", "na", "dual"]):
				return {"unlocked": true, "reason": ""}
			return {"unlocked": false, "reason": "需已完成挂牌上市"}
	return {"unlocked": false, "reason": "条件未满足"}


static func can_switch_mandate(state: GameState) -> bool:
	if state == null:
		return false
	return state.mandate_locked_quarter != current_quarter_index(state)


static func set_strategic_mandate(state: GameState, mandate_id: String) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态未就绪。", "mandate": "balanced"}
	if not MANDATE_DEFS.has(mandate_id):
		return {"ok": false, "msg": "无效的战略总纲。", "mandate": state.strategic_mandate}
	if state.strategic_mandate == mandate_id:
		return {"ok": false, "msg": "当前已执行【%s】。" % String((MANDATE_DEFS[mandate_id] as Dictionary)["title"]), "mandate": state.strategic_mandate}
	var chk: Dictionary = is_mandate_unlocked(state, mandate_id)
	if not bool(chk.get("unlocked", false)):
		return {"ok": false, "msg": String(chk.get("reason", "尚未解锁该总纲。")), "mandate": state.strategic_mandate}
	if not can_switch_mandate(state):
		return {"ok": false, "msg": "本季度已调整过经营总纲，下季度初自动解锁。", "mandate": state.strategic_mandate}
	state.strategic_mandate = mandate_id
	state.mandate_locked_quarter = current_quarter_index(state)
	var def: Dictionary = MANDATE_DEFS[mandate_id] as Dictionary
	var comment: String = _mandate_switch_comment(mandate_id)
	return {
		"ok": true,
		"mandate": mandate_id,
		"msg": "本季度经营总纲已切换为【%s】（锁定至季末）。%s" % [String(def["title"]), comment],
	}


static func _mandate_switch_comment(mandate_id: String) -> String:
	match mandate_id:
		"cash_discipline":
			return "CFO：管理费率下调 12%，本季优先守住现金安全垫。"
		"rd_surge":
			return "CTO：全线研发提速 14%，研发组与基层月薪相应上调 10%。"
		"global_blitz":
			return "COO：海外节点容量上浮 12%，留意国内门店客流负载。"
		"capital_steward":
			return "CFO：机构信任恢复上限提至 80，反做空防线同步加固。"
		_:
			return "COO：公司回归 1.00× 均衡基线节奏。"


static func mandate_modifiers(state: GameState) -> Dictionary:
	var key: String = "balanced"
	if state != null and MANDATE_DEFS.has(state.strategic_mandate):
		key = state.strategic_mandate
	return (MANDATE_DEFS[key]["modifiers"] as Dictionary).duplicate()


static func recommend_mandate(state: GameState, data: DataLoader) -> Dictionary:
	if state == null:
		return {"id": "balanced", "speaker": "COO", "reason": "建议保持均衡稳健基线。"}
	var cap_ok: bool = bool(is_mandate_unlocked(state, "capital_steward").get("unlocked", false))
	var warn_st: int = int(state.story_flags.get("short_warn_stage", 0))
	if cap_ok and (bool(state.short_war.get("active", false)) or warn_st > 0 or (state.inst_trust < 75 and state.profitable_streak_months >= 4)):
		return {"id": "capital_steward", "speaker": "CFO", "reason": "资本关注度升温，建议切至【市值护航】抬升机构信任上限至 80 并抵御做空。"}
	var runway: Dictionary = TurnEngine.cash_runway_info(state, data)
	var months_left: int = int(runway.get("months", 12))
	if state.cash < 0 or months_left < 3 or state.last_store_overflow_pct >= 30:
		return {"id": "cash_discipline", "speaker": "CFO", "reason": "现金垫偏薄或扩张摩擦升高，建议执行【现金筑底】压降 12% 扩张管理费。"}
	var glob_ok: bool = bool(is_mandate_unlocked(state, "global_blitz").get("unlocked", false))
	if glob_ok and months_left >= 4 and (state.month in [8, 9, 10, 11] or GlobalTradeSim.export_open_count(state) >= 2):
		return {"id": "global_blitz", "speaker": "COO", "reason": "海外通道已成规模且临近旺季，建议切至【全球抢滩】放大出口吸纳上限。"}
	var rd_ok: bool = bool(is_mandate_unlocked(state, "rd_surge").get("unlocked", false))
	if rd_ok and months_left >= 4 and (not state.active_projects.is_empty() or not state.active_tech_projects.is_empty()):
		return {"id": "rd_surge", "speaker": "CTO", "reason": "在研管线密集且现金充裕，建议启用【技术攻坚】加速研发并降低隐患。"}
	return {"id": "balanced", "speaker": "COO", "reason": "当前经营盘面平稳，维持【均衡稳健】即可。"}


# ---------- 2. 在售产品微迭代补丁（Product Service Pack / SP） ----------

static func effective_sp_count(prod: Dictionary) -> int:
	var cnt: int = int(prod.get("sp_count", 0))
	if cnt == 0 and bool(prod.get("sp_patched", false)):
		return 1
	return maxi(0, cnt)


static func sp_preview(state: GameState, data: DataLoader, prod: Dictionary) -> Dictionary:
	if state == null or prod.is_empty():
		return {
			"eligible": false, "reason": "未找到产品。", "cost": 0, "cooldown_left": 0,
			"score_gain": 0, "new_score": 0, "new_bug_risk": 0, "life_left_add": 0,
			"version_label": "V1.0", "used_voucher": false,
		}
	var cur_sp: int = effective_sp_count(prod)
	var ver: int = maxi(1, int(prod.get("version", 1)))
	var next_ver_lbl: String = "V%d.%d" % [ver, cur_sp + 1]
	var eff_data: DataLoader = data if data != null else EstateSim.resolve_data(null)
	var cat: Dictionary = eff_data.categories_by_id.get(int(prod.get("category_id", 0)), {}) if eff_data != null else {}
	var base_rd: int = int(cat.get("dev_cost", 20000))
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var raw_cost: float = float(base_rd) * ops_m * 0.14
	if not TalentSim.executive_member(state, "cto").is_empty() or state.rd_tech_platforms.has("cloud_arch"):
		raw_cost *= 0.70
	var used_voucher: bool = bool(state.story_flags.get("v38_free_sp_voucher", false))
	if used_voucher:
		raw_cost = 0.0
	var sp_cost: int = 0 if raw_cost <= 0.0 else maxi(6000, int(round(raw_cost / 1000.0)) * 1000)

	var last_turn: int = int(prod.get("last_patch_turn", -99))
	var since_patch: int = state.turn_index - last_turn
	var cooldown_left: int = maxi(0, SP_COOLDOWN_MONTHS - since_patch)
	var old_bugs: int = int(prod.get("bug_risk", 0))
	var new_bugs: int = int(floor(float(old_bugs) * 0.45))
	var old_score: int = int(prod.get("weighted_score", 70))
	var raw_gain: int = 3 if old_bugs >= 10 else 2
	var prev_sp_gain: int = clampi(int(prod.get("sp_score_gained", 0)), 0, SP_MAX_SCORE_GAIN)
	var score_gain: int = mini(mini(raw_gain, maxi(0, SP_SCORE_SOFT_CAP - old_score)), maxi(0, SP_MAX_SCORE_GAIN - prev_sp_gain))
	var new_score: int = old_score + score_gain
	var old_life_bonus: int = clampi(int(prod.get("sp_life_bonus", 0)), 0, SP_LIFE_MAX)
	var life_left_add: int = mini(SP_LIFE_MAX, old_life_bonus + SP_LIFE_STEP) - old_life_bonus
	var is_launch_grace: bool = (cur_sp == 0 and cooldown_left > 0)

	var eligible: bool = true
	var reason: String = ""
	if bool(prod.get("obsolete", false)):
		eligible = false
		reason = "产品已进入技术退市期，无法发布 SP 补丁。"
	elif bool(prod.get("acquired_from_rival", false)):
		eligible = false
		reason = "并购买断品缺乏底层源码图纸，无法推送 SP 微迭代。"
	elif cooldown_left > 0:
		eligible = false
		reason = ("新品上市稳定期中（剩余 %d 个月后可推送首个 SP 补丁）。" % cooldown_left) if is_launch_grace else ("SP 冷却中（剩余 %d 个月）。" % cooldown_left)

	return {
		"eligible": eligible,
		"reason": reason,
		"cost": sp_cost,
		"cooldown_left": cooldown_left,
		"is_launch_grace": is_launch_grace,
		"score_gain": score_gain,
		"new_score": new_score,
		"new_bug_risk": new_bugs,
		"life_left_add": life_left_add,
		"version_label": next_ver_lbl,
		"used_voucher": used_voucher,
	}


static func release_service_pack(state: GameState, data: DataLoader, prod_id: int) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态未就绪。"}
	for p_v in state.own_products:
		var p: Dictionary = p_v as Dictionary
		if int(p.get("id", -1)) != prod_id:
			continue
		var pv: Dictionary = sp_preview(state, data, p)
		if not bool(pv.get("eligible", false)):
			return {"ok": false, "msg": String(pv.get("reason", "当前不可发布 SP 补丁。"))}
		var cost: int = int(pv.get("cost", 0))
		if state.cash < cost:
			return {"ok": false, "msg": "发布 %s 需维护经费 %s，现金不足。" % [String(pv["version_label"]), ThemeFactory.fmt_compact_money(cost)]}
		if cost > 0:
			state.cash -= cost
			state.record_ledger("operating_expense", cost)
		if bool(pv.get("used_voucher", false)):
			state.story_flags["v38_free_sp_voucher"] = false

		var old_bugs: int = int(p.get("bug_risk", 0))
		var old_score: int = int(p.get("weighted_score", 70))
		var new_score: int = int(pv["new_score"])
		var crossed_premium: bool = (old_score < 80 and new_score >= 80)
		p["weighted_score"] = new_score
		if crossed_premium and not bool(p.get("acquired_from_rival", false)):
			state.record_premium_threshold_crossing(old_score, new_score)
		p["bug_risk"] = int(pv["new_bug_risk"])
		p["hype"] = mini(100, int(p.get("hype", 0)) + 14)
		p["awareness"] = snappedf(minf(100.0, float(p.get("awareness", 45.0)) + 14.0), 0.5)
		p["launch_hype_months"] = maxi(int(p.get("launch_hype_months", 0)), 2)
		p["launch_hype_boost"] = maxf(float(p.get("launch_hype_boost", 0.0)), 0.10)
		var cur_sp_before: int = effective_sp_count(p)
		var next_sp: int = cur_sp_before + 1
		p["sp_count"] = next_sp
		p["sp_patched"] = true
		p["sp_score_gained"] = clampi(int(p.get("sp_score_gained", 0)), 0, SP_MAX_SCORE_GAIN) + int(pv.get("score_gain", 0))
		p["last_patch_turn"] = state.turn_index
		var cur_bonus: int = clampi(int(p.get("sp_life_bonus", 0)), 0, SP_LIFE_MAX)
		var next_bonus: int = mini(SP_LIFE_MAX, cur_bonus + SP_LIFE_STEP)
		var life_added: int = next_bonus - cur_bonus
		p["sp_life_bonus"] = next_bonus
		state.sp_releases_count += 1
		if cur_sp_before < SP_REP_MAX_COUNT:
			state.add_reputation(2 if old_bugs >= 10 else 1)

		var ver_label: String = String(pv["version_label"])
		var lbl: String = OperationsSim.maintenance_patch_label(state, p)
		var voucher_note: String = "（已抵扣免费 SP 券）" if bool(pv.get("used_voucher", false)) else ("（支出 %s）" % ThemeFactory.fmt_compact_money(cost))
		var life_note: String = "、寿命 +%d 月" % life_added if life_added > 0 else "（寿命延长期已满）"
		return {
			"ok": true,
			"cost": cost,
			"old_score": old_score,
			"new_score": new_score,
			"crossed_premium": crossed_premium,
			"version_label": ver_label,
			"msg": "【%s】成功推送 %s %s%s：评分 %d → %d，隐患 %d%% → %d%%%s。" % [
				String(p.get("name", "")),
				ver_label,
				lbl,
				voucher_note,
				old_score,
				new_score,
				old_bugs,
				int(p["bug_risk"]),
				life_note,
			],
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


# ---------- 3. 跨境 ODM 全球大客户代工（Global ODM Contracts） ----------

static func odm_unlocked(state: GameState) -> bool:
	if state == null:
		return false
	return state.year >= 1996 and EstateSim.total_factory_capacity(state) > 0 and GlobalTradeSim.export_open_count(state) > 0


static func _odm_era_unit_base(year: int) -> float:
	# 与国内 OEM 年代加工费曲线对齐（高于零风险国内散单约 25%~45%，并接入流派代工加成），同时严防叠乘 era_ops_mult
	if year >= 2018:
		return 235.0
	if year >= 2009:
		return 158.0
	if year >= 2000:
		return 96.0
	return 54.0


static func _is_hardware_odm_buyer(co: Dictionary, eff_data: DataLoader, year: int) -> bool:
	var exit_s: String = String(co.get("exit_note", ""))
	if exit_s.length() >= 4 and exit_s.left(4).is_valid_int() and year >= int(exit_s.left(4)):
		return false
	var cname: String = String(co.get("name", ""))
	if cname.contains("研究院"):
		return false
	var tf_id: int = int(co.get("tech_focus", -1))
	if eff_data != null and eff_data.categories_by_id.has(tf_id):
		var cat_d: Dictionary = eff_data.categories_by_id[tf_id] as Dictionary
		return String(cat_d.get("kind", "")) == "hardware"
	return tf_id in [7, 8, 9, 10, 11, 12, 13, 15, 16, 18, 20]


static func _format_odm_item_name(co: Dictionary, year: int) -> String:
	var item_name: String = "精密硬件模组 ODM 专线"
	var skip_kw: Array[String] = ["订阅", "软件", "套件", "平台", "仓", "租赁", "授权", "模型", "邮局", "短视频", "搜索", "网游"]
	var era_prods: Array = co.get("era_products", []) as Array
	for ep_v in era_prods:
		var ep: Dictionary = ep_v as Dictionary
		var ep_nm: String = String(ep.get("name", ""))
		if int(ep.get("year", 9999)) > year or ep_nm.is_empty():
			continue
		var is_non_hw: bool = false
		for kw in skip_kw:
			if ep_nm.contains(kw):
				is_non_hw = true
				break
		if is_non_hw:
			continue
		if ep_nm.ends_with("代工线") or ep_nm.ends_with("专线"):
			item_name = ep_nm
		elif ep_nm.ends_with("代工") or ep_nm.ends_with("组装"):
			item_name = "%s专线" % ep_nm
		else:
			item_name = "%s代工专线" % ep_nm
	return item_name


static func quote_odm_contract(state: GameState, co: Dictionary, tier_idx: int, unit_ratio: float, duration_months: int) -> Dictionary:
	var yield_lv: int = clampi(state.factory_yield_level, 0, 3)
	var req_yield: int = clampi(tier_idx, 0, 2)
	var req_rep: int = 10 if req_yield == 0 else (35 if req_yield == 1 else 50)
	var tot_cap: int = maxi(40, EstateSim.total_factory_capacity(state))
	var monthly_units: int = clampi(int(round(float(tot_cap) * unit_ratio)), 25, maxi(25, int(float(tot_cap) * 0.50)))
	var era_base: float = _odm_era_unit_base(state.year)
	var tier_mult: float = 1.00 if req_yield == 0 else (1.15 if req_yield == 1 else 1.32)
	var yield_mult: float = 1.0 + 0.08 * float(yield_lv)
	var node_id: String = String(co.get("node", "na"))
	var node_mult: float = 1.05 if node_id in ["eu", "na"] else 1.00
	var prio_mult: float = 1.10 if (state != null and bool(state.story_flags.get("v38_odm_priority", false))) else 1.00
	var oem_strat_m: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("oem_profit_mult", 1.0)) if state != null else 1.0
	var unit_margin: int = maxi(10, int(round(era_base * tier_mult * yield_mult * node_mult * prio_mult * oem_strat_m / 5.0)) * 5)
	var monthly_net: int = monthly_units * unit_margin
	var penalty_fee: int = maxi(100, int(round(float(monthly_net) * 0.25 / 100.0)) * 100)
	var node_name: String = String((GlobalTradeSim.NODES.get(node_id, {}) as Dictionary).get("name", node_id))
	var item_name: String = _format_odm_item_name(co, state.year)
	return {
		"company_id": int(co.get("id", 0)),
		"company_name": String(co.get("name", "海外客户")),
		"node_id": node_id,
		"node_name": node_name,
		"category_id": int(co.get("tech_focus", 15)),
		"item_name": item_name,
		"tier_idx": req_yield,
		"req_yield": req_yield,
		"req_rep": req_rep,
		"monthly_units": monthly_units,
		"unit_margin": unit_margin,
		"monthly_net": monthly_net,
		"penalty_fee": penalty_fee,
		"duration_months": clampi(duration_months, 3, 6),
		"months_left": clampi(duration_months, 3, 6),
		"months_done": 0,
		"missed_months": 0,
	}


static func spawn_global_odm_contracts(state: GameState, data: DataLoader, rng: RandomNumberGenerator) -> void:
	if state == null:
		return
	state.global_odm_offers.clear()
	if not odm_unlocked(state):
		return
	var eff_data: DataLoader = data if data != null else EstateSim.resolve_data(null)
	if eff_data == null or eff_data.overseas_companies.is_empty():
		return
	var nodes_d: Dictionary = GlobalTradeSim.ensure_nodes(state)
	var active_cids: Dictionary = {}
	for act_v in state.global_odm_active:
		active_cids[int((act_v as Dictionary).get("company_id", -1))] = true
	var pool: Array = []
	for co_v in eff_data.overseas_companies:
		var co: Dictionary = co_v as Dictionary
		var cid: int = int(co.get("id", 0))
		if active_cids.has(cid):
			continue
		if int(co.get("found_year", 1984)) > state.year:
			continue
		if not _is_hardware_odm_buyer(co, eff_data, state.year):
			continue
		var nid: String = String(co.get("node", ""))
		if nid.is_empty():
			continue
		var nd: Dictionary = nodes_d.get(nid, {}) as Dictionary
		if not bool(nd.get("export_open", false)):
			continue
		pool.append(co)
	if pool.is_empty():
		return

	var eff_rng: RandomNumberGenerator = rng
	if eff_rng == null:
		eff_rng = RandomNumberGenerator.new()
		eff_rng.seed = state.rng_seed + state.turn_index * 313 + 77

	var chosen_indices: Dictionary = {}
	var target_n: int = mini(2, pool.size())
	var attempts: int = 0
	while state.global_odm_offers.size() < target_n and attempts < 16:
		attempts += 1
		var idx: int = eff_rng.randi_range(0, pool.size() - 1)
		if chosen_indices.has(idx):
			continue
		chosen_indices[idx] = true
		var co_pick: Dictionary = pool[idx] as Dictionary
		var slot_i: int = state.global_odm_offers.size()
		var tier_idx: int = 0 if slot_i == 0 else clampi(maxi(1, state.factory_yield_level), 1, 2)
		var unit_ratio: float = eff_rng.randf_range(0.25, 0.45)
		var duration_m: int = eff_rng.randi_range(3, 6)
		var offer: Dictionary = quote_odm_contract(state, co_pick, tier_idx, unit_ratio, duration_m)
		offer["id"] = state.next_oem_id
		state.next_oem_id += 1
		state.global_odm_offers.append(offer)


static func accept_global_odm(state: GameState, odm_id: int) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态未就绪。"}
	if not odm_unlocked(state):
		return {"ok": false, "msg": "跨境 ODM 需 1996 年起、拥有自有工厂且至少开通 1 个海外出口节点。"}
	if state.global_odm_active.size() >= 2:
		return {"ok": false, "msg": "同时最多履约 2 份跨境 ODM 合同。"}
	for i in range(state.global_odm_offers.size()):
		var offer: Dictionary = state.global_odm_offers[i] as Dictionary
		if int(offer.get("id", -1)) != odm_id:
			continue
		var req_y: int = int(offer.get("req_yield", 0))
		if state.factory_yield_level < req_y:
			return {"ok": false, "msg": "承接该跨境 ODM 需工厂工艺良率达到 Lv.%d。" % req_y}
		var req_r: int = int(offer.get("req_rep", 0))
		if state.reputation < req_r:
			return {"ok": false, "msg": "承接该跨境 ODM 需企业声望达到 %d。" % req_r}
		var lab_cnt: int = int(TalentSim.room_power(state, "lab").get("count", 0))
		if lab_cnt <= 0:
			return {"ok": false, "msg": "承接跨境 ODM 至少需要 1 名研发工程师把关品控与工艺，请先招募研发人员。"}
		var tot_cap: int = EstateSim.total_factory_capacity(state)
		var reserved: int = FactorySim.odm_reserved_capacity(state)
		var add_units: int = int(offer.get("monthly_units", 0))
		var qc_cap_per_eng: int = maxi(350, int(round(350.0 * EstateSim.era_factory_capacity_scale(state.year))))
		var qc_total_cap: int = lab_cnt * qc_cap_per_eng
		if reserved + add_units > qc_total_cap:
			return {"ok": false, "msg": "研发室工程品控承载上限为 %d 台/月（%d 名工程师 × %d 台），请增聘研发人员再签新单。" % [qc_total_cap, lab_cnt, qc_cap_per_eng]}
		if reserved + add_units > int(floor(float(tot_cap) * 0.85)):
			return {"ok": false, "msg": "跨境 ODM 月度预留产能合计不可超过自有工厂产能的 85%%（当前已占 %d / 总 %d 台）。" % [reserved, tot_cap]}
		var free_now: int = FactorySim.available_capacity(state)
		if free_now < add_units:
			return {"ok": false, "msg": "本月工厂剩余空闲产能仅 %d 台（需预留 %d 台），请等下月产线清空后再签约以免首月违约。" % [free_now, add_units]}
		var contract: Dictionary = offer.duplicate(true)
		contract["signed_turn"] = state.turn_index
		contract["months_done"] = 0
		contract["months_left"] = int(contract.get("duration_months", 4))
		contract["missed_months"] = 0
		state.global_odm_offers.remove_at(i)
		state.global_odm_active.append(contract)
		return {
			"ok": true,
			"contract": contract,
			"msg": "已签约【%s】跨境 ODM 协议（%d 个月 · 月交付 %d 台 · 月加工净利 %s）。" % [
				String(contract.get("company_name", "")),
				int(contract["duration_months"]),
				add_units,
				ThemeFactory.fmt_compact_money(int(contract.get("monthly_net", 0))),
			],
		}
	return {"ok": false, "msg": "该跨境 ODM 报价已失效。"}


static func settle_monthly_odm_contracts(state: GameState, _data: DataLoader, events: Array) -> void:
	if state == null or state.global_odm_active.is_empty():
		return
	var kept: Array = []
	for c_v in state.global_odm_active:
		var c: Dictionary = c_v as Dictionary
		if int(c.get("last_settled_turn", -1)) == state.turn_index:
			kept.append(c)
			continue
		# 本月已排产或已判定缺货。下一回合再为这份合同预留产能。
		c["last_settled_turn"] = state.turn_index
		var units: int = int(c.get("monthly_units", 0))
		var co_name: String = String(c.get("company_name", "海外客户"))
		var avail: int = FactorySim.raw_available_capacity(state)
		if avail >= units:
			state.factory_used_this_month += units
			var net_m: int = int(c.get("monthly_net", 0))
			state.cash += net_m
			state.total_revenue += net_m
			state.total_oem_profit += net_m
			state.record_ledger("other_operating_rev", net_m)
			c["months_done"] = int(c.get("months_done", 0)) + 1
			c["months_left"] = int(c.get("months_left", 1)) - 1
			c["missed_months"] = 0
			events.append({
				"type": "global_odm_settled",
				"room": "finance",
				"title": "跨境 ODM 交付结算 · %s" % co_name,
				"amount": net_m,
				"text": "完成【%s】本月跨境 ODM 交付（占用产能 %d 台），净收加工费 %s。" % [co_name, units, ThemeFactory.fmt_compact_money(net_m)],
			})
			if int(c["months_left"]) <= 0:
				state.odm_contracts_completed += 1
				state.trade_settled_batches += 1
				state.add_reputation(2)
				state.add_chronicle("跨境智造", "按期履约完成【%s】跨境 ODM 长期协议（%d 个月），声望 %s。" % [co_name, int(c.get("duration_months", 4)), GameState.fmt_rep_delta(state.rep_last_delta)])
				events.append({
					"type": "global_odm_completed",
					"room": "finance",
					"title": "跨境 ODM 圆满结案 · %s" % co_name,
					"text": "【%s】%d 个月跨境代工长单圆满收官，声望 %s。" % [co_name, int(c.get("duration_months", 4)), GameState.fmt_rep_delta(state.rep_last_delta)],
				})
			else:
				kept.append(c)
		else:
			var pen: int = int(c.get("penalty_fee", 0))
			state.cash -= pen
			state.record_ledger("operating_expense", pen)
			state.add_reputation(-2)
			var missed: int = int(c.get("missed_months", 0)) + 1
			c["missed_months"] = missed
			if missed >= 2:
				state.add_chronicle("ODM 违约解约", "因连续两月工厂产能不足，【%s】提前解除跨境 ODM 协议。" % co_name)
				events.append({
					"type": "global_odm_cancelled",
					"room": "finance",
					"title": "跨境 ODM 违约解约 · %s" % co_name,
					"amount": -pen,
					"text": "工厂可用产能不足（需 %d / 仅剩 %d 台），扣罚违约金 %s 并连续 2 月违约解约。" % [units, avail, ThemeFactory.fmt_compact_money(pen)],
				})
			else:
				kept.append(c)
				events.append({
					"type": "global_odm_shortage",
					"room": "finance",
					"title": "跨境 ODM 产能不足违约 · %s" % co_name,
					"amount": -pen,
					"text": "工厂可用产能不足（需 %d / 仅剩 %d 台），扣罚违约金 %s、声望 %s（下月再缺将解约）。" % [units, avail, ThemeFactory.fmt_compact_money(pen), GameState.fmt_rep_delta(state.rep_last_delta)],
				})
	state.global_odm_active = kept


static func refresh_global_odm_offers(state: GameState, data: DataLoader, rng: RandomNumberGenerator) -> void:
	if state == null:
		return
	if not odm_unlocked(state):
		state.global_odm_offers.clear()
		return
	if (state.month in [1, 4, 7, 10]) or state.global_odm_offers.is_empty():
		spawn_global_odm_contracts(state, data, rng)


# ---------- 4. 月报后汇总推进（连盈 / 季末信任与非默认总纲计数） ----------

static func step_post_summary_v38(state: GameState, summary: Dictionary, events: Array) -> void:
	if state == null:
		return
	if OperatingReview.profit(summary) > 0:
		state.profitable_streak_months += 1
	else:
		state.profitable_streak_months = 0

	var settled_month: int = ((int(summary["turn"]) % 12) + 1) if summary.has("turn") else state.month
	if settled_month in [3, 6, 9, 12]:
		var qtr_bonus: int = int(mandate_modifiers(state).get("trust_qtr_bonus", 0))
		if state.strategic_mandate == "cash_discipline" and qtr_bonus > 0:
			var before_t: int = state.inst_trust
			state.inst_trust = clampi(before_t + qtr_bonus, 0, 100)
			if state.inst_trust > before_t:
				events.append({
					"type": "mandate_qtr_trust",
					"room": "finance",
					"title": "季度总纲回执 · 现金筑底",
					"text": "季末稳健现金流获机构认可，机构信任 +%d（现 %d）。" % [state.inst_trust - before_t, state.inst_trust],
				})
		if state.strategic_mandate != "balanced":
			state.mandate_non_default_quarters += 1
