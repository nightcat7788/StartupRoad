extends "res://scenes/maquette/maquette_terrain.gd"

# 3D 城市沙盘 48 街区建筑演进、16 块高亮待拍空地、生态创客公园与地标铭牌层
# 可点的真实灯箱表面。只在重建建筑时更新，跟随筛选组控制可见性。
var _ad_surfaces: Array[Dictionary] = []
var _anchor_cache: Dictionary = {}
var _sv_mat_cache: Dictionary = {}
var _sign_font: Font
# 企业色从名称稳定生成，不动经营随机数。全城标记共用一个发光材质批次。
const BRAND_INKS := [ThemeFactory.COL_PRIMARY, ThemeFactory.COL_TEAL, ThemeFactory.COL_AGENCY, ThemeFactory.COL_PURPLE]
var _brand_material: StandardMaterial3D
var _idle_signs: Array[Dictionary] = []


func _prepare_brand() -> Dictionary:
	_idle_signs.clear()
	var ink: Color = BRAND_INKS[state.company_name.hash() % BRAND_INKS.size()]
	if _brand_material == null or _brand_material.albedo_color != ink:
		_brand_material = _make_simple_mat(ink, 0.32, 0.18)
		_brand_material.emission_enabled = true
		_brand_material.emission = ink.lightened(0.18)
		_brand_material.emission_energy_multiplier = 0.65
	var controlled := {}
	if active_city == "zgc":
		for district in EmpireSim.city(state, data).districts:
			if district.controlled:
				for lid in district.ids:
					controlled[int(lid)] = district.name
	return controlled


func _compute_launch_hype_summary() -> Dictionary:
	if state == null:
		return {"active": false, "product_name": "", "mall_ids": [], "sig": "lh0", "count": 0}
	var hyped_names: Array[String] = []
	var best_name: String = ""
	var best_turn: int = -999
	for raw_p in state.own_products:
		var p: Dictionary = raw_p as Dictionary
		if bool(p.get("obsolete", false)):
			continue
		var hype_m: int = int(p.get("launch_hype_months", 0))
		var age_m: int = int(p.get("age_months", 99))
		var promo_t: int = int(p.get("last_launch_promo_turn", -99))
		var is_hot: bool = hype_m > 0 or age_m <= 2 or (state.turn_index - promo_t <= 2)
		if is_hot:
			var pnm: String = String(p.get("name", "自研新品"))
			hyped_names.append(pnm)
			var score_t: int = maxi(promo_t, state.turn_index - age_m)
			if best_name.is_empty() or score_t >= best_turn:
				best_turn = score_t
				best_name = pnm
	var has_expo: bool = (state.turn_index - state.last_expo_turn) < 2
	if hyped_names.is_empty() and not has_expo:
		return {"active": false, "product_name": "", "mall_ids": [], "sig": "lh0", "count": 0}
	if best_name.is_empty():
		best_name = "%s 展销盛典" % state.company_name
	var mall_ids: Array[int] = []
	for raw_s in state.owned_sites:
		var s: Dictionary = raw_s as Dictionary
		var mode_s: String = String(s.get("mode", ""))
		if mode_s == "land_only" or mode_s == "constructing":
			continue
		var r_s: String = String(s.get("role", ""))
		var z_s: String = String(s.get("zone_type", ""))
		var lid_s: int = int(s.get("landmark_id", -1))
		if lid_s >= 0 and (r_s == "store" or z_s == "mall"):
			if not mall_ids.has(lid_s):
				mall_ids.append(lid_s)
	if mall_ids.is_empty():
		mall_ids.append(0)
	mall_ids.sort()
	var mid_strs: PackedStringArray = PackedStringArray()
	for mid_v in mall_ids:
		mid_strs.append(str(mid_v))
	return {
		"active": true,
		"product_name": best_name,
		"mall_ids": mall_ids,
		"count": maxi(1, hyped_names.size()),
		"sig": "lh1:%s:%s:%d" % [best_name, ",".join(mid_strs), hyped_names.size() + (1 if has_expo else 0)],
	}

func _compute_build_signature() -> String:
	if state == null:
		return "none"
	var ad_sig: String = String(MarketSim.active_ad_summary(state).get("sig", "ad0"))
	var lh_sig: String = String(_compute_launch_hype_summary().get("sig", "lh0"))
	var macro_code: String = String(EstateSim.macro_cycle_info(state.year, state.month).get("code", "steady"))
	var wd_sig: String = ",".join(state.wonders_built)
	var parts: PackedStringArray = PackedStringArray([
		active_city,
		str(state.year),
		macro_code,
		str(state.office_tier),
		"fy%d" % state.factory_yield_level,
		state.company_name,
		wd_sig,
		ad_sig,
		lh_sig,
	])
	for s in state.owned_sites:
		var t_arr: Array = s.get("tenants", []) as Array
		parts.append("%d:%s:%s:%d:%d:%d" % [
			int(s.get("landmark_id", -1)), String(s.get("mode", "")), String(s.get("role", "")),
			int(s.get("level", 1)), int(s.get("build_months_left", 0)), t_arr.size()
		])
		parts.append("%d:%s" % [int(s.get("build_months_total", 0)), String(s.get("target_role", ""))])
		for tenant in t_arr:
			parts.append(String(tenant.get("name", "")).left(5))
	var rkeys: Array = state.rival_sites.keys()
	rkeys.sort()
	for rk in rkeys:
		var rinfo: Dictionary = state.rival_sites.get(rk, {}) as Dictionary
		var co_cnt: int = (rinfo.get("co_tenants", []) as Array).size() if (rinfo.get("co_tenants", []) is Array) else 0
		parts.append("rv:%s:%s:%d" % [String(rk), String(rinfo.get("rival_name", "")), co_cnt])
	return "|".join(parts)

func _owned_pl_trim_material() -> Material:
	var last_net_m: int = int(state.last_month_summary.get("month_cash_delta", state.last_month_summary.get("net_delta", 0))) if state != null else 0
	return _mat_festive_red if last_net_m < -5000 else (_mat_pitch_green if last_net_m > 5000 else _mat_hq_gold)


func refresh_operating_trims() -> void:
	if state == null or _pl_trim_meshes.is_empty():
		return
	var mat: Material = _owned_pl_trim_material()
	for mi in _pl_trim_meshes:
		if is_instance_valid(mi) and mi.material_override != _mat_ghost_clay and mi.material_override != mat:
			mi.material_override = mat


# 每栋建筑只创建一次，切换时仅更新发生变化的组。地标命中盒和投影锚点保持不变。
var _launch_masks: Array[int] = []
var _all_launch_centers: Array[Vector3] = []


func _index_filter_nodes(node: Node, group: FilterGroup) -> void:
	if node is Label3D:
		group.decorations.append(node)
	elif node is MeshInstance3D:
		if node.get_meta("ghost_hide", false) or node.mesh == _mesh_launch_beam_cone:
			group.decorations.append(node)
		else:
			group.register_mesh(node)
	for child in node.get_children():
		_index_filter_nodes(child, group)


func _index_added_nodes(start_child: int, start_label: int) -> void:
	var group := _filter_group(_batch_mask)
	for i in range(start_child, _buildings_root.get_child_count()):
		_index_filter_nodes(_buildings_root.get_child(i), group)
	for i in range(start_label, _map_label_anchors.size()):
		if _map_label_anchors[i].kind != "landmark":
			_map_label_anchors[i]["filter_mask"] = _batch_mask


func _apply_filter() -> void:
	_anchor_cache.clear()
	var bit := int(FILTER_BITS.get(_active_filter, 0))
	_full_batch_root.visible = bit == 0
	for mask in _filter_groups:
		var group: FilterGroup = _filter_groups[mask]
		var matched := (int(mask) & bit) != 0
		group.solid.visible = matched
		group.ghost.visible = bit != 0 and not matched
		group.set_dimmed(group.ghost.visible, _mat_ghost_clay)
	_launch_mall_centers.clear()
	for i in _launch_masks.size():
		if bit == 0 or (_launch_masks[i] & bit) != 0:
			_launch_mall_centers.append(_all_launch_centers[i])
	_refresh_launch_crowd_layout()
	refresh_operating_trims()


func _switch_filter_layer(fkey: String) -> void:
	_active_filter = fkey
	if _buildings_root == null or state == null or data == null:
		return
	if _compute_build_signature() != _last_build_sig:
		rebuild_buildings_if_needed(true)
	else:
		_apply_filter()


func _apply_city_swap(city_id: String) -> void:
	var next_c: String = "sv" if city_id == "sv" else "zgc"
	if active_city == next_c and not _last_build_sig.is_empty():
		return
	var prev_night: float = maxf(0.0, _last_night_val)
	active_city = next_c
	_sync_landmark_to_lot()
	_selected_id = -1
	_hovered_id = -1
	_last_build_sig = ""
	_last_night_val = -1.0
	rebuild_buildings_if_needed(true)
	apply_atmosphere(prev_night, 0.0)


func rebuild_buildings_if_needed(force: bool = false) -> void:
	if _buildings_root == null or data == null or state == null:
		return
	var sig: String = _compute_build_signature()
	if not force and sig == _last_build_sig:
		refresh_operating_trims()
		return
	_last_build_sig = sig
	_build_layer()


func _build_layer() -> void:
	_anchor_cache.clear()
	_filter_groups.clear()
	_launch_masks.clear()
	_all_launch_centers.clear()
	_ferris_rotor = null
	_launch_spotlights.clear()
	_launch_balloons.clear()
	_pl_trim_meshes.clear()
	_ad_surfaces.clear()
	_launch_mall_centers.clear()
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for ch in _buildings_root.get_children():
		_buildings_root.remove_child(ch)
		if is_headless:
			_detach_meshes_recursive(ch)
		ch.free()
	if _batch_root != null:
		for chb in _batch_root.get_children():
			_batch_root.remove_child(chb)
			if is_headless:
				_detach_meshes_recursive(chb)
			chb.free()
	_canopy_instances = _canopy_instances.filter(is_instance_valid)
	_landmark_boxes.clear()
	_map_label_anchors.clear()
	var controlled := _prepare_brand()
	_ad_summary = MarketSim.active_ad_summary(state)
	_launch_summary = _compute_launch_hype_summary()

	var lm_by_id: Dictionary = {}
	for lm in data.landmarks_for_city(active_city):
		lm_by_id[int(lm["id"])] = lm

	var owned_by_id: Dictionary = {}
	for s in state.owned_sites:
		owned_by_id[int(s.get("landmark_id", -1))] = s

	var rival_by_id: Dictionary = {}
	for rk in state.rival_sites.keys():
		var rv_lid: int = int(rk)
		var rinfo: Dictionary = state.rival_sites.get(rk, {}) as Dictionary
		var rnm: String = String(rinfo.get("rival_name", "")).strip_edges()
		if rv_lid >= 0 and not rnm.is_empty():
			rival_by_id[rv_lid] = rnm

	_batch_begin(_buildings_root, _batch_root)
	var lot_map_cur: Array[int] = _active_lot_map()
	for lot_i in range(lot_map_cur.size()):
		var lid: int = lot_map_cur[lot_i]
		var center: Vector3 = _lot_center(lot_i)
		if lid == -2:
			_batch_mask = ALWAYS_VISIBLE
			_build_civic_plaza_lot(center)
			continue
		if lid == -3:
			_batch_mask = ALWAYS_VISIBLE
			_build_campus_playground_lot(center)
			continue
		if lid == -4:
			_batch_mask = ALWAYS_VISIBLE
			_build_eco_tech_park_lot(center, lot_i)
			continue
		var lm: Dictionary = lm_by_id.get(lid, {})
		if lm.is_empty():
			continue
		var is_open: bool = EstateSim.is_landmark_open(lm, state.year)
		var owned_site: Dictionary = owned_by_id.get(lid, {})
		var is_owned: bool = not owned_site.is_empty()
		var is_land_only: bool = is_owned and String(owned_site.get("mode", "")) == "land_only"
		var is_constructing: bool = is_owned and String(owned_site.get("mode", "")) == "constructing"
		var is_vacant: bool = bool(lm.get("is_vacant_plot", false))
		var rival_name: String = String(rival_by_id.get(lid, ""))
		var rs_lot: Dictionary = state.rival_sites.get(str(lid), {}) as Dictionary
		var rv_id_lot: int = int(rs_lot.get("rival_id", -1))
		var is_nem_lot: bool = (not rival_name.is_empty()) and RivalAiSim.is_nemesis(state, rv_id_lot)
		var nem_short_lot: String = ""
		if is_nem_lot:
			for rv_lk in state.rivals:
				if int((rv_lk as Dictionary).get("id", -1)) == rv_id_lot:
					nem_short_lot = String(RivalAiSim.nemesis_archetype(rv_lk as Dictionary).get("short", "宿敌"))
					break
		var tenant_names: PackedStringArray = PackedStringArray()
		if is_owned:
			var t_raw: Variant = owned_site.get("tenants", [])
			if t_raw is Array:
				for raw_tn in (t_raw as Array):
					tenant_names.append(String((raw_tn as Dictionary).get("name", "")).left(5))
		_batch_mask = 0
		if is_open:
			if is_owned:
				_batch_mask |= FILTER_BITS.own
			elif is_vacant:
				_batch_mask |= FILTER_BITS.vacant
			if not rival_name.is_empty():
				_batch_mask |= FILTER_BITS.rival
			for role in EstateSim.allowed_roles_for_landmark(lm):
				_batch_mask |= int(FILTER_BITS.get(role, 0))
		var first_child := _buildings_root.get_child_count()
		var first_label := _map_label_anchors.size()

		var top_y: float = 16.0
		_current_lot_meta = {
			"id": lid,
			"full_name": String(lm.get("name", "")),
			"floors": int(lm.get("floors", 12)),
			"role": String(owned_site.get("role", "")),
			"mode": String(owned_site.get("mode", "")),
			"district": controlled.get(lid, ""),
			"flagship": is_owned and EmpireSim.is_flagship(state, owned_site),
			"level": int(owned_site.get("level", 1)),
			"zone_type": String(lm.get("zone_type", "mixed")),
			"zone_label": String(lm.get("zone_label", "")),
			"buy_price": EstateSim.property_quote(state, lm, owned_site),
			"rival_name": rival_name,
			"is_nemesis": is_nem_lot,
			"nemesis_short": nem_short_lot,
			"is_owned": is_owned,
			"is_hq": is_owned and String(owned_site.get("role", "")) == "hq",
			"is_vacant": is_vacant,
			"is_land_only": is_land_only,
			"is_constructing": is_constructing,
			"build_months_left": int(owned_site.get("build_months_left", 0)),
			"build_months_total": int(owned_site.get("build_months_total", 0)),
			"target_role": String(owned_site.get("target_role", "")),
			"tenant_names": "、".join(tenant_names),
			"open": is_open,
		}
		if not is_open:
			if is_vacant:
				# 未来年代即将挂牌的储备地块：平整围栏生态储备绿地（不伪装成已建高楼）
				top_y = _build_future_reserve_lot(center, lot_i)
			else:
				# 未竣工地标在早期年代呈现千人小镇式暖石灰多翼退台社区组团（干净石膏墙 + 真 3D 深窗洞与阳台）
				top_y = _build_terraced_community_lot(center, lot_i)
		elif is_constructing:
			top_y = _build_constructing_lot(center, String(lm.get("name", "")), lm, owned_site, lot_i)
		elif (is_vacant and not is_owned) or is_land_only:
			top_y = _build_vacant_reserve_lot(center, String(lm.get("name", "")), lot_i, is_land_only, String(lm.get("zone_type", "mixed")))
		else:
			top_y = _build_landmark_architecture(center, lm, owned_site, rival_name, lot_i)
		_index_added_nodes(first_child, first_label)
		_current_lot_meta = {}

		var aabb: AABB = AABB(
			Vector3(center.x - LOT_W * 0.48, 0.0, center.z - LOT_D * 0.48),
			Vector3(LOT_W * 0.96, maxf(14.0, top_y + 4.0), LOT_D * 0.96)
		)
		_landmark_boxes[lid] = {
			"aabb": aabb,
			"center": Vector3(center.x, top_y * 0.5, center.z),
			"lot": lot_i,
			"open": is_open,
		}

	_batch_mask = FILTER_BITS.own
	var ad_start := _buildings_root.get_child_count()
	var anchor_start := _map_label_anchors.size()
	_build_city_ad_displays(_ad_summary)
	# 提示淡出后仅显示已买断建筑的品牌和正在投放的广告，拖动镜头时复用此列表。
	for anchor in _map_label_anchors:
		if (anchor.kind == "landmark" and anchor.get("mode") == "owned") or (anchor.kind == "ad_banner" and anchor.has("spot")):
			_idle_signs.append(anchor)
	_index_added_nodes(ad_start, anchor_start)
	_batch_mask = ALWAYS_VISIBLE
	if active_city != "sv":
		_build_island_era_barricades()
	_build_wonder_beacons()
	_batch_mask = 0
	anchor_start = _map_label_anchors.size()
	if active_city != "sv":
		_build_zgc_metro_hubs()
	_index_added_nodes(_buildings_root.get_child_count(), anchor_start)
	_batch_end()
	_sync_canopy_detail(_near_detail)
	_apply_filter()
	_apply_atmosphere_era()
	_update_ring_transform(_highlight_ring, _selected_id, 0.86)
	_update_ring_transform(_hover_ring, _hovered_id, 0.80)
	_update_event_rings(_event_ids)

func _build_landmark_architecture(center: Vector3, lm: Dictionary, owned_site: Dictionary, rival_name: String, lot_i: int) -> float:
	var ctx: LandmarkBuildContext = LandmarkBuildContext.new()
	ctx.root_n = Node3D.new()
	ctx.root_n.position = center
	_buildings_root.add_child(ctx.root_n)
	ctx.center = center
	ctx.lid = int(lm.get("id", 0))
	ctx.zt = String(lm.get("zone_type", "mixed"))
	ctx.floors = int(lm.get("floors", 12))
	ctx.is_owned = not owned_site.is_empty()
	ctx.role = String(owned_site.get("role", ""))
	ctx.is_hq = (ctx.role == "hq")
	if ctx.is_hq:
		ctx.floors = maxi(ctx.floors, 14 + state.office_tier * 5)
	if active_city == "sv":
		ctx.h_main = MaquetteSvParams.sv_height_for_landmark(lm)
	else:
		ctx.h_main = clampf(float(ctx.floors) * 3.15, 22.0, 92.0)
	ctx.sign_name = String(lm.get("name", ""))
	if ctx.is_hq and state != null:
		ctx.sign_name = state.company_name
	ctx.era_y = _era_year()
	ctx.glass_era = ctx.era_y >= 1998
	ctx.map_era = _map_era()
	ctx.is_custom_dev = bool(lm.get("is_vacant_plot", false))
	ctx.rival_name = rival_name
	ctx.lot_i = lot_i
	ctx.site_level = int(owned_site.get("level", 1)) if ctx.is_owned else 1

	# 街区石材基座垫层 + 活沙盘经营健康光环（自有楼按上月盈亏热替换绿/金/红边，竞品楼显酒红地盘标识）
	_add_box(ctx.root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_concrete)
	var trim_mat: Material = null
	if ctx.is_owned:
		trim_mat = _owned_pl_trim_material()
	elif not ctx.rival_name.is_empty():
		trim_mat = _mat_rival_red
	if trim_mat != null:
		var tw_l: float = LOT_W - 1.6
		var td_l: float = LOT_D - 1.6
		var trim_boxes: Array[MeshInstance3D] = [
			_add_box(ctx.root_n, Vector3(tw_l, 0.22, 0.70), Vector3(0.0, 0.78, td_l * 0.5), trim_mat),
			_add_box(ctx.root_n, Vector3(tw_l, 0.22, 0.70), Vector3(0.0, 0.78, -td_l * 0.5), trim_mat),
			_add_box(ctx.root_n, Vector3(0.70, 0.22, td_l), Vector3(tw_l * 0.5, 0.78, 0.0), trim_mat),
			_add_box(ctx.root_n, Vector3(0.70, 0.22, td_l), Vector3(-tw_l * 0.5, 0.78, 0.0), trim_mat),
		]
		if ctx.is_owned:
			for tb_mi in trim_boxes:
				_pl_trim_meshes.append(tb_mi)

	if owned_site.get("mode") == "owned":
		_build_brand_corners(ctx.root_n, not String(_current_lot_meta.district).is_empty())
	if _current_lot_meta.flagship:
		_build_flagship(ctx)
	elif _try_mount_glb_building(ctx, _resolve_building_archetype(ctx), ctx.h_main):
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
	elif ctx.lid in [0, 6, 18, 19, 12, 7, 11]:
		_build_landmark_mall_architecture(ctx)
	elif ctx.lid in [1, 4, 3, 9]:
		_build_landmark_tower_architecture(ctx)
	elif ctx.lid in [5, 8, 10]:
		_build_landmark_office_architecture(ctx)
	elif ctx.lid in [2, 13, 25] or (ctx.is_custom_dev and ctx.role == "factory"):
		_build_landmark_factory_architecture(ctx)
	elif ctx.role == "factory":
		_build_landmark_factory_architecture(ctx)
	elif ctx.role == "store" or ctx.zt == "mall":
		_build_custom_store_architecture(ctx)
	elif ctx.role == "lab" or ctx.zt == "rd_office":
		_build_custom_lab_architecture(ctx)
	else:
		_build_custom_office_architecture(ctx)
	if active_city == "sv" and data != null:
		var sv_meta_o: Dictionary = data.sv_landmark_meta.get(str(ctx.lid), {}) as Dictionary
		MaquetteSvParams.build_sv_signature_overlay(ctx.root_n, lm, String(sv_meta_o.get("facade_key", "")), ctx.top_h, _sv_mat_cache)

	if ctx.is_owned and not bool(_current_lot_meta.get("is_land_only", false)) and bool(_ad_summary.get("has_rooftop_and_canal", false)):
		if ctx.is_hq or ctx.role == "store":
			_add_rooftop_ad_billboard(ctx.root_n, ctx.top_h, ctx.center, ctx.is_hq, ctx.lid)
	if bool(_launch_summary.get("active", false)):
		var l_malls: Array = _launch_summary.get("mall_ids", [])
		if l_malls.has(ctx.lid):
			_launch_masks.append(_batch_mask)
			_all_launch_centers.append(ctx.center)
			_add_mall_launch_celebration(ctx.root_n, ctx.center, ctx.top_h, String(_launch_summary.get("product_name", "新品首发")))
	return ctx.top_h


# 产权角标在盈亏边线内侧，商圈主导后点亮金色边角，不改变原有红绿经营反馈。
func _build_brand_corners(parent: Node3D, controlled: bool) -> void:
	var x := LOT_W * 0.5 - 2.1
	var z := LOT_D * 0.5 - 2.1
	var span := 15.0 if controlled else 9.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tbs(parent, Vector3(span, 0.54, 1.2), Vector3(sx * (x - span * 0.5), 1.09, sz * z), _brand_material)
			_tbs(parent, Vector3(1.2, 0.54, span), Vector3(sx * x, 1.09, sz * (z - span * 0.5)), _brand_material)
			if controlled:
				_tbs(parent, Vector3(2.2, 1.25, 2.2), Vector3(sx * x, 1.44, sz * z), _mat_led_gold)


# 三级自有总部。三座错层楼翼对应地图上的三柱标，裙楼前沿留给在投广告。
func _build_flagship(ctx: LandmarkBuildContext) -> void:
	var root := ctx.root_n
	var deck := 8.0
	_add_box(root, Vector3(40, deck - 0.72, 42), Vector3(0, (deck + 0.72) * 0.5, 0), _mat_civic_cream)
	_add_shopfront_podium(root, 40, 42, 0.72, ctx.lid)
	_add_entrance_canopy(root, 40, 42, 0.72, 1.0, _brand_material, _mat_trim_light)
	_tbs(root, Vector3(40.8, 0.7, 42.8), Vector3(0, deck, 0), _brand_material)
	_add_terrace_planters(root, 39.0, 41.0, deck + 0.35, Vector2.ZERO, _mat_trim_light)
	# 电子城升级为总部后，原有付费巨幕仍朝向运河，保留独立的点击平面。
	if ctx.lid == 0 and _ad_summary.get("has_mall_screen_and_arch", false):
		var side := -1.0 if ctx.center.x > 0.0 else 1.0
		var screen := Vector3(20.8 * side, 4.6, -3.0)
		_tbs(root, Vector3(0.94, 6.8, 21.0), screen, _mat_led_gold)
		_tbs(root, Vector3(0.18, 6.2, 20.4), screen + Vector3.RIGHT * (0.54 * side), _make_ad_campaign_material())
		_add_ad_sign_label3d(root, _ad_brand_short_text(), screen + Vector3.RIGHT * side, PI * 0.5 * side, Vector2(20.4, 6.2), ctx.lid)
		_register_ad_banner_anchor(ctx.center + screen + Vector3(side * 2.5, 18.0, 0.0), "mall")
	var height := 102.0 if ctx.glass_era else 74.0
	for i in 3:
		var h := height * (0.56 + 0.22 * i)
		var ctr := Vector3((i - 1) * 11.0, deck + h * 0.5, 3.0 - i * 4.0)
		var glass := ctx.glass_era or i == 2
		_tbs(root, Vector3(11.0, h, 23.0), ctr, _mat_glass_tower if glass else _mat_stone_tower, true)
		_add_vertical_fins(root, 11.0, h, 23.0, ctr, 4, 7, 0.28, 0.56, _mat_trim_bronze)
		_add_tower_lattice_wrap(root, 11.0, h, 23.0, ctr, _blue_lattice_mat if glass else _gold_lattice_upper_mat)
		for side in [-1.0, 1.0]:
			_tbs(root, Vector3(0.86, h, 0.76), ctr + Vector3(-4.8, 0, side * 11.95), _brand_material)
			_tbs(root, Vector3(0.42, h, 0.68), ctr + Vector3(4.8, 0, side * 11.95), _mat_hq_gold)
		_add_horizontal_bands(root, 11.0, h, 23.0, ctr, 4 + i, 0.46, 0.54, _mat_trim_bronze)
		_tbs(root, Vector3(11.6, 1.5, 24.0), ctr + Vector3.UP * (h * 0.5), _brand_material)
		_tbs(root, Vector3(11.7, 0.44, 24.1), ctr + Vector3.UP * (h * 0.5 + 0.96), _mat_led_gold)
		if i < 2:
			_add_terrace_planters(root, 10.0, 22.0, deck + h + 1.2, Vector2(ctr.x, ctr.z), _mat_trim_light)
	var apex := Vector3(11.0, deck + height + 1.0, -5.0)
	_batch_mesh(root, _mesh_diamond_crown, Vector3(10.8, 11.0, 22.6), apex + Vector3.UP * 5.5, _mat_skylight_glass, true)
	_batch_mesh(root, _mesh_diamond_crown, Vector3(11.4, 1.6, 23.4), apex + Vector3.UP * 1.6, _mat_led_gold)
	_cyl(root, 0.32, 11.0, apex + Vector3.UP * 13.0, _mat_hq_gold)
	_sph(root, 0.62, apex + Vector3.UP * 18.6, _mat_beacon_red)
	ctx.top_h = apex.y + 19.2
	_add_roof_sign(root, ctx.sign_name, apex + Vector3.UP * 21.0, true, false)


func _resolve_building_archetype(ctx: LandmarkBuildContext) -> String:
	if active_city == "sv" and data != null:
		var sv_lm: Dictionary = data.landmarks_by_id.get(ctx.lid, {}) as Dictionary
		var sv_meta: Dictionary = data.sv_landmark_meta.get(str(ctx.lid), {}) as Dictionary
		return MaquetteSvParams.resolve_sv_archetype(sv_lm, String(sv_meta.get("facade_key", "")))
	if ctx.lid == 0:
		return "mall_curved_led"
	if ctx.lid == 1:
		return "hq_diamond_tower" if (ctx.glass_era or (ctx.era_y >= 1995 and ctx.site_level >= 2)) else "hq_stepped_green"
	if ctx.lid == 4:
		return "hq_twin_skybridge" if ctx.glass_era else "hq_stepped_green"
	if ctx.lid == 3:
		return "rd_ring_campus" if (ctx.glass_era or (ctx.era_y >= 1995 and ctx.site_level >= 2)) else "rd_stepped_eco"
	if ctx.lid == 2:
		return "factory_sawtooth"
	if ctx.lid in [13, 25]:
		return "factory_wafer_fab"
	if ctx.role == "store" or ctx.zt == "mall":
		return "mall_glass_pavilion" if ctx.lid % 2 == 0 else "mall_curved_led"
	if ctx.role == "lab" or ctx.zt == "rd_office":
		return "rd_stepped_eco" if ctx.lid % 2 == 0 else "rd_ring_campus"
	if ctx.role == "factory":
		return "factory_sawtooth" if ctx.lid % 2 == 0 else "factory_wafer_fab"
	return "hq_stepped_green"


