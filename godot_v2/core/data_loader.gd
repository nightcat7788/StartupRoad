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


static func load_all(base_dir: String = "res://data") -> DataLoader:
	var loader: DataLoader = DataLoader.new()
	var p_json: Dictionary = _read_json(base_dir.path_join("protagonists.json"))
	loader.protagonists = p_json.get("protagonists", [])
	for item in loader.protagonists:
		loader.protagonists_by_id[String(item.get("id", ""))] = item

	var c_json: Dictionary = _read_json(base_dir.path_join("categories.json"))
	loader.categories = c_json.get("categories", [])
	for item in loader.categories:
		loader.categories_by_id[int(item.get("id", -1))] = item

	var cat_json: Dictionary = _read_json(base_dir.path_join("catalog_products.json"))
	loader.catalog_products = cat_json.get("products", [])
	for item in loader.catalog_products:
		loader.catalog_by_pid[int(item.get("pid", -1))] = item

	var m_json: Dictionary = _read_json(base_dir.path_join("city_map.json"))
	loader.city_cols = int(m_json.get("cols", 26))
	loader.city_rows = int(m_json.get("rows", 32))
	loader.block_defs = m_json.get("blocks", {})
	loader.landmarks = m_json.get("landmarks", [])
	for item in loader.landmarks:
		loader.landmarks_by_id[int(item.get("id", -1))] = item
	loader.city_grid = m_json.get("grid", [])

	var ct_json: Dictionary = _read_json(base_dir.path_join("companies_talent.json"))
	loader.companies = ct_json.get("companies", [])
	loader.talents = ct_json.get("talents", [])
	for item in loader.talents:
		loader.talents_by_id[int(item.get("id", -1))] = item
	loader.stocks = ct_json.get("stocks", [])

	var em_json: Dictionary = _read_json(base_dir.path_join("events_milestones.json"))
	loader.era_events = em_json.get("events", [])
	loader.milestones = em_json.get("milestones", [])
	return loader


static func _read_json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataLoader: Failed to open " + path)
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("DataLoader: Invalid JSON in " + path)
	return {}
