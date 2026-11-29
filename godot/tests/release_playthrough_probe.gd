extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const REPORT_PATH := "res://artifacts/v13.3-guide-playthrough.json"
const SCREENSHOT_PATH := "res://artifacts/v13.3-guide-playthrough.png"

var game: Control
var watchdog: Timer
var events_handled := 0

func _initialize() -> void:
	call_deferred("_run")

func _find_label(node: Node, fragment: String) -> Label:
	if node is Label and String(node.text).contains(fragment):
		return node
	for child in node.get_children():
		var found := _find_label(child, fragment)
		if found != null:
			return found
	return null

func _handle_event() -> void:
	if game.sim.state.pending_event.is_empty():
		return
	game.dialog.hide()
	game._maybe_show_event()
	await process_frame
	var choices: Array = game.sim.state.pending_event.get("choices", []).duplicate(true)
	for choice in choices:
		game._on_event_choice(StringName(String(choice.id)))
		game.dialog.hide()
		events_handled += 1
		if game.sim.state.pending_event.is_empty():
			return
	assert(game.sim.state.pending_event.is_empty())

func _operate() -> void:
	game.dialog.hide()
	if game.sim.state.project.is_empty():
		var project_id := "repair" if int(game.sim.state.total_projects) % 2 == 0 else "assembly"
		game._on_action("project", project_id)
		game.dialog.hide()
	if game.sim.state.products.is_empty() and game.sim.state.research.is_empty():
		game._on_action("research", "software")
		game.dialog.hide()
	if not game.sim.state.research.is_empty() and int(game.sim.state.research.progress) >= 100:
		game._on_action("release")
		game.product_name_input.text = "候选试玩系统"
		game._confirm_product_release()
		game.dialog.hide()
	if not game.sim.state.products.is_empty():
		var product: Dictionary = game.sim.state.products[0]
		var quote: Dictionary = game.sim.production_quote(product)
		if int(product.inventory) < 20 and int(game.sim.state.cash) >= int(quote.cost) + game.sim.monthly_cost():
			game._on_action("produce", String(product.id))
			game.dialog.hide()
	for order in game.sim.state.orders.duplicate(true):
		if String(order.status) == "open" and game.sim.delivery_block_reason(order).is_empty():
			game._on_action("deliver", String(order.id))
			game.dialog.hide()

func _capture() -> void:
	game._switch_tab(0)
	game.dialog.hide()
	await process_frame
	var anchor := _find_label(game.content, "科技工坊 · 实时经营场景")
	assert(anchor != null)
	game.scroll.scroll_vertical = 0
	await process_frame
	await process_frame
	if DisplayServer.get_name().to_lower() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_width() == 1280 and image.get_height() == 800)
	assert(image.save_png(SCREENSHOT_PATH) == OK)

func _run() -> void:
	watchdog = Timer.new()
	watchdog.wait_time = 60.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Release playthrough timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	root.size = Vector2i(1280, 800)
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	DirAccess.remove_absolute("res://artifacts/test_release_playthrough_archive.json")
	game.sim.career_archive_file = "res://artifacts/test_release_playthrough_archive.json"
	game.start_company_input.text = "候选试玩科技"
	game.start_ceo_input.text = "YQ"
	game._create_company_from_start()
	game.sim.state.settings.auto_save = false
	game.sim.state.settings.show_tips = false
	game.dialog.hide()

	var monthly: Array[Dictionary] = []
	for month_index in range(12):
		_operate()
		await process_frame
		game._on_action("advance")
		if game.risk_confirm.visible:
			game._confirm_risky_advance()
		game.dialog.hide()
		await process_frame
		await _handle_event()
		monthly.append({
			"month": int(game.sim.state.months), "cash": int(game.sim.state.cash),
			"projects": int(game.sim.state.total_projects), "products": game.sim.state.products.size(),
			"ordersCompleted": int(game.sim.state.orders_completed),
			"revenue": int(game.sim.state.total_revenue),
			"researchProgress": int(game.sim.state.research.get("progress", 0)),
			"pendingEvent": not game.sim.state.pending_event.is_empty()
		})
		assert(not game.sim.state.game_over)
		assert(int(game.sim.state.months) == month_index + 1)

	assert(game.sim.state.total_projects >= 2)
	assert(not game.sim.state.products.is_empty())
	assert(game.sim.state.orders_completed >= 1)
	assert(game.sim.state.total_revenue > 0)
	assert(game.sim.state.pending_event.is_empty())
	await _capture()
	var report := {
		"label": "v13.3-guide-playthrough", "months": int(game.sim.state.months),
		"company": String(game.sim.state.company), "cash": int(game.sim.state.cash),
		"projectsCompleted": int(game.sim.state.total_projects),
		"productsReleased": game.sim.state.products.size(),
		"ordersCompleted": int(game.sim.state.orders_completed),
		"revenue": int(game.sim.state.total_revenue), "eventsHandled": events_handled,
		"careerScore": game.sim.career_score(), "monthly": monthly,
		"progressionCheats": false
	}
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("RELEASE PLAYTHROUGH PASS · 12 natural months · projects %d · products %d · orders %d · revenue %d · events %d" % [game.sim.state.total_projects, game.sim.state.products.size(), game.sim.state.orders_completed, game.sim.state.total_revenue, events_handled])
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	DirAccess.remove_absolute(game.sim.career_archive_file)
	game.free()
	watchdog.free()
	quit(0)