func _build_landmark_mall_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 0:
		# ======================================================================
		# 卖场 1：硅街电子城（1984-1994 白颐路红砖瓦顶电子一条街老门市 -> 1995+ 现代曲面 LED 旗舰电子商城）
		# ======================================================================
		var mall_w: float = 42.0
		var mall_h: float = 12.2 if ctx.era_y < 1995 else 15.8
		var mall_d: float = 46.0
		_tbs(ctx.root_n, Vector3(mall_w + 3.2, 0.85, mall_d + 3.2), Vector3(0.0, 1.15, 0.0), _mat_trim_light, true)
		var mall_base: float = 1.58
		var screen_dir_x: float = -1.0 if ctx.center.x > 0.0 else 1.0
		var screen_x: float = screen_dir_x * (mall_w * 0.5 + 0.48)
		var mall_ctr: Vector3 = Vector3(0.0, mall_base + mall_h * 0.5, 0.0)
		var mall_ad_active: bool = bool(_ad_summary.get("has_mall_screen_and_arch", false))
		if ctx.era_y < 1995:
			# 1984-1994 复古红砖门市楼 + 暖灰水刷石裙房 + 朱红大字木牌匾 + 陶土红瓦坡屋顶（彻底告别 80 年代曲面蓝 LED 违和感）
			_add_box(ctx.root_n, Vector3(mall_w, 4.2, mall_d), Vector3(0.0, mall_base + 2.1, 0.0), _mat_civic_cream)
			_add_box(ctx.root_n, Vector3(mall_w - 0.6, mall_h - 4.2, mall_d - 0.6), Vector3(0.0, mall_base + 4.2 + (mall_h - 4.2) * 0.5, 0.0), _mat_mall_brick)
			_add_horizontal_bands(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, 2, 0.36, 0.42, _mat_trim_light, _mat_civic_roof_sage)
			_add_facade_windows(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, ctx.lid * 13 + 3, {"style": "warm", "fl_h": 3.8, "skip_bottom": 4.2, "skip_top": 0.4, "pitch": 4.0, "bands": false, "lit_pct": 44})
			_add_facade_base_band(ctx.root_n, Vector3(0.0, 0.0, 0.0), mall_w, mall_d, mall_base, 3.4, true, 3)
			_add_shopfront_podium(ctx.root_n, mall_w, mall_d, mall_base, ctx.lid + 5, -screen_dir_x)
			_add_shopfront_podium(ctx.root_n, mall_w, mall_d, mall_base, ctx.lid + 9, screen_dir_x)
			_add_entrance_canopy(ctx.root_n, mall_w, mall_d, mall_base, 1.0, _mat_mall_roof, _mat_trim_bronze)
			# 运河侧 80 年代大红烤漆木质横幅牌匾（若玩家投放品牌广告则升级为亮金灯箱）
			_tbs(ctx.root_n, Vector3(0.85, 3.2, 22.0), Vector3(screen_x - screen_dir_x * 0.10, mall_base + 5.6, -4.0), _mat_mall_roof, true)
			_tbs(ctx.root_n, Vector3(0.96, 0.24, 22.4), Vector3(screen_x - screen_dir_x * 0.06, mall_base + 7.25, -4.0), _mat_trim_bronze, false)
			_tbs(ctx.root_n, Vector3(0.96, 0.24, 22.4), Vector3(screen_x - screen_dir_x * 0.06, mall_base + 3.95, -4.0), _mat_trim_bronze, false)
			if mall_ad_active:
				# 1984 电子城升级高耸屋檐品牌巨幕（宽 25u 高 8.6u + 鎏金发光框 + 清晰 3D 品牌大字 + 双束升空金光柱）
				var scr_y84: float = mall_base + 11.4
				_tbs(ctx.root_n, Vector3(1.10, 9.4, 26.2), Vector3(screen_x - screen_dir_x * 0.08, scr_y84, -2.5), _mat_dark_iron, false)
				_tbs(ctx.root_n, Vector3(1.26, 0.60, 27.0), Vector3(screen_x, scr_y84 + 4.85, -2.5), _mat_led_gold, false)
				_tbs(ctx.root_n, Vector3(1.26, 0.50, 27.0), Vector3(screen_x, scr_y84 - 4.85, -2.5), _mat_led_gold, false)
				var scr_q84: QuadMesh = QuadMesh.new()
				scr_q84.size = Vector2(24.8, 8.6)
				var scr_m84: MeshInstance3D = MeshInstance3D.new()
				scr_m84.mesh = scr_q84
				scr_m84.position = Vector3(screen_x + screen_dir_x * 0.56, scr_y84, -2.5)
				scr_m84.rotation.y = (-PI * 0.5) if screen_dir_x < 0.0 else (PI * 0.5)
				scr_m84.material_override = _make_ad_campaign_material()
				scr_m84.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ctx.root_n.add_child(scr_m84)
				_add_ad_sign_label3d(ctx.root_n, _ad_brand_short_text(), Vector3(screen_x + screen_dir_x * 0.92, scr_y84 + 0.3, -2.5), (-PI * 0.5) if screen_dir_x < 0.0 else (PI * 0.5), scr_q84.size, ctx.lid)
				_add_ad_spotlight_pair(ctx.root_n, Vector3(screen_x + screen_dir_x * 0.6, mall_base + mall_h + 1.2, -2.5), 8.5, 0.85, true)
				_register_ad_banner_anchor(ctx.center + Vector3(screen_x + screen_dir_x * 2.5, mall_base + 23.2, -2.5), "mall")
			var mall_roof_84: float = mall_base + mall_h
			_add_parapet_roof(ctx.root_n, mall_w, mall_d, mall_roof_84, Vector2.ZERO, _mat_civic_roof_sage, _mat_roof_slate, "service")
			_prism(ctx.root_n, Vector3(mall_w - 4.0, 4.8, mall_d - 6.0), Vector3(0.0, mall_roof_84 + 2.4, 0.0), _mat_mall_roof, true)
			_tbs(ctx.root_n, Vector3(1.2, 0.45, mall_d - 5.6), Vector3(0.0, mall_roof_84 + 4.85, 0.0), _mat_civic_cream, false)
			ctx.top_h = mall_roof_84 + 5.6
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(21.0, 0.72, 24.0), Vector3(-21.0, 0.72, 24.0), Vector3(21.0, 0.72, -24.0)])
			return
		var body_mat: Material = _mat_stone_tower if (ctx.glass_era or ctx.site_level >= 2) else _mat_civic_cream
		_add_box(ctx.root_n, Vector3(mall_w, mall_h, mall_d), Vector3(0.0, mall_base + mall_h * 0.5, 0.0), body_mat)
		# 外挑白石环绕楼层水平飘带 + 香槟金流光嵌条
		for fi_m in range(1, 5):
			var fy_m: float = mall_base + float(fi_m) * (mall_h / 4.0)
			_tbs(ctx.root_n, Vector3(mall_w + 1.4, 0.42, mall_d + 1.4), Vector3(0.0, fy_m, 0.0), _mat_trim_light if fi_m < 4 else _mat_trim_bronze, true)
			_tbs(ctx.root_n, Vector3(mall_w + 0.85, 0.16, mall_d + 0.85), Vector3(0.0, fy_m - 0.26, 0.0), _mat_led_gold, false)
		# 运河侧标志性 12 段外凸曲面 90° 环绕 LED 幕墙（底部深铁结构挑梁承托 + 着色器香槟金上下框，与北侧平屏清晰分缝）
		var arc_rot_y: float = -PI * 0.25 if screen_dir_x < 0.0 else PI * 0.25
		var arc_x: float = screen_dir_x * (mall_w * 0.5 - 5.0)
		var arc_z: float = mall_d * 0.5 - 5.0
		var arc_h: float = 9.2
		var arc_y: float = mall_base + 9.2
		_cyl(ctx.root_n, 8.95, 0.72, Vector3(arc_x, arc_y - arc_h * 0.5 - 0.36, arc_z), _mat_dark_iron, true)
		_cyl(ctx.root_n, 8.95, 0.52, Vector3(arc_x, arc_y + arc_h * 0.5 + 0.26, arc_z), _mat_trim_bronze, false)
		_batch_mesh(ctx.root_n, _mesh_curved_led_arc, Vector3(17.8, arc_h, 17.8), Vector3(arc_x, arc_y, arc_z), _mat_curved_led if ctx.era_y >= 2003 else _mat_mall_screen, false, Vector3(0.0, arc_rot_y, 0.0))
		# 背面与南侧现代通透幕墙凹窗
		_add_facade_windows(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, ctx.lid * 13 + 3, {"style": "plaster", "fl_h": 3.9, "skip_bottom": 3.9, "skip_top": 0.0, "faces": 3, "pitch": 4.2, "bands": false, "lit_pct": 52})
		_add_facade_windows(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, ctx.lid * 13 + 7, {"style": "plaster", "fl_h": 3.9, "skip_bottom": 7.8, "skip_top": 0.0, "faces": (4 if screen_dir_x < 0.0 else 8), "pitch": 4.2, "bands": false, "lit_pct": 52})
		_add_facade_windows(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, ctx.lid * 13 + 11, {"style": "plaster", "fl_h": 3.9, "skip_bottom": 3.9, "skip_top": 0.0, "faces": (8 if screen_dir_x < 0.0 else 4), "pitch": 4.2, "bands": false, "lit_pct": 52, "gap_x": 13.4})
		_add_facade_base_band(ctx.root_n, Vector3(0.0, 0.0, 0.0), mall_w, mall_d, mall_base, 3.4, true, 3)
		_tbs(ctx.root_n, Vector3(0.55, 3.6, mall_d - 6.0), Vector3(screen_dir_x * (mall_w * 0.5 + 0.10), mall_base + 1.85, 0.0), _mat_lobby_glow, false)
		for mz in range(-18, 19, 9):
			_tbs(ctx.root_n, Vector3(0.95, 3.85, 0.58), Vector3(screen_dir_x * (mall_w * 0.5 + 0.28), mall_base + 1.95, float(mz)), _mat_trim_bronze, true)
		_add_shopfront_podium(ctx.root_n, mall_w, mall_d, mall_base, ctx.lid + 5, -screen_dir_x)
		_add_entrance_canopy(ctx.root_n, mall_w, mall_d, mall_base, 1.0, _mat_trim_light, _mat_trim_bronze)
		# 运河主面品牌巨幕（与转角曲面屏留出 2.6m 建筑立柱分缝，广告投放时切换品牌广告图）
		_tbs(ctx.root_n, Vector3(0.92, 8.6, 20.4), Vector3(screen_x - screen_dir_x * 0.14, mall_base + 8.8, -7.2), _mat_dark_iron, true)
		var scr_q: QuadMesh = QuadMesh.new()
		scr_q.size = Vector2(19.2, 7.4)
		var scr_mi: MeshInstance3D = MeshInstance3D.new()
		scr_mi.mesh = scr_q
		scr_mi.position = Vector3(screen_x + screen_dir_x * 0.36, mall_base + 8.8, -7.2)
		scr_mi.rotation.y = (-PI * 0.5) if screen_dir_x < 0.0 else (PI * 0.5)
		scr_mi.material_override = _make_ad_campaign_material() if mall_ad_active else (_mat_curved_led if _era_year() >= 2003 else _mat_mall_screen)
		scr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ctx.root_n.add_child(scr_mi)
		if mall_ad_active:
			_tbs(ctx.root_n, Vector3(1.25, 0.62, 22.0), Vector3(screen_x, mall_base + 13.5, -7.2), _mat_led_gold, false)
			_tbs(ctx.root_n, Vector3(1.25, 0.50, 22.0), Vector3(screen_x, mall_base + 4.1, -7.2), _mat_led_gold, false)
			_add_ad_sign_label3d(ctx.root_n, _ad_brand_short_text(), Vector3(screen_x + screen_dir_x * 0.82, mall_base + 8.8, -7.2), (-PI * 0.5) if screen_dir_x < 0.0 else (PI * 0.5), scr_q.size, ctx.lid)
			_add_ad_spotlight_pair(ctx.root_n, Vector3(screen_x + screen_dir_x * 0.6, mall_base + mall_h + 1.0, -7.2), 7.5, 0.85, true)
			_register_ad_banner_anchor(ctx.center + Vector3(screen_x + screen_dir_x * 2.5, mall_base + 23.0, -7.2), "mall")
		# 二层退台空中玻璃中庭冠舱 + 露台绿植
		var mall_roof_y: float = mall_base + mall_h
		_add_parapet_roof(ctx.root_n, mall_w, mall_d, mall_roof_y, Vector2.ZERO, _mat_trim_light, _mat_roof_slate, "none")
		_add_terrace_planters(ctx.root_n, mall_w - 3.0, mall_d - 3.0, mall_roof_y + 0.35, Vector2.ZERO, _mat_trim_light)
		_add_box(ctx.root_n, Vector3(24.0, 4.4, 28.0), Vector3(0.0, mall_roof_y + 2.2, -1.0), _mat_skylight_glass)
		_add_vertical_fins(ctx.root_n, 24.2, 4.4, 28.2, Vector3(0.0, mall_roof_y + 2.2, -1.0), 6, 7, 0.28, 0.28, _mat_trim_bronze)
		_tbs(ctx.root_n, Vector3(25.4, 0.46, 29.4), Vector3(0.0, mall_roof_y + 4.55, -1.0), _mat_trim_light, true)
		_tbs(ctx.root_n, Vector3(25.8, 0.18, 29.8), Vector3(0.0, mall_roof_y + 4.86, -1.0), _mat_canal_rim, false)
		ctx.top_h = mall_roof_y + 5.6
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(21.0, 0.72, 24.0), Vector3(-21.0, 0.72, 24.0), Vector3(21.0, 0.72, -24.0)])

	elif ctx.lid == 6:
		# ======================================================================
		# 卖场 2：星火数码广场（1984-1995 红砖瓦顶双层器材供销楼 -> 1996+ 穹顶数码商城）
		# ======================================================================
		var m6_w: float = 42.0
		var m6_h: float = 9.6 if ctx.era_y < 1996 else 11.4
		var m6_d: float = 44.0
		var m6_b: float = 1.45
		_tbs(ctx.root_n, Vector3(m6_w + 2.6, 0.75, m6_d + 2.6), Vector3(0.0, 1.08, 0.0), _mat_trim_light, true)
		if ctx.era_y < 1996:
			_add_box(ctx.root_n, Vector3(m6_w, m6_h, m6_d), Vector3(0.0, m6_b + m6_h * 0.5, 0.0), _mat_mall_brick)
			_add_horizontal_bands(ctx.root_n, m6_w, m6_h, m6_d, Vector3(0.0, m6_b + m6_h * 0.5, 0.0), 2, 0.36, 0.40, _mat_civic_cream, _mat_civic_roof_sage)
			_add_facade_windows(ctx.root_n, m6_w, m6_h, m6_d, Vector3(0.0, m6_b + m6_h * 0.5, 0.0), ctx.lid * 41 + 9, {"style": "warm", "fl_h": 3.8, "skip_bottom": 3.8, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 42})
			_add_shopfront_podium(ctx.root_n, m6_w, m6_d, m6_b, ctx.lid + 19, -1.0)
			_add_entrance_canopy(ctx.root_n, m6_w, m6_d, m6_b, 1.0, _mat_mall_roof, _mat_trim_bronze)
			var m6_r84: float = m6_b + m6_h
			_add_parapet_roof(ctx.root_n, m6_w, m6_d, m6_r84, Vector2.ZERO, _mat_civic_roof_sage, _mat_roof_slate, "service")
			_prism(ctx.root_n, Vector3(m6_w - 6.0, 4.4, m6_d - 8.0), Vector3(0.0, m6_r84 + 2.2, 0.0), _mat_roof_warm, true)
			ctx.top_h = m6_r84 + 5.2
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.2, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(21.0, 0.72, -23.0), Vector3(-21.0, 0.72, -23.0), Vector3(21.0, 0.72, 23.0)])
			return
		_add_box(ctx.root_n, Vector3(m6_w, m6_h, m6_d), Vector3(0.0, m6_b + m6_h * 0.5, 0.0), _mat_civic_cream)
		# 底层通透暖光商业大橱窗 + 深铁柱廊 + 彩篷商铺
		_tbs(ctx.root_n, Vector3(m6_w + 0.36, 3.8, m6_d - 6.0), Vector3(0.0, m6_b + 2.0, 0.0), _mat_lobby_glow, false)
		_tbs(ctx.root_n, Vector3(m6_w - 6.0, 3.8, m6_d + 0.36), Vector3(0.0, m6_b + 2.0, 0.0), _mat_lobby_glow, false)
		_add_vertical_fins(ctx.root_n, m6_w + 0.3, 4.4, m6_d + 0.3, Vector3(0.0, m6_b + 2.2, 0.0), 7, 8, 0.68, 0.45, _mat_dark_iron)
		_add_horizontal_bands(ctx.root_n, m6_w, m6_h, m6_d, Vector3(0.0, m6_b + m6_h * 0.5, 0.0), 2, 0.42, 0.48, _mat_trim_blue, _mat_trim_bronze)
		_add_facade_windows(ctx.root_n, m6_w, m6_h, m6_d, Vector3(0.0, m6_b + m6_h * 0.5, 0.0), ctx.lid * 41 + 9, {"style": "plaster", "fl_h": 3.8, "skip_bottom": 4.2, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 54})
		_add_shopfront_podium(ctx.root_n, m6_w, m6_d, m6_b, ctx.lid + 19, -1.0)
		_add_entrance_canopy(ctx.root_n, m6_w, m6_d, m6_b, 1.0, _mat_trim_blue, _mat_trim_bronze)
		var m6_roof: float = m6_b + m6_h
		_add_parapet_roof(ctx.root_n, m6_w, m6_d, m6_roof, Vector2.ZERO, _mat_trim_blue, _mat_roof_slate, "none")
		# 标志性中央阶梯玻璃采光穹顶（双级玻璃天窗 + 金属桁架 + 暖金灯环）
		_add_box(ctx.root_n, Vector3(24.0, 4.8, 26.0), Vector3(0.0, m6_roof + 2.4, 0.0), _mat_skylight_glass)
		_add_vertical_fins(ctx.root_n, 24.2, 4.8, 26.2, Vector3(0.0, m6_roof + 2.4, 0.0), 5, 5, 0.42, 0.32, _mat_dark_iron)
		_tbs(ctx.root_n, Vector3(24.8, 0.36, 26.8), Vector3(0.0, m6_roof + 4.9, 0.0), _mat_led_gold, false)
		_add_box(ctx.root_n, Vector3(14.5, 3.2, 15.5), Vector3(0.0, m6_roof + 6.5, 0.0), _mat_skylight_glass)
		_tbs(ctx.root_n, Vector3(15.2, 0.32, 16.2), Vector3(0.0, m6_roof + 8.2, 0.0), _mat_canal_rim, false)
		_sph(ctx.root_n, 4.6, Vector3(0.0, m6_roof + 8.4, 0.0), _mat_sign_panel)
		# 西南角标志性竖向数码霓虹塔柱（一眼辨识数码卖场）
		_tbs(ctx.root_n, Vector3(3.4, 21.5, 3.4), Vector3(-19.5, m6_b + 10.75, 20.5), _mat_dark_iron, true)
		_tbs(ctx.root_n, Vector3(3.65, 16.0, 1.1), Vector3(-19.5, m6_b + 12.2, 21.8), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(1.1, 16.0, 3.65), Vector3(-20.8, m6_b + 12.2, 20.5), _mat_led_gold, false)
		_tbs(ctx.root_n, Vector3(4.0, 0.45, 4.0), Vector3(-19.5, m6_b + 21.6, 20.5), _mat_led_gold, false)
		ctx.top_h = m6_roof + 12.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.2, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(21.0, 0.72, -23.0), Vector3(-21.0, 0.72, -23.0), Vector3(21.0, 0.72, 23.0)])

	elif ctx.lid == 18:
		# ======================================================================
		# 卖场 3：知春数码大世界（1984-1994 双翼红砖院落电子街 -> 1995+ 跨街玻璃连廊电脑卖场）
		# ======================================================================
		var b18: float = 1.2
		_tbs(ctx.root_n, Vector3(LOT_W - 4.0, 0.5, LOT_D - 4.0), Vector3(0.0, 0.95, 0.0), _mat_trim_light, true)
		var is_84_18: bool = ctx.era_y < 1995
		# 西翼主展销馆（3层 12.6u；1984 年代红砖墙+坡瓦顶）
		var w18_ctr: Vector3 = Vector3(-13.8, b18 + 6.3, 0.0)
		_add_box(ctx.root_n, Vector3(16.4, 12.6, 44.0), w18_ctr, _mat_mall_brick if is_84_18 else _mat_housing_plaster_warm)
		_tbs(ctx.root_n, Vector3(16.7, 3.6, 40.0), Vector3(-13.8, b18 + 1.9, 0.0), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 16.4, 12.6, 44.0, w18_ctr, 3, 0.38, 0.42, _mat_trim_bronze, _mat_trim_bronze)
		_add_facade_windows(ctx.root_n, 16.4, 12.6, 44.0, w18_ctr, ctx.lid * 23 + 3, {"style": "warm", "fl_h": 4.0, "skip_bottom": 4.0, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 52})
		if is_84_18:
			_prism(ctx.root_n, Vector3(16.8, 3.6, 44.2), Vector3(-13.8, b18 + 14.4, 0.0), _mat_mall_roof, true)
		else:
			_add_parapet_roof(ctx.root_n, 16.4, 44.0, b18 + 12.6, Vector2(-13.8, 0.0), _mat_roof_warm, _mat_roof_slate, "skylight")
		# 西翼北端沿街店面层（底层无窗，彩色斜雨棚 + 发光店招灯箱）
		_add_street_shop_row(ctx.root_n, Vector3(-13.8, 0.0, -22.0), 14.0, b18, ctx.lid * 5 + 17, Vector3(0.0, 0.0, -1.0), 3, 0.0)
		# 东翼数码配件馆（低错落 10.2u，面对运河方向）
		var e18_ctr: Vector3 = Vector3(13.8, b18 + 5.1, 2.0)
		_add_box(ctx.root_n, Vector3(16.0, 10.2, 40.0), e18_ctr, _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(16.3, 3.5, 36.0), Vector3(13.8, b18 + 1.85, 2.0), _mat_lobby_glow, false)
		# 东西两翼沿街店面层（彩色斜雨棚 + 发光店招灯箱）+ 东翼主入口门廊台阶
		_add_street_shop_row(ctx.root_n, Vector3(-13.8, 0.0, 22.0), 14.0, b18, ctx.lid * 5 + 7, Vector3(0.0, 0.0, 1.0), 3, 0.0)
		_add_entrance_porch(ctx.root_n, Vector3(13.8, 0.0, 22.0), 12.0, b18, Vector3(0.0, 0.0, 1.0), _mat_mall_roof if is_84_18 else _mat_trim_bronze, _mat_trim_bronze)
		_add_horizontal_bands(ctx.root_n, 16.0, 10.2, 40.0, e18_ctr, 2, 0.36, 0.40, _mat_trim_bronze)
		_add_facade_windows(ctx.root_n, 16.0, 10.2, 40.0, e18_ctr, ctx.lid * 23 + 11, {"style": "plaster", "fl_h": 3.8, "skip_bottom": 3.8, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 50})
		if is_84_18:
			_prism(ctx.root_n, Vector3(16.4, 3.2, 40.2), Vector3(13.8, b18 + 11.8, 2.0), _mat_roof_warm, true)
		else:
			_add_parapet_roof(ctx.root_n, 16.0, 40.0, b18 + 10.2, Vector2(13.8, 2.0), _mat_trim_bronze, _mat_concrete, "garden")
		# 东翼北端沿街店面层
		_add_street_shop_row(ctx.root_n, Vector3(13.8, 0.0, -18.0), 14.0, b18, ctx.lid * 5 + 19, Vector3(0.0, 0.0, -1.0), 3, 0.0)
		# 中央跨街连廊（1984 砖瓦过街连廊 / 1995+ 玻璃天桥）
		_tbs(ctx.root_n, Vector3(13.2, 3.8, 12.5), Vector3(0.0, b18 + 7.6, -2.0), _mat_civic_cream if is_84_18 else _mat_skylight_glass, true)
		_tbs(ctx.root_n, Vector3(13.6, 0.45, 13.0), Vector3(0.0, b18 + 9.65, -2.0), _mat_mall_roof if is_84_18 else _mat_dark_iron, true)
		if not is_84_18:
			_tbs(ctx.root_n, Vector3(13.8, 0.24, 13.2), Vector3(0.0, b18 + 9.95, -2.0), _mat_led_gold, false)
		_tbs(ctx.root_n, Vector3(13.6, 0.42, 13.0), Vector3(0.0, b18 + 5.55, -2.0), _mat_trim_bronze, true)
		# 南北入口跨街牌楼 + 步行街装机摊位
		for pz18 in [-21.0, 21.0]:
			_tbs(ctx.root_n, Vector3(1.1, 7.6, 1.1), Vector3(-5.2, b18 + 3.8, pz18), _mat_mall_brick if is_84_18 else _mat_dark_iron, true)
			_tbs(ctx.root_n, Vector3(1.1, 7.6, 1.1), Vector3(5.2, b18 + 3.8, pz18), _mat_mall_brick if is_84_18 else _mat_dark_iron, true)
			_tbs(ctx.root_n, Vector3(13.4, 2.1, 1.4), Vector3(0.0, b18 + 7.6, pz18), _mat_mall_roof, true)
			if not is_84_18:
				_tbs(ctx.root_n, Vector3(13.6, 0.28, 1.55), Vector3(0.0, b18 + 8.75, pz18), _mat_canal_rim, false)
				_tbs(ctx.root_n, Vector3(13.6, 0.24, 1.55), Vector3(0.0, b18 + 6.50, pz18), _mat_led_gold, false)
		for bz18 in [-11.5, 9.5]:
			_tbs(ctx.root_n, Vector3(4.2, 2.3, 4.6), Vector3(0.0, b18 + 1.15, bz18), _mat_civic_cream if is_84_18 else _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(4.8, 0.36, 5.2), Vector3(0.0, b18 + 2.48, bz18), _mat_awning_mats[int(absf(bz18)) % _mat_awning_mats.size()], true)
			_sph(ctx.root_n, 0.28, Vector3(0.0, b18 + 3.3, bz18 + 2.8), _mat_string_bulb)
		ctx.top_h = b18 + 16.5
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-4.0, ctx.top_h + 2.5, -2.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-22.0, 0.72, 24.0), Vector3(22.0, 0.72, -24.0), Vector3(22.0, 0.72, 24.0)])

	elif ctx.lid == 19:
		# ======================================================================
		# 卖场 7：白颐路数码大市场（1984-1995 白颐路红砖联排电子贸易大市场 -> 1996+ 玻璃旗舰魔方）
		# ======================================================================
		var b19: float = 1.3
		_tbs(ctx.root_n, Vector3(44.0, 0.65, 46.0), Vector3(0.0, 0.98, 0.0), _mat_trim_light, true)
		if ctx.era_y < 1996:
			var h19_84: float = 9.8
			var c19_84: Vector3 = Vector3(0.0, b19 + h19_84 * 0.5, -1.0)
			_add_box(ctx.root_n, Vector3(40.0, h19_84, 38.0), c19_84, _mat_housing_plaster_warm)
			_add_horizontal_bands(ctx.root_n, 40.2, h19_84, 38.2, c19_84, 2, 0.36, 0.42, _mat_civic_cream, _mat_civic_roof_sage)
			_add_facade_windows(ctx.root_n, 40.0, h19_84, 38.0, c19_84, ctx.lid * 29 + 5, {"style": "warm", "fl_h": 3.8, "skip_bottom": 3.8, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 44})
			_add_street_shop_row(ctx.root_n, Vector3(-20.0, 0.0, -1.0), 28.0, b19, ctx.lid * 5 + 11, Vector3(-1.0, 0.0, 0.0), 5, 0.0)
			_add_street_shop_row(ctx.root_n, Vector3(20.0, 0.0, -1.0), 28.0, b19, ctx.lid * 5 + 13, Vector3(1.0, 0.0, 0.0), 5, 0.0)
			_add_entrance_porch(ctx.root_n, Vector3(0.0, 0.0, 18.0), 13.0, b19, Vector3(0.0, 0.0, 1.0), _mat_mall_roof, _mat_trim_bronze)
			_prism(ctx.root_n, Vector3(40.4, 4.4, 38.4), Vector3(0.0, b19 + h19_84 + 2.2, -1.0), _mat_mall_roof, true)
			ctx.top_h = b19 + h19_84 + 5.2
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, -1.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-21.0, 0.72, 23.0), Vector3(21.0, 0.72, -23.0), Vector3(-21.0, 0.72, -23.0)])
			return
		# 后段雪花石膏白石双层主力卖场体量（与沿街商铺和南门廊完全齐平贴合）
		var h19_m: float = 12.2
		var c19_m: Vector3 = Vector3(-2.0, b19 + h19_m * 0.5, -3.0)
		_add_box(ctx.root_n, Vector3(38.0, h19_m, 36.0), c19_m, _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(38.3, 3.8, 36.3), Vector3(-2.0, b19 + 1.9, -3.0), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 38.2, h19_m, 36.2, c19_m, 2, 0.38, 0.44, _mat_trim_blue, _mat_trim_bronze)
		_add_facade_windows(ctx.root_n, 38.0, h19_m, 36.0, c19_m, ctx.lid * 29 + 5, {"style": "plaster", "fl_h": 4.0, "skip_bottom": 4.0, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 54})
		_add_street_shop_row(ctx.root_n, Vector3(-21.0, 0.0, -3.0), 28.0, b19, ctx.lid * 5 + 11, Vector3(-1.0, 0.0, 0.0), 5, 0.0)
		_add_street_shop_row(ctx.root_n, Vector3(17.0, 0.0, -10.5), 16.0, b19, ctx.lid * 5 + 13, Vector3(1.0, 0.0, 0.0), 3, 0.0)
		_add_entrance_porch(ctx.root_n, Vector3(-9.5, 0.0, 15.0), 11.5, b19, Vector3(0.0, 0.0, 1.0), _mat_trim_blue, _mat_trim_bronze)
		_add_parapet_roof(ctx.root_n, 38.0, 36.0, b19 + h19_m, Vector2(-2.0, -3.0), _mat_trim_light, _mat_roof_slate, "skylight")
		# 东南转角通透玻璃数码旗舰魔方（取代旧版圆柱筒：双层悬挑白石飘檐 + 竖向金属肋 + 退台采光玻璃顶舱）
		var pv19_h: float = 17.6
		var pv19_ctr: Vector3 = Vector3(9.5, b19 + pv19_h * 0.5, 9.5)
		_add_box(ctx.root_n, Vector3(18.0, pv19_h, 18.0), pv19_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 18.0, pv19_h, 18.0, pv19_ctr, 5, 5, 0.34, 0.40, _mat_trim_light)
		_add_tower_lattice_wrap(ctx.root_n, 18.0, pv19_h, 18.0, pv19_ctr, _blue_lattice_mat, 0.38)
		# 转角底层双层通透落地展厅橱窗 + 悬挑雨檐 + 四角香槟柱
		_tbs(ctx.root_n, Vector3(18.3, 4.3, 18.3), Vector3(9.5, b19 + 2.2, 9.5), _mat_lobby_glow, false)
		for cx19 in [0.6, 18.4]:
			for cz19 in [0.6, 18.4]:
				_tbs(ctx.root_n, Vector3(0.82, 4.8, 0.82), Vector3(cx19, b19 + 2.4, cz19), _mat_trim_bronze, true)
		_tbs(ctx.root_n, Vector3(20.2, 0.48, 20.2), Vector3(9.5, b19 + 4.78, 9.5), _mat_trim_light, true)
		_tbs(ctx.root_n, Vector3(20.4, 0.16, 20.4), Vector3(9.5, b19 + 5.10, 9.5), _mat_trim_bronze, false)
		for fy19 in [b19 + 11.2, b19 + pv19_h + 0.16]:
			_tbs(ctx.root_n, Vector3(19.2, 0.38, 19.2), Vector3(9.5, fy19, 9.5), _mat_trim_light, true)
		_tbs(ctx.root_n, Vector3(19.4, 0.16, 19.4), Vector3(9.5, b19 + pv19_h + 0.46, 9.5), _mat_led_gold, false)
		# 顶部退台玻璃采光天亭 + 悬挑飘逸屋盖 + 露台绿植带 + 东南角竖向光刃标识柱
		var top19_y: float = b19 + pv19_h
		_add_terrace_planters(ctx.root_n, 16.4, 16.4, top19_y + 0.32, Vector2(9.5, 9.5), _mat_trim_light)
		var lan19_h: float = 4.6
		var lan19_ctr: Vector3 = Vector3(9.5, top19_y + 0.2 + lan19_h * 0.5, 9.5)
		_add_box(ctx.root_n, Vector3(12.4, lan19_h, 12.4), lan19_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 12.4, lan19_h, 12.4, lan19_ctr, 4, 4, 0.24, 0.28, _mat_trim_bronze)
		_tbs(ctx.root_n, Vector3(14.6, 0.44, 14.6), Vector3(9.5, top19_y + lan19_h + 0.42, 9.5), _mat_trim_light, true)
		_tbs(ctx.root_n, Vector3(14.8, 0.14, 14.8), Vector3(9.5, top19_y + lan19_h + 0.22, 9.5), _mat_hq_gold if ctx.is_owned else _mat_trim_bronze, false)
		_tbs(ctx.root_n, Vector3(13.0, 0.14, 13.0), Vector3(9.5, top19_y + lan19_h + 0.68, 9.5), _mat_roof_slate, false)
		_tbs(ctx.root_n, Vector3(7.4, 0.44, 7.4), Vector3(9.5, top19_y + lan19_h + 0.94, 9.5), _mat_skylight_glass, true)
		_tbs(ctx.root_n, Vector3(1.15, 19.4, 1.15), Vector3(18.8, b19 + 9.7, 18.8), _mat_trim_light, true)
		_tbs(ctx.root_n, Vector3(0.32, 16.2, 1.32), Vector3(19.25, b19 + 10.6, 18.8), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(1.32, 16.2, 0.32), Vector3(18.8, b19 + 10.6, 19.25), _mat_led_gold, false)
		ctx.top_h = top19_y + lan19_h + 1.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(3.0, ctx.top_h + 2.4, 3.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-21.0, 0.72, 23.0), Vector3(21.0, 0.72, -23.0), Vector3(-21.0, 0.72, -23.0)])

	elif ctx.lid == 12:
		# ======================================================================
		# 卖场 6：天枢科技广场（旗舰外凸蓝玻体验魔方商城：通透大玻璃中庭大幅外凸 + 退后纤细洞石翼柱 + 镂空发光霓虹天篷框）
		# ======================================================================
		var p12_h: float = 7.6
		_add_box(ctx.root_n, Vector3(39.0, p12_h, 43.0), Vector3(0.0, 0.72 + p12_h * 0.5, 0.0), _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(39.4, 4.4, 43.4), Vector3(0.0, 0.72 + 2.3, 0.0), _mat_lobby_glow, false)
		_add_shopfront_podium(ctx.root_n, 39.0, 43.0, 0.72, ctx.lid + 13)
		_add_entrance_canopy(ctx.root_n, 39.0, 43.0, 0.72, 1.0, _mat_trim_blue, _mat_trim_bronze)
		_add_parapet_roof(ctx.root_n, 39.0, 43.0, 0.72 + p12_h, Vector2.ZERO, _mat_trim_blue, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 37.2, 41.2, 0.72 + p12_h + 0.25, Vector2.ZERO, _mat_trim_light)
		# 裙房屋顶设备（天线桅杆 + 排风管群）
		_add_roof_equipment_kit(ctx.root_n, Vector3(14.0, 0.0, 14.0), 0.72 + p12_h + 0.32, 2, ctx.lid * 5 + 53)
		var m12_h: float = 25.0
		var y12_base: float = 0.72 + p12_h
		# 外凸旗舰蓝玻展厅魔方（深 33u 突出于侧翼之外，四面清晰可见）
		var cube12_ctr: Vector3 = Vector3(0.0, y12_base + m12_h * 0.5, 0.0)
		_add_box(ctx.root_n, Vector3(21.0, m12_h, 33.0), cube12_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 21.2, m12_h, 33.2, cube12_ctr, 6, 9, 0.28, 0.36, _mat_metal_bright)
		_add_horizontal_bands(ctx.root_n, 21.2, m12_h, 33.2, cube12_ctr, 3, 0.34, 0.42, _mat_trim_blue, _mat_trim_bronze)
		# 左右退后纤细洞石翼柱（不遮挡主玻璃魔方）
		for wx12 in [-13.4, 13.4]:
			var w12_ctr: Vector3 = Vector3(wx12, y12_base + (m12_h - 6.0) * 0.5, -2.5)
			_add_box(ctx.root_n, Vector3(5.6, m12_h - 6.0, 20.0), w12_ctr, _mat_stone_tower)
			_add_3d_punched_windows(ctx.root_n, 5.6, m12_h - 6.0, 20.0, w12_ctr, 1, 3, ctx.lid * 19 + int(absf(wx12)), false, 15, 3)
		# 屋顶镂空金属与青金光环天篷框（告别呆板整块平顶盖）
		var r12_y: float = y12_base + m12_h
		_add_parapet_roof(ctx.root_n, 21.0, 33.0, r12_y, Vector2.ZERO, _mat_trim_blue, _mat_roof_slate, "skylight")
		_tbs(ctx.root_n, Vector3(22.4, 0.34, 0.6), Vector3(0.0, r12_y + 1.8, 16.6), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(22.4, 0.34, 0.6), Vector3(0.0, r12_y + 1.8, -16.6), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(0.6, 0.34, 33.6), Vector3(10.8, r12_y + 1.8, 0.0), _mat_led_gold, false)
		_tbs(ctx.root_n, Vector3(0.6, 0.34, 33.6), Vector3(-10.8, r12_y + 1.8, 0.0), _mat_led_gold, false)
		ctx.top_h = r12_y + 4.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.8, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0)])

	elif ctx.lid == 7:
		# ======================================================================
		# 卖场 4：京华科技商厦（Art-Deco 暖砂岩阶梯商业总汇：双层发光橱窗裙房 + 陶土竖肋商业塔 + 屋顶霓虹冠框）
		# ======================================================================
		var p7_h: float = 8.4
		_add_box(ctx.root_n, Vector3(40.0, p7_h, 44.0), Vector3(0.0, 0.72 + p7_h * 0.5, 0.0), _mat_housing_plaster_warm)
		_tbs(ctx.root_n, Vector3(40.4, 4.4, 44.4), Vector3(0.0, 0.72 + 2.3, 0.0), _mat_lobby_glow, false)
		_add_vertical_fins(ctx.root_n, 40.4, p7_h, 44.4, Vector3(0.0, 0.72 + p7_h * 0.5, 0.0), 8, 9, 0.62, 0.40, _mat_trim_bronze)
		_add_shopfront_podium(ctx.root_n, 40.0, 44.0, 0.72, ctx.lid + 7)
		_add_entrance_canopy(ctx.root_n, 40.0, 44.0, 0.72, 1.0, _mat_roof_warm, _mat_led_gold)
		_add_parapet_roof(ctx.root_n, 40.0, 44.0, 0.72 + p7_h, Vector2.ZERO, _mat_roof_warm, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 38.4, 42.4, 0.72 + p7_h + 0.25, Vector2.ZERO, _mat_trim_light)
		# 裙房屋顶设备（楼梯机房 + 双水箱）
		_add_roof_equipment_kit(ctx.root_n, Vector3(0.0, 0.0, 16.0), 0.72 + p7_h + 0.32, 1, ctx.lid * 5 + 47)
		var m7_h: float = 24.5
		var m7_ctr: Vector3 = Vector3(0.0, 0.72 + p7_h + m7_h * 0.5, -2.0)
		_add_box(ctx.root_n, Vector3(26.0, m7_h, 28.0), m7_ctr, _mat_stone_tower)
		_add_vertical_fins(ctx.root_n, 26.0, m7_h, 28.0, m7_ctr, 6, 6, 0.58, 0.46, _mat_roof_warm)
		_add_facade_windows(ctx.root_n, 26.0, m7_h, 28.0, m7_ctr, ctx.lid * 19 + 5, {"fins_x": 6, "fins_z": 6, "style": "warm"})
		var r7_y: float = 0.72 + p7_h + m7_h
		_add_parapet_roof(ctx.root_n, 26.0, 28.0, r7_y, Vector2(0.0, -2.0), _mat_roof_warm, _mat_concrete, "service" if ctx.era_y < 1995 else "garden")
		if ctx.era_y >= 1995:
			# Art-Deco 退台玻璃商业灯冠（1995+ 现代翻新）
			_add_box(ctx.root_n, Vector3(15.0, 5.2, 16.0), Vector3(0.0, r7_y + 2.6, -2.0), _mat_skylight_glass)
			_tbs(ctx.root_n, Vector3(15.8, 0.34, 16.8), Vector3(0.0, r7_y + 5.3, -2.0), _mat_led_gold, false)
			ctx.top_h = r7_y + 6.4
		else:
			_prism(ctx.root_n, Vector3(24.0, 4.0, 26.0), Vector3(0.0, r7_y + 2.0, -2.0), _mat_mall_roof, true)
			ctx.top_h = r7_y + 4.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.5, -2.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0), Vector3(0.0, 0.72, 22.0)])

	elif ctx.lid == 11:
		# ======================================================================
		# 卖场 5：凌云商业广场（开放式双翼精品潮流商业街 + 空中木格栅玻璃观景桥 + 咖啡广场串灯）
		# ======================================================================
		_tbs(ctx.root_n, Vector3(LOT_W - 6.0, 0.22, LOT_D - 6.0), Vector3(0.0, 0.84, 0.0), _mat_trim_light, false)
		var w_a_ctr: Vector3 = Vector3(-11.5, 0.72 + 13.0, -6.0)
		_add_box(ctx.root_n, Vector3(16.0, 26.0, 34.0), w_a_ctr, _mat_housing_plaster_warm)
		_tbs(ctx.root_n, Vector3(16.3, 3.8, 30.0), Vector3(-11.5, 0.72 + 2.0, -6.0), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 16.0, 26.0, 34.0, w_a_ctr, 5, 0.36, 0.40, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 16.0, 26.0, 34.0, w_a_ctr, 3, 5, ctx.lid * 29 + 3, false, 15, 5)
		_add_parapet_roof(ctx.root_n, 16.0, 34.0, 0.72 + 26.0, Vector2(-11.5, -6.0), _mat_trim_bronze, _mat_roof_slate, "service")
		var w_b_ctr: Vector3 = Vector3(12.0, 0.72 + 8.5, 8.0)
		_add_box(ctx.root_n, Vector3(15.5, 17.0, 28.0), w_b_ctr, _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(15.8, 3.8, 24.0), Vector3(12.0, 0.72 + 2.0, 8.0), _mat_lobby_glow, false)
		# 东翼主入口门廊 + 台阶
		_add_entrance_porch(ctx.root_n, Vector3(12.0, 0.0, 22.0), 12.0, 0.72, Vector3(0.0, 0.0, 1.0), _mat_trim_bronze, _mat_trim_bronze)
		_add_horizontal_bands(ctx.root_n, 15.5, 17.0, 28.0, w_b_ctr, 3, 0.34, 0.38, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 15.5, 17.0, 28.0, w_b_ctr, 3, 4, ctx.lid * 29 + 11, false, 15, 3)
		_add_parapet_roof(ctx.root_n, 15.5, 28.0, 0.72 + 17.0, Vector2(12.0, 8.0), _mat_roof_warm, _mat_concrete, "garden")
		# 空中商业连廊观景桥
		_tbs(ctx.root_n, Vector3(10.5, 3.0, 7.6), Vector3(0.2, 11.8, 1.5), _mat_skylight_glass, true)
		_tbs(ctx.root_n, Vector3(10.8, 0.38, 8.0), Vector3(0.2, 13.4, 1.5), _mat_timber, false)
		_tbs(ctx.root_n, Vector3(10.8, 0.34, 8.0), Vector3(0.2, 10.2, 1.5), _mat_trim_bronze, false)
		for kz_b in [-8.0, 4.0]:
			_tbs(ctx.root_n, Vector3(4.2, 2.2, 4.2), Vector3(0.5, 1.85, kz_b), _mat_trim_light, true)
			_tbs(ctx.root_n, Vector3(4.8, 0.35, 4.8), Vector3(0.5, 3.15, kz_b), _mat_awning_mats[int(absf(kz_b)) % _mat_awning_mats.size()], true)
			_sph(ctx.root_n, 0.28, Vector3(0.5, 3.85, kz_b + 2.4), _mat_string_bulb)
		ctx.top_h = 0.72 + 26.0 + 4.0
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-11.5, ctx.top_h + 2.5, -6.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0), Vector3(0.0, 0.72, 22.0)])

