extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.current_tab = 7
	game.render()
	await get_tree().process_frame
	game.scroll.scroll_vertical = 350
	game.import_confirm.dialog_text = "源文件：D:/Backups/zgc-slot-1.json\n将覆盖存档 1（星河测试科技）。现有槽位数据会被替换，确定导入吗？"
	game.import_confirm.popup_centered(Vector2i(620, 0))
