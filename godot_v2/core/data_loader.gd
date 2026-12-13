class_name DataLoader
extends RefCounted

var protagonists: Array = []
var protagonists_by_id: Dictionary = {}

var categories: Array = []
var categories_by_id: Dictionary = {}

var catalog_products: Array = []
var catalog_by_pid: Dictionary = {}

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
var load_errors: Array[String] = []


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
		loader.catalog_by_pid[int(item.get("pid", -1))] = item

	var m_json: Dictionary = _read_json(base_dir.path_join("city_map.json"), loader.load_errors)
	loader.city_cols = int(m_json.get("cols", 36))
	loader.city_rows = int(m_json.get("rows", 36))
	loader.block_defs = m_json.get("blocks", {})
	loader.landmarks = m_json.get("landmarks", [])
	for item in loader.landmarks:
		loader.landmarks_by_id[int(item.get("id", -1))] = item
	loader.city_grid = m_json.get("grid", [])

	var ct_json: Dictionary = _read_json(base_dir.path_join("companies_talent.json"), loader.load_errors)
	loader.companies = ct_json.get("companies", [])
	loader.talents = ct_json.get("talents", [])
	for item in loader.talents:
		loader.talents_by_id[int(item.get("id", -1))] = item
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
	return loader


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