func _build_landmark_tower_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 1:
		# ======================================================================
		# 总部 1：海淀创业总部（v3.0 #01 三阶绿植退台总部 -> 1998+/Lv2+ #03 钻石塔冠摩天旗舰塔）
		# ======================================================================
		if not ctx.glass_era and (ctx.era_y < 1995 or ctx.site_level < 2):
			var b1_y: float = 1.5
			_tbs(ctx.root_n, Vector3(42.0, 0.85, 44.0), Vector3(0.0, 1.1, 0.0), _mat_trim_light, true)
			# 一阶：通透双层玻璃裙房 + 浅白挑檐露台 + 生态绿植花带
			var t1_h: float = 9.2
			var t1_ctr: Vector3 = Vector3(0.0, b1_y + t1_h * 0.5, 2.0)
			_add_box(ctx.root_n, Vector3(38.0, t1_h, 36.0), t1_ctr, _mat_stone_tower)
			_tbs(ctx.root_n, Vector3(38.4, 3.8, 36.4), Vector3(0.0, b1_y + 2.0, 2.0), _mat_lobby_glow, false)
			_add_vertical_fins(ctx.root_n, 38.4, t1_h, 36.4, t1_ctr, 8, 8, 0.45, 0.42, _mat_trim_light)
			_add_entrance_canopy(ctx.root_n, 38.0, 36.0, b1_y, 1.0, _mat_hq_gold if ctx.is_owned else _mat_trim_bronze, _mat_trim_light)
			var y1_top: float = b1_y + t1_h
			_tbs(ctx.root_n, Vector3(39.4, 0.48, 37.4), Vector3(0.0, y1_top + 0.18, 2.0), _mat_trim_light, true)
			_add_terrace_planters(ctx.root_n, 36.6, 34.6, y1_top + 0.42, Vector2(0.0, 2.0), _mat_trim_light)
			# 二阶：1984 年代采用暖红砖与青瓦饰带展现中关村院所起步气息，后期切换雪白石材
			var t2_h: float = 11.4
			var t2_ctr: Vector3 = Vector3(-3.0, y1_top + t2_h * 0.5, -3.5)
			_add_box(ctx.root_n, Vector3(26.0, t2_h, 24.0), t2_ctr, _mat_mall_brick if ctx.map_era == 0 else _mat_civic_cream)
			_add_horizontal_bands(ctx.root_n, 26.8, t2_h, 24.8, t2_ctr, 3, 0.44, 0.55, _mat_trim_light, _mat_civic_roof_sage if ctx.map_era == 0 else _mat_trim_bronze)
			_add_facade_windows(ctx.root_n, 26.0, t2_h, 24.0, t2_ctr, ctx.lid * 29 + 3, {"style": "plaster", "fl_h": 3.5, "skip_bottom": 0.8, "skip_top": 0.6, "pitch": 3.4, "lit_pct": 48})
			var y2_top: float = y1_top + t2_h
			_tbs(ctx.root_n, Vector3(27.2, 0.46, 25.2), Vector3(-3.0, y2_top + 0.16, -3.5), _mat_trim_bronze, true)
			_add_terrace_planters(ctx.root_n, 24.6, 22.6, y2_top + 0.40, Vector2(-3.0, -3.5), _mat_trim_light)
			# 三阶：1984 时期与 2.5D 红砖瓦顶总部保持一致（红砖坡顶 + 旗杆），后期升级玻璃冠亭
			var t3_h: float = 7.4 if ctx.map_era == 0 else 8.4
			var t3_ctr: Vector3 = Vector3(-5.0, y2_top + t3_h * 0.5, -6.0)
			_add_box(ctx.root_n, Vector3(16.0, t3_h, 15.0), t3_ctr, _mat_mall_brick if ctx.map_era == 0 else _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 16.2, t3_h, 15.2, t3_ctr, 5, 5, 0.26, 0.34, _mat_civic_cream if ctx.map_era == 0 else _mat_trim_bronze)
			var r1_y: float = y2_top + t3_h
			var c1_crown: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
			_tbs(ctx.root_n, Vector3(17.4, 0.54, 16.4), Vector3(-5.0, r1_y + 0.25, -6.0), c1_crown, true)
			if ctx.map_era == 0:
				_prism(ctx.root_n, Vector3(17.2, 4.4, 16.2), Vector3(-5.0, r1_y + 2.5, -6.0), _mat_mall_roof, true)
			else:
				_tbs(ctx.root_n, Vector3(17.8, 0.18, 16.8), Vector3(-5.0, r1_y + 0.62, -6.0), _mat_led_gold, false)
				_prism(ctx.root_n, Vector3(12.0, 3.6, 11.0), Vector3(-5.0, r1_y + 2.3, -6.0), _mat_trim_light, true)
				_tbs(ctx.root_n, Vector3(9.6, 1.4, 11.2), Vector3(-5.0, r1_y + 1.4, -6.0), _mat_skylight_glass, false)
			_cyl(ctx.root_n, 0.22, 6.8, Vector3(4.5, y2_top + 3.6, 4.5), _mat_hq_gold, false)
			_tbs(ctx.root_n, Vector3(2.8, 1.5, 0.18), Vector3(5.9, y2_top + 6.2, 4.5), _mat_red_flag, false)
			ctx.top_h = r1_y + 5.2
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-5.0, ctx.top_h + 2.2, -6.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(14.0, 0.72, 18.5), Vector3(-20.5, 0.72, 22.5), Vector3(20.5, 0.72, 22.5)])
		else:
			var decade_era1: int = _city_decade_era()
			var era3_h_boost: float = 6.0 if decade_era1 >= 3 else 0.0
			var tw_h: float = clampf(ctx.h_main * (1.06 if ctx.is_hq else 1.02) + era3_h_boost, 54.0, 98.0)
			if not ctx.is_hq:
				tw_h = clampf(54.0 + float(state.office_tier) * 10.0 + era3_h_boost, 54.0, 96.0)
			var base_w: float = 34.0
			var base_d: float = 38.0
			var pod_h_g: float = 6.2
			_tbs(ctx.root_n, Vector3(base_w + 3.2, 1.0, base_d + 3.2), Vector3(0.0, 1.2, 0.0), _mat_trim_light, true)
			var b_y: float = 1.7
			_add_box(ctx.root_n, Vector3(base_w, pod_h_g, base_d), Vector3(0.0, b_y + pod_h_g * 0.5, 0.0), _mat_stone_tower)
			_tbs(ctx.root_n, Vector3(base_w + 0.35, 4.2, base_d + 0.35), Vector3(0.0, b_y + 2.2, 0.0), _mat_lobby_glow, false)
			_add_vertical_fins(ctx.root_n, base_w + 0.2, 5.0, base_d + 0.2, Vector3(0.0, b_y + 2.6, 0.0), 7, 8, 0.82, 0.60, _mat_trim_light)
			_tbs(ctx.root_n, Vector3(base_w + 1.6, 0.52, base_d + 1.6), Vector3(0.0, b_y + pod_h_g, 0.0), _mat_trim_bronze, true)
			_add_terrace_planters(ctx.root_n, base_w - 1.4, base_d - 1.4, b_y + pod_h_g + 0.35, Vector2.ZERO, _mat_trim_light)
			_add_shopfront_podium(ctx.root_n, base_w, base_d, b_y, ctx.lid + 3)
			_add_entrance_canopy(ctx.root_n, base_w, base_d, b_y, 1.0, _mat_trim_bronze, _mat_trim_bronze)
			var low_y0: float = b_y + pod_h_g
			var low_h: float = tw_h * 0.64
			var low_w: float = 25.0
			var low_d: float = 28.0
			var low_ctr: Vector3 = Vector3(0.0, low_y0 + low_h * 0.5, -1.5)
			_add_box(ctx.root_n, Vector3(low_w, low_h, low_d), low_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, low_w, low_h, low_d, low_ctr, 9, 10, 0.28, 0.40, _mat_trim_bronze)
			_add_horizontal_bands(ctx.root_n, low_w, low_h, low_d, low_ctr, 5, 0.34, 0.42, _mat_trim_bronze)
			_add_tower_lattice_wrap(ctx.root_n, low_w, low_h, low_d, low_ctr, _tower_lightshow_mat, 0.42)
			var set_y: float = low_y0 + low_h
			_tbs(ctx.root_n, Vector3(low_w + 1.2, 0.46, low_d + 1.2), Vector3(0.0, set_y + 0.16, -1.5), _mat_trim_bronze, true)
			_tbs(ctx.root_n, Vector3(low_w + 0.72, 0.16, low_d + 0.72), Vector3(0.0, set_y + 0.46, -1.5), _mat_led_gold, false)
			var up_w: float = 19.6
			var up_d: float = 21.8
			var up_h: float = tw_h * 0.28
			var up_ctr: Vector3 = Vector3(0.0, set_y + 0.45 + up_h * 0.5, -1.5)
			_add_box(ctx.root_n, Vector3(up_w, up_h, up_d), up_ctr, _mat_bronze_tower)
			_add_vertical_fins(ctx.root_n, up_w, up_h, up_d, up_ctr, 7, 8, 0.24, 0.34, _mat_trim_bronze)
			_add_tower_lattice_wrap(ctx.root_n, up_w, up_h, up_d, up_ctr, _gold_lattice_upper_mat, 0.36)
			_add_crown_office_windows(ctx.root_n, up_w, up_h, up_d, up_ctr, ctx.lid * 17 + 5)
			var roof_yg: float = set_y + 0.5 + up_h
			var crown_g: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
			_tbs(ctx.root_n, Vector3(up_w + 1.1, 0.55, up_d + 1.1), Vector3(0.0, roof_yg + 0.22, -1.5), crown_g, true)
			_tbs(ctx.root_n, Vector3(up_w + 0.85, 0.24, up_d + 0.85), Vector3(0.0, roof_yg + 0.62, -1.5), _mat_led_gold, false)
			# v3.0 #03 八面切角钻石水晶塔冠 + 香槟金塔尖信标
			var cr_h: float = 14.5
			_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(up_w * 0.96, cr_h, up_d * 0.96), Vector3(0.0, roof_yg + 0.5 + cr_h * 0.5, -1.5), _mat_glass_tower, true)
			_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(up_w * 1.01, 1.4, up_d * 1.01), Vector3(0.0, roof_yg + 1.8, -1.5), _mat_led_gold, false)
			_cyl(ctx.root_n, 0.34, 8.8, Vector3(0.0, roof_yg + cr_h + 4.4, -1.5), _mat_hq_gold, false)
			_sph(ctx.root_n, 0.72, Vector3(0.0, roof_yg + cr_h + 9.0, -1.5), _mat_beacon_red)
			if ctx.map_era >= 2:
				# 2014+ 移动与智算高科旗舰形态：四角香槟金羽翼尖冠 + 顶冠双层青金光带 + 玻璃塔尖 + 裙房光伏阵与低空无人机起降坪
				for sx1 in [-8.8, 8.8]:
					for sz1 in [-9.6, 6.6]:
						_tbs(ctx.root_n, Vector3(0.85, cr_h * 0.96, 0.85), Vector3(sx1, roof_yg + cr_h * 0.54, sz1), _mat_hq_gold, false)
				_tbs(ctx.root_n, Vector3(low_w + 1.5, 0.24, low_d + 1.5), Vector3(0.0, set_y + 0.68, -1.5), _mat_canal_rim, false)
				_tbs(ctx.root_n, Vector3(up_w + 1.35, 0.26, up_d + 1.35), Vector3(0.0, roof_yg + 0.92, -1.5), _mat_canal_rim, false)
				_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(8.4, 8.6, 8.4), Vector3(0.0, roof_yg + cr_h + 2.8, -1.5), _mat_skylight_glass, false)
				_cyl(ctx.root_n, 0.28, 6.2, Vector3(0.0, roof_yg + cr_h + 10.2, -1.5), _mat_canal_rim, false)
				for pv1 in [-10.0, 10.0]:
					_tbs(ctx.root_n, Vector3(6.4, 0.26, 4.2), Vector3(pv1, b_y + pod_h_g + 0.65, 13.5), _mat_solar, false, Vector3(0.18, 0.0, 0.0))
				# 裙房南露台低空无人机协同信标停机环
				_cyl(ctx.root_n, 3.2, 0.16, Vector3(0.0, b_y + pod_h_g + 0.58, 13.8), _mat_dark_iron, false)
				_cyl(ctx.root_n, 3.45, 0.12, Vector3(0.0, b_y + pod_h_g + 0.66, 13.8), _mat_canal_rim, false)
			ctx.top_h = roof_yg + cr_h + (13.2 if ctx.map_era >= 2 else 8.5)
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, -1.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0), Vector3(20.0, 0.72, -23.0)])

	elif ctx.lid == 4:
		# ======================================================================
		# 大厦 2：昆仑实业大厦（早期：Art-Deco 暖砂岩三段阶梯古铜金冠塔 / 1998+：银钢深玻错落双片板式摩天双塔）
		# ======================================================================
		if not ctx.glass_era:
			var p4_h: float = 7.4
			_tbs(ctx.root_n, Vector3(42.0, 0.9, 40.0), Vector3(0.0, 1.15, 0.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(40.0, p4_h, 38.0), Vector3(0.0, 1.6 + p4_h * 0.5, 0.0), _mat_housing_plaster_warm)
			_add_vertical_fins(ctx.root_n, 40.2, p4_h, 38.2, Vector3(0.0, 1.6 + p4_h * 0.5, 0.0), 8, 7, 0.95, 0.72, _mat_trim_bronze)
			_add_entrance_canopy(ctx.root_n, 40.0, 38.0, 1.6, 1.0, _mat_trim_bronze, _mat_trim_bronze)
			_add_parapet_roof(ctx.root_n, 40.0, 38.0, 1.6 + p4_h, Vector2.ZERO, _mat_trim_bronze, _mat_concrete, "none")
			# 中段退台砂岩竖肋塔身 + 左右对称阶梯肩翼（Art-Deco 强烈阶梯轮廓）
			var y4_m: float = 1.6 + p4_h
			var m4_h: float = clampf(ctx.h_main * 0.44, 22.0, 30.0)
			var m4_ctr: Vector3 = Vector3(0.0, y4_m + m4_h * 0.5, -1.5)
			_add_box(ctx.root_n, Vector3(26.0, m4_h, 24.0), m4_ctr, _mat_stone_tower)
			_add_vertical_fins(ctx.root_n, 26.2, m4_h, 24.2, m4_ctr, 6, 6, 0.55, 0.48, _mat_trim_bronze)
			_add_facade_windows(ctx.root_n, 26.0, m4_h, 24.0, m4_ctr, ctx.lid * 31 + 5, {"style": "warm", "fl_h": 3.4, "skip_bottom": 1.0, "skip_top": 1.0, "pitch": 3.6, "lit_pct": 42})
			for sx4 in [-14.2, 14.2]:
				var sh4_h: float = m4_h * 0.58
				_add_box(ctx.root_n, Vector3(6.4, sh4_h, 18.0), Vector3(sx4, y4_m + sh4_h * 0.5, -1.5), _mat_housing_plaster_warm)
				_add_parapet_roof(ctx.root_n, 6.4, 18.0, y4_m + sh4_h, Vector2(sx4, -1.5), _mat_trim_bronze, _mat_roof_slate, "none")
			# 顶段：1984 复古砖石钟楼屋脊 / 1995+ 玻璃灯冠与尖塔针
			var r4_y: float = y4_m + m4_h
			var cr4: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
			_add_parapet_roof(ctx.root_n, 26.0, 24.0, r4_y, Vector2(0.0, -1.5), cr4, _mat_roof_slate, "none")
			_add_box(ctx.root_n, Vector3(15.5, 7.6 if ctx.era_y < 1995 else 9.2, 15.5), Vector3(0.0, r4_y + (3.8 if ctx.era_y < 1995 else 4.6), -1.5), _mat_mall_brick if ctx.era_y < 1995 else _mat_bronze_tower)
			if ctx.era_y < 1995:
				_prism(ctx.root_n, Vector3(16.2, 4.2, 16.2), Vector3(0.0, r4_y + 9.7, -1.5), _mat_civic_roof_sage, true)
				_cyl(ctx.root_n, 0.28, 5.2, Vector3(0.0, r4_y + 14.2, -1.5), _mat_trim_bronze, false)
				ctx.top_h = r4_y + 16.8
			else:
				_tbs(ctx.root_n, Vector3(16.4, 0.55, 16.4), Vector3(0.0, r4_y + 9.4, -1.5), _mat_led_gold, false)
				_add_box(ctx.root_n, Vector3(8.2, 4.4, 8.2), Vector3(0.0, r4_y + 11.8, -1.5), _mat_skylight_glass)
				_cyl(ctx.root_n, 0.36, 7.6, Vector3(0.0, r4_y + 17.6, -1.5), _mat_hq_gold, false)
				ctx.top_h = r4_y + 20.5
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.5, -1.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0)])
		else:
			# 现代银钢深玻错落双片板式摩天双塔 + 空中连桥大堂
			var p4m_h: float = 6.4
			_add_box(ctx.root_n, Vector3(38.0, p4m_h, 42.0), Vector3(0.0, 0.72 + p4m_h * 0.5, 0.0), _mat_stone_tower)
			_tbs(ctx.root_n, Vector3(38.4, 3.8, 42.4), Vector3(0.0, 0.72 + 2.0, 0.0), _mat_lobby_glow, false)
			_add_vertical_fins(ctx.root_n, 38.4, 5.2, 42.4, Vector3(0.0, 0.72 + 2.8, 0.0), 8, 9, 0.65, 0.45, _mat_metal_bright)
			_add_parapet_roof(ctx.root_n, 38.0, 42.0, 0.72 + p4m_h, Vector2.ZERO, _mat_metal_bright, _mat_roof_slate, "none")
			# 裙房屋顶设备（空调外机 + 排风管 + 天线）与主入口门廊台阶
			_add_roof_equipment_kit(ctx.root_n, Vector3(0.0, 0.0, 18.5), 0.72 + p4m_h + 0.32, 2, ctx.lid * 5 + 1)
			_add_entrance_porch(ctx.root_n, Vector3(0.0, 0.0, 21.0), 13.0, 0.72, Vector3(0.0, 0.0, 1.0), _mat_trim_bronze, _mat_trim_bronze)
			var b4a_h: float = clampf(ctx.h_main * 0.96, 56.0, 86.0)
			var b4a_ctr: Vector3 = Vector3(-9.2, 0.72 + p4m_h + b4a_h * 0.5, -4.5)
			_add_box(ctx.root_n, Vector3(14.0, b4a_h, 24.0), b4a_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 14.0, b4a_h, 24.0, b4a_ctr, 6, 10, 0.30, 0.42, _mat_metal_bright)
			_add_horizontal_bands(ctx.root_n, 14.0, b4a_h, 24.0, b4a_ctr, 5, 0.34, 0.42, _mat_dark_iron)
			_add_tower_lattice_wrap(ctx.root_n, 14.0, b4a_h, 24.0, b4a_ctr, _blue_lattice_mat, 0.40)
			var r4a: float = 0.72 + p4m_h + b4a_h
			var cr4m: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_metal_bright)
			_add_parapet_roof(ctx.root_n, 14.0, 24.0, r4a, Vector2(-9.2, -4.5), cr4m, _mat_roof_slate, "helipad")
			_tbs(ctx.root_n, Vector3(14.6, 4.2, 1.2), Vector3(-9.2, r4a + 2.1, -16.0), cr4m, false)
			var b4b_h: float = b4a_h * 0.76
			var b4b_ctr: Vector3 = Vector3(9.4, 0.72 + p4m_h + b4b_h * 0.5, 5.5)
			_add_box(ctx.root_n, Vector3(13.6, b4b_h, 21.0), b4b_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 13.6, b4b_h, 21.0, b4b_ctr, 6, 9, 0.28, 0.38, _mat_metal_bright)
			_add_tower_lattice_wrap(ctx.root_n, 13.6, b4b_h, 21.0, b4b_ctr, _blue_lattice_mat, 0.38)
			var r4b: float = 0.72 + p4m_h + b4b_h
			_add_parapet_roof(ctx.root_n, 13.6, 21.0, r4b, Vector2(9.4, 5.5), cr4m, _mat_roof_slate, "garden")
			# 空中双层云端连桥大堂 + 香槟金结构框
			var sl4_y: float = 0.72 + p4m_h + b4b_h * 0.64
			_tbs(ctx.root_n, Vector3(11.6, 5.2, 9.6), Vector3(0.0, sl4_y, 0.5), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(12.2, 0.52, 10.2), Vector3(0.0, sl4_y + 2.75, 0.5), _mat_trim_bronze, true)
			_tbs(ctx.root_n, Vector3(12.2, 0.52, 10.2), Vector3(0.0, sl4_y - 2.75, 0.5), _mat_trim_bronze, true)
			_tbs(ctx.root_n, Vector3(12.4, 0.18, 10.4), Vector3(0.0, sl4_y, 0.5), _mat_led_gold, false)
			_prism(ctx.root_n, Vector3(14.0, 6.2, 24.0), Vector3(-9.2, r4a + 3.2, -4.5), _mat_glass_tower, false)
			if ctx.map_era >= 2:
				# 2014+ 未来双塔加挂上层青金玻璃云廊 + 塔冠双光带 + 玻璃塔尖 + 塔顶光伏矩阵
				var sl4_hi: float = 0.72 + p4m_h + b4b_h * 0.90
				_tbs(ctx.root_n, Vector3(11.4, 3.6, 7.6), Vector3(0.0, sl4_hi, 0.5), _mat_skylight_glass, true)
				_tbs(ctx.root_n, Vector3(12.0, 0.24, 8.2), Vector3(0.0, sl4_hi + 1.95, 0.5), _mat_canal_rim, false)
				_tbs(ctx.root_n, Vector3(14.8, 0.28, 24.8), Vector3(-9.2, r4a + 0.52, -4.5), _mat_canal_rim, false)
				_tbs(ctx.root_n, Vector3(14.4, 0.24, 21.8), Vector3(9.4, r4b + 0.48, 5.5), _mat_led_gold, false)
				_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(9.6, 7.8, 12.6), Vector3(-9.2, r4a + 7.2, -4.5), _mat_skylight_glass, false)
				_cyl(ctx.root_n, 0.26, 7.4, Vector3(-9.2, r4a + 14.0, -4.5), _mat_metal_bright, false)
				_sph(ctx.root_n, 0.58, Vector3(-9.2, r4a + 17.8, -4.5), _mat_beacon_red)
				for pv4z in [-4.5, 1.5, 7.5]:
					_tbs(ctx.root_n, Vector3(7.6, 0.26, 3.6), Vector3(9.4, r4b + 0.62, 5.5 + pv4z), _mat_solar, false, Vector3(0.16, 0.0, 0.0))
			ctx.top_h = r4a + (15.5 if ctx.map_era >= 2 else 7.2)
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-4.0, ctx.top_h + 2.4, -4.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0), Vector3(20.0, 0.72, 23.0)])

	elif ctx.lid == 3:
		# ======================================================================
		# 科研 1：燕园智研大厦（早期：学府青檐三翼合院科研馆+巨型洁白天象天文穹顶 / 1998+：深钴蓝主塔+唯一青碧实验翼楼+雷达球穹）
		# ======================================================================
		if not ctx.glass_era:
			_add_courtyard_wall(ctx.root_n, LOT_W - 4.0, LOT_D - 4.0, 0.72)
			_tbs(ctx.root_n, Vector3(18.0, 0.20, 14.0), Vector3(0.0, 0.82, 15.0), _mat_pitch_green, false)
			var e3_h: float = 16.5
			var e3_ctr: Vector3 = Vector3(0.0, 1.5 + e3_h * 0.5, -7.0)
			_tbs(ctx.root_n, Vector3(38.0, 0.85, 24.0), Vector3(0.0, 1.1, -7.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(36.0, e3_h, 21.0), e3_ctr, _mat_civic_cream)
			_add_horizontal_bands(ctx.root_n, 36.4, e3_h, 21.4, e3_ctr, 3, 0.45, 0.55, _mat_civic_roof_sage)
			_add_facade_windows(ctx.root_n, 36.0, e3_h, 21.0, e3_ctr, ctx.lid * 37 + 1, {"style": "plaster", "fl_h": 3.8, "skip_bottom": 3.4, "skip_top": 0.6, "pitch": 3.5, "lit_pct": 44})
			# 左右前伸对称低翼学府合院（宽大低矮校园轮廓，彻底区别于高瘦塔楼）
			for wx3 in [-14.0, 14.0]:
				var w3_h: float = 11.2
				var w3_ctr: Vector3 = Vector3(wx3, 1.5 + w3_h * 0.5, 11.0)
				_add_box(ctx.root_n, Vector3(10.0, w3_h, 18.0), w3_ctr, _mat_civic_cream)
				_add_3d_punched_windows(ctx.root_n, 10.0, w3_h, 18.0, w3_ctr, 2, 3, ctx.lid * 37 + int(absf(wx3)), false, 15, 2)
				_add_parapet_roof(ctx.root_n, 10.0, 18.0, 1.5 + w3_h, Vector2(wx3, 11.0), _mat_civic_roof_sage, _mat_roof_slate, "none")
			_add_entrance_canopy(ctx.root_n, 16.0, 21.0, 1.5, 1.0, _mat_civic_roof_sage, _mat_trim_light)
			var r3_e: float = 1.5 + e3_h
			_add_parapet_roof(ctx.root_n, 36.0, 21.0, r3_e, Vector2(0.0, -7.0), _mat_civic_roof_sage, _mat_civic_roof_sage, "none")
			# 巨型标志性学府天文圆穹顶 + 深铁观星缝环
			_cyl(ctx.root_n, 8.2, 4.2, Vector3(0.0, r3_e + 2.1, -7.0), _mat_trim_light, true)
			_cyl(ctx.root_n, 8.6, 0.48, Vector3(0.0, r3_e + 4.3, -7.0), _mat_civic_roof_sage, false)
			_sph(ctx.root_n, 7.8, Vector3(0.0, r3_e + 5.0, -7.0), _mat_sign_panel)
			_tbs(ctx.root_n, Vector3(1.4, 8.2, 16.0), Vector3(0.0, r3_e + 8.6, -7.0), _mat_dark_iron, false)
			ctx.top_h = r3_e + 13.5
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.0, -7.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-6.0, 0.72, 16.0), Vector3(6.0, 0.72, 16.0), Vector3(-20.0, 0.72, -22.0), Vector3(20.0, 0.72, -22.0)])
		else:
			# v3.0 #09 环形 AI 未来总部园区（24 段中空玻璃大圆环 + 雪白挑檐环圈 + 中央绿洲镜面水景庭院 + 悬空青金数据光环）
			var ring_d: float = 44.0
			var ring_h: float = 14.5
			var ring_y: float = 0.72 + ring_h * 0.5
			_batch_mesh(ctx.root_n, _mesh_ring_campus, Vector3(ring_d, ring_h, ring_d), Vector3(0.0, ring_y, 0.0), _mat_glass_tower, true)
			# 三层雪白雕塑环带与挑檐遮阳翼（赋予苹果公园/未来智研环式建筑层次）
			for ry_f in [0.72 + 4.8, 0.72 + 9.6, 0.72 + ring_h + 0.25]:
				_batch_mesh(ctx.root_n, _mesh_ring_campus, Vector3(ring_d + 1.6, 0.62, ring_d + 1.6), Vector3(0.0, ry_f, 0.0), _mat_trim_light, false)
			_batch_mesh(ctx.root_n, _mesh_ring_campus, Vector3(ring_d + 2.0, 0.24, ring_d + 2.0), Vector3(0.0, 0.72 + ring_h + 0.68, 0.0), _mat_hq_gold if ctx.is_owned else _mat_canal_rim, false)
			# 中央生态庭院草坪 + 圆形碧蓝镜面水池 + 核心量子晶柱
			_cyl(ctx.root_n, 13.0, 0.34, Vector3(0.0, 0.90, 0.0), _mat_pitch_green, false)
			_cyl(ctx.root_n, 7.6, 0.44, Vector3(0.0, 1.02, 0.0), _mat_skylight_glass, false)
			_cyl(ctx.root_n, 8.1, 0.26, Vector3(0.0, 1.05, 0.0), _mat_trim_light, false)
			_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(5.2, 8.5, 5.2), Vector3(0.0, 5.4, 0.0), _mat_canal_rim, false)
			# 南侧玻璃入园门厅连廊
			_tbs(ctx.root_n, Vector3(11.0, 4.6, 8.5), Vector3(0.0, 0.72 + 2.3, 22.0), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(12.2, 0.46, 9.4), Vector3(0.0, 0.72 + 4.8, 22.0), _mat_trim_light, true)
			_tbs(ctx.root_n, Vector3(12.4, 0.18, 9.6), Vector3(0.0, 0.72 + 5.1, 22.0), _mat_led_gold, false)
			# 屋顶环形光伏阵 + 旋转数据天线核
			for sa_i in range(8):
				var sang: float = float(sa_i) * TAU / 8.0
				_tbs(ctx.root_n, Vector3(5.2, 0.24, 3.4), Vector3(cos(sang) * 18.0, 0.72 + ring_h + 1.05, sin(sang) * 18.0), _mat_solar, false, Vector3(0.18, -sang, 0.0))
			if ctx.map_era >= 2:
				# 2014+ 智算中枢升级：中央跃升玻璃晶塔尖 + 高空青金数据光环 + 无人机起降环台
				_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(8.6, 15.6, 8.6), Vector3(0.0, 12.2, 0.0), _mat_skylight_glass, false)
				_cyl(ctx.root_n, 9.8, 0.28, Vector3(0.0, 0.72 + ring_h + 2.4, 0.0), _mat_canal_rim, false)
				_cyl(ctx.root_n, 0.30, 8.0, Vector3(0.0, 23.6, 0.0), _mat_hq_gold, false)
				_sph(ctx.root_n, 0.62, Vector3(0.0, 27.8, 0.0), _mat_beacon_red)
				ctx.top_h = 28.0
			else:
				ctx.top_h = 0.72 + ring_h + 4.2
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 3.2, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(21.0, 0.72, -23.0), Vector3(-21.0, 0.72, -23.0), Vector3(-21.0, 0.72, 23.0), Vector3(21.0, 0.72, 23.0), Vector3(-9.5, 1.0, 4.5), Vector3(9.5, 1.0, -4.5)])

	elif ctx.lid == 9:
		# ======================================================================
		# 科研 2：学院路创新中心（早期：薄荷青石材悬挑实验室+深蓝玻璃报告厅+双卫星天线与银塔 / 1998+：错落双子蓝玻尖塔+光伏阵）
		# ======================================================================
		if not ctx.glass_era:
			var m9_h: float = 21.2
			var m9_ctr: Vector3 = Vector3(-5.0, 1.4 + m9_h * 0.5, -7.5)
			_tbs(ctx.root_n, Vector3(36.0, 0.75, 26.0), Vector3(-5.0, 1.05, -7.5), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(33.0, m9_h, 22.0), m9_ctr, _mat_mint_stone)
			# 标志性深出挑水平蓝银遮阳百叶带
			_add_horizontal_bands(ctx.root_n, 33.8, m9_h, 22.8, m9_ctr, 6, 0.44, 0.92, _mat_trim_blue, _mat_metal_bright)
			_add_facade_windows(ctx.root_n, 33.0, m9_h, 22.0, m9_ctr, ctx.lid * 43 + 3, {"style": "factory", "fl_h": 3.4, "skip_bottom": 3.4, "skip_top": 0.4, "pitch": 3.2, "lit_pct": 50})
			_add_parapet_roof(ctx.root_n, 33.0, 22.0, 1.4 + m9_h, Vector2(-5.0, -7.5), _mat_trim_blue, _mat_roof_slate, "none")
			# 东南悬挑深蓝玻璃阶梯学术报告厅（底层架空银柱）
			for spx9 in [3.0, 16.0]:
				for spz9 in [9.5, 20.5]:
					_cyl(ctx.root_n, 0.85, 3.6, Vector3(spx9, 2.5, spz9), _mat_metal_bright, true)
			var l9_ctr: Vector3 = Vector3(9.5, 9.6, 15.0)
			_add_box(ctx.root_n, Vector3(21.0, 10.6, 16.0), l9_ctr, _mat_mall_brick if ctx.era_y < 1995 else _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 21.2, 10.6, 16.2, l9_ctr, 6, 4, 0.36, 0.36, _mat_civic_cream if ctx.era_y < 1995 else _mat_metal_bright)
			if ctx.era_y >= 1995:
				_tbs(ctx.root_n, Vector3(21.8, 0.36, 16.8), Vector3(9.5, 15.0, 15.0), _mat_canal_rim, false)
			_add_parapet_roof(ctx.root_n, 21.0, 16.0, 15.0, Vector2(9.5, 15.0), _mat_civic_roof_sage if ctx.era_y < 1995 else _mat_metal_bright, _mat_roof_slate, "none")
			# 屋顶双卫星通信碟阵 + 高耸银色微波通信桅杆
			for dx9 in [-11.5, 1.5]:
				_cyl(ctx.root_n, 0.36, 4.0, Vector3(dx9, 1.4 + m9_h + 2.0, -7.5), _mat_metal_bright, false)
				_cyl(ctx.root_n, 2.6, 0.36, Vector3(dx9, 1.4 + m9_h + 4.3, -7.5), _mat_sign_panel, false, Vector3(0.5, 0.35, 0.0))
			_cyl(ctx.root_n, 0.42, 11.5, Vector3(-5.0, 1.4 + m9_h + 5.8, -12.5), _mat_metal_bright, false)
			_tbs(ctx.root_n, Vector3(0.62, 0.62, 0.62), Vector3(-5.0, 1.4 + m9_h + 11.8, -12.5), _mat_beacon_red, false)
			ctx.top_h = 1.4 + m9_h + 12.0
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-5.0, ctx.top_h + 2.2, -7.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-19.0, 0.72, 20.0), Vector3(-9.0, 0.72, 22.0), Vector3(20.0, 0.72, -21.0)])
		else:
			var pod9_h: float = 6.2
			_add_box(ctx.root_n, Vector3(38.0, pod9_h, 42.0), Vector3(0.0, 0.72 + pod9_h * 0.5, 0.0), _mat_civic_cream)
			_add_horizontal_bands(ctx.root_n, 38.0, pod9_h, 42.0, Vector3(0.0, 0.72 + pod9_h * 0.5, 0.0), 1, 0.40, 0.46, _mat_trim_light)
			# 玻璃幕墙基座带（反光玻璃 + 银白竖梃）：与砖石楼石材基座形成明确材质分野
			_add_facade_base_band(ctx.root_n, Vector3(0.0, 0.0, 0.0), 38.0, 42.0, 0.72, 2.8, true, 15)
			_add_parapet_roof(ctx.root_n, 38.0, 42.0, 0.72 + pod9_h, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
			_add_terrace_planters(ctx.root_n, 36.2, 40.2, 0.72 + pod9_h + 0.25, Vector2.ZERO, _mat_trim_light)
			_add_entrance_canopy(ctx.root_n, 38.0, 42.0, 0.72, 1.0, _mat_skylight_glass, _mat_trim_blue)
			_add_roof_equipment_kit(ctx.root_n, Vector3(-8.0, 0.0, 10.0), 0.72 + pod9_h + 0.32, 0, ctx.lid * 5 + 2)
			var sh1_h: float = clampf(ctx.h_main * 0.90 + (6.0 if ctx.map_era >= 2 else 0.0), 52.0, 84.0)
			var sh1_ctr: Vector3 = Vector3(-7.0, 0.72 + pod9_h + sh1_h * 0.5, -5.0)
			_add_box(ctx.root_n, Vector3(19.0, sh1_h, 21.0), sh1_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 19.0, sh1_h, 21.0, sh1_ctr, 10, 11, 0.22, 0.38, _mat_trim_blue)
			_add_horizontal_bands(ctx.root_n, 19.0, sh1_h, 21.0, sh1_ctr, 4, 0.38, 0.42, _mat_metal_bright)
			_add_tower_lattice_wrap(ctx.root_n, 19.0, sh1_h, 21.0, sh1_ctr, _blue_lattice_mat, 0.42)
			var sh1_roof: float = 0.72 + pod9_h + sh1_h
			_add_parapet_roof(ctx.root_n, 19.0, 21.0, sh1_roof, Vector2(sh1_ctr.x, sh1_ctr.z), _mat_metal_bright, _mat_roof_slate, "service")
			_add_box(ctx.root_n, Vector3(12.5, 8.5, 13.5), Vector3(sh1_ctr.x, sh1_roof + 4.25, sh1_ctr.z), _mat_glass_tower)
			if ctx.map_era >= 2:
				_tbs(ctx.root_n, Vector3(19.8, 0.28, 21.8), Vector3(sh1_ctr.x, sh1_roof + 0.52, sh1_ctr.z), _mat_canal_rim, false)
				_tbs(ctx.root_n, Vector3(13.2, 0.24, 14.2), Vector3(sh1_ctr.x, sh1_roof + 8.65, sh1_ctr.z), _mat_led_gold, false)
				_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(10.2, 7.6, 10.8), Vector3(sh1_ctr.x, sh1_roof + 12.2, sh1_ctr.z), _mat_skylight_glass, false)
				_cyl(ctx.root_n, 0.30, 8.8, Vector3(sh1_ctr.x, sh1_roof + 19.8, sh1_ctr.z), _mat_canal_rim, false)
				_tbs(ctx.root_n, Vector3(0.62, 0.62, 0.62), Vector3(sh1_ctr.x, sh1_roof + 24.4, sh1_ctr.z), _mat_beacon_red, false)
			else:
				_cyl(ctx.root_n, 0.32, 9.5, Vector3(sh1_ctr.x, sh1_roof + 13.0, sh1_ctr.z), _mat_metal_bright, false)
				_tbs(ctx.root_n, Vector3(0.55, 0.55, 0.55), Vector3(sh1_ctr.x, sh1_roof + 18.0, sh1_ctr.z), _mat_beacon_red, false)
			var sh2_h: float = sh1_h * 0.62
			var sh2_ctr: Vector3 = Vector3(9.5, 0.72 + pod9_h + sh2_h * 0.5, 7.5)
			_add_box(ctx.root_n, Vector3(15.5, sh2_h, 18.0), sh2_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 15.5, sh2_h, 18.0, sh2_ctr, 8, 9, 0.22, 0.34, _mat_trim_blue)
			_add_tower_lattice_wrap(ctx.root_n, 15.5, sh2_h, 18.0, sh2_ctr, _blue_lattice_mat, 0.38)
			_add_parapet_roof(ctx.root_n, 15.5, 18.0, 0.72 + pod9_h + sh2_h, Vector2(sh2_ctr.x, sh2_ctr.z), _mat_trim_blue, _mat_roof_slate, "garden")
			var sh2_roof: float = 0.72 + pod9_h + sh2_h
			for pv_i in range(-1, 2):
				_tbs(ctx.root_n, Vector3(3.2, 0.24, 9.6), Vector3(sh2_ctr.x + float(pv_i) * 4.0, sh2_roof + 1.0, sh2_ctr.z), _mat_solar, false, Vector3(0.0, 0.0, 0.26))
			var br2_y: float = 0.72 + pod9_h + sh2_h * 0.68
			_tbs(ctx.root_n, Vector3(9.5, 3.2, 5.2), Vector3(1.5, br2_y, 1.5), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(9.8, 0.42, 5.6), Vector3(1.5, br2_y - 1.7, 1.5), _mat_metal_bright, true)
			_tbs(ctx.root_n, Vector3(9.8, 0.42, 5.6), Vector3(1.5, br2_y + 1.7, 1.5), _mat_metal_bright, true)
			if ctx.map_era >= 2:
				_tbs(ctx.root_n, Vector3(10.0, 0.20, 5.8), Vector3(1.5, br2_y, 1.5), _mat_canal_rim, false)
			ctx.top_h = sh1_roof + (20.5 if ctx.map_era >= 2 else 14.5)
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(sh1_ctr.x, sh1_roof + (16.5 if ctx.map_era >= 2 else 12.0), sh1_ctr.z), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(19.5, 0.72, -21.0), Vector3(-19.5, 0.72, 21.0), Vector3(19.5, 0.72, 21.0)])

