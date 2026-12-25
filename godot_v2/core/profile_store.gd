class_name ProfileStore
extends RefCounted

# 跨周目玩家档案持久化（26 项商业成就 + 四段渐进线索 + 历代企业家荣耀榜 Top 10 + 五主角通关记录）
# 默认落盘于 user://zgc_v2_profile.cfg；headless 下除非传入显式 override path，否则跳过磁盘 I/O。

const PROFILE_PATH: String = "user://zgc_v2_profile.cfg"
const MAX_HALL_OF_FAME: int = 10
const ACH_CLUE_PCT: float = 0.40
const ACH_NEAR_PCT: float = 0.75
const FULL_RUN_MONTHS: int = 516

# 26 项成就：16 项既有 + 7 项 v3.7 + 3 项 v3.8。四段文案由 hof_progress_view.gd 按 achievement_progress() 的 stage 渲染。
const ACHIEVEMENTS: Array = [
	{"id": "ach_first_million", "steam_key": "STEAM_ACH_FIRST_MILLION", "type": "progress", "icon": "finance",
		"title": "百万起步", "desc": "公司净资产首次突破 ¥1,000,000，在中关村站稳脚跟。",
		"riddle": "海淀的老会计说，账上第一个七位数最难攒。",
		"clue": "净资产到了 {cur_text}。离七位数还有一段路。",
		"near": "还差 {left_text}，账本就要多一位数了。",
		"epitaph": "账本翻到新的一页，第一行写着七位数。"},
	{"id": "ach_first_own_prod", "steam_key": "STEAM_ACH_FIRST_OWN_PROD", "type": "story", "icon": "research",
		"title": "自主研发破冰", "desc": "立项并成功上市首款自主研发的软硬件产品。",
		"riddle": "卖别人的货能活下去，卖自己的货才有名字。",
		"clue": "《{project}》的进度到了 {cur}%。研发组晚上开始有人不回家了。",
		"near": "《{project}》快做完了。测试组只剩最后几项。",
		"epitaph": "包装盒上印的，第一次是自己的名字。"},
	{"id": "ach_v3_master", "steam_key": "STEAM_ACH_V3_MASTER", "type": "progress", "icon": "projects",
		"title": "三代迭代大师", "desc": "在任一核心研发赛道持续迭代至 V3 或更高版本。",
		"riddle": "一款产品做出来不难，难的是有人一直买它的下一代。",
		"clue": "{line}已经出到第二代。老用户在问下一代什么时候来。",
		"near": "第三代《{project}》做到了 {cur}%。",
		"epitaph": "第三代上市那天，有客户把第一代的包装盒带来合影。"},
	{"id": "ach_first_hq_owned", "steam_key": "STEAM_ACH_FIRST_HQ_OWNED", "type": "story", "icon": "estate",
		"title": "中关村置业", "desc": "买断或自建首座中关村自有产权写字楼。",
		"riddle": "每个月交房租的时候，财务都会看一眼窗外那栋楼。",
		"clue": "账上的钱，够付那栋楼 {cur}% 的价了。",
		"near": "再攒 {left_text}，就能把总部买下来。",
		"epitaph": "房产证锁进了保险柜，钥匙只有一把。"},
	{"id": "ach_real_estate_tycoon", "steam_key": "STEAM_ACH_REAL_ESTATE_TYCOON", "type": "progress", "icon": "estate",
		"title": "中关村地产大亨", "desc": "累计持有 4 座及以上中关村自有产权写字楼或自建大楼。",
		"riddle": "海淀的地，二十年涨了一百倍。有人在一开始就看见了。",
		"clue": "名下已经有 {cur} 栋楼了。",
		"near": "再拿下 1 栋，就是 4 栋。",
		"epitaph": "从办公室窗口望出去，看得见的楼里有四栋是你的。"},
	{"id": "ach_ipo_bell", "steam_key": "STEAM_ACH_IPO_BELL", "type": "story", "icon": "finance",
		"title": "敲钟上市", "desc": "带领公司完成首次公开发行并挂牌上市。",
		"riddle": "交易所大厅里有一口钟，一家公司一辈子只敲一次。",
		"clue": "上市的四个条件，已经满足 {cur} 个。",
		"near": "上市条件只差一项：{missing}。",
		"epitaph": "钟声响过，公司的名字第一次出现在行情屏上。"},
	{"id": "ach_stock_guru", "steam_key": "STEAM_ACH_STOCK_GURU", "type": "progress", "icon": "finance",
		"title": "股海奇才", "desc": "股市累计已实现投资收益达到 ¥5,000,000。",
		"riddle": "股市里的钱，落袋了才算数。",
		"clue": "股票账户已经落袋 {cur_text}。",
		"near": "再落袋 {left_text}。",
		"epitaph": "交割单攒了一抽屉，最后一张上的累计数够买一层楼。"},
	{"id": "ach_first_ma", "steam_key": "STEAM_ACH_FIRST_MA", "type": "story", "icon": "projects",
		"title": "资本并购", "desc": "成功完成首次中关村友商战略并购整合。",
		"riddle": "有的对手，打不过就把它买下来。",
		"clue": "账上的钱，已经够买下{target_name}的 {cur}%。",
		"near": "{target_name}的老板最近在打听价钱。",
		"epitaph": "两块招牌并成一块，老员工的工牌换了颜色。"},
	{"id": "ach_lawsuit_champ", "steam_key": "STEAM_ACH_LAWSUIT_CHAMP", "type": "progress", "icon": "projects",
		"title": "法务常胜将军", "desc": "在商业知识产权诉讼中累计赢得 3 场胜诉。",
		"riddle": "专利证书挂在墙上不值钱，打赢了官司才值钱。",
		"clue": "已经赢了 {cur} 场官司。",
		"near": "再赢一场。法务部的白板上已经画了两道杠。",
		"epitaph": "第三份判决书送到那天，法务部订了一桌饭。"},
	{"id": "ach_five_partners", "steam_key": "STEAM_ACH_FIVE_PARTNERS", "type": "progress", "icon": "talent",
		"title": "创业合伙天团", "desc": "团队中同时拥有 5 位及以上默契满 80 的创业合伙人。",
		"riddle": "一个人走得快。五个互相信得过的人，走得远。",
		"clue": "已经有 {cur} 位合伙人和你的默契过了 80。",
		"near": "还差 1 位。有个老伙计最近总留下来加班。",
		"epitaph": "五个人的名字刻在同一块铜牌上，挂在前台后面。"},
	{"id": "ach_full_43_years", "steam_key": "STEAM_ACH_FULL_43_YEARS", "type": "progress", "icon": "advance",
		"title": "四十三载传奇", "desc": "完整经历 1984—2026 四十三载中国科技创业史。",
		"riddle": "从 1984 年的第一张营业执照，到 2026 年的最后一份年报。",
		"clue": "公司已经开了 {cur_years} 年。和你同年开张的柜台，街上没剩几家了。",
		"near": "离 2026 年底还有 {left} 个月。",
		"epitaph": "四十三年的账本摞起来，比前台的柜子还高。"},
	{"id": "ach_grade_sss", "steam_key": "STEAM_ACH_GRADE_SSS", "type": "story", "icon": "report",
		"title": "时代缔造者 SSS", "desc": "在中关村名人堂终局评价中斩获最高 SSS 评级。",
		"riddle": "名人堂最上面一行，四十三年里只写过几个名字。",
		"clue": "最近一次评估，公司拿了 {grade} 级。",
		"near": "评分到了 {cur}，SSS 线是 93。帝国支柱满足 {pillars}/{need}。",
		"epitaph": "SSS。评审在评语栏里只写了一句：这条街因为这家公司变了样。"},
	{"id": "ach_all_five_protags", "steam_key": "STEAM_ACH_ALL_FIVE_PROTAGS", "type": "progress", "icon": "talent",
		"title": "五杰全通", "desc": "使用全部 5 位创业主角均成功完成终局通关。",
		"riddle": "五个人，五条路，同一条街。",
		"clue": "名人堂里已经有 {cur} 位主角跑完了全程。",
		"near": "只剩{missing_name}还没走完这四十三年。",
		"epitaph": "五张老照片挂在一面墙上，背景是同一条街。"},
	{"id": "ach_hardware_factory", "steam_key": "STEAM_ACH_HARDWARE_FACTORY", "type": "progress", "icon": "factory",
		"title": "中国制造实业家", "desc": "运营生产基地工厂并累计斩获 OEM 代工利润 ≥ ¥100,000。",
		"riddle": "替别人生产也是一门生意，前提是你得有一座工厂。",
		"clue": "代工已经赚了 {cur_text}。",
		"near": "再赚 {left_text}。",
		"epitaph": "厂门口挂上了第二块牌子：代工生产。"},
	{"id": "ach_billion_empire", "steam_key": "STEAM_ACH_BILLION_EMPIRE", "type": "progress", "icon": "finance",
		"title": "亿级科技帝国", "desc": "公司净资产突破 ¥100,000,000（一亿元大关）。",
		"riddle": "八个零。",
		"clue": "净资产到了 {cur_text}。",
		"near": "离一亿还差 {left_text}。",
		"epitaph": "八个零。财务数了两遍。"},
	{"id": "ach_legend_collector", "steam_key": "STEAM_ACH_LEGEND_COLLECTOR", "type": "progress", "icon": "talent",
		"title": "名将云集", "desc": "麾下同时汇聚 5 位及以上中关村传奇名将。",
		"riddle": "这条街上有几个名字，谁都想请到自己公司。",
		"clue": "麾下已经有 {cur} 位传奇。",
		"near": "再请到 1 位。猎头说有人在观望。",
		"epitaph": "年会合影，第一排坐了五个人。他们的名字，这条街上都听过。"},
	{"id": "ach_ocean_freight_10", "steam_key": "STEAM_ACH_OCEAN_FREIGHT_10", "type": "progress", "icon": "trade",
		"title": "跨洋货轮", "desc": "累计结算 10 批跨洋硬件货运。",
		"riddle": "港口的吊机，一年要吊起几万只箱子。",
		"clue": "已经结了 {cur} 批跨洋货，船公司记住了你的名字。",
		"near": "还差 {left} 批。{cur}/10",
		"near_last": "再结一批就够了。{cur}/10",
		"epitaph": "第十张提单，财务装进了镜框。"},
	{"id": "ach_global_network_4", "steam_key": "STEAM_ACH_GLOBAL_NETWORK_4", "type": "progress", "icon": "trade",
		"title": "全球商网", "desc": "同时开通 4 个海外节点的出口业务。",
		"riddle": "地图上的线，一条一条连起来。",
		"clue": "已经通了 {cur} 个节点。",
		"near": "再开 1 个节点。声望再涨一点，下一个节点就会亮。",
		"near_ready": "再开 1 个节点。全球节点页里有一个已经够条件。",
		"epitaph": "四个时区，同一天都有人在下单。"},
	{"id": "ach_twin_cities", "steam_key": "STEAM_ACH_TWIN_CITIES", "type": "story", "icon": "trade",
		"title": "双城灯火", "desc": "硅谷蓝图回传中关村量产并上市。",
		"riddle": "一个城市在白天，另一个在夜里。",
		"clue": "硅谷的实验室已经开工了。",
		"near": "硅谷蓝图做出来了，传回中关村量产就能点亮。",
		"epitaph": "湾区的图纸，在海淀的车间里变成了货。"},
	{"id": "ach_bubble_hunter", "steam_key": "STEAM_ACH_BUBBLE_HUNTER", "type": "story", "icon": "estate",
		"title": "泡沫抄底王", "desc": "在 2001 至 2003 年湾区低谷期完成 2 次抄底。",
		"riddle": "有些东西，只在大家都想走的时候才便宜。",
		"clue": "湾区最便宜的时候在 2001 到 2003 年。",
		"near": "已经抄底 1 次。低谷还剩 {months} 个月。",
		"epitaph": "别人在搬家，你在签合同。"},
	{"id": "ach_black_friday_boom", "steam_key": "STEAM_ACH_BLACK_FRIDAY_BOOM", "type": "story", "icon": "trade",
		"title": "黑五爆单", "desc": "年底旺季单月海外净结算达到国内同月自研毛利的一半。",
		"riddle": "大洋那边，年底有一个特别能花钱的周末。",
		"clue": "秋天排的船，冬天才见分晓。",
		"near": "10–12 月海外单月结算要到国内同月自研毛利的一半。现在是 {cur}%。",
		"epitaph": "那个周五，北美的仓库被搬空了。"},
	{"id": "ach_short_squeeze_win", "steam_key": "STEAM_ACH_SHORT_SQUEEZE_WIN", "type": "story", "icon": "finance",
		"title": "轧空华尔街", "desc": "在海外做空保卫战中把空头压制清零。",
		"riddle": "有人赌你会跌。",
		"clue": "把空头压制清到 0，就能反过来赢他们。",
		"near": "空头压制只剩 {cur}。",
		"epitaph": "空头平仓那天，交易所的屏幕一片红。"},
	{"id": "ach_lone_summit", "steam_key": "STEAM_ACH_LONE_SUMMIT", "type": "hidden", "icon": "report",
		"title": "孤勇登顶", "hidden_title": "？？？", "desc": "挑战或硬核难度下从 1984 年跑满全程，终局 SS 及以上。",
		"riddle": "山顶那块碑上，名字还很少。",
		"clue": "走最难的路，从第一年一直走到最后。",
		"near": "挑战或硬核全程，2020 年后预测分已到 {cur}。守住 SS。",
		"epitaph": "这条路，你一个人走完了。"},
	{"id": "ach_service_master", "steam_key": "STEAM_ACH_SERVICE_MASTER", "type": "progress", "icon": "research",
		"title": "长青常新", "desc": "单局累计发布 >= 5 次产品 SP 微迭代补丁。",
		"riddle": "好产品不是一锤子买卖。",
		"clue": "已经发过 {cur} 次维护补丁，老用户开始留下来了。",
		"near": "已经发了 {cur}/5 次补丁，再推一次就能达成。",
		"epitaph": "第五个补丁发出去那天，三年前的老用户发来感谢信。"},
	{"id": "ach_global_odm_king", "steam_key": "STEAM_ACH_GLOBAL_ODM_KING", "type": "progress", "icon": "factory",
		"title": "世界工厂合伙人", "desc": "单局圆满履约完成 >= 3 份跨境 ODM 全球代工合同。",
		"riddle": "车间的流水线，也能接大洋彼岸的图纸。",
		"clue": "已经按期交完 {cur} 份跨境代工长单。",
		"near": "已经交完 2/3 份跨境代工合同，下一单结案就够了。",
		"epitaph": "验厂代表走的时候说，明年还要再签三年。"},
	{"id": "ach_board_strategist", "steam_key": "STEAM_ACH_BOARD_STRATEGIST", "type": "progress", "icon": "report",
		"title": "定海神针", "desc": "启用非默认季度总纲累计 >= 4 季度，且同时达成连续 12 个月盈利与机构信任 >= 75。",
		"riddle": "掌舵的人，不能每个月都改航向。",
		"clue": "稳健执行季度总纲已有 {cur} 季，信任与连续盈利正在同步爬坡。",
		"near": "连续盈利 {streak}/12 月 · 机构信任 {trust}/75，离董事桌定盘只差一步。",
		"epitaph": "连续四个季度的报表摆在董事桌上，没有一个股东提出异议。"},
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
	# 2000/2010 短剧本到达 2026 属于完成该剧本，不等于亲历完整 1984—2026 历程；无尽模式跨过收官年仍视为完赛。
	return state != null and not state.bankrupt and state.has_completed_scenario() and state.start_year <= 1984


static func load_profile(path: String = "") -> Dictionary:
	var prof: Dictionary = _default_profile()
	if _should_skip_io(path):
		return prof
	var cfg: ConfigFile = ConfigFile.new()
	var resolved: String = _resolve_path(path)
	var loaded_ok: bool = (cfg.load(resolved) == OK)
	if not loaded_ok:
		# 原子替换中途断电/强杀时优先从 .old / .tmp 恢复，防止多周目成就与名人堂被空档案覆盖
		for fb_suffix in [".old", ".tmp"]:
			var fb_path: String = resolved + fb_suffix
			if not FileAccess.file_exists(fb_path):
				continue
			var fb_cfg: ConfigFile = ConfigFile.new()
			if fb_cfg.load(fb_path) == OK:
				cfg = fb_cfg
				loaded_ok = true
				var abs_fb: String = ProjectSettings.globalize_path(fb_path)
				var abs_dst: String = ProjectSettings.globalize_path(resolved)
				if DirAccess.rename_absolute(abs_fb, abs_dst) != OK:
					DirAccess.copy_absolute(abs_fb, abs_dst)
				break
	if not loaded_ok:
		if FileAccess.file_exists(resolved):
			var bak_path: String = resolved + ".corrupt"
			if not FileAccess.file_exists(bak_path):
				DirAccess.copy_absolute(ProjectSettings.globalize_path(resolved), ProjectSettings.globalize_path(bak_path))
			push_warning("ProfileStore: corrupt profile detected at %s; backed up to %s." % [resolved, bak_path])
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


static func save_profile(prof: Dictionary, path: String = "") -> bool:
	if _should_skip_io(path):
		return true
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("profile", "achievements", prof.get("achievements", {}))
	cfg.set_value("profile", "hall_of_fame", prof.get("hall_of_fame", []))
	cfg.set_value("profile", "completed_protags", prof.get("completed_protags", {}))
	cfg.set_value("profile", "runs_completed", int(prof.get("runs_completed", 0)))
	var target_path: String = _resolve_path(path)
	var tmp_path: String = target_path + ".tmp"
	if cfg.save(tmp_path) != OK:
		push_warning("ProfileStore: failed to write temp profile %s." % tmp_path)
		return false
	if not GameState._atomic_replace_file(tmp_path, target_path):
		push_warning("ProfileStore: atomic replace failed for %s; keeping previous profile intact." % target_path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return false
	return true


static func unlock_achievement(ach_id: String, path: String = "") -> bool:
	if ach_id.is_empty() or not _is_known_achievement(ach_id):
		return false
	var prof: Dictionary = load_profile(path)
	var achs: Dictionary = prof.get("achievements", {})
	if achs.has(ach_id):
		return false
	achs[ach_id] = Time.get_date_string_from_system()
	prof["achievements"] = achs
	if not save_profile(prof, path):
		return false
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
		if String(s.get("city", "zgc")) == "sv":
			continue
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
		"ach_ocean_freight_10": int(state.trade_settled_batches) >= 10,
		"ach_global_network_4": GlobalTradeSim.export_open_count(state) >= 4,
		"ach_twin_cities": int(state.sv_relay_launches) >= 1,
		"ach_bubble_hunter": int(state.sv_bubble_deals) >= 2,
		"ach_black_friday_boom": float(state.q4_overseas_best_ratio) >= 0.5,
		"ach_short_squeeze_win": int(state.short_wars_won) >= 1,
		"ach_lone_summit": String(state.npc_difficulty) in ["challenge", "hardcore"] and is_full_43_year_completion(state) and String(eval_res.get("grade", "")) in ["SS", "SSS"],
		"ach_service_master": state.sp_releases_count >= 5,
		"ach_global_odm_king": state.odm_contracts_completed >= 3,
		"ach_board_strategist": state.mandate_non_default_quarters >= 4 and state.profitable_streak_months >= 12 and state.inst_trust >= 75,
	}

	var stamp: String = Time.get_date_string_from_system()
	for ach_id in checks.keys():
		if bool(checks[ach_id]) and not achs.has(ach_id):
			achs[ach_id] = stamp
			newly.append(String(ach_id))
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
		if save_profile(prof, path):
			for ach_id in newly:
				PlatformBridge.unlock_achievement(ach_id)
		else:
			return []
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
		"founder_name": state.founder_name,
		"founder_talent_id": state.founder_talent_id,
		"scenario_id": state.scenario_id,
		"npc_difficulty": state.npc_difficulty,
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
		"completed_43_years": state.has_completed_scenario(),
		"bankrupt": state.bankrupt,
		"run_seed": state.rng_seed,
		"early_retirement": not state.bankrupt and not state.has_completed_scenario(),
		"recorded_at": Time.get_date_string_from_system(),
	}
	var replaced_early: bool = false
	if state.bankrupt or state.has_completed_scenario():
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
	if save_profile(prof, path):
		for ach_id in newly:
			PlatformBridge.unlock_achievement(ach_id)
		return newly
	return []


