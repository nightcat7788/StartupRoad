extends SceneTree

const MainScene = preload("res://scenes/main.tscn")

func _init() -> void:
	call_deferred("_run")

func _key(code: int, control: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.ctrl_pressed = control
	return event

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 10.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Keyboard test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	game.start_window.hide()
	game.sim.state.settings.auto_save = false
	for index in range(8):
		assert(game._shortcut_action(_key(KEY_1 + index)) == "tab:%d" % index)
	assert(game._shortcut_action(_key(KEY_F1, false)) == "help")
	assert(game._shortcut_action(_key(KEY_S)) == "save")
	assert(game._shortcut_action(_key(KEY_ENTER)) == "advance")
	assert(game._shortcut_action(_key(KEY_KP_ENTER)) == "advance")
	assert(game._shortcut_action(_key(KEY_S, false)) == "")
	assert(game._shortcut_action(_key(KEY_A)) == "")
	var released := _key(KEY_S)
	released.pressed = false
	assert(game._shortcut_action(released) == "")
	var repeated := _key(KEY_S)
	repeated.echo = true
	assert(game._shortcut_action(repeated) == "")

	game._unhandled_key_input(_key(KEY_4))
	assert(game.current_tab == 3)
	await process_frame
	await process_frame
	var first_action: Button = game._find_first_button(game.content)
	assert(first_action != null)
	assert(first_action.focus_mode == Control.FOCUS_ALL)
	game._focus_first_action()
	game._unhandled_key_input(_key(KEY_ENTER))
	assert(game.sim.state.months == 1)
	game.dialog.hide()
	game._unhandled_key_input(_key(KEY_F1, false))
	assert(game.dialog.visible)
	assert(game.dialog.dialog_text.contains("Ctrl + S"))
	game.dialog.hide()

	game.current_tab = 3
	game.start_window.show()
	game._unhandled_key_input(_key(KEY_1))
	assert(game.current_tab == 3)
	game._unhandled_key_input(_key(KEY_F1, false))
	assert(not game.dialog.visible)
	game.start_window.hide()
	game.product_name_dialog.show()
	game._unhandled_key_input(_key(KEY_2))
	assert(game.current_tab == 3)
	game.product_name_dialog.hide()
	game.pricing_dialog.show()
	game._unhandled_key_input(_key(KEY_2))
	assert(game.current_tab == 3)
	game.pricing_dialog.hide()

	var button: Button = game.make_button("焦点测试", "noop")
	assert(button.focus_mode == Control.FOCUS_ALL)
	assert(button.get_theme_stylebox("focus") != null)
	button.free()
	print("KEYBOARD PASS · Ctrl+1—8 / Ctrl+Enter / F1 / mapping filters / modal guards / focus destination / focus style")
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	game.free()
	watchdog.free()
	quit(0)