func _build_landmark_factory_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 2 or (ctx.is_custom_dev and ctx.role == "factory" and ctx.lid % 2 == 0):
		# ======================================================================
		# 工厂 1：西郊微电子工场（经典 5 跨锯齿北光天窗厂房 + 3 联卸货月台 + 双银储罐 + 红白烟囱）
		# ======================================================================
		_add_courtyard_wall(ctx.root_n, LOT_W - 4.0, LOT_D - 4.0, 0.72)
		_add_box(ctx.root_n, Vector3(41.0, 10.2, 31.0), Vector3(0.0, 5.82, -8.0), _mat_factory_wall)
		_add_vertical_fins(ctx.root_n, 41.0, 10.2, 31.0, Vector3(0.0, 5.82, -8.0), 6, 5, 0.44, 0.38, _mat_metal_bright)
		_add_facade_windows(ctx.root_n, 41.0, 10.2, 31.0, Vector3(0.0, 5.82, -8.0), ctx.lid * 19 + 9, {"style": "factory", "fins_x": 6, "fins_z": 5, "skip_bottom": 5.6, "skip_top": 0.9, "fl_h": 3.4, "bands": false, "lit_pct": 52})
		for si in range(-2, 3):
			var sx_f: float = float(si) * 7.8
			# v3.0 #10 雕塑级棱柱锯齿北光天窗（替代旧倾斜扁盒，立体三角洁净屋顶轮廓）
			_prism(ctx.root_n, Vector3(7.6, 3.4, 30.8), Vector3(sx_f, 12.6, -8.0), _mat_trim_light, true)
			_tbs(ctx.root_n, Vector3(0.42, 2.7, 30.2), Vector3(sx_f + 3.48, 12.25, -8.0), _mat_skylight_glass, false)
			_tbs(ctx.root_n, Vector3(0.28, 0.24, 30.8), Vector3(sx_f, 14.35, -8.0), _mat_trim_blue, false)
			_cyl(ctx.root_n, 0.62, 1.05, Vector3(sx_f - 1.6, 13.8, -14.0), _mat_metal_bright, false)
			_cyl(ctx.root_n, 0.62, 1.05, Vector3(sx_f - 1.6, 13.8, -2.0), _mat_metal_bright, false)
		_tbs(ctx.root_n, Vector3(19.5, 1.05, 3.2), Vector3(-4.0, 1.25, 9.2), _mat_concrete, true)
		_tbs(ctx.root_n, Vector3(19.7, 0.30, 0.32), Vector3(-4.0, 1.72, 10.8), _mat_safety_yellow, false)
		_tbs(ctx.root_n, Vector3(19.0, 0.45, 4.4), Vector3(-4.0, 5.4, 9.8), _mat_metal_bright, true)
		for bi_d in range(-1, 2):
			var dx_b: float = -4.0 + float(bi_d) * 6.0
			_tbs(ctx.root_n, Vector3(4.4, 3.4, 0.35), Vector3(dx_b, 3.5, 7.65), _mat_dark_iron, false)
			for rib_y in [2.3, 3.1, 3.9, 4.7]:
				_tbs(ctx.root_n, Vector3(4.1, 0.14, 0.42), Vector3(dx_b, rib_y, 7.72), _mat_metal_bright, false)
		var anx_ctr: Vector3 = Vector3(-8.0, 8.2, 17.5)
		_add_box(ctx.root_n, Vector3(25.0, 14.8, 14.5), anx_ctr, _mat_civic_cream)
		_add_horizontal_bands(ctx.root_n, 25.0, 14.8, 14.5, anx_ctr, 3, 0.42, 0.44, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 25.0, 14.8, 14.5, anx_ctr, 4, 2, ctx.lid * 17 + 3, false, 15, 3)
		_add_entrance_porch(ctx.root_n, Vector3(-8.0, 0.0, 24.75), 9.0, 0.72, Vector3(0.0, 0.0, 1.0), _mat_roof_warm, _mat_metal_bright)
		_add_parapet_roof(ctx.root_n, 25.0, 14.5, 15.6, Vector2(-8.0, 17.5), _mat_roof_warm, _mat_roof_slate, "service")
		for silo in [{"x": 12.8, "r": 2.9, "h": 11.0}, {"x": 18.8, "r": 2.5, "h": 9.4}]:
			var sx_s: float = float(silo["x"])
			var sr_s: float = float(silo["r"])
			var sh_s: float = float(silo["h"])
			_cyl(ctx.root_n, sr_s, sh_s, Vector3(sx_s, 0.72 + sh_s * 0.5, 17.2), _mat_metal_bright, true)
			_sph(ctx.root_n, sr_s * 0.96, Vector3(sx_s, 0.72 + sh_s, 17.2), _mat_trim_light)
			_cyl(ctx.root_n, sr_s + 0.32, 0.30, Vector3(sx_s, 0.72 + sh_s * 0.65, 17.2), _mat_dark_iron, false)
		_tbs(ctx.root_n, Vector3(7.6, 0.85, 1.05), Vector3(15.8, 9.2, 17.2), _mat_trim_bronze, true)
		_cyl(ctx.root_n, 1.7, 21.0, Vector3(17.8, 11.2, 9.6), _mat_concrete, true)
		_cyl(ctx.root_n, 1.88, 1.4, Vector3(17.8, 16.5, 9.6), _mat_rival_red, false)
		_tbs(ctx.root_n, Vector3(0.62, 0.62, 0.62), Vector3(17.8, 22.1, 9.6), _mat_beacon_red, false)
		_scatter_lot_trees(ctx.root_n, [Vector3(-21.0, 0.72, 22.0), Vector3(21.0, 0.72, 23.0)])
		if ctx.is_owned and ctx.role == "factory" and state != null and state.factory_yield_level >= 2:
			_add_factory_cleanroom_rooftop(ctx, state.factory_yield_level, true)
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-5.0, 21.0, 10.0), ctx.is_owned, not ctx.rival_name.is_empty())
		ctx.top_h = 22.5

	elif ctx.lid in [13, 25] or (ctx.is_custom_dev and ctx.role == "factory") or ctx.role == "factory":
		# ======================================================================
		# 工厂 2：永丰精密制造园（全新现代洁净室芯片/精密制造园区：银白洁净主厂房 + 光伏顶棚 + 3联冷却塔 + 高架银色管廊 + 蓝玻中控楼）
		# ======================================================================
		_add_courtyard_wall(ctx.root_n, LOT_W - 4.0, LOT_D - 4.0, 0.72)
		var fab_ctr: Vector3 = Vector3(0.0, 0.72 + 6.2, -9.5)
		_add_box(ctx.root_n, Vector3(42.0, 12.4, 26.0), fab_ctr, _mat_civic_cream)
		_add_vertical_fins(ctx.root_n, 42.2, 12.4, 26.2, fab_ctr, 9, 5, 0.45, 0.42, _mat_trim_blue)
		_add_horizontal_bands(ctx.root_n, 42.2, 12.4, 26.2, fab_ctr, 2, 0.42, 0.46, _mat_metal_bright)
		_add_parapet_roof(ctx.root_n, 42.0, 26.0, 13.12, Vector2(0.0, -9.5), _mat_trim_blue, _mat_roof_slate, "none")
		# 屋顶光伏发电阵 + 3 联洁净室银色冷却塔
		for pv13 in range(-3, 2):
			_tbs(ctx.root_n, Vector3(4.2, 0.24, 15.0), Vector3(float(pv13) * 5.2 - 3.0, 14.0, -9.5), _mat_solar, false, Vector3(0.0, 0.0, 0.22))
		for ct13 in [-16.0, -9.5, -3.0]:
			_cyl(ctx.root_n, 2.3, 4.4, Vector3(15.5, 15.3, ct13), _mat_metal_bright, true)
			_cyl(ctx.root_n, 2.45, 0.4, Vector3(15.5, 17.6, ct13), _mat_dark_iron, false)
		# 南侧蓝玻研发中控楼
		var ctl13_ctr: Vector3 = Vector3(6.0, 0.72 + 5.8, 16.0)
		_add_box(ctx.root_n, Vector3(26.0, 11.6, 13.0), ctl13_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 26.2, 11.6, 13.2, ctl13_ctr, 7, 3, 0.28, 0.34, _mat_metal_bright)
		_add_parapet_roof(ctx.root_n, 26.0, 13.0, 12.32, Vector2(6.0, 16.0), _mat_metal_bright, _mat_roof_slate, "none")
		# 南侧中控楼主入口门廊 + 台阶
		_add_entrance_porch(ctx.root_n, Vector3(6.0, 0.0, 22.5), 12.0, 0.72, Vector3(0.0, 0.0, 1.0), _mat_trim_blue, _mat_trim_bronze)
		# 主厂房屋顶设备（天线桅杆 + 排风管群）
		_add_roof_equipment_kit(ctx.root_n, Vector3(10.0, 0.0, -19.0), 13.12 + 0.32, 2, ctx.lid * 5 + 61)
		# 高架银色工艺管廊连桥 + 白色球形液氮储罐
		_tbs(ctx.root_n, Vector3(3.2, 2.4, 15.0), Vector3(4.0, 9.0, 4.5), _mat_metal_bright, true)
		_tbs(ctx.root_n, Vector3(3.5, 0.32, 15.2), Vector3(4.0, 10.35, 4.5), _mat_canal_rim, false)
		_cyl(ctx.root_n, 1.2, 3.6, Vector3(-14.5, 2.5, 15.5), _mat_dark_iron, false)
		_sph(ctx.root_n, 4.4, Vector3(-14.5, 6.8, 15.5), _mat_sign_panel)
		_cyl(ctx.root_n, 4.6, 0.32, Vector3(-14.5, 6.8, 15.5), _mat_dark_iron, false)
		_scatter_lot_trees(ctx.root_n, [Vector3(-21.0, 0.72, 22.0), Vector3(21.0, 0.72, 23.0)])
		if ctx.is_owned and ctx.role == "factory" and state != null and state.factory_yield_level >= 2:
			_add_factory_cleanroom_rooftop(ctx, state.factory_yield_level, false)
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, 19.5, -5.0), ctx.is_owned, not ctx.rival_name.is_empty())
		ctx.top_h = 19.8


func _add_factory_cleanroom_rooftop(ctx: LandmarkBuildContext, yield_lv: int, sawtooth_hall: bool) -> void:
	# Lv2+ 洁净室屋顶百叶与蓝银质检天窗（严格复用既有 _unit_box_mesh 与 _mat_solar / _mat_trim_blue 批处理，零新增 MultiMesh 批次）
	var base_pos: Vector3 = Vector3(0.0, 14.35, -8.0) if sawtooth_hall else Vector3(6.0, 12.35, 16.0)
	var span_w: float = 18.0 if sawtooth_hall else 16.0
	var span_d: float = 6.2 if sawtooth_hall else 7.4
	_tbs(ctx.root_n, Vector3(span_w, 0.42, span_d), base_pos + Vector3(0.0, 0.21, 0.0), _mat_metal_bright, true)
	_tbs(ctx.root_n, Vector3(span_w - 1.6, 1.35, span_d - 1.4), base_pos + Vector3(0.0, 1.05, 0.0), _mat_skylight_glass, true)
	_tbs(ctx.root_n, Vector3(span_w + 0.5, 0.28, span_d + 0.5), base_pos + Vector3(0.0, 1.82, 0.0), _mat_trim_blue, true)
	for li in range(-2, 3):
		var lx: float = float(li) * (span_w * 0.17)
		_tbs(ctx.root_n, Vector3(1.6, 0.20, span_d - 1.6), base_pos + Vector3(lx, 2.15, 0.0), _mat_solar, false, Vector3(0.0, 0.0, 0.24))
		_tbs(ctx.root_n, Vector3(0.28, 0.48, span_d + 0.2), base_pos + Vector3(lx, 2.02, 0.0), _mat_trim_blue, false)
	if yield_lv >= 3:
		_tbs(ctx.root_n, Vector3(span_w + 0.7, 0.20, span_d + 0.7), base_pos + Vector3(0.0, 1.98, 0.0), _mat_canal_rim, false)

