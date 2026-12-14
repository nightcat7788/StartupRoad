class_name ProfileStore
extends RefCounted

# 跨周目玩家档案持久化（16 项商业成就 + 历代企业家荣耀榜 Top 10 + 五主角通关记录）
# 默认落盘于 user://zgc_v2_profile.cfg；headless 下除非传入显式 override path，否则跳过磁盘 I/O。

const PROFILE_PATH: String = "user://zgc_v2_profile.cfg"
const MAX_HALL_OF_FAME: int = 10

const ACHIEVEMENTS: Array = [
	{
		"id": "ach_first_million",
		"title": "百万起步",
		"desc": "公司净资产首次突破 ¥1,000,000，在中关村站稳脚跟。",
		"icon": "finance",
	},
	{
		"id": "ach_first_own_prod",
		"title": "自主研发破冰",
		"desc": "立项并成功上市首款自主研发的软硬件产品。",
		"icon": "research",
	},
	{
		"id": "ach_v3_master",
		"title": "三代迭代大师",
		"desc": "在任一核心研发赛道持续迭代至 V3 或更高版本。",
		"icon": "projects",
	},
	{
		"id": "ach_first_hq_owned",
		"title": "中关村置业",
		"desc": "买断或自建首座中关村自有产权写字楼。",
		"icon": "estate",
	},
	{
		"id": "ach_real_estate_tycoon",
		"title": "中关村地产大亨",
		"desc": "累计持有 4 座及以上中关村自有产权写字楼或自建大楼。",
		"icon": "estate",
	},
	{
		"id": "ach_ipo_bell",
		"title": "敲钟上市",
		"desc": "带领公司成功登陆科创板完成 IPO 敲钟挂牌。",
		"icon": "finance",
	},
	{
		"id": "ach_stock_guru",
		"title": "股海奇才",
		"desc": "科创股市累计已实现投资收益达到 ¥5,000,000。",
		"icon": "finance",
	},
	{
		"id": "ach_first_ma",
		"title": "资本并购",
		"desc": "成功完成首次中关村友商战略并购整合。",
		"icon": "projects",
	},
	{
		"id": "ach_lawsuit_champ",
		"title": "法务常胜将军",
		"desc": "在商业知识产权诉讼中累计赢得 3 场胜诉。",
		"icon": "projects",
	},
	{
		"id": "ach_five_partners",
		"title": "创业合伙天团",
		"desc": "团队中同时拥有 5 位及以上默契满 80 的创业合伙人。",
		"icon": "talent",
	},
	{
		"id": "ach_full_43_years",
		"title": "四十三载传奇",
		"desc": "完整经历 1984—2026 四十三载中国科技创业史。",
		"icon": "advance",
	},
	{
		"id": "ach_grade_sss",
		"title": "时代缔造者 SSS",
		"desc": "在中关村名人堂终局评价中斩获最高 SSS 评级。",
		"icon": "report",
	},
	{
		"id": "ach_all_five_protags",
		"title": "五杰全通",
		"desc": "使用全部 5 位创业主角均成功完成终局通关。",
		"icon": "talent",
	},
	{
		"id": "ach_hardware_factory",
		"title": "中国制造实业家",
		"desc": "运营生产基地工厂并累计斩获 OEM 代工利润 ≥ ¥100,000。",
		"icon": "factory",
	},
	{
		"id": "ach_billion_empire",
		"title": "亿级科技帝国",
		"desc": "公司净资产突破 ¥100,000,000（一亿元大关）。",
		"icon": "finance",
	},
	{
		"id": "ach_legend_collector",
		"title": "名将云集",
		"desc": "麾下同时汇聚 5 位及以上中关村传奇名将。",
		"icon": "talent",
	},
]


static func _default_profile() -> Dictionary:
	return {
		"achievements": {},
		"hall_of_fame": [],
		"completed_protags": {},
		"runs_completed": 0,
	}


static func _should_skip_io(path: String) -> bool:
	return path.is_empty() and DisplayServer.get_name() == "headless"


static func _resolve_path(path: String) -> String:
	return PROFILE_PATH if path.is_empty() else path


static func _is_known_achievement(ach_id: String) -> bool:
	for item in ACHIEVEMENTS:
		if String(item.get("id", "")) == ach_id:
			return true
	return false


static func is_full_43_year_completion(state: GameState) -> bool:
	# 2000/2010 短剧本到达 2026 属于完成该剧本，不等于亲历完整 1984—2026 历程。
	return state != null and not state.bankrupt and state.completed_43_years and state.start_year <= 1984