static func get_hall_of_fame(path: String = "") -> Array:
	return load_profile(path).get("hall_of_fame", [])


static func get_unlocked_map(path: String = "") -> Dictionary:
	return load_profile(path).get("achievements", {})


static func _steps(cur: int, table: Array) -> float:
	if cur >= table.size():
		return 1.0
	return float(table[maxi(0, cur)])


static func _row(cur: Variant, target: Variant, pct: float, vars: Dictionary = {}) -> Dictionary:
	var p: float = clampf(pct, 0.0, 1.0)
	var stage: int = 3 if p >= 1.0 else (2 if p >= ACH_NEAR_PCT else (1 if p >= ACH_CLUE_PCT else 0))
	var v: Dictionary = vars.duplicate()
	v["cur"] = cur
	v["target"] = target
	return {"cur": cur, "target": target, "pct": p, "stage": stage, "vars": v}


static func _money_row(cur: int, target: int, pct: float) -> Dictionary:
	return _row(cur, target, pct, {
		"cur_text": ThemeFactory.fmt_compact_money(cur),
		"left_text": ThemeFactory.fmt_compact_money(maxi(0, target - cur)),
	})


static func _owned_hq_count(state: GameState) -> int:
	var owned_hq_cnt: int = 0
	var cum_owned_ids: Dictionary = state.ever_owned_landmarks.duplicate()
	for idx_s in range(state.owned_sites.size()):
		var s: Dictionary = state.owned_sites[idx_s]
		if String(s.get("mode", "")) == "owned" and String(s.get("city", "zgc")) == "zgc":
			owned_hq_cnt += 1
			var lid_s: int = int(s.get("landmark_id", -1))
			cum_owned_ids[str(lid_s) if lid_s >= 0 else ("idx_%d" % idx_s)] = true
	return maxi(owned_hq_cnt, cum_owned_ids.size())