func _build_landmark_office_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 5:
		# ======================================================================
		# 商办 1：知春商办中心（三翼暖石灰花园商办组团 + 中央绿化庭院与阳台）
		# ======================================================================
		_add_courtyard_wall(ctx.root_n, LOT_W - 3.6, LOT_D - 3.6, 0.72)
		_tbs(ctx.root_n, Vector3(16.0, 0.22, 20.0), Vector3(10.0, 0.84, 8.0), _mat_pitch_green, false)
		var n_h: float = 27.0
		var n_ctr: Vector3 = Vector3(-6.5, 1.7 + n_h * 0.5, -14.5)
		_tbs(ctx.root_n, Vector3(31.8, 1.0, 17.8), Vector3(-6.5, 1.2, -14.5), _mat_trim_light, true)
		_add_box(ctx.root_n, Vector3(31.0, n_h, 17.0), n_ctr, _mat_housing_plaster)
		_add_horizontal_bands(ctx.root_n, 31.0, n_h, 17.0, n_ctr, 5, 0.34, 0.40, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 31.0, n_h, 17.0, n_ctr, 5, 3, ctx.lid * 37 + 1, false, 14, 5)
		_add_apartment_balconies(ctx.root_n, 31.0, n_h, 17.0, n_ctr, 1.0, ctx.lid * 37 + 2)
		_add_parapet_roof(ctx.root_n, 31.0, 17.0, 1.7 + n_h, Vector2(-6.5, -14.5), _mat_trim_light, _mat_roof_slate, "service")
		var w_h: float = 19.5
		var w_ctr: Vector3 = Vector3(-11.5, 1.7 + w_h * 0.5, 11.5)
		_tbs(ctx.root_n, Vector3(18.8, 1.0, 24.8), Vector3(-11.5, 1.2, 11.5), _mat_trim_light, true)
		_add_box(ctx.root_n, Vector3(18.0, w_h, 24.0), w_ctr, _mat_civic_cream)
		_add_horizontal_bands(ctx.root_n, 18.0, w_h, 24.0, w_ctr, 4, 0.32, 0.38, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 18.0, w_h, 24.0, w_ctr, 3, 4, ctx.lid * 37 + 5, false, 15, 4)
		_add_parapet_roof(ctx.root_n, 18.0, 24.0, 1.7 + w_h, Vector2(-11.5, 11.5), _mat_trim_light, _mat_concrete, "service")
		var e_h: float = 12.8
		var e_ctr: Vector3 = Vector3(12.5, 1.7 + e_h * 0.5, -9.0)
		_add_box(ctx.root_n, Vector3(14.5, e_h, 18.0), e_ctr, _mat_housing_plaster)
		_add_3d_punched_windows(ctx.root_n, 14.5, e_h, 18.0, e_ctr, 2, 3, ctx.lid * 37 + 9, false)
		_add_parapet_roof(ctx.root_n, 14.5, 18.0, 1.7 + e_h, Vector2(12.5, -9.0), _mat_roof_warm, _mat_concrete, "none")
		# 主楼庭院侧主入口门廊 + 台阶 + 东翼屋顶设备
		_add_entrance_porch(ctx.root_n, Vector3(-6.5, 0.0, -6.0), 13.0, 1.7, Vector3(0.0, 0.0, 1.0), _mat_trim_bronze, _mat_trim_light)
		_add_roof_equipment_kit(ctx.root_n, Vector3(12.5, 0.0, -9.0), 1.7 + e_h + 0.32, 1, ctx.lid * 5 + 41)
		var dec5: int = _city_decade_era()
		var extra5_h: float = 0.0
		if dec5 >= 2:
			# 2003+ 现代商办加建玻璃天际会客厅；2014+ 升级青金冠带、玻璃塔尖与光伏阵
			var r5_y: float = 1.7 + n_h
			var cap5_h: float = 7.4 if ctx.map_era >= 2 else 4.8
			_add_box(ctx.root_n, Vector3(20.0, cap5_h, 11.6), Vector3(-6.5, r5_y + cap5_h * 0.5, -14.5), _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 20.2, cap5_h, 11.8, Vector3(-6.5, r5_y + cap5_h * 0.5, -14.5), 5, 3, 0.24, 0.28, _mat_trim_bronze)
			_tbs(ctx.root_n, Vector3(21.0, 0.36, 12.6), Vector3(-6.5, r5_y + cap5_h + 0.2, -14.5), _mat_trim_light, true)
			extra5_h = cap5_h + 1.2
			if ctx.map_era >= 2:
				_tbs(ctx.root_n, Vector3(21.4, 0.22, 13.0), Vector3(-6.5, r5_y + cap5_h + 0.52, -14.5), _mat_canal_rim, false)
				_cyl(ctx.root_n, 0.22, 5.4, Vector3(-6.5, r5_y + cap5_h + 3.2, -14.5), _mat_hq_gold, false)
				for pv5 in [-14.0, -9.0]:
					_tbs(ctx.root_n, Vector3(4.2, 0.22, 12.0), Vector3(pv5, 1.7 + w_h + 0.65, 11.5), _mat_solar, false, Vector3(0.0, 0.0, 0.20))
				extra5_h = cap5_h + 4.8
		_scatter_lot_trees(ctx.root_n, [Vector3(9.5, 0.72, 6.0), Vector3(14.5, 0.72, 14.0), Vector3(4.0, 0.72, 16.0)])
		ctx.top_h = 1.7 + n_h + 3.8 + extra5_h
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-6.5, ctx.top_h + 2.4, -14.5), ctx.is_owned, not ctx.rival_name.is_empty())

	elif ctx.lid == 8:
		# ======================================================================
		# 商办 2：海淀科贸大楼（Opt1 运河双叠石材与水晶玻璃幕墙塔 + 中空观景露台 + 悬浮挑檐冠顶）
		# ======================================================================
		var p8_h: float = 6.2
		_add_box(ctx.root_n, Vector3(36.0, p8_h, 38.0), Vector3(0.0, 0.72 + p8_h * 0.5, 0.0), _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(36.3, 3.8, 38.3), Vector3(0.0, 0.72 + 1.95, 0.0), _mat_lobby_glow, false)
		_add_vertical_fins(ctx.root_n, 36.2, 5.6, 38.2, Vector3(0.0, 0.72 + 2.9, 0.0), 7, 7, 0.54, 0.38, _mat_trim_light)
		_add_shopfront_podium(ctx.root_n, 36.0, 38.0, 0.72, ctx.lid + 5)
		_add_entrance_canopy(ctx.root_n, 36.0, 38.0, 0.72, 1.0, _mat_trim_light, _mat_trim_bronze)
		_add_parapet_roof(ctx.root_n, 36.0, 38.0, 0.72 + p8_h, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 34.4, 36.4, 0.72 + p8_h + 0.24, Vector2.ZERO, _mat_trim_light)
		var y8_b: float = 0.72 + p8_h
		# 西北翼洁白干挂石材商办体量（竖肋 + 香槟金层间饰带）
		var t8_h: float = 24.5
		var t8_ctr: Vector3 = Vector3(-5.0, y8_b + t8_h * 0.5, -5.0)
		_add_box(ctx.root_n, Vector3(22.0, t8_h, 22.0), t8_ctr, _mat_stone_tower)
		_add_vertical_fins(ctx.root_n, 22.0, t8_h, 22.0, t8_ctr, 5, 5, 0.36, 0.34, _mat_trim_light)
		_add_horizontal_bands(ctx.root_n, 22.2, t8_h, 22.2, t8_ctr, 4, 0.34, 0.42, _mat_trim_bronze)
		_add_facade_windows(ctx.root_n, 22.0, t8_h, 22.0, t8_ctr, ctx.lid * 29 + 7, {"style": "plaster", "fl_h": 3.5, "skip_bottom": 1.0, "skip_top": 0.6, "pitch": 3.5, "lit_pct": 48})
		_add_parapet_roof(ctx.root_n, 22.0, 22.0, y8_b + t8_h, Vector2(-5.0, -5.0), _mat_trim_light, _mat_roof_slate, "service")
		# 东南运河转角塔楼（1984-1994 暖红砖配楼 / 1995+ 水晶蓝玻双叠塔）
		var is_84_8: bool = ctx.era_y < 1995
		var g8_lo_h: float = 14.5 if is_84_8 else 18.0
		var g8_lo_ctr: Vector3 = Vector3(6.6, y8_b + g8_lo_h * 0.5, 5.8)
		_add_box(ctx.root_n, Vector3(16.0, g8_lo_h, 16.0), g8_lo_ctr, _mat_mall_brick if is_84_8 else _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 16.0, g8_lo_h, 16.0, g8_lo_ctr, 5, 5, 0.24, 0.34, _mat_civic_cream if is_84_8 else _mat_trim_bronze)
		if is_84_8:
			_add_facade_windows(ctx.root_n, 16.0, g8_lo_h, 16.0, g8_lo_ctr, ctx.lid * 37 + 3, {"style": "warm", "fl_h": 3.5, "skip_bottom": 0.8, "skip_top": 0.6, "pitch": 3.4, "lit_pct": 44})
		else:
			_add_tower_lattice_wrap(ctx.root_n, 16.0, g8_lo_h, 16.0, g8_lo_ctr, _blue_lattice_mat, 0.36)
		for fy8 in [y8_b + 6.0, y8_b + 12.0]:
			_tbs(ctx.root_n, Vector3(17.0, 0.34, 17.0), Vector3(6.6, fy8, 5.8), _mat_trim_light, true)
		# 中段内退通透空中观景会客厅 + 绿植挑台
		var y8_mid: float = y8_b + g8_lo_h
		_tbs(ctx.root_n, Vector3(17.2, 0.42, 17.2), Vector3(6.6, y8_mid + 0.14, 5.8), _mat_trim_light, true)
		_add_terrace_planters(ctx.root_n, 15.8, 15.8, y8_mid + 0.38, Vector2(6.6, 5.8), _mat_trim_light)
		_tbs(ctx.root_n, Vector3(13.2, 3.1, 13.2), Vector3(6.6, y8_mid + 1.75, 5.8), _mat_civic_cream if is_84_8 else _mat_lobby_glow, true)
		for cx8 in [6.6 - 7.4, 6.6 + 7.4]:
			for cz8 in [5.8 - 7.4, 5.8 + 7.4]:
				_tbs(ctx.root_n, Vector3(0.68, 3.2, 0.68), Vector3(cx8, y8_mid + 1.75, cz8), _mat_trim_light, true)
		_tbs(ctx.root_n, Vector3(16.4, 0.38, 16.4), Vector3(6.6, y8_mid + 3.42, 5.8), _mat_trim_light, true)
		# 上段收分塔身（1984 红砖坡顶 / 1995+ 水晶塔身与悬浮冠框 / 2014+ 高科光带塔尖）
		var g8_hi_y: float = y8_mid + 3.6
		var g8_hi_h: float = 7.5 if is_84_8 else (15.4 if ctx.map_era >= 2 else 11.4)
		var g8_hi_ctr: Vector3 = Vector3(6.6, g8_hi_y + g8_hi_h * 0.5, 5.8)
		_add_box(ctx.root_n, Vector3(13.6, g8_hi_h, 13.6), g8_hi_ctr, _mat_housing_plaster_warm if is_84_8 else _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 13.6, g8_hi_h, 13.6, g8_hi_ctr, 4, 4, 0.22, 0.30, _mat_trim_light)
		if is_84_8:
			_prism(ctx.root_n, Vector3(14.2, 3.2, 14.2), Vector3(6.6, g8_hi_y + g8_hi_h + 1.6, 5.8), _mat_mall_roof, true)
		else:
			_add_tower_lattice_wrap(ctx.root_n, 13.6, g8_hi_h, 13.6, g8_hi_ctr, _gold_lattice_upper_mat, 0.34)
		var r8_top: float = g8_hi_y + g8_hi_h
		var cr8: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
		_add_parapet_roof(ctx.root_n, 13.6, 13.6, r8_top, Vector2(6.6, 5.8), cr8, _mat_roof_slate, "none")
		for cx8t in [6.6 - 6.3, 6.6 + 6.3]:
			for cz8t in [5.8 - 6.3, 5.8 + 6.3]:
				_tbs(ctx.root_n, Vector3(0.56, 2.2, 0.56), Vector3(cx8t, r8_top + 1.2, cz8t), cr8, false)
		for bz8 in [-6.8, 6.8]:
			_tbs(ctx.root_n, Vector3(14.8, 0.44, 1.15), Vector3(6.6, r8_top + 2.45, 5.8 + bz8), _mat_trim_light, true)
			_tbs(ctx.root_n, Vector3(15.0, 0.14, 1.25), Vector3(6.6, r8_top + 2.22, 5.8 + bz8), cr8, false)
		for bx8 in [-6.8, 6.8]:
			_tbs(ctx.root_n, Vector3(1.15, 0.44, 12.6), Vector3(6.6 + bx8, r8_top + 2.45, 5.8), _mat_trim_light, true)
			_tbs(ctx.root_n, Vector3(1.25, 0.14, 12.8), Vector3(6.6 + bx8, r8_top + 2.22, 5.8), cr8, false)
		_tbs(ctx.root_n, Vector3(13.2, 0.24, 0.55), Vector3(6.6, r8_top + 2.42, 5.8), _mat_trim_light, false)
		_cyl(ctx.root_n, 0.22, 5.4, Vector3(6.6, r8_top + 5.0, 5.8), cr8, false)
		if ctx.map_era >= 2:
			_tbs(ctx.root_n, Vector3(15.2, 0.24, 15.2), Vector3(6.6, r8_top + 2.80, 5.8), _mat_canal_rim, false)
			_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(8.0, 5.6, 8.0), Vector3(6.6, r8_top + 5.6, 5.8), _mat_skylight_glass, false)
			for pv8 in [-9.0, -1.0]:
				_tbs(ctx.root_n, Vector3(5.6, 0.24, 11.0), Vector3(pv8, y8_b + t8_h + 0.65, -5.0), _mat_solar, false, Vector3(0.0, 0.0, 0.18))
		ctx.top_h = r8_top + (9.6 if ctx.map_era >= 2 else 6.8)
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(2.0, ctx.top_h + 2.0, 1.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 22.0), Vector3(20.0, 0.72, -22.0), Vector3(-20.0, 0.72, -22.0)])

	elif ctx.lid == 10:
		# ======================================================================
		# 商办 3：环宇科创中心（错位悬挑三叠空中花园魔方塔：每层错角退台形成空中绿洲露台 + 白石竖肋 + 顶部古铜花架）
		# ======================================================================
		var p10_h: float = 6.6
		_add_box(ctx.root_n, Vector3(36.0, p10_h, 40.0), Vector3(0.0, 0.72 + p10_h * 0.5, 0.0), _mat_civic_cream)
		_add_shopfront_podium(ctx.root_n, 36.0, 40.0, 0.72, ctx.lid + 17)
		_add_entrance_canopy(ctx.root_n, 36.0, 40.0, 0.72, 1.0, _mat_trim_blue, _mat_trim_light)
		_add_parapet_roof(ctx.root_n, 36.0, 40.0, 0.72 + p10_h, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
		# 裙房屋顶设备（空调外机 + 排风管 + 天线）
		_add_roof_equipment_kit(ctx.root_n, Vector3(13.0, 0.0, 15.0), 0.72 + p10_h + 0.32, 0, ctx.lid * 5 + 43)
		var y10: float = 0.72 + p10_h
		# 第一叠（偏西）
		var c10a_h: float = 17.5
		var c10a_ctr: Vector3 = Vector3(-4.2, y10 + c10a_h * 0.5, -2.5)
		_add_box(ctx.root_n, Vector3(25.0, c10a_h, 28.0), c10a_ctr, _mat_stone_tower)
		_add_vertical_fins(ctx.root_n, 25.0, c10a_h, 28.0, c10a_ctr, 6, 7, 0.42, 0.36, _mat_trim_light)
		_add_facade_windows(ctx.root_n, 25.0, c10a_h, 28.0, c10a_ctr, ctx.lid * 19 + 1, {"fins_x": 6, "fins_z": 7})
		_add_parapet_roof(ctx.root_n, 25.0, 28.0, y10 + c10a_h, Vector2(-4.2, -2.5), _mat_trim_light, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 23.2, 26.2, y10 + c10a_h + 0.25, Vector2(-4.2, -2.5), _mat_trim_light)
		# 第二叠（偏东北错位悬挑）
		var y10b: float = y10 + c10a_h
		var c10b_h: float = 16.0
		var c10b_ctr: Vector3 = Vector3(3.6, y10b + c10b_h * 0.5, -5.0)
		_add_box(ctx.root_n, Vector3(22.0, c10b_h, 23.0), c10b_ctr, _mat_mint_stone)
		_add_vertical_fins(ctx.root_n, 22.0, c10b_h, 23.0, c10b_ctr, 5, 5, 0.36, 0.32, _mat_trim_light)
		_add_facade_windows(ctx.root_n, 22.0, c10b_h, 23.0, c10b_ctr, ctx.lid * 19 + 7, {"fins_x": 5, "fins_z": 5})
		_add_parapet_roof(ctx.root_n, 22.0, 23.0, y10b + c10b_h, Vector2(3.6, -5.0), _mat_trim_bronze, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 20.4, 21.4, y10b + c10b_h + 0.25, Vector2(3.6, -5.0), _mat_trim_bronze)
		# 第三叠（偏南收冠玻璃盒 + 古铜顶架）
		var y10c: float = y10b + c10b_h
		var c10c_h: float = 13.5
		var c10c_ctr: Vector3 = Vector3(-1.0, y10c + c10c_h * 0.5, -2.0)
		_add_box(ctx.root_n, Vector3(16.5, c10c_h, 17.5), c10c_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 16.5, c10c_h, 17.5, c10c_ctr, 4, 4, 0.30, 0.32, _mat_trim_bronze)
		var r10_y: float = y10c + c10c_h
		var cr10: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
		_add_parapet_roof(ctx.root_n, 16.5, 17.5, r10_y, Vector2(-1.0, -2.0), cr10, _mat_roof_slate, "garden")
		if ctx.map_era >= 2:
			# 2014+ 科创魔方塔顶冠光带 + 玻璃晶尖 + 屋顶光伏棚
			_tbs(ctx.root_n, Vector3(17.4, 0.26, 18.4), Vector3(-1.0, r10_y + 0.52, -2.0), _mat_canal_rim, false)
			_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(9.4, 7.2, 9.8), Vector3(-1.0, r10_y + 4.1, -2.0), _mat_skylight_glass, false)
			_cyl(ctx.root_n, 0.24, 5.8, Vector3(-1.0, r10_y + 10.2, -2.0), _mat_hq_gold, false)
			_sph(ctx.root_n, 0.52, Vector3(-1.0, r10_y + 13.2, -2.0), _mat_beacon_red)
			_tbs(ctx.root_n, Vector3(9.2, 0.24, 4.6), Vector3(-4.2, y10 + c10a_h + 0.72, 6.2), _mat_solar, false, Vector3(0.18, 0.0, 0.0))
			ctx.top_h = r10_y + 12.2
		else:
			ctx.top_h = r10_y + 4.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-1.0, ctx.top_h + 2.4, -2.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0)])

func _build_custom_store_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.role == "store" or ctx.zt == "mall":
		# ======================================================================
		# 玩家自建商业卖场（按地块号分 2 套独立旗舰商城造型，告别套用办公楼）
		# ======================================================================
		var sb: float = 1.4
		if ctx.lid % 2 == 0:
			# v3.0 #05 极简全景玻璃旗舰体验馆（薄挑雪白悬挑屋顶板 + 360° 全景玻璃展厅 + 暖金室内光带）
			_tbs(ctx.root_n, Vector3(44.0, 0.72, 46.0), Vector3(0.0, 1.06, 0.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(36.0, 10.6, 38.0), Vector3(0.0, sb + 5.3, 0.0), _mat_glass_tower)
			_tbs(ctx.root_n, Vector3(36.4, 4.6, 38.4), Vector3(0.0, sb + 2.5, 0.0), _mat_lobby_glow, false)
			_add_vertical_fins(ctx.root_n, 36.2, 10.6, 38.2, Vector3(0.0, sb + 5.3, 0.0), 8, 9, 0.24, 0.28, _mat_trim_light)
			# 大出挑超薄悬挑洁白石材旗舰屋檐 + 底部香槟金光槽
			var rm_a: float = sb + 10.6
			_tbs(ctx.root_n, Vector3(43.2, 0.92, 45.2), Vector3(0.0, rm_a + 0.46, 0.0), _mat_trim_light, true)
			_tbs(ctx.root_n, Vector3(43.6, 0.22, 45.6), Vector3(0.0, rm_a + 1.02, 0.0), _mat_hq_gold if ctx.is_owned else _mat_led_gold, false)
			_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(14.0, 4.6, 14.0), Vector3(0.0, rm_a + 3.2, 0.0), _mat_skylight_glass, false)
			ctx.top_h = rm_a + 6.0
		else:
			# v3.0 #04 雕塑级曲面 LED 退台商业中心（白石三阶退台 + 转角 12 段外凸曲面 LED 环绕屏 + 生态空中花带）
			_tbs(ctx.root_n, Vector3(43.0, 0.7, 45.0), Vector3(0.0, 1.05, 0.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(40.0, 6.4, 42.0), Vector3(0.0, sb + 3.2, 0.0), _mat_stone_tower)
			_tbs(ctx.root_n, Vector3(40.4, 3.8, 42.4), Vector3(0.0, sb + 2.0, 0.0), _mat_lobby_glow, false)
			_add_shopfront_podium(ctx.root_n, 40.0, 42.0, sb, ctx.lid + 31)
			_add_entrance_canopy(ctx.root_n, 40.0, 42.0, sb, 1.0, _mat_trim_blue, _mat_trim_bronze)
			_add_box(ctx.root_n, Vector3(32.0, 6.2, 34.0), Vector3(0.0, sb + 6.4 + 3.1, -1.0), _mat_civic_cream)
			_batch_mesh(ctx.root_n, _mesh_curved_led_arc, Vector3(18.0, 5.8, 18.0), Vector3(11.5, sb + 9.4, 12.5), _mat_curved_led, false, Vector3(0.0, PI * 0.25, 0.0))
			_tbs(ctx.root_n, Vector3(32.8, 0.36, 34.8), Vector3(0.0, sb + 12.7, -1.0), _mat_canal_rim, false)
			_add_terrace_planters(ctx.root_n, 38.0, 40.0, sb + 6.65, Vector2.ZERO, _mat_trim_light)
			_add_box(ctx.root_n, Vector3(22.0, 5.4, 24.0), Vector3(0.0, sb + 12.6 + 2.7, -2.0), _mat_skylight_glass)
			_tbs(ctx.root_n, Vector3(22.8, 0.32, 24.8), Vector3(0.0, sb + 18.1, -2.0), _mat_led_gold, false)
			_add_parapet_roof(ctx.root_n, 22.0, 24.0, sb + 18.0, Vector2(0.0, -2.0), _mat_trim_bronze, _mat_roof_slate, "garden")
			ctx.top_h = sb + 22.0
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0)])

func _build_custom_lab_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.role == "lab" or ctx.zt == "rd_office":
		# ======================================================================
		# 玩家自建科研大楼（按地块号分 2 套独立科研外观：悬挑蓝玻科研魔方 / 青碧退台创新中心）
		# ======================================================================
		var pl_h: float = 6.0
		_add_box(ctx.root_n, Vector3(37.0, pl_h, 40.0), Vector3(0.0, 0.72 + pl_h * 0.5, 0.0), _mat_civic_cream)
		_add_entrance_canopy(ctx.root_n, 37.0, 40.0, 0.72, 1.0, _mat_skylight_glass, _mat_trim_blue)
		# 玻璃幕墙基座带（反光玻璃 + 银白竖梃）+ 东侧沿街店面层（彩色斜雨棚 + 发光店招灯箱）
		_add_facade_base_band(ctx.root_n, Vector3(0.0, 0.0, 0.0), 37.0, 40.0, 0.72, 3.0, true, 11)
		_add_street_shop_row(ctx.root_n, Vector3(18.5, 0.0, 0.0), 30.0, 0.72, ctx.lid * 5 + 23, Vector3(1.0, 0.0, 0.0), 6, 0.0)
		_add_parapet_roof(ctx.root_n, 37.0, 40.0, 0.72 + pl_h, Vector2.ZERO, _mat_trim_blue, _mat_concrete, "none")
		_add_roof_equipment_kit(ctx.root_n, Vector3(0.0, 0.0, 16.5), 0.72 + pl_h + 0.32, 1, ctx.lid * 5 + 21)
		var yl_b: float = 0.72 + pl_h
		if ctx.lid % 2 == 0:
			# v3.0 #08 三阶生态软件研发园（错落退台白石绿洲露台 + 蓝玻中庭 + 折面采光顶）
			var l1_h: float = 11.0
			_add_box(ctx.root_n, Vector3(30.0, l1_h, 30.0), Vector3(-2.0, yl_b + l1_h * 0.5, -2.0), _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 30.2, l1_h, 30.2, Vector3(-2.0, yl_b + l1_h * 0.5, -2.0), 8, 8, 0.24, 0.36, _mat_trim_light)
			_tbs(ctx.root_n, Vector3(31.2, 0.44, 31.2), Vector3(-2.0, yl_b + l1_h + 0.16, -2.0), _mat_trim_light, true)
			_add_terrace_planters(ctx.root_n, 29.2, 29.2, yl_b + l1_h + 0.42, Vector2(-2.0, -2.0), _mat_trim_light)
			var l2_h: float = 10.5
			var y_l2: float = yl_b + l1_h
			_add_box(ctx.root_n, Vector3(21.0, l2_h, 21.0), Vector3(2.5, y_l2 + l2_h * 0.5, -5.0), _mat_mint_stone)
			_add_horizontal_bands(ctx.root_n, 21.6, l2_h, 21.6, Vector3(2.5, y_l2 + l2_h * 0.5, -5.0), 3, 0.34, 0.42, _mat_trim_light)
			var rl_a: float = y_l2 + l2_h
			_tbs(ctx.root_n, Vector3(22.2, 0.44, 22.2), Vector3(2.5, rl_a + 0.18, -5.0), _mat_trim_blue, true)
			_prism(ctx.root_n, Vector3(16.0, 4.2, 16.0), Vector3(2.5, rl_a + 2.3, -5.0), _mat_trim_light, true)
			ctx.top_h = rl_a + 5.2
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(2.5, ctx.top_h + 2.2, -5.0), ctx.is_owned, not ctx.rival_name.is_empty())
		else:
			# v3.0 #09 环形 AI 科研总部园区（中空圆环建筑 + 中央碧蓝镜面水池）
			var cr_h: float = 13.5
			_batch_mesh(ctx.root_n, _mesh_ring_campus, Vector3(38.0, cr_h, 38.0), Vector3(0.0, yl_b + cr_h * 0.5, -1.0), _mat_glass_tower, true)
			_batch_mesh(ctx.root_n, _mesh_ring_campus, Vector3(39.2, 0.58, 39.2), Vector3(0.0, yl_b + cr_h + 0.25, -1.0), _mat_trim_light, false)
			_batch_mesh(ctx.root_n, _mesh_ring_campus, Vector3(39.6, 0.22, 39.6), Vector3(0.0, yl_b + cr_h + 0.62, -1.0), _mat_canal_rim, false)
			_cyl(ctx.root_n, 9.8, 0.36, Vector3(0.0, yl_b + 0.22, -1.0), _mat_pitch_green, false)
			_cyl(ctx.root_n, 5.6, 0.44, Vector3(0.0, yl_b + 0.36, -1.0), _mat_skylight_glass, false)
			var rl_b: float = yl_b + cr_h
			ctx.top_h = rl_b + 3.8
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, -1.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 22.0), Vector3(20.0, 0.72, 22.0), Vector3(20.0, 0.72, -22.0)])

func _build_custom_office_architecture(ctx: LandmarkBuildContext) -> void:
	# ======================================================================
	# 玩家自建综合总部/写字楼（4 套独立建筑变体，按 lid % 4 分配绝不重复）
	# ======================================================================
	var pod_h2: float = 6.6
	var style_v: int = ctx.lid % 4
	_add_box(ctx.root_n, Vector3(36.0, pod_h2, 40.0), Vector3(0.0, 0.72 + pod_h2 * 0.5, 0.0), _mat_civic_cream if style_v % 2 == 0 else _mat_housing_plaster_warm)
	_add_shopfront_podium(ctx.root_n, 36.0, 40.0, 0.72, ctx.lid)
	_add_entrance_canopy(ctx.root_n, 36.0, 40.0, 0.72, 1.0, _mat_trim_bronze if style_v < 2 else _mat_trim_blue, _mat_trim_light)
	# 南北两面裙房沿街店面层（底层无窗，彩色斜雨棚 + 发光店招灯箱）+ 裙房屋顶设备
	_add_street_shop_row(ctx.root_n, Vector3(0.0, 0.0, 20.0), 9.0, 0.72, ctx.lid * 5 + 29, Vector3(0.0, 0.0, 1.0), 2, -12.5)
	_add_street_shop_row(ctx.root_n, Vector3(0.0, 0.0, 20.0), 9.0, 0.72, ctx.lid * 5 + 31, Vector3(0.0, 0.0, 1.0), 2, 12.5)
	_add_street_shop_row(ctx.root_n, Vector3(0.0, 0.0, -20.0), 30.0, 0.72, ctx.lid * 5 + 33, Vector3(0.0, 0.0, -1.0), 6, 0.0)
	_add_parapet_roof(ctx.root_n, 36.0, 40.0, 0.72 + pod_h2, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
	var base_top: float = 0.72 + pod_h2
	_add_roof_equipment_kit(ctx.root_n, Vector3(-14.0, 0.0, 16.0), base_top + 0.32, 2, ctx.lid * 5 + 35)
	var crown_c3: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
	if style_v == 0:
		# 变体 0：古铜尖冠阶梯总部塔
		var m0_h: float = clampf(ctx.h_main * 0.62, 28.0, 50.0)
		var m0_ctr: Vector3 = Vector3(0.0, base_top + m0_h * 0.5, -1.5)
		_add_box(ctx.root_n, Vector3(25.0, m0_h, 27.0), m0_ctr, _mat_bronze_tower)
		_add_vertical_fins(ctx.root_n, 25.0, m0_h, 27.0, m0_ctr, 7, 8, 0.30, 0.36, _mat_trim_bronze)
		_add_tower_lattice_wrap(ctx.root_n, 25.0, m0_h, 27.0, m0_ctr, _gold_lattice_upper_mat, 0.38)
		var r0_y: float = base_top + m0_h
		_add_box(ctx.root_n, Vector3(16.0, 11.0, 17.0), Vector3(0.0, r0_y + 5.5, -1.5), _mat_bronze_tower)
		_add_parapet_roof(ctx.root_n, 16.0, 17.0, r0_y + 11.0, Vector2(0.0, -1.5), crown_c3, _mat_roof_slate, "helipad")
		ctx.top_h = r0_y + 15.0
	elif style_v == 1:
		# 变体 1：双子弧廊玻璃大厦
		var m1_h: float = clampf(ctx.h_main * 0.60, 28.0, 48.0)
		_add_box(ctx.root_n, Vector3(13.5, m1_h, 24.0), Vector3(-8.5, base_top + m1_h * 0.5, -2.0), _mat_glass_tower)
		_add_box(ctx.root_n, Vector3(13.5, m1_h * 0.82, 22.0), Vector3(8.5, base_top + m1_h * 0.41, 2.0), _mat_glass_tower)
		_tbs(ctx.root_n, Vector3(10.0, 3.6, 8.0), Vector3(0.0, base_top + m1_h * 0.58, 0.0), _mat_skylight_glass, true)
		_add_parapet_roof(ctx.root_n, 13.5, 24.0, base_top + m1_h, Vector2(-8.5, -2.0), crown_c3, _mat_roof_slate, "service")
		ctx.top_h = base_top + m1_h + 4.8
	elif style_v == 2:
		# 变体 2：错层空中花园石材大厦
		var m2_h: float = clampf(ctx.h_main * 0.54, 24.0, 42.0)
		var m2_ctr: Vector3 = Vector3(-3.0, base_top + m2_h * 0.5, -2.0)
		_add_box(ctx.root_n, Vector3(25.0, m2_h, 28.0), m2_ctr, _mat_stone_tower)
		_add_vertical_fins(ctx.root_n, 25.0, m2_h, 28.0, m2_ctr, 6, 7, 0.48, 0.40, _mat_trim_light)
		_add_facade_windows(ctx.root_n, 25.0, m2_h, 28.0, m2_ctr, ctx.lid * 19 + 11, {"fins_x": 6, "fins_z": 7})
		_add_terrace_planters(ctx.root_n, 23.4, 26.4, base_top + m2_h + 0.25, Vector2(-3.0, -2.0), _mat_trim_light)
		var u3_h: float = clampf(ctx.h_main * 0.28, 14.0, 22.0)
		_add_box(ctx.root_n, Vector3(18.0, u3_h, 20.0), Vector3(3.0, base_top + m2_h + u3_h * 0.5, -4.0), _mat_mint_stone)
		_add_parapet_roof(ctx.root_n, 18.0, 20.0, base_top + m2_h + u3_h, Vector2(3.0, -4.0), crown_c3, _mat_roof_slate, "garden")
		ctx.top_h = base_top + m2_h + u3_h + 4.4
	else:
		# 变体 3：石材配水晶玻璃角塔现代总部
		var m3_h: float = clampf(ctx.h_main * 0.62, 28.0, 48.0)
		var m3_ctr: Vector3 = Vector3(-3.5, base_top + m3_h * 0.5, -3.5)
		_add_box(ctx.root_n, Vector3(24.0, m3_h, 24.0), m3_ctr, _mat_stone_tower)
		_add_facade_windows(ctx.root_n, 24.0, m3_h, 24.0, m3_ctr, ctx.lid * 23 + 9, {"style": "plaster", "fl_h": 3.4, "pitch": 3.4, "lit_pct": 46})
		var g3_h: float = m3_h + 4.8
		var g3_ctr: Vector3 = Vector3(6.8, base_top + g3_h * 0.5, 5.8)
		_add_box(ctx.root_n, Vector3(14.8, g3_h, 14.8), g3_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 14.8, g3_h, 14.8, g3_ctr, 4, 4, 0.24, 0.32, _mat_trim_light)
		_add_tower_lattice_wrap(ctx.root_n, 14.8, g3_h, 14.8, g3_ctr, _blue_lattice_mat, 0.34)
		_add_parapet_roof(ctx.root_n, 14.8, 14.8, base_top + g3_h, Vector2(6.8, 5.8), crown_c3, _mat_roof_slate, "none")
		_add_parapet_roof(ctx.root_n, 24.0, 24.0, base_top + m3_h, Vector2(-3.5, -3.5), _mat_trim_light, _mat_roof_slate, "service")
		ctx.top_h = base_top + g3_h + 3.2
	if ctx.map_era >= 2:
		# 2014+ 玩家自建高科写字楼冠顶青金光带与玻璃塔尖（复用共享材质零额外批次）
		_tbs(ctx.root_n, Vector3(14.8, 0.26, 14.8), Vector3(0.0, ctx.top_h - 1.2, -1.5), _mat_canal_rim, false)
		_batch_mesh(ctx.root_n, _mesh_diamond_crown, Vector3(7.4, 5.8, 7.4), Vector3(0.0, ctx.top_h + 1.8, -1.5), _mat_skylight_glass, false)
		_cyl(ctx.root_n, 0.22, 5.2, Vector3(0.0, ctx.top_h + 6.8, -1.5), _mat_hq_gold, false)
		ctx.top_h += 7.2
	_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, -1.5), ctx.is_owned, not ctx.rival_name.is_empty())
	_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0)])

func _add_mall_launch_celebration(parent: Node3D, lot_center: Vector3, top_h: float, prod_name: String) -> void:
	# 新品首发/发布会卖场庆典布置：迎宾红毯 + 盛典金红拱门 + 户外发布舞台 + 升空气球 + 扫射探照光柱 + 首发横幅
	var front_z: float = 25.4
	# 1. 迎宾红毯与金边导流带（独立喜庆红材质，与竞品酒红彻底解耦）
	var fest_m: Material = _mat_festive_red if _mat_festive_red != null else _mat_rival_red
	_tbs(parent, Vector3(7.6, 0.14, 10.5), Vector3(0.0, 0.80, front_z), fest_m, false)
	_tbs(parent, Vector3(8.1, 0.10, 10.8), Vector3(0.0, 0.78, front_z), _mat_led_gold, false)
	# 2. 卖场入口新品发布盛典拱门（双红金立柱 + 发光金蓝横梁）
	var arch_z: float = front_z + 2.8
	for sx_a in [-4.4, 4.4]:
		_tbs(parent, Vector3(0.95, 7.2, 0.95), Vector3(sx_a, 4.3, arch_z), fest_m, false)
		_tbs(parent, Vector3(1.15, 0.5, 1.15), Vector3(sx_a, 8.0, arch_z), _mat_led_gold, false)
	_tbs(parent, Vector3(10.8, 1.6, 1.1), Vector3(0.0, 8.2, arch_z), fest_m, false)
	_tbs(parent, Vector3(11.1, 0.28, 1.25), Vector3(0.0, 9.1, arch_z), _mat_led_gold, false)
	_tbs(parent, Vector3(11.1, 0.24, 1.25), Vector3(0.0, 7.3, arch_z), _mat_canal_rim, false)
	# 3. 户外新品发布展示台（外移避开卖场入口雨棚：高台 + 发光背板屏幕 + 双侧音箱柱）
	var stg_x: float = -15.6 if lot_center.x > 0.0 else 15.6
	var stg_z: float = front_z + 1.8
	_tbs(parent, Vector3(9.4, 1.0, 5.4), Vector3(stg_x, 1.2, stg_z), _mat_dark_iron, false)
	_tbs(parent, Vector3(9.6, 0.22, 5.6), Vector3(stg_x, 1.75, stg_z), _mat_led_gold, false)
	_tbs(parent, Vector3(7.8, 4.2, 0.45), Vector3(stg_x, 3.9, stg_z - 2.1), _mat_dark_iron, false)
	_tbs(parent, Vector3(7.1, 3.4, 0.52), Vector3(stg_x, 3.9, stg_z - 2.02), _mat_lobby_glow, false)
	_tbs(parent, Vector3(8.0, 0.24, 0.60), Vector3(stg_x, 6.1, stg_z - 2.1), _mat_canal_rim, false)
	for spx in [-4.2, 4.2]:
		_tbs(parent, Vector3(0.85, 3.2, 0.95), Vector3(stg_x + spx, 3.2, stg_z - 1.6), _mat_dark_iron, false)
	# 4. 6 枚克制低饱和喜庆升空气球（香槟金 / 珊瑚红 / 建筑蓝，避免高饱和廉价塑料感）
	var b_cols: Array[Color] = [Color("#C95248"), Color("#D9A43C"), Color("#3B7EC2"), Color("#C98A2E"), Color("#D9A43C"), Color("#C95248")]
	var b_pts: Array[Vector3] = [
		Vector3(-9.5, 13.5, arch_z), Vector3(-5.8, 15.2, arch_z + 1.2),
		Vector3(5.8, 15.0, arch_z + 1.0), Vector3(9.5, 13.8, arch_z),
		Vector3(stg_x - 3.8, 12.8, stg_z), Vector3(stg_x + 3.8, 13.4, stg_z),
	]
	for bi in range(b_pts.size()):
		var bp: Vector3 = b_pts[bi]
		_tbs(parent, Vector3(0.10, bp.y - 1.0, 0.10), Vector3(bp.x, bp.y * 0.5, bp.z), _mat_dark_iron, false)
		var b_node: Node3D = Node3D.new()
		b_node.position = bp
		b_node.set_meta("no_batch", true)
		b_node.set_meta("base_y", bp.y)
		b_node.set_meta("phase", float(bi) * 1.15)
		var b_mi: MeshInstance3D = MeshInstance3D.new()
		b_mi.mesh = _unit_sphere_mesh
		b_mi.scale = Vector3(2.3, 2.7, 2.3)
		var b_mat: StandardMaterial3D = _make_simple_mat(b_cols[bi], 0.25, 0.15)
		b_mat.emission_enabled = true
		b_mat.emission = b_cols[bi]
		b_mat.emission_energy_multiplier = 0.45
		b_mi.material_override = b_mat
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_node.add_child(b_mi)
		parent.add_child(b_node)
		_launch_balloons.append(b_node)
	# 5. 双束扫射庆祝探照光柱（复用意向羽化体积光贴图资源，在 _step_launch_crowd_and_fx 中优雅摇摆）
	_ensure_ad_beam_resources()
	var beam_mat: StandardMaterial3D = _mat_launch_beam
	for sbi in range(2):
		var sx_sp: float = -7.8 if sbi == 0 else 7.8
		var sp_pivot: Node3D = Node3D.new()
		sp_pivot.position = Vector3(sx_sp, 1.4, arch_z + 1.4)
		sp_pivot.set_meta("no_batch", true)
		sp_pivot.set_meta("side", -1.0 if sbi == 0 else 1.0)
		var cone_mi: MeshInstance3D = MeshInstance3D.new()
		cone_mi.mesh = _mesh_launch_beam_cone
		cone_mi.position = Vector3(0.0, _mesh_launch_beam_cone.height * 0.5, 0.0)
		cone_mi.material_override = beam_mat
		cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_pivot.add_child(cone_mi)
		parent.add_child(sp_pivot)
		_launch_spotlights.append(sp_pivot)
	# 6. 首发盛典高优横幅铭牌（位于卖场前广场上方）
	_map_label_anchors.append({
		"kind": "ad_banner",
		"id": -200 - _all_launch_centers.size(),
		"tag": "新品首发",
		"title": "%s · 卖场首发盛典" % prod_name.left(12),
		"sub": "人流暴涨 · 新品热销中",
		"world_pos": lot_center + Vector3(0.0, maxf(14.5, top_h * 0.62), front_z + 1.5),
		"priority": 3,
	})

