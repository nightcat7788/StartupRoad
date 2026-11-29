extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const ARCHIVE_PATH := "res://artifacts/test_sponsor_journey_archive.json"
const QUARTER_SHOT := "res://artifacts/v9.2-sponsor-journey-quarter.png"
const SCORE_SHOT := "res://artifacts/v9.2-sponsor-journey-score.png"
const ACHIEVEMENT_SHOT := "res://artifacts/v9.2-sponsor-journey-achievement.png"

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
	print("JOURNEY_CAPTURE · " + path)

func _run() -> void:
	watchdog = Timer.new()
	watchdog.wait_time = 30.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Sponsor journey preview timed out")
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
	var archive: Dictionary = game.sim.empty_career_archive()
	archive.bestSponsorFulfilled.techfund = 2
	archive.bestSponsorFulfilled.media = 1
	var archive_file := FileAccess.open(ARCHIVE_PATH, FileAccess.WRITE)
	assert(archive_file != null)
	archive_file.store_string(JSON.stringify(archive))
	archive_file.close()
	game.start_company_input.text = "传承巡检科技"
	game.start_ceo_input.text = "YQ"
	game._create_company_from_start()
	game.sim.state.settings.auto_save = false
	game.sim.state.settings.show_tips = false
	game.dialog.hide()
	assert(game.sim.state.legacy_sponsor_fulfilled.techfund == 2)

	game.sim.state.next_business_event_month = 999
	game.sim.state.months = 9
	game.sim.start_quarterly_challenge()
	game.sim.state.months = 11
	game._switch_tab(0)
	var cash_before: int = game.sim.state.cash
	var brand_before: int = game.sim.state.brand
	game._on_action("season_sponsor", "techfund")
	game.dialog.hide()
	assert(game.sim.state.cash == cash_before + 11000)
	assert(game.sim.state.brand == brand_before + 2)
	assert(game.sim.state.season_sponsor.legacyPartner)
	assert(game.sim.state.season_sponsor.upfront == 11000)
	await process_frame
	var sponsor_anchor := _find_label(game.content, "赞助传承 · 历史履约 2 次")
	await _capture(QUARTER_SHOT, sponsor_anchor)

	game.sim.state.total_quality_audits = int(game.sim.state.quarterly_active.startValue) + 4
	game._on_action("advance", "confirmed")
	game.dialog.hide()
	assert(game.sim.state.quarterly_competition_history.size() == 1)
	assert(game.sim.state.quarterly_competition_history[0].sponsorLegacyPartner)
	assert(game.sim.state.quarterly_competition_history[0].sponsorReward == 4000)
	game.sim.update_achievements()
	assert(game.sim.state.achievements.has("sponsor_legacy_first"))

	game._switch_tab(7)
	game.dialog.hide()
	await process_frame
	var score_anchor := _find_label(game.content, "赞助合作")
	await _capture(SCORE_SHOT, score_anchor, 80)
	var sponsor_score: Dictionary = game.sim.sponsor_career_score()
	assert(sponsor_score.points == 60)
	assert(game.sim.career_score_breakdown().rows.any(func(row: Dictionary) -> bool: return row.label == "赞助合作" and int(row.points) == 60))

	var achievement_cash: int = game.sim.state.cash
	game._on_action("claim_achievement", "sponsor_legacy_first")
	game.dialog.hide()
	assert(game.sim.state.cash == achievement_cash + 10000)
	assert(game.sim.state.achievement_claims.has("sponsor_legacy_first"))
	await process_frame
	var achievement_anchor := _find_label(game.content, "跨代信任")
	await _capture(ACHIEVEMENT_SHOT, achievement_anchor, 100)

	game._on_action("retire")
	assert(game.retire_confirm.visible)
	game._on_retire_confirmed()
	assert(not game.retire_confirm.visible)
	game.dialog.hide()
	assert(game.sim.state.career_recorded)
	var saved_archive: Dictionary = game.sim.load_career_archive()
	assert(saved_archive.bestSponsorFulfilled.techfund == 2)
	assert(saved_archive.careers.size() == 1)

	print("SPONSOR JOURNEY PASS · create company / legacy sponsor signing / monthly settlement / achievement claim / career score / retirement archive")
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	DirAccess.remove_absolute(ARCHIVE_PATH)
	game.free()
	watchdog.free()
	quit(0)
