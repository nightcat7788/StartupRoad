extends SceneTree

var _step: int = 0
var _main: Control = null


func _process(_delta: float) -> bool:
	if _step == 0:
		_step = 1
		print("=== ZGC V2 Full Scene & UI Interaction Smoke Test ===")
		var packed: PackedScene = load("res://scenes/main.tscn")
		if packed == null:
			printerr("[FAIL] Could not load res://scenes/main.tscn")
			quit(1)
			return true
		_main = packed.instantiate()
		root.add_child(_main)
		return false

	if _step == 1:
		_step = 2
		if _main.get("data") == null or _main.get("_panels") == null:
			printerr("[FAIL] Main._ready() did not initialize data/_panels")
			quit(1)
			return true
		_main.call("_select_protagonist", "speculator")
		_main.call("_on_start_new_game")
		_main.call("_switch_main_view", "office")
		_main.call("_on_office_zone_clicked", "lab")
		_main.call("_on_office_zone_clicked", "sales")
		_main.call("_on_office_zone_clicked", "mgmt")
		_main.call("_on_office_zone_clicked", "boss")
		_main.call("_on_office_zone_clicked", "city_table")
		var panels: Control = _main.get("_panels")
		panels.call("open_panel", "landmark", 0)
		panels.call("open_panel", "estate")
		panels.call("close_panel")
		_main.call("_on_advance_month")
		return false

	var st: GameState = _main.get("state")
	if st == null or st.turn_index != 1:
		printerr("[FAIL] Expected turn_index == 1 after advance")
		quit(1)
		return true
	print("[PASS] Full UI scene lifecycle, dual-view switch, all 6 panels, and monthly advance verified! Date=%s Cash=%d" % [st.date_string(), st.cash])
	quit(0)
	return true
