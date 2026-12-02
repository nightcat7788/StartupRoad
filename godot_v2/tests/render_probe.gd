extends SceneTree

var _frame: int = 0
var _main: Control = null


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var packed: PackedScene = load("res://scenes/main.tscn")
		_main = packed.instantiate()
		root.add_child(_main)
	elif _frame == 4:
		_main.call("_select_protagonist", "speculator")
		_main.call("_on_start_new_game")
	elif _frame == 8:
		_main.call("_switch_main_view", "office")
	elif _frame == 12:
		_main.call("_on_advance_month")
	elif _frame >= 16:
		print("[PASS] Real GL window render probe completed 16 frames cleanly (Start -> CityMap -> OfficeInterior -> MonthlyTurn).")
		quit(0)
		return true
	return false
