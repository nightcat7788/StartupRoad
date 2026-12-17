extends SceneTree

var _out_dir: String = ""
var _frame: int = 0
var _main: Control = null
var _layout_checks: int = 0
var _layout_violations: Array[String] = []
var _perf_gate_ok: bool = true
var _era_shot_active: bool = false
var _era_shot_elapsed: float = 0.0
var _era_shot_saved: bool = false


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


func _find_button_by_substr(root_node: Node, substr: String) -> Button:
	if root_node is Button:
		var b: Button = root_node
		if b.visible and not b.disabled and b.text.find(substr) != -1:
			return b
	for ch in root_node.get_children():
		var found: Button = _find_button_by_substr(ch, substr)
		if found != null:
			return found
	return null


func _freeze_pulse_at_peak(b: Button) -> void:
	# 把引导脉冲定格在峰值（1.06 倍，锚点在正中）：截图要稳定看到脉冲痕迹，不受机器帧率影响
	if b == null or not b.has_meta("guide_pulse_tween"):
		return
	var tw: Tween = b.get_meta("guide_pulse_tween")
	if not tw.is_running():
		return
	tw.pause()
	b.scale = Vector2(1.06, 1.06)


func _viewport_size() -> Vector2:
	return root.get_visible_rect().size


func _check_control_bounds(tag: String, ctrl: Control) -> void:
	if ctrl == null or not ctrl.is_visible_in_tree():
		return
	var vp: Vector2 = _viewport_size()
	var r: Rect2 = ctrl.get_global_rect()
	_layout_checks += 1
	var bad_neg: bool = r.position.x < -0.5 or r.position.y < -0.5
	var bad_over: bool = r.end.x > vp.x + 0.5 or r.end.y > vp.y + 0.5
	var bad_empty: bool = r.size.x <= 0.0 or r.size.y <= 0.0
	if bad_neg or bad_over or bad_empty:
		var msg: String = "%s rect=%s end=%s vp=%s" % [tag, str(r), str(r.end), str(vp)]
		_layout_violations.append(msg)
		printerr("[LAYOUT_VIOLATION] " + msg)


func _get_top_hud_bar() -> Control:
	if _main == null:
		return null
	var btn_city: Control = _main.get("_btn_city")
	if btn_city == null:
		return null
	var p1: Node = btn_city.get_parent()
	var p2: Node = p1.get_parent() if p1 != null else null
	var p3: Node = p2.get_parent() if p2 != null else null
	return p3 as Control


func _get_bottom_dock_bar() -> Control:
	if _main == null:
		return null
	var btn_tal: Control = _main.get("_btn_talent")
	if btn_tal == null:
		return null
	var p1: Node = btn_tal.get_parent()
	var p2: Node = p1.get_parent() if p1 != null else null
	var p3: Node = p2.get_parent() if p2 != null else null
	return p3 as Control


func _check_map_overlays(stage_tag: String) -> void:
	# V2.9 #31 右侧/左上浮卡越界检查：筛选条、分区镜头条、时代目标卡、广宣浮卡、经营指挥条、镜头微条
	# 此前只查顶栏与底栏，这些浮卡贴边或互相压盖不会被发现
	var names: Array = ["_map_filter_bar", "_map_filter_popup", "_map_district_bar", "_era_card", "_map_ad_popover", "_map_ad_btn_wrap", "_cmd_strip", "_zoom_pod"]
	for nm in names:
		var c: Control = _main.get(String(nm)) as Control
		if c != null:
			_check_control_bounds("%s:%s" % [String(nm), stage_tag], c)


func _check_hud_and_dock(stage_tag: String) -> void:
	var top_bar: Control = _get_top_hud_bar()
	_check_control_bounds("top_hud:%s" % stage_tag, top_bar)
	if top_bar != null:
		for ci in range(top_bar.get_child_count()):
			var ch: Control = top_bar.get_child(ci) as Control
			if ch != null and ch.is_visible_in_tree():
				_check_control_bounds("top_hud_child_%d:%s" % [ci, stage_tag], ch)
				# 违规时把每个子项的矩形与最小宽度打出来，便于定位是谁把顶栏撑宽（此前 1457px 视口会掩盖这类溢出）
				for vi in range(_layout_violations.size()):
					if String(_layout_violations[vi]).begins_with("top_hud:%s" % stage_tag):
						print("[LAYOUT_DIAG] top_hud_child_%d rect=%s min=%s" % [ci, str(ch.get_global_rect()), str(ch.get_combined_minimum_size())])
						break
	var dock_bar: Control = _get_bottom_dock_bar()
	_check_control_bounds("bottom_dock:%s" % stage_tag, dock_bar)
	if dock_bar != null:
		for ci in range(dock_bar.get_child_count()):
			var ch: Control = dock_bar.get_child(ci) as Control
			if ch != null and ch.is_visible_in_tree():
				_check_control_bounds("bottom_dock_child_%d:%s" % [ci, stage_tag], ch)