func pick_landmark_at(local_pos: Vector2, include_ads: bool = false) -> int:
	if camera == null:
		return -1
	var ro: Vector3 = camera.project_ray_origin(local_pos)
	var rd: Vector3 = camera.project_ray_normal(local_pos)
	var best_id: int = -1
	var best_t: float = 1e12
	for lid_v in _landmark_boxes.keys():
		var lid: int = int(lid_v)
		var info: Dictionary = _landmark_boxes[lid]
		if not bool(info.get("open", false)):
			continue
		var aabb: AABB = info["aabb"]
		if aabb.has_point(ro):
			continue
		var hit: Variant = aabb.intersects_ray(ro, rd)
		if hit != null:
			var t: float = ro.distance_to(hit as Vector3)
			if t < best_t:
				best_t = t
				best_id = lid
	if include_ads:
		# 只检测面向相机的实际招牌平面。建筑粗包围盒不能挡住自家墙上的广告。
		for surface in _ad_surfaces:
			var face: Label3D = surface.face
			if not face.is_visible_in_tree():
				continue
			var normal := face.global_basis.z.normalized()
			var denom := normal.dot(rd)
			if denom >= -0.001:
				continue
			var depth := normal.dot(face.global_position - ro) / denom
			if depth <= 0.0 or (depth > best_t and best_id != surface.owner):
				continue
			var hit_local := face.to_local(ro + rd * depth)
			var half_size: Vector2 = surface.half
			if absf(hit_local.x) <= half_size.x and absf(hit_local.y) <= half_size.y:
				return -100
	return best_id


# 实景招牌共用独立字形缓存，远景缩小时用多级纹理，不改变 HUD 字体的采样。
func _get_sign_font() -> Font:
	if _sign_font == null:
		_sign_font = ThemeFactory.get_bold_font()
		if _sign_font is FontVariation and _sign_font.base_font is FontFile:
			var source: FontFile = _sign_font.base_font
			var atlas := FontFile.new()
			atlas.data = source.data
			atlas.generate_mipmaps = true
			atlas.oversampling = 1.0
			var variation := FontVariation.new()
			variation.base_font = atlas
			variation.variation_opentype = _sign_font.variation_opentype
			_sign_font = variation
	return _sign_font


func _add_ad_sign_label3d(parent: Node3D, txt: String, pos: Vector3, rot_y: float, face_size: Vector2, owner_id: int = -1) -> void:
	if txt.is_empty():
		return
	var lbl: Label3D = Label3D.new()
	lbl.text = txt
	lbl.font = _get_sign_font()
	lbl.font_size = 48
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var ink_width := lbl.font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.font_size).x
	lbl.pixel_size = minf(face_size.y * 0.76 / lbl.font_size, face_size.x * 0.92 / maxf(ink_width, 1.0))
	lbl.modulate = ThemeFactory.COL_BRAND_CREAM_TEXT
	lbl.outline_size = 5
	lbl.outline_modulate = ThemeFactory.COL_DARK_CARD
	lbl.shaded = false
	lbl.double_sided = false
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.position = pos
	lbl.rotation.y = rot_y
	lbl.render_priority = 3
	lbl.set_meta("no_batch", true)
	_ad_surfaces.append({"face": lbl, "half": face_size * 0.5, "owner": owner_id})
	parent.add_child(lbl)


func _add_ad_spotlight_pair(parent: Node3D, base_pos: Vector3, spread: float, beam_scale: float = 1.0, spread_on_z: bool = false) -> void:
	_ensure_ad_beam_resources()
	if _mat_launch_beam == null or _mesh_launch_beam_cone == null:
		return
	for sbi in range(2):
		var side_f: float = -1.0 if sbi == 0 else 1.0
		var off: Vector3 = Vector3(0.0, 0.0, side_f * spread) if spread_on_z else Vector3(side_f * spread, 0.0, 0.0)
		var sp_pivot: Node3D = Node3D.new()
		sp_pivot.position = base_pos + off
		sp_pivot.rotation.z = side_f * 0.16 if not spread_on_z else 0.0
		sp_pivot.rotation.x = -side_f * 0.14 if spread_on_z else 0.0
		sp_pivot.scale = Vector3(beam_scale, beam_scale, beam_scale)
		sp_pivot.set_meta("no_batch", true)
		var cone_mi: MeshInstance3D = MeshInstance3D.new()
		cone_mi.mesh = _mesh_launch_beam_cone
		cone_mi.position = Vector3(0.0, _mesh_launch_beam_cone.height * 0.5, 0.0)
		cone_mi.material_override = _mat_launch_beam
		cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_pivot.add_child(cone_mi)
		parent.add_child(sp_pivot)


func _add_rooftop_ad_billboard(parent: Node3D, top_h: float, lot_center: Vector3, is_hq: bool, owner_id: int) -> void:
	# Opt1 精致建筑品牌冠名灯幕：低层建筑坐落屋顶；高层塔楼（top_h > 44）落位前侧裙房露台，杜绝悬在天线尖端撞顶部 HUD
	var is_tall_tower: bool = is_hq and top_h > 44.0
	var bw: float = 13.8 if is_tall_tower else (16.4 if is_hq else 13.0)
	var bh: float = 4.4 if is_tall_tower else (5.0 if is_hq else 4.2)
	var board_pos: Vector3 = Vector3(12.8, 10.5, 15.3) if is_tall_tower else Vector3(0.0, top_h + 1.0, 0.0)
	if _current_lot_meta.get("flagship", false):
		board_pos = Vector3(12.0, 9.2, 15.9)
	var board_rot_y: float = -0.56
	var frame_mat: Material = _mat_led_gold
	var ad_mat: Material = _make_ad_campaign_material()
	var holder: Node3D = Node3D.new()
	holder.position = board_pos
	holder.rotation.y = board_rot_y
	parent.add_child(holder)
	# 纤细双支腿 + 薄型阳极深蓝背壳 + 细香槟金上下收边
	_tbs(holder, Vector3(0.46, 2.2, 0.46), Vector3(-bw * 0.34, -0.4, 0.0), _mat_roof_slate, false)
	_tbs(holder, Vector3(0.46, 2.2, 0.46), Vector3(bw * 0.34, -0.4, 0.0), _mat_roof_slate, false)
	_tbs(holder, Vector3(bw + 0.55, bh + 0.45, 0.58), Vector3(0.0, bh * 0.5, 0.0), _mat_roof_slate, false)
	_tbs(holder, Vector3(bw + 0.72, 0.24, 0.72), Vector3(0.0, bh + 0.28, 0.0), frame_mat, false)
	_tbs(holder, Vector3(bw + 0.72, 0.22, 0.72), Vector3(0.0, -0.14, 0.0), frame_mat, false)
	_tbs(holder, Vector3(bw - 0.16, bh - 0.20, 0.14), Vector3(0.0, bh * 0.5, 0.34), ad_mat, false)
	_tbs(holder, Vector3(bw - 0.16, bh - 0.20, 0.14), Vector3(0.0, bh * 0.5, -0.34), ad_mat, false)
	var sign_t: String = _ad_brand_short_text()
	_add_ad_sign_label3d(holder, sign_t, Vector3(0.0, bh * 0.5 + 0.05, 0.72), 0.0, Vector2(bw, bh), owner_id)
	_add_ad_sign_label3d(holder, sign_t, Vector3(0.0, bh * 0.5 + 0.05, -0.72), PI, Vector2(bw, bh), owner_id)
	# 仅当电子城巨幕未接管（即 1 档广宣）时在灯幕上方适中高度挂出主广告横幅铭牌（远离顶部 HUD）
	if is_hq and not bool(_ad_summary.get("has_mall_screen_and_arch", false)):
		_register_ad_banner_anchor(lot_center + board_pos + Vector3(0.0, bh + 3.0, 0.0), "hq")

func _build_city_ad_displays(ad_info: Dictionary) -> void:
	# 运河滨水现代数字导视灯箱 + 中轴轻盈跨河品牌灯廊（建筑化克制比例，彻底告别粗重红金龙门架）
	var has_rooftop: bool = bool(ad_info.get("has_rooftop_and_canal", false))
	var has_mall: bool = bool(ad_info.get("has_mall_screen_and_arch", false))
	if not has_rooftop:
		return
	var ad_mat: Material = _make_ad_campaign_material()
	var frame_mat: Material = _mat_led_gold
	var brand_t: String = _ad_brand_short_text()
	var spots: Array[Vector3] = [
		Vector3(CANAL_HALF_W + 7.5, 0.0, -32.0),
		Vector3(-(CANAL_HALF_W + 7.5), 0.0, -92.0),
	]
	if has_mall:
		spots.append(Vector3(CANAL_HALF_W + 7.5, 0.0, 18.0))
		spots.append(Vector3(-(CANAL_HALF_W + 7.5), 0.0, -126.0))
	for sp in spots:
		# 滨水现代数字信息亭灯箱（石材底座 + 纤细立柱 + 8.6x3.8 精致蓝金双面屏）
		var pole_h: Node3D = Node3D.new()
		pole_h.position = sp
		pole_h.rotation.y = -0.56
		_buildings_root.add_child(pole_h)
		_tbs(pole_h, Vector3(2.2, 0.65, 1.4), Vector3(0.0, 0.32, 0.0), _mat_trim_light, true)
		_tbs(pole_h, Vector3(0.62, 5.2, 0.62), Vector3(0.0, 2.9, 0.0), _mat_roof_slate, true)
		_tbs(pole_h, Vector3(8.8, 4.0, 0.56), Vector3(0.0, 7.2, 0.0), _mat_roof_slate, true)
		_tbs(pole_h, Vector3(9.1, 0.22, 0.72), Vector3(0.0, 9.28, 0.0), frame_mat, false)
		_tbs(pole_h, Vector3(9.1, 0.20, 0.72), Vector3(0.0, 5.14, 0.0), frame_mat, false)
		_tbs(pole_h, Vector3(8.3, 3.55, 0.14), Vector3(0.0, 7.2, 0.34), ad_mat, false)
		_tbs(pole_h, Vector3(8.3, 3.55, 0.14), Vector3(0.0, 7.2, -0.34), ad_mat, false)
		var kiosk_t: String = state.company_name.left(4) if (state != null and not state.company_name.is_empty()) else brand_t.left(4)
		_add_ad_sign_label3d(pole_h, kiosk_t, Vector3(0.0, 7.24, 0.66), 0.0, Vector2(8.3, 3.55))
		_add_ad_sign_label3d(pole_h, kiosk_t, Vector3(0.0, 7.24, -0.66), PI, Vector2(8.3, 3.55))
	if has_mall:
		# 运河中轴轻盈现代品牌空中光廊（纤细双墩 + 3.4u 窄幅蓝金 LED 丝带，优雅通透）
		var arch_z: float = -58.0
		var span_x: float = CANAL_HALF_W + 5.5
		_tbs(_buildings_root, Vector3(1.6, 0.85, 1.6), Vector3(-span_x, 0.42, arch_z), _mat_trim_light, true)
		_tbs(_buildings_root, Vector3(1.6, 0.85, 1.6), Vector3(span_x, 0.42, arch_z), _mat_trim_light, true)
		_tbs(_buildings_root, Vector3(0.82, 13.6, 0.82), Vector3(-span_x, 7.2, arch_z), _mat_roof_slate, true)
		_tbs(_buildings_root, Vector3(0.82, 13.6, 0.82), Vector3(span_x, 7.2, arch_z), _mat_roof_slate, true)
		_tbs(_buildings_root, Vector3(span_x * 2.0 + 1.4, 3.6, 0.72), Vector3(0.0, 12.6, arch_z), _mat_roof_slate, true)
		_tbs(_buildings_root, Vector3(span_x * 2.0 + 1.8, 0.28, 0.92), Vector3(0.0, 14.52, arch_z), _mat_led_gold, false)
		_tbs(_buildings_root, Vector3(span_x * 2.0 + 1.8, 0.24, 0.92), Vector3(0.0, 10.68, arch_z), _mat_led_gold, false)
		_tbs(_buildings_root, Vector3(span_x * 2.0 - 0.6, 3.1, 0.16), Vector3(0.0, 12.6, arch_z + 0.42), ad_mat, false)
		_tbs(_buildings_root, Vector3(span_x * 2.0 - 0.6, 3.1, 0.16), Vector3(0.0, 12.6, arch_z - 0.42), ad_mat, false)
		_add_ad_sign_label3d(_buildings_root, brand_t, Vector3(0.0, 12.65, arch_z + 0.78), 0.0, Vector2(span_x * 2.0 - 0.6, 3.1))
		_add_ad_sign_label3d(_buildings_root, brand_t, Vector3(0.0, 12.65, arch_z - 0.78), PI, Vector2(span_x * 2.0 - 0.6, 3.1))
		# 3 档公司全城飞艇霸屏且同时有单品广宣时，跨河光廊额外挂出产品热推副横幅
		if int(ad_info.get("company_ad_tier", 0)) >= 3 and int(ad_info.get("active_count", 0)) > 0:
			_register_ad_banner_anchor(Vector3(0.0, 18.8, arch_z), "arch")

func _build_zgc_metro_hubs() -> void:
	# 北京海淀「中关村站 / 知春路站」现代玻璃拱棚交通枢纽（2009年地铁4号线开通起升级发光玻璃地铁站，此前为海淀公交快速站台）
	var metro_open: bool = _era_year() >= 2009
	var hubs: Array = [
		{"pos": Vector3(-29.8, 0.22, -100.0), "name": "中关村地铁站", "sub": "4号线 · 科创枢纽"},
		{"pos": Vector3(29.8, 0.22, 54.0), "name": "知春路地铁站", "sub": "10号线 · 电子城口"},
	]
	for hi in range(hubs.size()):
		var h_d: Dictionary = hubs[hi]
		var p: Vector3 = h_d["pos"]
		# 紧凑玻璃钢构候车/地铁进站罩棚（宽 4.2u，长 10.6u，严格贴合运河步道外缘不压车道与建筑）
		_tbs(_buildings_root, Vector3(4.4, 0.35, 10.8), p + Vector3(0.0, 0.18, 0.0), _mat_trim_light, false)
		_tbs(_buildings_root, Vector3(3.6, 2.9, 9.2), p + Vector3(0.0, 1.80, 0.0), _mat_skylight_glass, true)
		_tbs(_buildings_root, Vector3(4.3, 0.34, 10.2), p + Vector3(0.0, 3.38, 0.0), _mat_metal_bright, true)
		var bar_m: Material = _mat_mint_glow if metro_open else _mat_trim_blue
		_tbs(_buildings_root, Vector3(4.46, 0.24, 10.35), p + Vector3(0.0, 3.60, 0.0), bar_m, false)
		# 标志性北京地铁高标立柱灯箱（立于罩棚外角，绝不挡门或穿插顶棚檐口）
		var sign_x: float = p.x + (-1.9 if p.x < 0.0 else 1.9)
		var sign_z: float = p.z + (-6.8 if hi == 0 else 6.8)
		_tbs(_buildings_root, Vector3(0.38, 8.4, 0.38), Vector3(sign_x, 4.4, sign_z), _mat_dark_iron, false)
		_tbs(_buildings_root, Vector3(2.05, 1.55, 0.52), Vector3(sign_x, 8.55, sign_z), _mat_dark_iron, true)
		_tbs(_buildings_root, Vector3(1.85, 1.28, 0.62), Vector3(sign_x, 8.55, sign_z), bar_m, false)
		_tbs(_buildings_root, Vector3(2.15, 0.20, 0.60), Vector3(sign_x, 9.42, sign_z), bar_m, false)
		if metro_open and hi == 0:
			_map_label_anchors.append({
				"kind": "landmark_public",
				"id": -16,
				"title": String(h_d["name"]),
				"sub": String(h_d["sub"]),
				"world_pos": Vector3(sign_x, 10.6, sign_z),
				"mid_pos": Vector3(sign_x, 6.2, sign_z),
				"priority": 1,
			})

func _register_ad_banner_anchor(world_pos: Vector3, spot: String) -> void:
	if state == null:
		return
	var cnt: int = int(_ad_summary.get("active_count", 0))
	var co_t: int = int(_ad_summary.get("company_ad_tier", 0))
	var has_expo: bool = bool(_ad_summary.get("has_expo", false))
	if cnt <= 0 and co_t <= 0 and not has_expo:
		return
	var feat_nm: String = String(_ad_summary.get("featured_name", ""))
	var feat_lbl: String = String(_ad_summary.get("featured_tier_label", ""))
	var feat_pct: int = int(_ad_summary.get("featured_boost_pct", 0))
	var co_short: String = String(_ad_summary.get("company_ad_short", ""))
	var co_pct: int = int(_ad_summary.get("company_ad_sales_pct", 0))
	var slogan: String = String(_ad_summary.get("company_ad_slogan", ""))
	var title_txt: String = ""
	var tag_s: String = ""
	var sub_s: String = ""
	if co_t > 0 and spot != "arch":
		var co_lbl: String = state.company_name.left(7)
		title_txt = ("%s · %s" % [co_lbl, slogan]) if not slogan.is_empty() else ("品牌广告 · %s" % co_lbl)
		tag_s = "%s+%d%%" % [co_short, co_pct]
		if cnt > 0:
			sub_s = "全线销量+%d%% · 叠加%d款单品广宣（点击调广告）" % [co_pct, cnt]
		else:
			sub_s = "全城品牌曝光中 · 月增声望（点击调广告）"
	elif not feat_nm.is_empty():
		var short_nm: String = feat_nm.left(9) + ("…" if feat_nm.length() > 9 else "")
		title_txt = "广告 · %s" % short_nm
		tag_s = "%s+%d%%" % [feat_lbl, feat_pct]
		sub_s = "%s · 共%d款在投（点击调广告）" % [state.company_name.left(8), cnt] if cnt > 1 else ("%s 品牌曝光中（点击调广告）" % state.company_name.left(8))
	else:
		title_txt = "%s 展销热卖" % state.company_name.left(6)
		tag_s = "展销会+14%"
		sub_s = "%s 展销订货会热卖中（点击调广告）" % state.company_name.left(8)
	_map_label_anchors.append({
		"kind": "ad_banner",
		"id": -100,
		"spot": spot,
		"caption": (slogan if not slogan.is_empty() else state.company_name) if co_t > 0 and spot != "arch" else (feat_nm if not feat_nm.is_empty() else state.company_name),
		"title": title_txt,
		"tag": tag_s,
		"sub": sub_s,
		"world_pos": world_pos,
		"mid_pos": world_pos - Vector3(0.0, 4.0, 0.0),
		"priority": 4 if spot != "arch" else 3,
	})

