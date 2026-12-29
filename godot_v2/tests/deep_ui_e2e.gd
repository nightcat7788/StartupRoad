extends SceneTree

var _step: int = 0
var _completed_steps: int = 0
var _main: Control = null
var _passed: int = 0
var _failed: int = 0
var _pulse_probe: Button = null
var _shelf_scroll_target_y: int = 0
var _shelf_scroll_target_idx: int = -1
var _u3_saved_win_sz: Vector2i = Vector2i.ZERO
var _u3_saved_cs_sz: Vector2i = Vector2i.ZERO
var _u3_saved_cs_asp: Window.ContentScaleAspect = Window.CONTENT_SCALE_ASPECT_EXPAND
var _u3_saved_state: Dictionary = {}


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[UI E2E FAIL] %s" % label)


func _find_button_by_substr(root_node: Node, substr: String) -> Button:
	if root_node.is_queued_for_deletion():
		return null
	if root_node is Button:
		var b: Button = root_node
		if b.visible and not b.disabled and b.text.find(substr) != -1:
			return b
	for ch in root_node.get_children():
		var found: Button = _find_button_by_substr(ch, substr)
		if found != null:
			return found
	return null


func _find_any_button_by_substr(root_node: Node, substr: String) -> Button:
	if root_node.is_queued_for_deletion():
		return null
	if root_node is Button:
		var b: Button = root_node
		if b.visible and b.text.find(substr) != -1:
			return b
	for ch in root_node.get_children():
		var found: Button = _find_any_button_by_substr(ch, substr)
		if found != null:
			return found
	return null


func _check_upgrade_lock(panels: Control, st: GameState) -> void:
	_main.call("_open_ui_panel", "research", 1)
	var locked := _find_any_button_by_substr(panels, "V2 研发中")
	_assert(locked != null and locked.disabled and _find_button_by_substr(panels, "迭代 V2") == null, "Upgrade lock: the catalog shows V2 progress instead of a new upgrade")
	panels.call("_start_upgrade_for_product", st.own_products[0])
	_assert(int(panels.get("_rd_tab")) == 1 and String(panels.get("_rd_name_draft")).is_empty(), "Upgrade lock: a stale shortcut cannot reopen a V2 draft")

	var extra_lab := EstateSim.max_rd_projects(st) < 2
	if extra_lab:
		st.owned_sites.append({"landmark_id": 99, "mode": "leased", "role": "lab", "level": 1})
	_main.call("_open_ui_panel", "research", 0)
	var add_slot := panels.find_child("RdSlotNewBtn", true, false) as Button
	_assert(add_slot != null, "Upgrade lock: a free parallel lab can still open the workbench")
	if add_slot != null:
		add_slot.pressed.emit()
		var busy := _find_any_button_by_substr(panels, "在研 · ")
		_assert(busy != null and busy.disabled and int(panels.get("_rd_selected_cat")) != 0, "Upgrade lock: the wizard disables the active category and selects a different one")
		_assert(_find_button_by_substr(panels, "立项启动研发") != null, "Upgrade lock: another category is ready to launch")
	ResearchSetupView.setup_mode = "active"
	if extra_lab:
		st.owned_sites.pop_back()