func _check_open_panel(panel_tag: String) -> void:
	var panels: Control = _main.get("_panels")
	if panels == null:
		return
	var mc: Control = panels.get("_modal_card")
	if mc != null and mc.is_visible_in_tree():
		_check_control_bounds("modal_card:%s" % panel_tag, mc)
	var dc: Control = panels.get("_drawer_card")
	if dc != null and dc.is_visible_in_tree():
		_check_control_bounds("drawer_card:%s" % panel_tag, dc)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		# P0-5：固定设计基准逻辑视口（perf-baseline.json 的 resolution = 1366×820）。
		# 探针窗口会被机器屏幕尺寸裁切（例如 1366×768 的屏幕放不下 1366×820 的窗口），
		# 在 stretch aspect=expand 下逻辑视口会被横向拉宽成 1457×820，布局门禁与截图都不是设计基准。
		# 这里显式钉住 content_scale 并改用 KEEP（窗口不够大时留黑边），让逻辑视口恒等于设计基准。
		root.content_scale_size = Vector2i(1366, 820)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		var packed: PackedScene = load("res://scenes/main.tscn")
		_main = packed.instantiate()
		root.add_child(_main)
		# 探针截图需不受执行机器当前时钟昼夜影响：auto 模式固定在正午日景，夜景由 02b 显式切 night
		var cv_init: Control = _main.get("_city_view")
		if cv_init != null:
			cv_init.set("use_system_clock_sky", false)
	elif _frame == 6:
		_save_shot("01_start.png")
		_main.call("_select_protagonist", "speculator")
		_main.call("_on_start_new_game")
	elif _frame == 7:
		# 01b 开局引导卡三段式（先隐藏开场 toast，否则引导卡按互斥规则不可见）
		# 注：截图取的是上一帧的渲染结果，所以状态要提前一帧布置
		var tp: Control = _main.get("_toast_panel")
		if tp != null:
			tp.visible = false
		_main.call("_refresh_guide_card")
	elif _frame == 8:
		var gc_r: Control = _main.get("_guide_card")
		var gw_r: Control = _main.get("_guide_wrap")
		print("[GUIDE_GEOM] card=", gc_r.get_global_rect(), " slot=", gw_r.get_global_rect(), " card_h=", gc_r.size.y, " slot_h=", gw_r.size.y)
		_check_hud_and_dock("start_1984")
		_check_control_bounds("guide_card:start_1984", gc_r)
		_save_shot("01b_guide_card.png")
	elif _frame == 10:
		_main.call("_open_ui_panel", "talent", 1)
	elif _frame == 11:
		# 把引导脉冲定格在峰值，截图才能稳定看到脉冲痕迹（不依赖机器帧率）
		_freeze_pulse_at_peak(_find_button_by_substr(_main.get("_panels"), "招入研发"))
	elif _frame == 12:
		# 01c 面板顶部「当前目标」细条 + 目标按钮脉冲高亮
		_check_open_panel("talent")
		_save_shot("01c_guide_goal_strip.png")
		_main.get("_panels").call("close_panel", true)
	elif _frame == 14:
		# 02 抓取最纯粹的 1984-01 清爽起步大地图（真 3D 建筑模型日景）
		_save_shot("02_city_map.png")
		_main.get("_city_view").call("set_sky_mode", "night")
	elif _frame == 16:
		# 02b 抓取真 3D 建筑模型月夜璀璨实景
		_save_shot("02b_city_map_night.png")
		_main.get("_city_view").call("set_sky_mode", "auto")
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
	elif _frame == 19:
		# 租入按钮的引导脉冲同样定格在峰值
		_freeze_pulse_at_peak(_find_button_by_substr(_main.get("_panels"), "租入"))
	elif _frame == 20:
		# 03b 地标抽屉内的「当前目标」细条 + 租入按钮脉冲（第 14 帧已打开 id=0 抽屉）
		_save_shot("03b_guide_lease_pulse.png")
	elif _frame == 24:
		_check_open_panel("landmark_drawer")
		_save_shot("03_city_drawer.png")
		_main.get("_panels").call("close_panel")
		_main.call("_switch_main_view", "office")
	elif _frame == 33:
		# 月结弹窗可能在关闭地标抽屉后重新排队弹出；先清空通知并强制关闭，确保截图是真正的总部内景。
		_main.get("_notice_queue").clear()
		_main.get("_panels").call("close_panel", true)
		_main.call("_switch_main_view", "office")
	elif _frame == 34:
		_save_shot("04_office_interior.png")
		_main.call("_open_ui_panel", "research")
	elif _frame == 44:
		_check_open_panel("research")
		_save_shot("05_research_workshop.png")
		var st_aw: GameState = _main.get("state")
		st_aw.annual_awards = [{"year": 1984, "rank": 3, "bonus_cash": 55000, "awards": ["年度最佳自研科技奖（华德文字 1.0）", "中关村商业领航者"]}]
		_main.call("_open_ui_panel", "report")
	elif _frame == 54:
		_check_open_panel("report")
		_save_shot("06_report_chart.png")
		_main.get("_panels").set("_market_tab", 2)
		_main.call("_open_ui_panel", "market")
	elif _frame == 64:
		_check_open_panel("market")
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
		_check_open_panel("stocks")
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
		_check_open_panel("era_event")
		_save_shot("11_era_event.png")
		_main.call("_open_ui_panel", "ending")
	elif _frame == 114:
		_check_open_panel("ending")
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
		_check_open_panel("newspaper")
		_save_shot("16_newspaper_gazette.png")
		# 17. 我的在售货架（实测品类市占率与头号劲敌竞争条）
		_main.get("_panels").set("_market_tab", 0)
		_main.call("_open_ui_panel", "market")
	elif _frame == 158:
		_save_shot("17_shelf_market_share.png")
		# 18. NPC 员工主动敲门汇报职场对话弹窗（展示高清大肖像 + 个性标签 + 老板决策）
		var st5: GameState = _main.get("state")
		var mem0: Dictionary = st5.staff[0] if not st5.staff.is_empty() else {"id": 1, "name": "方凌霄", "gender": "男", "tech_skill": 93, "biz_skill": 89, "loyalty": 62, "monthly_salary": 720, "legendary": true}
		st5.pending_npc_event = {
			"kind": "poach_crisis",
			"staff_id": int(mem0.get("id", 1)),
			"staff_name": String(mem0.get("name", "方凌霄")),
			"staff_member": mem0.duplicate(true),
			"title": "【核心人才告急】%s 遭五通科技公司重金挖角！" % String(mem0.get("name", "方凌霄")),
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
		_check_open_panel("factory")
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
		cv9.call("refresh_3d_buildings")
		cv9.call("set_camera_preset", "overview", false)
	elif _frame == 198:
		_save_shot("22_city_map_1998_full.png")
		# 23. 2022 年 AI 科创未来城全景（验证 43 年城市动态演进：高架地铁 4 号线、玻璃塔楼群、流光天际线）
		var st10: GameState = _main.get("state")
		st10.year = 2022
		st10.month = 6
		_main.call("_sync_all_views")
		var cv10: Control = _main.get("_city_view")
		cv10.call("refresh_3d_buildings")
		cv10.call("set_camera_preset", "overview", false)
	elif _frame == 199:
		# 24 起步完成反馈卡（强制把 4 步全部置为完成，状态提前一帧布置：截图取上一帧渲染）
		var st_done: GameState = _main.get("state")
		if st_done.staff.is_empty():
			st_done.staff.append({"id": 1, "name": "测试员", "room": "lab", "loyalty": 80, "monthly_salary": 600})
		if st_done.agencies.is_empty():
			st_done.agencies.append({"pid": 58, "name": "测试代理", "stock": 10, "months_left": 12, "cost_price": 500, "sell_price": 750, "max_price": 1000, "category_id": 0, "quality": 50})
		if st_done.active_projects.is_empty() and st_done.own_products.is_empty():
			st_done.active_projects.append({"id": 1, "name": "测试项目", "category_id": 0, "progress": 10.0, "focus": [4, 3, 3]})
		while st_done.owned_sites.size() < 2:
			st_done.owned_sites.append({"landmark_id": st_done.owned_sites.size(), "name": "测试楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		_main.set("_onboarding_done_shown", false)
		_main.call("_refresh_guide_card")
	elif _frame == 200:
		_save_shot("24_guide_done_card.png")
		_main.get("_guide_card").visible = false
	elif _frame == 205:
		# 打开筛选下拉，供下一帧的越界检查覆盖（下拉默认收起，不打开就查不到）
		_main.call("_toggle_map_filter_popup", true)
	elif _frame == 206:
		# 分层渲染统计（Task 7）：与 Task 1 的 [RENDER_BASELINE] 同探针、同二进制、同命令对比。
		# 前缀字段与任务书 Step 4 的格式完全一致；尾部追加的是「对比必需的额外计数」：
		#   · city_*_us  : 动态层各自的 GDScript 提交耗时（任务书的对比口径要用「动态层 draw_usec + 父层 usec」）
		#   · city_*_req : 静态层的「重绘请求」次数（headless 下 static_draw_count 恒不变，看请求数才准）
		var cv_s: Control = _main.get("_city_view")
		var ov_s: Control = _main.get("_office_view")
		var perf_gate_ok: bool = true
		if cv_s != null and ov_s != null:
			var mq_s: Node3D = cv_s.get("_maquette")
			var svp_s: SubViewport = cv_s.get("_sub_vp")
			var os_s: Control = ov_s.get("_static_layer")
			if mq_s != null and svp_s != null and os_s != null:
				var br_s: Node3D = mq_s.get("_buildings_root")
				var b_cnt: int = br_s.get_child_count() if br_s != null else 0
				var lbl_draws_n: int = int(cv_s.get("labels_draw_count"))
				var off_req_n: int = int(os_s.get("static_redraw_requests"))
				print("[RENDER_STATS] 3d_blocks=%d 3d_labels=%d subvp=%dx%d labels_draws=%d office_static=%d office_static_req=%d probe_frames=%d" % [
					b_cnt,
					(mq_s.call("get_map_label_anchors") as Array).size(),
					svp_s.size.x,
					svp_s.size.y,
					lbl_draws_n,
					int(os_s.get("static_draw_count")),
					off_req_n,
					_frame,
				])
				if FileAccess.file_exists("res://perf-baseline.json"):
					var pb_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://perf-baseline.json"))
					if pb_raw is Dictionary:
						var bud: Dictionary = (pb_raw as Dictionary).get("budgets", {}) as Dictionary
						var max_ld: int = int(bud.get("max_labels_draws_in_probe", 32))
						var max_os: int = int(bud.get("max_office_static_redraws", 4))
						var max_lv: int = int(bud.get("max_layout_violations", 0))
						if lbl_draws_n > max_ld or off_req_n > max_os or _layout_violations.size() > max_lv:
							perf_gate_ok = false
							printerr("[PERF_GATE_FAIL] labels_draws=%d/%d office_static_req=%d/%d layout_violations=%d/%d" % [lbl_draws_n, max_ld, off_req_n, max_os, _layout_violations.size(), max_lv])
						else:
							print("[PERF_GATE_OK] labels_draws=%d<=%d office_static_req=%d<=%d layout_violations=%d<=%d" % [lbl_draws_n, max_ld, off_req_n, max_os, _layout_violations.size(), max_lv])
		_check_hud_and_dock("late_2022")
		_check_map_overlays("late_2022")
		_main.call("_toggle_map_filter_popup", false)
		_save_shot("23_city_map_2022_future.png")
		_perf_gate_ok = perf_gate_ok
	elif _frame == 207:
		# 24. 2020 年商战中心 Tab 3「平台开放生态 + 全球化出海远征 + 行业标准」实机截图
		var st_u5: GameState = _main.get("state") as GameState
		st_u5.year = 2020
		st_u5.month = 6
		st_u5.turn_index = (2020 - 1984) * 12 + 5
		st_u5.cash = maxi(st_u5.cash, 90000000)
		st_u5.reputation = maxi(st_u5.reputation, 85)
		st_u5.ecosystem_level = 1
		st_u5.ecosystem_devs = 140
		st_u5.ecosystem_revenue_total = 3200000
		st_u5.overseas_markets = ["sea"]
		st_u5.overseas_revenue_total = 4800000
		if st_u5.own_products.size() < 2:
			st_u5.own_products.append({"id": 9201, "name": "中关村云枢 OS", "category_id": 0, "weighted_score": 88, "obsolete": false, "stock": 200, "age_months": 6, "unit_cost": 500, "sell_price": 1500})
			st_u5.own_products.append({"id": 9202, "name": "海淀智算底座", "category_id": 1, "weighted_score": 86, "obsolete": false, "stock": 200, "age_months": 4, "unit_cost": 600, "sell_price": 1800})
		st_u5.standard_wars = [{
			"id": "std_2019_probe", "name": "云智算与大模型开放算力标准", "cats": [0, 1], "start_turn": st_u5.turn_index - 4, "end_turn": st_u5.turn_index + 8,
			"status": "active", "mode": "fund", "fund": 800000, "p_score": 64.0, "r_score": 36.0, "share": 0.64, "winner": "", "loser_until": -1,
		}]
		_main.get("_panels").set("_rivalry_tab", 3)
		_main.call("_open_ui_panel", "rivalry")
	elif _frame == 214:
		_check_open_panel("rivalry_eco_overseas")
		_save_shot("24_rivalry_eco_overseas.png")
		_main.get("_panels").call("close_panel", true)
	elif _frame == 216:
		# 25. 2014 智算与全球生态时代跃迁过场动画（展开 0.7s 后实机截图）
		var cel_u5: Control = _main.get("_celebration") as Control
		if cel_u5 != null and cel_u5.has_method("play_era_transition"):
			cel_u5.set("allow_headless_preview", true)
			cel_u5.call("play_era_transition", {
				"era_idx": 3,
				"from_year": 2013,
				"to_year": 2014,
				"art_key": "era_2010s",
				"title": "城市风貌跃迁 · 2014 智算与全球生态时代",
				"subtitle": "中关村迈入云智算与全球化未来：超塔冠顶灯带、新能源车流与低空自主无人机闪耀全城！",
				"highlights": [
					"3D 街区升级：青金冠顶地标塔楼、光伏阵与低空无人机巡航刷新城市天际线",
					"后期新引擎：解锁【平台开放生态（Lv1–3）】与【全球化出海远征（2016+）】",
					"时代主旋律：云计算、政企信创与大模型算力生态决战终局榜单",
				],
			})
		_era_shot_active = true
		_era_shot_elapsed = 0.0
	elif _era_shot_active and not _era_shot_saved:
		_era_shot_elapsed += _delta
		var cel_chk: Control = _main.get("_celebration") as Control
		var stg_chk: Control = cel_chk.get("_stage") as Control if cel_chk != null else null
		var cards_ready: bool = false
		if stg_chk != null and stg_chk.get_child_count() > 0:
			var panel_cnt: int = 0
			var opaque_cnt: int = 0
			for ch_e in stg_chk.get_children():
				if ch_e is PanelContainer:
					panel_cnt += 1
					if (ch_e as PanelContainer).modulate.a >= 0.95:
						opaque_cnt += 1
			cards_ready = (panel_cnt >= 3 and opaque_cnt == panel_cnt)
		var cel_done: bool = (cel_chk == null or not bool(cel_chk.call("is_playing")))
		if (_era_shot_elapsed >= 0.72 and cards_ready) or _era_shot_elapsed >= 4.8 or cel_done:
			_era_shot_saved = true
			_save_shot("25_era_transition_cutscene.png")
			var vp_final: Vector2 = _viewport_size()
			# P0-5：逻辑视口必须等于设计基准，否则截图与布局结论不可比（此前会静默跑在 1457×820 上）
			if FileAccess.file_exists("res://perf-baseline.json"):
				var pb_v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://perf-baseline.json"))
				if pb_v is Dictionary:
					var res_s: String = String((pb_v as Dictionary).get("resolution", "1366x820"))
					var res_parts: PackedStringArray = res_s.split("x")
					if res_parts.size() == 2:
						var want_w: float = float(res_parts[0])
						var want_h: float = float(res_parts[1])
						if absf(vp_final.x - want_w) > 0.5 or absf(vp_final.y - want_h) > 0.5:
							var vmsg: String = "viewport res=%dx%d expected=%dx%d" % [int(round(vp_final.x)), int(round(vp_final.y)), int(want_w), int(want_h)]
							_layout_violations.append(vmsg)
							printerr("[LAYOUT_VIOLATION] " + vmsg)
			if _layout_violations.is_empty() and _perf_gate_ok:
				print("[LAYOUT_OK] res=%dx%d checks=%d" % [int(round(vp_final.x)), int(round(vp_final.y)), _layout_checks])
				print("[PASS] Captured all 25 real OpenGL V2 5-Hub + Era/Eco screenshots cleanly.")
			else:
				printerr("[LAYOUT_FAIL] res=%dx%d checks=%d violations=%d perf_gate_ok=%s" % [int(round(vp_final.x)), int(round(vp_final.y)), _layout_checks, _layout_violations.size(), str(_perf_gate_ok)])
				printerr("[FAIL] Render probe failed layout or perf baseline gate.")
			quit(0 if (_layout_violations.is_empty() and _perf_gate_ok) else 1)
			return true
	return false
