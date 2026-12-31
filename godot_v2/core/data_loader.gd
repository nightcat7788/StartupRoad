class_name DataLoader
extends RefCounted

var protagonists: Array = []
var protagonists_by_id: Dictionary = {}

var categories: Array = []
var categories_by_id: Dictionary = {}

var catalog_products: Array = []
var catalog_by_pid: Dictionary = {}
# 只引用原商品记录，按数据文件顺序索引每月需要播报的上架和退市事件。
var catalog_events_by_month: Dictionary = {}

var city_cols: int = 26
var city_rows: int = 32
var block_defs: Dictionary = {}
var landmarks: Array = []
var landmarks_by_id: Dictionary = {}
var city_grid: Array = []

var companies: Array = []
var talents: Array = []
var talents_by_id: Dictionary = {}
var stocks: Array = []

var era_events: Array = []
var milestones: Array = []
var era_quests: Array = []
var era_quests_by_id: Dictionary = {}
var sv_landmarks: Array = []
var sv_landmark_meta: Dictionary = {}
var overseas_companies: Array = []
var sv_talents: Array = []
var domestic_tenders: Array = []
var commercial_events: Array = []
var commercial_scenarios: Array = []
var load_errors: Array[String] = []

const ORIGIN_VENDOR_RULES: Dictionary = {
	"星微半导体": ["us_eu", 0], "超宇微电子": ["us_eu", 0], "星微软件": ["us_eu", 0],
	"海通通信": ["us_eu", 1996], "多科电子": ["jp_kr_tw", 0], "瑞芯微电子": ["jp_kr_tw", 0],
	"阳光外设": ["jp_kr_tw", 0], "鸿宇显示": ["jp_kr_tw", 1994], "码王电子": ["jp_kr_tw", 0],
	"南洋音频": ["hk_sz", 0],
}

const ORIGIN_PREMIUM: Dictionary = {
	"domestic": 0.92, "hk_sz": 1.00, "jp_kr_tw": 1.06, "us_eu": 1.15,
}


static func derive_origin(p: Dictionary, cats: Dictionary) -> String:
	if p.has("origin") and not String(p["origin"]).is_empty():
		return String(p["origin"])
	var y: int = 1984 + int(p.get("release_month", 0)) / 12
	var rule: Array = ORIGIN_VENDOR_RULES.get(String(p.get("vendor", "")), [])
	if rule.size() == 2 and (int(rule[1]) == 0 or y < int(rule[1])):
		return String(rule[0])
	var cid: int = int(p.get("category_id", 0))
	if cid == 11:
		return "domestic"
	if y <= 1993 and String((cats.get(cid, {}) as Dictionary).get("kind", "")) == "hardware":
		return "hk_sz"
	return "domestic"


static func derive_channel_mode(release_month: int) -> String:
	var y: int = 1984 + int(release_month / 12)
	if y <= 1993:
		return "quota_import"
	if y <= 2005:
		return "mall_rebate"
	if y <= 2016:
		return "ecom_solution"
	return "xinchuang_sv"


static func _normalize_catalog_product(item: Dictionary, cats: Dictionary) -> void:
	var rel_m: int = int(item.get("release_month", 0))
	var origin: String = derive_origin(item, cats)
	item["origin"] = origin
	if not item.has("channel_mode") or String(item["channel_mode"]).is_empty():
		item["channel_mode"] = derive_channel_mode(rel_m)
	var cid: int = int(item.get("category_id", -1))
	var cat: Dictionary = cats.get(cid, {}) as Dictionary
	if cat.is_empty():
		return
	var rel_yr: int = 1984 + int(rel_m / 12)
	var anchor: float = EstateSim.category_anchor_price(cat, rel_yr)
	var q_val: float = 0.85 + clampf(float(int(item.get("quality", 60))), 20.0, 99.0) / 115.0
	var orig_p: float = float(ORIGIN_PREMIUM.get(origin, 1.00))
	var ref_price: float = maxf(1.0, anchor * q_val * orig_p)
	var retail_p: float = float(int(item.get("retail_price", 0)))
	if retail_p <= 0.0:
		return
	var ratio: float = retail_p / ref_price
	var scale: float = 1.0
	if ratio < 0.80:
		scale = 0.80 / ratio
	elif ratio > 1.25:
		scale = 1.25 / ratio
	if not is_equal_approx(scale, 1.0):
		var new_cost: int = maxi(50, int(round(float(int(item.get("cost_price", 100))) * scale / 10.0)) * 10)
		var new_ret: int = maxi(new_cost + 40, int(round(retail_p * scale / 10.0)) * 10)
		var new_wh: int = clampi(int(round(float(int(item.get("wholesale_price", new_cost))) * scale / 10.0)) * 10, new_cost, new_ret)
		var new_max: int = maxi(new_ret + 40, int(round(float(int(item.get("max_price", new_ret))) * scale / 10.0)) * 10)
		var raw_sf: float = float(int(item.get("sign_fee", 4000))) * scale
		var sf_step: float = 1000.0 if raw_sf >= 20000.0 else 500.0
		var new_sf: int = maxi(500, int(round(raw_sf / sf_step)) * int(sf_step))
		item["cost_price"] = new_cost
		item["wholesale_price"] = new_wh
		item["retail_price"] = new_ret
		item["max_price"] = new_max
		item["sign_fee"] = new_sf


func is_valid() -> bool:
	return load_errors.is_empty() and (not protagonists.is_empty()) and (not categories.is_empty()) and (not catalog_products.is_empty()) and (not landmarks.is_empty()) and (not companies.is_empty()) and (not era_events.is_empty())