func _build_terraced_community_lot(center: Vector3, lot_i: int) -> float:
	# 早期未开发高层地块：千人小镇式精修海淀住宅社区（多进退体量 + 石材勒脚 + 棋盘式 3D 凹凸阳台/窗框 + 外凸竖向楼梯间玻璃塔 + 庭院木椅灯柱 + 围墙牌坊门楼）
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.7, LOT_D - 2.0), Vector3(0.0, 0.35, 0.0), _mat_concrete)
	_add_courtyard_wall(root_n, LOT_W - 3.6, LOT_D - 3.6, 0.7)

	# 6 套互不重复的海淀社区/校园生活街区变体（覆盖 1984 全部 5 处未开盘非空地，绝无相邻撞脸）
	var variant: int = (lot_i * 5 + (lot_i / 4)) % 6
	var res_h: float = 20.0
	if variant == 0:
		# 双排精修花园板楼 + 中央绿地庭院步道与长椅（参考图运河两岸双栋住宅组团）
		_tbs(root_n, Vector3(36.0, 0.24, 12.0), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(5.2, 0.28, 12.2), Vector3(0.0, 0.84, 0.0), _mat_trim_light, false)
		for bx_c in [-8.5, 8.5]:
			_tbs(root_n, Vector3(3.2, 0.45, 0.95), Vector3(bx_c, 1.15, 2.2), _mat_timber, false)
			_tbs(root_n, Vector3(3.2, 0.45, 0.95), Vector3(bx_c, 1.15, -2.2), _mat_timber, false)

		# 北排高层板楼（1984 暖红砖青瓦院所感 -> 2000+ 现代白石板楼）
		var n_ctr: Vector3 = Vector3(0.0, 0.7 + 1.2 + 8.0, -16.8)
		var wall_v0: Material = _mat_mall_brick if _map_era() == 0 else _mat_housing_wall
		var roof_v0: Material = _mat_civic_roof_sage if _map_era() == 0 else _mat_roof_warm
		_tbs(root_n, Vector3(40.8, 1.25, 15.2), Vector3(0.0, 1.32, -16.8), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 16.0, 14.5), n_ctr, wall_v0)
		_tbs(root_n, Vector3(13.6, 16.2, 15.4), Vector3(0.0, n_ctr.y, -16.8), wall_v0, true)
		_add_horizontal_bands(root_n, 40.0, 16.0, 14.5, n_ctr, 4, 0.34, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 16.0, 14.5, n_ctr, 1.0, lot_i * 19 + 1)
		_add_apartment_balconies(root_n, 40.0, 16.0, 14.5, n_ctr, -1.0, lot_i * 19 + 2)
		_add_3d_punched_windows(root_n, 40.0, 16.0, 14.5, n_ctr, 1, 3, lot_i * 19 + 5, false, 12, 4)
		_add_stair_core_and_entry(root_n, 40.0, 16.0, 14.5, n_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 40.0, 14.5, 0.7 + 1.2 + 16.0, Vector2(0.0, -16.8), roof_v0, _mat_concrete, "service")

		# 南排错落板楼
		var s_ctr: Vector3 = Vector3(0.0, 0.7 + 1.2 + 6.4, 16.8)
		_tbs(root_n, Vector3(40.8, 1.25, 15.2), Vector3(0.0, 1.32, 16.8), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 12.8, 14.5), s_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 40.0, 12.8, 14.5, s_ctr, 3, 0.34, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 12.8, 14.5, s_ctr, 1.0, lot_i * 19 + 3)
		_add_apartment_balconies(root_n, 40.0, 12.8, 14.5, s_ctr, -1.0, lot_i * 19 + 4)
		_add_3d_punched_windows(root_n, 40.0, 12.8, 14.5, s_ctr, 1, 3, lot_i * 19 + 6, false, 12, 3)
		_add_stair_core_and_entry(root_n, 40.0, 12.8, 14.5, s_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 40.0, 14.5, 0.7 + 1.2 + 12.8, Vector2(0.0, 16.8), _mat_roof_warm, _mat_concrete, "service")
		_scatter_lot_trees(root_n, [Vector3(-13.5, 0.8, 0.0), Vector3(-4.5, 0.8, 0.0), Vector3(13.5, 0.8, 0.0)])
		res_h = 21.0
	elif variant == 1:
		# 阶梯退台花园公寓（三层错落露台 + 棋盘阳台 + 3D 凹窗 + 木格栅雨棚入口 + 屋顶花园）
		var b1_ctr: Vector3 = Vector3(0.0, 5.1, 0.0)
		_tbs(root_n, Vector3(40.8, 1.2, 40.8), Vector3(0.0, 1.3, 0.0), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 8.8, 40.0), b1_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 40.0, 8.8, 40.0, b1_ctr, 2, 0.36, 0.44, _mat_trim_light)
		_add_3d_punched_windows(root_n, 40.0, 8.8, 40.0, b1_ctr, 5, 2, lot_i * 23 + 5, false, 15, 2)
		_add_parapet_roof(root_n, 40.0, 40.0, 9.5, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
		_add_terrace_planters(root_n, 38.4, 38.4, 9.8, Vector2.ZERO, _mat_trim_light)
		_add_entrance_canopy(root_n, 40.0, 40.0, 0.7, 1.0, _mat_roof_warm, _mat_trim_light)

		var b2_ctr: Vector3 = Vector3(-2.0, 14.0, -4.0)
		_add_box(root_n, Vector3(30.0, 9.0, 28.0), b2_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 30.0, 9.0, 28.0, b2_ctr, 2, 0.36, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 30.0, 9.0, 28.0, b2_ctr, 1.0, lot_i * 23 + 9)
		_add_3d_punched_windows(root_n, 30.0, 9.0, 28.0, b2_ctr, 4, 4, lot_i * 23 + 10, false, 14, 2)
		_add_parapet_roof(root_n, 30.0, 28.0, 18.5, Vector2(-2.0, -4.0), _mat_trim_light, _mat_concrete, "none")
		_add_terrace_planters(root_n, 28.4, 26.4, 18.8, Vector2(-2.0, -4.0), _mat_trim_light)
		# 一层退台屋顶设备（天线桅杆 + 排风管群）
		_add_roof_equipment_kit(root_n, Vector3(-16.5, 0.0, 14.0), 18.5 + 0.32, 2, lot_i * 23 + 17)

		var b3_ctr: Vector3 = Vector3(-4.0, 22.75, -7.0)
		_add_box(root_n, Vector3(20.0, 8.5, 18.0), b3_ctr, _mat_stone_tower)
		_add_3d_punched_windows(root_n, 20.0, 8.5, 18.0, b3_ctr, 3, 2, lot_i * 23 + 13, false)
		_add_parapet_roof(root_n, 20.0, 18.0, 27.0, Vector2(-4.0, -7.0), _mat_roof_warm, _mat_concrete, "service")
		_scatter_lot_trees(root_n, [Vector3(13.0, 9.8, 13.0), Vector3(-18.0, 0.7, 22.0), Vector3(18.0, 0.7, -22.0)])
		res_h = 29.0
	elif variant == 2:
		# 围合庭院社区（L形低层花园公寓 + 拐角小高层点楼 + 中心草坪与木椅 + 楼梯玻璃核心筒）
		_tbs(root_n, Vector3(19.0, 0.25, 19.0), Vector3(6.0, 0.82, -2.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(3.4, 0.45, 1.0), Vector3(6.0, 1.15, -2.0), _mat_timber, false)

		var w1_ctr: Vector3 = Vector3(0.0, 6.7, -18.5)
		_tbs(root_n, Vector3(40.8, 1.1, 14.2), Vector3(0.0, 1.25, -18.5), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 11.2, 13.5), w1_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 40.0, 11.2, 13.5, w1_ctr, 2, 0.34, 0.40, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 11.2, 13.5, w1_ctr, 1.0, lot_i * 29 + 1)
		_add_3d_punched_windows(root_n, 40.0, 11.2, 13.5, w1_ctr, 5, 2, lot_i * 29 + 2, false, 14, 2)
		_add_stair_core_and_entry(root_n, 40.0, 11.2, 13.5, w1_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 40.0, 13.5, 12.3, Vector2(0.0, -18.5), _mat_roof_warm, _mat_concrete, "service")

		var w2_ctr: Vector3 = Vector3(-13.8, 6.7, 4.5)
		_add_box(root_n, Vector3(13.5, 11.2, 33.0), w2_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 13.5, 11.2, 33.0, w2_ctr, 2, 0.34, 0.40, _mat_trim_light)
		_add_3d_punched_windows(root_n, 13.5, 11.2, 33.0, w2_ctr, 2, 3, lot_i * 29 + 5, false, 15, 2)
		_add_parapet_roof(root_n, 13.5, 33.0, 12.3, Vector2(-13.8, 4.5), _mat_roof_warm, _mat_concrete, "none")
		# 西翼屋顶设备（天线桅杆 + 排风管群）
		_add_roof_equipment_kit(root_n, Vector3(-13.8, 0.0, 4.5), 12.3 + 0.32, 2, lot_i * 29 + 13)

		var pt_ctr: Vector3 = Vector3(11.0, 11.85, 12.0)
		_tbs(root_n, Vector3(18.8, 1.2, 18.8), Vector3(11.0, 1.3, 12.0), _mat_trim_light, true)
		_add_box(root_n, Vector3(18.0, 21.5, 18.0), pt_ctr, _mat_stone_tower)
		_add_horizontal_bands(root_n, 18.0, 21.5, 18.0, pt_ctr, 5, 0.38, 0.46, _mat_trim_light)
		_add_apartment_balconies(root_n, 18.0, 21.5, 18.0, pt_ctr, 1.0, lot_i * 29 + 9)
		_add_apartment_balconies(root_n, 18.0, 21.5, 18.0, pt_ctr, -1.0, lot_i * 29 + 11)
		_add_3d_punched_windows(root_n, 18.0, 21.5, 18.0, pt_ctr, 3, 3, lot_i * 29 + 12, false, 12, 5)
		_add_stair_core_and_entry(root_n, 18.0, 21.5, 18.0, pt_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 18.0, 18.0, 22.6, Vector2(11.0, 12.0), _mat_roof_warm, _mat_concrete, "service")
		_scatter_lot_trees(root_n, [Vector3(2.0, 0.8, -1.0), Vector3(11.0, 0.8, -5.0), Vector3(2.0, 0.8, 8.0)])
		res_h = 26.0
	elif variant == 3:
		# 变体 3：海淀红砖院所家属院四合庭院（4 栋错落暖砖小楼围合中心林荫读书亭）
		_tbs(root_n, Vector3(22.0, 0.24, 24.0), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(4.8, 2.8, 4.8), Vector3(0.0, 2.2, 0.0), _mat_timber, false)
		_tbs(root_n, Vector3(6.0, 0.5, 6.0), Vector3(0.0, 3.85, 0.0), _mat_roof_warm, false)
		for zp3 in [-19.5, 19.5]:
			var h3_n: float = 11.4 if zp3 < 0.0 else 9.2
			var c3_n: Vector3 = Vector3(0.0, 0.7 + h3_n * 0.5, zp3)
			_add_box(root_n, Vector3(36.0, h3_n, 11.5), c3_n, _mat_mall_brick)
			_add_3d_punched_windows(root_n, 36.0, h3_n, 11.5, c3_n, 5, 2, lot_i * 31 + int(absf(zp3)), false, 15, 2)
			_add_parapet_roof(root_n, 36.0, 11.5, 0.7 + h3_n, Vector2(0.0, zp3), _mat_civic_roof_sage, _mat_roof_slate, "none")
			# 红砖楼屋顶设备（空调外机 + 排风管 + 天线）
			_add_roof_equipment_kit(root_n, Vector3(0.0, 0.0, zp3), 0.7 + h3_n + 0.32, 0 if zp3 < 0.0 else 1, lot_i * 31 + int(absf(zp3)))
		# 南侧临街红砖楼主入口门廊 + 台阶
		_add_entrance_porch(root_n, Vector3(0.0, 0.0, 25.25), 12.0, 0.7, Vector3(0.0, 0.0, 1.0), _mat_mall_roof, _mat_trim_bronze)
		for xp3 in [-16.5, 16.5]:
			var c3_s: Vector3 = Vector3(xp3, 0.7 + 4.4, 0.0)
			_add_box(root_n, Vector3(10.0, 8.8, 22.0), c3_s, _mat_housing_plaster_warm)
			_add_3d_punched_windows(root_n, 10.0, 8.8, 22.0, c3_s, 2, 3, lot_i * 31 + int(absf(xp3)), false, 15, 2)
			_add_parapet_roof(root_n, 10.0, 22.0, 9.5, Vector2(xp3, 0.0), _mat_roof_warm, _mat_concrete, "none")
		_scatter_lot_trees(root_n, [Vector3(-6.5, 0.8, -6.5), Vector3(6.5, 0.8, 6.5), Vector3(-6.5, 0.8, 6.5), Vector3(6.5, 0.8, -6.5)])
		res_h = 15.0
	elif variant == 4:
		# 变体 4：对角双点式高层公寓 + 临街便民商业底商群
		_add_box(root_n, Vector3(40.0, 4.4, 42.0), Vector3(0.0, 2.9, 0.0), _mat_civic_cream)
		_add_shopfront_podium(root_n, 40.0, 42.0, 0.7, lot_i + 17)
		_add_parapet_roof(root_n, 40.0, 42.0, 5.1, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
		var d4a_ctr: Vector3 = Vector3(-9.5, 5.1 + 10.0, -9.5)
		_add_box(root_n, Vector3(16.5, 20.0, 17.0), d4a_ctr, _mat_housing_plaster)
		_add_apartment_balconies(root_n, 16.5, 20.0, 17.0, d4a_ctr, 1.0, lot_i * 37 + 3)
		_add_3d_punched_windows(root_n, 16.5, 20.0, 17.0, d4a_ctr, 3, 3, lot_i * 37 + 5, false, 15, 4)
		_add_parapet_roof(root_n, 16.5, 17.0, 25.1, Vector2(-9.5, -9.5), _mat_civic_roof_sage, _mat_roof_slate, "service")
		var d4b_ctr: Vector3 = Vector3(10.0, 5.1 + 7.6, 10.0)
		_add_box(root_n, Vector3(15.5, 15.2, 16.0), d4b_ctr, _mat_stone_tower)
		_add_apartment_balconies(root_n, 15.5, 15.2, 16.0, d4b_ctr, -1.0, lot_i * 37 + 9)
		_add_3d_punched_windows(root_n, 15.5, 15.2, 16.0, d4b_ctr, 3, 3, lot_i * 37 + 11, false, 15, 3)
		_add_parapet_roof(root_n, 15.5, 16.0, 20.3, Vector2(10.0, 10.0), _mat_trim_bronze, _mat_roof_slate, "garden")
		_scatter_lot_trees(root_n, [Vector3(10.0, 5.2, -10.0), Vector3(-10.0, 5.2, 10.0)])
		res_h = 27.5
	else:
		# 变体 5：开口向南 U 形叠翠步行社区 + 阳光口袋公园与长椅
		_tbs(root_n, Vector3(24.0, 0.24, 24.0), Vector3(0.0, 0.82, 10.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(4.0, 0.45, 1.0), Vector3(-5.0, 1.15, 12.0), _mat_timber, false)
		_tbs(root_n, Vector3(4.0, 0.45, 1.0), Vector3(5.0, 1.15, 12.0), _mat_timber, false)
		var u5_n: Vector3 = Vector3(0.0, 0.7 + 8.6, -16.5)
		_add_box(root_n, Vector3(40.0, 17.2, 15.0), u5_n, _mat_housing_plaster_warm)
		_add_horizontal_bands(root_n, 40.0, 17.2, 15.0, u5_n, 4, 0.34, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 17.2, 15.0, u5_n, 1.0, lot_i * 41 + 1)
		_add_parapet_roof(root_n, 40.0, 15.0, 17.9, Vector2(0.0, -16.5), _mat_roof_warm, _mat_concrete, "service")
		for ux5 in [-15.5, 15.5]:
			var uh5: float = 12.6 if ux5 < 0.0 else 10.4
			var uc5: Vector3 = Vector3(ux5, 0.7 + uh5 * 0.5, 6.0)
			_add_box(root_n, Vector3(11.0, uh5, 28.0), uc5, _mat_civic_cream if ux5 < 0.0 else _mat_housing_wall)
			_add_3d_punched_windows(root_n, 11.0, uh5, 28.0, uc5, 2, 4, lot_i * 41 + int(absf(ux5)), false, 15, 3)
			_add_parapet_roof(root_n, 11.0, 28.0, 0.7 + uh5, Vector2(ux5, 6.0), _mat_civic_roof_sage if ux5 < 0.0 else _mat_roof_warm, _mat_concrete, "none")
			# 侧翼屋顶设备（天线桅杆 + 排风管群）
			_add_roof_equipment_kit(root_n, Vector3(ux5, 0.0, 6.0), 0.7 + uh5 + 0.32, 2 if ux5 < 0.0 else 3, lot_i * 41 + int(absf(ux5)))
		_scatter_lot_trees(root_n, [Vector3(0.0, 0.8, 4.0), Vector3(-6.0, 0.8, 17.5), Vector3(6.0, 0.8, 17.5)])
		res_h = 20.5
	return res_h

func _build_island_era_barricades() -> void:
	# 未到开放年代的跨云海副岛桥头直接合批至 _batch_root（保持 _buildings_root 严格 48 街区节点、零额外 Draw Call）
	if _batch_root == null:
		return
	var yr: int = _era_year()
	var gates: Array[Dictionary] = [
		{"open_year": 1992, "pos": Vector3(202.0, 0.25, -80.0), "ew": true},
		{"open_year": 2000, "pos": Vector3(-96.0, 0.25, -264.0), "ew": false},
		{"open_year": 2000, "pos": Vector3(96.0, 0.25, -264.0), "ew": false},
		{"open_year": 2010, "pos": Vector3(-202.0, 0.25, 40.0), "ew": true},
	]
	for g in gates:
		if yr >= int(g["open_year"]):
			continue
		var gp: Vector3 = g["pos"] as Vector3
		var is_ew: bool = bool(g["ew"])
		var rot_v: Vector3 = Vector3(0.0, PI * 0.5, 0.0) if is_ew else Vector3.ZERO
		# 横向双层黑黄警戒栏杆 + 两侧门柱 + 警示灯球（清晰提示该新区尚未通车）
		_tbs(_batch_root, Vector3(11.6, 0.42, 0.42), gp + Vector3(0.0, 1.55, 0.0), _mat_safety_yellow, false, rot_v)
		_tbs(_batch_root, Vector3(11.6, 0.32, 0.36), gp + Vector3(0.0, 0.85, 0.0), _mat_dark_iron, false, rot_v)
		for sx_g in [-5.4, 0.0, 5.4]:
			var off_p: Vector3 = Vector3(0.0, 0.0, sx_g) if is_ew else Vector3(sx_g, 0.0, 0.0)
			_tbs(_batch_root, Vector3(0.55, 2.2, 0.55), gp + off_p + Vector3(0.0, 1.1, 0.0), _mat_dark_iron, false)
			_sph(_batch_root, 0.34, gp + off_p + Vector3(0.0, 2.42, 0.0), _mat_safety_yellow)


func _build_wonder_beacons() -> void:
	# P1 后期战略产业奇观 3D 天际线升阶：全部合批至 _batch_root，保持 _buildings_root 严格 48 街区节点零增加
	if _batch_root == null or state == null or state.wonders_built.is_empty():
		return
	var target_lid: int = -1
	for s_v in state.owned_sites:
		var s: Dictionary = s_v as Dictionary
		if String(s.get("mode", "")) == "constructing" or String(s.get("mode", "")) == "land_only":
			continue
		if target_lid < 0:
			target_lid = int(s.get("landmark_id", -1))
		if String(s.get("role", "")) == "hq":
			target_lid = int(s.get("landmark_id", -1))
			break
	if target_lid < 0 or not _landmark_boxes.has(target_lid):
		return
	var info: Dictionary = _landmark_boxes[target_lid] as Dictionary
	var aabb: AABB = info["aabb"] as AABB
	var cx: float = aabb.position.x + aabb.size.x * 0.5
	var cz: float = aabb.position.z + aabb.size.z * 0.5
	var top_y: float = maxf(24.0, aabb.position.y + aabb.size.y - 3.0)
	var base_pos: Vector3 = Vector3(cx, top_y, cz)
	if state.wonders_built.has("chip_fab"):
		# 国产先进芯片产线：四角外扩琥珀金晶圆光塔（避开主楼体遮挡）+ 地面金色护环
		var c_off: float = 20.5
		for ox in [-c_off, c_off]:
			for oz in [-c_off, c_off]:
				_cyl(_batch_root, 1.35, 18.0, Vector3(cx + ox, 9.5, cz + oz), _mat_trim_bronze, false)
				_cyl(_batch_root, 1.65, 2.2, Vector3(cx + ox, 19.2, cz + oz), _mat_hq_gold, false)
				_sph(_batch_root, 2.25, Vector3(cx + ox, 22.0, cz + oz), _mat_led_gold)
		_tbs(_batch_root, Vector3(46.0, 1.2, 46.0), Vector3(cx, 1.4, cz), _mat_led_gold, false)
	if state.wonders_built.has("ai_compute"):
		# 超算大模型基地：贴合屋顶上方的明亮金玻算力光环（16 段远景醒目）+ 双侧数据尖塔
		var ring_y: float = top_y + 3.6
		for seg_i in range(16):
			var ang: float = float(seg_i) * (TAU / 16.0)
			var rx: float = cx + cos(ang) * 19.5
			var rz: float = cz + sin(ang) * 19.5
			_tbs(_batch_root, Vector3(8.2, 1.5, 1.7), Vector3(rx, ring_y, rz), _mat_skylight_glass, false, Vector3(0.0, -ang + PI * 0.5, 0.0))
			_tbs(_batch_root, Vector3(7.9, 0.50, 2.0), Vector3(rx, ring_y + 0.95, rz), _mat_led_gold, false, Vector3(0.0, -ang + PI * 0.5, 0.0))
		_cyl(_batch_root, 0.95, 16.0, Vector3(cx - 10.0, top_y + 6.5, cz), _mat_skylight_glass, false)
		_cyl(_batch_root, 0.95, 16.0, Vector3(cx + 10.0, top_y + 6.5, cz), _mat_skylight_glass, false)
		_sph(_batch_root, 1.5, Vector3(cx - 10.0, top_y + 15.2, cz), _mat_led_gold)
		_sph(_batch_root, 1.5, Vector3(cx + 10.0, top_y + 15.2, cz), _mat_led_gold)
	if state.wonders_built.has("global_hq"):
		# 全球科创地标总部：紧凑阶梯鎏金冠顶 + 26 米地标尖塔 + 发光星冠灯球
		_tbs(_batch_root, Vector3(22.0, 2.2, 22.0), base_pos + Vector3(0.0, 1.2, 0.0), _mat_hq_gold, false)
		_tbs(_batch_root, Vector3(14.5, 2.2, 14.5), base_pos + Vector3(0.0, 4.4, 0.0), _mat_led_gold, false)
		_cyl(_batch_root, 1.85, 11.0, base_pos + Vector3(0.0, 10.8, 0.0), _mat_hq_gold, false)
		_cyl(_batch_root, 1.0, 16.0, base_pos + Vector3(0.0, 22.5, 0.0), _mat_led_gold, false)
		_sph(_batch_root, 2.9, base_pos + Vector3(0.0, 31.8, 0.0), _mat_led_gold)


func _build_future_reserve_lot(center: Vector3, lot_i: int) -> float:
	# 未来年代待挂牌储备用地：低饱和冷灰平整规划地坪 + 四周低矮警示界桩 + 中央规划十字标，
	# 视觉上与永久生态公园（茂密树冠绿地）及已开放亮金待拍净地彻底区分！
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_concrete)
	_tbs(root_n, Vector3(LOT_W - 7.6, 0.22, LOT_D - 7.6), Vector3(0.0, 0.82, 0.0), _mat_stone_tower, false)
	# 内部规划虚线方框（暗灰细框）+ 四角低矮警戒界桩
	var hw: float = LOT_W * 0.5 - 4.2
	var hd: float = LOT_D * 0.5 - 4.2
	for sx_f in [-1.0, 1.0]:
		_tbs(root_n, Vector3(0.32, 0.52, LOT_D - 9.0), Vector3(sx_f * hw, 1.02, 0.0), _mat_dark_iron, false)
	for sz_f in [-1.0, 1.0]:
		_tbs(root_n, Vector3(LOT_W - 9.0, 0.52, 0.32), Vector3(0.0, 1.02, sz_f * hd), _mat_dark_iron, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tbs(root_n, Vector3(0.82, 1.75, 0.82), Vector3(sx * hw, 1.60, sz * hd), _mat_dark_iron, false)
			_tbs(root_n, Vector3(0.88, 0.28, 0.88), Vector3(sx * hw, 2.55, sz * hd), _mat_safety_yellow, false)
	# 中央简约规划定位十字（无公园树林，一眼识别为待开发规划储备地）
	var cross_l: float = 13.0 if (lot_i % 2 == 0) else 15.0
	_tbs(root_n, Vector3(cross_l, 0.08, 0.55), Vector3(0.0, 0.96, 0.0), _mat_trim_light, false)
	_tbs(root_n, Vector3(0.55, 0.08, cross_l), Vector3(0.0, 0.96, 0.0), _mat_trim_light, false)
	_cyl(root_n, 1.2, 0.14, Vector3(0.0, 0.98, 0.0), _mat_dark_iron, false)
	return 6.0

func _build_vacant_reserve_lot(center: Vector3, lot_name: String, lot_i: int, is_land_only: bool = false, zone_type: String = "mixed") -> float:
	# 真正一眼可辨的可拍购待建净地（vs 我方已拍囤地待开工私产工地）：
	# 1. 平整夯实建设用地（沙赭压实土坪 + 建筑放线网格 + 四周低矮工地安全围挡与发光金边界标）
	# 2. 临街双柱土地出让规划公示牌 + 测绘界桩旗 + 少量预制建材/活动板房（绝不伪装成已建高楼或停车场！）
	# 3. 玩家拍下囤地（is_land_only）后立即升级为「深墨绿+香槟金私产围墙 + 我方金旗 + 迷你待工塔吊 + 放线基坑」
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_concrete)

	var pad_w: float = LOT_W - 7.6
	var pad_d: float = LOT_D - 7.6
	var hw: float = pad_w * 0.5 + 0.6
	var hd: float = pad_d * 0.5 + 0.6
	var kind: int = lot_i % 3

	# 1. 地块平整净地地表（主区夯实建设黄土坪 + 周围保留整洁石材人行道缘）
	if kind == 1 and not is_land_only:
		# 草地退边 + 中央大片平整可建土坪
		_tbs(root_n, Vector3(LOT_W - 5.2, 0.20, LOT_D - 5.2), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(pad_w - 3.6, 0.28, pad_d - 3.6), Vector3(0.0, 0.88, 0.0), _mat_vacant_earth, false)
	else:
		_tbs(root_n, Vector3(pad_w, 0.26, pad_d), Vector3(0.0, 0.85, 0.0), _mat_vacant_earth, false)

	# 2. 清晰建筑测绘放线网格（白色石灰定位线 + 中央建筑红线框，俯瞰与近景一眼识出“可盖楼的空地”！）
	var grid_w: float = pad_w - 11.0
	var grid_d: float = pad_d - 13.0
	var line_mat: Material = _mat_led_gold if is_land_only else _mat_road_mark
	for sz_l in [-1.0, 1.0]:
		_tbs(root_n, Vector3(grid_w, 0.06, 0.42), Vector3(0.0, 1.03, sz_l * grid_d * 0.5), line_mat, false)
	for sx_l in [-1.0, 1.0]:
		_tbs(root_n, Vector3(0.42, 0.06, grid_d), Vector3(sx_l * grid_w * 0.5, 1.03, 0.0), line_mat, false)
	# 内部十字测绘轴线 + 中心红线标点
	_tbs(root_n, Vector3(grid_w * 0.88, 0.05, 0.24), Vector3(0.0, 1.02, 0.0), _mat_road_mark, false)
	_tbs(root_n, Vector3(0.24, 0.05, grid_d * 0.88), Vector3(0.0, 1.02, 0.0), _mat_road_mark, false)
	_cyl(root_n, 1.5, 0.08, Vector3(0.0, 1.04, 0.0), _mat_hq_gold if is_land_only else _mat_safety_yellow, false)

	# 3. 四周工地安全围挡（待拍：按规划业态着顶梁色——商业翠绿/科研蔚蓝/工业琥珀/商办鎏金；已拍囤地：深墨绿私产围墙+香槟金压顶）
	var zone_accent: Material = _mat_hq_gold
	if zone_type == "mall":
		zone_accent = _mat_hoarding_emerald
	elif zone_type == "rd_office":
		zone_accent = _mat_trim_blue
	elif zone_type == "factory":
		zone_accent = _mat_safety_yellow
	var fence_mat: Material = _mat_hoarding_emerald if is_land_only else _mat_trim_light
	var cap_mat: Material = _mat_hq_gold if is_land_only else zone_accent
	var post_mat: Material = _mat_hq_gold if is_land_only else _mat_dark_iron
	var f_h: float = 1.65 if is_land_only else 1.25
	# 东西围挡
	for sx in [-1.0, 1.0]:
		_tbs(root_n, Vector3(0.44, f_h, pad_d + 0.8), Vector3(sx * hw, 0.72 + f_h * 0.5, 0.0), fence_mat, true)
		_tbs(root_n, Vector3(0.56, 0.24, pad_d + 1.0), Vector3(sx * hw, 0.72 + f_h + 0.08, 0.0), cap_mat, false)
		for pz in range(-int(hd) + 4, int(hd), 11):
			_tbs(root_n, Vector3(0.68, f_h + 0.48, 0.68), Vector3(sx * hw, 0.72 + (f_h + 0.48) * 0.5, float(pz)), post_mat, false)
	# 北围挡（完整）+ 南围挡（中间留出宽阔施工车辆出入口）
	_tbs(root_n, Vector3(pad_w + 1.2, f_h, 0.44), Vector3(0.0, 0.72 + f_h * 0.5, -hd), fence_mat, true)
	_tbs(root_n, Vector3(pad_w + 1.4, 0.24, 0.56), Vector3(0.0, 0.72 + f_h + 0.08, -hd), cap_mat, false)
	for side_g in [-1.0, 1.0]:
		var seg_x_len: float = pad_w * 0.34
		var seg_x_pos: float = side_g * (pad_w * 0.5 - seg_x_len * 0.5 + 0.5)
		_tbs(root_n, Vector3(seg_x_len, f_h, 0.44), Vector3(seg_x_pos, 0.72 + f_h * 0.5, hd), fence_mat, true)
		_tbs(root_n, Vector3(seg_x_len + 0.12, 0.24, 0.56), Vector3(seg_x_pos, 0.72 + f_h + 0.08, hd), cap_mat, false)
	# 入口双立柱 + 夜间微光警示灯球（让待拍空地在黄昏和夜晚也极其醒目！）
	for gx in [-5.8, 5.8]:
		_tbs(root_n, Vector3(0.88, 2.8, 0.88), Vector3(gx, 2.12, hd), post_mat, true)
		_sph(root_n, 0.42, Vector3(gx, 3.72, hd), _mat_led_gold if is_land_only else _mat_lamp_bulb)
	# V2.8 高辨识度古铜鎏金外轮廓灯带（让 16 块可建储备空地在全景云海沙盘上一眼可辨）
	for sx_b in [-1.0, 1.0]:
		_tbs(root_n, Vector3(0.45, 0.16, LOT_D - 3.4), Vector3(sx_b * (LOT_W * 0.5 - 1.5), 0.78, 0.0), _mat_led_gold, false)
	for sz_b in [-1.0, 1.0]:
		_tbs(root_n, Vector3(LOT_W - 3.4, 0.16, 0.45), Vector3(0.0, 0.78, sz_b * (LOT_D * 0.5 - 1.5)), _mat_led_gold, false)
	# 四角高亮边界灯标柱
	for csx in [-1.0, 1.0]:
		for csz in [-1.0, 1.0]:
			_tbs(root_n, Vector3(0.84, 2.4, 0.84), Vector3(csx * hw, 1.92, csz * hd), post_mat, false)
			_sph(root_n, 0.36, Vector3(csx * hw, 3.25, csz * hd), _mat_led_gold)

	# 4. 临街《中关村土地出让公示牌》（双钢柱 + 深墨绿/深铁板面 + 香槟金双横条 + 顶灯）
	var board_x: float = -12.5 if kind != 2 else 12.5
	var board_z: float = hd - 3.2
	_tbs(root_n, Vector3(0.32, 6.2, 0.32), Vector3(board_x - 3.6, 3.8, board_z), _mat_dark_iron, true)
	_tbs(root_n, Vector3(0.32, 6.2, 0.32), Vector3(board_x + 3.6, 3.8, board_z), _mat_dark_iron, true)
	_tbs(root_n, Vector3(8.4, 3.8, 0.36), Vector3(board_x, 5.2, board_z), _mat_hoarding_emerald if is_land_only else _mat_dark_iron, true)
	_tbs(root_n, Vector3(8.6, 0.28, 0.44), Vector3(board_x, 7.15, board_z), _mat_hq_gold if is_land_only else _mat_safety_yellow, false)
	_tbs(root_n, Vector3(8.6, 0.22, 0.44), Vector3(board_x, 3.25, board_z), _mat_led_gold, false)
	_tbs(root_n, Vector3(6.4, 0.48, 0.44), Vector3(board_x, 5.8, board_z), _mat_led_gold, false)
	_tbs(root_n, Vector3(4.8, 0.34, 0.44), Vector3(board_x, 4.7, board_z), _mat_sign_panel, false)

	var flag_x: float = 14.2 if board_x < 0.0 else -14.2
	var flag_dir: float = 1.0 if flag_x > 0.0 else -1.0
	if is_land_only:
		# 玩家已拍囤地专属细节：与公示牌左右对称的企业金旗杆 + 带吊钩与斜拉索的迷你金色塔吊 + 项目部板房
		_cyl(root_n, 0.20, 12.5, Vector3(flag_x, 7.0, hd - 3.6), _mat_hq_gold, true)
		_tbs(root_n, Vector3(4.2, 2.2, 0.16), Vector3(flag_x + flag_dir * 2.1, 11.8, hd - 3.6), _mat_red_flag, false)
		_add_tower_crane_and_shed(root_n, -12.0, -15.0, 16.5, false, Vector3(11.0, 2.4, -17.5), _mat_hoarding_emerald)
	else:
		# 待拍空地轻量化细节（保持大片开阔平整净地感，仅在角落点缀测绘亭与少量预制管道）
		_tbs(root_n, Vector3(6.2, 2.6, 3.6), Vector3(12.5, 2.2, -18.5), _mat_trim_light, true)
		_tbs(root_n, Vector3(6.6, 0.30, 4.0), Vector3(12.5, 3.6, -18.5), _mat_civic_roof_sage, false)
		_tbs(root_n, Vector3(3.8, 0.95, 3.72), Vector3(12.5, 2.35, -18.5), _mat_window_glass_tint, false)
		# 角落整齐堆放 3 根浅灰预制水泥管与测绘旗杆
		for pi_c in range(3):
			_cyl(root_n, 0.62, 4.4, Vector3(-13.5 + float(pi_c) * 1.45, 1.55, -17.5), _mat_concrete, false, Vector3(PI * 0.5, 0.0, 0.0))
		_cyl(root_n, 0.16, 8.2, Vector3(flag_x, 4.9, hd - 3.6), _mat_metal_bright, false)
		_tbs(root_n, Vector3(3.0, 1.6, 0.14), Vector3(flag_x + flag_dir * 1.5, 7.9, hd - 3.6), zone_accent, false)

	# 仅在围挡外四角种 4 棵整齐行道树，确保地块中央 100% 视野开阔无遮挡
	_scatter_lot_trees(root_n, [
		Vector3(-23.0, 0.72, -27.5), Vector3(23.0, 0.72, -27.5),
		Vector3(-23.0, 0.72, 27.5), Vector3(23.0, 0.72, 27.5),
	])

	var sign_y: float = 13.5 if is_land_only else 7.6
	_add_roof_sign(root_n, lot_name, Vector3(0.0, sign_y, 0.0), is_land_only, false, true)
	return 16.0 if is_land_only else 9.0

func _build_constructing_lot(center: Vector3, lot_name: String, lm: Dictionary, site: Dictionary, _lot_i: int) -> float:
	# 在建自建大楼专属 3D 工地：随工期逐月拔高的混凝土主体骨架 + 墨绿防尘脚手架 + 高耸黄黑工程塔吊 + 航空警示灯
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)

	var tot_m: int = maxi(1, int(site.get("build_months_total", 9)))
	var left_m: int = clampi(int(site.get("build_months_left", 1)), 1, tot_m)
	var prog: float = clampf(float(tot_m - left_m) / float(tot_m), 0.12, 0.92)
	var floors_tgt: int = clampi(int(lm.get("floors", 16)), 8, 36)
	var max_h: float = clampf(12.0 + float(floors_tgt) * 1.15, 22.0, 48.0)
	var cur_h: float = maxf(9.0, max_h * (0.28 + prog * 0.66))

	# 1. 工地硬化底板 + 墨绿鎏金围挡
	var hw: float = LOT_W * 0.5 - 1.6
	var hd: float = LOT_D * 0.5 - 1.6
	_tbs(root_n, Vector3(LOT_W - 1.2, 0.85, LOT_D - 1.2), Vector3(0.0, 0.42, 0.0), _mat_concrete, false)
	_tbs(root_n, Vector3(hw * 2.0, 1.8, 0.40), Vector3(0.0, 1.75, -hd), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(0.40, 1.8, hd * 2.0), Vector3(-hw, 1.75, 0.0), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(0.40, 1.8, hd * 2.0), Vector3(hw, 1.75, 0.0), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(hw * 0.72, 1.8, 0.40), Vector3(-hw * 0.64, 1.75, hd), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(hw * 0.72, 1.8, 0.40), Vector3(hw * 0.64, 1.75, hd), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(hw * 2.0, 0.24, 0.48), Vector3(0.0, 2.72, -hd), _mat_safety_yellow, false)

	# 2. 逐月拔高的混凝土核心筒 + 层间楼板 + 墨绿安全防护网 + 顶部外露钢柱
	var core_w: float = 22.0
	var core_d: float = 20.0
	_tbs(root_n, Vector3(core_w, cur_h, core_d), Vector3(0.0, 0.85 + cur_h * 0.5, -1.5), _mat_concrete, true)
	var net_h: float = cur_h * 0.64
	_tbs(root_n, Vector3(core_w + 0.75, net_h, core_d + 0.75), Vector3(0.0, 0.85 + cur_h - net_h * 0.5 - 1.2, -1.5), _mat_hoarding_emerald, true)
	var slab_cnt: int = clampi(int(floor(cur_h / 3.8)), 2, 10)
	for si in range(1, slab_cnt + 1):
		var sy: float = 0.85 + float(si) * (cur_h / float(slab_cnt))
		_tbs(root_n, Vector3(core_w + 1.15, 0.36, core_d + 1.15), Vector3(0.0, sy, -1.5), _mat_trim_light, false)
	for cx in [-core_w * 0.46, 0.0, core_w * 0.46]:
		for cz in [-core_d * 0.46, core_d * 0.46]:
			_tbs(root_n, Vector3(0.62, 3.2, 0.62), Vector3(cx, 0.85 + cur_h + 1.6, -1.5 + cz), _mat_dark_iron, false)

	# 3. 高耸施工塔吊 + 现场项目部板房（共用工地组件）
	var cr_h: float = cur_h + 10.5
	_add_tower_crane_and_shed(root_n, -13.5, -14.5, cr_h, true, Vector3(13.0, 2.35, 16.5), _mat_safety_yellow)

	var top_h: float = 1.0 + cr_h + 5.5
	_add_roof_sign(root_n, lot_name, Vector3(0.0, cur_h + 5.5, -1.5), true, false, false)
	return top_h

func _add_tower_crane_and_shed(root_n: Node3D, cr_x: float, cr_z: float, cr_h: float, heavy: bool, shed_pos: Vector3, shed_roof_mat: StandardMaterial3D) -> void:
	var base_s: float = 3.6 if heavy else 3.4
	var mast_w: float = 1.35 if heavy else 1.15
	var cab_s: float = 2.2 if heavy else 1.85
	var jib_y: float = (1.0 + cr_h + 1.2) if heavy else 18.4
	_tbs(root_n, Vector3(base_s, 1.0 if heavy else 0.9, base_s), Vector3(cr_x, 1.35, cr_z), _mat_concrete, true)
	_tbs(root_n, Vector3(mast_w, cr_h, mast_w), Vector3(cr_x, (1.0 + cr_h * 0.5) if heavy else 9.8, cr_z), _mat_safety_yellow, true)
	_tbs(root_n, Vector3(cab_s, 1.7 if heavy else 1.45, cab_s), Vector3(cr_x, (1.0 + cr_h + 0.5) if heavy else 17.5, cr_z), _mat_dark_iron, false)
	_tbs(root_n, Vector3(0.65 if heavy else 0.56, 3.8 if heavy else 3.2, 0.65 if heavy else 0.56), Vector3(cr_x, (1.0 + cr_h + 3.2) if heavy else 20.0, cr_z), _mat_safety_yellow, false)
	_tbs(root_n, Vector3(23.0 if heavy else 17.5, 0.88 if heavy else 0.72, 0.92 if heavy else 0.78), Vector3(cr_x + (7.2 if heavy else 4.8), jib_y, cr_z + (3.8 if heavy else 2.2)), _mat_safety_yellow, true, Vector3(0.0, -0.45 if heavy else -0.35, 0.0))
	if not heavy:
		_tbs(root_n, Vector3(10.8, 0.12, 0.12), Vector3(cr_x + 4.4, 19.9, cr_z + 1.8), _mat_dark_iron, false, Vector3(0.0, -0.35, -0.26))
	_tbs(root_n, Vector3(2.8 if heavy else 2.4, 1.5 if heavy else 1.3, 1.6 if heavy else 1.4), Vector3(cr_x - (3.8 if heavy else 3.2), jib_y - 0.2, cr_z - (1.8 if heavy else 1.4)), _mat_concrete, false)
	_tbs(root_n, Vector3(0.16 if heavy else 0.14, 7.6 if heavy else 7.2, 0.16 if heavy else 0.14), Vector3(cr_x + (14.5 if heavy else 10.6), jib_y - (4.0 if heavy else 3.6), cr_z + (7.8 if heavy else 4.4)), _mat_dark_iron, false)
	_tbs(root_n, Vector3(0.88 if heavy else 0.68, 1.0 if heavy else 0.85, 0.88 if heavy else 0.68), Vector3(cr_x + (14.5 if heavy else 10.6), jib_y - (8.0 if heavy else 7.3), cr_z + (7.8 if heavy else 4.4)), _mat_hq_gold, false)
	_tbs(root_n, Vector3(0.65 if heavy else 0.45, 0.65 if heavy else 0.45, 0.65 if heavy else 0.45), Vector3(cr_x, (1.0 + cr_h + 5.2) if heavy else 21.8, cr_z), _mat_beacon_red, false)
	_tbs(root_n, Vector3(8.5, 3.0, 4.2), shed_pos, _mat_trim_light, true)
	_tbs(root_n, Vector3(8.8, 0.34, 4.5), Vector3(shed_pos.x, shed_pos.y + 1.6, shed_pos.z), shed_roof_mat, false)
	_tbs(root_n, Vector3(5.6, 1.1, 4.32), Vector3(shed_pos.x, shed_pos.y + 0.15, shed_pos.z), _mat_lobby_glow, false)

func _build_civic_plaza_lot(center: Vector3) -> void:
	# 中关村广场年代演进：1984-1994 电子街书报亭与红旗花坛 -> 1995+ 「生命」双螺旋雕塑 -> 2002+ 科创穹顶与创业大街咖啡展亭
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.8, LOT_D - 2.0), Vector3(0.0, 0.4, 0.0), _mat_concrete)
	var yr_p: int = _era_year()
	if yr_p < 1995:
		# 1984-1994 海淀电子街街头广场：朴素石板地、红砖圆形大花坛、国旗/红旗旗杆、三座红砖瓦顶科技书报亭与垂柳林荫
		_tbs(root_n, Vector3(LOT_W - 6.0, 0.22, LOT_D - 6.0), Vector3(0.0, 0.90, 0.0), _mat_civic_cream, false)
		for gz_84 in [-20.0, 20.0]:
			_tbs(root_n, Vector3(34.0, 0.45, 7.0), Vector3(0.0, 1.12, gz_84), _mat_pitch_green, false)
		# 中央红砖大花坛 + 广场红旗旗杆
		var flw_pos: Vector3 = Vector3(-4.0, 1.0, -2.0)
		_cyl(root_n, 8.2, 0.95, flw_pos + Vector3(0.0, 0.45, 0.0), _mat_mall_brick, true)
		_cyl(root_n, 7.2, 1.08, flw_pos + Vector3(0.0, 0.52, 0.0), _mat_pitch_green, false)
		_cyl(root_n, 3.8, 1.42, flw_pos + Vector3(0.0, 0.72, 0.0), _mat_mall_roof, false)
		_cyl(root_n, 0.24, 15.0, flw_pos + Vector3(0.0, 8.2, 0.0), _mat_civic_cream, true)
		_tbs(root_n, Vector3(4.2, 2.2, 0.20), flw_pos + Vector3(2.2, 14.2, 0.0), _mat_red_flag, false)
		# 3 座 80 年代红砖瓦顶科技书报亭与宣传栏
		for ki in range(3):
			var kx: float = -12.0 + float(ki) * 12.0
			var kz: float = 16.0
			_tbs(root_n, Vector3(5.6, 3.0, 3.8), Vector3(kx, 2.5, kz), _mat_mall_brick, true)
			_tbs(root_n, Vector3(4.2, 1.4, 3.92), Vector3(kx, 2.7, kz), _mat_lobby_glow, false)
			_prism(root_n, Vector3(6.4, 1.6, 4.4), Vector3(kx, 4.8, kz), _mat_mall_roof, true)
		# 北侧红底标语宣传栏
		_tbs(root_n, Vector3(16.0, 3.2, 0.65), Vector3(-6.0, 2.8, -16.0), _mat_mall_roof, true)
		_tbs(root_n, Vector3(16.6, 0.36, 0.85), Vector3(-6.0, 4.5, -16.0), _mat_civic_roof_sage, false)
		for bx_84 in [-12.0, 8.0]:
			_tbs(root_n, Vector3(3.2, 0.55, 1.0), Vector3(bx_84, 1.25, 4.0), _mat_timber, false)
		_scatter_lot_trees(root_n, [
			Vector3(-20.0, 1.0, -20.0), Vector3(18.0, 1.0, -18.0),
			Vector3(-20.0, 1.0, 20.0), Vector3(20.0, 1.0, 20.0),
			Vector3(16.0, 1.0, -2.0), Vector3(-20.0, 1.0, 2.0),
		])
		_map_label_anchors.append({
			"kind": "landmark_public",
			"id": -2,
			"title": "中关村广场",
			"sub": "1984 电子街广场 · 街头书报亭与红砖花坛",
			"world_pos": center + Vector3(-4.0, 19.5, -2.0),
			"mid_pos": center + Vector3(-4.0, 11.0, -2.0),
			"priority": 1,
		})
		return
	# 1995+ 现代浅灰花岗岩广场铺装 + 科技中轴微光引导线 + 周边生态绿带
	_tbs(root_n, Vector3(LOT_W - 6.0, 0.25, LOT_D - 6.0), Vector3(0.0, 0.92, 0.0), _mat_trim_light, false)
	_tbs(root_n, Vector3(LOT_W - 10.0, 0.08, 0.42), Vector3(0.0, 1.07, 2.0), _mat_canal_rim, false)
	_tbs(root_n, Vector3(0.42, 0.08, LOT_D - 12.0), Vector3(-9.5, 1.07, 0.0), _mat_canal_rim, false)
	for gz_c in [-24.0, 24.0]:
		_tbs(root_n, Vector3(14.0, 0.45, 5.0), Vector3(-16.0, 1.15, gz_c), _mat_pitch_green, false)

	# 1. 中关村广场灵魂图腾：「生命」双螺旋 DNA 科创雕塑（1995 年落成）
	var mon_pos: Vector3 = Vector3(-12.5, 1.0, -4.5)
	_cyl(root_n, 6.2, 0.65, mon_pos + Vector3(0.0, 0.32, 0.0), _mat_concrete, true)
	_cyl(root_n, 4.8, 0.95, mon_pos + Vector3(0.0, 0.95, 0.0), _mat_trim_light, true)
	_cyl(root_n, 3.8, 0.28, mon_pos + Vector3(0.0, 1.50, 0.0), _mat_canal_rim, false)
	_cyl(root_n, 2.5, 0.42, mon_pos + Vector3(0.0, 1.75, 0.0), _mat_dark_iron, true)
	var helix_steps: int = 34
	var helix_r: float = 2.6
	var helix_h: float = 20.4
	for hi in range(helix_steps):
		var frac: float = float(hi) / float(helix_steps - 1)
		var ang: float = frac * TAU * 1.90
		var hy: float = 2.2 + frac * helix_h
		var r_cur: float = helix_r * (1.0 - frac * 0.20)
		var p_a: Vector3 = mon_pos + Vector3(cos(ang) * r_cur, hy, sin(ang) * r_cur)
		var p_b: Vector3 = mon_pos + Vector3(cos(ang + PI) * r_cur, hy, sin(ang + PI) * r_cur)
		# 加密连续丝带节段（贴合切向微倾，形成流线型双螺旋雕塑而非零散圆珠串）
		_tbs(root_n, Vector3(0.86, 0.98, 0.64), p_a, _mat_hq_gold, true, Vector3(0.28, -ang, 0.18))
		_tbs(root_n, Vector3(0.86, 0.98, 0.64), p_b, _mat_canal_rim, true, Vector3(-0.28, -ang, -0.18))
		if hi % 3 == 0:
			_tbs(root_n, Vector3(r_cur * 2.0, 0.24, 0.24), mon_pos + Vector3(0.0, hy, 0.0), _mat_metal_bright, false, Vector3(0.0, -ang, 0.0))
	# 螺旋冠顶：双螺旋汇聚托座与发光香槟金科创星核（无笨重中轴粗柱）
	_cyl(root_n, 1.85, 0.28, mon_pos + Vector3(0.0, 24.0, 0.0), _mat_metal_bright, false)
	_sph(root_n, 1.25, mon_pos + Vector3(0.0, 25.0, 0.0), _mat_led_gold)

	# 2. 广场东北部「中关村科创展示穹顶 & 旋转星轨光环」（2002 年起建成，此前为开阔学术广场）
	if yr_p >= 2002:
		_build_ferris_wheel(root_n)

	# 2b. v3.0 #12 算力之门香槟金迎宾拱门（2002 年起落成）
	if yr_p >= 2002:
		var gate_x: float = -12.5
		var gate_z: float = -24.5
		for gx_s in [-1.0, 1.0]:
			_tbs(root_n, Vector3(1.3, 10.6, 2.0), Vector3(gate_x + gx_s * 5.2, 6.3, gate_z), _mat_trim_bronze, true)
			_tbs(root_n, Vector3(0.32, 9.8, 2.16), Vector3(gate_x + gx_s * 5.2, 6.3, gate_z), _mat_led_gold, false)
		_tbs(root_n, Vector3(13.2, 1.4, 2.4), Vector3(gate_x, 12.1, gate_z), _mat_trim_light, true)
		_tbs(root_n, Vector3(13.6, 0.28, 2.55), Vector3(gate_x, 12.95, gate_z), _mat_canal_rim, false)
		_prism(root_n, Vector3(10.6, 2.0, 2.0), Vector3(gate_x, 13.9, gate_z), _mat_trim_light, true)
		_tbs(root_n, Vector3(5.6, 0.34, 2.2), Vector3(gate_x, 15.0, gate_z), _mat_hq_gold, false)

	# 3. 广场南侧「车库咖啡 & 创业大街极客玻璃展亭」（2002 年起；1995-2001 为简洁石亭）
	for bi in range(3):
		var bx_m: float = -12.0 + float(bi) * 12.0
		var bz_m: float = 20.5
		var accent_cf: Material = _mat_canal_rim if bi % 2 == 0 else _mat_led_gold
		# 暖石基座围台 + 退进暖光玻璃展厅核心
		_tbs(root_n, Vector3(6.4, 0.95, 4.0), Vector3(bx_m, 1.48, bz_m), _mat_trim_light, true)
		_tbs(root_n, Vector3(5.9, 2.05, 3.5), Vector3(bx_m, 2.85, bz_m), _mat_lobby_glow, false)
		# 精致竖向金属玻璃幕墙窗梃 + 顶部横框（告别僵硬黑块）
		for mx_c in [-2.85, -1.42, 0.0, 1.42, 2.85]:
			_tbs(root_n, Vector3(0.18, 2.25, 0.22), Vector3(bx_m + mx_c, 2.88, bz_m - 1.82), _mat_metal_bright, false)
			_tbs(root_n, Vector3(0.18, 2.25, 0.22), Vector3(bx_m + mx_c, 2.88, bz_m + 1.82), _mat_metal_bright, false)
		for mz_c in [-1.72, 0.0, 1.72]:
			_tbs(root_n, Vector3(0.22, 2.25, 0.18), Vector3(bx_m - 3.02, 2.88, bz_m + mz_c), _mat_metal_bright, false)
			_tbs(root_n, Vector3(0.22, 2.25, 0.18), Vector3(bx_m + 3.02, 2.88, bz_m + mz_c), _mat_metal_bright, false)
		# 轻薄悬挑深灰雨棚 + 科技青蓝/香槟金细眉光带
		_tbs(root_n, Vector3(7.0, 0.30, 4.8), Vector3(bx_m, 4.08, bz_m - 0.15), _mat_dark_iron, true)
		_tbs(root_n, Vector3(7.12, 0.16, 4.92), Vector3(bx_m, 4.28, bz_m - 0.15), accent_cf, false)
		# 亭前极客露天咖啡小圆桌与遮阳伞（复用已合批材质，零新增 DrawCall 批次）
		_cyl(root_n, 0.95, 0.18, Vector3(bx_m, 1.92, bz_m - 4.8), _mat_trim_light, true)
		_cyl(root_n, 0.14, 1.0, Vector3(bx_m, 1.45, bz_m - 4.8), _mat_dark_iron, false)
		_cyl(root_n, 1.85, 0.42, Vector3(bx_m, 3.45, bz_m - 4.8), _mat_roof_warm, true)
		_cyl(root_n, 0.10, 1.55, Vector3(bx_m, 2.68, bz_m - 4.8), _mat_dark_iron, false)

	_scatter_lot_trees(root_n, [
		Vector3(-21.0, 1.0, -21.0), Vector3(-21.0, 1.0, 22.0),
		Vector3(21.0, 1.0, 22.0), Vector3(-21.0, 1.0, -4.0),
	])
	_map_label_anchors.append({
		"kind": "landmark_public",
		"id": -2,
		"title": "中关村广场",
		"sub": "「生命」双螺旋 · 科创穹顶 · 创业咖啡" if yr_p >= 2002 else "「生命」双螺旋雕塑 · 创业街广场",
		"world_pos": center + Vector3(-9.5, 29.8, 1.0),
		"mid_pos": center + Vector3(-9.5, 16.0, 1.0),
		"priority": 1,
	})

