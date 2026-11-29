extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const ARCHIVE_PATH := "res://artifacts/test_product_journey_archive.json"
const PRODUCT_SHOT := "res://artifacts/v9.2-product-journey-product.png"
const MARKET_SHOT := "res://artifacts/v9.2-product-journey-market.png"

var game: Control
var watchdog: Timer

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

func _find_button(node: Node, text: String) -> Button:
	if node is Button and String(node.text) == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null

func _capture(path: String, anchor: Label, after_scroll: int = 0) -> void:
	assert(anchor != null)
	game.scroll.ensure_control_visible(anchor)
	game.scroll.scroll_vertical += after_scroll
	await process_frame
	await process_frame
	if DisplayServer.get_name().to_lower() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_width() == 1280 and image.get_height() == 800)
	assert(image.save_png(path) == OK)
	print("PRODUCT_JOURNEY_CAPTURE · " + path)

func _run() -> void:
	watchdog = Timer.new()
	watchdog.wait_time = 30.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Product journey test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	root.size = Vector2i(1280, 800)
	game = MainScene.instantiate()
	root.add_child(game)
	await process_frame

	DirAccess.remove_absolute(ARCHIVE_PATH)
	game.sim.career_archive_file = ARCHIVE_PATH
	game.start_company_input.text = "产品巡检科技"
	game.start_ceo_input.text = "YQ"
	game._create_company_from_start()
	game.sim.state.settings.auto_save = false
	game.sim.state.settings.show_tips = false
	game.sim.state.next_business_event_month = 999
	game.dialog.hide()

	game._on_action("goto", "research")
	var research_cash: int = game.sim.state.cash
	var research_cost: int = int(game.sim.research_defs().software.cost)
	game._on_action("research", "software")
	game.dialog.hide()
	assert(game.sim.state.research.id == "software")
	assert(game.sim.state.cash == research_cash - research_cost)
	game.sim.state.research.progress = 100
	game.render()
	await process_frame
	var release_button := _find_button(game.content, "命名并发布产品")
	assert(release_button != null and not release_button.disabled)

	game._on_action("release")
	assert(game.product_name_dialog.visible)
	game.product_name_input.text = "实机汉字系统"
	game._confirm_product_release()
	assert(not game.product_name_dialog.visible)
	game.dialog.hide()
	assert(game.sim.state.research.is_empty())
	assert(game.sim.state.products.size() == 1)
	var product: Dictionary = game.sim.state.products[0]
	assert(product.id == "P1" and product.name == "实机汉字系统")
	assert(product.inventory == 0)

	var production_quote: Dictionary = game.sim.production_quote(product)
	var production_cash: int = game.sim.state.cash
	game._on_action("produce", String(product.id))
	game.dialog.hide()
	product = game.sim.state.products[0]
	assert(game.sim.state.cash == production_cash - int(production_quote.cost))
	assert(int(product.inventory) == int(production_quote.quantity))
	await process_frame
	var product_anchor := _find_label(game.content, "库存 %d" % int(product.inventory))
	await _capture(PRODUCT_SHOT, product_anchor, 80)

	game.sim.customer_info("实机验收客户").trust = 70
	game.sim.create_order("实机汉字系统", "P1", "own", 10, 1200, "实机验收客户")
	var order: Dictionary = game.sim.state.orders[0]
	assert(order.status == "open" and order.total == 12000)
	assert(int(order.due_months) == 0 and int(order.reliability) >= 90)
	game._on_action("goto", "market")
	await process_frame
	var deliver_button := _find_button(game.content, "交付订单")
	assert(deliver_button != null and not deliver_button.disabled)

	var delivery_cash: int = game.sim.state.cash
	var delivery_revenue: int = game.sim.state.total_revenue
	var delivery_orders: int = game.sim.state.orders_completed
	var delivery_inventory: int = game.sim.state.products[0].inventory
	var delivery_brand: int = game.sim.state.brand
	game._on_action("deliver", String(order.id))
	game.dialog.hide()
	order = game.sim.state.orders[0]
	product = game.sim.state.products[0]
	assert(order.status == "delivered")
	assert(game.sim.state.cash == delivery_cash + 12000)
	assert(game.sim.state.total_revenue == delivery_revenue + 12000)
	assert(game.sim.state.orders_completed == delivery_orders + 1)
	assert(int(product.inventory) == delivery_inventory - 10)
	assert(int(product.sold) == 10 and int(product.revenue) == 12000)
	assert(game.sim.state.brand == delivery_brand + 1)
	assert(game.sim.customer_info("实机验收客户").completed == 1)
	assert(game.sim.customer_info("实机验收客户").trust == 74)
	assert(game.sim.state.ledger.any(func(row: Dictionary) -> bool: return row.category == "订单回款" and int(row.amount) == 12000))

	var duplicate_cash: int = game.sim.state.cash
	game._on_action("deliver", String(order.id))
	game.dialog.hide()
	assert(game.sim.state.cash == duplicate_cash)
	assert(game.sim.state.total_revenue == delivery_revenue + 12000)
	assert(game.sim.state.orders_completed == delivery_orders + 1)
	await process_frame
	var market_anchor := _find_label(game.content, "实机验收客户 · 信任 74/100 · 已交付 1")
	await _capture(MARKET_SHOT, market_anchor)

	print("PRODUCT JOURNEY PASS · research funding / named release / production stock / immediate order payment / inventory and revenue / duplicate delivery guard")
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	DirAccess.remove_absolute(ARCHIVE_PATH)
	game.free()
	watchdog.free()
	quit(0)