static func load_all(base_dir: String = "res://data") -> DataLoader:
	var loader: DataLoader = DataLoader.new()
	var p_json: Dictionary = _read_json(base_dir.path_join("protagonists.json"), loader.load_errors)
	loader.protagonists = p_json.get("protagonists", [])
	for item in loader.protagonists:
		loader.protagonists_by_id[String(item.get("id", ""))] = item

	var c_json: Dictionary = _read_json(base_dir.path_join("categories.json"), loader.load_errors)
	loader.categories = c_json.get("categories", [])
	for item in loader.categories:
		loader.categories_by_id[int(item.get("id", -1))] = item

	var cat_json: Dictionary = _read_json(base_dir.path_join("catalog_products.json"), loader.load_errors)
	loader.catalog_products = cat_json.get("products", [])
	for item in loader.catalog_products:
		_normalize_catalog_product(item as Dictionary, loader.categories_by_id)
		loader.catalog_by_pid[int(item.get("pid", -1))] = item
		var release := int(item.get("release_month", -1))
		var retire := int(item.get("retire_month", -1))
		loader._index_catalog_event(release, item)
		if retire != release:
			loader._index_catalog_event(retire, item)

	var m_json: Dictionary = _read_json(base_dir.path_join("city_map.json"), loader.load_errors)
	loader.city_cols = int(m_json.get("cols", 36))
	loader.city_rows = int(m_json.get("rows", 36))
	loader.block_defs = m_json.get("blocks", {})
	loader.landmarks = m_json.get("landmarks", [])
	for item in loader.landmarks:
		var lm_d: Dictionary = item as Dictionary
		if not lm_d.has("city"):
			lm_d["city"] = "zgc"
		loader.landmarks_by_id[int(lm_d.get("id", -1))] = lm_d
	loader.city_grid = m_json.get("grid", [])

	var sv_path: String = base_dir.path_join("silicon_valley_map.json")
	if FileAccess.file_exists(sv_path):
		var sv_json: Dictionary = _read_json(sv_path, loader.load_errors)
		loader.sv_landmarks = sv_json.get("landmarks", [])
		loader.sv_landmark_meta = sv_json.get("landmark_meta", {}) as Dictionary
		for sv_item in loader.sv_landmarks:
			var sv_d: Dictionary = sv_item as Dictionary
			if not sv_d.has("city"):
				sv_d["city"] = "sv"
			loader.landmarks_by_id[int(sv_d.get("id", -1))] = sv_d

	var ct_json: Dictionary = _read_json(base_dir.path_join("companies_talent.json"), loader.load_errors)
	loader.companies = ct_json.get("companies", [])
	loader.overseas_companies = ct_json.get("overseas_companies", [])
	loader.talents = ct_json.get("talents", [])
	for item in loader.talents:
		loader.talents_by_id[int(item.get("id", -1))] = item
	loader.sv_talents = ct_json.get("sv_talents", [])
	for sv_t in loader.sv_talents:
		var sv_td: Dictionary = sv_t as Dictionary
		if not sv_td.has("region"):
			sv_td["region"] = "sv"
		if not sv_td.has("sv_base_salary"):
			sv_td["sv_base_salary"] = int(sv_td.get("monthly_salary", 900))
		loader.talents_by_id[int(sv_td.get("id", -1))] = sv_td
	loader.stocks = ct_json.get("stocks", [])

	var em_json: Dictionary = _read_json(base_dir.path_join("events_milestones.json"), loader.load_errors)
	loader.era_events = em_json.get("events", [])
	loader.milestones = em_json.get("milestones", [])

	var eq_path: String = base_dir.path_join("era_quests.json")
	if FileAccess.file_exists(eq_path):
		var eq_json: Dictionary = _read_json(eq_path, loader.load_errors)
		loader.era_quests = eq_json.get("era_quests", [])
		for item in loader.era_quests:
			loader.era_quests_by_id[String((item as Dictionary).get("id", ""))] = item

	var dt_path: String = base_dir.path_join("domestic_tenders.json")
	if FileAccess.file_exists(dt_path):
		var dt_json: Dictionary = _read_json(dt_path, loader.load_errors)
		loader.domestic_tenders = dt_json.get("tenders", [])

	var ce_path: String = base_dir.path_join("commercial_events.json")
	if FileAccess.file_exists(ce_path):
		var ce_json: Dictionary = _read_json(ce_path, loader.load_errors)
		loader.commercial_events = ce_json.get("events", [])
	var cs_path: String = base_dir.path_join("commercial_scenarios.json")
	if FileAccess.file_exists(cs_path):
		var cs_json: Dictionary = _read_json(cs_path, loader.load_errors)
		loader.commercial_scenarios = cs_json.get("scenarios", [])
	return loader


func landmarks_for_city(city_id: String) -> Array:
	return sv_landmarks if city_id == "sv" else landmarks


func _index_catalog_event(month: int, product: Dictionary) -> void:
	if month < 0:
		return
	if not catalog_events_by_month.has(month):
		catalog_events_by_month[month] = []
	(catalog_events_by_month[month] as Array).append(product)


static func _read_json(path: String, errs: Array[String] = []) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		var m1: String = "DataLoader: Failed to open " + path
		push_error(m1)
		errs.append(m1)
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	var m2: String = "DataLoader: Invalid JSON in " + path
	push_error(m2)
	errs.append(m2)
	return {}