static func achievement_progress(state: GameState, data: DataLoader, prof: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var achs: Dictionary = prof.get("achievements", {})
	if state == null:
		return out
	var nw: int = (state.cash - state.debt) if data == null else state.net_worth(data)
	var peak_nw: int = maxi(nw, state.peak_net_worth)
	var own_total: int = state.self_developed_product_count()
	var proj: Dictionary = OperationsSim.primary_project(state)
	var proj_pct: float = float(proj.get("progress", 0.0))

	out["ach_first_million"] = _money_row(peak_nw, 1000000, float(peak_nw) / 1000000.0)
	out["ach_billion_empire"] = _money_row(peak_nw, 100000000, float(peak_nw) / 100000000.0)

	var p2: float = 1.0 if own_total >= 1 else minf(0.99, proj_pct / 100.0)
	out["ach_first_own_prod"] = _row(int(proj_pct), 100, p2, {"project": String(proj.get("name", ""))})

	var max_ver: int = 0
	var line_name: String = ""
	for op in state.own_products:
		if int(op.get("version", 1)) > max_ver:
			max_ver = int(op.get("version", 1))
			line_name = String(op.get("name", ""))
	for v in state.category_max_version.values():
		max_ver = maxi(max_ver, int(v))
	var next_pct: float = 0.0
	var next_name: String = ""
	for ap in state.active_projects:
		if int(ap.get("version", 1)) == max_ver + 1 and float(ap.get("progress", 0.0)) > next_pct:
			next_pct = float(ap.get("progress", 0.0))
			next_name = String(ap.get("name", ""))
	var p3: float = 1.0 if max_ver >= 3 else clampf((float(max_ver - 1) + next_pct / 100.0) / 2.0, 0.0, 0.99)
	out["ach_v3_master"] = _row(int(next_pct), 100, p3, {"line": line_name, "project": next_name})

	var owned_cnt: int = _owned_hq_count(state)
	var cheapest: int = 1 if owned_cnt >= 1 else maxi(1, EstateSim.cheapest_zgc_buyout_price(state, data))
	var p4: float = 1.0 if owned_cnt >= 1 else minf(0.99, float(maxi(0, state.cash)) / float(cheapest))
	out["ach_first_hq_owned"] = _row(int(round(p4 * 100.0)), 100, p4, {
		"left_text": ThemeFactory.fmt_compact_money(maxi(0, cheapest - state.cash))})
	out["ach_real_estate_tycoon"] = _row(owned_cnt, 4, _steps(owned_cnt, [0.0, 0.25, 0.50, 0.75]))

	var req: Dictionary = {} if state.ipo_completed else StockSim.ipo_requirements(state, data)
	var ok_keys: Array = ["ok_nw", "ok_rep", "ok_prod", "ok_debt"]
	var miss_txt: Dictionary = {"ok_nw": "净资产", "ok_rep": "声望 60", "ok_prod": "自研 2 款", "ok_debt": "负债率"}
	var ok_cnt: int = 4 if state.ipo_completed else 0
	var missing: String = ""
	if not state.ipo_completed:
		for k in ok_keys:
			if bool(req.get(k, false)):
				ok_cnt += 1
			elif missing.is_empty():
				missing = String(miss_txt[k])
	var p6: float = 1.0 if state.ipo_completed else (0.0 if not bool(req.get("open", false)) else _steps(ok_cnt, [0.0, 0.20, 0.50, 0.75, 0.90]))
	out["ach_ipo_bell"] = _row(ok_cnt, 4, p6, {"missing": missing})

	var spf: int = maxi(0, state.stock_realized_profit)
	out["ach_stock_guru"] = _money_row(spf, 5000000, float(spf) / 5000000.0)

	var ma_done: int = int(state.ma_deals_done)
	var tgt: Dictionary = {} if ma_done >= 1 else RivalAiSim.cheapest_ma_target(state, data)
	var tgt_price: int = maxi(1, int(tgt.get("price", 0)))
	var p8: float = 1.0 if ma_done >= 1 else (0.0 if tgt.is_empty() else minf(0.99, float(maxi(0, state.cash)) / float(tgt_price)))
	out["ach_first_ma"] = _row(int(round(p8 * 100.0)), 100, p8, {"target_name": String(tgt.get("name", ""))})

	out["ach_lawsuit_champ"] = _row(state.lawsuits_won, 3, _steps(state.lawsuits_won, [0.0, 0.40, 0.75]))
	var partner_cnt: int = NpcEventSim.partner_bonus_count(state)
	out["ach_five_partners"] = _row(partner_cnt, 5, _steps(partner_cnt, [0.0, 0.20, 0.40, 0.60, 0.80]))
	var legend_cnt: int = 0
	for m in state.staff:
		if bool(m.get("legendary", false)):
			legend_cnt += 1
	out["ach_legend_collector"] = _row(legend_cnt, 5, _steps(legend_cnt, [0.0, 0.20, 0.40, 0.60, 0.80]))

	var run_months: int = (state.year - 1984) * 12 + state.month
	var p11: float = 0.0
	if is_full_43_year_completion(state):
		p11 = 1.0
	elif state.start_year <= 1984:
		p11 = minf(0.99, float(run_months) / float(FULL_RUN_MONTHS))
	out["ach_full_43_years"] = _row(run_months, FULL_RUN_MONTHS, p11, {
		"cur_years": int(floor(float(run_months) / 12.0)), "left": maxi(0, FULL_RUN_MONTHS - run_months)})

	var sc: int = int(state.ach_cache_score)
	var pillars_ok: bool = int(state.ach_cache_pillars) >= ProgressionSim.SSS_PILLARS_NEED
	var p12: float = clampf(float(sc - 40) / 53.0, 0.0, 0.99)
	if not pillars_ok:
		p12 = minf(p12, 0.90)
	if achs.has("ach_grade_sss"):
		p12 = 1.0
	out["ach_grade_sss"] = _row(sc, 93, p12, {"grade": String(state.ach_cache_grade),
		"pillars": int(state.ach_cache_pillars), "need": ProgressionSim.SSS_PILLARS_NEED})

	var cpro: Dictionary = prof.get("completed_protags", {})
	var missing_name: String = ""
	if data:
		for pg in data.protagonists:
			if not cpro.has(String(pg.get("id", ""))):
				missing_name = String(pg.get("title", ""))
				break
	out["ach_all_five_protags"] = _row(cpro.size(), 5, _steps(cpro.size(), [0.0, 0.20, 0.40, 0.60, 0.80]), {"missing_name": missing_name})

	var has_fab: bool = EstateSim.total_factory_capacity(state) > 0
	out["ach_hardware_factory"] = _money_row(state.total_oem_profit, 100000,
		float(state.total_oem_profit) / 100000.0 if has_fab else 0.0)

	var batches: int = int(state.trade_settled_batches)
	out["ach_ocean_freight_10"] = _row(batches, 10, float(batches) / 10.0, {"left": maxi(0, 10 - batches)})

	var nodes: int = GlobalTradeSim.export_open_count(state)
	out["ach_global_network_4"] = _row(nodes, 4, _steps(nodes, [0.0, 0.20, 0.50, 0.75]), {
		"ready": GlobalTradeSim.has_unlockable_node(state)})

	var p19: float = 0.0
	if int(state.sv_relay_launches) >= 1:
		p19 = 1.0
	elif int(state.sv_blueprints_done) >= 1:
		p19 = 0.75
	elif bool(state.sv_opened):
		p19 = 0.40
	out["ach_twin_cities"] = _row(int(round(p19 * 3.0)), 3, p19)

	var ym: int = state.year * 100 + state.month
	var deals: int = int(state.sv_bubble_deals)
	var p20: float = 0.0
	if deals >= 2:
		p20 = 1.0
	elif deals == 1:
		p20 = 0.75
	elif bool(state.sv_opened) and ym <= 200306:
		p20 = 0.40
	out["ach_bubble_hunter"] = _row(deals, 2, p20, {"months": maxi(0, (2003 - state.year) * 12 + 6 - state.month)})

	var bf: int = int(round(float(state.q4_overseas_best_ratio) * 100.0))
	var bf_floor: float = 0.40 if GlobalTradeSim.has_q4_batch_in_transit(state) else 0.0
	out["ach_black_friday_boom"] = _row(bf, 50, maxf(float(bf) / 50.0, bf_floor))

	var war: Dictionary = state.short_war
	var p22: float = 0.0
	if int(state.short_wars_won) >= 1:
		p22 = 1.0
	elif bool(war.get("active", false)):
		var p0: float = maxf(1.0, float(war.get("max_pressure", 100)))
		p22 = 0.40 + 0.60 * clampf(1.0 - float(war.get("pressure", p0)) / p0, 0.0, 0.99)
	out["ach_short_squeeze_win"] = _row(int(war.get("pressure", 0)), 0, p22)

	var hard_run: bool = String(state.npc_difficulty) in ["challenge", "hardcore"] and state.start_year <= 1984
	var p23: float = 0.0
	if achs.has("ach_lone_summit"):
		p23 = 1.0
	elif hard_run and not state.bankrupt:
		p23 = minf(0.70, float(state.year - 1984) / 36.0 * 0.70)
		if state.year >= 2020 and sc >= 84:
			p23 = 0.80
	out["ach_lone_summit"] = _row(sc, 84, p23)

	out["ach_service_master"] = _row(state.sp_releases_count, 5, float(state.sp_releases_count) / 5.0)
	out["ach_global_odm_king"] = _row(state.odm_contracts_completed, 3, _steps(state.odm_contracts_completed, [0.0, 0.40, 0.75]))
	var bs_ok: bool = state.mandate_non_default_quarters >= 4 and state.profitable_streak_months >= 12 and state.inst_trust >= 75
	var bs_pct: float = minf(1.0, 0.35 * minf(1.0, float(state.mandate_non_default_quarters) / 4.0) + 0.35 * minf(1.0, float(state.profitable_streak_months) / 12.0) + 0.30 * minf(1.0, float(state.inst_trust) / 75.0))
	if not bs_ok:
		bs_pct = minf(bs_pct, 0.99)
	out["ach_board_strategist"] = _row(state.mandate_non_default_quarters, 4, bs_pct, {
		"streak": state.profitable_streak_months,
		"trust": state.inst_trust,
	})

	for k in out.keys():
		if achs.has(k):
			out[k]["pct"] = 1.0
			out[k]["stage"] = 3
	return out


static func format_achievement_line(def: Dictionary, prog: Dictionary) -> String:
	var stg: int = int(prog.get("stage", 0))
	var vars: Dictionary = prog.get("vars", {}) as Dictionary
	var tmpl: String = String(def.get("riddle", def.get("desc", "")))
	if stg >= 3:
		tmpl = String(def.get("epitaph", def.get("desc", "")))
	elif stg == 2:
		if String(def.get("id", "")) == "ach_ocean_freight_10" and int(vars.get("left", 2)) == 1 and def.has("near_last"):
			tmpl = String(def["near_last"])
		elif String(def.get("id", "")) == "ach_global_network_4" and bool(vars.get("ready", false)) and def.has("near_ready"):
			tmpl = String(def["near_ready"])
		else:
			tmpl = String(def.get("near", tmpl))
	elif stg == 1:
		tmpl = String(def.get("clue", tmpl))
	return tmpl.format(vars)


static func check_achievement_hints(state: GameState, data: DataLoader, events: Array, path: String = "") -> void:
	# 每季（每 3 月）检测一次，40% 写商报角栏 T0，75% 每项每局最多发 1 次 T1；已跨局解锁项跳过
	if state == null or state.bankrupt or (state.turn_index % 3 != 0):
		return
	var prof: Dictionary = load_profile(path)
	var achs: Dictionary = prof.get("achievements", {})
	var prog_map: Dictionary = achievement_progress(state, data, prof)
	var near_emitted: bool = false
	for def_v in ACHIEVEMENTS:
		var def: Dictionary = def_v as Dictionary
		var aid: String = String(def["id"])
		if achs.has(aid) or not prog_map.has(aid):
			continue
		var pr: Dictionary = prog_map[aid] as Dictionary
		var stg: int = int(pr.get("stage", 0))
		var seen: int = int(state.ach_hint_flags.get(aid, 0))
		if stg >= 2 and seen < 2 and not near_emitted:
			state.ach_hint_flags[aid] = 2
			near_emitted = true
			var ttl: String = String(def.get("hidden_title", "？？？")) if String(def.get("type", "")) == "hidden" else String(def.get("title", ""))
			events.append({
				"type": "ach_hint_near",
				"tier": 1,
				"room": "boss",
				"ach_id": aid,
				"title": "成就临门 · %s" % ttl,
				"text": format_achievement_line(def, pr),
			})
		elif stg == 1 and seen < 1:
			state.ach_hint_flags[aid] = 1
			EndgameChronicle.push_wind_rumor(state, "成就风声", format_achievement_line(def, pr), "ach_clue")
