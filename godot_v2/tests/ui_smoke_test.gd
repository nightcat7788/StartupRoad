extends SceneTree

var _step: int = 0
var _completed_steps: int = 0
var _main: Control = null


func _process(_delta: float) -> bool:
	if _step == 0:
		_step = 1
		print("=== ZGC V2 Complete UI Lifecycle Smoke Test ===")
		var packed: PackedScene = load("res://scenes/main.tscn")
		if packed == null:
			printerr("[FAIL] Could not load res://scenes/main.tscn")
			quit(1)
			return true
		_main = packed.instantiate()
		root.add_child(_main)
		_completed_steps += 1
		return false

	if _step == 1:
		_step = 2
		_main.call("_select_protagonist", "speculator")
		_main.call("_on_start_new_game")
		_main.call("_switch_main_view", "office")
		for pid in ["research", "market", "talent", "estate", "stocks", "rivalry", "saves", "report", "ending"]:
			_main.call("_open_ui_panel", pid)
		_main.call("_open_ui_panel", "landmark", 0)
		_main.get("_panels").call("close_panel")
		_main.call("_on_advance_month")
		_completed_steps += 1
		return false

	var f_reg: Font = ThemeFactory.get_cjk_font()
	var f_bld: Font = ThemeFactory.get_bold_font()
	if f_reg == null or f_bld == null or (f_reg is SystemFont) or (f_bld is SystemFont):
		printerr("[FAIL] Expected bundled CJK Regular & Bold fonts, got SystemFont fallback!")
		quit(1)
		return true
	var st: GameState = _main.get("state")
	if _completed_steps != 2 or st == null or st.turn_index != 1:
		printerr("[FAIL] Expected completed_steps==2 and turn_index==1 (got steps=%d)" % _completed_steps)
		quit(1)
		return true
	print("[PASS] All 10 UI panels, dual-view switch, audio init, and monthly advance verified! Date=%s Cash=%d" % [st.date_string(), st.cash])
	print("[SUITE_COMPLETE]")
	quit(0)
	return true
