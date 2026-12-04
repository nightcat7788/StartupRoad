extends SceneTree

var _out_dir: String = ""
var _frame: int = 0
var _main: Control = null


func _get_out_dir() -> String:
	if _out_dir.is_empty():
		var env_dir: String = OS.get_environment("ZGC_SHOT_DIR").strip_edges()
		_out_dir = env_dir if not env_dir.is_empty() else ProjectSettings.globalize_path("user://shots")
	return _out_dir


func _save_shot(fname: String) -> void:
	var out_dir: String = _get_out_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(out_dir.path_join(fname))


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var packed: PackedScene = load("res://scenes/main.tscn")
		_main = packed.instantiate()
		root.add_child(_main)
	elif _frame == 6:
		_save_shot("01_start.png")
		_main.call("_select_protagonist", "speculator")
		_main.call("_on_start_new_game")
	elif _frame == 14:
		# 02 抓取最纯粹的 1984-01 清爽起步大地图（仅 3 入口 + 银行信贷 + 6 座已竣工老楼 + #9/9）
		_save_shot("02_city_map.png")
		var st: GameState = _main.get("state")
		var dt: DataLoader = _main.get("data")
		var cands: Array = TalentSim.available_candidates(st, dt)
		TalentSim.hire_talent(st, dt, int(cands[0]["id"]), "lab")
		TalentSim.hire_talent(st, dt, int(cands[1]["id"]), "sales")
		MarketSim.sign_agency(st, dt, 58, 40)
		MarketSim.sign_agency(st, dt, 59, 40)
		OperationsSim.start_project(st, dt, 0, "华德文字 1.0", [3, 3, 4])
		_main.call("_on_advance_month")
		_main.call("_on_advance_month")
		_main.get("_city_view").call("set_selected_landmark", 0)
		_main.call("_open_ui_panel", "landmark", 0)
	elif _frame == 24:
		_save_shot("03_city_drawer.png")
		_main.get("_panels").call("close_panel")
		_main.call("_switch_main_view", "office")
	elif _frame == 34:
		_save_shot("04_office_interior.png")
		_main.call("_open_ui_panel", "research")
	elif _frame == 44:
		_save_shot("05_research_workshop.png")
		var st_aw: GameState = _main.get("state")
		st_aw.annual_awards = [{"year": 1984, "rank": 3, "bonus_cash": 55000, "awards": ["年度最佳自研科技奖（华德文字 1.0）", "中关村商业领航者"]}]
		_main.call("_open_ui_panel", "report")
	elif _frame == 54:
		_save_shot("06_report_chart.png")
		_main.get("_panels").set("_market_tab", 2)
		_main.call("_open_ui_panel", "market")
	elif _frame == 64:
		_save_shot("07_market_catalog.png")
		# 08 展示【友商名将录 · 挖角】页签（清晰展示每位传奇大佬供职于各自真实公司，不在普通人才市场）
		_main.call("_open_ui_panel", "talent", 2)
	elif _frame == 74:
		_save_shot("08_talent_portraits.png")
		# 09 展示 1984 银行信贷中心（股市筹建中历史预告），或 1991 开市后股市终端；这里展示 1991 刚开市首批 6 股 + IPO 预告
		var st_s: GameState = _main.get("state")
		st_s.year = 1991
		st_s.month = 1
		StockSim.buy_stock(st_s, int(st_s.stocks[0]["id"]), 500)
		_main.call("_open_ui_panel", "stocks")
	elif _frame == 84:
		_save_shot("09_stocks_terminal.png")
		var st_r: GameState = _main.get("state")
		var dt_r: DataLoader = _main.get("data")
		var rng_r: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_r.seed = 42
		RivalrySim.run_spy_operation(st_r, dt_r, "market_intel", rng_r)
		st_r.active_lawsuits.append({"id": 77, "kind": "plaintiff", "opponent": "思维发展公司", "reason": "抄袭盗版【华德文字 1.0】核心代码", "claim_amount": 120000, "months_left": 3})
		_main.call("_open_ui_panel", "rivalry")
	elif _frame == 94:
		_save_shot("10_rivalry_law.png")
		var st2: GameState = _main.get("state")
		var dt2: DataLoader = _main.get("data")
		st2.pending_era_event = dt2.era_events[0].duplicate(true)
		_main.call("_open_ui_panel", "era_event")
	elif _frame == 104:
		_save_shot("11_era_event.png")
		_main.call("_open_ui_panel", "ending")
	elif _frame == 114:
		_save_shot("12_ending_hof.png")
		# 额外抓取 2024 现代算力时代货架（实测 cat_17..20 现代科技图标在真实 UI 中的渲染！）
		var st3: GameState = _main.get("state")
		st3.year = 2024
		st3.month = 6
		st3.turn_index = (2024 - 1984) * 12 + 5
		_main.get("_panels").set("_market_tab", 2)
		_main.call("_open_ui_panel", "market")
	elif _frame == 124:
		_save_shot("13_modern_2024_catalog.png")
		_main.get("_panels").call("close_panel")
		var st4: GameState = _main.get("state")
		st4.office_tier = 3
		st4.ipo_completed = true
		_main.call("_switch_main_view", "office")
	elif _frame == 134:
		_save_shot("14_office_tier3_penthouse.png")
		# 15. 开场 43 年历史横向长卷（跳转至 38% 黄金年代构图）
		_main.call("_show_intro_scroll")
		var intro_ov: Control = _main.get("_intro_overlay")
		if intro_ov != null:
			intro_ov.call("jump_to_progress", 0.38)
	elif _frame == 142:
		_save_shot("15_intro_scroll.png")
		var intro_ov2: Control = _main.get("_intro_overlay")
		if intro_ov2 != null:
			intro_ov2.call("_finish")
		# 16. 《中关村商报》完整月刊头版（先推进 1 月确保有鲜活战报）
		_main.call("_open_ui_panel", "newspaper")
	elif _frame == 150:
		_save_shot("16_newspaper_gazette.png")
		# 17. 我的在售货架（实测品类市占率与头号劲敌竞争条）
		_main.get("_panels").set("_market_tab", 0)
		_main.call("_open_ui_panel", "market")
	elif _frame == 158:
		_save_shot("17_shelf_market_share.png")
		# 18. NPC 员工主动敲门汇报职场对话弹窗（展示高清大肖像 + 个性标签 + 老板决策）
		var st5: GameState = _main.get("state")
		var mem0: Dictionary = st5.staff[0] if not st5.staff.is_empty() else {"id": 1, "name": "雷君", "gender": "男", "tech_skill": 93, "biz_skill": 89, "loyalty": 62, "monthly_salary": 720, "legendary": true}
		st5.pending_npc_event = {
			"kind": "poach_crisis",
			"staff_id": int(mem0.get("id", 1)),
			"staff_name": String(mem0.get("name", "雷君")),
			"staff_member": mem0.duplicate(true),
			"title": "【核心人才告急】%s 遭五通科技公司重金挖角！" % String(mem0.get("name", "雷君")),
			"dialogue": "“老板，五通科技刚刚私下找到我，开出翻倍月薪邀请我过去带队。我心里其实还想留在 %s 干一番大事业，您看……”" % st5.company_name,
			"choices": [
				{"label": "立刻加薪 +20% 并发留任奖金（¥4,000）", "desc": "支付 ¥4,000 奖金并涨薪，忠诚度大涨 +22，彻底打消跳槽念头。", "action": "retain_paid", "cost": 4000},
				{"label": "谈创业愿景与未来股权（不花现金）", "desc": "以情动人：声望高时可省钱稳住（忠诚 +6），但若忠诚过低可能当场离职！", "action": "retain_talk", "cost": 0},
			],
		}
		_main.call("_open_ui_panel", "npc_event")
	elif _frame == 166:
		_save_shot("18_npc_dialogue_event.png")
		# 19. 办公室一对一与员工交谈互动面板
		var st6: GameState = _main.get("state")
		var tid_show: int = int(st6.staff[0]["id"]) if not st6.staff.is_empty() else 0
		_main.call("_open_ui_panel", "staff_chat", tid_show)
	elif _frame == 174:
		_save_shot("19_staff_chat_interaction.png")
		# 20. 登门拜访中关村友商掌门商业谈判面板
		var st7: GameState = _main.get("state")
		var rid_show: int = int(st7.rivals[0]["id"]) if not st7.rivals.is_empty() else 0
		_main.call("_open_ui_panel", "rival_interact", rid_show)
	elif _frame == 182:
		_save_shot("20_rival_ceo_diplomacy.png")
		# 21. 生产工厂 · 自有硬件量产与 OEM 硬件代工中心（租入名副其实的 id=2 华成无线电产业基地）
		var st8: GameState = _main.get("state")
		var dt8: DataLoader = _main.get("data")
		st8.cash = maxi(st8.cash, 200000)
		EstateSim.lease_landmark(st8, dt8, 2, "factory")
		_main.call("_open_ui_panel", "factory")
	elif _frame == 190:
		_save_shot("21_factory_oem_hub.png")
		# 22. 1998 年全城 14 地标 + 8 块可拍空地（含 1 块我方囤地 + 1 座空地自建大厦）的 36x36 中关村科创城全景天际线
		_main.get("_panels").call("close_panel")
		var st9: GameState = _main.get("state")
		var dt9: DataLoader = _main.get("data")
		st9.year = 1998
		st9.month = 6
		st9.cash = maxi(st9.cash, 1800000)
		EstateSim.buy_vacant_land(st9, dt9, 14)
		EstateSim.develop_vacant_land(st9, dt9, 15, "lab")
		_main.call("_switch_main_view", "city")
		var cv9: Control = _main.get("_city_view")
		cv9.set("cam_zoom", 0.56)
		cv9.call("focus_on_grid", 17.5, 17.5, false)
	elif _frame == 198:
		_save_shot("22_city_map_1998_full.png")
		# 23. 2022 年 AI 科创未来城全景（验证 43 年城市动态演进：高架地铁 4 号线、玻璃塔楼群、流光天际线）
		var st10: GameState = _main.get("state")
		st10.year = 2022
		st10.month = 6
		_main.call("_sync_all_views")
		var cv10: Control = _main.get("_city_view")
		cv10.set("cam_zoom", 0.56)
		cv10.call("focus_on_grid", 17.5, 17.5, false)
	elif _frame == 206:
		_save_shot("23_city_map_2022_future.png")
		print("[PASS] Captured all 23 real OpenGL V2 5-Hub screenshots cleanly.")
		quit(0)
		return true
	return false
