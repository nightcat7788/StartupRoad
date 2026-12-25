extends RefCounted

# 整张图集只上传一次。每个按钮保留独立的取样区域，共享导入时生成的 mipmap。
const HUD := "res://assets/ui/hud_hd.png"
const GOODS := "res://assets/art/products/goods_hd.png"
const HUD_KEYS := [
	"advance", "blueprint", "company", "dashboard",
	"estate", "factory", "finance", "market",
	"news", "projects", "promo", "report",
	"research", "save", "settings", "talent",
	"trophy", "mail", "map", "calendar",
]
# 透明间距并不等宽。每行用上、下沿和各列的分界标记实际像素。
const HUD_ROWS := [
	[6, 296, 4, 273, 572, 838, 1118],
	[299, 580, 0, 278, 559, 828, 1122],
	[580, 855, 0, 282, 552, 853, 1115],
	[855, 1117, 0, 272, 542, 820, 1122],
	[1117, 1398, 0, 273, 530, 824, 1116],
]
const GOODS_ROWS := [
	[14, 296, 10, 288, 562, 833, 1120],
	[296, 594, 10, 294, 564, 813, 1120],
	[599, 849, 4, 278, 557, 829, 1117],
	[849, 1103, 4, 276, 554, 841, 1119],
	[1103, 1398, 4, 300, 545, 826, 1119],
]

const FOUNDERS := ["speculator", "tsinghua", "researcher", "comeback", "heir"]
const STAFF_KEYS := [
	"admin_f", "advisor", "boss", "guest_f",
	"guest_m", "mgmt_f", "mgmt_m", "rd_f",
	"rd_f2", "rd_m", "rd_m2", "rd_m3",
	"sales_f", "sales_f2", "sales_m", "sales_m2",
]


static func region_texture(sheet: Texture2D, region: Rect2i) -> AtlasTexture:
	assert(Rect2i(Vector2i.ZERO, Vector2i(sheet.get_size())).encloses(region))
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = region
	tile.filter_clip = true
	return tile


static func unpack(path: String, rows: Array, keys: Array, cache: Dictionary) -> void:
	var sheet: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if sheet == null:
		return
	var index := 0
	for row: Array in rows:
		for x in range(2, row.size() - 1):
			var region := Rect2i(row[x], row[0], row[x + 1] - row[x], row[1] - row[0])
			cache[keys[index]] = region_texture(sheet, region)
			index += 1


static func load_icons(cache: Dictionary) -> void:
	unpack(HUD, HUD_ROWS, HUD_KEYS, cache)


static func load_goods(cache: Dictionary) -> void:
	var keys: Array[String] = []
	for id in range(21):
		if id != 14:
			keys.append("products/cat_%d.png" % id)
	unpack(GOODS, GOODS_ROWS, keys, cache)


static func load_founders(cache: Dictionary) -> void:
	var keys: Array[String] = []
	for id in FOUNDERS:
		keys.append("portraits/protag_half_%s.png" % id)
	unpack("res://assets/art/portraits/founders_hd.png", [
		[3, 501, 20, 528, 1018, 1522],
		[512, 1014, 24, 540, 1044],
	], keys, cache)