func _send_key(keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	_main.call("_unhandled_key_input", ev)


func _find_node_with_meta(root_node: Node, meta_key: String) -> Node:
	if root_node.has_meta(meta_key):
		return root_node
	for ch in root_node.get_children():
		var found: Node = _find_node_with_meta(ch, meta_key)
		if found != null:
			return found
	return null


func _find_label_by_substr(root_node: Node, substr: String) -> Label:
	if root_node is Label:
		var l: Label = root_node
		if l.visible and l.text.find(substr) != -1:
			return l
	for ch in root_node.get_children():
		var found: Label = _find_label_by_substr(ch, substr)
		if found != null:
			return found
	return null


func _find_live_label_by_substr(root_node: Node, substr: String) -> Label:
	# 只接受「整条祖先链都没有被排队删除」的标签。
	# 完成反馈卡是 queue_free 释放的：同帧内旧标签仍挂在树上、visible 仍为 true，
	# 靠它通过断言等于靠一具僵尸节点通过（复评插桩实测 label_ancestor_queued=true）。
	# 递归时祖先一旦被排队删除就整棵子树跳过，所以祖先链天然被覆盖。
	if root_node.is_queued_for_deletion():
		return null
	if root_node is Label:
		var l: Label = root_node
		if l.visible and l.text.find(substr) != -1:
			return l
	for ch in root_node.get_children():
		var found: Label = _find_live_label_by_substr(ch, substr)
		if found != null:
			return found
	return null


func _has_visible_content(root_node: Node) -> bool:
	# 引导卡「可见」不等于「有内容」：内容盒被清空 + 完成卡已释放时，玩家看到的是一张空卡。
	# 这里只认真实可见（is_visible_in_tree）且带文字的子节点。
	# 已排队删除的节点必须跳过：queue_free 要到帧末才真正从树上摘掉，
	# 同帧内它仍然「可见」、仍然带文字，会把一张已经被释放的完成卡误判成有内容。
	if root_node.is_queued_for_deletion():
		return false
	if root_node is CanvasItem and not (root_node as CanvasItem).is_visible_in_tree():
		return false
	if root_node is Label and not (root_node as Label).text.strip_edges().is_empty():
		return true
	if root_node is Button and not (root_node as Button).text.strip_edges().is_empty():
		return true
	for ch in root_node.get_children():
		if _has_visible_content(ch):
			return true
	return false


func _pulse_is_alive(b: Button) -> bool:
	# 引导脉冲必须真的在缩放：手动推进脉冲 tween，观察 scale 偏离 1.0。
	# 只检查 has_meta("guide_pulsed") 是查不出死动画的（把 tween 行删掉照样通过）。
	if b == null:
		return false
	if not b.has_meta("guide_pulse_tween"):
		return false
	var tw: Variant = b.get_meta("guide_pulse_tween")
	if not (tw is Tween):
		return false
	var tween_ref: Tween = tw
	if not tween_ref.is_running():
		return false
	tween_ref.custom_step(0.08)
	return b.scale.x > 1.01


func _count_ghost_hidden_quads(node: Node) -> Array:
	# 返回 [ghost_hide 总数, 已隐藏数]
	var total: int = 0
	var hidden: int = 0
	if node is MeshInstance3D and node.has_meta("ghost_hide") and bool(node.get_meta("ghost_hide")):
		total += 1
		if not (node as MeshInstance3D).visible:
			hidden += 1
	for ch in node.get_children():
		var sub: Array = _count_ghost_hidden_quads(ch)
		total += int(sub[0])
		hidden += int(sub[1])
	return [total, hidden]


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		print("=== ZGC V2 Deep GUI End-to-End Interactive Suite ===")
		var packed: PackedScene = load("res://scenes/main.tscn")
		_main = packed.instantiate()
		root.add_child(_main)
		_completed_steps += 1
		return false

	if _step == 3:
		# 0. 主标题菜单首屏 (Step 0) 遮挡命中回归门禁：确保无任何上层兄弟容器拦截菜单点击，且空状态下存档/设置弹窗正常渲染
		_main.call("_set_start_wizard_step", 0, false)
		var st_scr: Control = _main.get("_start_screen")
		var title_v: Control = _main.get("_title_menu_view")
		var step1_r: Control = _main.get("_wizard_step1_root")
		var step2_v: Control = _main.get("_wizard_step2_view")
		_assert(title_v != null and title_v.visible, "Start Menu (Step 0): _title_menu_view is visible")
		_assert(step1_r != null and not step1_r.visible, "Start Menu (Step 0): _wizard_step1_root is hidden and cannot block clicks")
		_assert(step2_v != null and not step2_v.visible, "Start Menu (Step 0): _wizard_step2_view is hidden")
		var step0_unblocked: bool = true
		if st_scr != null and title_v != null:
			var past_title: bool = false
			for ch_s in st_scr.get_children():
				if ch_s == title_v:
					past_title = true
					continue
				if past_title and (ch_s is Control) and (ch_s as Control).visible and (ch_s as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
					step0_unblocked = false
		_assert(step0_unblocked, "Start Menu (Step 0): zero visible sibling controls above _title_menu_view intercept mouse input")
		var saves_menu_btn: Button = _find_button_by_substr(title_v, "多槽位存档管理")
		_assert(saves_menu_btn != null, "Start Menu (Step 0): finds '多槽位存档管理' button")
		if saves_menu_btn != null:
			saves_menu_btn.pressed.emit()
			var pnls0: Control = _main.get("_panels")
			var mb0: Control = pnls0.get("_modal_body") if pnls0 != null else null
			_assert(pnls0 != null and pnls0.visible and mb0 != null and mb0.get_child_count() >= 4, "Start Menu (Step 0): multi-slot saves modal renders cleanly when state == null")
			if pnls0 != null:
				pnls0.call("close_panel", true)
		var new_run_btn: Button = _find_button_by_substr(title_v, "开启新创业征程")
		_assert(new_run_btn != null, "Start Menu (Step 0): finds '开启新创业征程' button")
		if new_run_btn != null:
			new_run_btn.pressed.emit()
		_assert(int(_main.get("_start_wizard_step")) == 1 and step1_r != null and step1_r.visible, "Start Menu -> Step 1: clicking '开启新创业征程' reveals Step 1 role board")

		# 1. 注册界面：选择身世与首处总部，再点击真实开始按钮进入 1984
		_main.call("_select_protagonist", "heir")
		var founder_input: LineEdit = _main.get("_founder_input")
		var founder_choices: Dictionary = _main.get("_talent_buttons")
		var founder_flow: StartFlowController = _main.get("_start_flow")
		_assert(founder_choices.size() == 5 and founder_flow.selected_talent_id() == "heir", "Founder initially follows the background")
		founder_input.insert_text_at_caret("方远")
		founder_choices.researcher.pressed.emit()
		_main.call("_select_protagonist", "tsinghua")
		_assert(founder_flow.selected_talent_id() == "researcher" and "诉讼" in _main.get("_talent_effect").text, "Manual talent stays selected when switching backgrounds")
		_main.get("_talent_auto").pressed.emit()
		_assert(founder_flow.selected_talent_id() == "tsinghua", "Auto selection restores the recommended talent")
		_main.call("_select_protagonist", "heir")
		founder_choices.comeback.pressed.emit()
		_main.call("_set_start_wizard_step", 2, false)
		var founder_summary: String = _main.get("_lbl_step2_protag_sum").text
		_assert("方远" in founder_summary and "老商海人脉" in founder_summary, "HQ selection confirms founder name and chosen talent")
		_main.call("_set_start_wizard_step", 1, false)
		_assert(founder_input.text == "方远" and founder_flow.selected_talent_id() == "comeback", "Going back keeps the founder choices")
		var starter_office_btn: Button = _find_button_by_substr(_main, "燕园智研大厦")
		_assert(starter_office_btn != null, "Start screen: registration offers research HQ selection")
		if starter_office_btn != null:
			starter_office_btn.pressed.emit()
		_assert(int(_main.get("selected_starter_landmark")) == 3, "Start screen: office button updates selected starter HQ")
		var start_controls_fit: bool = true
		var start_vp: Vector2 = root.get_visible_rect().size
		for rec in (_main.get("_protag_cards") as Dictionary).values():
			var wrap: Control = (rec as Dictionary)["wrap"] as Control
			var rect: Rect2 = wrap.get_global_rect()
			start_controls_fit = start_controls_fit and rect.position.x >= 0.0 and rect.end.x <= start_vp.x and rect.end.y <= start_vp.y
		for office_b in (_main.get("_starter_office_cards") as Dictionary).values():
			var office_rect: Rect2 = (office_b as Control).get_global_rect()
			start_controls_fit = start_controls_fit and office_rect.position.x >= 0.0 and office_rect.end.x <= start_vp.x and office_rect.end.y <= start_vp.y
		_assert(start_controls_fit, "Start screen: all protagonist and starter-office cards stay inside viewport")
		var portrait: TextureRect = _main.get("_protag_cards")["heir"].portrait
		_assert(portrait.texture != null, "Wizard loads protagonist artwork when choosing a role")
		_main.call("_set_start_wizard_step", 2, false)
		var office_preview: TextureRect = _main.get("_office_card_UIs")[1].preview
		_assert(office_preview.texture != null, "Wizard loads office artwork on step 2")
		_main.call("_select_starter_office", 1)
		var start_btn: Button = _find_button_by_substr(_main, "踏入 1984")
		_assert(start_btn != null, "Start screen: find '踏入 1984' button")
		if start_btn != null:
			start_btn.pressed.emit()
		var st: GameState = _main.get("state")
		_assert(st != null and st.protagonist_id == "heir" and st.cash == 120000, "Start screen: heir start initializes ¥120,000")
		_assert(st.founder_name == "方远" and st.founder_talent_id == "comeback", "Start screen: selected founder reaches the simulation")
		_assert(portrait.texture == null and office_preview.texture == null and _main.get("_start_kv_tex").texture == null, "Hidden wizard releases graphics after entering game")
		_assert(st != null and not st.owned_sites.is_empty() and int(st.owned_sites[0].get("landmark_id", -1)) == 1, "Start screen: confirmed starter HQ enters new game state")
		var gc: Control = _main.get("_guide_card")
		_assert(gc != null, "Guide: 左侧编辑栏内存在引导卡")
		var gw: Control = _main.get("_guide_wrap")
		_assert(gw != null, "Guide: 引导卡槽位容器存在")
		var gc_sb: StyleBox = gc.get_theme_stylebox("panel")
		_assert(gc_sb is StyleBoxFlat and (gc_sb as StyleBoxFlat).bg_color.a >= 0.95, "Guide: 引导卡底色不透明度 ≥0.95")
		_assert(gc.has_theme_stylebox_override("panel"), "Guide: 引导卡保留自定义建筑编辑风 panel 样式")
		var want_bg: Color = ThemeFactory.COL_HUD_BG
		var got_bg: Color = (gc_sb as StyleBoxFlat).bg_color
		var bg_dist: float = Vector3(got_bg.r - want_bg.r, got_bg.g - want_bg.g, got_bg.b - want_bg.b).length()
		_assert(bg_dist <= 0.05, "Guide: 引导卡底色为 v3.0 深海磨砂浮岛材质")
		var city_v: Control = _main.get("_city_view")
		var svp: SubViewport = city_v.get("_sub_vp") if city_v != null else null
		var mq: Node3D = city_v.get("_maquette") if city_v != null else null
		var lbl_ov: Control = city_v.get("_map_labels_overlay") if city_v != null else null
		_assert(city_v != null and svp != null and mq != null and lbl_ov != null, "3D Map: CityMapView mounts SubViewport, City3DMaquette & 2D labels overlay in headless")
		_assert(svp != null and svp.positional_shadow_atlas_size == 0, "3D Map: positional_shadow_atlas_size disabled (0) to save VRAM")
		var b_root: Node3D = mq.get("_buildings_root") if mq != null else null
		_assert(b_root != null and b_root.get_child_count() == 48, "3D Map: builds all 48 city maquette blocks across 4 cloud islands (got %d)" % (b_root.get_child_count() if b_root != null else -1))
		var sig_base: String = String(mq.call("_compute_build_signature"))
		var st_c: GameState = _main.get("state")
		var saved_year: int = int(st_c.year)
		st_c.year = 1995
		var sig_era: String = String(mq.call("_compute_build_signature"))
		st_c.year = saved_year
		_assert(sig_base != sig_era, "3D Map: era progression (1984 -> 1995) invalidates 3D building signature")
		var saved_sites: Array = st_c.owned_sites.duplicate(true)
		var saved_month: int = int(st_c.month)
		st_c.owned_sites.append({"landmark_id": 0, "name": "硅街电子城", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		var sig_site: String = String(mq.call("_compute_build_signature"))
		_assert(sig_base != sig_site, "3D Map: owned_sites mutation invalidates 3D building signature")
		st_c.month = 7
		_assert(String(mq.call("_compute_build_signature")) == sig_site, "3D Map: month change alone does not trigger unnecessary 3D rebuild")
		st_c.month = saved_month
		st_c.owned_sites = saved_sites
		var sig_hover_before: String = String(mq.get("_last_build_sig"))
		mq.call("set_hovered_landmark", 0)
		mq.call("rebuild_buildings_if_needed", false)
		_assert(String(mq.get("_last_build_sig")) == sig_hover_before, "3D Map: hover highlight does not trigger 3D rebuild")
		mq.call("set_hovered_landmark", -1)
		# Task 6：总部内景静态层（底色 / 背景贴图 / 顶部底部柔光带）
		# 总部没有相机变换（全文件无 zoom / offset / scale），静态层用单位变换，
		# 绘制坐标与拆分前的父层逐像素一致，截图理论上应 0 px 差异。
		var off_v: Control = _main.get("_office_view")
		var sl: Control = null
		if off_v != null:
			sl = off_v.get("_static_layer")
		_assert(sl != null, "RenderLayer: 总部内景有静态层子节点")
		if sl != null:
			# 尺寸同步：Control 的 size 就是 Godot 的视口剔除矩形，静态层零尺寸退化
			# → 背景贴图被整层剔除（城市地图在负相机偏移下整张地图消失的同一个坑）。
			_assert(off_v.size.x > 0.0 and off_v.size.y > 0.0, "RenderLayer: 总部视图已布局出非零尺寸")
			off_v.call("_sync_static_layer")
			_assert(sl.size == off_v.size, "RenderLayer: 总部静态层尺寸与父视图同步（不得零尺寸退化）")
			_assert(sl.size.x > 0.0 and sl.size.y > 0.0, "RenderLayer: 总部静态层矩形非退化（不得缩成原点一个点）")
			# 静态层必须画在父层动态内容之后（背景贴图不能盖住人物）
			_assert(bool(sl.get("show_behind_parent")), "RenderLayer: 总部静态层绘制在父层动态内容之后")
			# 静态层必须最先入树，否则左上徽章 / 左下头像条会被它盖住
			var off_kids: Array = off_v.get_children()
			_assert(off_kids.size() > 0 and off_kids[0] == sl, "RenderLayer: 总部静态层最先入树（控件条不被覆盖）")
			# 缓存键未变时不重绘：用「重绘请求计数」而不是 static_draw_count
			#（headless 下 queue_redraw() 不会再触发 _draw()，只看绘制计数完全失明）。
			off_v.call("_sync_static_layer")
			var off_req0: int = int(sl.get("static_redraw_requests"))
			off_v.call("_sync_static_layer")
			_assert(int(sl.get("static_redraw_requests")) == off_req0, "RenderLayer: 总部静态层在缓存键未变时不重绘")
			# 缓存键随总部视觉档位变化而失效；同时验证 1984-1990 年代上限封顶（不提前跳现代玻璃楼）
			var off_st: GameState = off_v.get("state")
			var off_tier: int = int(off_st.office_tier)
			var off_year: int = int(off_st.year)
			off_st.year = 1988
			off_st.office_tier = 3
			_assert(int(off_v.call("_visual_tier")) == 1, "EraCap: 1984-1990 即使 office_tier=3 视觉仍锁定 1984 红砖老楼")
			off_st.year = 2006
			off_st.office_tier = 1
			var off_key0: String = String(sl.call("_static_cache_key"))
			off_st.office_tier = 2
			var off_key1: String = String(sl.call("_static_cache_key"))
			off_st.office_tier = off_tier
			off_st.year = off_year
			_assert(off_key0 != off_key1, "RenderLayer: 总部档位变化使静态层缓存键失效")
			var sample_m: Dictionary = {"id": 101, "name": "陈明远", "gender": "男", "age": 32, "room": "sales"}
			var off_pt: Texture2D = off_v.call("_staff_portrait_tex", sample_m)
			var ui_pt: Texture2D = ThemeFactory.get_staff_portrait(sample_m)
			var char_t: Texture2D = ThemeFactory.get_office_char_tex("char_sales_m")
			_assert(off_pt != null and off_pt == ui_pt, "PortraitAlign: 办公室侧栏/浮窗头像与人才招聘肖像完全同源")
			_assert(char_t != null and char_t.get_width() == 256 and char_t.get_height() == 384, "CastAtlas: 新版 office_hd.png 等宽 256x384 切格加载正常")
		_completed_steps += 1
		return false

	if _step == 5:
		# 2. 真实快捷键 Tab 切换双主视图 + 内景热区点击
		_assert(String(_main.get("active_view")) == "city", "Initial view is city map")
		# 3D 沙盘拾取、幽灵白模筛选与相机包围盒防穿模回归校验
		var city_v: Control = _main.get("_city_view")
		var mq_h: Node3D = city_v.get("_maquette")
		var lm_boxes: Dictionary = mq_h.get("_landmark_boxes")
		var anchors_all: Array = mq_h.call("get_map_label_anchors")
		_assert(lm_boxes.size() >= 14 and anchors_all.size() >= 14, "3D Map: landmark hitboxes (%d) & label anchors (%d) populated" % [lm_boxes.size(), anchors_all.size()])
		# 1984 副岛铭牌时代一致性 + 浮卡拦截 Space / Esc 级联关闭回归校验
		var has_84_island_sub: bool = false
		var has_anachronistic_ai: bool = false
		for anc_i in anchors_all:
			var sub_s: String = String((anc_i as Dictionary).get("sub", ""))
			if sub_s.find("学院路高校与院所协作区") != -1:
				has_84_island_sub = true
			if sub_s.find("智算AI") != -1:
				has_anachronistic_ai = true
		_assert(has_84_island_sub and not has_anachronistic_ai, "Era1984: 1984 expansion island labels use period-accurate subtitles")
		var flt_pop: Control = _main.get("_map_filter_popup")
		if flt_pop != null:
			var turn_before_pop: int = int((_main.get("state") as GameState).turn_index)
			flt_pop.visible = true
			_send_key(KEY_SPACE)
			_assert(int((_main.get("state") as GameState).turn_index) == turn_before_pop, "PopoverGuard: Space does not advance month while filter popup is open")
			_send_key(KEY_ESCAPE)
			_assert(not flt_pop.visible, "PopoverGuard: Esc closes open map filter popup")
		# 弹窗切页自动复位滚动条
		var pnl_sc_chk: GamePanels = _main.get("_panels")
		if pnl_sc_chk != null:
			_main.call("_open_ui_panel", "market")
			var m_sc: ScrollContainer = pnl_sc_chk.get("_modal_scroll")
			if m_sc != null:
				m_sc.scroll_vertical = 180
				pnl_sc_chk.call("_switch_tab_and_refresh")
				_assert(m_sc.scroll_vertical == 0, "ModalErgonomics: switching modal tab resets scroll_vertical to 0")
			_send_key(KEY_ESCAPE)
		# 幽灵白模筛选：非目标楼宇的装饰光幕/人行道光斑贴片必须隐藏而非刷成灰白实体板，同时保留其铭牌锚点供悬停高亮
		var full_layer: Node3D = mq_h.get("_buildings_root")
		var original_block := full_layer.get_child(0)
		var combined: Node3D = mq_h.get("_full_batch_root")
		var child_count := mq_h.get_child_count()
		for key in ["store", "lab", "factory", "vacant", "rival", "own"]:
			city_v.call("set_map_filter", key)
			var correct := not combined.visible
			var bit: int = mq_h.FILTER_BITS[key]
			var groups: Dictionary = mq_h.get("_filter_groups")
			for mask in groups:
				var group = groups[mask]
				var selected := (int(mask) & bit) != 0
				correct = correct and group.solid.visible == selected and group.ghost.visible != selected
			_assert(correct and mq_h.get_child_count() == child_count and original_block == full_layer.get_child(0), "Filter reuses existing buildings and displays one representation per group " + key)
		var anchors_own: Array = mq_h.call("get_map_label_anchors")
		_assert(anchors_own.size() == anchors_all.size(), "3D Filter: dimmed landmarks retain label anchors for hover pill (%d vs %d)" % [anchors_own.size(), anchors_all.size()])
		var gh_counts: Array = _count_ghost_hidden_quads(mq_h.get("_buildings_root"))
		_assert(int(gh_counts[0]) > 0 and int(gh_counts[1]) > 0, "3D Filter: ghost-clay hides transparent overlay quads instead of turning them opaque (%d/%d hidden)" % [int(gh_counts[1]), int(gh_counts[0])])
		city_v.call("set_map_filter", "all")
		_assert(mq_h.get("_buildings_root") == full_layer and combined.visible and original_block == full_layer.get_child(0), "Repeated filter restores original batches without rebuilding")
		_assert(int(_count_ghost_hidden_quads(full_layer)[1]) == 0, "Filter restores hidden decorative quads")
		var filter_state: GameState = _main.get("state")
		var original_name := filter_state.company_name
		filter_state.company_name += "测试"
		mq_h.call("rebuild_buildings_if_needed")
		_assert(not is_instance_valid(original_block) and not is_instance_valid(combined), "Changed city state releases stale filter groups")
		filter_state.company_name = original_name
		mq_h.call("rebuild_buildings_if_needed")
		# 相机位于某建筑 AABB 内部时，pick_landmark_at 必须跳过该建筑避免误锁死点击
		var cam3d: Camera3D = mq_h.get("camera")
		var box0: AABB = (lm_boxes[1] as Dictionary)["aabb"]
		var saved_cam_xf: Transform3D = cam3d.transform
		cam3d.global_position = box0.get_center()
		var inside_pick: int = int(mq_h.call("pick_landmark_at", Vector2(200.0, 200.0)))
		cam3d.transform = saved_cam_xf
		_assert(inside_pick != 1, "3D Picking: camera inside building AABB skips self-hit (got %d)" % inside_pick)
		var ad_pop_t3: Control = _main.get("_map_ad_popover")
		var turn_p_t3: Control = _main.get("_turn_pod")
		_assert(ad_pop_t3 != null and not ad_pop_t3.visible, "V3.0 Minimal HUD: Brand Promo card is hidden by default to keep 3D city unobstructed")
		_main.call("_toggle_map_ad_popover", true)
		if ad_pop_t3 != null and turn_p_t3 != null:
			var ad_r: Rect2 = ad_pop_t3.get_global_rect()
			_assert(ad_pop_t3.visible and ad_r.size.x <= 284.0 and ad_r.end.y < turn_p_t3.get_global_rect().position.y, "V3.0 HUD: Brand Promo popover opens on demand, stays compact (w=%.0f) and clears bottom turn pod" % ad_r.size.x)
		_main.call("_open_ui_panel", "landmark", 0)
		_assert(ad_pop_t3 != null and not ad_pop_t3.visible, "V3.0 HUD: opening landmark drawer auto-hides Brand Promo popover")
		_main.get("_panels").call("close_panel")
		_assert(ad_pop_t3 != null and not ad_pop_t3.visible, "V3.0 Minimal HUD: closing landmark drawer keeps 3D city unobstructed")
		_send_key(KEY_TAB)
		_assert(String(_main.get("active_view")) == "office", "Hotkey Tab switches to office interior view")
		var hidden_vp: SubViewport = city_v.get("_sub_vp")
		_assert(hidden_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Office stops hidden city rendering")
		city_v.call("set_modal_paused", true)
		city_v.call("set_modal_paused", false)
		_assert(hidden_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Closing a dialog in office keeps city rendering off")
		var off_v_t2: Control = _main.get("_office_view")
		var hq_b_t2: Control = off_v_t2.get("_hq_badge") if off_v_t2 != null else null
		_assert(off_v_t2 != null and off_v_t2.modulate.a >= 0.80, "V2.8 Office: switching to office never starts from black/dim (a=%.2f)" % (off_v_t2.modulate.a if off_v_t2 != null else 0.0))
		_assert(hq_b_t2 != null and hq_b_t2.modulate.a >= 0.99, "V2.8 Office: _hq_badge is immediately opaque on view entry")
		_assert(off_v_t2 != null and off_v_t2.has_signal("facility_upgrade_requested"), "V2.8 Office: exposes facility_upgrade_requested signal")
		if off_v_t2 != null and off_v_t2.has_signal("facility_upgrade_requested"):
			var st_fac_t2: GameState = _main.get("state")
			var old_cash_t2: int = st_fac_t2.cash
			var old_rep_t2: int = st_fac_t2.reputation
			var old_unl_t2: Dictionary = st_fac_t2.unlocked_features.duplicate(true)
			var old_lvl_t2: int = EstateSim.facility_level(st_fac_t2, "sales")
			st_fac_t2.cash = maxi(st_fac_t2.cash, 500000)
			off_v_t2.emit_signal("facility_upgrade_requested", "sales")
			_assert(EstateSim.facility_level(st_fac_t2, "sales") == old_lvl_t2 + 1, "V2.8 Office: facility_upgrade_requested upgrades facility in-place")
			st_fac_t2.office_facilities["sales"] = old_lvl_t2
			st_fac_t2.cash = old_cash_t2
			st_fac_t2.reputation = old_rep_t2
			st_fac_t2.unlocked_features = old_unl_t2
			_main.call("_sync_all_views")
		_main.call("_on_office_zone_clicked", "mgmt")
		_assert(bool(_main.get("_panels").visible), "Office zone 'mgmt' click opens Talent modal")
		var goal_strip: Node = _find_node_with_meta(_main.get("_panels"), "guide_goal_strip")
		_assert(goal_strip != null, "Guide: 人才面板顶部渲染「当前目标」细条")
		# 点击真实按钮招募首位研发人才
		var hire_b: Button = _find_button_by_substr(_main.get("_panels"), "招入研发")
		_assert(hire_b != null, "Talent modal: find '招入研发' button")
		_assert(hire_b != null and hire_b.has_meta("guide_pulsed"), "Guide: 招人目标按钮被脉冲高亮")
		_assert(hire_b != null and int(hire_b.get_meta("guide_pulse_count", 0)) == 1, "Guide: 招人目标按钮只脉冲一次")
		_assert(_pulse_is_alive(hire_b), "Guide: 招人目标按钮的脉冲真的在缩放（不是只打个标记的死动画）")
		# 脉冲锚点探针：复刻真实钩子顺序（先脉冲、按钮还没入树，再 add_child），
		# 否则旧写法会拿到已经布局好的尺寸，断言就抓不到「锚点停在左上角」这个真实缺陷
		if _pulse_probe == null:
			_pulse_probe = Button.new()
			_pulse_probe.custom_minimum_size = Vector2(160, 30)
			UiWidgets.pulse_highlight(_pulse_probe)
			_main.get("_guide_wrap").add_child(_pulse_probe)
		if hire_b != null:
			hire_b.pressed.emit()
		var st: GameState = _main.get("state")
		_assert(st.staff.size() == 1, "Talent modal: clicking '招入研发' hires 1 lab talent")
		# 做完第 1 步后目标立刻推进到第 2 步（卖场签约），人才面板切为翠绿「本步达成」一键衔接条，绝不再残留旧的「当前目标」
		var handoff_strip: Node = _find_node_with_meta(_main.get("_panels"), "guide_goal_strip")
		var stale_goal_lbl: Label = _find_label_by_substr(handoff_strip, "当前目标") if handoff_strip != null else null
		var handoff_lbl: Label = _find_label_by_substr(handoff_strip, "本步达成") if handoff_strip != null else null
		var handoff_btn: Button = _find_button_by_substr(handoff_strip, "前往卖场") if handoff_strip != null else null
		_assert(stale_goal_lbl == null and handoff_lbl != null and handoff_btn != null, "Guide: 面板打开期间做完一步后切为「本步达成 → 前往卖场」衔接条")
		_main.get("_office_view").call("set_overlay_dimmed", true, true)
		_send_key(KEY_ESCAPE)
		_assert(not bool(_main.get("_panels").visible), "Hotkey Esc closes modal cleanly")
		var hq_after_esc: Control = _main.get("_office_view").get("_hq_badge")
		_assert(hq_after_esc != null and hq_after_esc.modulate.a >= 0.99, "Fix1_OfficeModalCloseImmediateUndim: closing modal in office view immediately restores _hq_badge alpha=1.0 (got %.2f)" % (hq_after_esc.modulate.a if hq_after_esc != null else 0.0))
		_assert(_main.has_method("_should_show_map_ad_card") and bool(_main.call("_should_show_map_ad_card", Vector2(1366.0, 820.0))) and not bool(_main.call("_should_show_map_ad_card", Vector2(1024.0, 680.0))), "Fix4_BrandPromoNarrowViewportGuard: _should_show_map_ad_card hides card on narrow/short desktop viewports")
		var off_pin_v: Control = _main.get("_office_view")
		var saved_gv_t5: bool = bool(off_pin_v.get("_guide_visible"))
		off_pin_v.call("set_guide_visible", true)
		var lab_pin_t5: Rect2 = off_pin_v.call("compute_zone_pin_rect", "lab", Rect2(0, 0, 1366, 820), 120.0, 28.0) as Rect2
		_assert(off_pin_v.has_method("compute_zone_pin_rect") and not lab_pin_t5.intersects(Rect2(14.0, 104.0, 426.0, 106.0)), "Audit2_OfficeLabPinClearsGuideCard: lab floor pin clears _guide_card when guide is visible")
		off_pin_v.call("set_guide_visible", saved_gv_t5)
		_main.call("_switch_main_view", "city")
		ThemeFactory.set_touch_mode(true)
		_main.call("_sync_map_overlay_visibility")
		var ad_pop_tm: Control = _main.get("_map_ad_popover")
		var tm_default_hidden: bool = (ad_pop_tm != null and not ad_pop_tm.visible)
		_main.call("_toggle_map_ad_popover")
		var tm_manual_opened: bool = (ad_pop_tm != null and ad_pop_tm.visible)
		_main.call("_toggle_map_ad_popover", false)
		ThemeFactory.set_touch_mode(false)
		_main.call("_toggle_map_ad_popover", true)
		_main.call("_switch_main_view", "office")
		_assert(tm_default_hidden and tm_manual_opened, "Audit2_TouchModeAdToggleOpensCard: Brand Promo button still opens popover manually in touch/narrow mode")
		_completed_steps += 1
		return false

	if _step == 7:
		# 3. 代理订单面板：切换货架 Tab 并点击真实签约按钮
		# 脉冲锚点探针此时已完成一次布局：锚点必须落在按钮正中，不能停在左上角
		_assert(_pulse_probe != null and is_instance_valid(_pulse_probe) and _pulse_probe.size.x > 0.0 and _pulse_probe.pivot_offset.is_equal_approx(_pulse_probe.size * 0.5), "Guide: 脉冲缩放锚点在按钮正中（不是左上角）")
		if _pulse_probe != null and is_instance_valid(_pulse_probe):
			_pulse_probe.queue_free()
			_pulse_probe = null
		_main.call("_open_ui_panel", "market")
		# 第 2 步目标是「代理签约」：打开时代货架时签约按钮应被脉冲高亮
		var sign_first: Button = _find_button_by_substr(_main.get("_panels"), "签约+首进")
		_assert(sign_first != null and sign_first.has_meta("guide_pulsed"), "Guide: 代理签约目标按钮被脉冲高亮")
		_assert(sign_first != null and int(sign_first.get_meta("guide_pulse_count", 0)) == 1, "Guide: 代理签约目标按钮只脉冲一次")
		var tab_cat: Button = _find_button_by_substr(_main.get("_panels"), "时代货架")
		_assert(tab_cat != null, "Market modal: find catalog tab button")
		if tab_cat != null:
			tab_cat.pressed.emit()
		var sign_b: Button = _find_button_by_substr(_main.get("_panels"), "签约+首进")
		_assert(sign_b != null, "Market catalog: find '签约+首进' button")
		var fee_l_probe: Label = _find_label_by_substr(_main.get("_panels"), "首批投入")
		var margin_l_probe: Label = _find_label_by_substr(_main.get("_panels"), "单台毛利")
		_assert(fee_l_probe != null and not fee_l_probe.clip_text and margin_l_probe != null, "Fix3_MarketSourcingNoClip: sourcing detail inspector renders unclipped fee terms and unit margin triplet")
		_assert(sign_b != null and not sign_b.has_meta("guide_pulsed"), "Guide: 同一次打开内重渲染不再脉冲")
		if sign_b != null:
			sign_b.pressed.emit()
		var st: GameState = _main.get("state")
		_assert(st.agencies.size() == 1, "Market catalog: clicking '签约+首进' adds 1 agency")
		# 卖场筛选契约放在引导脉冲断言之后，避免额外打开面板干扰引导状态。
		var filter_cash: int = st.cash
		st.cash = 0
		_main.call("_open_ui_panel", "market", 2)
		var afford_filter: Button = _find_button_by_substr(_main.get("_panels"), "可即签")
		_assert(afford_filter != null and afford_filter.text.find("(0)") >= 0, "Market Filters: zero cash produces zero affordable unsigned products")
		var expected_hotspots: int = 0
		var filter_data: DataLoader = _main.get("data")
		for raw_filter_p in MarketSim.available_catalog(st, filter_data):
			if String(MarketSim.catalog_trend_tag(st, filter_data, raw_filter_p as Dictionary).get("code", "")) == "hotspot":
				expected_hotspots += 1
		var hotspot_filter: Button = _find_button_by_substr(_main.get("_panels"), "风口热销")
		_assert(hotspot_filter != null and hotspot_filter.text.find("(%d)" % expected_hotspots) >= 0 and expected_hotspots > 0, "Market Filters: hotspot count matches simulation tags")
		if afford_filter != null:
			afford_filter.pressed.emit()
		_assert(_find_button_by_substr(_main.get("_panels"), "签约+首进") == null, "Market Filters: affordable view hides unaffordable signing actions")
		st.cash = filter_cash
		_send_key(KEY_ESCAPE)
		_completed_steps += 1
		return false

	if _step == 9:
		# 4. 三维研发面板：点击立项按钮启动自研项目
		_main.call("_open_ui_panel", "research")
		_assert(_find_label_by_substr(_main.get("_panels"), "赛道选择与规格打磨") != null, "V2.8 Research: left column header '赛道选择与规格打磨' present")
		_assert(_find_label_by_substr(_main.get("_panels"), "研发团队与立项测算") != null, "V2.8 Research: right column header '研发团队与立项测算' present")
		_assert(_find_label_by_substr(_main.get("_panels"), "预计成品品质") != null, "V2.8 Research: 3-column metric bay '预计成品品质' present")
		var launch_b: Button = _find_button_by_substr(_main.get("_panels"), "立项启动研发")
		_assert(launch_b != null, "Research modal: find '立项启动研发' button")
		_assert(launch_b != null and launch_b.has_meta("guide_pulsed"), "Guide: 立项启动目标按钮被脉冲高亮")
		_assert(launch_b != null and int(launch_b.get_meta("guide_pulse_count", 0)) == 1, "Guide: 立项启动目标按钮只脉冲一次")
		if launch_b != null:
			# 悬停/按压动画必须先杀掉引导脉冲 tween，否则两个 tween 同时写 scale，按压动画会被覆盖
			var pulse_tw: Tween = null
			if launch_b.has_meta("guide_pulse_tween"):
				pulse_tw = launch_b.get_meta("guide_pulse_tween")
			_assert(pulse_tw != null and pulse_tw.is_running(), "Guide: 引导脉冲 tween 在运行中")
			launch_b.mouse_entered.emit()
			_assert(pulse_tw != null and not pulse_tw.is_running(), "Guide: 悬停动画会取消引导脉冲 tween（不再互相覆盖）")
			launch_b.pressed.emit()
		var st: GameState = _main.get("state")
		_assert(st.active_projects.size() == 1, "Research modal: clicking launch creates 1 active R&D project")
		_send_key(KEY_ESCAPE)
		_completed_steps += 1
		return false

	if _step == 11:
		# 5. 银行信贷(1984) -> 1991 科创股市开市交易联动测试
		var st: GameState = _main.get("state")
		_assert(not bool(_main.get("_btn_factory").visible) and not bool(_main.get("_btn_rivalry").visible), "Progressive HUD: 1984-01 hides Factory & Rivalry buttons initially")
		_assert(String(_main.get("_btn_stocks").text) == "银行信贷", "Progressive HUD: 1984-01 shows '银行信贷' before 1990-12 exchange")
		_main.call("_open_ui_panel", "stocks")
		var loan_b: Button = _find_button_by_substr(_main.get("_panels"), "科技贷 +¥10")
		_assert(loan_b != null, "Bank modal (1984): find ¥100k loan button")
		if loan_b != null:
			loan_b.pressed.emit()
		_assert(st.debt == 100000, "Bank modal (1984): bank loan button grants ¥100,000 debt")
		_send_key(KEY_ESCAPE)

		# 切换至 1991-01 验证开市后的科创股市买卖 UI
		st.year = 1991
		st.month = 1
		_main.call("_open_ui_panel", "stocks")
		_assert(_find_label_by_substr(_main.get("_panels"), "公司可用现金") != null, "V2.8 Finance: 1991 stocks modal displays '公司可用现金' top KPI")
		_assert(_find_label_by_substr(_main.get("_panels"), "中关村证券交易所 · 实时行情与交易") != null, "V2.8 Finance: left column header '中关村证券交易所 · 实时行情与交易' present")
		_assert(_find_label_by_substr(_main.get("_panels"), "本公司市值管理") != null, "V2.8 Finance: right column header '本公司市值管理' present")
		var buy_b: Button = _find_button_by_substr(_main.get("_panels"), "买入 100 股")
		_assert(buy_b != null, "Stocks modal (1991): find '买入 100 股' button")
		if buy_b != null:
			buy_b.pressed.emit()
		_assert(st.stock_portfolio_value() > 0, "Stocks modal (1991): buying 100 shares increases portfolio value")
		var held_flt_b: Button = _find_button_by_substr(_main.get("_panels"), "已持仓")
		_assert(held_flt_b != null, "Fix2_StocksFilterAndLiveMarketCap: stock exchange filter pill '已持仓' present")
		if held_flt_b != null:
			held_flt_b.pressed.emit()
			_assert(_count_labels_with_substr(_main.get("_panels"), "ZGC60") == 1, "Fix2_StocksFilterAndLiveMarketCap: '已持仓' filter narrows list to 1 held stock")
			var all_flt_b: Button = _find_button_by_substr(_main.get("_panels"), "全部")
			if all_flt_b != null:
				all_flt_b.pressed.emit()
		var sell_b: Button = _find_button_by_substr(_main.get("_panels"), "卖出 100 股")
		_assert(sell_b != null, "Stocks modal (1991): '卖出 100 股' enabled after purchase")
		if sell_b != null:
			sell_b.pressed.emit()
		_assert(st.stock_portfolio_value() == 0, "Stocks modal (1991): selling 100 shares clears position")
		var held_empty_b: Button = _find_button_by_substr(_main.get("_panels"), "已持仓")
		if held_empty_b != null:
			held_empty_b.pressed.emit()
		_assert(_find_button_by_substr(_main.get("_panels"), "买入 100 股") == null and _find_button_by_substr(_main.get("_panels"), "显示全部挂牌股票") != null, "Audit2_StockFilterResetAndEmptyFilterClean: empty stock filter hides mismatched trade controls and offers reset button")
		var reset_flt_b: Button = _find_button_by_substr(_main.get("_panels"), "显示全部挂牌股票")
		if reset_flt_b != null:
			reset_flt_b.pressed.emit()
		var saved_ipo_f2: bool = st.ipo_completed
		var saved_val_f2: int = st.ipo_valuation
		st.ipo_completed = true
		st.ipo_valuation = 3000000
		st.stocks.append({"id": 999, "code": "ZGC8888", "name": "华德(本公司)", "category_id": 0, "price": 30.0, "prev_price": 28.0, "history": [18.0, 24.0, 30.0], "held_shares": 50000, "total_shares": 200000, "is_player": true})
		_main.call("_open_ui_panel", "stocks")
		_assert(_find_label_by_substr(_main.get("_panels"), "¥600.0万") != null and _find_label_by_substr(_main.get("_panels"), "创始人持股 25.0%") != null, "Audit2_BuybackAbove10PctOwnership: >10% founder ownership keeps true total_shares market cap (¥600.0万) and 25.0% ratio")
		st.stocks.pop_back()
		st.ipo_completed = saved_ipo_f2
		st.ipo_valuation = saved_val_f2
		st.year = 1984
		st.month = 1
		_send_key(KEY_ESCAPE)
		_completed_steps += 1
		return false

	if _step == 13:
		# 6. 商战法务面板（1987-06 版权暗战解锁后）：点击开启防火墙 + 执行市场刺探
		var st: GameState = _main.get("state")
		st.year = 1987
		st.month = 6
		_main.call("_open_ui_panel", "rivalry")
		var sh_b: Button = _find_button_by_substr(_main.get("_panels"), "开启防火墙")
		_assert(sh_b != null, "Rivalry modal (1987): find '开启防火墙' button")
		if sh_b != null:
			sh_b.pressed.emit()
		var spy_b: Button = _find_button_by_substr(_main.get("_panels"), "执行市场刺探")
		_assert(spy_b != null, "Rivalry modal (1987): find '执行市场刺探' button")
		if spy_b != null:
			spy_b.pressed.emit()
		_assert(st.legal_shield_active and st.spy_ops_done == 1, "Rivalry modal (1987): shield active and spy op executed")
		st.year = 1984
		st.month = 1
		_send_key(KEY_ESCAPE)
		_completed_steps += 1
		return false

	if _step == 15:
		var overflow_state: GameState = _main.get("state")
		var saved_history := overflow_state.history
		var saved_overflow := overflow_state.last_store_overflow_pct
		overflow_state.last_store_overflow_pct = 20
		overflow_state.history = [{"overflow_pct": 10}, {"overflow_pct": 20}]
		_main.call("_refresh_guide_card")
		# 7. 地标抽屉：点击租入空置地标楼（中华商业楼 id=0）
		_main.call("_open_ui_panel", "landmark", 0)
		var drawer_strip: Node = _find_node_with_meta(_main.get("_panels"), "guide_goal_strip")
		_assert(drawer_strip != null, "Guide: 地标抽屉顶部渲染「当前目标」细条")
		var lease_b: Button = _find_button_by_substr(_main.get("_panels"), "租入")
		_assert(lease_b != null, "Landmark drawer: find lease button")
		_assert(lease_b != null and lease_b.has_meta("guide_pulsed"), "Guide: 租入地标目标按钮被脉冲高亮")
		_assert(lease_b != null and int(lease_b.get_meta("guide_pulse_count", 0)) == 1, "Guide: 租入地标目标按钮只脉冲一次")
		overflow_state.history = saved_history
		overflow_state.last_store_overflow_pct = saved_overflow
		if lease_b != null:
			lease_b.pressed.emit()
		var st: GameState = _main.get("state")
		_assert(st.owned_sites.size() == 2, "Landmark drawer: clicking lease adds 2nd site")
		_send_key(KEY_ESCAPE)
		_completed_steps += 1
		return false

	if _step == 17:
		# 8. 快捷键 Space 连续推进 3 月至 1984年04月：每月自动弹出《中关村商报》要闻（叠加重要快报/新品发布时用 Enter 逐条确认），1984-04 自动弹出首个时代号外
		var saw_mid_notice: bool = false
		var saw_monthly_gazette: bool = false
		var gazette_headline_ok: bool = false
		for _i in range(3):
			_send_key(KEY_SPACE)
			var p_mid: Control = _main.get("_panels")
			while p_mid.visible and String(p_mid.get("_current_panel")) in ["important_notice", "product_launch", "monthly_gazette"]:
				var cur_mid_p: String = String(p_mid.get("_current_panel"))
				if cur_mid_p in ["important_notice", "product_launch"]:
					saw_mid_notice = true
				elif cur_mid_p == "monthly_gazette":
					saw_monthly_gazette = true
					var st_g: GameState = _main.get("state")
					if not st_g.newspapers.is_empty():
						var hl_g: String = String(st_g.newspapers[0].get("headline", ""))
						if not hl_g.is_empty() and _find_label_by_substr(p_mid, hl_g.left(8)) != null:
							gazette_headline_ok = true
				_send_key(KEY_ENTER)
		var st: GameState = _main.get("state")
		_assert(saw_mid_notice, "Popup Notice: advancing months with unlocks/milestones opens important_notice/product_launch modal")
		_assert(saw_monthly_gazette, "Monthly Gazette Popup: advancing month automatically pops up monthly_gazette modal on first month")
		_assert(st.year == 1984 and st.month == 4, "Hotkey Space advances to 1984-04 (got %s)" % st.date_string())
		_assert(bool(_main.get("_panels").visible) and not st.pending_era_event.is_empty(), "1984-04 auto-opens Era Event modal")
		var ch_b: Button = _find_button_by_substr(_main.get("_panels"), "拍板执行")
		_assert(ch_b != null, "Era Event modal: find choice button")
		if ch_b != null:
			ch_b.pressed.emit()
		var p_after_era: Control = _main.get("_panels")
		while p_after_era.visible and String(p_after_era.get("_current_panel")) in ["important_notice", "product_launch", "monthly_gazette"]:
			_send_key(KEY_ENTER)
		_assert(st.pending_era_event.is_empty() and not bool(_main.get("_panels").visible), "Era Event modal: clicking choice resolves and closes modal")
		if not gazette_headline_ok:
			st.newspaper_unread = true
			_main.call("_enqueue_monthly_gazette", 1)
			_main.call("_drain_notice_queue")
			var p_gchk: Control = _main.get("_panels")
			if p_gchk != null and p_gchk.visible and String(p_gchk.get("_current_panel")) == "monthly_gazette" and not st.newspapers.is_empty():
				var hl_g2: String = String(st.newspapers[0].get("headline", ""))
				if not hl_g2.is_empty() and _find_label_by_substr(p_gchk, hl_g2.left(8)) != null:
					gazette_headline_ok = true
				p_gchk.call("close_panel", true)
		_assert(gazette_headline_ok, "Monthly Gazette Popup: displays latest Zhongguancun Gazette headline in popup")
		_completed_steps += 1
		return false

	if _step == 19:
		# 9. 3 槽位存档面板（先备份玩家槽 3 存档，测完无损还原，绝不覆盖销毁真实存档！）
		var slot3_abs: String = ProjectSettings.globalize_path("user://zgc_v2_slot3.json")
		var had_slot3: bool = FileAccess.file_exists(slot3_abs)
		var slot3_backup: PackedByteArray = FileAccess.get_file_as_bytes(slot3_abs) if had_slot3 else PackedByteArray()
		_main.call("_open_ui_panel", "saves")
		var save_btns: Array = []
		_collect_buttons_any(_main.get("_panels"), ["保存到此槽", "覆盖存档槽"], save_btns)
		_assert(save_btns.size() == 3, "Saves modal: renders 3 save slot buttons")
		if save_btns.size() == 3:
			_press_with_confirm(save_btns[2] as Button)
		_send_key(KEY_ESCAPE)
		_send_key(KEY_SPACE)
		var p_s5: Control = _main.get("_panels")
		var jumped_to_full_np: bool = false
		# 先排空第 5 月自动弹出的非商报通知队列；若仍未验证商报跳转，则确定性唤起一次商报验证完整版跳转
		for attempt_g5 in range(2):
			if attempt_g5 == 1:
				if jumped_to_full_np:
					break
				_main.call("_enqueue_monthly_gazette", 1)
				_main.call("_drain_notice_queue")
			var guard_g5: int = 0
			while guard_g5 < 16 and bool(p_s5.visible) and String(p_s5.get("_current_panel")) in ["important_notice", "product_launch", "monthly_gazette"]:
				guard_g5 += 1
				if String(p_s5.get("_current_panel")) == "monthly_gazette" and not jumped_to_full_np:
					var full_np_b: Button = _find_button_by_substr(p_s5, "查阅完整版")
					_assert(full_np_b != null, "Monthly Gazette Popup: renders '查阅完整版' CTA button")
					if full_np_b != null:
						full_np_b.pressed.emit()
						jumped_to_full_np = (bool(p_s5.visible) and String(p_s5.get("_current_panel")) == "newspaper")
						_assert(jumped_to_full_np, "Monthly Gazette Popup: clicking '查阅完整版' switches directly to full newspaper archive")
						_send_key(KEY_ESCAPE)
						continue
				_send_key(KEY_ENTER)
		_assert(jumped_to_full_np, "Monthly Gazette Popup: verified full archive jump on month 5 advance")
		var st_adv: GameState = _main.get("state")
		_assert(st_adv.month == 5, "Advanced to month 5 before reload")
		_main.call("_open_ui_panel", "saves")
		var load_btns: Array = []
		_collect_buttons(_main.get("_panels"), "载入存档", load_btns)
		_assert(load_btns.size() >= 1, "Saves modal: slot 3 load button enabled after save")
		if load_btns.size() >= 1:
			_press_with_confirm(load_btns[load_btns.size() - 1] as Button)
		var st_rel: GameState = _main.get("state")
		_assert(st_rel.month == 4, "Saves modal: loading slot 3 restores month 4 cleanly")
		if had_slot3:
			var wf: FileAccess = FileAccess.open(slot3_abs, FileAccess.WRITE)
			if wf != null:
				wf.store_buffer(slot3_backup)
				wf.close()
		else:
			DirAccess.remove_absolute(slot3_abs)
		_completed_steps += 1
		return false

	if _step == 21:
		# 10. 《中关村商报》快捷键 N + 往期翻阅 + 音乐/音效独立切换 + 开场画卷重播 + 名人堂重开
		_send_key(KEY_N)
		_assert(bool(_main.get("_panels").visible) and String(_main.get("_panels").get("_current_panel")) == "newspaper", "Hotkey N opens Zhongguancun Gazette newspaper")
		var st_np: GameState = _main.get("state")
		_assert(not st_np.newspaper_unread, "Newspaper: opening clears unread indicator")
		var prev_b: Button = _find_button_by_substr(_main.get("_panels"), "往期")
		_assert(prev_b != null, "Newspaper: previous-issue button clickable when >1 issues exist")
		if prev_b != null:
			prev_b.pressed.emit()
			_assert(int(_main.get("_panels").get("_newspaper_idx")) == 1, "Newspaper: clicking previous loads archive issue #1")
		_send_key(KEY_N)
		_assert(not bool(_main.get("_panels").visible), "Hotkey N toggles newspaper closed cleanly")

		_main.call("_open_ui_panel", "settings")
		var bgm_b: Button = _find_button_by_substr(_main.get("_panels"), "音乐开")
		_assert(bgm_b != null and bgm_b.text == "音乐开", "Settings modal: BGM toggle starts as '音乐开'")
		if bgm_b != null:
			bgm_b.pressed.emit()
		var bgm_b_off: Button = _find_button_by_substr(_main.get("_panels"), "音乐关")
		_assert(bgm_b_off != null and bgm_b_off.text == "音乐关", "Settings modal: BGM toggle switches to '音乐关'")
		var saves_entry_b: Button = _find_button_by_substr(_main.get("_panels"), "存档 / 读档")
		_assert(saves_entry_b != null, "Settings modal: houses Save/Load entry button cleanly")
		_send_key(KEY_ESCAPE)

		# 实测 NPC 员工一对一交谈面板 + 友商掌门谈判面板真实按钮点击
		if not st_np.staff.is_empty():
			var tid0: int = int(st_np.staff[0]["id"])
			_main.call("_open_ui_panel", "staff_chat", tid0)
			var talk_b: Button = _find_button_by_substr(_main.get("_panels"), "促膝长谈")
			_assert(talk_b != null, "Staff Chat modal: find heart_talk button")
			if talk_b != null:
				talk_b.pressed.emit()
				_assert(int(st_np.staff[0].get("affection", 40)) >= 50, "Staff Chat modal: clicking heart_talk increases affection")
			_send_key(KEY_ESCAPE)
		if not st_np.rivals.is_empty():
			var rid0: int = int(st_np.rivals[0]["id"])
			_main.call("_open_ui_panel", "rival_interact", rid0)
			var bf_b: Button = _find_button_by_substr(_main.get("_panels"), "设宴结盟")
			_assert(bf_b != null, "Rival Diplomacy modal: find befriend button")
			if bf_b != null:
				bf_b.pressed.emit()
				_assert(int(st_np.rivals[0].get("relation", 0)) >= 30, "Rival Diplomacy modal: clicking befriend improves relation")
			_send_key(KEY_ESCAPE)

		# 验证工厂解锁前 KEY_5 被安全拦回，解锁后 KEY_5 正常打开工厂并能切回 1 地图
		_send_key(KEY_5)
		_assert(not bool(_main.get("_panels").visible), "Progressive Guard: key 5 does not open locked Factory in 1984")
		ProgressionSim.unlock_feature(st_np, "factory")
		_main.call("_sync_all_views")
		_send_key(KEY_5)
		_assert(bool(_main.get("_panels").visible) and String(_main.get("_panels").get("_current_panel")) == "factory", "Top 5-Hub: key 5 opens Factory OEM panel once unlocked")
		# 验证公司视角下点击“地图扩建卖场 →”与“去地图选址建厂 →”能真正切回地图并聚焦对应可扩建地标抽屉
		_send_key(KEY_ESCAPE)
		_main.call("_switch_main_view", "office")
		_main.call("_open_ui_panel", "market")
		var expand_mall_b: Button = _find_button_by_substr(_main.get("_panels"), "地图扩建卖场")
		_assert(expand_mall_b != null, "Market modal: find expand mall button")
		if expand_mall_b != null:
			expand_mall_b.pressed.emit()
			_assert(String(_main.get("active_view")) == "city", "Expand Mall: switches from office view back to City Map")
			_assert(bool(_main.get("_panels").visible) and String(_main.get("_panels").get("_current_panel")) == "landmark" and int(_main.get("_panels").get("_current_arg")) >= 0, "Expand Mall: focuses and opens actionable mall landmark drawer")
		_send_key(KEY_ESCAPE)
		_main.call("_switch_main_view", "office")
		_main.call("_open_ui_panel", "factory")
		var expand_fac_b: Button = _find_button_by_substr(_main.get("_panels"), "地图")
		_assert(expand_fac_b != null, "Factory modal: find goto-map factory button")
		if expand_fac_b != null:
			expand_fac_b.pressed.emit()
			_assert(String(_main.get("active_view")) == "city", "Expand Factory: switches from office view back to City Map")
			_assert(bool(_main.get("_panels").visible) and String(_main.get("_panels").get("_current_panel")) == "landmark" and int(_main.get("_panels").get("_current_arg")) >= 0, "Expand Factory: focuses and opens actionable factory landmark drawer")
		_send_key(KEY_1)
		_assert(not bool(_main.get("_panels").visible) and String(_main.get("active_view")) == "city", "Top 5-Hub: key 1 returns cleanly to City Map")

		# 验证 +3月 智能季推按钮存在并能正常连推（遇事自动停）
		var m_before: int = st_np.turn_index
		var qtr_b: Button = _find_button_by_substr(_main.get("_game_layer"), "+3月")
		_assert(qtr_b != null, "Bottom Dock: +3M smart advance button exists")
		if qtr_b != null:
			qtr_b.pressed.emit()
			_assert(st_np.turn_index > m_before and st_np.turn_index <= m_before + 3, "Bottom Dock: +3M advances 1..3 months cleanly")
		if not st_np.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_np, 0)
		if bool(_main.get("_panels").visible):
			_send_key(KEY_ESCAPE)

		_main.call("_open_ui_panel", "settings")
		var mute_b: Button = _find_button_by_substr(_main.get("_panels"), "音效开")
		_assert(mute_b != null and mute_b.text == "音效开", "Settings modal: SFX toggle starts as '音效开'")
		if mute_b != null:
			mute_b.pressed.emit()
		var mute_b_off: Button = _find_button_by_substr(_main.get("_panels"), "音效关")
		_assert(mute_b_off != null and mute_b_off.text == "音效关", "Settings modal: SFX toggle switches to '音效关'")
		_send_key(KEY_ESCAPE)

		_main.call("_open_ui_panel", "ending")
		var restart_b: Button = _find_button_by_substr(_main.get("_panels"), "开启新一局")
		_assert(restart_b != null, "Ending modal: find restart button")
		if restart_b != null:
			restart_b.pressed.emit()
		_assert(bool(_main.get("_start_screen").visible), "Ending modal: restart returns cleanly to Start Screen")

		# 验证开场历史画卷可重播并能通过按钮正常关闭
		_main.call("_show_intro_scroll")
		var intro_ov: Control = _main.get("_intro_overlay")
		_assert(intro_ov != null and intro_ov.visible, "Intro Scroll Overlay: opens on demand")
		_assert(_find_label_by_substr(intro_ov, "中关村四十三载创业史画卷") != null, "V2.8 Intro Scroll: renders warm parchment scroll title '中关村四十三载创业史画卷'")
		intro_ov.call("jump_to_progress", 0.55)
		intro_ov.call("_finish")
		_assert(not intro_ov.visible, "Intro Scroll Overlay: closes cleanly on finish")

		# P1-10：验证 2024 年 20 只已挂牌科创股全部渲染且无 12 只硬截断
		_main.call("_on_start_new_game")
		var st_20: GameState = _main.get("state")
		st_20.year = 2024
		st_20.month = 6
		_main.call("_open_ui_panel", "stocks")
		var stock_lbls: int = _count_labels_with_substr(_main.get("_panels"), "ZGC60")
		_assert(stock_lbls >= 20, "P1-10 Stocks Terminal: renders all 20 listed stocks without 12-row truncation (got %d)" % stock_lbls)
		_send_key(KEY_ESCAPE)

		# 商业设置面板校验：打开系统设置并验证窗口模式 / UI 缩放 / 3D 画质 / 诊断入口
		_main.call("_open_ui_panel", "settings")
		var power_btn: Button = _find_button_by_substr(_main.get("_panels"), "节能 30")
		if power_btn != null:
			power_btn.pressed.emit()
		_assert(_main.get("_audio").frame_limit == 30, "Settings applies battery-saving cap")
		var balanced_btn: Button = _find_button_by_substr(_main.get("_panels"), "均衡 60")
		if balanced_btn != null:
			balanced_btn.pressed.emit()
		_assert(_main.get("_audio").frame_limit == 60, "Settings restores balanced cap")
		var fs_toggle: Button = _find_button_by_substr(_main.get("_panels"), "无边框全屏")
		var sc_btn: Button = _find_button_by_substr(_main.get("_panels"), "115%")
		var gq_btn: Button = _find_button_by_substr(_main.get("_panels"), "流畅(核显)")
		var pop_btn: Button = _find_button_by_substr(_main.get("_panels"), "每月商报+重要快报")
		var dir_btn: Button = _find_button_by_substr(_main.get("_panels"), "打开存档与日志目录")
		_assert(bool(_main.get("_panels").visible) and fs_toggle != null and sc_btn != null and gq_btn != null and pop_btn != null and dir_btn != null, "Release Check: Settings modal opens with window mode, UI scale, 3D quality, popup mode & save-dir controls")
		var launch_only_btn: Button = _find_button_by_substr(_main.get("_panels"), "仅自研发布")
		if launch_only_btn != null:
			launch_only_btn.pressed.emit()
		_assert(String(_main.get("_audio").get("popup_notice_mode")) == "launch_only", "Monthly Gazette Settings: clicking '仅自研发布' switches popup_notice_mode to launch_only")
		var pop_btn_back: Button = _find_button_by_substr(_main.get("_panels"), "每月商报+重要快报")
		if pop_btn_back != null:
			pop_btn_back.pressed.emit()
		_assert(String(_main.get("_audio").get("popup_notice_mode")) == "all", "Monthly Gazette Settings: clicking '每月商报+重要快报' restores popup_notice_mode to all")
		_send_key(KEY_ESCAPE)

		# 引导 4 步全部完成后应显示「✓ 起步完成」反馈卡与时代事件预告
		var st_d: GameState = _main.get("state")
		st_d.staff.append({"id": 1, "name": "测试员", "room": "lab", "loyalty": 80, "monthly_salary": 600})
		st_d.agencies.append({"pid": 58, "name": "测试代理", "stock": 10, "months_left": 12, "cost_price": 500, "sell_price": 750, "max_price": 1000, "category_id": 0, "quality": 50})
		st_d.active_projects.append({"id": 1, "name": "测试项目", "category_id": 0, "progress": 10.0, "focus": [4, 3, 3]})
		st_d.owned_sites.append({"landmark_id": 2, "name": "华成无线电产业基地", "mode": "rent", "role": "factory", "level": 1, "staff_capacity": 16, "factory_capacity": 480, "monthly_rent": 3000})
		_main.call("_sync_all_views")
		_main.call("_refresh_guide_card")
		# 复评 F3（修复第 2 轮）：这两条断言原来会靠一具「已排队删除」的僵尸标签通过
		# （插桩实测 label_ancestor_queued=true），所以改用 _find_live_label_by_substr：
		# 祖先链里只要有排队删除的节点，就不接受那个标签。
		var done_lbl: Label = _find_live_label_by_substr(_main, "起步完成")
		_assert(done_lbl != null, "Guide: 4 步完成后显示「起步完成」反馈卡")
		var hint_lbl: Label = _find_live_label_by_substr(_main, "时代事件弹窗")
		_assert(hint_lbl != null, "Guide: 完成反馈卡预告下一个时代事件弹窗")
		_assert(bool(_main.get("_guide_card").visible), "Guide: 完成反馈卡可见")

		# 终审 F3：上面两条断言会靠一个「已排队删除、随时会消失」的旧节点通过。
		# 这里直接查节点本身：必须真实存在、未被排队删除、且在树内可见。
		var done_card: PanelContainer = _main.get("_onboarding_done_card")
		_assert(done_card != null and is_instance_valid(done_card) and not done_card.is_queued_for_deletion(), "Guide: 完成反馈卡节点真实存在（未被排队删除）")
		_assert(done_card != null and done_card.is_visible_in_tree(), "Guide: 完成反馈卡在树内可见")
		# 「卡被藏起来」和「卡是空卡」在 _has_visible_content 里都返回 false，
		# 所以必须先看可见性：卡不可见是合法状态，卡可见就必须真的有内容。
		var gc_done: Control = _main.get("_guide_card")
		_assert(not bool(gc_done.visible) or _has_visible_content(gc_done), "Guide: 引导卡可见时必须有可见内容（不是空卡）")

		_completed_steps += 1
		return false

	if _step == 23:
		# 11. 新手引导第 4 步「立即前往」应切到城市地图并聚焦可租地标抽屉
		var st_g: GameState = _main.get("state")
		if bool(_main.get("_panels").visible):
			_main.get("_panels").call("close_panel", true)
		# 引导卡在弹窗/吐司可见时会跳过重建，先收干净才能拿到真实的新手引导卡
		var toast_c: Control = _main.get("_toast_panel")
		if toast_c != null:
			toast_c.visible = false
		st_g.year = 1984
		st_g.month = 1
		st_g.staff.clear()
		st_g.agencies.clear()
		st_g.active_projects.clear()
		st_g.own_products.clear()
		st_g.owned_sites.clear()
		st_g.history = [{"overflow_pct": 10}, {"overflow_pct": 20}]
		st_g.last_store_overflow_pct = 20
		st_g.staff.append({"id": 1, "name": "测试员", "room": "lab", "loyalty": 80, "monthly_salary": 600})
		st_g.agencies.append({"pid": 58, "name": "测试代理", "stock": 10, "months_left": 12, "cost_price": 500, "sell_price": 750, "max_price": 1000, "category_id": 0, "quality": 50})
		st_g.active_projects.append({"id": 1, "name": "测试项目", "category_id": 0, "progress": 10.0, "focus": [4, 3, 3]})
		st_g.owned_sites.append({"landmark_id": 0, "name": "中华商业楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		_main.call("_sync_all_views")
		_main.call("_refresh_guide_card")
		var goal_lbl: Label = _find_label_by_substr(_main.get("_guide_card"), "扩租第 2 座")
		_assert(goal_lbl != null, "Guide: 第 4 步引导卡显示「扩租第 2 座」目标")
		var go_b: Button = _find_button_by_substr(_main, "立即前往")
		_assert(go_b != null, "Guide: 第 4 步引导卡有「立即前往」按钮")
		# 先切到办公视图：这样「切到城市地图」这条断言才真的可证伪（而不是碰巧本来就在地图视图）
		_main.call("_switch_main_view", "office")
		if go_b != null:
			go_b.pressed.emit()
		_assert(String(_main.get("active_view")) == "city", "Guide: 第 4 步「立即前往」切到城市地图")
		_assert(bool(_main.get("_panels").visible) and String(_main.get("_panels").get("_current_panel")) == "landmark", "Guide: 第 4 步打开可租地标抽屉")
		var arg_lm: int = int(_main.get("_panels").get("_current_arg"))
		var owned_ids: Array = []
		for s_it in st_g.owned_sites:
			owned_ids.append(int(s_it.get("landmark_id", -1)))
		_assert(arg_lm >= 0 and not owned_ids.has(arg_lm), "Guide: 地标抽屉指向一个玩家尚未拥有的可租地标")
		_completed_steps += 1
		return false

	if _step == 25:
		# 结构占位步：把旧的哨兵块换成普通收尾，真正的断言在 27 / 29，哨兵在 31
		return false

	if _step == 27:
		# 13. 引导回退：完成过 4 步后某一步重新变未完成（退租 / 解聘），引导卡必须恢复可点
		var st_r: GameState = _main.get("state")
		if bool(_main.get("_panels").visible):
			_main.get("_panels").call("close_panel", true)
		var toast_r: Control = _main.get("_toast_panel")
		if toast_r != null:
			toast_r.visible = false
		if not bool(_main.get("_onboarding_done_shown")):
			# 确保完成反馈卡真的显示过一次，否则测不到粘性隐藏
			while st_r.owned_sites.size() < 2:
				st_r.owned_sites.append({"landmark_id": st_r.owned_sites.size(), "name": "测试楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
			_main.call("_sync_all_views")
			_main.call("_refresh_guide_card")
		# 模拟退租：owned_sites 回到 1 座 → 第 4 步重新未完成
		while st_r.owned_sites.size() > 1:
			st_r.owned_sites.pop_back()
		_main.call("_sync_all_views")
		_main.call("_refresh_guide_card")
		_assert(bool(_main.get("_guide_card").visible), "Guide: 引导回退后引导卡可见")
		_assert(bool(_main.get("_guide_box").visible), "Guide: 引导回退后引导内容盒恢复可见")
		var go_r: Button = _find_button_by_substr(_main, "立即前往")
		_assert(go_r != null and go_r.is_visible_in_tree(), "Guide: 引导回退后「立即前往」真实可点（在树内可见）")
		_assert(_main.get("_onboarding_done_card") == null, "Guide: 引导回退后清掉过期的完成反馈卡")
		# 完成卡的 3 秒到点回调：直接调用它，验证它不会把回退后的引导卡藏掉
		# （真实运行里它由 tween 在 3 秒后触发，headless 下墙钟不可靠，所以这里显式调用）
		# 先确认方法还在：直接 call() 一个不存在的方法会抛 SCRIPT ERROR 并中断本步后续断言，
		# 只剩哨兵一条红、诊断信息全丢（Task 8 评审建议）。
		var has_hide_done: bool = _main.has_method("_hide_done_card_if_still_done")
		_assert(has_hide_done, "Guide: main 仍提供 _hide_done_card_if_still_done（完成卡到点回调入口未被删）")
		if has_hide_done:
			_main.call("_hide_done_card_if_still_done")
		_assert(bool(_main.get("_guide_card").visible), "Guide: 完成卡的到点回调不会把回退后的引导卡藏掉")
		_completed_steps += 1
		return false

	if _step == 29:
		# 14. lease_only 兜底：占满所有可租楼时，只回地图，绝不把玩家领到自己的楼上
		# 几何断言放在这里：第 27 步重建的引导卡已经过两帧布局，尺寸是最终值
		var gc_g: Control = _main.get("_guide_card")
		# 槽位的像素预算是在「窗口模式」的字体度量下定的；headless 下 SystemFont 拿不到真实垂直度量
		# （同一行 33px vs 窗口 15px），引导卡在 headless 被撑到 142px、真实游戏里只有 83px。
		# 所以这里不比较绝对像素，而比较「卡片高度 vs 内容自然高度」：两边用同一套字体度量，
		# 与运行环境无关；只有把卡片硬撑高（custom_minimum_size=520×200）才会红。
		var gb_g: Control = _main.get("_guide_box")
		var sb_g: StyleBox = gc_g.get_theme_stylebox("panel")
		var content_h: float = gb_g.get_combined_minimum_size().y + sb_g.get_margin(SIDE_TOP) + sb_g.get_margin(SIDE_BOTTOM)
		# 前置：引导卡此刻必须真的可见，否则下面两条几何断言会在「卡片被藏起来」时空洞通过。
		_assert(gc_g != null and gc_g.visible and gc_g.is_visible_in_tree(), "Guide: 几何断言前引导卡确实可见（避免卡片被藏时空洞通过）")
		# 内容自然高度里已经含了 padding，所以这一条只挡 custom_minimum_size 型硬撑高，
		# 挡不住「加大 pad_y 把卡撑高」——那种撑高靠下一条的 padding 预算拦。
		_assert(gc_g.size.y <= content_h + 0.5, "Guide: 引导卡高度不超过内容自然高度（没有被 custom_minimum_size 硬撑高）")
		# padding 预算：与字体度量无关，纯查样式盒的上下内边距合计。
		# 引导卡槽位只有 74→168 共 94px，padding 撑大就会把卡底推下去压住地图顶部标签行。
		var pad_v: float = sb_g.get_margin(SIDE_TOP) + sb_g.get_margin(SIDE_BOTTOM)
		_assert(pad_v <= 12.0, "Guide: 引导卡 panel 样式的上下内边距合计 ≤12px（padding 不会把卡撑高压住地图标签）")
		_assert(gc_g.get_global_rect().position.y >= 70.0, "Guide: 引导卡实际顶边不低于 y=70（不压顶部 HUD，got=%s）" % str(gc_g.get_global_rect()))
		var st_l: GameState = _main.get("state")
		var data_l: DataLoader = _main.get("data")
		if bool(_main.get("_panels").visible):
			_main.get("_panels").call("close_panel", true)
		st_l.owned_sites.clear()
		for lm in data_l.landmarks:
			if not EstateSim.is_landmark_open(lm, st_l.year):
				continue
			if not EstateSim.allowed_roles_for_landmark(lm).has("store"):
				continue
			if EstateSim.is_vacant_plot(lm):
				continue
			st_l.owned_sites.append({"landmark_id": int(lm["id"]), "name": String(lm["name"]), "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		_main.call("_sync_all_views")
		_main.call("_switch_main_view", "office")
		_main.get("_panels").call("request_map_for_role", "store", true)
		_assert(String(_main.get("active_view")) == "city", "Guide: 无可租楼时 lease_only 仍切回城市地图")
		_assert(not bool(_main.get("_panels").visible), "Guide: 无可租楼时不开地标抽屉（绝不落到玩家自己的楼）")
		var toast_l: Control = _main.get("_toast_panel")
		_assert(toast_l != null and toast_l.visible, "Guide: 无可租楼时给出地图提示吐司")
		_completed_steps += 1
		return false

	if _step == 31:
		# 16. F2 回归场景（复评「修复第 2 轮」新增）：引导回退 → 在完成卡 3 秒窗口内再完成 4 步，
		#    引导卡要么不可见、要么有可见内容，绝不出现「空卡」。
		#
		# 场景为什么能杀死 M2 变异（把 main.gd 早退分支的守卫改回无条件 `_guide_card.visible = true`）：
		#   回退时 _refresh_guide_card 释放了完成反馈卡（_onboarding_done_card 置空），
		#   再完成 4 步时 _show_onboarding_done_card 走「已经显示过」的早退分支：
		#   正确实现必须把引导卡藏起来（内容盒此刻已被清空 → 点亮就是一张空卡），
		#   M2 会无条件点亮引导卡 → 空卡 → 本块变红。
		# 时序确定化：整个场景在同一次 _process 调用里跑完（tween 只在帧间推进，
		# 完成卡的 3 秒到点回调不可能插进来），并用一次显式的 _on_start_new_game 复位一次性标志，
		# 所以「仍在 3 秒展示窗口内」是确定的，不依赖 headless 墙钟。
		var st_f2: GameState = null
		_main.call("_on_start_new_game")
		st_f2 = _main.get("state")
		if bool(_main.get("_panels").visible):
			_main.get("_panels").call("close_panel", true)
		var toast_f2: Control = _main.get("_toast_panel")
		if toast_f2 != null:
			toast_f2.visible = false
		# ① 4 步全部完成 → 完成反馈卡第一次出现
		st_f2.staff.append({"id": 1, "name": "测试员", "room": "lab", "loyalty": 80, "monthly_salary": 600})
		st_f2.agencies.append({"pid": 58, "name": "测试代理", "stock": 10, "months_left": 12, "cost_price": 500, "sell_price": 750, "max_price": 1000, "category_id": 0, "quality": 50})
		st_f2.active_projects.append({"id": 1, "name": "测试项目", "category_id": 0, "progress": 10.0, "focus": [4, 3, 3]})
		# 新开局自带 1 座起步楼，第 4 步的判定是 owned_sites.size() >= 2，所以补到 2 座即为「4 步全完成」
		while st_f2.owned_sites.size() < 2:
			st_f2.owned_sites.append({"landmark_id": 100 + st_f2.owned_sites.size(), "name": "测试楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		_main.call("_sync_all_views")
		_main.call("_refresh_guide_card")
		_assert(bool(_main.get("_onboarding_done_shown")), "Guide F2: 完成反馈卡确实显示过一次（一次性标志置位）")
		var done_card_f2: PanelContainer = _main.get("_onboarding_done_card")
		_assert(done_card_f2 != null and is_instance_valid(done_card_f2) and not done_card_f2.is_queued_for_deletion(), "Guide F2: 完成反馈卡节点真实存在（未被排队删除）")
		# ② 引导回退：退到只剩 1 座楼 → 第 4 步重新变未完成 → 过期的完成反馈卡被释放
		while st_f2.owned_sites.size() > 1:
			st_f2.owned_sites.pop_back()
		_main.call("_sync_all_views")
		_main.call("_refresh_guide_card")
		_assert(bool(_main.get("_guide_card").visible), "Guide F2: 回退后引导卡恢复可见")
		_assert(bool(_main.get("_guide_box").visible), "Guide F2: 回退后引导内容盒恢复可见")
		_assert(_main.get("_onboarding_done_card") == null, "Guide F2: 回退后过期的完成反馈卡被释放")
		# ③ 仍处在完成卡的 3 秒展示窗口内（显式断言把时序钉死，不等墙钟）
		_assert(not bool(_main.get("_onboarding_done_hidden")), "Guide F2: 完成卡仍在 3 秒展示窗口内（到点回调未触发）")
		# ④ 在窗口内再完成 4 步 → 早退分支：引导卡要么被藏起来，要么真有内容，绝不是空卡
		while st_f2.owned_sites.size() < 2:
			st_f2.owned_sites.append({"landmark_id": 100 + st_f2.owned_sites.size(), "name": "测试楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		_main.call("_sync_all_views")
		_main.call("_refresh_guide_card")
		var gc_f2: Control = _main.get("_guide_card")
		var gb_f2: Control = _main.get("_guide_box")
		_assert(gb_f2 != null and gb_f2.get_child_count() == 0, "Guide F2: 再完成 4 步后引导内容盒已被清空（此刻引导卡若可见就是空卡）")
		_assert(not bool(gc_f2.visible) or _has_visible_content(gc_f2), "Guide F2: 回退后再完成 4 步，引导卡要么不可见、要么有可见内容（绝不出现空卡）")
		# ⑤ 完成卡的 3 秒窗口到期（显式调用到点回调，不用墙钟）后再刷新一次：
		#    完成卡已被回退释放 + 窗口已过，早退分支的另一条腿同样不许把引导卡点亮成空卡
		var has_hide_done_f2: bool = _main.has_method("_hide_done_card_if_still_done")
		_assert(has_hide_done_f2, "Guide F2: main 仍提供 _hide_done_card_if_still_done（完成卡到点回调入口未被删）")
		if has_hide_done_f2:
			_main.call("_hide_done_card_if_still_done")
		_main.call("_refresh_guide_card")
		_assert(not bool(gc_f2.visible) or _has_visible_content(gc_f2), "Guide F2: 完成卡窗口到期后再刷新，引导卡要么不可见、要么有可见内容（绝不出现空卡）")
		_completed_steps += 1
		return false

	if _step == 33:
		# 15. 第二局：一次性标志必须随新开局重置，完成反馈卡要能再次出现
		var st_n: GameState = null
		_main.call("_on_start_new_game")
		st_n = _main.get("state")
		if bool(_main.get("_panels").visible):
			_main.get("_panels").call("close_panel", true)
		var toast_n: Control = _main.get("_toast_panel")
		if toast_n != null:
			toast_n.visible = false
		st_n.staff.append({"id": 1, "name": "测试员", "room": "lab", "loyalty": 80, "monthly_salary": 600})
		st_n.agencies.append({"pid": 58, "name": "测试代理", "stock": 10, "months_left": 12, "cost_price": 500, "sell_price": 750, "max_price": 1000, "category_id": 0, "quality": 50})
		st_n.active_projects.append({"id": 1, "name": "测试项目", "category_id": 0, "progress": 10.0, "focus": [4, 3, 3]})
		while st_n.owned_sites.size() < 2:
			st_n.owned_sites.append({"landmark_id": st_n.owned_sites.size(), "name": "测试楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		_main.call("_sync_all_views")
		_main.call("_refresh_guide_card")
		# 复评 F3（修复第 2 轮）：同第 21 步，完成卡的标签断言不接受祖先链里有排队删除节点的标签。
		var done_n: Label = _find_live_label_by_substr(_main, "起步完成")
		_assert(done_n != null, "Guide: 第二局完成 4 步后完成反馈卡再次出现")
		var hint_n: Label = _find_live_label_by_substr(_main, "时代事件弹窗")
		_assert(hint_n != null, "Guide: 第二局完成反馈卡仍预告时代事件弹窗")
		_completed_steps += 1
		return false

	if _step == 34:
		# 17. 3D 视口等比缩放 / 慢拖拽防误触 / 弹窗→抽屉切换热键同步 / BGM 淡入期间调音不回跳
		var cv: Control = _main.get("_city_view")
		var svp_t: SubViewport = cv.get("_sub_vp")
		var saved_size: Vector2 = cv.size
		var saved_q: String = String(cv.get("_graphics_quality"))
		# ① 超宽屏低画质下等比封顶，SubViewport 宽高比与控件严格一致，且各档位 positional_shadow_atlas_size 均为 0
		cv.size = Vector2(2560, 1080)
		for qt in ["low", "medium", "high"]:
			cv.call("set_graphics_quality", qt)
			_assert(svp_t.positional_shadow_atlas_size == 0, "3D Quality [%s]: positional_shadow_atlas_size remains 0" % qt)
		var image_rect: TextureRect = cv.get("_vp_rect")
		cv.call("_sync_antialiasing", Vector2i(3840, 2160))
		_assert(svp_t.msaa_3d == Viewport.MSAA_DISABLED and image_rect.material is ShaderMaterial, "4K uses edge antialiasing without a multisample buffer")
		cv.call("_sync_antialiasing", Vector2i(2560, 1440))
		_assert(svp_t.msaa_3d == Viewport.MSAA_2X and image_rect.material == null, "2K restores MSAA and removes the 4K filter")
		cv.call("set_graphics_quality", "low")
		var want_aspect: float = 2560.0 / 1080.0
		var got_aspect: float = float(svp_t.size.x) / maxf(1.0, float(svp_t.size.y))
		_assert(absf(got_aspect - want_aspect) < 0.02, "3D SubViewport: low-quality ultrawide clamp preserves aspect ratio (want=%.3f got=%.3f)" % [want_aspect, got_aspect])
		cv.size = saved_size
		cv.call("set_graphics_quality", saved_q)
		# ② 左键慢拖累计 >5px（每次仅移动 2px）必须识别为拖拽，松手不触发地标点击
		var dn: InputEventMouseButton = InputEventMouseButton.new()
		dn.button_index = MOUSE_BUTTON_LEFT
		dn.pressed = true
		dn.position = Vector2(300, 300)
		cv.call("_gui_input", dn)
		for step_i in range(1, 5):
			var mv: InputEventMouseMotion = InputEventMouseMotion.new()
			mv.position = Vector2(300.0 + float(step_i) * 2.0, 300.0)
			cv.call("_gui_input", mv)
		_assert(bool(cv.get("_drag_moved")), "3D Input: cumulative slow LMB drag (>5px) sets _drag_moved=true")
		var up: InputEventMouseButton = InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.pressed = false
		up.position = Vector2(308, 300)
		cv.call("_gui_input", up)
		# ③ 居中弹窗直接切到地标抽屉时，背景磨砂与键盘导航禁用状态保持同步，且抽屉模式卸载模糊材质
		var panels_sw: Control = _main.get("_panels")
		_main.call("_open_ui_panel", "research")
		_assert(not bool(cv.get("keyboard_nav_enabled")), "UI Overlay Sync: modal open disables map keyboard_nav_enabled")
		_main.call("_open_ui_panel", "landmark", 0)
		var bd_sw: ColorRect = panels_sw.get("_backdrop")
		_assert(not bool(cv.get("keyboard_nav_enabled")) and bd_sw.material == null, "UI Overlay Sync: modal->drawer keeps keyboard_nav disabled & detaches blur shader")
		panels_sw.call("close_panel", true)
		_assert(bool(cv.get("keyboard_nav_enabled")), "UI Overlay Sync: closing drawer restores map keyboard_nav_enabled")
		# ④ BGM 跨时代淡入期间拖动音量滑块必须立即生效且不会被未完成的旧淡入 tween 覆盖
		var au: Node = _main.get("_audio")
		if au != null:
			var orig_v: float = float(au.get("bgm_volume"))
			au.call("set_era_year", 1995)
			au.call("set_bgm_volume", 0.35, false)
			_assert(is_equal_approx(float(au.get("bgm_volume")), 0.35) and au.get("_bgm_fade_tween") == null, "Audio Fix: set_bgm_volume during crossfade cleanly commits target volume")
			au.call("set_bgm_volume", orig_v, false)
		_completed_steps += 1
		return false

	if _step == 35:
		_main.call("_on_start_new_game")
		var trade_state: GameState = _main.get("state")
		var trade_panels: Control = _main.get("_panels")
		trade_panels.call("close_panel", true)
		_main.call("_refresh_guide_card")
		var skip_guide := _find_button_by_substr(_main.get("_guide_card"), "看主线")
		if skip_guide != null:
			skip_guide.pressed.emit()
		_assert(trade_state.guide_paused and not GuideSteps.next_step(trade_state).is_empty(), "Guide: pausing does not grant completion")
		_main.call("_open_ui_panel", "report", 0)
		var restore_guide := _find_button_by_substr(trade_panels, "恢复引导")
		if restore_guide != null:
			restore_guide.pressed.emit()
		_assert(restore_guide != null and not trade_state.guide_paused, "Guide: restore from report")
		var open_trade := _find_button_by_substr(trade_panels.get("_modal_body"), "季度合约")
		if open_trade != null:
			open_trade.pressed.emit()
		var sign_trade := trade_panels.get("_modal_body").find_child("Sign_volume", true, false) as Button
		var before_fee := trade_state.cash
		if sign_trade != null:
			sign_trade.pressed.emit()
		_assert(sign_trade != null and trade_state.cash == before_fee and trade_state.contract_book.is_empty(), "Contract: first click only confirms price")
		if sign_trade != null:
			sign_trade.pressed.emit()
		_assert(trade_state.cash < before_fee and _find_live_label_by_substr(trade_panels, "剩余 3 个月") != null, "Contract: second click opens progress and pays once")
		var to_shelf := _find_button_by_substr(trade_panels, "前往卖场调整")
		if to_shelf != null:
			to_shelf.pressed.emit()
		_assert(String(trade_panels.get("_current_panel")) == "market", "Contract: stocking shortcut opens market")
		trade_panels.call("close_panel", true)
		var borrower := TurnEngine.create_new_game(_main.get("data"), "comeback", "还款测试", 1331)
		var repayment := FinanceStocksView.repayment_button(borrower, _main.get("data"), borrower.cash, "提前还款", func(_result: Dictionary, _sound: String) -> void: pass)
		_main.add_child(repayment)
		var available_before := borrower.cash
		repayment.pressed.emit()
		_assert(borrower.cash == available_before and repayment.text.contains("确认还款"), "Debt: warn before spending the last cash")
		repayment.pressed.emit()
		_assert(borrower.cash == 0 and borrower.month_ledger.financing_out == available_before, "Debt: confirmed override posts a single payment")
		repayment.queue_free()
		# 18. 覆盖此前缺失的 estate（房产总览）与 report（总裁驾驶舱）真实按钮点击与状态断言
		# 先开启干净新局，避免第 33 步为快速测试引导而手工拼装的最小 stub 字典污染后续面板渲染
		_main.call("_on_start_new_game")
		var st_er: GameState = _main.get("state")
		var data_er: DataLoader = _main.get("data")
		var panels_er: Control = _main.get("_panels")
		if bool(panels_er.visible):
			panels_er.call("close_panel", true)
		# (a) estate 房产总览面板：校验已竣工地标/空地卡片与真实按钮跳转地图地标抽屉
		_main.call("_switch_main_view", "office")
		_main.call("_open_ui_panel", "estate")
		_assert(bool(panels_er.visible) and String(panels_er.get("_current_panel")) == "estate", "Estate modal: opens cleanly from office view")
		var open_lm_cnt: int = 0
		for lm_e in data_er.landmarks:
			if EstateSim.is_landmark_open(lm_e, st_er.year):
				open_lm_cnt += 1
		var est_rows: Array = _collect_master_rows(panels_er.get("_modal_body"))
		_assert(est_rows.size() == open_lm_cnt and open_lm_cnt >= 1, "Estate modal: MasterDetail left list renders all %d open landmark/vacant-land rows (got %d)" % [open_lm_cnt, est_rows.size()])
		_assert(_find_label_by_substr(panels_er, "待拍空地") != null or _find_label_by_substr(panels_er, "已入驻") != null, "Estate modal: renders site/vacant-land status badges")
		var est_act_b: Button = _find_button_by_substr(panels_er, "查看入驻方案")
		if est_act_b == null:
			est_act_b = _find_button_by_substr(panels_er, "管理 / 扩建")
		_assert(est_act_b != null, "Estate modal: find real landmark action button")
		if est_act_b != null:
			est_act_b.pressed.emit()
		_assert(String(_main.get("active_view")) == "city" and bool(panels_er.visible) and String(panels_er.get("_current_panel")) == "landmark", "Estate modal: clicking site action switches to city view and opens landmark drawer")
		_send_key(KEY_ESCAPE)
		_assert(not bool(panels_er.visible), "Estate flow: Esc closes opened landmark drawer")

		# (b) report 总裁驾驶舱面板：校验 KPI、现金流趋势图、财富榜与名人堂跳转按钮
		if st_er.history.is_empty():
			st_er.history.append({
				"date": st_er.date_string(), "turn": st_er.turn_index,
				"revenue": 18000, "units": 24, "payroll": 600, "rent": 1800,
				"interest": 0, "fixed_cost": 2400, "net_delta": 15600,
				"cash_end": st_er.cash, "debt_end": st_er.debt, "reputation": st_er.reputation,
			})
		_main.call("_open_ui_panel", "report")
		_assert(bool(panels_er.visible) and String(panels_er.get("_current_panel")) == "report", "Report modal: opens cleanly")
		_assert(_find_label_by_substr(panels_er, "公司净资产") != null and _find_label_by_substr(panels_er, "中关村财富排名") != null, "Report modal: renders financial & ranking KPI tiles")
		_assert(_find_label_by_substr(panels_er, "当前终局预估评级") != null and _find_label_by_substr(panels_er, "双轨主线任务") != null, "V2.8 Cockpit: renders final grade forecast KPI and 4-era dual-track quest cockpit")
		_assert(_find_cashflow_chart(panels_er.get("_modal_body")) != null, "Report modal: renders CashflowChart widget")
		_assert(_find_label_by_substr(panels_er, "实时财富榜") != null and _find_label_by_substr(panels_er, "创业里程碑成就") != null, "Report modal: renders company rankings and milestones")
		var ev_diag: Dictionary = ProgressionSim.evaluate_final_score(st_er, data_er)
		_assert(_find_live_label_by_substr(panels_er, "冲榜诊断卡") != null, "Cockpit Diagnosis: renders 6-dimension diagnosis card in report overview")
		var bd_diag: Array = ev_diag.get("breakdown", [])
		# 维度数由 core 的 breakdown 决定（加入实业根基分项后为 7 维），不得写死。
		var all_bd_ok: bool = bd_diag.size() >= 6
		for bd_it in bd_diag:
			var bd_t: String = String((bd_it as Dictionary).get("title", ""))
			if bd_t.is_empty() or _find_live_label_by_substr(panels_er, bd_t) == null:
				all_bd_ok = false
				break
		_assert(all_bd_ok, "Cockpit Diagnosis: renders every score breakdown dimension")
		if ev_diag.has("next_grade") and not String(ev_diag.get("next_grade", "")).is_empty() and int(ev_diag.get("points_to_next_grade", 0)) > 0:
			_assert(_find_live_label_by_substr(panels_er, "还差") != null, "Cockpit Diagnosis: renders points_to_next_grade gap prompt")
		var sc_btn_chk: Button = _find_button_by_substr(panels_er, "提升【")
		_assert(_find_live_label_by_substr(panels_er, "短板冲榜直达") != null and sc_btn_chk != null, "Cockpit Diagnosis: renders bottleneck shortcut buttons for non-bankrupt non-SSS state")
		var hof_b: Button = _find_button_by_substr(panels_er, "中关村名人堂评价")
		_assert(hof_b != null, "Report modal: find '中关村名人堂评价' button")
		if hof_b != null:
			hof_b.pressed.emit()
		_assert(bool(panels_er.visible) and String(panels_er.get("_current_panel")) == "ending", "Report modal: clicking Hall of Fame button opens ending panel")
		_assert(_find_label_by_substr(panels_er, "净资产绝对值+排名") != null and _find_label_by_substr(panels_er, "并购与制造生态") != null, "V2.8 Ending: renders 6-dimension 104-point progress breakdown")
		var eco_sub_l: Label = _find_label_by_substr(panels_er, "峰会大奖")
		_assert(eco_sub_l != null and (eco_sub_l.get_parent() as Control).custom_minimum_size.x >= 238.0, "WrapUp1_EndingSubtitleFit: ending breakdown label column >=238px so '峰会大奖' fits without ellipsis")
		_send_key(KEY_ESCAPE)
		_assert(not bool(panels_er.visible), "Report flow: Esc closes ending panel cleanly")

		# 验证短板冲榜直达按钮跳转有效性（不触发 unknown panel_id 错误）
		_main.call("_open_ui_panel", "report", 0)
		var sc_btn_go: Button = _find_button_by_substr(panels_er, "提升【")
		if sc_btn_go != null:
			sc_btn_go.pressed.emit()
		var cur_p_after_sc: String = String(panels_er.get("_current_panel"))
		var rep_tab_after_sc: int = int(panels_er.get("_report_tab"))
		_assert(bool(panels_er.visible) and (cur_p_after_sc in ["research", "stocks", "market", "rivalry"] or (cur_p_after_sc == "report" and rep_tab_after_sc == 3)), "Cockpit Diagnosis: shortcut button navigates cleanly to valid panel/tab (got '%s' tab=%d)" % [cur_p_after_sc, rep_tab_after_sc])
		panels_er.call("close_panel", true)

		# 验证破产态诊断卡：展示 0.5x 折算说明，隐藏下一评级提示与短板冲榜直达按钮（显式切回 tab 0 并恢复）
		var saved_bk_er: bool = st_er.bankrupt
		st_er.bankrupt = true
		_main.call("_open_ui_panel", "report", 0)
		# 只检查当前月报。隐藏的地标抽屉会保留上一次查看的商圈进度。
		var report_body := panels_er.get("_modal_body") as Control
		_assert(report_body.is_visible_in_tree(), "Cockpit Diagnosis (Bankrupt): report visible")
		_assert(_find_live_label_by_substr(report_body, "已破产") != null and _find_live_label_by_substr(report_body, "折算前") != null, "Cockpit Diagnosis (Bankrupt): shows bankrupt 0.5x pre-discount score hint")
		_assert(_find_live_label_by_substr(report_body, "短板冲榜直达") == null and _find_live_label_by_substr(report_body, "还差") == null and _find_button_by_substr(report_body, "提升【") == null, "Cockpit Diagnosis (Bankrupt): hides next-grade prompt and bottleneck shortcuts")
		st_er.bankrupt = saved_bk_er
		panels_er.call("close_panel", true)

		# 验证首次晋升轻提示横幅非阻塞弹出
		_main.call("_show_milestone_banner", "企业评级晋升 · A级", "综合实力跨入【A级 · 中关村实力实业家】（70/104分）！")
		var banner_p_er: Control = _main.get("_banner_panel") as Control
		_assert(banner_p_er != null and banner_p_er.visible and not bool(panels_er.visible), "Grade Promotion Banner: non-blocking milestone banner shows without opening modal")
		if banner_p_er != null:
			banner_p_er.visible = false
		_main.set("_banner_timer", 0.0)
		_completed_steps += 1
		return false

	if _step == 36:
		# 19. 覆盖 npc_event 真实选项点击闭环 + LineEdit 聚焦时 ESC 正常关闭非强制面板
		var st_ne: GameState = _main.get("state")
		var panels_ne: Control = _main.get("_panels")
		# (a) npc_event：注入 pending_npc_event -> 校验强制拦截 ESC -> 点击真实选项按钮 -> 状态闭环
		st_ne.cash = 100000
		var res_before_ne: int = st_ne.npc_events_resolved
		var emp_ne: Dictionary = st_ne.staff[0] if not st_ne.staff.is_empty() else {"id": 1, "name": "测试员", "tech_skill": 72, "biz_skill": 68, "loyalty": 80, "monthly_salary": 600}
		st_ne.pending_npc_event = {
			"kind": "morale_proposal",
			"staff_id": int(emp_ne.get("id", 1)),
			"staff_name": String(emp_ne.get("name", "测试员")),
			"staff_member": emp_ne.duplicate(true),
			"title": "【团队建言】%s 提议举办技术沙龙" % String(emp_ne.get("name", "测试员")),
			"dialogue": "“老板，办一场技术交流会凝聚士气吧！”",
			"choices": [
				{"label": "慷慨批准 ¥3,000 团队沙龙", "desc": "全员忠诚 +8，声望 +2", "action": "team_salon", "cost": 3000},
				{"label": "口头表彰（免费）", "desc": "零支出，忠诚 +3", "action": "encourage_free", "cost": 0},
			],
		}
		_main.call("_open_ui_panel", "npc_event")
		_assert(bool(panels_ne.visible) and String(panels_ne.get("_current_panel")) == "npc_event", "NPC Event modal: opens cleanly with pending_npc_event")
		_send_key(KEY_ESCAPE)
		_assert(bool(panels_ne.visible) and String(panels_ne.get("_current_panel")) == "npc_event", "NPC Event modal: mandatory panel ignores Esc before choice")
		var npc_btn: Button = _find_button_by_substr(panels_ne, "拍板执行")
		_assert(npc_btn != null, "NPC Event modal: find real '拍板执行' choice button")
		if npc_btn != null:
			npc_btn.pressed.emit()
		_assert(st_ne.pending_npc_event.is_empty(), "NPC Event modal: clicking choice clears pending_npc_event")
		_assert(st_ne.npc_events_resolved == res_before_ne + 1, "NPC Event modal: clicking choice increments npc_events_resolved (%d -> %d)" % [res_before_ne, st_ne.npc_events_resolved])
		_assert(not bool(panels_ne.visible) and st_ne.cash == 97000, "NPC Event modal: resolves cost and closes modal cleanly")

		# (b) LineEdit 聚焦时按 ESC 仍可关闭非强制面板（如研发面板 _rd_name_edit）
		ProgressionSim.unlock_feature(st_ne, "research")
		_main.call("_open_ui_panel", "research")
		_assert(bool(panels_ne.visible) and String(panels_ne.get("_current_panel")) == "research", "ESC+LineEdit: research modal opens cleanly")
		var rd_edit: LineEdit = panels_ne.get("_rd_name_edit")
		_assert(rd_edit != null and is_instance_valid(rd_edit), "ESC+LineEdit: _rd_name_edit LineEdit exists in research panel")
		if rd_edit != null:
			rd_edit.grab_focus()
			_assert(_main.get_viewport().gui_get_focus_owner() == rd_edit, "ESC+LineEdit: _rd_name_edit holds active keyboard focus")
		_send_key(KEY_ESCAPE)
		_assert(not bool(panels_ne.visible), "ESC+LineEdit: Esc closes non-mandatory research panel even while LineEdit has focus")
		_completed_steps += 1
		return false

	if _step == 37:
		# 20. 消除硬截断回归校验：时代货架全量渲染 (>24) & 友商名将录全量渲染 (>16)
		var st_cap: GameState = _main.get("state")
		var data_cap: DataLoader = _main.get("data")
		var panels_cap: Control = _main.get("_panels")
		var saved_y_c: int = st_cap.year
		var saved_m_c: int = st_cap.month
		var saved_t_c: int = st_cap.turn_index

		# (a) 1987-12 (turn_index=47) 有 26 款在售代理商品，必须全量渲染而非截断在 24 款
		st_cap.year = 1987
		st_cap.month = 12
		st_cap.turn_index = 47
		var avail_47: Array = MarketSim.available_catalog(st_cap, data_cap)
		_assert(avail_47.size() > 24, "Catalog Uncapped precondition: turn 47 has >24 available_catalog items (got %d)" % avail_47.size())
		_main.call("_open_ui_panel", "market")
		var cat_tab_b: Button = _find_button_by_substr(panels_cap, "时代货架")
		if cat_tab_b != null:
			cat_tab_b.pressed.emit()
		# 主副双栏契约：左 38% 滚动清单一次性列出全部可代理商品（无 24-card 硬截断），支持 ↑/↓ 键切换右侧检视器
		var cat_split: Node = panels_cap.find_child("MarketCatalogSplit", true, false)
		var cat_rows: Array = _collect_master_rows(cat_split)
		_assert(cat_split != null and cat_rows.size() == avail_47.size(), "Catalog MasterDetail: left list surfaces ALL %d items without 24-card cap (got %d)" % [avail_47.size(), cat_rows.size()])
		var sel_pid_b4: int = MarketSourcingView.selected_catalog_pid
		_assert(UiWidgets.step_master_nav(1) and MarketSourcingView.selected_catalog_pid != sel_pid_b4, "Catalog MasterDetail: arrow-down keyboard navigation steps to next catalog item")
		_send_key(KEY_ESCAPE)

		# (a-2) 窄屏 < 960px 自动退化为「清单 ⇄ 详情」单栏切换验证
		var saved_vp_sz: Vector2i = root.size
		root.size = Vector2i(820, 720)
		MarketSourcingView.narrow_detail_open = true
		_main.call("_open_ui_panel", "market", 2)
		var b_back_n: Button = _find_button_by_substr(panels_cap, "返回列表")
		_assert(b_back_n != null, "Catalog MasterDetail Narrow: <960px detail view shows '← 返回列表' back button")
		if b_back_n != null:
			b_back_n.pressed.emit()
		_assert(not MarketSourcingView.narrow_detail_open, "Catalog MasterDetail Narrow: clicking back button returns to list mode")
		root.size = saved_vp_sz
		_send_key(KEY_ESCAPE)

		# (a-3) 卖场「重置」键：搜索框里有未提交文本时，点「重置」必须清空全部筛选条件
		_main.call("_open_ui_panel", "market")
		var cat_tab_b3: Button = _find_button_by_substr(panels_cap, "时代货架")
		if cat_tab_b3 != null:
			cat_tab_b3.pressed.emit()
		var modal_scroll_ref2: ScrollContainer = panels_cap.get("_modal_scroll")
		_assert(modal_scroll_ref2 != null and UiWidgets.modal_scroll == modal_scroll_ref2, "Catalog MasterDetail: modal scroll container stays registered")
		# 先制造一个生效的分类筛选，使页脚按钮文案变为「重置」
		var hw_pill: Button = _find_any_button_by_substr(panels_cap, "硬件")
		if hw_pill != null:
			hw_pill.pressed.emit()
		var reset_btn: Button = _find_any_button_by_substr(panels_cap, "重置")
		_assert(reset_btn != null, "Catalog Filters: '重置' button appears once a filter is active")
		if reset_btn != null:
			# 往搜索框敲入未提交的文本
			var sb_node: LineEdit = null
			for le_c in panels_cap.find_children("*", "LineEdit", true, false):
				if (le_c as LineEdit).visible:
					sb_node = le_c as LineEdit
					break
			_assert(sb_node != null, "Catalog Filters: sourcing view exposes a search box")
			if sb_node != null:
				sb_node.text = "永动机"
				reset_btn.pressed.emit()
				_assert(MarketSourcingView.cat_filter == "all" and MarketSourcingView.sort_mode == "default" and MarketSourcingView.search_keyword.is_empty(),
					"Catalog Filters: '重置' clears filter/sort/search even when the search box holds unsubmitted text (filter=%s sort=%s search='%s')" % [MarketSourcingView.cat_filter, MarketSourcingView.sort_mode, MarketSourcingView.search_keyword])
		# 筛选/排序/搜索是 static 状态：复位失败时会把残留筛选带进后续断言，必须无条件清干净。
		MarketSourcingView.reset_filters()
		_send_key(KEY_ESCAPE)

		# (b) 2010-06 有 >16 位在职传奇名将，友商名将录必须全量渲染而非截断在 16 位
		st_cap.year = 2010
		st_cap.month = 6
		st_cap.turn_index = (2010 - 1984) * 12 + 5
		var legs_2010: Array = TalentSim.rival_legends(st_cap, data_cap)
		_assert(legs_2010.size() > 16, "Rival Legends Uncapped precondition: 2010 has >16 rival_legends (got %d)" % legs_2010.size())
		_main.call("_open_ui_panel", "talent")
		var leg_tab_b: Button = _find_button_by_substr(panels_cap, "友商名将录")
		if leg_tab_b != null:
			leg_tab_b.pressed.emit()
		var leg_rows: Array = _collect_master_rows(panels_cap.get("_modal_body"))
		_assert(leg_rows.size() == legs_2010.size(), "Rival Legends Uncapped: MasterDetail left list renders ALL %d rival_legends without 16-card cap (got %d)" % [legs_2010.size(), leg_rows.size()])
		# (c) 验多轮挖角谈判全链路：友商名将录不再一步强挖，点击「密约洽谈挖角」打开 poach_negotiate 弹窗并可执行攻心公关
		var saved_rep_p: int = st_cap.reputation
		var saved_cash_p: int = st_cap.cash
		st_cap.reputation = 65
		st_cap.cash = 500000
		panels_cap.call("refresh")
		_assert(_find_button_by_substr(panels_cap, "挖入研发") == null, "Poach UI Overhaul: instant 1-click '挖入研发' button removed from rival legends tab")
		var neg_entry_b: Button = _find_button_by_substr(panels_cap, "密约洽谈挖角")
		_assert(neg_entry_b != null, "Poach UI Overhaul: renders '密约洽谈挖角' entry button on rival legend card")
		if neg_entry_b != null:
			neg_entry_b.pressed.emit()
		_assert(bool(panels_cap.visible) and String(panels_cap.get("_current_panel")) == "poach_negotiate", "Poach UI Overhaul: clicking entry opens poach_negotiate modal")
		_assert(_find_button_by_substr(panels_cap, "递交签约书") == null, "Poach UI Overhaul: formal signing packages disabled until willingness >= 50%")
		var hh_btn: Button = _find_button_by_substr(panels_cap, "派猎头密约")
		_assert(hh_btn != null, "Poach UI Overhaul: renders 4 courtship strategy buttons including '派猎头密约'")
		if hh_btn != null:
			hh_btn.pressed.emit()
		_assert(not st_cap.poach_talks.is_empty() and _find_button_by_substr(panels_cap, "派猎头密约") == null and _find_button_by_substr(panels_cap, "登门论道") == null, "Poach UI Overhaul: executing 1 approach raises willingness & disables further approaches for same month")
		var back_leg_b: Button = _find_button_by_substr(panels_cap, "返回友商名将录")
		if back_leg_b != null:
			back_leg_b.pressed.emit()
		_assert(bool(panels_cap.visible) and String(panels_cap.get("_current_panel")) == "talent", "Poach UI Overhaul: back button returns to talent rival legends list")
		_send_key(KEY_ESCAPE)
		st_cap.reputation = saved_rep_p
		st_cap.cash = saved_cash_p
		st_cap.poach_talks.clear()

		st_cap.year = saved_y_c
		st_cap.month = saved_m_c
		st_cap.turn_index = saved_t_c
		_completed_steps += 1
		return false

	if _step == 38:
		# 21. Stage 3 & Stage 4 UI 闭环：研发设施升级 + 6.5折清仓 + 战略并购 M&A + 创业名人堂 & 关于致谢
		var st_s3: GameState = _main.get("state")
		var data_s3: DataLoader = _main.get("data")
		var panels_s3: Control = _main.get("_panels")
		st_s3.cash = 5000000
		ProgressionSim.unlock_feature(st_s3, "research")
		ProgressionSim.unlock_feature(st_s3, "rivalry")

		# (a) 研发中心设施升级
		_main.call("_open_ui_panel", "research")
		var fac_up_b: Button = _find_button_by_substr(panels_s3, "升级 Lv.1")
		_assert(fac_up_b != null, "Stage 3 E2E: find Lab facility upgrade button in research modal")
		if fac_up_b != null:
			fac_up_b.pressed.emit()
		_assert(int(st_s3.office_facilities.get("lab", 0)) >= 1, "Stage 3 E2E: clicking Lab facility upgrade raises office_facilities['lab'] >= 1 (got %d)" % int(st_s3.office_facilities.get("lab", 0)))
		_send_key(KEY_ESCAPE)

		# (b) 退市代理 6.5折清仓
		st_s3.agencies.clear()
		var ag_avail_s3: Array = MarketSim.available_catalog(st_s3, data_s3)
		var ag_pid_s3: int = int(ag_avail_s3[0]["pid"]) if not ag_avail_s3.is_empty() else 58
		MarketSim.sign_agency(st_s3, data_s3, ag_pid_s3, 20)
		_assert(not st_s3.agencies.is_empty(), "Stage 3 E2E precondition: signed agency for clearance test")
		if not st_s3.agencies.is_empty():
			st_s3.agencies[0]["months_left"] = 1
			st_s3.agencies[0]["retired"] = true
			st_s3.agencies[0]["stock"] = 20
		var cash_pre_clr: int = st_s3.cash
		_main.call("_open_ui_panel", "market")
		var shelf_tab_b: Button = _find_button_by_substr(panels_s3, "我的在售货架")
		if shelf_tab_b != null:
			shelf_tab_b.pressed.emit()
		var clr_b: Button = _find_button_by_substr(panels_s3, "6.5折清仓")
		_assert(clr_b != null, "Stage 3 E2E: find '6.5折清仓' button on retired agency")
		if clr_b != null:
			clr_b.pressed.emit()
		_assert(st_s3.cash > cash_pre_clr and st_s3.agencies.is_empty(), "Stage 3 E2E: clicking 65%% clearance refunds salvage cash (%d -> %d) and removes agency" % [cash_pre_clr, st_s3.cash])

		# (b2) 代理柜位满位引导 + 全周期主动清仓腾位 + 展厅设施扩容
		var saved_sites_b2: Array = st_s3.owned_sites.duplicate(true)
		var saved_sales_fac_b2: int = int(st_s3.office_facilities.get("sales", 0))
		st_s3.owned_sites = [st_s3.owned_sites[0].duplicate(true)]
		st_s3.owned_sites[0]["level"] = 1
		st_s3.office_facilities["sales"] = 0
		var cur_max_ag: int = EstateSim.max_agency_slots(st_s3)
		for ai in range(mini(cur_max_ag, ag_avail_s3.size())):
			MarketSim.sign_agency(st_s3, data_s3, int(ag_avail_s3[ai]["pid"]), 15)
		_assert(st_s3.agencies.size() == cur_max_ag and ag_avail_s3.size() > cur_max_ag, "Agency Slot E2E precondition: filled %d/%d slots with remaining unsigned catalog" % [st_s3.agencies.size(), cur_max_ag])
		MarketSourcingView.selected_catalog_pid = -1
		var cat_tab_b: Button = _find_button_by_substr(panels_s3, "签约进货大厅")
		if cat_tab_b != null:
			cat_tab_b.pressed.emit()
		var full_btn: Button = _find_any_button_by_substr(panels_s3, "柜位已满")
		var goto_free_b: Button = _find_button_by_substr(panels_s3, "去货架清仓腾位")
		_assert(full_btn != null and full_btn.disabled, "Agency Slot E2E: full catalog shows disabled '柜位已满' CTA")
		_assert(goto_free_b != null, "Agency Slot E2E: full catalog shows '去货架清仓腾位' banner button")
		if goto_free_b != null:
			goto_free_b.pressed.emit()
		var early_clr_b: Button = _find_button_by_substr(panels_s3, "清仓腾位")
		_assert(early_clr_b != null, "Agency Slot E2E: active 12-month agency exposes '清仓腾位' button")
		var pre_free_cnt: int = st_s3.agencies.size()
		if early_clr_b != null:
			early_clr_b.pressed.emit()
			if bool(early_clr_b.get_meta("_confirm_armed", false)):
				early_clr_b.pressed.emit()
		_assert(st_s3.agencies.size() == pre_free_cnt - 1, "Agency Slot E2E: two-step confirming '清仓腾位' frees 1 slot (%d -> %d)" % [pre_free_cnt, st_s3.agencies.size()])
		st_s3.owned_sites = saved_sites_b2
		st_s3.office_facilities["sales"] = saved_sales_fac_b2
		_send_key(KEY_ESCAPE)

		# (c) 战略并购 M&A：1995 年声望 60 现金 ¥500万 -> 切至并购页签 -> 点击全现金并购
		var saved_y_s3: int = st_s3.year
		var saved_rep_s3: int = st_s3.reputation
		st_s3.year = 1995
		st_s3.reputation = 60
		st_s3.cash = 5000000
		_main.call("_open_ui_panel", "rivalry")
		var ma_tab_b: Button = _find_button_by_substr(panels_s3, "战略并购")
		_assert(ma_tab_b != null, "Stage 3 E2E: find M&A tab in rivalry modal")
		if ma_tab_b != null:
			ma_tab_b.pressed.emit()
		_assert(_find_label_by_substr(panels_s3, "友商估值") != null and _find_label_by_substr(panels_s3, "收购总报价") != null, "V2.8 M&A: renders 3-column '友商估值 / 收购总报价 / 并购收益' metric bay")
		var ma_buy_b: Button = _find_button_by_substr(panels_s3, "全现金并购")
		_assert(ma_buy_b != null, "Stage 3 E2E: find '全现金并购' button in M&A tab")
		if ma_buy_b != null:
			ma_buy_b.pressed.emit()
		_assert(st_s3.ma_deals_done >= 1, "Stage 3 E2E: clicking cash M&A increments ma_deals_done >= 1 (got %d)" % st_s3.ma_deals_done)
		st_s3.year = saved_y_s3
		st_s3.reputation = saved_rep_s3
		_send_key(KEY_ESCAPE)

		# (d) 创业名人堂（双页签切换）与关于致谢面板
		_main.call("_open_ui_panel", "hall_of_fame")
		_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "hall_of_fame", "Stage 4 E2E: hall_of_fame modal opens cleanly")
		_assert(_find_label_by_substr(panels_s3, "中关村创业名人堂") != null, "Stage 4 E2E: hall_of_fame renders hero banner")
		var hof_lb_tab: Button = _find_button_by_substr(panels_s3, "历代企业家荣耀榜")
		_assert(hof_lb_tab != null, "Stage 4 E2E: hall_of_fame finds Leaderboard tab")
		if hof_lb_tab != null:
			hof_lb_tab.pressed.emit()
		var hof_ach_tab: Button = _find_button_by_substr(panels_s3, "商业成就图鉴")
		_assert(hof_ach_tab != null, "Stage 4 E2E: hall_of_fame finds Achievements tab")
		if hof_ach_tab != null:
			hof_ach_tab.pressed.emit()
		_send_key(KEY_ESCAPE)
		_assert(not bool(panels_s3.visible), "Stage 4 E2E: Esc closes hall_of_fame cleanly")

		_main.call("_open_ui_panel", "credits")
		_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "credits", "Stage 4 E2E: credits modal opens cleanly")
		_assert(_find_label_by_substr(panels_s3, "Godot 4.3") != null, "Stage 4 E2E: credits renders Godot 4.3 license & disclosure cards")
		_send_key(KEY_ESCAPE)
		_assert(not bool(panels_s3.visible), "Stage 4 E2E: Esc closes credits cleanly")

		# (e) DOS 自研产品系统 UI 闭环：三档预算 -> 立项 -> 追加经费/中止止损 -> 自研图鉴（专利授权 + 精装改版 + 一键迭代 V2）
		st_s3.cash = 3000000
		st_s3.active_projects.clear()
		st_s3.active_patent_royalties.clear()
		if st_s3.staff.is_empty():
			st_s3.staff.append({"id": 888, "name": "研发测试主程", "role": "software", "room": "lab", "tech_skill": 82, "biz_skill": 45, "loyalty": 85, "monthly_salary": 1000})
		else:
			st_s3.staff[0]["room"] = "lab"
			st_s3.staff[0]["tech_skill"] = 82
		# 补充至 6 名研发工程师，验证立项主程翻页与全员下拉直选（突破 4 人上限）
		var extra_rd_ids: Array[int] = [8801, 8802, 8803, 8804, 8805]
		for ex_i in range(extra_rd_ids.size()):
			var ex_id: int = extra_rd_ids[ex_i]
			var exists_ex: bool = false
			for sm_c in st_s3.staff:
				if int((sm_c as Dictionary).get("id", -1)) == ex_id:
					exists_ex = true
					break
			if not exists_ex:
				st_s3.staff.append({"id": ex_id, "name": "研发骨干%d" % (ex_i + 1), "role": "software", "room": "lab", "tech_skill": 72 + ex_i * 4, "biz_skill": 45, "loyalty": 85, "monthly_salary": 900})
		_main.call("_open_ui_panel", "research", 0)
		var lead_next_b: Button = panels_s3.find_child("LeadPagerNext", true, false) as Button
		var lead_pick_opt: OptionButton = panels_s3.find_child("LeadDirectPicker", true, false) as OptionButton
		_assert(lead_next_b != null and lead_pick_opt != null, "DOS R&D E2E: renders LeadPagerNext and LeadDirectPicker when >4 lab staff")
		if lead_next_b != null:
			lead_next_b.pressed.emit()
		_assert(ResearchSetupView.lead_page_index >= 1, "DOS R&D E2E: clicking LeadPagerNext advances lead portrait page")
		lead_pick_opt = panels_s3.find_child("LeadDirectPicker", true, false) as OptionButton
		if lead_pick_opt != null:
			_assert(lead_pick_opt.item_count >= 6, "DOS R&D E2E: LeadDirectPicker lists all >=6 lab engineers")
			var pick_last_id: int = lead_pick_opt.get_item_id(lead_pick_opt.item_count - 1)
			lead_pick_opt.item_selected.emit(lead_pick_opt.item_count - 1)
			_assert(int(panels_s3.get("_rd_lead_id")) == pick_last_id, "DOS R&D E2E: selecting engineer from LeadDirectPicker updates _rd_lead_id")
		var bt_hi_b: Button = _find_button_by_substr(panels_s3, "重金1.55")
		_assert(bt_hi_b != null, "DOS R&D E2E: find '重金1.55×' budget tier button")
		if bt_hi_b != null:
			bt_hi_b.pressed.emit()
		var launch_dos_b: Button = _find_button_by_substr(panels_s3, "立项启动研发")
		_assert(launch_dos_b != null, "DOS R&D E2E: find '立项启动研发' button")
		if launch_dos_b != null:
			launch_dos_b.pressed.emit()
		_assert(st_s3.active_projects.size() == 1 and int(st_s3.active_projects[0].get("budget_tier", -1)) == 2, "DOS R&D E2E: launched project uses heavy budget_tier=2")
		var boost_ui_b: Button = _find_button_by_substr(panels_s3, "追加经费")
		_assert(boost_ui_b != null, "DOS R&D E2E: find '追加经费' button on active project")
		if boost_ui_b != null:
			boost_ui_b.pressed.emit()
		_assert(bool(st_s3.active_projects[0].get("extra_funded", false)), "DOS R&D E2E: clicking '追加经费' marks extra_funded=true")
		var cancel_ui_b: Button = _find_button_by_substr(panels_s3, "中止止损")
		_assert(cancel_ui_b != null, "DOS R&D E2E: find '中止止损' button on active project")
		if cancel_ui_b != null:
			cancel_ui_b.pressed.emit()
			_assert(not st_s3.active_projects.is_empty(), "DOS R&D E2E: 1st click on '中止止损' arms 2-step confirm without aborting")
			cancel_ui_b.pressed.emit()
		_assert(st_s3.active_projects.is_empty(), "DOS R&D E2E: 2nd click on '中止止损' aborts active project cleanly")

		# 切至「自研图鉴与专利」页签测试专利授权、精装改版与一键迭代 V2
		st_s3.own_products.clear()
		st_s3.own_products.append({
			"id": 9901, "name": "中关村字处理 1.0", "category_id": 0, "category_name": "文字处理软件",
			"kind": "software", "version": 1, "weighted_score": 84, "unit_cost": 180, "base_price": 900,
			"sell_price": 900, "stock": 80, "age_months": 3, "total_sold": 220, "total_revenue": 198000,
			"dim_names": ["排版", "兼容", "易用"], "dim_scores": [86, 82, 84],
			"media_rating": "★★★★☆ 行业标杆", "media_review": "《微机前沿评鉴》评测：排版表现惊艳！",
			"patent_licensed_rivals": [], "patent_income_total": 0, "last_patent_turn": -99, "packaging_upgraded": false,
		})
		var fam_tab_b: Button = _find_button_by_substr(panels_s3, "自研图鉴与专利")
		_assert(fam_tab_b != null, "DOS R&D E2E: find '自研图鉴与专利' tab button")
		if fam_tab_b != null:
			fam_tab_b.pressed.emit()
		var pat_ui_b: Button = _find_button_by_substr(panels_s3, "专利授权")
		_assert(pat_ui_b != null, "DOS R&D E2E: find '专利授权' button on 84-score own product")
		if pat_ui_b != null:
			pat_ui_b.pressed.emit()
		_assert(st_s3.active_patent_royalties.size() == 1, "DOS R&D E2E: clicking '专利授权' registers active patent royalty")
		var pkg_ui_b: Button = _find_button_by_substr(panels_s3, "精装改版")
		_assert(pkg_ui_b != null, "DOS R&D E2E: find '精装改版' button on own product")
		if pkg_ui_b != null:
			pkg_ui_b.pressed.emit()
		_assert(bool(st_s3.own_products[0].get("packaging_upgraded", false)) and int(st_s3.own_products[0]["weighted_score"]) == 87, "DOS R&D E2E: clicking '精装改版' upgrades packaging and raises score 84 -> 87")
		var upg_ui_b: Button = _find_button_by_substr(panels_s3, "迭代 V2")
		_assert(upg_ui_b != null, "DOS R&D E2E: find '迭代 V2' button on own product")
		if upg_ui_b != null:
			upg_ui_b.pressed.emit()
		_assert(int(panels_s3.get("_rd_tab")) == 0 and String(panels_s3.get("_rd_name_draft")).find("2.0") != -1 and bool(panels_s3.get("_rd_retire_prev")), "DOS R&D E2E: clicking '迭代 V2' jumps to workshop with 2.0 draft and auto-retire checked")

		# (e2) DOS 深度自研与销售 UI 交互闭环：赛道调研预估 + 封测除虫 + RC抢发 + 反盗版加密 + 发布会 + 展销会 + 三级渠道 + 限时清仓
		_assert(_find_label_by_substr(panels_s3, "赛道调研：") != null, "DOS Phase2 E2E: research workshop renders live '赛道调研：' forecast bar")
		var launch_p2_b: Button = _find_button_by_substr(panels_s3, "立项启动研发")
		if launch_p2_b != null:
			launch_p2_b.pressed.emit()
		_assert(st_s3.active_projects.size() == 1, "DOS Phase2 E2E: launched project ready for QA & RC flow")
		if not st_s3.active_projects.is_empty():
			_check_upgrade_lock(panels_s3, st_s3)
			st_s3.active_projects[0]["progress"] = 84.0
			st_s3.active_projects[0]["bug_risk"] = 28
			_main.call("_open_ui_panel", "research", 0)
			var qa_ui_b: Button = _find_button_by_substr(panels_s3, "封测除虫")
			_assert(qa_ui_b != null and not qa_ui_b.disabled, "DOS Phase2 E2E: find active '封测除虫' button at >=25% progress")
			if qa_ui_b != null:
				qa_ui_b.pressed.emit()
			_assert(int(st_s3.active_projects[0].get("qa_passes", 0)) == 1 and int(st_s3.active_projects[0].get("bug_risk", 99)) < 28, "DOS Phase2 E2E: clicking '封测除虫' lowers bug_risk and increments qa_passes")
			var rc_ui_b: Button = _find_button_by_substr(panels_s3, "RC 抢先上市")
			_assert(rc_ui_b != null, "DOS Phase2 E2E: find 'RC 抢先上市' button at >=80% progress")
			if rc_ui_b != null:
				rc_ui_b.pressed.emit()
			_assert(st_s3.active_projects.is_empty(), "DOS Phase2 E2E: clicking 'RC 抢先上市' ships product immediately")
			_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "product_launch", "Product Launch Modal: RC early release auto-opens product_launch celebration dialog")
			var promo_btn_pl: Button = _find_button_by_substr(panels_s3, "举办新品发布会")
			var mkt_btn_pl: Button = _find_button_by_substr(panels_s3, "前往卖场定价")
			_assert(promo_btn_pl != null and mkt_btn_pl != null, "Product Launch Modal: renders launch event CTA & market jump button")
			if promo_btn_pl != null:
				st_s3.cash += 50000
				promo_btn_pl.pressed.emit()
			_assert(_find_label_by_substr(panels_s3, "已举办新品发布会") != null, "Product Launch Modal: running launch event updates dialog badge live")
			_send_key(KEY_ENTER)
			_assert(not bool(panels_s3.visible), "Product Launch Modal: Enter key dismisses celebration dialog cleanly")
			if not st_s3.own_products.is_empty():
				st_s3.own_products[0]["last_launch_promo_turn"] = -99
		_main.call("_open_ui_panel", "research", 1)
		_assert(_find_button_by_substr(panels_s3, "迭代 V3") != null, "Upgrade lock: shipping V2 early unlocks V3 in the catalog")
		var prot_lbl_e2e: String = String(OperationsSim.protection_tier_info(st_s3, st_s3.own_products[0], 1)["name"])
		var prot_btn_key: String = "软盘加密校验" if prot_lbl_e2e == "软盘密钥校验" else ("升级%s" % prot_lbl_e2e)
		var prot_ui_b: Button = _find_button_by_substr(panels_s3, prot_btn_key)
		_assert(prot_ui_b != null, "DOS Phase2 E2E: find '%s' anti-piracy button on own products tab" % prot_btn_key)
		if prot_ui_b != null:
			prot_ui_b.pressed.emit()
		var any_prot_up: bool = false
		for op_pr in st_s3.own_products:
			if int(op_pr.get("protection_level", 0)) >= 1:
				any_prot_up = true
		_assert(any_prot_up, "DOS Phase2 E2E: clicking anti-piracy button upgrades protection_level >= 1")
		var promo_ui_b: Button = _find_button_by_substr(panels_s3, "办新品发布会")
		_assert(promo_ui_b != null, "DOS Phase2 E2E: find '办新品发布会' button on own products tab")
		if promo_ui_b != null:
			promo_ui_b.pressed.emit()
		var sw_prod_cnt: int = 0
		for op_chk in st_s3.own_products:
			if int(op_chk.get("last_launch_promo_turn", -99)) == st_s3.turn_index:
				sw_prod_cnt += 1
		_assert(sw_prod_cnt >= 1, "DOS Phase2 E2E: clicking '办新品发布会' runs launch promo and records cooldown")
		_send_key(KEY_ESCAPE)

		# 卖场 DOS 销售闭环：软硬生态徽章 + 展销订货会 + 全国总代分销 + 限时清仓
		st_s3.own_products.append({
			"id": 9902, "name": "龙跃主板 1.0", "category_id": 15, "category_name": "工业主板",
			"kind": "hardware", "version": 1, "weighted_score": 82, "unit_cost": 500, "base_price": 1600,
			"sell_price": 1600, "stock": 60, "age_months": 2, "total_sold": 30, "total_revenue": 48000,
			"awareness": 50.0, "protection_level": 0, "sales_channel": 0, "bug_risk": 0,
		})
		MarketShelfView.selected_key = "own:9902"
		_main.call("_open_ui_panel", "market", 0)
		_assert(_find_label_by_substr(panels_s3, "软硬生态捆绑 +8%") != null, "DOS Phase2 E2E: market bar displays '软硬生态捆绑 +8%' badge when SW+HW stocked")
		var expo_ok: bool = _trigger_batch_menu(panels_s3, "BatchMenuBtn", "expo")
		_assert(expo_ok and st_s3.last_expo_turn == st_s3.turn_index, "DOS Phase2 E2E: triggering 'expo' in Shelf BatchMenuBtn activates expo campaign")
		# 右栏详情检视器直接展示铺货渠道切换与限时清仓操作，无需二次展开旧版抽屉
		var ch_nat_b: Button = _find_button_by_substr(panels_s3, "全国总代")
		if ch_nat_b == null:
			ch_nat_b = _find_button_by_substr(panels_s3, "全网+全")
		_assert(ch_nat_b != null, "DOS Phase2 E2E: right inspector renders national distribution channel button for selected own product")
		if ch_nat_b != null:
			ch_nat_b.pressed.emit()
		var fls_ui_b: Button = _find_button_by_substr(panels_s3, "限时清仓")
		_assert(fls_ui_b != null, "DOS Phase2 E2E: right inspector renders '限时清仓' button for selected own product")
		if fls_ui_b != null:
			fls_ui_b.pressed.emit()
		var any_ch2: bool = false
		var any_fls: bool = false
		for op_m in st_s3.own_products:
			if int(op_m.get("sales_channel", 0)) == 2:
				any_ch2 = true
			if int(op_m.get("flash_sale_months", 0)) == 2:
				any_fls = true
		_assert(any_ch2 and any_fls, "DOS Phase2 E2E: clicking distribution channel and '限时清仓' updates own product state")
		# 弹窗防横向溢出回归校验（复现满柜位 + 客流溢出 53% + 软硬生态 + 订单页签，断言 ScrollContainer 裁切生效且最小宽度绝不冲破弹窗外框）
		st_s3.last_store_overflow_pct = 53
		var max_ag_ov: int = EstateSim.max_agency_slots(st_s3)
		while st_s3.agencies.size() < max_ag_ov:
			st_s3.agencies.append({
				"pid": 800 + st_s3.agencies.size(), "name": "溢出测试打印设备 %d" % st_s3.agencies.size(),
				"category_id": 1, "cost_price": 800, "sell_price": 1326, "max_price": 1800,
				"stock": 11, "months_left": 6, "quality": 60, "awareness": 55.0,
			})
		if st_s3.pending_orders.is_empty():
			st_s3.pending_orders.append({
				"id": 9951, "kind": "order", "client_name": "中关村企服中心",
				"product_name": "阳光针式打印机", "pid": 800, "qty": 32, "unit_price": 1326, "expires_in": 2,
			})
		var m_card_ov: Control = panels_s3.get("_modal_card")
		var m_scroll_ov: ScrollContainer = panels_s3.get("_modal_scroll")
		var m_body_ov: Control = panels_s3.get("_modal_body")
		_assert(m_scroll_ov != null and m_scroll_ov.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "Modal Overflow Guard: horizontal_scroll_mode uses SCROLL_MODE_DISABLED")
		_assert(m_scroll_ov != null and (m_scroll_ov.get_parent() as Control).clip_contents, "Modal Overflow Guard: scroll_wrap enables clip_contents")
		var max_inner_w: float = m_card_ov.custom_minimum_size.x - 24.0
		for mt_ov in [0, 1, 2, 3, 4]:
			_main.call("_open_ui_panel", "market", mt_ov)
			var mw_ov: float = m_body_ov.get_combined_minimum_size().x
			_assert(mw_ov <= max_inner_w, "Modal Overflow Guard: Market tab %d min_width %.1f <= %.1f" % [mt_ov, mw_ov, max_inner_w])
		for rt_ov in [0, 1, 2]:
			_main.call("_open_ui_panel", "research", rt_ov)
			var rw_ov: float = m_body_ov.get_combined_minimum_size().x
			_assert(rw_ov <= max_inner_w, "Modal Overflow Guard: Research tab %d min_width %.1f <= %.1f" % [rt_ov, rw_ov, max_inner_w])
		_send_key(KEY_ESCAPE)

		# (f) 商业化内容与快捷键闭环：R 月报编年史 + T 人才 + B 股市 + 设置快捷键指南 + 终局流派徽章与荣耀榜跳转
		_send_key(KEY_R)
		_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "report", "Commercial Hotkey: R opens Report modal")
		_assert(_find_label_by_substr(panels_s3, "企业创业编年史") != null, "Commercial Report: renders Company Chronicle timeline")
		_send_key(KEY_R)
		_assert(not bool(panels_s3.visible), "Commercial Hotkey: R toggles Report modal closed")
		_send_key(KEY_T)
		_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "talent", "Commercial Hotkey: T opens Talent modal")
		_send_key(KEY_T)
		_assert(not bool(panels_s3.visible), "Commercial Hotkey: T toggles Talent modal closed")
		_send_key(KEY_B)
		_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "stocks", "Commercial Hotkey: B opens Stocks/Bank modal")
		_send_key(KEY_B)
		_assert(not bool(panels_s3.visible), "Commercial Hotkey: B toggles Stocks modal closed")

		_main.call("_open_ui_panel", "settings")
		_assert(_find_label_by_substr(panels_s3, "键盘快捷键指南") != null, "Commercial Settings: renders keyboard shortcut guide card")
		_send_key(KEY_ESCAPE)

		_main.call("_open_ui_panel", "ending")
		_assert(_find_label_by_substr(panels_s3, "流派 · ") != null, "Commercial Ending: renders dynamic business archetype badge")
		var hof_jump_b: Button = _find_button_by_substr(panels_s3, "查看名人堂荣耀榜")
		_assert(hof_jump_b != null, "Commercial Ending: renders direct Hall of Fame leaderboard button")
		if hof_jump_b != null:
			hof_jump_b.pressed.emit()
		_assert(String(panels_s3.get("_current_panel")) == "hall_of_fame" and int(panels_s3.get("_hof_tab")) == 1, "Commercial Ending: clicking leaderboard button opens Hall of Fame tab 1")
		_send_key(KEY_ESCAPE)

		# (g) 千人小镇建筑微缩沙盘风格 E2E：天空氛围切换 + 纯享观景 H/Esc + 地标「此刻在这里」驻留人物卡
		_main.call("_switch_main_view", "city")
		var city_v_g: CityMapView = _main.get("_city_view")
		city_v_g.set_sky_mode("night")
		_assert(is_equal_approx(city_v_g.get_night_intensity(), 1.0), "Maquette Style: sky_mode='night' sets night_intensity=1.0")
		city_v_g.set_sky_mode("day")
		_assert(is_equal_approx(city_v_g.get_night_intensity(), 0.0), "Maquette Style: sky_mode='day' sets night_intensity=0.0")
		city_v_g.set_sky_mode("auto")
		_send_key(KEY_H)
		_assert(bool(_main.get("_diorama_mode")) and bool(city_v_g.diorama_mode), "Maquette Style: hotkey H enters pure diorama view mode")
		_send_key(KEY_ESCAPE)
		_assert(not bool(_main.get("_diorama_mode")) and not bool(city_v_g.diorama_mode), "Maquette Style: Esc exits pure diorama view mode cleanly")
		_main.call("_open_ui_panel", "landmark", int(st_s3.owned_sites[0]["landmark_id"]))
		_assert(_find_label_by_substr(panels_s3, "此刻在这里") != null, "Maquette Style: landmark drawer renders live '此刻在这里' occupant inspector card")
		_send_key(KEY_ESCAPE)

		# 22. 验证重要消息弹窗排队与一键跳转闭环（时代事件关闭后自动顺接 important_notice + 直达商战法务）
		var mock_evs: Array = [{
			"type": "lawsuit_alert",
			"room": "boss",
			"title": "发现友商侵权盗版！",
			"text": "测试竞品涉嫌抄袭核心代码，请立即前往商战法务维权！",
		}]
		_main.call("_enqueue_turn_notices", mock_evs)
		_assert(bool(_main.call("_drain_notice_queue")), "Important Notice Modal: drains queued lawsuit_alert into popup dialog")
		_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "important_notice", "Important Notice Modal: opens important_notice panel")
		var notice_card: Control = panels_s3.get("_modal_card") as Control
		_assert(notice_card != null and is_equal_approx(notice_card.custom_minimum_size.y, 420.0), "Important Notice Modal: item-count height branch is reachable (single item=420px)")
		var go_law_btn: Button = _find_button_by_substr(panels_s3, "前往商战法务")
		_assert(go_law_btn != null, "Important Notice Modal: renders direct '前往商战法务' action CTA")
		if go_law_btn != null:
			go_law_btn.pressed.emit()
		_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "rivalry", "Important Notice Modal: clicking CTA jumps directly to rivalry panel")
		_send_key(KEY_ESCAPE)

		# 23. 验证【卖场 → 友商新品 · 代理/收购】UI 全链路（代理签约 + 版权买断收购弹窗）
		if not st_s3.rival_products.is_empty():
			st_s3.cash += 500000
			if st_s3.agencies.size() >= EstateSim.max_agency_slots(st_s3) and not st_s3.agencies.is_empty():
				st_s3.agencies.pop_back()
			_main.call("_open_ui_panel", "market", 3)
			var rv_ag_b: Button = _find_button_by_substr(panels_s3, "代理+首进")
			_assert(rv_ag_b != null, "Market Rival Tab: renders '代理+首进' button for NPC products")
			if rv_ag_b != null:
				var ag_before_rv: int = st_s3.agencies.size()
				rv_ag_b.pressed.emit()
				_assert(st_s3.agencies.size() == ag_before_rv + 1, "Market Rival Tab: clicking agency signs NPC product onto shelf")
			var rv_buy_b: Button = _find_button_by_substr(panels_s3, "收购版权")
			_assert(rv_buy_b != null, "Market Rival Tab: renders '收购版权' button for NPC products")
			if rv_buy_b != null:
				var own_b4_rv: int = st_s3.own_products.size()
				rv_buy_b.pressed.emit()
				_assert(st_s3.own_products.size() == own_b4_rv + 1, "Market Rival Tab: clicking '收购版权' converts NPC product to own_products")
				_assert(bool(panels_s3.visible) and String(panels_s3.get("_current_panel")) == "product_launch", "Market Rival Tab: buying NPC product opens product_launch celebration dialog")
				_send_key(KEY_ENTER)

		# 24. 验证卖场智能工具栏（批量应用建议价 + 自动补货切换）、下游分销代理招募与团队低忠预警一键稳忠 UI
		st_s3.set_auto_ops_mode(0)
		_main.call("_open_ui_panel", "market", 0)
		var restock_toggle := panels_s3.find_child("ShelfAutoRestock", true, false) as Button
		_assert(restock_toggle != null and restock_toggle.is_visible_in_tree(), "Shelf exposes automatic replenishment outside the batch menu")
		_assert(_find_label_by_substr(panels_s3, "货架总货值") != null and _find_label_by_substr(panels_s3, "上月销售毛利") != null and _find_label_by_substr(panels_s3, "综合毛利率") != null, "Market Shelf UX: renders inventory value, monthly gross profit and margin triplet")
		_main.call("_open_ui_panel", "market", 4)
		_assert(panels_s3.find_child("DistributorSlotPips", true, false) != null, "Market Distributor UX: renders signed/available slot indicator")
		var dist_rec_b: Button = _find_button_by_substr(panels_s3, "招募签约")
		_assert(dist_rec_b != null, "Market Distributor Tab: renders '招募签约' button for downstream distributor")
		if dist_rec_b != null:
			dist_rec_b.pressed.emit()
		_assert(not st_s3.distributors.is_empty(), "Market Distributor Tab: clicking '招募签约' recruits downstream distributor")
		_main.call("_open_ui_panel", "market", 0)
		var has_opt_m: bool = _batch_menu_has(panels_s3, "BatchMenuBtn", "opt_prices")
		var has_m1: bool = _batch_menu_has(panels_s3, "BatchMenuBtn", "mode_1")
		var has_m2: bool = _batch_menu_has(panels_s3, "BatchMenuBtn", "mode_2")
		var has_m3: bool = _batch_menu_has(panels_s3, "BatchMenuBtn", "mode_3")
		_assert(has_opt_m and has_m1 and has_m2 and has_m3, "Market BatchMenu: exposes price optimize and 4-tier auto-ops items inside BatchMenuBtn")
		_trigger_batch_menu(panels_s3, "BatchMenuBtn", "mode_1")
		_assert(st_s3.auto_restock_enabled == true and st_s3.auto_ops_mode == 1, "Market BatchMenu: picking 'mode_1' sets auto_ops_mode=1")
		_trigger_batch_menu(panels_s3, "BatchMenuBtn", "mode_2")
		_assert(st_s3.auto_ops_mode == 2 and st_s3.auto_orders_active(), "Market BatchMenu: picking 'mode_2' sets auto_ops_mode=2")
		_trigger_batch_menu(panels_s3, "BatchMenuBtn", "mode_3")
		_assert(st_s3.auto_ops_mode == 3 and st_s3.auto_renew_active() and st_s3.auto_raise_active(), "Market BatchMenu: picking 'mode_3' sets auto_ops_mode=3")
		_send_key(KEY_ESCAPE)
		if not st_s3.staff.is_empty():
			st_s3.staff[0]["loyalty"] = 48
			st_s3.staff[0]["last_raise_turn"] = -99
			_main.call("_open_ui_panel", "talent", 0)
			_assert(_find_label_by_substr(panels_s3, "当前月薪") != null and _find_button_by_substr(panels_s3, "解雇") != null, "V2.8 Talent: hired staff card renders 3-col salary/loyalty bay and 2-step '解雇' button")
			_assert(_find_label_by_substr(panels_s3, "团队忠诚") == null, "WrapUp2_HiredTalentNoDupLoyalty: hired staff card omits redundant '团队忠诚' bar above loyalty triplet cell")
			var t3_spot: Vector2 = (_main.get("_office_view").get("TIER_LAYOUTS")[3]["empty_spots"]["sales"] as Vector2)
			var t3_guest0: Vector2 = (_main.get("_office_view").get("TIER_LAYOUTS")[3]["guest_slots"][0] as Vector2)
			_assert(t3_spot.distance_to(t3_guest0) >= 0.08, "WrapUp3_Tier3SalesChipClearance: Tier-3 sales empty-desk anchor clears ambient guest slot (dist=%.3f)" % t3_spot.distance_to(t3_guest0))
			var npc_card_probe: PanelContainer = UiWidgets.make_framed_npc_card(null, "五通科技公司 · 段总", "扩张型掌门")
			var npc_clipped: bool = false
			for ch_n in npc_card_probe.find_children("*", "Label", true, false):
				if (ch_n as Label).clip_text:
					npc_clipped = true
			npc_card_probe.free()
			_assert(not npc_clipped, "V2.8 Dialog: make_framed_npc_card wraps captions cleanly without clip_text truncation")
			var b_stab_ui: Button = _find_button_by_substr(panels_s3, "一键加薪稳忠")
			_assert(b_stab_ui != null, "Talent Panel: renders low-loyalty warning bar and '一键加薪稳忠' button")
			if b_stab_ui != null:
				b_stab_ui.pressed.emit()
			_assert(int(st_s3.staff[0]["loyalty"]) > 48, "Talent Panel: clicking '一键加薪稳忠' lifts staff loyalty")
			_send_key(KEY_ESCAPE)

		# 24-2. 人才面板分页：翻页后必须把外层模态滚动容器带回顶部。
		# 早期实现的回退查找从场景根做广度优先，会命中办公室视图里的员工头像条
		#（vertical_scroll_mode=SHOW_NEVER），模态滚动容器永不归零，且每次翻页都遍历整棵场景树。
		if st_s3.staff.size() >= 6:
			_main.call("_open_ui_panel", "talent", 0)
			var t_rows_s: Array = _collect_master_rows(panels_s3.get("_modal_body"))
			_assert(t_rows_s.size() == st_s3.staff.size(), "Staff MasterDetail: left list displays all %d staff members with independent scroll (got %d)" % [st_s3.staff.size(), t_rows_s.size()])
			var sel_st_b4: int = TalentPanel.selected_staff_id
			_assert(UiWidgets.step_master_nav(1) and TalentPanel.selected_staff_id != sel_st_b4, "Staff MasterDetail: arrow-down keyboard nav selects next staff member")
			_send_key(KEY_ESCAPE)

		# 25. 验证研发中心「技术栈与生态」第三页签攻关 + 在研项目 ETA 与三态节奏切换
		st_s3.cash += 120000
		var has_hi_lab: bool = false
		for ms_l in st_s3.staff:
			if String(ms_l.get("room", "")) == "lab":
				ms_l["tech_skill"] = maxi(int(ms_l.get("tech_skill", 60)), 72)
				has_hi_lab = true
		if not has_hi_lab:
			st_s3.staff.append({"id": 9981, "name": "研发总工", "room": "lab", "role": "software", "loyalty": 88, "monthly_salary": 1000, "tech_skill": 75, "biz_skill": 45})
		_main.call("_open_ui_panel", "research", 2)
		var tp_ui_b: Button = _find_button_by_substr(panels_s3, "攻关投入")
		_assert(tp_ui_b != null, "Research Tech Tab: renders '攻关投入' button for unlocked tech platforms")
		if tp_ui_b != null:
			tp_ui_b.pressed.emit()
		_assert(not st_s3.active_tech_projects.is_empty() or not st_s3.rd_tech_platforms.is_empty(), "Research Tech Tab: clicking '攻关投入' starts/unlocks company core tech platform")
		if st_s3.active_projects.is_empty():
			OperationsSim.start_project(st_s3, _main.get("data"), 0, "节奏测试 1.0", [4, 3, 3])
		_main.call("_open_ui_panel", "research", 0)
		_send_key(KEY_ESCAPE)

		# 26. 未解锁项隐藏校验：1985 年低声望下，研发不展示未来锁定赛道/技术栈，工厂不展示锁定代工厂，商战不展示未开放并购页签
		var saved_yr_lk: int = st_s3.year
		var saved_rep_lk: int = st_s3.reputation
		var saved_ipo_lk: bool = st_s3.ipo_completed
		st_s3.year = 1985
		st_s3.month = 6
		st_s3.turn_index = 17
		st_s3.reputation = 15
		st_s3.ipo_completed = false
		var saved_ap_lk: Array = st_s3.active_projects.duplicate(true)
		st_s3.active_projects.clear()
		_main.call("_open_ui_panel", "research", 0)
		var rd_avail_85: Array = OperationsSim.available_categories(st_s3, _main.get("data"))
		var rd_cat_grid: GridContainer = _find_first_grid(panels_s3.get("_modal_body"))
		_assert(rd_cat_grid != null and rd_cat_grid.get_child_count() == rd_avail_85.size(), "Hide Locked: Research tech-tree renders only %d unlocked categories (got %d)" % [rd_avail_85.size(), rd_cat_grid.get_child_count() if rd_cat_grid != null else -1])
		st_s3.active_projects = saved_ap_lk
		_main.call("_open_ui_panel", "research", 2)
		_assert(_find_button_by_substr(panels_s3, "年开放") == null, "Hide Locked: Research tech platforms hide future-era locked items")
		_main.call("_open_ui_panel", "factory")
		_assert(_find_button_by_substr(panels_s3, "🔒") == null, "Hide Locked: Factory panel hides locked external foundries")
		_main.call("_open_ui_panel", "rivalry")
		_assert(_find_button_by_substr(panels_s3, "战略并购") == null, "Hide Locked: Rivalry panel hides locked M&A tab before unlock")
		_send_key(KEY_ESCAPE)
		st_s3.year = saved_yr_lk
		st_s3.reputation = saved_rep_lk
		st_s3.ipo_completed = saved_ipo_lk
		ResearchSetupView.setup_mode = "active"
		_main.call("_open_ui_panel", "research", 0)
		var rush_b: Button = _find_button_by_substr(panels_s3, "冲刺赶工")
		_assert(rush_b != null and _find_label_by_substr(panels_s3, "月进+") != null, "Research Active Card: displays live ETA '月进+' and '冲刺赶工' pace button")
		if rush_b != null:
			rush_b.pressed.emit()
		_assert(int(st_s3.active_projects[0].get("work_pace", 1)) == 2, "Research Active Card: clicking '冲刺赶工' sets work_pace=2")
		# 验证多槽位切卡：有空槽时可一键切到「安排第 2 个项目」专属工坊并返回在研态
		if EstateSim.max_rd_projects(st_s3) > st_s3.active_projects.size():
			var b_slot_new: Button = panels_s3.find_child("RdSlotNewBtn", true, false) as Button
			_assert(b_slot_new != null, "Research Slot Switcher: renders RdSlotNewBtn when free parallel slot exists")
			if b_slot_new != null:
				b_slot_new.pressed.emit()
				_assert(ResearchSetupView.setup_mode == "new" and _find_button_by_substr(panels_s3, "立项启动研发") != null, "Research Slot Switcher: clicking RdSlotNewBtn opens dedicated 2nd-project workbench")
				var b_slot_back: Button = panels_s3.find_child("RdSlotActiveBtn", true, false) as Button
				if b_slot_back != null:
					b_slot_back.pressed.emit()
				_assert(ResearchSetupView.setup_mode == "active", "Research Slot Switcher: clicking RdSlotActiveBtn returns to active projects cockpit")
		_send_key(KEY_ESCAPE)

		# 26. 准备【友商登门洽购】3选项代理/求购弹窗，下一帧做全局屏幕几何防溢出回归校验
		st_s3.own_products.append({
			"id": st_s3.next_product_id, "name": "中关村旗舰办公套件 1.0", "category_id": 0, "kind": "software",
			"version": 1, "weighted_score": 86, "sell_price": 1680, "base_price": 1680, "unit_cost": 260,
			"stock": 80, "age_months": 3, "total_sold": 240, "total_revenue": 403200,
		})
		st_s3.next_product_id += 1
		st_s3.pending_npc_event.clear()
		var rng_bid: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_bid.seed = 2026
		var evs_bid: Array = []
		var bid_ok: bool = NpcEventSim.try_spawn_rival_product_bid(st_s3, rng_bid, evs_bid)
		_assert(bid_ok and not st_s3.pending_npc_event.is_empty(), "Rival Bid Popup Guard: try_spawn_rival_product_bid spawns 3-choice inquiry")
		_main.call("_open_ui_panel", "npc_event")
		_completed_steps += 1
		return false

	if _step == 39:
		# 令弹窗入场缩放补间完成 1 帧布局沉淀，下一帧校验精准屏幕矩形
		var mc_wait: Control = _main.get("_panels").get("_modal_card") as Control
		if mc_wait != null:
			mc_wait.scale = Vector2.ONE
		return false

	if _step == 40:
		# 校验 3 选项代理询问弹窗：全部 3 个「拍板执行」按钮必须完全位于弹窗可见框内（零横向挤出/零底部裁切）且不出现伪员工月薪
		var panels_bid: Control = _main.get("_panels")
		var mc_bid: Control = panels_bid.get("_modal_card") as Control
		if mc_bid != null:
			mc_bid.scale = Vector2.ONE
		var bid_btns: Array = []
		_collect_buttons(panels_bid, "拍板执行", bid_btns)
		_assert(bid_btns.size() == 3, "Rival Bid Popup Guard: renders all 3 choice buttons (got %d)" % bid_btns.size())
		var all_horiz_inside: bool = mc_bid != null and bid_btns.size() == 3
		var body_bid: Control = panels_bid.get("_modal_body") as Control
		var body_min_x: float = body_bid.get_combined_minimum_size().x if body_bid != null else 9999.0
		var card_h_bid: float = 0.0
		var dbg_rect_s: String = ""
		if mc_bid != null:
			var card_r: Rect2 = mc_bid.get_global_rect()
			card_h_bid = card_r.size.y
			for bb in bid_btns:
				var br: Rect2 = (bb as Control).get_global_rect()
				if br.position.x < card_r.position.x - 1.0 or br.end.x > card_r.end.x + 1.0:
					all_horiz_inside = false
					dbg_rect_s = "card=%s btn=%s body_min_x=%.1f" % [str(card_r), str(br), body_min_x]
		_assert(all_horiz_inside and body_min_x <= 820.0, "Rival Bid Popup Guard: ALL 3 '拍板执行' buttons stay horizontally inside modal card (%s)" % dbg_rect_s)
		_assert(card_h_bid >= 520.0, "Rival Bid Popup Guard: 3-choice npc_event dynamically expands height >= 520px (got %.1f)" % card_h_bid)
		_assert(_find_label_by_substr(panels_bid, "月薪 ¥") == null, "Rival Bid Popup Guard: external rival CEO dialog does NOT display bogus employee salary")
		if not bid_btns.is_empty():
			(bid_btns[2] as Button).pressed.emit()

		# 27. 固定底部操作区与真实终局无尽按钮：首屏可见、点击后解除回合并进入 2027
		_main.call("_open_ui_panel", "research", 0)
		var rd_margin: Control = panels_bid.get("_modal_action_margin") as Control
		var rd_host: VBoxContainer = panels_bid.get("_modal_action_host") as VBoxContainer
		_assert(rd_margin != null and rd_margin.visible and rd_host != null and rd_host.get_child_count() == 1 and rd_host.get_child(0).name == "RDLaunchAction", "Research UX: launch name+CTA stays docked outside scrolling body")
		var mc_rd: Control = panels_bid.get("_modal_card") as Control
		if rd_host != null and rd_host.get_child_count() == 1 and mc_rd != null:
			var action_rect: Rect2 = (rd_host.get_child(0) as Control).get_global_rect()
			_assert(action_rect.end.y <= mc_rd.get_global_rect().end.y and action_rect.end.x <= mc_rd.get_global_rect().end.x, "Research UX: docked launch CTA remains fully inside modal viewport")

		var st_s3: GameState = _main.get("state")
		# 提前评价后仍须允许正式终局更新战绩，两个状态分别去重。
		st_s3.year = 1985
		st_s3.month = 1
		st_s3.turn_index = 12
		st_s3.completed_43_years = false
		st_s3.bankrupt = false
		st_s3.hof_recorded = false
		st_s3.hof_terminal_recorded = false
		_main.call("_open_ui_panel", "ending")
		_assert(st_s3.hof_recorded and not st_s3.hof_terminal_recorded, "Ending UX: early evaluation records snapshot but not terminal completion")
		panels_bid.close_panel()
		st_s3.year = 2026
		st_s3.month = 12
		st_s3.turn_index = 515
		st_s3.cash = 50000000
		st_s3.endless_mode = false
		st_s3.completed_43_years = true
		st_s3.pending_era_event = {}
		st_s3.pending_npc_event = {}
		_main.call("_open_ui_panel", "ending")
		_assert(st_s3.hof_terminal_recorded, "Ending UX: formal terminal state still records after early evaluation")
		var end_margin: Control = panels_bid.get("_modal_action_margin") as Control
		var end_host: VBoxContainer = panels_bid.get("_modal_action_host") as VBoxContainer
		_assert(end_margin != null and end_margin.visible and end_host != null and end_host.get_child_count() == 1 and end_host.get_child(0).name == "EndingActions", "Ending UX: endless/continue/restart actions stay docked outside scrolling body")
		var endless_b: Button = _find_button_by_substr(panels_bid, "开启 2027+ 无尽长青模式")
		_assert(endless_b != null, "Ending UX: real endless CTA is available in docked action bar")
		var history_before_endless := st_s3.history.size()
		if endless_b != null:
			endless_b.pressed.emit()
		_assert(st_s3.endless_mode and not st_s3.completed_43_years, "Ending UX: clicking endless CTA clears completed_43_years without invalid property writes")
		_main.call("_on_advance_month")
		_assert(st_s3.history.size() == history_before_endless, "Ending UX: entering endless mode does not settle December twice")
		_assert(st_s3.year == 2027 and st_s3.month == 1 and not st_s3.completed_43_years, "Ending UX: next real turn advances into 2027 after enabling endless mode")

		# 28. 货架页紧凑重排（对照设计图 #02）：只留 4 款常青代理，下一帧布局沉淀后校验
		st_s3.agencies.clear()
		st_s3.own_products.clear()
		for pid_sh in [94, 95, 96, 97]:
			MarketSim.sign_agency(st_s3, _main.get("data"), int(pid_sh), 30)
		MarketShelfView.shelf_filter = "all"
		MarketShelfView.shelf_page = "live"
		# 无头模式默认画布是 1366x1366，必须钉到设计分辨率后量「两排卡片是否放得下」
		root.size = Vector2i(1366, 820)
		_main.call("_open_ui_panel", "market", 0)
		return false

	if _step == 41:
		# 窗口改尺寸后留一帧让容器重新排版
		return false

	if _step == 42:
		var panels_sh: Control = _main.get("_panels")
		var st_sh: GameState = _main.get("state")
		var data_sh: DataLoader = _main.get("data")
		var mc_sh: Control = panels_sh.get("_modal_card") as Control
		if mc_sh != null:
			mc_sh.scale = Vector2.ONE
		var scroll_sh: Control = panels_sh.get("_modal_scroll") as Control
		var vp_rect_sh: Rect2 = scroll_sh.get_global_rect()
		_assert(st_sh.agencies.size() == 4 and not MarketSim.is_catalog_retired(st_sh, 516), "Shelf MasterDetail precondition: 4 evergreen agencies signed in endless 2027 (got %d)" % st_sh.agencies.size())
		var shelf_split: Node = panels_sh.find_child("MarketShelfSplit", true, false)
		var shelf_rows: Array = _collect_master_rows(shelf_split)
		_assert(shelf_split != null and shelf_rows.size() == 4, "Shelf MasterDetail: left list renders all 4 evergreen agency rows cleanly (got %d)" % shelf_rows.size())
		_assert(_find_any_button_by_substr(panels_sh, "6.5折清仓") == null, "Shelf Evergreen: endless-mode evergreen agency is not presented as discontinued clearance")
		# 无尽模式 2027 后常青代理不退市：托管例外里不得再出现针对它们的「停产退市积货」误报
		var bogus_exc_sh: int = 0
		for ex_sh in MarketSim.auto_restock_exceptions(st_sh, data_sh):
			if String((ex_sh as Dictionary).get("kind", "")) == "expiring_overstock":
				bogus_exc_sh += 1
		_assert(bogus_exc_sh == 0, "Shelf Evergreen: endless-mode evergreen agencies raise no bogus 'expiring overstock' ops exception (got %d)" % bogus_exc_sh)
		var cands_sh: Array = []
		_collect_buttons(panels_sh, "补货", cands_sh)
		var restock_sh: Array = []
		for b_sh in cands_sh:
			if String((b_sh as Button).text).find("自动补货") == -1:
				restock_sh.append(b_sh)
		_assert(restock_sh.size() >= 1, "Shelf Evergreen: selected agency inspector renders restock button (got %d)" % restock_sh.size())
		# 使用 ↑/↓ 切换到第 2 款代理，验证右栏独立改价仅影响第 2 款，再切回第 1 款验证补货与续约
		var price_bef_sh: Array = [int(st_sh.agencies[0].get("sell_price", 0)), int(st_sh.agencies[1].get("sell_price", 0))]
		UiWidgets.step_master_nav(1)
		var up_btn_sh: Button = _find_button_by_substr(panels_sh, "+5%")
		_assert(up_btn_sh != null, "Shelf MasterDetail: selected 2nd agency inspector renders '+5%' price stepper")
		if up_btn_sh != null:
			up_btn_sh.pressed.emit()
		_assert(int(st_sh.agencies[1].get("sell_price", 0)) > int(price_bef_sh[1]) and int(st_sh.agencies[0].get("sell_price", 0)) == int(price_bef_sh[0]), "Shelf MasterDetail: '+5%' on selected 2nd agency reprices only the 2nd agency")
		UiWidgets.step_master_nav(-1)
		var stock_bef_sh: Array = [int(st_sh.agencies[0].get("stock", 0)), int(st_sh.agencies[1].get("stock", 0))]
		cands_sh.clear()
		_collect_buttons(panels_sh, "补货", cands_sh)
		var restock_sh2: Array = []
		for b_sh2 in cands_sh:
			if String((b_sh2 as Button).text).find("自动补货") == -1:
				restock_sh2.append(b_sh2)
		if not restock_sh2.is_empty():
			(restock_sh2[0] as Button).pressed.emit()
		_assert(int(st_sh.agencies[0].get("stock", 0)) > int(stock_bef_sh[0]) and int(st_sh.agencies[1].get("stock", 0)) == int(stock_bef_sh[1]), "Shelf MasterDetail: restocking from the 1st inspector adds stock only to the 1st agency")
		st_sh.agencies[0]["months_left"] = 2
		_main.call("_open_ui_panel", "market", 0)
		var renew_sh: Button = _find_button_by_substr(panels_sh, "续约 (")
		_assert(renew_sh != null, "Shelf Compact: expiring agency card exposes its renew button")
		if renew_sh != null:
			renew_sh.pressed.emit()
		_assert(int(st_sh.agencies[0].get("months_left", 0)) > 2, "Shelf Compact: renewing from the 1st card extends the 1st agency contract")
		MarketShelfView.shelf_page = "offshelf"
		panels_sh.call("bind", data_sh, st_sh)
		_main.call("_open_ui_panel", "market", 0)
		_assert(_find_label_by_substr(panels_sh, "货架总货值") != null, "Shelf Compact: re-binding a save or new game opens the live shelf, not the warehouse page")
		st_sh.agencies.clear()
		_main.call("_open_ui_panel", "market", 0)
		var pg_btn_sh: Button = _find_any_button_by_substr(panels_sh, "下架/仓库")
		_assert(pg_btn_sh != null, "Shelf Compact: empty shelf still exposes the '下架/仓库' page switch")
		if pg_btn_sh != null:
			pg_btn_sh.pressed.emit()
		_assert(_find_label_by_substr(panels_sh, "近期下架与清仓流水") != null, "Shelf Compact: warehouse log stays reachable from an empty shelf")

		# 月报开着时推进下一月：close_panel(true) 经 panel_closed 自动弹出新一期月报后，不得再叠「结算完成」提示条
		_main.call("_on_start_new_game")
		var audio_gt: Node = _main.get("_audio")
		if audio_gt != null:
			audio_gt.set("popup_notice_mode", "all")
		var panels_gt: Node = _main.get("_panels")
		_main.call("_on_advance_month")
		var guard_gt: int = 0
		while panels_gt != null and bool(panels_gt.get("visible")) and String(panels_gt.get("_current_panel")) != "monthly_gazette" and guard_gt < 8:
			guard_gt += 1
			panels_gt.call("close_panel", true)
			_main.call("_drain_notice_queue")
		var gazette_open_gt: bool = panels_gt != null and bool(panels_gt.get("visible")) and String(panels_gt.get("_current_panel")) == "monthly_gazette"
		_assert(gazette_open_gt, "Gazette Rollover: precondition - last month's gazette is open before the next advance")
		var toast_gt: Control = _main.get("_toast_panel")
		if toast_gt != null:
			toast_gt.visible = false
		if gazette_open_gt:
			_main.call("_on_advance_month")
			var fresh_gt: bool = panels_gt != null and bool(panels_gt.get("visible")) and String(panels_gt.get("_current_panel")) == "monthly_gazette"
			_assert(fresh_gt, "Gazette Rollover: advancing with last month's gazette open re-opens the fresh gazette")
			_assert(toast_gt == null or not toast_gt.visible, "Gazette Rollover: no settlement toast is stacked over the auto-reopened gazette")

			var review_go := _find_any_button_by_substr(panels_gt, "经营复盘")
			if review_go != null:
				review_go.pressed.emit()
			_assert(review_go != null and panels_gt.get("_current_panel") == "report" and panels_gt.get("_report_tab") == 5, "Gazette opens the operating review directly")
			var detail_go := _find_any_button_by_substr(panels_gt, "查看明细")
			if detail_go != null:
				detail_go.pressed.emit()
			_assert(detail_go != null and detail_go.text == "收起明细" and _find_live_label_by_substr(panels_gt, "当月采购付款") != null, "Review details show the monthly cash bridge")
			var back_go := _find_any_button_by_substr(panels_gt, "返回总览")
			if back_go != null:
				back_go.pressed.emit()
			_assert(back_go != null and panels_gt.get("_report_tab") == 0 and _find_any_button_by_substr(panels_gt, "季度合约") != null, "Review returns to dashboard")
			var streak_state: GameState = _main.get("state")
			var prev_history := streak_state.history
			streak_state.history = [{"gross_profit": -10, "month_cash_delta": 100}, {"gross_profit": 10, "month_cash_delta": -50}]
			_assert(_main.call("_calc_profit_streak") == 1, "Profit streak excludes loans and survives restock spending")
			streak_state.history = prev_history

		# 开局向导第 2 步点「?」观赏画卷：看完回到原步骤，而不是退回主菜单
		_main.call("_show_start_screen")
		_main.call("_set_start_wizard_step", 2, false)
		_assert(_main.get("_office_card_UIs")[1].preview.texture != null, "Returning to the wizard reloads office art")
		_main.call("_show_intro_scroll")
		var intro_wz: Control = _main.get("_intro_overlay")
		_assert(intro_wz != null and intro_wz.visible, "Wizard Intro: '?' on wizard step 2 opens the era scroll")
		if intro_wz != null:
			intro_wz.call("_finish")
		var step2_wz: Control = _main.get("_wizard_step2_view")
		_assert(int(_main.get("_start_wizard_step")) == 2 and step2_wz != null and step2_wz.visible, "Wizard Intro: finishing the era scroll returns to wizard step 2 instead of the title menu")

		# ── 界面口径回归（2.9 深度审查）：面板上的数字与按钮状态必须与模拟层同源 ──
		var data_q: DataLoader = _main.get("data")
		var st_q: GameState = TurnEngine.create_new_game(data_q, "heir", "界面口径测企", 9820)
		st_q.cash = 20000000
		var cands_q: Array = TalentSim.available_candidates(st_q, data_q)
		if not cands_q.is_empty():
			TalentSim.hire_talent(st_q, data_q, int((cands_q[0] as Dictionary).get("id", -1)), "lab")
		var op_q: Dictionary = {
			"id": 9801, "name": "口径测试品", "category_id": 0, "kind": "software", "version": 1,
			"weighted_score": 70, "base_price": 1000, "sell_price": 1000, "unit_cost": 200, "stock": 500,
			"awareness": 60.0, "protection_level": 0, "sales_channel": 2, "bug_risk": 0, "age_months": 1,
		}
		st_q.own_products.append(op_q)
		st_q.set_auto_ops_mode(0)
		TurnEngine.advance_month(st_q, data_q)
		st_q.pending_orders = [{"id": 9802, "kind": "wholesale", "client_name": "口径客户", "product_key": "own:9801", "product_name": "口径测试品", "qty": 40, "unit_price": 1000, "expires_in": 3}]
		_main.set("state", st_q)
		_main.call("_enter_game")
		var panels_q: Control = _main.get("_panels")

		# 订单页回款 = 扣自研渠道让利后的净额（15% 总代渠道：1000 → 850/台）
		_main.call("_open_ui_panel", "market", 1)
		var net_q: String = ThemeFactory.fmt_compact_money(34000)
		var gross_q: String = ThemeFactory.fmt_compact_money(40000)
		var go_q: Button = _find_any_button_by_substr(panels_q, "立即交付回款 " + net_q)
		_assert(go_q != null, "Orders Net 1: the deliver button quotes the net payout after the 15%% channel fee (%s)" % net_q)
		_assert(_find_any_button_by_substr(panels_q, "立即交付回款 " + gross_q) == null and _find_label_by_substr(panels_q, "渠道让利后 ¥850/台") != null, "Orders Net 2: the gross figure is gone and the per-unit net price is spelled out")

		# 地标抽屉的工厂产能走工厂扩产曲线（2026 年 8.5x），不是卖场吞吐曲线（2.5x）
		st_q.year = 2026
		var fac_lm_q: int = -1
		for lm_q in data_q.landmarks:
			var lm_dq: Dictionary = lm_q as Dictionary
			var lid_q: int = int(lm_dq.get("id", -1))
			if EstateSim.is_landmark_open(lm_dq, st_q.year) and not EstateSim.is_vacant_plot(lm_dq) and EstateSim.allowed_roles_for_landmark(lm_dq).has("factory") and EstateSim.get_site_by_landmark(st_q, lid_q).is_empty() and RivalAiSim.get_rival_site(st_q, lid_q).is_empty():
				fac_lm_q = lid_q
				break
		var lease_q: Dictionary = EstateSim.lease_landmark(st_q, data_q, fac_lm_q, "factory") if fac_lm_q >= 0 else {"ok": false, "msg": "no leasable factory landmark"}
		var fac_site_q: Dictionary = EstateSim.get_site_by_landmark(st_q, fac_lm_q) if fac_lm_q >= 0 else {}
		var fac_base_q: int = int(fac_site_q.get("factory_capacity", 0))
		var cap_q: int = EstateSim.site_factory_capacity(st_q, fac_base_q)
		var cap_wrong_q: int = int(round(float(fac_base_q) * EstateSim.era_capacity_scale(st_q.year)))
		_main.call("_open_ui_panel", "landmark", fac_lm_q)
		_assert(bool(lease_q.get("ok", false)) and fac_base_q > 0 and cap_q != cap_wrong_q, "Drawer Capacity 1: precondition - a leased factory exists and the two capacity curves disagree (%s)" % str(lease_q.get("msg", "")))
		_assert(fac_base_q > 0 and _find_label_by_substr(panels_q, "%d台/月" % cap_q) != null and _find_label_by_substr(panels_q, "%d台/月" % cap_wrong_q) == null, "Drawer Capacity 2: the landmark drawer shows the factory-curve monthly capacity %d, not the store-curve %d" % [cap_q, cap_wrong_q])

		# 已入驻的租赁据点卡显示合同月租，而不是当年市场承租价
		_main.call("_open_ui_panel", "estate", 2)
		var hq_q: Dictionary = st_q.owned_sites[0]
		var rent_txt_q: String = "%s/月" % ThemeFactory.fmt_compact_money(int(hq_q.get("monthly_rent", 0)))
		var mkt_rent_q: int = EstateSim.current_rent(data_q.landmarks_by_id.get(int(hq_q.get("landmark_id", -1)), {}), st_q.year)
		_assert(String(hq_q.get("mode", "")) == "rent" and mkt_rent_q != int(hq_q.get("monthly_rent", 0)), "Estate Rent 1: precondition - the market rent has drifted away from the signed contract rent")
		_assert(_find_label_by_substr(panels_q, "我方合同月租") != null and _find_label_by_substr(panels_q, rent_txt_q) != null and _find_label_by_substr(panels_q, "年承租价") == null, "Estate Rent 2: the leased-site card shows the contract rent %s instead of the %d market quote" % [rent_txt_q, mkt_rent_q])

		# 商报「创刊于」= 公司成立年，不随滚动保留的最近 24 期漂移
		var np_n_q: int = st_q.newspapers.size()
		if np_n_q > 0:
			(st_q.newspapers[np_n_q - 1] as Dictionary)["year"] = 1999
		_main.call("_open_ui_panel", "newspaper", -1)
		_assert(np_n_q > 0 and st_q.start_year == 1984 and _find_label_by_substr(panels_q, "创刊于 1984 年") != null and _find_label_by_substr(panels_q, "创刊于 1999") == null, "Gazette Founding Year: the masthead keeps the founding year even when the oldest retained issue is newer")

		# 月报 KPI 的成本口径文案与月结字段一致
		_main.call("_open_ui_panel", "report", 0)
		var reported_cost := int(st_q.last_month_summary.get("operating_expense", 0)) + int(st_q.last_month_summary.get("equipment_depreciation", 0))
		_assert(not st_q.last_month_summary.is_empty() and _find_label_by_substr(panels_q, "上月固定成本（工资/房租/广宣/利息/持有）") != null and _find_label_by_substr(panels_q, "上月运营成本（含设备折旧） " + ThemeFactory.fmt_compact_money(reported_cost)) != null, "Report cost labels show fixed costs separately and the exact operating cost including depreciation, excluding stock purchases")

		# 没有研发工程师把关品控时，「一键排满高利 OEM」置灰而不是点了必败
		st_q.oem_contracts = [{"id": 9803, "units": 100, "total_profit": 5000, "gross_total": 9000, "material_cost": 4000, "client_name": "口径委办厂", "item_name": "口径测试模组", "rep_gain": 1, "category_id": 15}]
		var lab_ids_q: Array = []
		for m_q in st_q.staff:
			if String(m_q.get("room", "")) == "lab":
				lab_ids_q.append(int(m_q.get("id", -1)))
				m_q["room"] = "sales"
		_main.call("_open_ui_panel", "factory", -1)
		var fill_q: Button = _find_any_button_by_substr(panels_q, "一键排满高利 OEM")
		_assert(fill_q != null and fill_q.disabled, "OEM Fill 1: 'fill the line with OEM' is disabled while no lab engineer can run QC")
		for m_q2 in st_q.staff:
			if lab_ids_q.has(int(m_q2.get("id", -1))):
				m_q2["room"] = "lab"
		_main.call("_open_ui_panel", "factory", -1)
		var fill_q2: Button = _find_any_button_by_substr(panels_q, "一键排满高利 OEM")
		_assert(not lab_ids_q.is_empty() and fill_q2 != null and not fill_q2.disabled, "OEM Fill 2: the button re-enables once a lab engineer is staffed")

		# 月净现金流为负时只出一个负号（金额格式化自带「−」）
		var sum_q: Dictionary = st_q.last_month_summary
		sum_q["sales_revenue"] = 1000
		sum_q["other_operating_rev"] = 0
		sum_q["investing_in"] = 0
		sum_q["financing_in"] = 0
		sum_q["fixed_cost"] = 665000
		sum_q["operating_expense"] = 0
		sum_q["inventory_purchase"] = 0
		sum_q["investing_out"] = 50000
		sum_q["renewal_cost"] = 50000
		sum_q["income_tax"] = 40000
		sum_q["non_operating"] = -10000
		sum_q["other_cash_net"] = 0
		sum_q["cash_open"] = 1000000
		sum_q["cash_end"] = 236000
		sum_q["month_cash_delta"] = -764000
		sum_q["financing_out"] = 0
		_main.call("_open_ui_panel", "stocks", -1)
		for detail in ["年度所得税 " + ThemeFactory.fmt_compact_money(-40000), "售后设备 " + ThemeFactory.fmt_compact_money(-50000), "营业外 " + ThemeFactory.fmt_compact_money(-10000)]:
			_assert(_count_labels_with_substr(panels_q, detail) > 0, "Cash flow includes each monthly settlement detail: " + detail)
		var net_title_q: Label = _find_label_by_substr(panels_q, "月净现金流")
		var net_val_q: String = ""
		if net_title_q != null and net_title_q.get_parent() is HBoxContainer:
			for sib_q in (net_title_q.get_parent() as HBoxContainer).get_children():
				if sib_q is Label and sib_q != net_title_q and String((sib_q as Label).text).find("万") != -1:
					net_val_q = String((sib_q as Label).text)
		_assert(net_val_q == ThemeFactory.fmt_compact_money(-764000) + " ↘" and _count_labels_with_substr(panels_q, "−−") == 0, "Net Cash Sign: negative monthly net cash prints a single minus (got '%s')" % net_val_q)

		# 友商会谈：2 个月冷却期内除「设宴结盟」外的动作置灰；关系不足时联促/购专利置灰
		var rv_q: Dictionary = {}
		for r_q in st_q.rivals:
			if int(r_q.get("found_year", 1984)) <= st_q.year and not RivalrySim.is_rival_acquired(st_q, int(r_q.get("id", -1))):
				rv_q = r_q
				break
		var rid_q: int = int(rv_q.get("id", -1))
		rv_q["relation"] = 30
		rv_q["last_diplomacy_turn"] = st_q.turn_index
		rv_q["last_befriend_turn"] = -99
		_main.call("_open_ui_panel", "rival_interact", rid_q)
		var bf_q: Button = _find_any_button_by_substr(panels_q, "设宴结盟")
		var pr_q: Button = _find_any_button_by_substr(panels_q, "签署联促")
		var lc_q: Button = _find_any_button_by_substr(panels_q, "洽购专利")
		var pc_q: Button = _find_any_button_by_substr(panels_q, "公开叫板")
		_assert(not rv_q.is_empty() and bf_q != null and not bf_q.disabled and pr_q != null and pr_q.disabled and lc_q != null and lc_q.disabled and pc_q != null and pc_q.disabled and not String(pc_q.tooltip_text).is_empty(), "Diplomacy Cooldown: during the 2-month cooldown every action except the banquet is disabled with a reason")
		rv_q["last_diplomacy_turn"] = st_q.turn_index - 5
		rv_q["relation"] = 30
		_main.call("_open_ui_panel", "rival_interact", rid_q)
		var pr_q2: Button = _find_any_button_by_substr(panels_q, "签署联促")
		var lc_q2: Button = _find_any_button_by_substr(panels_q, "洽购专利")
		_assert(pr_q2 != null and not pr_q2.disabled and lc_q2 != null and lc_q2.disabled and String(lc_q2.tooltip_text).find("在研项目") != -1, "Diplomacy Gates: past the cooldown with relation 30 the joint promo is clickable, while buying a patent stays disabled without a project")
		rv_q["relation"] = 5
		_main.call("_open_ui_panel", "rival_interact", rid_q)
		var pr_q3: Button = _find_any_button_by_substr(panels_q, "签署联促")
		_assert(pr_q3 != null and pr_q3.disabled and String(pr_q3.tooltip_text).find("+20") != -1, "Diplomacy Gates: joint promo is disabled below relation +20 and says so")

		# 挖角攻心：声望不达标时四项攻心置灰（同 TalentSim.approach_poach_target 的门槛）
		st_q.reputation = 0
		var tid_q: int = -1
		var min_rep_q: int = 0
		for t_q in data_q.talents_by_id.values():
			var t_dq: Dictionary = t_q as Dictionary
			if bool(t_dq.get("free_agent", true)) or int(t_dq.get("appear_year", 1984)) > st_q.year:
				continue
			var ps_q: Dictionary = TalentSim.get_poach_state(st_q, data_q, int(t_dq.get("id", -1)))
			if int(ps_q.get("min_rep", 0)) > 0 and not (ps_q.get("employer", {}) as Dictionary).is_empty():
				tid_q = int(t_dq.get("id", -1))
				min_rep_q = int(ps_q.get("min_rep", 0))
				break
		_main.call("_open_ui_panel", "poach_negotiate", tid_q)
		var po_q: Button = _find_any_button_by_substr(panels_q, "声望不足（需 %d）" % min_rep_q)
		_assert(tid_q >= 0 and po_q != null and po_q.disabled, "Poach Reputation Gate: approach buttons are disabled with the required reputation while the company falls short")
		var po_act_m: Control = panels_q.get("_modal_action_margin") as Control
		_assert(po_act_m != null and po_act_m.get_combined_minimum_size().y <= 80.0, "Poach Footer Guard: docked footer min-height stays compact (<=80px, got %.1f)" % (po_act_m.get_combined_minimum_size().y if po_act_m != null else -1.0))

		# 赛道已退市的产品点「迭代」：明确拒绝，不再静默切到别的赛道却沿用旧品名
		panels_q.call("close_panel", true)
		st_q.turn_index = 600
		var sun_cid_q: int = -1
		for c_q in data_q.categories:
			var sm_q: int = int((c_q as Dictionary).get("sunset_month", -1))
			if sm_q >= 0 and st_q.turn_index >= sm_q:
				sun_cid_q = int((c_q as Dictionary).get("id", -1))
				break
		panels_q.call("_start_upgrade_for_product", {"id": 9899, "name": "退市赛道测试品", "category_id": sun_cid_q, "version": 1})
		var toast_lbl_q: Label = _main.get("_toast_lbl") as Label
		var rd_open_q: bool = bool(panels_q.get("visible")) and String(panels_q.get("_current_panel")) == "research"
		_assert(sun_cid_q >= 0 and not rd_open_q and toast_lbl_q != null and String(toast_lbl_q.text).find("无法再迭代下一代") != -1, "Sunset Iterate: iterating a product whose track has left the market is refused with an explanation instead of silently switching tracks")

		# 只投了单品广宣时，飞艇悬浮提示展示主推单品的加成，而不是「未投放 · +0%」
		st_q.company_ad_tier = 0
		op_q["ad_tier"] = 2
		op_q["obsolete"] = false
		var cv_q: Control = _main.get("_city_view") as Control
		var meta_lbl_q: Label = null
		if cv_q != null:
			meta_lbl_q = cv_q.get("_hover_tip_meta") as Label
			cv_q.call("_update_ad_hover_tip", Vector2(120.0, 120.0))
		var meta_txt_q: String = String(meta_lbl_q.text) if meta_lbl_q != null else ""
		_assert(String(meta_txt_q).find("未投放") == -1 and String(meta_txt_q).find("口径测试品") != -1 and String(meta_txt_q).find("+") != -1, "Ad Hover Tip: with only product ads running the airship tip names the featured product and its boost (got '%s')" % meta_txt_q)

		_assert(String(meta_txt_q).find("未投放") == -1 and String(meta_txt_q).find("口径测试品") != -1 and String(meta_txt_q).find("+") != -1, "Ad Hover Tip: with only product ads running the airship tip names the featured product and its boost (got '%s')" % meta_txt_q)

		# v3.0 M3 UI E2E: L1 非模态运营自动驾驶浮卡、真决策红点跳转与底部 5 坞跨面板直切
		var btn_ap_q: Button = _main.get("_btn_autopilot") as Button
		var pop_ap_q: Control = _main.get("_autopilot_popover") as Control
		var dot_ap_q: Control = _main.get("_dot_autopilot") as Control
		_assert(btn_ap_q != null and pop_ap_q != null, "v3.0 M3 HUD: top bar mounts Autopilot pill and L1 non-modal popover")
		st_q.staff.append({"id": 9901, "name": "李关键", "loyalty": 42, "monthly_salary": 1800, "room": "lab"})
		var saved_projs_ap: Array = st_q.active_projects.duplicate(true)
		st_q.active_projects.append({"id": 9988, "name": "386DX-33 工业级 ISA 兼容主板", "category_id": 15, "progress": 88.0, "budget": 50000})
		_main.call("_sync_all_views")
		_assert(dot_ap_q != null and dot_ap_q.visible, "v3.0 M3 HUD: low-loyalty staff triggers Autopilot high-priority red dot")
		if btn_ap_q != null:
			btn_ap_q.pressed.emit()
		_assert(pop_ap_q != null and pop_ap_q.visible and not bool(panels_q.get("visible")), "v3.0 M3 HUD: clicking Autopilot opens L1 non-modal popover without opening blocking modal")
		var b_full_ap: Button = _find_any_button_by_substr(pop_ap_q, "全权托管")
		var b_close_ap: Button = _find_any_button_by_substr(pop_ap_q, "收起")
		var b_price_ap: Button = _find_any_button_by_substr(pop_ap_q, "智能公允调价")
		var vp_ap: Vector2 = _main.get_viewport_rect().size
		var ap_min_w: float = pop_ap_q.get_combined_minimum_size().x
		var ap_rect: Rect2 = pop_ap_q.get_global_rect()
		_assert(pop_ap_q.grow_horizontal == Control.GROW_DIRECTION_BEGIN and ap_min_w <= 368.0 and ap_rect.end.x <= vp_ap.x - 10.0 and ap_rect.position.x >= 0.0,
			"HUD Popover Bounds: _autopilot_popover with long title stays within viewport right edge (min_w=%.0f rect=%s vp=%.0f)" % [ap_min_w, str(ap_rect), vp_ap.x])
		_assert(b_close_ap != null and b_full_ap != null and b_close_ap.get_global_rect().end.x <= vp_ap.x - 10.0 and b_full_ap.get_global_rect().end.x <= vp_ap.x - 10.0,
			"HUD Popover Bounds: 收起 & 全权托管 buttons stay fully visible inside viewport")
		st_q.active_projects = saved_projs_ap
		if b_full_ap != null:
			b_full_ap.pressed.emit()
		if b_price_ap != null:
			b_price_ap.pressed.emit()
		_assert(st_q.auto_ops_mode == 3 and st_q.auto_fair_pricing_active() and st_q.active_autopilot_count() == 5, "v3.0 M3 HUD: popover toggles full autopilot + auto_fair_pricing to 5/5")
		var b_rep_tab_ap: Button = _find_any_button_by_substr(pop_ap_q, "上月战报")
		_assert(b_rep_tab_ap != null, "v3.0.1 HUD: autopilot popover exposes Last-Month Report tab")
		if b_rep_tab_ap != null:
			b_rep_tab_ap.pressed.emit()
		var b_todo_tab_ap: Button = _find_any_button_by_substr(pop_ap_q, "本月待办")
		if b_todo_tab_ap != null:
			b_todo_tab_ap.pressed.emit()
		var b_go_ap: Button = _find_any_button_by_substr(pop_ap_q, "应对")
		if b_go_ap == null:
			b_go_ap = _find_any_button_by_substr(pop_ap_q, "抓住")
		_assert(b_go_ap != null, "v3.0.1 HUD: popover lists dual-channel action jump button (应对/抓住)")
		if b_go_ap != null:
			b_go_ap.pressed.emit()
		_assert(pop_ap_q != null and not pop_ap_q.visible and bool(panels_q.get("visible")), "v3.0 M3 HUD: clicking decision jump closes L1 popover and opens target workbench")
		# 5 坞跨工作台直切（不先关窗直接从人才切资本）
		var btn_stk_q: Button = _main.get("_btn_stocks") as Button
		if btn_stk_q != null:
			btn_stk_q.pressed.emit()
		_assert(bool(panels_q.get("visible")) and String(panels_q.get("_current_panel")) == "stocks", "v3.0 M3 L2 Dock: clicking dock hub switches workbenches directly without closing first")

		# UI P1/P2 回归：弹窗开启锁定推进按钮、晋升横幅不因切面板被清、空货架显示当月可签数、静态复位与未解锁门槛保护
		var btn_m_lock: Button = _main.get("_btn_advance_month") as Button
		var btn_q_lock: Button = _main.get("_btn_advance_quarter") as Button
		_assert(btn_m_lock != null and btn_m_lock.disabled and btn_q_lock != null and btn_q_lock.disabled, "UI P1-1: turn pod advance buttons disable while L2 modal panel is open")
		_main.set("_pending_grade_banner", {"title": "企业评级晋升 · A级", "text": "回归验证横幅"})
		_main.call("_open_ui_panel", "market", 0)
		_assert(not (_main.get("_pending_grade_banner") as Dictionary).is_empty(), "UI P1-2: switching panels preserves queued _pending_grade_banner")
		panels_q.call("close_panel", true)
		_assert(not btn_m_lock.disabled and not btn_q_lock.disabled, "UI P1-1: closing panel re-enables turn pod advance buttons")
		var b_pan_p1: Control = _main.get("_banner_panel") as Control
		_assert(b_pan_p1 != null and b_pan_p1.visible and (_main.get("_pending_grade_banner") as Dictionary).is_empty(), "UI P1-2: closing panel displays and drains queued _pending_grade_banner")
		st_q.agencies.clear()
		st_q.own_products.clear()
		_main.call("_open_ui_panel", "market", 0)
		var avail_n_p1: int = MarketSim.available_catalog(st_q, _main.get("data")).size()
		_assert(_count_labels_with_substr(panels_q, "当月现有 %d 款可签" % avail_n_p1) >= 1, "UI P1-6: empty shelf shows current available_catalog count instead of 43-year total")
		TalentPanel.mkt_page_index = 2
		TalentPanel.leg_page_index = 3
		ReportPanel._chart_mode = "dual_cost"
		RivalryPanel._selected_rival_id = 77
		panels_q.call("bind", _main.get("data"), st_q)
		_assert(TalentPanel.mkt_page_index == 0 and TalentPanel.leg_page_index == 0 and ReportPanel._chart_mode == "cashflow" and RivalryPanel._selected_rival_id == -1, "UI P2-7: GamePanels.bind resets all static panel view state")

		# 传奇名将高管内阁 UI E2E：空缺态引导、注入传奇任命 CTO、实发津贴/契合度/内景同步与卸任恢复
		_main.call("_open_ui_panel", "talent", 0)
		var cab_ex: Node = panels_q.find_child("ExecutiveCabinetBar", true, false)
		_assert(cab_ex != null and _find_label_by_substr(cab_ex, "尚无在职传奇名将") != null and _find_button_by_substr(cab_ex, "去友商名将录挖角") != null, "Executive UI 0: vacant cabinet prompts poaching when no legendary staff is hired")
		_assert(_find_any_button_by_substr(panels_q, "任CTO") == null, "Executive UI 0b: ordinary staff cards do not expose executive appointment buttons")
		var leg_ex: Dictionary = {
			"id": 9951, "name": "严光华", "age": 38, "role": "hardware", "room": "lab",
			"tech_skill": 94, "biz_skill": 78, "loyalty": 85, "affection": 50,
			"monthly_salary": 2000, "legendary": true,
		}
		st_q.staff.insert(0, leg_ex)
		TalentPanel.selected_staff_id = 9951
		_main.call("_open_ui_panel", "talent", 0)
		var btn_cto_ex: Button = _find_button_by_substr(panels_q, "任CTO")
		_assert(btn_cto_ex != null, "Executive UI 1: hired legendary staff card exposes '任CTO' button")
		if btn_cto_ex != null:
			btn_cto_ex.pressed.emit()
		_assert(int(st_q.executives.get("cto", -1)) == 9951 and TalentSim.effective_monthly_salary(st_q, leg_ex) == 2300, "Executive UI 2: clicking '任CTO' seats executives.cto=9951 with +15% stipend (¥2300)")
		var cab_ex2: Node = panels_q.find_child("ExecutiveCabinetBar", true, false)
		_assert(cab_ex2 != null and _find_label_by_substr(cab_ex2, "专长契合 100%") != null and _find_label_by_substr(cab_ex2, "津贴 +15%") != null, "Executive UI 3: ExecutiveCabinetBar displays seated CTO fit badge and +15% stipend")
		_assert(_find_label_by_substr(panels_q, "¥2,300") != null and _find_button_by_substr(panels_q, "卸任CTO") != null, "Executive UI 4: legend card shows stipend salary ¥2,300 and '卸任CTO' toggle")
		var ov_ex: Node = _main.get("_office_view")
		var rail_ex: Node = ov_ex.get("_staff_rail") if ov_ex != null else null
		if ov_ex != null:
			ov_ex.call("_rebuild_staff_rail")
		_assert(rail_ex != null and _find_label_by_substr(rail_ex, "CTO") != null, "Executive UI 5: office interior roster displays gold CTO badge")
		var btn_dis_ex: Button = _find_button_by_substr(cab_ex2, "卸任") if cab_ex2 != null else null
		_assert(btn_dis_ex != null, "Executive UI 6: ExecutiveCabinetBar seated CTO card provides '卸任' button")
		if btn_dis_ex != null:
			btn_dis_ex.pressed.emit()
		if ov_ex != null:
			ov_ex.call("_rebuild_staff_rail")
		_assert(int(st_q.executives.get("cto", -1)) == -1 and TalentSim.effective_monthly_salary(st_q, leg_ex) == 2000 and (rail_ex == null or _find_label_by_substr(rail_ex, "CTO") == null), "Executive UI 7: clicking '卸任' clears executives.cto=-1, restores base salary, and removes CTO badge")

		# 人才市场付费刷新守卫：验证均衡/定向招销售与管理人才扣费、生成岗位与筛选联动
		st_q.cash = 500000
		_main.call("_open_ui_panel", "talent", 1)
		_assert(_batch_menu_has(panels_q, "TalentRefreshMenuBtn", "mgmt") and _batch_menu_has(panels_q, "TalentRefreshMenuBtn", "sales"), "Talent Paid Refresh 1: TalentRefreshMenuBtn exposes targeted mgmt/sales refresh options")
		var cash_b4_mgmt: int = st_q.cash
		var cost_mgmt_ref: int = NpcEventSim.paid_refresh_cost(st_q, "mgmt")
		_assert(_trigger_batch_menu(panels_q, "TalentRefreshMenuBtn", "mgmt"), "Talent Paid Refresh 2: trigger targeted mgmt refresh")
		var mgmt_cnt_ref: int = 0
		for gc_m in st_q.generic_candidates:
			if String((gc_m as Dictionary).get("role", "")) == "mgmt":
				mgmt_cnt_ref += 1
		_assert(st_q.cash == cash_b4_mgmt - cost_mgmt_ref and mgmt_cnt_ref >= 3 and TalentPanel.mkt_filter == "mgmt", "Talent Paid Refresh 3: mgmt refresh deducts %d, spawns >=3 mgmt candidates (%d), and focuses mgmt filter" % [cost_mgmt_ref, mgmt_cnt_ref])
		_assert(_trigger_batch_menu(panels_q, "TalentRefreshMenuBtn", "sales"), "Talent Paid Refresh 4: trigger targeted sales refresh")
		var sales_cnt_ref: int = 0
		for gc_s in st_q.generic_candidates:
			if String((gc_s as Dictionary).get("role", "")) == "sales":
				sales_cnt_ref += 1
		_assert(sales_cnt_ref >= 3 and TalentPanel.mkt_filter == "sales", "Talent Paid Refresh 5: sales refresh spawns >=3 sales candidates (%d) and focuses sales filter" % sales_cnt_ref)
		TalentPanel.mkt_filter = "all"
		panels_q.call("close_panel", true)

		# 重要消息中心 E2E：验证挖角/跳槽/大事件归档、顶栏红点、单条删除、批量清空与存档往返
		st_q.clear_inbox_messages("all")
		st_q.add_inbox_message("talent", "挖角成功", "成功挖角严光华", "从友商延揽严光华加盟研发室。", "gold")
		st_q.add_inbox_message("talent", "员工跳槽", "李明离职跳槽友商", "因忠诚度偏低，李明离职跳槽。", "danger")
		st_q.add_inbox_message("event", "时代大事件", "1992 南巡讲话", "市场经济浪潮全面开启。", "gold")
		_main.call("_sync_inbox_badge")
		var b_inb_e: Button = _main.get("_btn_inbox") as Button
		var d_inb_e: Control = _main.get("_dot_inbox") as Control
		_assert(b_inb_e != null and d_inb_e != null and d_inb_e.visible and st_q.unread_inbox_count() == 3, "Inbox UI 1: HUD message icon shows red unread dot for 3 new messages")
		if b_inb_e != null:
			b_inb_e.pressed.emit()
		_assert(bool(panels_q.visible) and String(panels_q.get("_current_panel")) == "inbox", "Inbox UI 2: clicking HUD message icon opens inbox modal")
		var first_id_inb: int = int((st_q.inbox_messages[0] as Dictionary).get("id", -1))
		var b_del_1: Button = panels_q.find_child("InboxDelBtn_%d" % first_id_inb, true, false) as Button
		_assert(b_del_1 != null, "Inbox UI 3: renders per-message delete button")
		if b_del_1 != null:
			b_del_1.pressed.emit()
		_assert(st_q.inbox_messages.size() == 2, "Inbox UI 4: clicking delete removes that single message (3 -> 2)")
		var st_inb_rt: GameState = GameState.from_dict(st_q.to_dict())
		_assert(st_inb_rt.inbox_messages.size() == 2, "Inbox UI 5: inbox_messages persists across save/load roundtrip")
		var b_clr_inb: Button = panels_q.find_child("InboxClearBtn", true, false) as Button
		_assert(b_clr_inb != null, "Inbox UI 6: renders 2-step clear button")
		if b_clr_inb != null:
			b_clr_inb.pressed.emit()
			b_clr_inb.pressed.emit()
		_assert(st_q.inbox_messages.is_empty(), "Inbox UI 7: confirming clear empties inbox cleanly")
		panels_q.call("close_panel", true)
		_assert(d_inb_e != null and not d_inb_e.visible, "Inbox UI 8: closing emptied inbox hides unread red dot")

		# 回归守卫：我的在售货架滚动到底部后点击商品不丢滚动位置与高亮聚焦
		st_q.cash = 5000000
		st_q.office_facilities["sales"] = 3
		for p_raw_s in MarketSim.available_catalog(st_q, data_q):
			MarketSim.sign_agency(st_q, data_q, int((p_raw_s as Dictionary).get("pid", 0)), 30)
		while st_q.own_products.size() < 10:
			var oi_s: int = st_q.own_products.size()
			st_q.own_products.append({
				"id": 9960 + oi_s, "name": "滚动验证品%d" % oi_s, "category_id": 1, "kind": "software",
				"score": 80, "quality": 80, "stock": 40, "sell_price": 1600, "unit_cost": 400, "price": 1600,
				"months_on_market": 1, "total_sold": 10, "total_rev": 16000, "total_profit": 12000,
				"dev_cost": 10000, "ad_tier": 0, "version": 1,
			})
		MarketShelfView.shelf_filter = "all"
		MarketShelfView.shelf_page = "live"
		_main.call("_open_ui_panel", "market", 0)
		return false

	if _step == 44:
		var panels_sc: Control = _main.get("_panels")
		var l_sc: ScrollContainer = panels_sc.find_child("MasterLeftScroll", true, false) as ScrollContainer
		var l_vb: Node = panels_sc.find_child("MasterLeftVBox", true, false)
		var rows_sc: Array = _collect_master_rows(l_vb)
		if l_sc != null and rows_sc.size() >= 6:
			var vsb_sc: VScrollBar = l_sc.get_v_scroll_bar()
			l_sc.scroll_vertical = int(maxf(0.0, vsb_sc.max_value - vsb_sc.page))
			_shelf_scroll_target_y = l_sc.scroll_vertical
			_shelf_scroll_target_idx = rows_sc.size() - 1
		return false

	if _step == 45:
		var panels_sc2: Control = _main.get("_panels")
		var l_vb2: Node = panels_sc2.find_child("MasterLeftVBox", true, false)
		var rows_sc2: Array = _collect_master_rows(l_vb2)
		if _shelf_scroll_target_idx >= 0 and _shelf_scroll_target_idx < rows_sc2.size():
			var last_r: Control = rows_sc2[_shelf_scroll_target_idx] as Control
			var cpos: Vector2 = last_r.get_global_rect().get_center()
			var ev_d: InputEventMouseButton = InputEventMouseButton.new()
			ev_d.button_index = MOUSE_BUTTON_LEFT
			ev_d.pressed = true
			ev_d.position = last_r.size * 0.5
			ev_d.global_position = cpos
			last_r.gui_input.emit(ev_d)
			var ev_u: InputEventMouseButton = InputEventMouseButton.new()
			ev_u.button_index = MOUSE_BUTTON_LEFT
			ev_u.pressed = false
			ev_u.position = last_r.size * 0.5
			ev_u.global_position = cpos
			last_r.gui_input.emit(ev_u)
		return false

	if _step == 48:
		var panels_sc3: Control = _main.get("_panels")
		var l_sc3: ScrollContainer = panels_sc3.find_child("MasterLeftScroll", true, false) as ScrollContainer
		var l_vb3: Node = panels_sc3.find_child("MasterLeftVBox", true, false)
		var rows_sc3: Array = _collect_master_rows(l_vb3)
		var sel_i3: int = -1
		for i3 in range(rows_sc3.size()):
			if bool((rows_sc3[i3] as Control).get_meta("is_selected", false)):
				sel_i3 = i3
		_assert(_shelf_scroll_target_y > 50 and l_sc3 != null and abs(l_sc3.scroll_vertical - _shelf_scroll_target_y) <= 2 and sel_i3 == _shelf_scroll_target_idx, "Market Shelf Scroll: clicking bottom item preserves left scroll (%d vs %d) and selection (%d/%d)" % [l_sc3.scroll_vertical if l_sc3 != null else -1, _shelf_scroll_target_y, sel_i3, _shelf_scroll_target_idx])
		panels_sc3.call("close_panel", true)

		# 移动端 1.25× 与 1.35× DPI 缩放布局 E2E：校验顶栏（含全胶囊开启）、主弹窗与地产面板零溢出
		var old_csf_m: float = root.content_scale_factor
		var st_mob: GameState = _main.get("state") as GameState
		var old_debt_m: int = st_mob.debt
		var old_sum_m: Dictionary = st_mob.last_month_summary.duplicate(true)
		st_mob.debt = 120000
		st_mob.last_month_summary = {"net_delta": 65000, "gross_profit": 90000, "fixed_cost": 15000, "operating_expense": 10000}
		ThemeFactory.set_touch_mode(true)
		root.content_scale_factor = 1.25
		_main.call("_apply_mobile_safe_area")
		_main.call("_sync_all_views")
		var mob_vp: Vector2 = root.get_visible_rect().size
		var top_r_m: Control = _main.get("_top_row") as Control
		_assert(top_r_m != null and top_r_m.get_combined_minimum_size().x <= mob_vp.x - 28.0, "Mobile 1.25x HUD: top bar min width %.0f fits within %.0f with all pills" % [top_r_m.get_combined_minimum_size().x if top_r_m != null else 9999.0, mob_vp.x - 28.0])
		panels_sc3.call("open_panel", "market", 0)
		panels_sc3.call("_sync_overlay_geometry")
		var mc_mob: Control = panels_sc3.get("_modal_card") as Control
		var dr_mob: Control = panels_sc3.get("_drawer_card") as Control
		_assert(mob_vp.y <= 660.0 and mc_mob != null and mc_mob.size.x <= mob_vp.x and mc_mob.size.y <= mob_vp.y - 74.0, "Mobile 1.25x DPI Layout 1: market modal fits within %s above 74px touch dock (got %s)" % [str(mob_vp), str(mc_mob.size if mc_mob != null else Vector2.ZERO)])
		_assert(dr_mob != null and dr_mob.size.y <= mob_vp.y - 96.0 and dr_mob.position.x + dr_mob.size.x <= mob_vp.x, "Mobile 1.25x DPI Layout 2: landmark drawer fits within %s viewport (got pos=%s size=%s)" % [str(mob_vp), str(dr_mob.position if dr_mob != null else Vector2.ZERO), str(dr_mob.size if dr_mob != null else Vector2.ZERO)])
		panels_sc3.call("close_panel", true)
		root.content_scale_factor = 1.35
		_main.call("_apply_mobile_safe_area")
		_main.call("_sync_all_views")
		var mob_vp135: Vector2 = root.get_visible_rect().size
		_assert(top_r_m != null and top_r_m.get_combined_minimum_size().x <= mob_vp135.x - 28.0, "Mobile 1.35x HUD: top bar min width %.0f fits within %.0f with all pills" % [top_r_m.get_combined_minimum_size().x if top_r_m != null else 9999.0, mob_vp135.x - 28.0])
		panels_sc3.call("open_panel", "estate", 0)
		panels_sc3.call("_sync_overlay_geometry")
		_assert(mc_mob != null and mc_mob.get_combined_minimum_size().x <= mob_vp135.x, "Mobile 1.35x Estate: modal min width %.0f fits within %.0f (zero 36px overflow)" % [mc_mob.get_combined_minimum_size().x if mc_mob != null else 9999.0, mob_vp135.x])
		panels_sc3.call("close_panel", true)
		# 开局向导 Step 1（5张选角卡）与 Step 2（4栋办公楼）在 1.25× 与 1.35× DPI 视口下零右侧溢出回归守卫
		var wiz1_r: Control = _main.get("_wizard_step1_root") as Control
		var wiz2_m: Control = _main.get("_step2_modal_shell") as Control
		var wiz2_t: Control = _main.get("_step2_top_banner") as Control
		_assert(wiz1_r != null and wiz1_r.get_combined_minimum_size().x <= mob_vp135.x, "Wizard Step1 1.35x DPI Fit: 5-card protagonist board min width %.0f fits within %.0f (zero right clip)" % [wiz1_r.get_combined_minimum_size().x if wiz1_r != null else 9999.0, mob_vp135.x])
		_assert(wiz2_m != null and wiz2_m.get_combined_minimum_size().x <= mob_vp135.x and wiz2_t != null and wiz2_t.get_combined_minimum_size().x <= mob_vp135.x, "Wizard Step2 1.35x DPI Fit: starter office modal (%.0f) & top strip (%.0f) fit within %.0f" % [wiz2_m.get_combined_minimum_size().x if wiz2_m != null else 9999.0, wiz2_t.get_combined_minimum_size().x if wiz2_t != null else 9999.0, mob_vp135.x])
		st_mob.debt = old_debt_m
		st_mob.last_month_summary = old_sum_m
		root.content_scale_factor = old_csf_m
		ThemeFactory.set_touch_mode(false)
		_main.call("_apply_mobile_safe_area")
		_main.call("_sync_all_views")
		return false

	if _step == 49:
		# 22. Phase A 新增 UI 闭环 E2E：商战 Tab 3「标准与洗牌」+ 月报幕行业胶囊 + 流动性危机危险顶栏 + 尾席曝光提示
		var st_pa: GameState = _main.get("state") as GameState
		var data_pa: DataLoader = _main.get("data") as DataLoader
		var panels_pa: Control = _main.get("_panels") as Control
		var saved_pa_y: int = st_pa.year
		var saved_pa_t: int = st_pa.turn_index
		var saved_pa_wars: Array = st_pa.standard_wars.duplicate(true)
		var saved_pa_cliffs: Dictionary = st_pa.cliff_decisions.duplicate(true)
		var saved_pa_winter: Dictionary = st_pa.winter_distressed_rivals.duplicate(true)
		var saved_pa_liq: Dictionary = st_pa.liquidity_crisis.duplicate(true)
		var saved_pa_ev: Dictionary = st_pa.pending_era_event.duplicate(true)
		var saved_pa_ags: Array = st_pa.agencies.duplicate(true)

		st_pa.year = 1998
		st_pa.turn_index = 170
		st_pa.standard_wars = [{
			"id": "std_e2e", "name": "PC 办公生态标准", "cats": [0, 1], "start_turn": 164, "end_turn": 176,
			"status": "active", "mode": "fund", "fund": 200000, "p_score": 62.0, "r_score": 38.0, "share": 0.62, "winner": "", "loser_until": -1,
		}]
		st_pa.cliff_decisions = {"11": {"choice": 1, "successor_id": 0, "old_best_q": 82, "trigger_turn": 162, "window_start": 162, "resolved": false}}
		var rv0_id: int = int((st_pa.rivals[0] as Dictionary).get("id", 0)) if not st_pa.rivals.is_empty() else 0
		st_pa.winter_distressed_rivals = {str(rv0_id): 175}

		# (a) 商战中心 Tab 3「标准与洗牌」真实点击切页与渲染宽度契约
		_main.call("_open_ui_panel", "rivalry")
		var ind_tab_b: Button = _find_button_by_substr(panels_pa, "标准与洗牌")
		if ind_tab_b != null:
			ind_tab_b.pressed.emit()
		var mc_pa: Control = panels_pa.get("_modal_card") as Control
		_assert(bool(panels_pa.visible) and String(panels_pa.get("_current_panel")) == "rivalry" and ind_tab_b != null, "PhaseA UI 1: rivalry tab 3 button found and clicked cleanly")
		_assert(_find_live_label_by_substr(panels_pa, "行业标准之战与持标授权") != null and _find_live_label_by_substr(panels_pa, "PC 办公生态标准") != null, "PhaseA UI 2: RivalryIndustryView renders active standard war card")
		_assert(_find_live_label_by_substr(panels_pa, "技术断崖转型") != null and _find_live_label_by_substr(panels_pa, "寒冬待购窗口") != null, "PhaseA UI 3: RivalryIndustryView renders cliff and winter sections")
		_assert(mc_pa != null and mc_pa.get_combined_minimum_size().x <= root.get_visible_rect().size.x, "PhaseA UI 4: RivalryIndustryView fits within viewport width")
		panels_pa.call("close_panel", true)

		# (b) 月报幕行业动态 KPI 胶囊（report tab 0 内嵌 ReportCurtainView，可点胶囊为 Button）
		_main.call("_open_ui_panel", "report", 0)
		_assert(_find_button_by_substr(panels_pa, "⚡ 标准战份额") != null and _find_button_by_substr(panels_pa, "⏳ 技术断崖倒计时") != null, "PhaseA UI 5: ReportCurtainView renders clickable active standard war & cliff countdown KPI pills")
		panels_pa.call("close_panel", true)

		# (c) 流动性危机危险顶栏弹窗：校验红条渲染、拦截 ESC 与点击中立项闭环
		st_pa.liquidity_crisis = {"stage": 1, "deficit": 50000, "target_cash": 60000, "turn": 170}
		st_pa.pending_era_event = {
			"id": "liquidity_crisis_170",
			"theme": "danger",
			"chain_tag": "财务危急",
			"year": 1998,
			"month": 3,
			"neutral_idx": 0,
			"title": "【财务危急】现金流跌破警戒线，是否启动流动性处置？",
			"desc": "公司账面资金告急，请立即选择流动性处置方案。",
			"choices": [
				{"label": "硬扛一月缓冲（风险自担）", "action": "liquidity_hold"},
			],
		}
		_main.call("_open_ui_panel", "era_event")
		_assert(_find_live_label_by_substr(panels_pa, "⚠ 财务危急警报") != null and _find_live_label_by_substr(panels_pa, "硬扛一月缓冲") != null, "PhaseA UI 6: liquidity crisis modal renders danger warning banner and choice title")
		_send_key(KEY_ESCAPE)
		_assert(bool(panels_pa.visible) and String(panels_pa.get("_current_panel")) == "era_event", "PhaseA UI 7: liquidity crisis modal blocks Esc before choice")
		var liq_btn_e: Button = _find_button_by_substr(panels_pa, "拍板执行")
		_assert(liq_btn_e != null, "PhaseA UI 8: liquidity crisis choice button renders")
		if liq_btn_e != null:
			liq_btn_e.pressed.emit()
		_assert(st_pa.pending_era_event.is_empty() and int(st_pa.liquidity_crisis.get("stage", 0)) == 2, "PhaseA UI 9: clicking liquidity choice resolves crisis stage cleanly")

		# (d) 1998 尾席代理签约预估显示席位与曝光率（确保已有 3 款代理，新签为第 4 席）
		var avail_pa: Array = MarketSim.available_catalog(st_pa, data_pa)
		while st_pa.agencies.size() < 3:
			var idx_a: int = st_pa.agencies.size()
			st_pa.agencies.append({"pid": 9000 + idx_a, "name": "占位代理%d" % idx_a, "category_id": 0, "stock": 20, "retail_price": 450, "awareness": 92.0, "exclusive": true, "last_month_sold": 30 - idx_a * 5, "retired": false})
		var sample_p_pa: Dictionary = {}
		for p_pa in avail_pa:
			if not bool((p_pa as Dictionary).get("is_signed", false)):
				sample_p_pa = p_pa as Dictionary
				break
		var eco_pa: Dictionary = MarketSim.estimate_catalog_economics(st_pa, data_pa, sample_p_pa) if not sample_p_pa.is_empty() else {}
		_assert(not eco_pa.is_empty() and int(eco_pa.get("seat_rank", 0)) >= 3 and int(eco_pa.get("exposure_pct", 100)) < 100 and String(eco_pa.get("roi_label", "")).find("曝光") >= 0,
			"PhaseA UI 10: 1998 tail agency preview reports seat_rank>=3 and exposure_pct<100 (rank=%d exp=%d%%)" % [int(eco_pa.get("seat_rank", 0)), int(eco_pa.get("exposure_pct", 100))])

		st_pa.agencies = saved_pa_ags
		st_pa.year = saved_pa_y
		st_pa.turn_index = saved_pa_t
		st_pa.standard_wars = saved_pa_wars
		st_pa.cliff_decisions = saved_pa_cliffs
		st_pa.winter_distressed_rivals = saved_pa_winter
		st_pa.liquidity_crisis = saved_pa_liq
		st_pa.pending_era_event = saved_pa_ev
		_completed_steps += 1

		# Step 23: v3.3 90+ 冲刺端到端回归（44dp 触控审计 / 2016+ 平台生态与全球出海 UI / 年代过场生命周期）
		var saved_23_y: int = st_pa.year
		var saved_23_cash: int = st_pa.cash
		var saved_23_rep: int = st_pa.reputation
		var saved_23_own: Array = st_pa.own_products.duplicate(true)
		var saved_23_elv: int = st_pa.ecosystem_level
		var saved_23_edevs: int = st_pa.ecosystem_devs
		var saved_23_ov: Array = st_pa.overseas_markets.duplicate(true)
		var saved_23_touch: bool = ThemeFactory.touch_mode_active

		# (a) 触控模式 44dp 按钮热区校验
		ThemeFactory.set_touch_mode(true)
		_main.call("_apply_touch_targets")
		_main.call("_apply_mobile_safe_area")
		_assert(_main.get("_filter_grid").columns == 2, "Touch filter uses two columns")
		for target: Button in [_main.get("_map_filter_capsule_btn"), _main.get("_map_ad_btn"), _main.get("_map_district_btns")["core"], _main.get("_map_filter_btns")["all"]]:
			_assert(target.custom_minimum_size.y >= 44, "Touch HUD target reaches 44px " + target.text)
		_main.call("_toggle_map_filter_popup", true)
		_assert(not _main.get("_guide_wrap").visible, "Filter menu clears underlying guide controls")
		_main.call("_handle_mobile_back")
		_assert(not _main.get("_map_filter_popup").visible and not panels_pa.visible, "Mobile Back closes filter without opening settings")
		_main.call("_toggle_autopilot_popover", true)
		_main.call("_handle_mobile_back")
		_assert(not _main.get("_autopilot_popover").visible and not panels_pa.visible, "Mobile Back closes operations popover")
		var touch_h_ok: bool = ThemeFactory.eff_btn_height(32.0) >= 44.0
		_assert(touch_h_ok, "v3.3 Touch 44dp: ThemeFactory.eff_btn_height >= 44.0 in touch mode")
		_main.call("_open_ui_panel", "rivalry")
		panels_pa.call("set_safe_insets", Vector4(42, 12, 20, 16))
		var safe_center: Control = panels_pa.get("_modal_center")
		_assert(safe_center.offset_left == 42 and safe_center.offset_top == 12 and safe_center.offset_right == -20 and safe_center.offset_bottom <= -90, "Modal respects notch, home indicator and dock")
		panels_pa.call("set_safe_insets", Vector4.ZERO)
		var ind_tab_23: Button = _find_button_by_substr(panels_pa, "标准与洗牌")
		_assert(ind_tab_23 != null and ind_tab_23.custom_minimum_size.y >= 44.0, "v3.3 Touch 44dp: modal tab button reaches >=44px height in touch mode")
		panels_pa.call("close_panel", true)
		ThemeFactory.set_touch_mode(saved_23_touch)
		_main.call("_apply_touch_targets")
		_main.call("_apply_mobile_safe_area")

		# (b) 2018 后期平台生态升级 + 东南亚出海开拓实操闭环
		st_pa.year = 2018
		st_pa.cash = 90000000
		st_pa.reputation = 82
		st_pa.ecosystem_level = 0
		st_pa.ecosystem_devs = 0
		st_pa.overseas_markets = []
		st_pa.own_products = [
			{"id": 9101, "name": "中关村云枢 OS", "category_id": 0, "weighted_score": 88, "obsolete": false, "stock": 200, "age_months": 6, "unit_cost": 500, "sell_price": 1500},
			{"id": 9102, "name": "海淀智算底座", "category_id": 1, "weighted_score": 86, "obsolete": false, "stock": 200, "age_months": 4, "unit_cost": 600, "sell_price": 1800},
		]
		_main.call("_open_ui_panel", "rivalry")
		var tab_eco: Button = _find_button_by_substr(panels_pa, "标准与洗牌")
		if tab_eco != null:
			tab_eco.pressed.emit()
		var up_eco_b: Button = _find_button_by_substr(panels_pa, "升Lv1")
		var exp_ov_b: Button = _find_button_by_substr(panels_pa, "开拓出海")
		_assert(up_eco_b != null and not up_eco_b.disabled and up_eco_b.text.find("¥") >= 0, "v3.3 Late-Game UI 1: Platform Ecosystem Lv1 button enabled with visible price")
		_assert(exp_ov_b != null and not exp_ov_b.disabled and exp_ov_b.text.find("¥") >= 0, "v3.3 Late-Game UI 2: Overseas Expansion button enabled with visible price")
		if up_eco_b != null:
			up_eco_b.pressed.emit()
		if exp_ov_b != null:
			exp_ov_b.pressed.emit()
		_assert(st_pa.ecosystem_level == 1 and st_pa.ecosystem_devs > 0, "v3.3 Late-Game UI 3: clicking Ecosystem button upgrades to Lv1 with developers")
		_assert(st_pa.overseas_markets.has("sea"), "v3.3 Late-Game UI 4: clicking Overseas button expands SEA market cleanly")
		panels_pa.call("close_panel", true)

		# (c) 月报幕渲染后期生态与出海 KPI 胶囊
		_main.call("_open_ui_panel", "report", 0)
		_assert(_find_button_by_substr(panels_pa, "开放生态 Lv1") != null and _find_button_by_substr(panels_pa, "出海远征 1 大区") != null, "v3.3 Late-Game UI 5: ReportCurtainView displays Ecosystem & Overseas KPI pills")
		panels_pa.call("close_panel", true)

		# (d) 年代跃迁过场接口与 A3 延迟补播机制核验（弹窗占屏时挂起，关窗后自动消费补播）
		var cel_probe: CelebrationOverlay = CelebrationOverlay.new()
		_assert(cel_probe.has_method("play_era_transition"), "v3.3 Era Cutscene: CelebrationOverlay exposes play_era_transition")
		cel_probe.play_era_transition({"era_idx": 1, "from_year": 1992, "to_year": 1993, "title": "1993 电脑城崛起", "subtitle": "测试", "highlights": ["测试要点"]})
		cel_probe.free()
		var saved_dec_era: int = int(_main.get("_last_announced_decade_era"))
		var saved_pend_era: Dictionary = (_main.get("_pending_era_transition") as Dictionary).duplicate(true)
		_main.set("_last_announced_decade_era", 0)
		_main.set("_pending_era_transition", {})
		st_pa.year = 1993
		_main.call("_open_ui_panel", "report", 0)
		var did_defer: bool = bool(_main.call("_check_decade_era_transition", true))
		var pend_now: Dictionary = _main.get("_pending_era_transition") as Dictionary
		_assert(did_defer and not pend_now.is_empty() and int(pend_now.get("to_year", 0)) == 1993, "A3 Deferred Era Transition: queues pending_era_transition when modal/notice occupies screen")
		panels_pa.call("close_panel", true)
		var pend_after: Dictionary = _main.get("_pending_era_transition") as Dictionary
		_assert(pend_after.is_empty(), "A3 Deferred Era Transition: replays and clears pending_era_transition on panel close")
		_main.set("_last_announced_decade_era", saved_dec_era)
		_main.set("_pending_era_transition", saved_pend_era)

		# (e) G1 海外撤出止损按钮实操闭环
		st_pa.year = 2018
		panels_pa.set("_rivalry_tab", 3)
		_main.call("_open_ui_panel", "rivalry")
		var wd_btn_e: Button = _find_button_by_substr(panels_pa, "撤出止损")
		_assert(wd_btn_e != null and not wd_btn_e.disabled, "G1 Overseas UI: expanded region renders enabled '撤出止损' button")
		if wd_btn_e != null:
			wd_btn_e.pressed.emit()
			_assert(st_pa.overseas_markets.has("sea"), "G1 Overseas UI: first click arms confirm without withdrawing SEA")
			wd_btn_e.pressed.emit()
		_assert(not st_pa.overseas_markets.has("sea"), "G1 Overseas UI: clicking '撤出止损' removes SEA from active overseas_markets")
		panels_pa.call("close_panel", true)

		st_pa.year = saved_23_y
		st_pa.cash = saved_23_cash
		st_pa.reputation = saved_23_rep
		st_pa.own_products = saved_23_own
		st_pa.ecosystem_level = saved_23_elv
		st_pa.ecosystem_devs = saved_23_edevs
		st_pa.overseas_markets = saved_23_ov
		return false

	if _step == 50:
		# U3 宽度断言准备：切至 1280×720 桌面模式，验证金融 / 地标 / 生态含金额按钮无 clip_text 且文本宽度 <= 按钮实际宽度
		var st_u3: GameState = _main.get("state") as GameState
		var panels_u3: Control = _main.get("_panels") as Control
		_u3_saved_win_sz = root.size
		_u3_saved_cs_sz = root.content_scale_size
		_u3_saved_cs_asp = root.content_scale_aspect
		_u3_saved_state = {
			"year": st_u3.year,
			"month": st_u3.month,
			"turn_index": st_u3.turn_index,
			"cash": st_u3.cash,
			"debt": st_u3.debt,
			"reputation": st_u3.reputation,
			"ipo": st_u3.ipo_completed,
			"ipo_val": st_u3.ipo_valuation,
			"stocks": st_u3.stocks.duplicate(true),
			"own_products": st_u3.own_products.duplicate(true),
			"eco_lv": st_u3.ecosystem_level,
			"overseas": st_u3.overseas_markets.duplicate(true),
			"touch": ThemeFactory.touch_mode_active,
		}
		root.size = Vector2i(1280, 720)
		root.content_scale_size = Vector2i(1280, 720)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		ThemeFactory.set_touch_mode(false)
		st_u3.year = 2018
		st_u3.month = 6
		st_u3.turn_index = (2018 - 1984) * 12 + 5
		st_u3.cash = 90000000
		st_u3.debt = 500000
		st_u3.reputation = 85
		st_u3.ipo_completed = true
		st_u3.ipo_valuation = 8000000
		var has_pl_stk: bool = false
		for sk_u in st_u3.stocks:
			if bool((sk_u as Dictionary).get("is_player", false)) or int((sk_u as Dictionary).get("id", -1)) == 999:
				has_pl_stk = true
				break
		if not has_pl_stk:
			st_u3.stocks.append({"id": 999, "code": "ZGC8888", "name": "华德(本公司)", "category_id": 0, "price": 32.0, "prev_price": 30.0, "history": [18.0, 24.0, 30.0, 32.0], "held_shares": 50000, "total_shares": 200000, "is_player": true})
		st_u3.ecosystem_level = 0
		st_u3.overseas_markets = []
		st_u3.own_products = [
			{"id": 9101, "name": "中关村云枢 OS", "category_id": 0, "weighted_score": 88, "obsolete": false, "stock": 200, "age_months": 6, "unit_cost": 500, "sell_price": 1500},
			{"id": 9102, "name": "海淀智算底座", "category_id": 1, "weighted_score": 86, "obsolete": false, "stock": 200, "age_months": 4, "unit_cost": 600, "sell_price": 1800},
		]
		_main.call("_apply_mobile_safe_area")
		_main.call("_open_ui_panel", "stocks")
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 51:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Desktop Finance")
		_main.call("_open_ui_panel", "landmark", 1)
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 52:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Desktop Landmark(Owned)")
		_main.call("_open_ui_panel", "landmark", 14)
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 53:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Desktop Landmark(Vacant)")
		panels_u3.set("_rivalry_tab", 3)
		_main.call("_open_ui_panel", "rivalry")
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 54:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Desktop RivalryEco")
		ThemeFactory.set_touch_mode(true)
		_main.call("_apply_mobile_safe_area")
		_main.call("_open_ui_panel", "stocks")
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 55:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Touch Finance")
		_main.call("_open_ui_panel", "landmark", 1)
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 56:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Touch Landmark(Owned)")
		_main.call("_open_ui_panel", "landmark", 14)
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 57:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Touch Landmark(Vacant)")
		panels_u3.set("_rivalry_tab", 3)
		_main.call("_open_ui_panel", "rivalry")
		panels_u3.call("_sync_overlay_geometry")
		return false

	if _step == 58:
		var panels_u3: Control = _main.get("_panels") as Control
		_assert_currency_buttons_fit(panels_u3, "U3 1280x720 Touch RivalryEco")
		panels_u3.call("close_panel", true)
		var st_u3r: GameState = _main.get("state") as GameState
		st_u3r.year = int(_u3_saved_state["year"])
		st_u3r.month = int(_u3_saved_state["month"])
		st_u3r.turn_index = int(_u3_saved_state["turn_index"])
		st_u3r.cash = int(_u3_saved_state["cash"])
		st_u3r.debt = int(_u3_saved_state["debt"])
		st_u3r.reputation = int(_u3_saved_state["reputation"])
		st_u3r.ipo_completed = bool(_u3_saved_state["ipo"])
		st_u3r.ipo_valuation = int(_u3_saved_state["ipo_val"])
		st_u3r.stocks = _u3_saved_state["stocks"] as Array
		st_u3r.own_products = _u3_saved_state["own_products"] as Array
		st_u3r.ecosystem_level = int(_u3_saved_state["eco_lv"])
		st_u3r.overseas_markets = _u3_saved_state["overseas"] as Array
		ThemeFactory.set_touch_mode(bool(_u3_saved_state["touch"]))
		root.size = _u3_saved_win_sz
		root.content_scale_size = _u3_saved_cs_sz
		root.content_scale_aspect = _u3_saved_cs_asp
		_main.call("_apply_mobile_safe_area")
		_completed_steps += 1

		_assert(_completed_steps == 23, "P0-1 Step Sentinel: all 23 E2E steps completed without silent skip (%d/23)" % _completed_steps)
		print("DEEP_UI_E2E_SENTINEL: steps=%d/23" % _completed_steps)
		print("DEEP_UI_E2E_RESULTS: passed=%d failed=%d" % [_passed, _failed])
		print("[SUITE_COMPLETE]")
		quit(0 if _failed == 0 else 1)
		return true
	return false


func _collect_visible_currency_buttons(node: Node, out: Array[Button]) -> void:
	if node == null or node.is_queued_for_deletion():
		return
	if node is Control and not (node as Control).is_visible_in_tree():
		return
	if node is Button:
		var b: Button = node as Button
		if b.text.find("¥") != -1:
			out.append(b)
	for ch in node.get_children():
		_collect_visible_currency_buttons(ch, out)


func _assert_currency_buttons_fit(panels_node: Control, tag: String) -> void:
	var btns: Array[Button] = []
	_collect_visible_currency_buttons(panels_node, btns)
	_assert(not btns.is_empty(), "%s: found >=1 visible currency button containing '¥'" % tag)
	var vp: Vector2 = root.get_visible_rect().size
	var mc: Control = panels_node.get("_modal_card") as Control
	var dc: Control = panels_node.get("_drawer_card") as Control
	if mc != null and mc.is_visible_in_tree():
		_assert(mc.size.x <= vp.x + 1.0 and mc.get_combined_minimum_size().x <= vp.x + 1.0, "%s: modal fits viewport width (size=%.0f min=%.0f vp=%.0f)" % [tag, mc.size.x, mc.get_combined_minimum_size().x, vp.x])
	if dc != null and dc.is_visible_in_tree():
		_assert(dc.size.x <= vp.x + 1.0 and dc.get_combined_minimum_size().x <= vp.x + 1.0, "%s: drawer fits viewport width (size=%.0f min=%.0f vp=%.0f)" % [tag, dc.size.x, dc.get_combined_minimum_size().x, vp.x])
	for btn in btns:
		var fnt: Font = btn.get_theme_font("font")
		var fsz: int = btn.get_theme_font_size("font_size")
		var txt_w: float = fnt.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x if fnt != null else 0.0
		_assert(not btn.clip_text, "%s: currency button '%s' has clip_text=false" % [tag, btn.text])
		_assert(txt_w <= btn.size.x + 2.0, "%s: currency button '%s' text width %.1f <= btn.size.x %.1f" % [tag, btn.text, txt_w, btn.size.x])


func _find_first_grid(root_node: Node) -> GridContainer:
	if root_node == null:
		return null
	if root_node is GridContainer and (root_node as GridContainer).visible:
		return root_node as GridContainer
	for ch in root_node.get_children():
		var found: GridContainer = _find_first_grid(ch)
		if found != null:
			return found
	return null


func _find_cashflow_chart(root_node: Node) -> Node:
	if root_node == null:
		return null
	if root_node is UiWidgets.CashflowChart:
		return root_node
	for ch in root_node.get_children():
		var found: Node = _find_cashflow_chart(ch)
		if found != null:
			return found
	return null


func _count_labels_with_substr(root_node: Node, substr: String) -> int:
	var c: int = 0
	if root_node is Label and (root_node as Label).text.find(substr) != -1:
		c += 1
	for ch in root_node.get_children():
		c += _count_labels_with_substr(ch, substr)
	return c


func _collect_buttons(root_node: Node, substr: String, out: Array) -> void:
	if root_node is Button:
		var b: Button = root_node
		if b.visible and not b.disabled and b.text.find(substr) != -1:
			out.append(b)
	for ch in root_node.get_children():
		_collect_buttons(ch, substr, out)


func _collect_buttons_any(root_node: Node, substrs: Array, out: Array) -> void:
	# 保持树序收集匹配任一子串的可用按钮（存档槽按钮在空槽/占用槽文案不同）
	if root_node is Button:
		var b: Button = root_node
		if b.visible and not b.disabled:
			for s in substrs:
				if b.text.find(String(s)) != -1:
					out.append(b)
					break
	for ch in root_node.get_children():
		_collect_buttons_any(ch, substrs, out)


func _press_with_confirm(b: Button) -> void:
	# 两步防误触按钮（UiWidgets.make_confirm_action_button）需点击两次才真正执行
	if b == null:
		return
	b.pressed.emit()
	if b.has_meta("_confirm_armed"):
		b.pressed.emit()


func _collect_master_rows(root_node: Node) -> Array:
	var out: Array = []
	if root_node == null:
		return out
	if root_node.has_meta("master_list_row"):
		out.append(root_node)
	for ch in root_node.get_children():
		out.append_array(_collect_master_rows(ch))
	return out


func _find_batch_menu(root_node: Node, menu_name: String) -> MenuButton:
	if root_node == null:
		return null
	var mb: Node = root_node.find_child(menu_name, true, false)
	if mb is MenuButton:
		return mb as MenuButton
	for ch in root_node.find_children("*", "MenuButton", true, false):
		if ch is MenuButton and (ch as MenuButton).visible:
			return ch as MenuButton
	return null


func _batch_menu_has(root_node: Node, menu_name: String, item_id: String) -> bool:
	var mb: MenuButton = _find_batch_menu(root_node, menu_name)
	if mb == null:
		return false
	var pop: PopupMenu = mb.get_popup()
	for i in range(pop.item_count):
		if pop.is_item_separator(i):
			continue
		var meta: Variant = pop.get_item_metadata(i)
		if meta is String and String(meta) == item_id:
			return true
	return false


func _trigger_batch_menu(root_node: Node, menu_name: String, item_id: String) -> bool:
	var mb: MenuButton = _find_batch_menu(root_node, menu_name)
	if mb == null:
		return false
	var pop: PopupMenu = mb.get_popup()
	for i in range(pop.item_count):
		if pop.is_item_separator(i):
			continue
		var meta: Variant = pop.get_item_metadata(i)
		if meta is String and String(meta) == item_id and not pop.is_item_disabled(i):
			pop.id_pressed.emit(pop.get_item_id(i))
			return true
	return false
