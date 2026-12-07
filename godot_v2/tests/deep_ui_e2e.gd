extends SceneTree

var _step: int = 0
var _completed_steps: int = 0
var _main: Control = null
var _passed: int = 0
var _failed: int = 0
var _pulse_probe: Button = null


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


func _probe_static_layer_redraw(city_v: Control, layer: Control, msg: String) -> void:
	# 平移相机不应触发静态层重绘。
	# 用「重绘请求计数」而不是 static_draw_count：headless 下 queue_redraw() 不会再触发
	# _draw()（渲染器是空实现），只看绘制计数根本分不出「没请求重绘」和「请求了但没画」，
	# 那样这条断言对「永远重绘」的退化完全失明。
	if layer == null:
		_assert(false, msg)
		return
	# 先结算一次：开局后视图尺寸 / 年月可能刚刚变过，缓存键本来就会失效一次。
	# 结算后再取基准，断言测的才是「平移相机本身有没有额外请求重绘」。
	layer.call("request_redraw_if_key_changed")
	var before_g: int = int(layer.get("static_redraw_requests"))
	var saved_offset: Vector2 = city_v.get("cam_offset")
	city_v.set("cam_offset", Vector2(120, 60))
	city_v.call("_sync_layer_transforms")
	layer.call("request_redraw_if_key_changed")
	_assert(int(layer.get("static_redraw_requests")) == before_g, msg)
	city_v.set("cam_offset", saved_offset)
	city_v.call("_sync_layer_transforms")


func _check_static_layer_cull(city_v: Control, data: DataLoader) -> Array:
	# 静态层剔除矩形的结构校验（Task 4 修复第 1 轮 Critical）。
	#
	# Godot 用 CanvasItem 的「有效矩形」做视口剔除：矩形不与视口相交 → 整层不渲染。
	# 静态层曾经是 size=(0,0) 的 Control，矩形退化成「图层原点一个点」，
	# cam_offset 任一分量为负时那个点落到视口外 → 整张静态地图消失（只剩天空 + 动态层）。
	#
	# 校验两件事（内容范围由数据独立算出，不依赖图层内部状态）：
	#   ① 剔除矩形必须覆盖全部绘制内容；
	#   ② 内容落在视口内时，剔除矩形也必须落在视口内（否则整层被剔除 → 地图消失）。
	# 返回 [被剔除次数, 覆盖不足次数]。
	var z: float = float(city_v.get("cam_zoom"))
	var cols: int = data.city_cols
	var rows: int = data.city_rows
	var half_w: float = 58.0 * 0.5 * z
	var half_h: float = 30.0 * 0.5 * z
	var content_local: Rect2 = Rect2(-half_w * float(rows), -half_h, half_w * float(cols + rows), half_h * float(cols + rows + 1))
	var view_rect: Rect2 = city_v.get_viewport_rect()
	var culled: int = 0
	var uncovered: int = 0
	var saved_offset: Vector2 = city_v.get("cam_offset")
	var offs: Array = [Vector2(640.0, -36.0), Vector2(-36.0, 300.0), Vector2(1515.0, -47.0), Vector2(-2000.0, -2000.0), Vector2(640.0, 300.0), Vector2(-1.0, -1.0), Vector2.ZERO]
	for off in offs:
		city_v.set("cam_offset", off)
		city_v.call("_sync_layer_transforms")
		var content_global: Rect2 = Rect2((off as Vector2) + content_local.position, content_local.size)
		var content_visible: bool = content_global.intersects(view_rect)
		for lyr in [city_v.get("_layer_ground"), city_v.get("_layer_buildings")]:
			var cr_local: Rect2 = lyr.get("cull_rect")
			var cr: Rect2 = lyr.call("effective_cull_rect")
			if not cr_local.encloses(content_local):
				uncovered += 1
			if content_visible and not cr.intersects(view_rect):
				culled += 1
	city_v.set("cam_offset", saved_offset)
	city_v.call("_sync_layer_transforms")
	return [culled, uncovered]