func _build_campus_playground_lot(center: Vector3) -> void:
	# 复刻参考图右下经典红胶跑道体育场：双端半圆弧环形跑道 + 完整足球场白线 + 立体球门 + 4 座高杆泛光灯塔 + 观众看台 + 自行车架
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.8, LOT_D - 2.0), Vector3(0.0, 0.4, 0.0), _mat_concrete)
	# 操场四周绿篱低墙
	_add_courtyard_wall(root_n, LOT_W - 3.6, LOT_D - 3.6, 0.8)

	# 1. 双端半圆弧红胶环形跑道（外圈红胶 + 白色分道线 + 内场翠绿草坪）
	var tr_r: float = 18.2
	var tr_len: float = 20.0
	_tbs(root_n, Vector3(tr_r * 2.0, 0.32, tr_len), Vector3(0.0, 0.96, 0.0), _mat_track_terra, false)
	_cyl(root_n, tr_r, 0.32, Vector3(0.0, 0.96, -tr_len * 0.5), _mat_track_terra, false)
	_cyl(root_n, tr_r, 0.32, Vector3(0.0, 0.96, tr_len * 0.5), _mat_track_terra, false)
	# 白色跑道中环分道线
	var ln_r: float = 15.6
	_tbs(root_n, Vector3(ln_r * 2.0, 0.36, tr_len), Vector3(0.0, 0.98, 0.0), _mat_road_mark, false)
	_cyl(root_n, ln_r, 0.36, Vector3(0.0, 0.98, -tr_len * 0.5), _mat_road_mark, false)
	_cyl(root_n, ln_r, 0.36, Vector3(0.0, 0.98, tr_len * 0.5), _mat_road_mark, false)
	_tbs(root_n, Vector3((ln_r - 0.38) * 2.0, 0.39, tr_len), Vector3(0.0, 1.00, 0.0), _mat_track_terra, false)
	_cyl(root_n, ln_r - 0.38, 0.39, Vector3(0.0, 1.00, -tr_len * 0.5), _mat_track_terra, false)
	_cyl(root_n, ln_r - 0.38, 0.39, Vector3(0.0, 1.00, tr_len * 0.5), _mat_track_terra, false)
	# 内场翠绿足球草坪（带半圆端头）
	var pt_r: float = 12.6
	_tbs(root_n, Vector3(pt_r * 2.0, 0.44, tr_len), Vector3(0.0, 1.03, 0.0), _mat_pitch_green, false)
	_cyl(root_n, pt_r, 0.44, Vector3(0.0, 1.03, -tr_len * 0.5), _mat_pitch_green, false)
	_cyl(root_n, pt_r, 0.44, Vector3(0.0, 1.03, tr_len * 0.5), _mat_pitch_green, false)

	# 2. 完整白色足球场标线（外框 + 中线 + 中圈 + 双侧大禁区 + 2 座立体白色球门）
	var pw_f: float = 21.0
	var pd_f: float = 32.0
	var py_l: float = 1.28
	_tbs(root_n, Vector3(pw_f, 0.06, 0.35), Vector3(0.0, py_l, 0.0), _mat_road_mark, false)
	_tbs(root_n, Vector3(pw_f, 0.06, 0.35), Vector3(0.0, py_l, -pd_f * 0.5), _mat_road_mark, false)
	_tbs(root_n, Vector3(pw_f, 0.06, 0.35), Vector3(0.0, py_l, pd_f * 0.5), _mat_road_mark, false)
	_tbs(root_n, Vector3(0.35, 0.06, pd_f), Vector3(-pw_f * 0.5, py_l, 0.0), _mat_road_mark, false)
	_tbs(root_n, Vector3(0.35, 0.06, pd_f), Vector3(pw_f * 0.5, py_l, 0.0), _mat_road_mark, false)
	_cyl(root_n, 4.2, 0.06, Vector3(0.0, py_l, 0.0), _mat_road_mark, false)
	_cyl(root_n, 3.85, 0.08, Vector3(0.0, py_l + 0.01, 0.0), _mat_pitch_green, false)
	_cyl(root_n, 0.45, 0.09, Vector3(0.0, py_l + 0.02, 0.0), _mat_road_mark, false)
	for gz_s in [-1.0, 1.0]:
		var goal_z: float = gz_s * (pd_f * 0.5)
		_tbs(root_n, Vector3(11.0, 0.06, 0.32), Vector3(0.0, py_l, goal_z - gz_s * 5.2), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.32, 0.06, 5.2), Vector3(-5.5, py_l, goal_z - gz_s * 2.6), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.32, 0.06, 5.2), Vector3(5.5, py_l, goal_z - gz_s * 2.6), _mat_road_mark, false)
		# 小禁区线 + 点球点
		_tbs(root_n, Vector3(6.4, 0.06, 0.24), Vector3(0.0, py_l, goal_z - gz_s * 2.1), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.24, 0.06, 2.1), Vector3(-3.2, py_l, goal_z - gz_s * 1.05), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.24, 0.06, 2.1), Vector3(3.2, py_l, goal_z - gz_s * 1.05), _mat_road_mark, false)
		_cyl(root_n, 0.32, 0.08, Vector3(0.0, py_l + 0.01, goal_z - gz_s * 3.6), _mat_road_mark, false)
		# 立体球门框与后撑杆
		_tbs(root_n, Vector3(0.28, 2.2, 0.28), Vector3(-2.8, py_l + 1.1, goal_z), _mat_sign_panel, false)
		_tbs(root_n, Vector3(0.28, 2.2, 0.28), Vector3(2.8, py_l + 1.1, goal_z), _mat_sign_panel, false)
		_tbs(root_n, Vector3(5.8, 0.28, 0.28), Vector3(0.0, py_l + 2.2, goal_z), _mat_sign_panel, false)
		_tbs(root_n, Vector3(5.6, 0.16, 0.16), Vector3(0.0, py_l + 1.9, goal_z + gz_s * 1.25), _mat_sign_panel, false)
		_tbs(root_n, Vector3(0.16, 1.9, 0.16), Vector3(-2.75, py_l + 0.95, goal_z + gz_s * 1.25), _mat_sign_panel, false)
		_tbs(root_n, Vector3(0.16, 1.9, 0.16), Vector3(2.75, py_l + 0.95, goal_z + gz_s * 1.25), _mat_sign_panel, false)

	# 3. 四角高杆球场泛光灯塔（复刻参考图 4 座黑色球场高杆灯 + 多联暖白发光灯头）
	for fl_x in [-21.5, 21.5]:
		for fl_z in [-23.0, 23.0]:
			_tbs(root_n, Vector3(0.65, 15.0, 0.65), Vector3(fl_x, 8.3, fl_z), _mat_dark_iron, true)
			_tbs(root_n, Vector3(3.6, 1.1, 0.9), Vector3(fl_x * 0.95, 15.8, fl_z * 0.95), _mat_dark_iron, false, Vector3(0.0, atan2(-fl_x, -fl_z), 0.0))
			_tbs(root_n, Vector3(3.1, 0.72, 0.45), Vector3(fl_x * 0.94, 15.6, fl_z * 0.94), _mat_lamp_bulb, false)

	# 西侧观众看台风雨棚 + 南口自行车停放架
	_tbs(root_n, Vector3(3.4, 3.8, 18.0), Vector3(-22.5, 2.7, 0.0), _mat_trim_light, true)
	_tbs(root_n, Vector3(4.2, 0.45, 19.0), Vector3(-22.2, 4.8, 0.0), _mat_roof_slate, true)
	for bk_x in range(-8, 9, 4):
		_tbs(root_n, Vector3(0.22, 1.1, 2.2), Vector3(float(bk_x), 1.45, 28.5), _mat_dark_iron, false)

	_scatter_lot_trees(root_n, [Vector3(-23.5, 0.8, -16.0), Vector3(23.5, 0.8, -16.0), Vector3(-23.5, 0.8, 16.0), Vector3(23.5, 0.8, 16.0)])
	_map_label_anchors.append({
		"kind": "landmark_public",
		"id": -3,
		"title": "海淀校园运动场",
		"sub": "标准田径跑道 · 足球场",
		"world_pos": center + Vector3(0.0, 11.5, 0.0),
		"priority": 1,
	})

func _add_roof_sign(parent: Node3D, text_s: String, pos: Vector3, is_owned: bool, is_rival: bool, is_vacant: bool = false) -> void:
	# 彻底废除低分辨率易发糊的 3D Label3D，改为向 2D 高清矢量铭牌覆盖层注册精准三维楼顶锚点
	if text_s.is_empty():
		return
	var meta: Dictionary = _current_lot_meta
	var lid: int = int(meta.get("id", -1))
	var is_hq: bool = bool(meta.get("is_hq", false))
	var role_s: String = String(meta.get("role", ""))
	var mode_s: String = String(meta.get("mode", ""))
	var lvl_i: int = int(meta.get("level", 1))
	var floors_i: int = int(meta.get("floors", 12))
	var rival_nm: String = String(meta.get("rival_name", ""))
	var zone_lbl: String = String(meta.get("zone_label", ""))
	var buy_p: int = int(meta.get("buy_price", 0))
	var prio: int = 3 if (is_hq or is_owned) else (2 if is_rival else (2 if is_vacant else (2 if lid == 0 else 1)))
	var ad_lift: float = 0.0
	if is_owned and (is_hq or role_s == "store") and not bool(meta.get("is_land_only", false)) and bool(_ad_summary.get("has_rooftop_and_canal", false)):
		ad_lift = 11.5 if is_hq else 8.2
	_map_label_anchors.append({
		"kind": "landmark",
		"id": lid,
		"title": text_s,
		"full_name": String(meta.get("full_name", text_s)),
		"world_pos": parent.position + pos + Vector3(0.0, ad_lift, 0.0),
		"mid_pos": parent.position + Vector3(pos.x, maxf(6.0, pos.y * 0.52), pos.z),
		"is_owned": is_owned,
		"is_hq": is_hq,
		"is_rival": is_rival,
		"is_nemesis": bool(meta.get("is_nemesis", false)),
		"nemesis_short": String(meta.get("nemesis_short", "")),
		"is_vacant": is_vacant,
		"is_land_only": bool(meta.get("is_land_only", false)),
		"is_constructing": bool(meta.get("is_constructing", false)),
		"build_months_left": int(meta.get("build_months_left", 0)),
		"build_months_total": int(meta.get("build_months_total", 0)),
		"target_role": String(meta.get("target_role", "")),
		"tenant_names": String(meta.get("tenant_names", "")),
		"role": role_s,
		"mode": mode_s,
		"district": meta.get("district", ""),
		"flagship": meta.get("flagship", false),
		"level": lvl_i,
		"floors": floors_i,
		"buy_price": buy_p,
		"rival_name": rival_nm,
		"zone_type": String(meta.get("zone_type", "")),
		"zone_label": zone_lbl,
		"open": bool(meta.get("open", true)),
		"priority": prio,
	})

# ==============================================================================
# 选中 / 悬停 / 事件 3D 全息 SDF 地面光环（v3.0 现代建筑沙盘视觉语义）
#   选中 = 科技青外环 (#0EA5E9) + 琥珀金内环 (#F59E0B) + 四角全息标尺 + 流光扫描
#   悬停 = 清透冰蓝细角标 (#38BDF8)，静止不抢主焦点
#   事件 = 珊瑚红 (#EF4444) + 琥珀金警示内环，呼吸脉动
# 全部基于 2 三角形 PlaneMesh + 解析 SDF 着色器，贴合地块边缘外廓，绝不侵入建筑基座与车道。
# ==============================================================================
func _build_selection_rings() -> void:
	_highlight_ring = _make_ring_mesh(Color("#00B4FF"), Color("#F59E0B"), 3.2, 1.35, 0.98, 1.0)
	_highlight_ring.visible = false
	_fx_root.add_child(_highlight_ring)

	_hover_ring = _make_ring_mesh(Color("#38BDF8"), Color("#7DD3FC"), 2.2, 0.85, 0.78, 0.0)
	_hover_ring.visible = false
	_fx_root.add_child(_hover_ring)

	_event_rings.clear()
	for _ei in range(3):
		var er: MeshInstance3D = _make_ring_mesh(Color("#EF4444"), Color("#F59E0B"), 2.8, 1.15, 0.94, 0.80)
		er.visible = false
		_fx_root.add_child(er)
		_event_rings.append(er)

func _make_ring_mesh(outer_col: Color, inner_col: Color, expand: float, ring_w: float, alpha_max: float, pulse_amt: float) -> MeshInstance3D:
	if _selection_ring_shader == null:
		_selection_ring_shader = Shader.new()
		_selection_ring_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 u_outer_col : source_color = vec3(0.0, 0.706, 1.0);
uniform vec3 u_inner_col : source_color = vec3(0.961, 0.620, 0.043);
uniform float u_ring_w = 1.35;
uniform float u_alpha = 0.98;
uniform float u_pulse = 1.0;
uniform vec2 u_half = vec2(28.6, 33.6);

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0 * u_half;
	float sd_out = sd_round_box(p, u_half - vec2(1.15), 3.6);
	float sd_in = sd_round_box(p, u_half - vec2(2.85), 2.5);
	float w_out = 0.56 * u_ring_w;
	float w_in = 0.30 * u_ring_w;
	float outer_line = 1.0 - smoothstep(w_out * 0.48, w_out * 1.25, abs(sd_out));
	float inner_line = 1.0 - smoothstep(w_in * 0.48, w_in * 1.35, abs(sd_in));
	// 深海蓝衬底阴影带：保证在晴朗白昼浅灰混凝土地面上青金双环与角标依然醒目锐利
	float shadow_band = (1.0 - smoothstep(w_out * 1.15, w_out * 2.65, abs(sd_out))) * 0.46;
	float outer_halo = exp(-abs(sd_out) * 0.72) * 0.42;

	// 四角加粗 L 形全息准星角标（覆盖四角外廓，强化 3D 沙盘建筑锁定质感）
	vec2 ap = abs(p);
	float near_x = smoothstep(u_half.x - 11.8, u_half.x - 9.8, ap.x);
	float near_y = smoothstep(u_half.y - 11.8, u_half.y - 9.8, ap.y);
	float corner_zone = near_x * near_y;
	float corner_bar = (1.0 - smoothstep(0.68, 1.22, abs(sd_out + 0.12))) * corner_zone;

	// 沿外框游走的脉冲高光
	float ang = atan(p.y, p.x);
	float scan = 0.5 + 0.5 * sin(ang * 2.0 - TIME * 2.6);
	float pulse_boost = 1.0 + u_pulse * (0.34 * scan + 0.14 * sin(TIME * 3.8));

	float line_energy = clamp(max(outer_line, max(inner_line * 0.95, corner_bar)), 0.0, 1.0);
	float total_a = clamp(max(line_energy, max(outer_halo, shadow_band)) * u_alpha, 0.0, 1.0);
	if (total_a < 0.015) {
		discard;
	}
	vec3 ring_col = mix(u_outer_col, u_inner_col, clamp(inner_line * 0.88 + corner_bar * 0.55, 0.0, 1.0));
	vec3 base_col = mix(vec3(0.04, 0.09, 0.16), ring_col * (1.38 * pulse_boost), clamp(line_energy + outer_halo * 0.65, 0.0, 1.0));
	ALBEDO = base_col;
	ALPHA = total_a;
}
"""
	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	var sz_x: float = LOT_W + expand
	var sz_z: float = LOT_D + expand
	pm.size = Vector2(sz_x, sz_z)
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _selection_ring_shader
	sm.set_shader_parameter("u_outer_col", outer_col)
	sm.set_shader_parameter("u_inner_col", inner_col)
	sm.set_shader_parameter("u_ring_w", ring_w)
	sm.set_shader_parameter("u_alpha", alpha_max)
	sm.set_shader_parameter("u_pulse", pulse_amt)
	sm.set_shader_parameter("u_half", Vector2(sz_x * 0.5, sz_z * 0.5))
	sm.render_priority = 2
	mi.material_override = sm
	return mi

func _update_ring_transform(ring: MeshInstance3D, lid: int, y_pos: float) -> void:
	if ring == null:
		return
	if lid < 0 or not _landmark_to_lot.has(lid):
		ring.visible = false
		return
	var c: Vector3 = _lot_center(int(_landmark_to_lot[lid]))
	ring.position = Vector3(c.x, y_pos, c.z)
	ring.visible = true

func _update_event_rings(ids: Array) -> void:
	for i in range(_event_rings.size()):
		var lid: int = int(ids[i]) if i < ids.size() else -1
		_update_ring_transform(_event_rings[i], lid, 0.90)

# ==============================================================================
# 32 辆 3D 车流（公交/出租/轿车）、48 位运河步道行人、夜间巡航发光飞艇
# ==============================================================================

func _build_eco_tech_park_lot(center: Vector3, lot_i: int) -> void:
	# 扩建副岛未开盘地块年代演进：1984-1995 海淀郊野农田、砖瓦农舍与防护林 -> 1996-2015 城市生态绿地 -> 2016+ 光伏智算生态园
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	if _era_year() < 1996:
		# 1984-1995 海淀上地/永丰/五道口未开发郊野风貌：暖黄土地、垄状菜畦与稻田、零星红砖平房农舍与垂柳防护林
		_add_box(root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_vacant_earth)
		var v_var: int = absi(lot_i) % 3
		if v_var == 0:
			# 垄状农田与土埂小道
			for ri in range(-2, 3):
				var rz_f: float = float(ri) * 9.5
				var strip_m: Material = _mat_pitch_green if (ri + lot_i) % 2 == 0 else _mat_hedge
				_tbs(root_n, Vector3(LOT_W - 10.0, 0.24, 6.2), Vector3(0.0, 0.84, rz_f), strip_m, false)
			_tbs(root_n, Vector3(3.2, 0.26, LOT_D - 6.0), Vector3(0.0, 0.86, 0.0), _mat_vacant_earth, false)
		elif v_var == 1:
			# 红砖小院平房 + 菜地与晒谷场
			_tbs(root_n, Vector3(LOT_W - 8.0, 0.22, LOT_D - 8.0), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
			_tbs(root_n, Vector3(22.0, 0.26, 20.0), Vector3(-8.0, 0.86, 6.0), _mat_vacant_earth, false)
			_add_box(root_n, Vector3(14.0, 4.2, 8.5), Vector3(-10.0, 2.9, -12.0), _mat_mall_brick)
			_prism(root_n, Vector3(14.8, 2.4, 9.2), Vector3(-10.0, 6.2, -12.0), _mat_mall_roof, true)
			_add_box(root_n, Vector3(8.5, 3.4, 11.0), Vector3(10.0, 2.5, -10.0), _mat_civic_cream)
			_prism(root_n, Vector3(9.0, 2.0, 11.6), Vector3(10.0, 5.2, -10.0), _mat_roof_slate, true)
		else:
			# 海淀林场苗圃与育苗塑料暖棚
			_tbs(root_n, Vector3(LOT_W - 8.0, 0.22, LOT_D - 8.0), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
			for gh_z in [-12.0, 10.0]:
				_tbs(root_n, Vector3(24.0, 2.4, 7.2), Vector3(-4.0, 2.0, gh_z), _mat_civic_cream, true)
				_prism(root_n, Vector3(24.2, 1.5, 7.4), Vector3(-4.0, 3.95, gh_z), _mat_trim_light, false)
		_scatter_lot_trees(root_n, [
			Vector3(-19.0, 0.85, -21.0), Vector3(19.0, 0.85, -21.0),
			Vector3(-19.0, 0.85, 21.0), Vector3(19.0, 0.85, 21.0),
			Vector3(16.0, 0.85, 2.0), Vector3(-18.0, 0.85, 4.0),
			Vector3(4.0, 0.85, 19.0),
		])
		return
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_concrete)
	_tbs(root_n, Vector3(LOT_W - 7.0, 0.24, LOT_D - 7.0), Vector3(0.0, 0.84, 0.0), _mat_pitch_green, false)
	# 十字暖石林荫步道与中央圆形观云广场
	_tbs(root_n, Vector3(LOT_W - 8.0, 0.28, 5.4), Vector3(0.0, 0.88, 0.0), _mat_trim_light, false)
	_tbs(root_n, Vector3(5.4, 0.28, LOT_D - 8.0), Vector3(0.0, 0.88, 0.0), _mat_trim_light, false)
	_cyl(root_n, 8.8, 0.34, Vector3(0.0, 0.92, 0.0), _mat_civic_cream, false)
	_cyl(root_n, 6.2, 0.40, Vector3(0.0, 0.98, 0.0), _mat_skylight_glass, false)
	# 中央古铜莫比乌斯/星环科技纪念雕塑
	_cyl(root_n, 1.8, 1.2, Vector3(0.0, 1.55, 0.0), _mat_stone_tower, true)
	_cyl(root_n, 0.42, 5.8, Vector3(0.0, 4.4, 0.0), _mat_trim_bronze, true)
	_sph(root_n, 1.35, Vector3(0.0, 7.4, 0.0), _mat_hq_gold if (lot_i % 2 == 0) else _mat_trim_blue)
	_sph(root_n, 0.55, Vector3(0.0, 9.2, 0.0), _mat_led_gold)
	if _map_era() >= 2:
		# 2014+ 副岛生态科技园进化：流线光伏智算玻璃展馆 + 发光生态水环 + 低空无人机协同停机信标坪
		_cyl(root_n, 6.7, 0.24, Vector3(0.0, 1.15, 0.0), _mat_canal_rim, false)
		var pav_z: float = -16.5 if (lot_i % 2 == 0) else 16.5
		_add_box(root_n, Vector3(24.0, 7.6, 13.5), Vector3(0.0, 4.7, pav_z), _mat_glass_tower)
		_add_vertical_fins(root_n, 24.0, 7.6, 13.5, Vector3(0.0, 4.7, pav_z), 5, 3, 0.28, 0.32, _mat_trim_light)
		_tbs(root_n, Vector3(26.4, 0.46, 15.6), Vector3(0.0, 8.72, pav_z), _mat_trim_light, true)
		_tbs(root_n, Vector3(26.6, 0.16, 15.8), Vector3(0.0, 9.02, pav_z), _mat_canal_rim, false)
		for sp_x in [-7.2, 0.0, 7.2]:
			_tbs(root_n, Vector3(5.6, 0.24, 9.2), Vector3(sp_x, 9.25, pav_z), _mat_solar, false, Vector3(0.14, 0.0, 0.0))
		# 低空无人机起降信标坪（与巡航无人机视觉呼应）
		var pad_z: float = -pav_z
		_cyl(root_n, 4.6, 0.24, Vector3(0.0, 1.02, pad_z), _mat_dark_iron, false)
		_cyl(root_n, 5.0, 0.16, Vector3(0.0, 1.10, pad_z), _mat_canal_rim, false)
		_tbs(root_n, Vector3(2.8, 0.12, 0.55), Vector3(0.0, 1.18, pad_z), _mat_led_gold, false)
		_tbs(root_n, Vector3(0.55, 0.12, 2.8), Vector3(0.0, 1.18, pad_z), _mat_led_gold, false)
	# 休闲木长椅与景观庭院灯
	for b_ang in [0.0, PI * 0.5, PI, PI * 1.5]:
		var bx_p: float = cos(b_ang) * 10.6
		var bz_p: float = sin(b_ang) * 10.6
		_tbs(root_n, Vector3(2.6, 0.48, 0.85), Vector3(bx_p, 1.15, bz_p), _mat_timber, false, Vector3(0.0, -b_ang, 0.0))
	for lx_s in [-1.0, 1.0]:
		for lz_s in [-1.0, 1.0]:
			_cyl(root_n, 0.14, 4.2, Vector3(lx_s * 12.0, 2.8, lz_s * 14.0), _mat_dark_iron, false)
			_sph(root_n, 0.32, Vector3(lx_s * 12.0, 5.0, lz_s * 14.0), _mat_lamp_bulb)
	_scatter_lot_trees(root_n, [
		Vector3(-17.5, 0.85, -20.5), Vector3(17.5, 0.85, -20.5),
		Vector3(-17.5, 0.85, 20.5), Vector3(17.5, 0.85, 20.5),
		Vector3(-18.5, 0.85, -9.0), Vector3(18.5, 0.85, 9.0),
		Vector3(-9.5, 0.85, 22.0), Vector3(9.5, 0.85, -22.0),
	])