static func load_profile(path: String = "") -> Dictionary:
	var prof: Dictionary = _default_profile()
	if _should_skip_io(path):
		return prof
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_resolve_path(path)) != OK:
		return prof
	var achs: Variant = cfg.get_value("profile", "achievements", {})
	if achs is Dictionary:
		prof["achievements"] = (achs as Dictionary).duplicate(true)
	var hof: Variant = cfg.get_value("profile", "hall_of_fame", [])
	if hof is Array:
		var clean_hof: Array = []
		for entry in (hof as Array):
			if entry is Dictionary:
				clean_hof.append((entry as Dictionary).duplicate(true))
		prof["hall_of_fame"] = clean_hof
	var cpro: Variant = cfg.get_value("profile", "completed_protags", {})
	if cpro is Dictionary:
		prof["completed_protags"] = (cpro as Dictionary).duplicate(true)
	prof["runs_completed"] = int(cfg.get_value("profile", "runs_completed", 0))
	return prof


static func save_profile(prof: Dictionary, path: String = "") -> void:
	if _should_skip_io(path):
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("profile", "achievements", prof.get("achievements", {}))
	cfg.set_value("profile", "hall_of_fame", prof.get("hall_of_fame", []))
	cfg.set_value("profile", "completed_protags", prof.get("completed_protags", {}))
	cfg.set_value("profile", "runs_completed", int(prof.get("runs_completed", 0)))
	var target_path: String = _resolve_path(path)
	var tmp_path: String = target_path + ".tmp"
	if cfg.save(tmp_path) != OK:
		return
	if not GameState._atomic_replace_file(tmp_path, target_path):
		cfg.save(target_path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


static func unlock_achievement(ach_id: String, path: String = "") -> bool:
	if ach_id.is_empty() or not _is_known_achievement(ach_id):
		return false
	var prof: Dictionary = load_profile(path)
	var achs: Dictionary = prof.get("achievements", {})
	if achs.has(ach_id):
		return false
	achs[ach_id] = Time.get_date_string_from_system()
	prof["achievements"] = achs
	save_profile(prof, path)
	PlatformBridge.unlock_achievement(ach_id)
	return true


static func _apply_achievement_checks(
	prof: Dictionary,
	state: GameState,
	data: DataLoader,
	eval_res: Dictionary
) -> Array[String]:
	var newly: Array[String] = []
	if state == null:
		return newly
	var achs: Dictionary = prof.get("achievements", {})
	var nw: int = int(eval_res.get("net_worth", state.net_worth(data) if data != null else (state.cash - state.debt)))
	var peak_nw: int = maxi(nw, state.peak_net_worth)
	var own_total: int = state.self_developed_product_count()

	var max_ver: int = 0
	for v in state.category_max_version.values():
		max_ver = maxi(max_ver, int(v))
	for op in state.own_products:
		max_ver = maxi(max_ver, int(op.get("version", 1)))

	var owned_hq_cnt: int = 0
	var cum_owned_ids: Dictionary = state.ever_owned_landmarks.duplicate()
	for idx_s in range(state.owned_sites.size()):
		var s: Dictionary = state.owned_sites[idx_s]
		if String(s.get("mode", "")) == "owned":
			owned_hq_cnt += 1
			var lid_s: int = int(s.get("landmark_id", -1))
			cum_owned_ids[str(lid_s) if lid_s >= 0 else ("idx_%d" % idx_s)] = true
	var cum_owned_hq_cnt: int = maxi(owned_hq_cnt, cum_owned_ids.size())

	var legend_cnt: int = 0
	for m in state.staff:
		if bool(m.get("legendary", false)):
			legend_cnt += 1

	var ma_done: int = 0
	var ma_v: Variant = state.get("ma_deals_done")
	if ma_v != null:
		ma_done = int(ma_v)

	var cpro: Dictionary = prof.get("completed_protags", {})
	var protag_target: int = data.protagonists.size() if (data != null and not data.protagonists.is_empty()) else 5

	var checks: Dictionary = {
		"ach_first_million": peak_nw >= 1000000,
		"ach_first_own_prod": own_total >= 1,
		"ach_v3_master": max_ver >= 3,
		"ach_first_hq_owned": cum_owned_hq_cnt >= 1,
		"ach_real_estate_tycoon": cum_owned_hq_cnt >= 4,
		"ach_ipo_bell": state.ipo_completed,
		"ach_stock_guru": state.stock_realized_profit >= 5000000,
		"ach_first_ma": ma_done >= 1,
		"ach_lawsuit_champ": state.lawsuits_won >= 3,
		"ach_five_partners": NpcEventSim.partner_bonus_count(state) >= 5,
		"ach_full_43_years": is_full_43_year_completion(state),
		"ach_grade_sss": String(eval_res.get("grade", "")) == "SSS",
		"ach_all_five_protags": cpro.size() >= protag_target,
		"ach_hardware_factory": EstateSim.total_factory_capacity(state) > 0 and state.total_oem_profit >= 100000,
		"ach_billion_empire": peak_nw >= 100000000,
		"ach_legend_collector": legend_cnt >= 5,
	}

	var stamp: String = Time.get_date_string_from_system()
	for ach_id in checks.keys():
		if bool(checks[ach_id]) and not achs.has(ach_id):
			achs[ach_id] = stamp
			newly.append(String(ach_id))
			PlatformBridge.unlock_achievement(String(ach_id))
	prof["achievements"] = achs
	return newly


static func evaluate_run_achievements(
	state: GameState,
	data: DataLoader,
	eval_res: Dictionary = {},
	path: String = ""
) -> Array[String]:
	var prof: Dictionary = load_profile(path)
	var newly: Array[String] = _apply_achievement_checks(prof, state, data, eval_res)
	if not newly.is_empty():
		save_profile(prof, path)
	return newly


# 名人堂排序：通关局永远排在破产局之前，层内再按 score → net_worth 降序。
# 破产局的 score 不失效（资产、里程碑、并购都真实发生过），但「跑完 43 年」是比
# 「高分破产」更强的成就，若只按 score 排序会出现 D 评级压过 SS 通关局、荣耀榜
# 第一名不是通关局的自相矛盾。旧存档缺 bankrupt 字段时按未破产处理。
static func _hof_ranks_before(a: Dictionary, b: Dictionary) -> bool:
	var ba: bool = bool(a.get("bankrupt", false))
	var bb: bool = bool(b.get("bankrupt", false))
	if ba != bb:
		return not ba
	var sa: int = int(a.get("score", 0))
	var sb: int = int(b.get("score", 0))
	if sa != sb:
		return sa > sb
	return int(a.get("net_worth", 0)) > int(b.get("net_worth", 0))


static func record_hall_of_fame_run(
	state: GameState,
	eval_res: Dictionary,
	path: String = ""
) -> Array[String]:
	var prof: Dictionary = load_profile(path)
	var hof: Array = prof.get("hall_of_fame", [])
	var ma_done: int = 0
	var ma_v: Variant = state.get("ma_deals_done")
	if ma_v != null:
		ma_done = int(ma_v)

	var entry: Dictionary = {
		"company_name": state.company_name,
		"protagonist_id": state.protagonist_id,
		"protagonist_title": state.protagonist_title,
		"scenario_id": state.scenario_id,
		"hardcore_mode": state.hardcore_mode,
		"challenge_mode": state.challenge_mode,
		"score": int(eval_res.get("score", 0)),
		"grade": String(eval_res.get("grade", "C")),
		"rank_title": String(eval_res.get("rank_title", "")),
		"net_worth": int(eval_res.get("net_worth", state.cash - state.debt)),
		"ipo_completed": state.ipo_completed,
		"ipo_year": int(eval_res.get("ipo_year", state.year if state.ipo_completed else 0)),
		"own_products": int(eval_res.get("own_products", state.self_developed_product_count())),
		"ma_deals": ma_done,
		"milestones_done": int(eval_res.get("milestones_done", state.achieved_milestones.size())),
		"end_date": state.date_string(),
		"completed_43_years": state.completed_43_years,
		"bankrupt": state.bankrupt,
		"run_seed": state.rng_seed,
		"early_retirement": not state.bankrupt and not state.completed_43_years,
		"recorded_at": Time.get_date_string_from_system(),
	}
	var replaced_early: bool = false
	if state.bankrupt or state.completed_43_years:
		for hi in range(hof.size()):
			var old: Dictionary = hof[hi] as Dictionary
			if int(old.get("run_seed", -1)) == state.rng_seed and bool(old.get("early_retirement", false)):
				hof[hi] = entry
				replaced_early = true
				break
	if not replaced_early:
		hof.append(entry)
		prof["runs_completed"] = int(prof.get("runs_completed", 0)) + 1
	hof.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _hof_ranks_before(a, b)
	)
	if hof.size() > MAX_HALL_OF_FAME:
		hof = hof.slice(0, MAX_HALL_OF_FAME)
	prof["hall_of_fame"] = hof

	var cpro: Dictionary = prof.get("completed_protags", {})
	if is_full_43_year_completion(state) and not state.protagonist_id.is_empty():
		cpro[state.protagonist_id] = true
	prof["completed_protags"] = cpro

	var newly: Array[String] = _apply_achievement_checks(prof, state, null, eval_res)
	save_profile(prof, path)
	return newly


static func get_hall_of_fame(path: String = "") -> Array:
	return load_profile(path).get("hall_of_fame", [])


static func get_unlocked_map(path: String = "") -> Dictionary:
	return load_profile(path).get("achievements", {})
