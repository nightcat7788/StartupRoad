extends SceneTree

var failed := 0
var passed := 0


func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("FAIL ", message)


func _init() -> void:
	_run.call_deferred()


func _wait_frames() -> void:
	for i in 8:
		await process_frame


func _run() -> void:
	var data := DataLoader.load_all()
	var state := TurnEngine.create_new_game(data, "heir", "星海科技", 40087)
	state.year = 2026
	state.month = 12
	state.turn_index = 515
	state.cash = 100000000
	state.owned_sites = [{"landmark_id": 1, "role": "hq", "mode": "rent", "level": 3}]
	root.size = Vector2i(1600, 900)
	var city := CityMapView.new()
	root.add_child(city)
	city.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	city.bind(data, state)
	var mq := city._maquette as City3DMaquette
	_check(mq._idle_signs.is_empty(), "Leases grant no ownership mark")
	state.owned_sites[0].mode = "owned"
	state.owned_sites.append({"landmark_id": 5, "role": "store", "mode": "owned"})
	state.owned_sites.append({"landmark_id": 8, "role": "store", "mode": "owned"})
	state.owned_sites.append({"landmark_id": 14, "role": "store", "mode": "land_only"})
	city.refresh_3d_buildings()
	_check(mq._idle_signs.size() == 3 and not mq.has_campaign_signs(), "Only completed, owned buildings have permanent marks")
	for sign in mq._idle_signs:
		_check(sign.district == "海淀创业街", "District marker follows controlled buildings")
		_check(sign.flagship == (sign.id == 1), "Only an upgraded headquarters has a flagship tower")
	var tower: AABB = mq._landmark_boxes[1].aabb
	_check(tower.size.y > 125, "Flagship tower and beacon are included in the hit box")
	var block := mq._buildings_root.get_child(0)
	var brand := mq._brand_material
	for f in ["own", "vacant", "all"]:
		city.set_map_filter(f)
		_check(mq._buildings_root.get_child(0) == block, "Changing filters keeps the cached architecture")
	var slogan := "星海 智造未来"
	_check(MarketSim.set_company_ad_tier(state, 2, slogan).ok, "Paid campaign starts")
	city.refresh_3d_buildings()
	_check(mq.has_campaign_signs() and mq._idle_signs.size() > 3, "Paid and ownership signs coexist")
	_check(brand == mq._brand_material, "Advertising does not reallocate brand materials")
	ThemeFactory.set_touch_mode(true)
	city._labels_hint_left = 0
	for size_px in [Vector2i(1600, 900), Vector2i(1200, 540), Vector2i(1592, 1116)]:
		root.size = size_px
		city.set_camera_preset("core", false)
		await _wait_frames()
		var has_banner := false
		var has_sign := false
		for item in city._label_draw_items:
			var box: Rect2 = item.pill
			_check(Rect2(Vector2.ZERO, city.size).encloses(box), "Map signs stay on screen")
			var pick := city._pick_3d_landmark(box.get_center())
			if item.kind == "ad_banner":
				has_banner = has_banner or String(item.title).contains(slogan)
				_check(pick == -100, "Paid sign routes to advertising")
			elif item.branded:
				has_sign = true
				_check(pick == item.id, "Company mark selects the correct property")
		_check(has_sign and has_banner, "Brand and slogan remain visible at %s" % size_px)
	city.set_diorama_mode(true)
	await _wait_frames()
	_check(city._label_hit_rects.is_empty(), "Diorama has no invisible targets")
	city.set_diorama_mode(false)
	state.owned_sites[0].landmark_id = 0
	city.refresh_3d_buildings()
	_check(mq._idle_signs.any(func(a: Dictionary) -> bool: return a.get("spot") == "mall"), "Moving the flagship to the mall preserves the paid banner")
	_check(mq._ad_surfaces.any(func(a: Dictionary) -> bool: return a.owner == 0 and a.half.x > 9.0), "The mall billboard retains an independent physical touch target")
	state.owned_sites[0].landmark_id = 1
	MarketSim.clear_all_ads(state)
	state.owned_sites.remove_at(2)
	city.refresh_3d_buildings()
	_check(not mq.has_campaign_signs() and mq._idle_signs.size() == 2, "Sale and expired campaign clear old signs")
	for sign in mq._idle_signs:
		_check(sign.district.is_empty(), "Losing control clears the district mark")
	city.set_active_city("sv")
	_check(mq._idle_signs.is_empty(), "Local ownership does not cross city boundaries")
	city.queue_free()
	await process_frame
	print("V400_MAP_RESULTS: passed=%d failed=%d" % [passed, failed])
	print("[SUITE_COMPLETE]")
	quit(1 if failed else 0)
