class_name EmpireView
extends RefCounted

# 月报、终局、地产和并购共用同一份当前版图。文本允许换行，避免窄屏把控件挤出滚动区。
static func _line(box: Control, text: String, tone: Color, bold: bool = false, size: int = 12) -> void:
	var label := UiWidgets.make_label(text, size, tone, bold)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)


static func _progress(box: Control, value: int, target: int, fill: Color) -> void:
	var meter := ProgressBar.new()
	meter.show_percentage = false
	meter.max_value = target
	meter.value = mini(value, target)
	meter.custom_minimum_size.y = 6
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BORDER_LIGHT, Color.TRANSPARENT, 3, 0, 0, 0))
	meter.add_theme_stylebox_override("fill", ThemeFactory.make_box(fill, Color.TRANSPARENT, 3, 0, 0, 0))
	box.add_child(meter)


static func add_agency(box: Control, state: GameState) -> void:
	_line(box, AgencyCareer.summary(state), ThemeFactory.COL_AGENCY_DARK)


static func add_summary(parent: Control, state: GameState, data: DataLoader, ending: bool = false) -> void:
	var city := EmpireSim.city(state, data)
	var card := UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM)
	card.name = "EmpireSummary"
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	_line(box, "商业帝国  ·  %s    %d%%    %s" % [city.title, city.influence, "旗舰总部" if city.flagship else state.company_name], ThemeFactory.COL_GOLD_DARK, true, 15)
	_progress(box, city.influence, 100, ThemeFactory.COL_GOLD)
	if state.bankrupt:
		_line(box, "停业时自有 %d 栋 · 主导 %d 个商圈 · 并购 %d 家 · 历史最高影响力 %d%%" % [city.owned, city.controlled, state.acquired_rival_ids.size(), maxi(int(city.influence), int(state.empire.get("record", 0)))], ThemeFactory.COL_TEXT_SUB)
		return
	var tier := EmpireSim.title_index(city.influence)
	var next := "已达城市之王" if tier == EmpireSim.TIERS.size() - 1 else "距「%s」还差 %d 点" % [EmpireSim.TITLES[tier+1], EmpireSim.TIERS[tier+1] - city.influence]
	_line(box, "中关村自有 %d 栋  ·  主导 %d 个商圈  ·  并购 %d 家  ·  %s" % [city.owned, city.controlled, state.acquired_rival_ids.size(), next], ThemeFactory.COL_TEXT, true)
	var star := ProductLegacy.summary(state)
	if not String(star.text).is_empty():
		_line(box, "%s  ·  系列爆款 %d 款，其中传奇 %d 款" % [star.text, star.hits, star.legends], ThemeFactory.COL_PRIMARY)
	if state.empire.has("agency"):
		add_agency(box, state)
	var annual: Dictionary = state.empire.get("annual", {}) if state.empire.get("annual") is Dictionary else {}
	if annual.has_all(["year", "sales", "saved", "influence"]):
		_line(box, "%d 年  ·  销售额 %s  ·  商圈节省 %s  ·  年末影响力 %d%%" % [int(annual.year), ThemeFactory.fmt_compact_money(int(annual.sales)), ThemeFactory.fmt_compact_money(int(annual.saved)), int(annual.influence)], ThemeFactory.COL_TEXT_SUB)
	if ending:
		_line(box, "历年最高影响力 %d%%  ·  已主导的商圈仍会随产权变化。" % maxi(int(city.influence), int(state.empire.get("record", 0))), ThemeFactory.COL_TEXT_SUB)
		return
	_line(box, "版图 %d/60    近一年销售 %d/20    声望 %d/10    渠道与并购 %d/10" % [city.territory, city.market, city.brand, city.reach], ThemeFactory.COL_TEXT_SUB)
	var grid := GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(parent.get_viewport_rect().size.x if parent.is_inside_tree() else 1280.0, 4, 255.0)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for d in city.districts:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
		var status := "已主导" if d.controlled else "%d / %d 栋" % [d.owned, d.need]
		_line(cell, "%s  ·  %s" % [d.name, status], ThemeFactory.COL_GREEN_DARK if d.controlled else ThemeFactory.COL_TEXT, true)
		_progress(cell, d.owned, d.need, ThemeFactory.COL_GREEN if d.controlled else ThemeFactory.COL_PRIMARY)
		_line(cell, d.bonus, ThemeFactory.COL_TEXT_SUB)
	_line(box, "每栋自有楼 +5 点，最多 6 栋。每主导一个商圈 +6 点，最多 3 区。自有总部 3 至 5 级每级再加 4 点，取最高。", ThemeFactory.COL_TEXT_SUB)


static func property_note(state: GameState, lm: Dictionary, site: Dictionary) -> String:
	if lm.get("city", "zgc") == "sv":
		return ""
	var idx := EmpireSim.district_index(int(lm.get("id", -1)))
	if idx < 0 or not EstateSim.is_landmark_open(lm, state.year):
		return ""
	var zone: Dictionary = EmpireSim.city(state, null).districts[idx]
	var owned: bool = site.get("mode") == "owned"
	var goal := "还差 %d 栋" % (int(zone.need) - int(zone.owned))
	if zone.controlled:
		goal = "已主导"
	elif not owned and zone.owned + 1 == zone.need:
		goal = "竣工即主导" if EstateSim.is_vacant_plot(lm) else "买下即主导"
	if owned and site.get("role") == "hq":
		goal += " · 旗舰整合费 −%d%%" % ((EmpireSim.flagship_level(state) - 2) * 10) if EmpireSim.is_flagship(state, site) else " · 总部升至 3 级可减免并购整合费"
	if not owned and lm.get("zone_type") == "factory":
		goal += " · 工厂专供自研硬件，闲置仍需分摊管理费"
	return "%s · %s · %s%s" % [zone.name, goal, "" if zone.controlled else "主导后", zone.bonus]


static func takeover_note(state: GameState, sites: Array) -> String:
	if sites.is_empty():
		return ""
	var city := EmpireSim.city(state, null)
	var locations := PackedStringArray()
	for site in sites:
		var idx := EmpireSim.district_index(int(site.landmark_id))
		if idx < 0:
			continue
		var zone: Dictionary = city.districts[idx]
		zone.owned += 1
		locations.append("%s（%s%s）" % [site.name, zone.name, " · 接管即主导" if zone.owned == zone.need else ""])
	return "接管" + "、".join(locations) + "。" if not locations.is_empty() else ""