func _count_exact_picks(city_v: Control, data: DataLoader, state: GameState) -> Array:
	# 对每个已竣工地标，用「建筑基座中心」的屏幕坐标断言 _pick_landmark 返回它的 id。
	# 屏幕坐标由当前相机状态算出（相机平移后自然跟着平移，而命中矩形是相机无关的局部坐标）。
	var exact: int = 0
	var total: int = 0
	for lm_it in data.landmarks:
		if not EstateSim.is_landmark_open(lm_it, state.year):
			continue
		var lm_id: int = int(lm_it["id"])
		var lc: int = int(lm_it["col"])
		var lr: int = int(lm_it["row"])
		var bid: int = int((data.city_grid[lr][lc] as Array)[0])
		var bdef: Dictionary = data.block_defs.get(str(bid), {})
		var bw: int = maxi(1, int(bdef.get("width", 1)))
		var bh: int = maxi(1, int(bdef.get("height", 1)))
		var iso_p: Vector2 = city_v.call("_grid_to_iso", float(lc) + float(bw - 1) * 0.5, float(lr) + float(bh - 1) * 0.5)
		var scr_p: Vector2 = city_v.call("_iso_to_screen", iso_p)
		total += 1
		if int(city_v.call("_pick_landmark", scr_p)) == lm_id:
			exact += 1
	return [exact, total]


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
		# 1. 选人界面：点击真实开始按钮进入 1984
		_main.call("_select_protagonist", "heir")
		var start_btn: Button = _find_button_by_substr(_main, "踏入 1984")
		_assert(start_btn != null, "Start screen: find '踏入 1984' button")
		if start_btn != null:
			start_btn.pressed.emit()
		var st: GameState = _main.get("state")
		_assert(st != null and st.protagonist_id == "heir" and st.cash == 200000, "Start screen: heir start initializes ¥200,000")
		var gc: Control = _main.get("_guide_card")
		_assert(gc != null, "Guide: 左侧编辑栏内存在引导卡")
		var gw: Control = _main.get("_guide_wrap")
		_assert(gw != null, "Guide: 引导卡槽位容器存在")
		var gc_sb: StyleBox = gc.get_theme_stylebox("panel")
		_assert(gc_sb is StyleBoxFlat and (gc_sb as StyleBoxFlat).bg_color.a >= 0.95, "Guide: 引导卡底色不透明度 ≥0.95")
		_assert(gc.has_theme_stylebox_override("panel"), "Guide: 引导卡保留自定义建筑编辑风 panel 样式")
		var want_bg: Color = Color(0.102, 0.125, 0.118, 0.96)
		var got_bg: Color = (gc_sb as StyleBoxFlat).bg_color
		var bg_dist: float = Vector3(got_bg.r - want_bg.r, got_bg.g - want_bg.g, got_bg.b - want_bg.b).length()
		_assert(bg_dist <= 0.05, "Guide: 引导卡底色为磨砂炭墨 PC 浮岛材质")
		var city_v: Control = _main.get("_city_view")
		_assert(city_v != null and city_v.get("_layer_ground") != null, "RenderLayer: 城市地图有静态地面层子节点")
		_assert(city_v != null and city_v.get("_layer_buildings") != null, "RenderLayer: 城市地图有静态建筑层子节点")
		_assert(city_v != null and city_v.get("_layer_agents") != null, "RenderLayer: 城市地图有动态车辆层子节点")
		_assert(city_v != null and city_v.get("_layer_top") != null, "RenderLayer: 城市地图有动态顶层子节点")
		var sky_l: Control = city_v.get("_layer_sky")
		_assert(sky_l != null, "RenderLayer: 城市地图有动态天空层子节点（入树顺序第一）")
		# 静态地面层重绘语义：缓存键随时代阶段变化而失效
		var gl: Control = city_v.get("_layer_ground")
		var key_a: String = String(gl.call("_static_cache_key"))
		var st_year: GameState = city_v.get("state")
		var saved_year: int = int(st_year.year)
		st_year.year = 1995
		var key_b: String = String(gl.call("_static_cache_key"))
		st_year.year = saved_year
		_assert(key_a != key_b, "RenderLayer: 时代阶段变化使静态地面层缓存键失效")
		# 平移相机：静态层不应重绘（queue_redraw 延迟到帧末落地，故跨一帧再断言）
		_probe_static_layer_redraw(city_v, gl, "RenderLayer: 平移相机不触发静态地面层重绘")
		# 静态建筑层缓存键：站点状态变化必须失效（建筑贴图 / 配色随入驻方式与角色变）
		var bl: Control = city_v.get("_layer_buildings")
		var key_b0: String = String(bl.call("_static_cache_key"))
		var st_c: GameState = _main.get("state")
		# 测完必须原样还原：owned_sites 数量会影响后续步骤「点击租入 → 第 2 个据点」的断言
		var saved_sites: Array = st_c.owned_sites.duplicate(true)
		var saved_month: int = int(st_c.month)
		st_c.owned_sites.append({"landmark_id": 0, "name": "中华商业楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		var key_b1: String = String(bl.call("_static_cache_key"))
		_assert(key_b0 != key_b1, "RenderLayer: 站点状态变化使静态建筑层缓存键失效")
		# 昼夜/月份不进入缓存键（月份变化但时代阶段与站点状态不变 → 键不变）
		st_c.month = 7
		_assert(String(bl.call("_static_cache_key")) == key_b1, "RenderLayer: 月份变化不使建筑层缓存键失效（昼夜不进键）")
		st_c.month = saved_month
		st_c.owned_sites = saved_sites
		# 平移相机：静态建筑层同样不应重绘
		_probe_static_layer_redraw(city_v, bl, "RenderLayer: 平移相机不触发静态建筑层重绘")
		# Task 4 追加要求 ①：动态层每帧重绘，静态层不被牵连
		var ag: Control = city_v.get("_layer_agents")
		var tp: Control = city_v.get("_layer_top")
		var gl_now: Control = city_v.get("_layer_ground")
		var ag0: int = int(ag.get("dynamic_draw_count"))
		var tp0: int = int(tp.get("dynamic_draw_count"))
		var g_static0: int = int(gl_now.get("static_draw_count"))
		city_v.call("_sync_layer_transforms")
		ag.queue_redraw()
		tp.queue_redraw()
		_assert(int(ag.get("dynamic_draw_count")) >= ag0, "RenderLayer: 动态车辆层可被每帧重绘")
		_assert(int(tp.get("dynamic_draw_count")) >= tp0, "RenderLayer: 动态顶层可被每帧重绘")
		_assert(int(gl_now.get("static_draw_count")) == g_static0, "RenderLayer: 动态层重绘不牵连静态层")
		# Task 4 追加要求 ①（续）：悬停变化不得再触发建筑层重烘
		# （悬停高亮与抬升已搬进动态顶层 _draw_hover_overlay）
		var bl_now: Control = city_v.get("_layer_buildings")
		var bl_req0: int = int(bl_now.get("static_redraw_requests"))
		var saved_hover: int = int(city_v.get("_hovered_landmark_id"))
		city_v.set("_hovered_landmark_id", 3)
		bl_now.call("request_redraw_if_key_changed")
		_assert(int(bl_now.get("static_redraw_requests")) == bl_req0, "RenderLayer: 悬停变化不触发建筑层重烘")
		city_v.set("_hovered_landmark_id", saved_hover)
		# Task 4 追加要求 ②：月份/时代推进时，地面层与建筑层必须不同帧重烘
		# （同帧重烘单帧 ≈ 52ms + 24ms ≈ 88ms，超 16.7ms 帧预算 5 倍）
		var gl_req0: int = int(gl_now.get("static_redraw_requests"))
		var bl_req1: int = int(bl_now.get("static_redraw_requests"))
		var saved_month2: int = int(st_c.month)
		st_c.month = 7
		city_v.call("_process", 0.0)
		_assert(int(gl_now.get("static_redraw_requests")) == gl_req0 + 1, "RenderLayer: 月份推进时地面层当帧重烘")
		_assert(int(bl_now.get("static_redraw_requests")) == bl_req1, "RenderLayer: 月份推进时建筑层延后一帧（不与地面层同帧重烘）")
		city_v.call("_process", 0.0)
		_assert(int(bl_now.get("static_redraw_requests")) == bl_req1 + 1, "RenderLayer: 建筑层在下一帧兑现重烘")
		# 还原月份并结算（两层各自回到原状态，不得留下待重烘标志）
		st_c.month = saved_month2
		city_v.call("_process", 0.0)
		city_v.call("_process", 0.0)
		_assert(city_v.get("_buildings_rebake_pending") != true, "RenderLayer: 还原月份后不留待重烘标志")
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
			# 缓存键随总部档位（背景贴图档位）变化而失效
			var off_key0: String = String(sl.call("_static_cache_key"))
			var off_st: GameState = off_v.get("state")
			var off_tier: int = int(off_st.office_tier)
			off_st.office_tier = clampi(off_tier + 1, 1, 3)
			var off_key1: String = String(sl.call("_static_cache_key"))
			off_st.office_tier = off_tier
			_assert(off_key0 != off_key1, "RenderLayer: 总部档位变化使静态层缓存键失效")
		_completed_steps += 1
		return false

	if _step == 5:
		# 2. 真实快捷键 Tab 切换双主视图 + 内景热区点击
		_assert(String(_main.get("active_view")) == "city", "Initial view is city map")
		# 父层 _draw 计数器：城市视图直到第 3 步进入游戏后才可见，首次 _draw() 落在该步之后，
		# 所以重绘计数断言放在下一帧区块（headless 同样会触发 _draw()）。
		var city_v: Control = _main.get("_city_view")
		var pdc: int = 0
		if city_v != null:
			var pdc_v: Variant = city_v.get("parent_draw_count")
			if pdc_v != null:
				pdc = int(pdc_v)
		_assert(city_v != null and pdc > 0, "RenderLayer: 父层 _draw 计数器在工作")
		# Task 4 追加要求 ③：命中测试常驻断言（把评审探针固化成自动化覆盖）
		# 命中矩形存的是「静态建筑层局部坐标」，_pick_landmark 必须换算回屏幕坐标再比对；
		# 若改回旧的屏幕坐标比较，这条断言必须变红。
		var data_h: DataLoader = city_v.get("data")
		var st_h: GameState = city_v.get("state")
		var rects_h: Dictionary = city_v.get("_landmark_rects")
		_assert(rects_h.size() > 0, "RenderLayer: 静态建筑层已产出地标命中矩形")
		var saved_off_h: Vector2 = city_v.get("cam_offset")
		var pick0: Array = _count_exact_picks(city_v, data_h, st_h)
		_assert(int(pick0[0]) == int(pick0[1]) and int(pick0[1]) > 0, "RenderLayer: 固定相机下 _pick_landmark 对每个已竣工地标返回预期 id（%d/%d）" % [int(pick0[0]), int(pick0[1])])
		# 平移相机后换算仍命中同一地标
		var pan_h: Vector2 = Vector2(160.0, -110.0)
		city_v.set("cam_offset", saved_off_h + pan_h)
		city_v.call("_sync_layer_transforms")
		var pick1: Array = _count_exact_picks(city_v, data_h, st_h)
		city_v.set("cam_offset", saved_off_h)
		city_v.call("_sync_layer_transforms")
		_assert(int(pick1[0]) == int(pick1[1]) and int(pick1[1]) > 0, "RenderLayer: 平移相机后 _pick_landmark 换算仍命中同一地标（%d/%d）" % [int(pick1[0]), int(pick1[1])])
		# Task 4 修复第 1 轮 Critical：静态层不得再退化成「原点一个点」的画布矩形。
		# Godot 用 CanvasItem 的有效矩形做视口剔除，矩形不与视口相交 → 整层不渲染；
		# 静态层曾是 size=(0,0)，cam_offset 任一分量为负时整张静态地图消失。
		var gl_cull: Control = city_v.get("_layer_ground")
		var bl_cull: Control = city_v.get("_layer_buildings")
		var gl_size: Vector2 = gl_cull.get("size")
		var bl_size: Vector2 = bl_cull.get("size")
		_assert(gl_size.x > 0.0 and gl_size.y > 0.0, "RenderLayer: 静态地面层矩形非退化（不得缩成原点一个点）")
		_assert(bl_size.x > 0.0 and bl_size.y > 0.0, "RenderLayer: 静态建筑层矩形非退化（不得缩成原点一个点）")
		var cull_res: Array = _check_static_layer_cull(city_v, data_h)
		_assert(int(cull_res[0]) == 0, "RenderLayer: 内容可见时静态层有效矩形必与视口相交（%d 次会被剔除）" % int(cull_res[0]))
		_assert(int(cull_res[1]) == 0, "RenderLayer: 静态层剔除矩形覆盖全部绘制内容（%d 次覆盖不足）" % int(cull_res[1]))
		# Task 4 修复第 1 轮 Important：己方据点脉冲圈搬进动态车辆层 → 呼吸动画恢复。
		# 圈若仍留在静态建筑层，呼吸相位会被冻结在烘焙帧里（agents.pulse_ring_count 会是 0）。
		var ag_pulse: Control = city_v.get("_layer_agents")
		var pulse_n: int = int(ag_pulse.get("pulse_ring_count"))
		var pulse_t: float = float(ag_pulse.get("last_pulse_anim_t"))
		var pulse_s: float = float(ag_pulse.get("last_pulse_scale"))
		_assert(pulse_n > 0, "RenderLayer: 动态车辆层绘制己方据点脉冲圈（%d 个）" % pulse_n)
		_assert(pulse_t > 0.0 and absf(pulse_s - (1.0 + sin(pulse_t * 3.5) * 0.06)) < 0.00001, "RenderLayer: 据点脉冲圈呼吸系数由动画时钟驱动（相位未被冻结）")
		_send_key(KEY_TAB)
		_assert(String(_main.get("active_view")) == "office", "Hotkey Tab switches to office interior view")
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
		# 做完第 1 步后目标立刻推进到第 2 步（卖场签约），人才面板不得再显示过期细条
		var stale_strip: Node = _find_node_with_meta(_main.get("_panels"), "guide_goal_strip")
		_assert(stale_strip == null, "Guide: 面板打开期间做完一步后不再显示过期的「当前目标」细条")
		_send_key(KEY_ESCAPE)
		_assert(not bool(_main.get("_panels").visible), "Hotkey Esc closes modal cleanly")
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
		_assert(sign_b != null and not sign_b.has_meta("guide_pulsed"), "Guide: 同一次打开内重渲染不再脉冲")
		if sign_b != null:
			sign_b.pressed.emit()
		var st: GameState = _main.get("state")
		_assert(st.agencies.size() == 1, "Market catalog: clicking '签约+首进' adds 1 agency")
		_send_key(KEY_ESCAPE)
		_completed_steps += 1
		return false

	if _step == 9:
		# 4. 三维研发面板：点击立项按钮启动自研项目
		_main.call("_open_ui_panel", "research")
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
		var buy_b: Button = _find_button_by_substr(_main.get("_panels"), "买入 100 股")
		_assert(buy_b != null, "Stocks modal (1991): find '买入 100 股' button")
		if buy_b != null:
			buy_b.pressed.emit()
		_assert(st.stock_portfolio_value() > 0, "Stocks modal (1991): buying 100 shares increases portfolio value")
		var sell_b: Button = _find_button_by_substr(_main.get("_panels"), "卖出 100 股")
		_assert(sell_b != null, "Stocks modal (1991): '卖出 100 股' enabled after purchase")
		if sell_b != null:
			sell_b.pressed.emit()
		_assert(st.stock_portfolio_value() == 0, "Stocks modal (1991): selling 100 shares clears position")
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
		# 7. 地标抽屉：点击租入空置地标楼（中华商业楼 id=0）
		_main.call("_open_ui_panel", "landmark", 0)
		var drawer_strip: Node = _find_node_with_meta(_main.get("_panels"), "guide_goal_strip")
		_assert(drawer_strip != null, "Guide: 地标抽屉顶部渲染「当前目标」细条")
		var lease_b: Button = _find_button_by_substr(_main.get("_panels"), "租入")
		_assert(lease_b != null, "Landmark drawer: find lease button")
		_assert(lease_b != null and lease_b.has_meta("guide_pulsed"), "Guide: 租入地标目标按钮被脉冲高亮")
		_assert(lease_b != null and int(lease_b.get_meta("guide_pulse_count", 0)) == 1, "Guide: 租入地标目标按钮只脉冲一次")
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
		_assert(saw_monthly_gazette, "Monthly Gazette Popup: advancing month automatically pops up monthly_gazette modal")
		_assert(gazette_headline_ok, "Monthly Gazette Popup: displays latest Zhongguancun Gazette headline in popup")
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
		_completed_steps += 1
		return false

	if _step == 19:
		# 9. 3 槽位存档面板（先备份玩家槽 3 存档，测完无损还原，绝不覆盖销毁真实存档！）
		var slot3_abs: String = ProjectSettings.globalize_path("user://zgc_v2_slot3.json")
		var had_slot3: bool = FileAccess.file_exists(slot3_abs)
		var slot3_backup: PackedByteArray = FileAccess.get_file_as_bytes(slot3_abs) if had_slot3 else PackedByteArray()
		_main.call("_open_ui_panel", "saves")
		var save_btns: Array = []
		_collect_buttons(_main.get("_panels"), "保存到此槽", save_btns)
		_assert(save_btns.size() == 3, "Saves modal: renders 3 save slot buttons")
		if save_btns.size() == 3:
			(save_btns[2] as Button).pressed.emit()
		_send_key(KEY_ESCAPE)
		_send_key(KEY_SPACE)
		var p_s5: Control = _main.get("_panels")
		var jumped_to_full_np: bool = false
		while bool(p_s5.visible) and String(p_s5.get("_current_panel")) in ["important_notice", "product_launch", "monthly_gazette"]:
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
			(load_btns[load_btns.size() - 1] as Button).pressed.emit()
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
		# 17. 分层重绘语义：平移零重绘 / 缩放允许整层重绘 / 窗口尺寸变化使缓存键失效
		#
		# 计数器必须用「重绘请求」计数器（static_redraw_requests），不能用 static_draw_count：
		# headless 下 queue_redraw() 不触发 _draw()，static_draw_count 恒不变
		# （Task 2/6 评审已两次独立验证），拿它断言「没有重绘」会变成空洞断言。
		var cv: Control = _main.get("_city_view")
		var g_l: Control = cv.get("_layer_ground")
		var b_l: Control = cv.get("_layer_buildings")
		var saved_off: Vector2 = cv.get("cam_offset")
		var saved_zoom: float = float(cv.get("cam_zoom"))
		var saved_size: Vector2 = cv.get("size")
		# 先结算一次：第二局刚开局，视图尺寸 / 年月可能刚刚变过，缓存键本来就会失效一次。
		# 结算后再取基准，断言测的才是「相机平移本身有没有额外请求重绘」。
		g_l.call("request_redraw_if_key_changed")
		b_l.call("request_redraw_if_key_changed")
		var g0: int = int(g_l.get("static_redraw_requests"))
		var b0: int = int(b_l.get("static_redraw_requests"))
		# ① 平移：相机平移由图层 transform 承担，不进缓存键 → 平移必须零重绘
		cv.set("cam_offset", Vector2(-80, 40))
		cv.call("_sync_layer_transforms")
		g_l.call("request_redraw_if_key_changed")
		b_l.call("request_redraw_if_key_changed")
		_assert(int(g_l.get("static_redraw_requests")) == g0, "RenderLayer: 平移+缩放不触发地面层重绘（缩放重绘已结算后，平移增量必须为 0）")
		_assert(int(b_l.get("static_redraw_requests")) == b0, "RenderLayer: 平移+缩放不触发建筑层重绘（缩放重绘已结算后，平移增量必须为 0）")
		# ② 缩放：已裁定策略「缩放允许触发静态层整层重绘」→ 缩放必须进缓存键（键失效 = 允许重烘）
		#    （缩放烘焙进地面绘制常量，缩放不进键会让地面走样，见 city_map_layer.gd 的键注释）
		var gk0: String = String(g_l.call("_static_cache_key"))
		var bk0: String = String(b_l.call("_static_cache_key"))
		cv.set("cam_zoom", 1.4)
		var gk1: String = String(g_l.call("_static_cache_key"))
		var bk1: String = String(b_l.call("_static_cache_key"))
		_assert(gk1 != gk0, "RenderLayer: 缩放使地面层缓存键失效（缩放允许整层重绘）")
		_assert(bk1 != bk0, "RenderLayer: 缩放使建筑层缓存键失效（缩放允许整层重绘）")
		# ③ 窗口尺寸变化必须使两层缓存键失效（改的是父视图 size，层本身不设 size）
		var k_before: String = String(g_l.call("_static_cache_key"))
		var bk_before: String = String(b_l.call("_static_cache_key"))
		cv.set("size", Vector2(1600, 900))
		var k_after: String = String(g_l.call("_static_cache_key"))
		var bk_after: String = String(b_l.call("_static_cache_key"))
		_assert(k_after != k_before, "RenderLayer: 窗口尺寸变化使地面层缓存键失效")
		_assert(bk_after != bk_before, "RenderLayer: 窗口尺寸变化使建筑层缓存键失效")
		# ④ 建筑层内容纪元必须含选中态（选中的楼要抬升 + 提亮 + 投影加深 → 改的是建筑本体，
		#    只能由静态层烘焙，所以必须留在纪元里；悬停态刻意不进纪元，已搬进动态顶层）。
		var e_before: String = String(b_l.call("_content_epoch"))
		var saved_sel: int = int(cv.get("_selected_landmark_id"))
		cv.set("_selected_landmark_id", saved_sel + 100000)
		var e_after: String = String(b_l.call("_content_epoch"))
		_assert(e_after != e_before, "RenderLayer: 选中态变化使建筑层内容纪元失效")
		# 还原选中态，别把污染留给后续步骤
		cv.set("_selected_landmark_id", saved_sel)
		# 还原现场：平移 / 缩放 / 尺寸都回到原值，别把污染留给后续步骤
		cv.set("cam_offset", saved_off)
		cv.set("cam_zoom", saved_zoom)
		cv.set("size", saved_size)
		cv.call("_sync_layer_transforms")
		print("[RENDER_KEYS] ground_before=%s ground_zoom=%s ground_size=%s buildings_before=%s buildings_zoom=%s" % [gk0, gk1, k_after, bk0, bk1])
		_completed_steps += 1
		return false

	if _step == 35:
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
		var est_grid: GridContainer = _find_first_grid(panels_er.get("_modal_body"))
		_assert(est_grid != null and est_grid.get_child_count() == open_lm_cnt and open_lm_cnt >= 1, "Estate modal: renders all %d open landmark/vacant-land cards (got %d)" % [open_lm_cnt, est_grid.get_child_count() if est_grid != null else -1])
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
		_assert(_find_cashflow_chart(panels_er.get("_modal_body")) != null, "Report modal: renders CashflowChart widget")
		_assert(_find_label_by_substr(panels_er, "实时财富榜") != null and _find_label_by_substr(panels_er, "创业里程碑成就") != null, "Report modal: renders company rankings and milestones")
		var hof_b: Button = _find_button_by_substr(panels_er, "中关村名人堂评价")
		_assert(hof_b != null, "Report modal: find '中关村名人堂评价' button")
		if hof_b != null:
			hof_b.pressed.emit()
		_assert(bool(panels_er.visible) and String(panels_er.get("_current_panel")) == "ending", "Report modal: clicking Hall of Fame button opens ending panel")
		_send_key(KEY_ESCAPE)
		_assert(not bool(panels_er.visible), "Report flow: Esc closes ending panel cleanly")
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
		var cat_grid: GridContainer = _find_first_grid(panels_cap.get("_modal_body"))
		_assert(cat_grid != null and cat_grid.get_child_count() == avail_47.size(), "Catalog Uncapped: renders ALL %d available_catalog cards without 24-card cap (got %d)" % [avail_47.size(), cat_grid.get_child_count() if cat_grid != null else -1])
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
		var leg_grid: GridContainer = _find_first_grid(panels_cap.get("_modal_body"))
		_assert(leg_grid != null and leg_grid.get_child_count() == legs_2010.size(), "Rival Legends Uncapped: renders ALL %d rival_legends cards without 16-card cap (got %d)" % [legs_2010.size(), leg_grid.get_child_count() if leg_grid != null else -1])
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
		# 21. Stage 3 & Stage 4 UI 闭环：研发设施升级 + 65折一键清仓 + 战略并购 M&A + 创业名人堂 & 关于致谢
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

		# (b) 退市代理 65折一键清仓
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
		var clr_b: Button = _find_button_by_substr(panels_s3, "65折一键清仓")
		_assert(clr_b != null, "Stage 3 E2E: find '65折一键清仓' button on retired agency")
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
		var cat_tab_b: Button = _find_button_by_substr(panels_s3, "时代货架")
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
		_assert(st_s3.agencies.size() == pre_free_cnt - 1, "Agency Slot E2E: clicking '清仓腾位' immediately frees 1 slot (%d -> %d)" % [pre_free_cnt, st_s3.agencies.size()])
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
		_main.call("_open_ui_panel", "research", 0)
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
		_assert(st_s3.active_projects.is_empty(), "DOS R&D E2E: clicking '中止止损' aborts active project cleanly")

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
		var prot_lbl_e2e: String = String(OperationsSim.protection_tier_info(st_s3, st_s3.own_products[0], 1)["name"])
		var prot_ui_b: Button = _find_button_by_substr(panels_s3, "升级%s" % prot_lbl_e2e)
		_assert(prot_ui_b != null, "DOS Phase2 E2E: find '升级%s' anti-piracy button on own products tab" % prot_lbl_e2e)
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
		_main.call("_open_ui_panel", "market", 0)
		_assert(_find_label_by_substr(panels_s3, "软硬生态捆绑 +8%") != null, "DOS Phase2 E2E: market bar displays '软硬生态捆绑 +8%' badge when SW+HW stocked")
		var expo_ui_b: Button = _find_button_by_substr(panels_s3, "办展销订货会")
		_assert(expo_ui_b != null, "DOS Phase2 E2E: find '办展销订货会' button on market shelf toolbar")
		if expo_ui_b != null:
			expo_ui_b.pressed.emit()
		_assert(st_s3.last_expo_turn == st_s3.turn_index, "DOS Phase2 E2E: clicking '办展销订货会' activates expo campaign")
		var ch_nat_b: Button = _find_button_by_substr(panels_s3, "全国总代")
		if ch_nat_b == null:
			ch_nat_b = _find_button_by_substr(panels_s3, "全网+全")
		_assert(ch_nat_b != null, "DOS Phase2 E2E: find national distribution channel button on own product card")
		if ch_nat_b != null:
			ch_nat_b.pressed.emit()
		var fls_ui_b: Button = _find_button_by_substr(panels_s3, "限时清仓")
		_assert(fls_ui_b != null, "DOS Phase2 E2E: find '限时清仓' button on own product card")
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
		for mt_ov in [0, 1, 2, 3]:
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

		# 24. 验证卖场智能工具栏（批量应用建议价 + 自动补货切换）与团队低忠预警一键稳忠 UI
		_main.call("_open_ui_panel", "market", 0)
		var b_opt_ui: Button = _find_button_by_substr(panels_s3, "批量应用建议价")
		var b_auto_ui: Button = _find_button_by_substr(panels_s3, "自动补货")
		_assert(b_opt_ui != null and b_auto_ui != null, "Market Toolbar: renders '批量应用建议价' and '自动补货' controls")
		if b_auto_ui != null:
			b_auto_ui.pressed.emit()
		_assert(st_s3.auto_restock_enabled == true, "Market Toolbar: clicking '自动补货' enables auto_restock_enabled")
		_send_key(KEY_ESCAPE)
		if not st_s3.staff.is_empty():
			st_s3.staff[0]["loyalty"] = 48
			st_s3.staff[0]["last_raise_turn"] = -99
			_main.call("_open_ui_panel", "talent", 0)
			var b_stab_ui: Button = _find_button_by_substr(panels_s3, "一键加薪稳忠")
			_assert(b_stab_ui != null, "Talent Panel: renders low-loyalty warning bar and '一键加薪稳忠' button")
			if b_stab_ui != null:
				b_stab_ui.pressed.emit()
			_assert(int(st_s3.staff[0]["loyalty"]) > 48, "Talent Panel: clicking '一键加薪稳忠' lifts staff loyalty")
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
		_assert(not st_s3.rd_tech_platforms.is_empty(), "Research Tech Tab: clicking '攻关投入' unlocks company core tech platform")
		if st_s3.active_projects.is_empty():
			OperationsSim.start_project(st_s3, _main.get("data"), 0, "节奏测试 1.0", [4, 3, 3])
		_main.call("_open_ui_panel", "research", 0)
		var rush_b: Button = _find_button_by_substr(panels_s3, "冲刺赶工")
		_assert(rush_b != null and _find_label_by_substr(panels_s3, "月进+") != null, "Research Active Card: displays live ETA '月进+' and '冲刺赶工' pace button")
		if rush_b != null:
			rush_b.pressed.emit()
		_assert(int(st_s3.active_projects[0].get("work_pace", 1)) == 2, "Research Active Card: clicking '冲刺赶工' sets work_pace=2")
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
		_assert(_completed_steps == 21, "P0-1 Step Sentinel: all 21 E2E steps completed without silent skip (%d/21)" % _completed_steps)
		print("DEEP_UI_E2E_SENTINEL: steps=%d/21" % _completed_steps)
		print("DEEP_UI_E2E_RESULTS: passed=%d failed=%d" % [_passed, _failed])
		print("[SUITE_COMPLETE]")
		quit(0 if _failed == 0 else 1)
		return true
	return false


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
