extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const ARCHIVE_PATH := "res://artifacts/test_finance_journey_archive.json"
const LOAN_SHOT := "res://artifacts/v9.2-finance-journey-loan.png"
const RISK_SHOT := "res://artifacts/v9.2-finance-journey-risk.png"
const RECOVERY_SHOT := "res://artifacts/v9.3-finance-journey-recovery.png"
const STRATEGY_SHOT := "res://artifacts/v9.4-finance-journey-strategies.png"
const ANALYTICS_SHOT := "res://artifacts/v9.5-finance-journey-analytics.png"
const AMOUNT_SHOT := "res://artifacts/v9.6-finance-journey-amount.png"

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

func _save_viewport(path: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name().to_lower() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_width() == 1280 and image.get_height() == 800)
	assert(image.save_png(path) == OK)
	print("FINANCE_JOURNEY_CAPTURE · " + path)

func _capture(path: String, anchor: Label, after_scroll: int = 0) -> void:
	assert(anchor != null)
	game.scroll.ensure_control_visible(anchor)
	game.scroll.scroll_vertical += after_scroll
	await _save_viewport(path)

func _run() -> void:
	watchdog = Timer.new()
	watchdog.wait_time = 30.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Finance journey test timed out")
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
	game.start_company_input.text = "金融巡检科技"
	game.start_ceo_input.text = "YQ"
	game._create_company_from_start()
	game.sim.state.settings.auto_save = false
	game.sim.state.settings.show_tips = false
	game.sim.state.next_business_event_month = 999
	game.dialog.hide()
	game._on_action("goto", "finance")

	var loan_cash: int = game.sim.state.cash
	game._on_action("borrow_loan", "small")
	game.dialog.hide()
	assert(game.sim.state.cash == loan_cash + 50000)
	assert(game.sim.state.loan.id == "small")
	assert(game.sim.state.loan.principal == 50000)
	assert(game.sim.state.loan.remaining == 56000)
	assert(game.sim.state.loan.monthly_payment == 4667)
	assert(game.sim.state.loan.months_left == 12)
	assert(game.sim.state.loan.arrears == 0)
	assert(game.sim.loan_payment_due() == 4667)
	assert(game.sim.route_stat_value("loansBorrowed") == 1)

	var duplicate_cash: int = game.sim.state.cash
	game._on_action("borrow_loan", "small")
	game.dialog.hide()
	assert(game.sim.state.cash == duplicate_cash)
	assert(game.sim.route_stat_value("loansBorrowed") == 1)
	await process_frame
	var loan_anchor := _find_label(game.content, "累计逾期 ¥0")
	await _capture(LOAN_SHOT, loan_anchor, 60)

	game.sim.state.cash = 0
	var rep_before: int = game.sim.state.rep
	game._on_action("advance", "confirmed")
	game.dialog.hide()
	assert(game.sim.state.months == 1)
	assert(game.sim.state.loan.arrears == 4667)
	assert(game.sim.state.loan.remaining == 56000)
	assert(game.sim.state.loan.months_left == 11)
	assert(game.sim.state.rep == rep_before - 2)
	assert(game.sim.state.distress_months == 1)
	assert(not game.sim.state.game_over)
	game._switch_tab(6)
	await process_frame
	var risk_anchor := _find_label(game.content, "现金连续为负：1/3")
	assert(risk_anchor != null)
	game.scroll.ensure_control_visible(risk_anchor)

	game._on_action("advance")
	assert(game.risk_confirm.visible)
	assert(game.sim.state.months == 1)
	assert(game.risk_confirm.dialog_text.contains("现金"))
	assert(game.risk_confirm.dialog_text.contains("确定仍要结算"))
	await _save_viewport(RISK_SHOT)
	game.risk_confirm.hide()

	game.sim.state.cash = 1000000
	var repay_amount: int = game.sim.state.loan.remaining
	var repay_cash: int = game.sim.state.cash
	game._on_action("repay_loan")
	game.dialog.hide()
	assert(game.sim.state.cash == repay_cash - repay_amount)
	assert(game.sim.state.loan.is_empty())
	assert(game.sim.loan_payment_due() == 0)
	assert(game.sim.route_stat_value("loansRepaid") == 1)
	assert(game.sim.state.ledger.any(func(row: Dictionary) -> bool: return row.category == "银行放款" and int(row.amount) == 50000))
	assert(game.sim.state.ledger.any(func(row: Dictionary) -> bool: return row.category == "提前结清贷款" and int(row.amount) == -repay_amount))

	var repeated_repay_cash: int = game.sim.state.cash
	game._on_action("repay_loan")
	game.dialog.hide()
	assert(game.sim.state.cash == repeated_repay_cash)
	assert(game.sim.route_stat_value("loansRepaid") == 1)
	game._on_action("advance", "confirmed")
	game.dialog.hide()
	assert(game.sim.state.months == 2)
	assert(game.sim.state.distress_months == 0)
	assert(game.sim.monthly_critical_risks().is_empty())
	game.render()
	await process_frame
	assert(_find_label(game.content, "当前没有现金危机或贷款逾期") != null)

	game.sim.state.agency = {"signed": true, "inventory": 10, "sold": 0, "revenue": 0}
	game.sim.create_order("学习微机", "agency", "agency", 1, 10000, "催收巡检客户")
	game.sim.state.orders[0].due_months = 2
	game.sim.state.orders[0].reliability = 95
	assert(game.sim.state.orders[0].id == "SO1")
	game._on_action("deliver", "SO1")
	game.dialog.hide()
	assert(game.sim.state.receivables[0].id == "AR-SO1")
	game._switch_tab(6)
	await process_frame
	assert(_find_label(game.content, "催收巡检客户 · 应收 ¥10,000 · 信用 95") != null)
	assert(_find_label(game.content, "催收推荐 · 温和催收 · ¥500") != null)
	var strategy_anchor := _find_label(game.content, "催收巡检客户 · 应收 ¥10,000")
	await _capture(STRATEGY_SHOT, strategy_anchor, 240)
	var dunning_cash: int = game.sim.state.cash
	game._on_action("dun_receivable", "AR-SO1")
	game.dialog.hide()
	assert(game.sim.state.cash == dunning_cash - 1000)
	assert(game.sim.state.receivables[0].due_months == 1)
	assert(game.sim.state.receivables[0].reliability == 100)
	assert(game.sim.state.receivables[0].collection_attempted)
	assert(game.sim.state.receivables[0].collection_strategy == "standard")
	assert(game.sim.state.receivables[0].collectionTrustDelta == 0)
	assert(_find_label(game.content, "已催收 · 账期与回款信用已修正 · 标准催收 · 客户信任 +0") != null)

	game.sim.state.receivables.push_front({
		"id": "AR-BAD-TEST", "customer": "坏账巡检客户", "amount": 10000,
		"due_months": 0, "reliability": 0, "overdue_months": 3, "status": "bad_debt"
	})
	game.sim.state.bad_debt = 10000
	game.render()
	await process_frame
	assert(_find_label(game.content, "坏账 · 坏账巡检客户 · 原应收 ¥10,000") != null)
	var bad_recovery_cash: int = game.sim.state.cash
	var bad_recovery_revenue: int = game.sim.state.total_revenue
	game._on_action("recover_bad_debt", "AR-BAD-TEST")
	game.dialog.hide()
	assert(game.sim.state.cash == bad_recovery_cash + 3000)
	assert(game.sim.state.bad_debt == 5000)
	assert(game.sim.state.total_revenue == bad_recovery_revenue)
	assert(game.sim.receivable_by_id("AR-BAD-TEST").status == "recovered")
	game._on_action("recover_bad_debt", "AR-BAD-TEST")
	game.dialog.hide()
	assert(game.sim.state.cash == bad_recovery_cash + 3000)
	await process_frame
	var recovery_anchor := _find_label(game.content, "坏账已追回 · 坏账巡检客户 · 回款 ¥5,000 · 费用 ¥2,000")
	await _capture(RECOVERY_SHOT, recovery_anchor, 80)
	var journey_analytics: Dictionary = game.sim.receivable_dun_analytics()
	assert(journey_analytics.attempts == 1 and journey_analytics.pending == 1)
	assert(journey_analytics.resolved == 0 and journey_analytics.successRate == 0)
	assert(journey_analytics.spent == 1000)
	assert(_find_label(game.content, "催收效果统计") != null)
	assert(_find_label(game.content, "标准催收 · 使用 1 · 已回款 0 · 待结算 1 · 坏账 0 · 成功率 0% · 费用 ¥1,000") != null)
	var analytics_anchor := _find_label(game.content, "催收效果统计")
	await _capture(ANALYTICS_SHOT, analytics_anchor, 100)

	game.sim.state.receivables.push_front({
		"id": "AR-SMALL", "customer": "小额巡检客户", "amount": 5000,
		"status": "pending", "due_months": 2, "reliability": 60, "overdue_months": 0
	})
	game.render()
	await process_frame
	assert(_find_label(game.content, "催收推荐 · 暂不催收 · 无费用") != null)
	assert(_find_label(game.content, "无需操作 · 保留原账期") != null)
	var amount_anchor := _find_label(game.content, "小额巡检客户 · 应收 ¥5,000")
	await _capture(AMOUNT_SHOT, amount_anchor, 80)

	print("FINANCE JOURNEY PASS · loan funding / duplicate borrowing guard / monthly arrears / cash-risk confirmation / early repayment / crisis recovery / receivable dunning / bad-debt recovery / strategy recommendation and analytics / amount-aware guidance")
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	DirAccess.remove_absolute(ARCHIVE_PATH)
	game.free()
	watchdog.free()
	quit(0)
