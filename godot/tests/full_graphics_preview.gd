extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const PAGE_IDS := ["workshop", "projects", "research", "market", "talent", "estate", "finance", "report"]

var game: Control

func _initialize() -> void:
	call_deferred("_run")

func _capture(path: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_width() == 1280 and image.get_height() == 800)
	assert(image.save_png(path) == OK)
	print("CAPTURE · " + path)

func _run() -> void:
	root.size = Vector2i(1280, 800)
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	game.sim.state.settings.auto_save = false
	await _capture("res://artifacts/v13.3-guide-start.png")
	game.start_company_input.text = "全面图形科技"
	game.start_ceo_input.text = "YQ"
	game._create_company_from_start()
	game.dialog.hide()
	game.sim.state.settings.show_tips = false
	for tab in range(8):
		game._switch_tab(tab)
		game.dialog.hide()
		game.scroll.scroll_vertical = 0
		await _capture("res://artifacts/v13.3-guide-page-" + PAGE_IDS[tab] + ".png")
	print("FULL GRAPHICS PREVIEW PASS · start and all 8 operating pages")
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	game.free()
	quit(0)