static func load_team(cache: Dictionary) -> void:
	var keys: Array[String] = []
	for i in 20:
		keys.append("portraits/staff_%02d.png" % i)
	unpack("res://assets/art/portraits/team_hd.png", [
		[0, 276, 10, 285, 561, 837, 1112],
		[280, 555, 10, 285, 561, 837, 1112],
		[559, 836, 10, 285, 561, 837, 1112],
		[840, 1115, 10, 285, 561, 837, 1112],
		[1119, 1395, 10, 285, 561, 837, 1112],
	], keys, cache)
	var r1_keys: Array[String] = []
	for i in range(20, 36):
		r1_keys.append("portraits/staff_%02d.png" % i)
	unpack("res://assets/art/portraits/rivals_hd_1.png", [
		[0, 272, 0, 261, 507, 771, 1024],
		[272, 530, 0, 261, 507, 771, 1024],
		[530, 783, 0, 261, 507, 771, 1024],
		[783, 1024, 0, 261, 507, 771, 1024],
	], r1_keys, cache)
	var r2_keys: Array[String] = []
	for i in range(36, 52):
		r2_keys.append("portraits/staff_%02d.png" % i)
	unpack("res://assets/art/portraits/rivals_hd_2.png", [
		[0, 272, 0, 255, 507, 767, 1024],
		[272, 521, 0, 255, 507, 767, 1024],
		[521, 784, 0, 255, 507, 767, 1024],
		[784, 1024, 0, 255, 507, 767, 1024],
	], r2_keys, cache)


static func load_cast(cache: Dictionary) -> void:
	var keys: Array[String] = []
	for id in STAFF_KEYS:
		keys.append("characters/char_%s.png" % id)
	unpack("res://assets/art/characters/office_hd.png", [
		[0, 384, 0, 256, 512, 768, 1024],
		[384, 768, 0, 256, 512, 768, 1024],
		[768, 1152, 0, 256, 512, 768, 1024],
		[1152, 1536, 0, 256, 512, 768, 1024],
	], keys, cache)


# 不将历代大幅插画保存在全局缓存。最后一个弹窗关闭时即可释放。
const EVENTS := {
	"event_ipo_gong": ["markets", 0],
	"event_dotcom_winter": ["markets", 1],
	"event_chip_breakthrough": ["markets", 2],
	"event_ai_compute": ["technology", 0],
	"event_mobile_wave": ["technology", 1],
	"era_2010s": ["technology", 2],
}
const CHAPTERS := {
	"era_1980s": [1, 282],
	"era_1990s": [2, 258],
	"era_2000s": [3, 196],
	"era_2020s": [4, 218],
}


static func banner(key: String) -> Texture2D:
	if EVENTS.has(key):
		var spec: Array = EVENTS[key]
		var path := "res://assets/art/banners/%s_hd.png" % spec[0]
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				return region_texture(tex, Rect2i(0, 6 + 467 * int(spec[1]), 1122, 454))
	elif CHAPTERS.has(key):
		var spec: Array = CHAPTERS[key]
		var path := "res://assets/art/intro_era_%s.png" % spec[0]
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				return region_texture(tex, Rect2i(0, spec[1], 1672, 502))
	return null


# 按场景分组。首次查看某一组时才加载，选址和地标详情共用同一个地区的建筑。
const BUILDINGS := {
	"origins": ["v2_startup_hq", "v2_rd_tower", "v2_mall_flagship", "bank_hq"],
	"industry": ["factory", "v2_factory_campus", "office", "university"],
	"retail": ["electronics_mart", "plaza", "shop", "mall_dome"],
	"tech": ["twintower", "ai_campus", "software", "quantum"],
}
const BUILDING_ROWS := {
	"origins": [[0, 543, 0, 724, 1448], [543, 1086, 0, 724, 1448]],
	"industry": [[0, 580, 0, 634, 1254], [580, 1206, 0, 622, 1254]],
	"retail": [[0, 608, 0, 627, 1254], [608, 1220, 0, 627, 1254]],
	"tech": [[0, 569, 0, 627, 1254], [569, 1220, 0, 627, 1254]],
}


static func load_building(path: String, cache: Dictionary) -> void:
	var name := path.get_file().get_basename().trim_prefix("bldg_")
	for group: String in BUILDINGS:
		if name in BUILDINGS[group]:
			var keys: Array[String] = []
			for item in BUILDINGS[group]:
				keys.append("buildings/bldg_%s.png" % item)
			unpack("res://assets/art/buildings/%s_hd.png" % group, BUILDING_ROWS[group], keys, cache)
			return
