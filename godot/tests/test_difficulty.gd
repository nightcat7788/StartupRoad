extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	var standard = Sim.new()
	standard.new_game()
	assert(standard.state.difficulty == "standard")
	assert(standard.state.strategy == "balanced")
	assert(standard.state.cash == 1000000)
	assert(standard.difficulty_info().name == "标准经营")
	assert(standard.strategy_info().name == "稳健起步")

	var story = Sim.new()
	var hard = Sim.new()
	story.new_game("story", "balanced")
	hard.new_game("hard", "balanced")
	assert(story.state.cash == 1200000)
	assert(hard.state.cash == 800000)
	assert(story.payroll() == 576)
	assert(standard.payroll() == 640)
	assert(hard.payroll() == 736)
	assert(story.office_rent() == 2700)
	assert(standard.office_rent() == 3000)
	assert(hard.office_rent() == 3450)
	assert(story.monthly_cost() < standard.monthly_cost())
	assert(hard.monthly_cost() > standard.monthly_cost())

	var summaries: Array[String] = []
	for sim in [story, standard, hard]:
		sim.state.agency.signed = true
		sim.generate_orders(summaries)
	assert(story.state.orders[0].qty > standard.state.orders[0].qty)
	assert(standard.state.orders[0].qty > hard.state.orders[0].qty)

	var technical = Sim.new()
	technical.new_game("standard", "technical")
	assert(technical.state.ability == 70)
	assert(technical.state.morale == 75)
	assert(technical.state.awareness == 8)
	assert(technical.start_research("software").ok)
	assert(standard.start_research("software").ok)
	assert(technical.advance_month().ok)
	assert(standard.advance_month().ok)
	assert(technical.state.research.progress > standard.state.research.progress)

	var merchant = Sim.new()
	merchant.new_game("standard", "merchant")
	assert(merchant.state.ability == 56)
	assert(merchant.state.morale == 80)
	assert(merchant.state.awareness == 22)
	assert(merchant.state.brand == 5)
	merchant.state.agency.signed = true
	merchant.generate_orders(summaries)
	var baseline_market = Sim.new()
	baseline_market.new_game()
	baseline_market.state.agency.signed = true
	baseline_market.generate_orders(summaries)
	assert(merchant.state.orders[0].qty > baseline_market.state.orders[0].qty)

	var scored: Array = []
	for mode in ["story", "standard", "hard"]:
		var sim = Sim.new()
		sim.new_game(mode, "balanced")
		sim.state.cash = 2000000
		sim.state.total_revenue = 5000000
		sim.state.orders_completed = 10
		sim.state.rep = 50
		sim.state.brand = 20
		scored.append(sim)
	assert(scored[0].career_score() < scored[1].career_score())
	assert(scored[2].career_score() > scored[1].career_score())
	assert(scored[0].career_score() == int(round(float(scored[1].career_score()) * 0.85)))
	assert(scored[2].career_score() == int(round(float(scored[1].career_score()) * 1.25)))
	var standard_breakdown: Dictionary = scored[1].career_score_breakdown()
	assert(standard_breakdown.rows.size() == 14)
	assert(standard_breakdown.rawTotal == 380)
	assert(standard_breakdown.multiplier == 1.0)
	assert(standard_breakdown.total == 380)
	assert(scored[0].career_score_breakdown().multiplier == 0.85)
	assert(scored[2].career_score_breakdown().multiplier == 1.25)
	var points_sum := 0
	for row in standard_breakdown.rows:
		points_sum += int(row.points)
	assert(points_sum == standard_breakdown.rawTotal)

	var story_mode = Sim.new()
	story_mode.new_game("story", "balanced")
	story_mode.state.months = 36
	story_mode.update_achievements()
	assert(story_mode.state.achievements.has("story_growth"))
	assert(not story_mode.state.achievements.has("hard_survivor"))
	assert(story_mode.achievement_list().size() == 22)
	assert(story_mode.achievement_list().any(func(row): return row.id == "story_growth" and row.mode == "story"))
	assert(not story_mode.achievement_list().any(func(row): return row.id == "hard_survivor"))
	var story_cash: int = story_mode.state.cash
	assert(story_mode.claim_achievement("story_growth").ok)
	assert(story_mode.state.cash == story_cash + 6000)
	assert(not story_mode.claim_achievement("story_growth").ok)

	var hard_mode = Sim.new()
	hard_mode.new_game("hard", "balanced")
	hard_mode.state.months = 60
	hard_mode.state.cash = 0
	hard_mode.update_achievements()
	assert(hard_mode.state.achievements.has("hard_survivor"))
	assert(hard_mode.achievement_list().any(func(row): return row.id == "hard_survivor"))

	var balanced_mode = Sim.new()
	balanced_mode.new_game("standard", "balanced")
	assert(balanced_mode.route_challenge_action().target == "projects")
	balanced_mode.state.total_projects = 5
	assert(balanced_mode.route_challenge_action().target == "research")
	balanced_mode.state.retired_products = [{"id": "BALANCED1"}]
	assert(balanced_mode.route_challenge_action().target == "market")
	balanced_mode.state.orders_completed = 9
	balanced_mode.update_achievements()
	assert(not balanced_mode.state.achievements.has("balanced_diversified"))
	balanced_mode.state.orders_completed = 10
	balanced_mode.update_achievements()
	assert(balanced_mode.state.achievements.has("balanced_diversified"))
	var balanced_challenge: Dictionary = balanced_mode.route_challenge()
	assert(balanced_challenge.current == 5)
	assert(balanced_challenge.secondaryCurrent == 1)
	assert(balanced_challenge.tertiaryCurrent == 10)
	assert(balanced_challenge.complete)
	var balanced_reward: Dictionary = balanced_mode.route_achievement_status()
	assert(balanced_reward.id == "balanced_diversified")
	assert(balanced_reward.reward == 8000)
	assert(balanced_reward.complete)
	assert(balanced_reward.unlocked)
	assert(not balanced_reward.claimed)
	var balanced_cash: int = balanced_mode.state.cash
	assert(balanced_mode.claim_achievement("balanced_diversified").ok)
	assert(balanced_mode.state.cash == balanced_cash + 8000)
	assert(balanced_mode.route_achievement_status().claimed)

	var technical_mode = Sim.new()
	technical_mode.new_game("standard", "technical")
	technical_mode.state.retired_products = [{"id": "OLD1"}, {"id": "OLD2"}]
	technical_mode.update_achievements()
	assert(technical_mode.state.achievements.has("technical_innovation"))
	assert(technical_mode.route_challenge().current == 2)
	assert(technical_mode.route_challenge().complete)
	assert(not technical_mode.state.achievements.has("merchant_network"))
	var technical_cash: int = technical_mode.state.cash
	assert(technical_mode.claim_achievement("technical_innovation").ok)
	assert(technical_mode.state.cash == technical_cash + 10000)
	assert(not technical_mode.claim_achievement("merchant_network").ok)

	var merchant_mode = Sim.new()
	merchant_mode.new_game("standard", "merchant")
	merchant_mode.state.orders_completed = 20
	merchant_mode.update_achievements()
	assert(merchant_mode.state.achievements.has("merchant_network"))
	assert(merchant_mode.route_challenge().current == 20)
	assert(merchant_mode.route_challenge().complete)
	assert(merchant_mode.achievement_list().any(func(row): return row.id == "merchant_network" and row.mode == "merchant"))

	var standard_modes = Sim.new()
	standard_modes.new_game()
	standard_modes.state.months = 120
	standard_modes.update_achievements()
	for id in standard_modes.mode_achievement_defs():
		assert(not standard_modes.state.achievements.has(id))
	assert(standard_modes.achievement_list().size() == 21)
	assert(standard_modes.route_challenge().name == "稳健起步")
	assert(not standard_modes.route_challenge().complete)
	var action_targets := {"technical": "research", "merchant": "market", "capital": "finance", "incubator": "research", "franchise": "market"}
	for strategy in action_targets:
		standard_modes.state.strategy = strategy
		assert(standard_modes.route_challenge_action().target == action_targets[strategy])
	standard_modes.state.strategy = "balanced"

	var manager = Sim.new()
	assert(manager.start_company("模式测试科技", "YQ", "hard", "merchant").ok)
	assert(manager.state.company == "模式测试科技")
	assert(manager.state.difficulty == "hard")
	assert(manager.state.strategy == "merchant")
	assert(manager.state.cash == 800000)
	var before_invalid := JSON.stringify(manager.state)
	assert(not manager.start_company("非法模式公司", "CEO", "missing", "balanced").ok)
	assert(JSON.stringify(manager.state) == before_invalid)
	assert(not manager.start_company("非法策略公司", "CEO", "standard", "missing").ok)
	assert(JSON.stringify(manager.state) == before_invalid)
	var save_path := "res://artifacts/test_difficulty.json"
	assert(manager.save_game(save_path).ok)
	var loaded = Sim.new()
	loaded.new_game()
	assert(loaded.load_game(save_path).ok)
	assert(loaded.state.difficulty == "hard")
	assert(loaded.state.strategy == "merchant")
	assert(loaded.state.cash == 800000)
	assert(loaded.payroll() == 736)
	assert(loaded.difficulty_info().score_factor == 1.25)
	assert(loaded.strategy_info().sales_factor == 1.12)
	DirAccess.remove_absolute(save_path)

	var archive_path := "res://artifacts/test_career_archive.json"
	var first = Sim.new()
	first.career_archive_file = archive_path
	first.new_game("hard", "merchant")
	first.state.company = "第一生涯科技"
	first.state.months = 12
	first.state.cash = 5000000
	first.state.total_revenue = 10000000
	first.state.orders_completed = 50
	assert(first.retire_career().ok)
	assert(first.state.career_recorded)
	var first_view: Dictionary = first.career_archive_view()
	assert(first_view.count == 1)
	var best_score := int(first_view.currentBest.score)
	assert(best_score == first.state.career_result.score)
	assert(first.record_career_archive("active").ok)
	assert(first.career_archive_view().count == 1)

	var second = Sim.new()
	second.career_archive_file = archive_path
	second.new_game("hard", "merchant")
	second.state.company = "第二生涯科技"
	second.state.months = 12
	second.state.cash = 0
	second.state.total_revenue = 0
	assert(second.retire_career().ok)
	var second_view: Dictionary = second.career_archive_view()
	assert(second_view.count == 2)
	assert(second_view.currentBest.score == best_score)
	assert(second_view.recent[0].company == "第二生涯科技")
	assert(second_view.recent[1].company == "第一生涯科技")

	var third = Sim.new()
	third.career_archive_file = archive_path
	third.new_game("hard", "merchant")
	third.state.company = "最佳生涯科技"
	third.state.months = 24
	third.state.cash = 10000000
	third.state.total_revenue = 20000000
	third.state.orders_completed = 100
	assert(third.retire_career().ok)
	assert(third.career_archive_view().currentBest.score > best_score)

	var other_mode = Sim.new()
	other_mode.career_archive_file = archive_path
	other_mode.new_game("standard", "balanced")
	var other_view: Dictionary = other_mode.career_archive_view()
	assert(other_view.count == 3)
	assert(other_view.currentBest.is_empty())
	assert(other_view.overallBest == third.state.career_result.score)

	var bankrupt = Sim.new()
	bankrupt.career_archive_file = archive_path
	bankrupt.new_game("story", "balanced")
	bankrupt.state.cash = -60000
	assert(bankrupt.advance_month().ok)
	assert(bankrupt.state.game_over)
	assert(bankrupt.state.career_recorded)
	assert(bankrupt.career_archive_view().count == 4)
	assert(bankrupt.career_archive_view().recent[0].reason == "bankruptcy")
	DirAccess.remove_absolute(archive_path)

	var invalid_archive_path := "res://artifacts/test_invalid_career_archive.json"
	var invalid_archive := FileAccess.open(invalid_archive_path, FileAccess.WRITE)
	invalid_archive.store_string("{broken")
	invalid_archive.close()
	var invalid = Sim.new()
	invalid.career_archive_file = invalid_archive_path
	invalid.new_game()
	assert(not String(invalid.career_archive_view().loadError).is_empty())
	assert(not invalid.record_career_archive("active").ok)
	assert(not invalid.state.career_recorded)
	DirAccess.remove_absolute(invalid_archive_path)

	var progression_path := "res://artifacts/test_career_progression.json"
	var newbie = Sim.new()
	newbie.career_archive_file = progression_path
	newbie.new_game()
	assert(newbie.state.legacy_level == 0)
	assert(newbie.state.legacy_fame == 0)
	assert(newbie.state.cash == 1000000)
	newbie.state.months = 12
	newbie.state.cash = 10000000
	newbie.state.total_revenue = 20000000
	newbie.state.orders_completed = 100
	newbie.state.rep = 100
	newbie.state.brand = 100
	var fame_per_career := newbie.career_score()
	assert(fame_per_career == 1200)
	assert(newbie.record_career_archive("active").ok)
	var level_one_profile: Dictionary = newbie.career_profile()
	assert(level_one_profile.fame == 1200)
	assert(level_one_profile.level == 1)
	assert(level_one_profile.nextThreshold == 1500)
	assert(level_one_profile.remaining == 300)

	var level_one = Sim.new()
	level_one.career_archive_file = progression_path
	level_one.new_game()
	assert(level_one.state.legacy_level == 1)
	assert(level_one.state.cash == 1020000)
	assert(level_one.state.ability == 62)
	assert(level_one.strategy_is_unlocked("capital"))
	assert(not level_one.strategy_is_unlocked("incubator"))
	var locked_before := JSON.stringify(level_one.state)
	assert(not level_one.start_company("锁定策略公司", "CEO", "standard", "incubator").ok)
	assert(JSON.stringify(level_one.state) == locked_before)
	level_one.new_game("standard", "capital")
	assert(level_one.state.strategy == "capital")
	assert(level_one.state.cash == 1020000)
	assert(level_one.state.ability == 58)
	assert(level_one.state.brand == 2)
	assert(level_one.credit_limit() == 150000)
	for loan_round in range(2):
		assert(level_one.borrow_loan("small").ok)
		assert(level_one.repay_loan().ok)
	assert(level_one.route_stat_value("loansBorrowed") == 2)
	assert(level_one.route_stat_value("loansRepaid") == 2)
	level_one.update_achievements()
	assert(level_one.state.achievements.has("capital_leverage"))
	var capital_challenge: Dictionary = level_one.route_challenge()
	assert(capital_challenge.current == 2)
	assert(capital_challenge.secondaryCurrent == 2)
	assert(capital_challenge.complete)
	var capital_cash: int = level_one.state.cash
	assert(level_one.claim_achievement("capital_leverage").ok)
	assert(level_one.state.cash == capital_cash + 12000)
	level_one.new_game("standard", "incubator")
	assert(level_one.state.strategy == "balanced")
	level_one.state.cash = 10000000
	level_one.state.total_revenue = 20000000
	level_one.state.orders_completed = 100
	level_one.state.rep = 100
	level_one.state.brand = 100
	assert(level_one.record_career_archive("active").ok)
	assert(level_one.career_profile().fame == 2400)
	assert(level_one.career_profile().level == 2)

	var level_two = Sim.new()
	level_two.career_archive_file = progression_path
	level_two.new_game()
	assert(level_two.state.legacy_level == 2)
	assert(level_two.state.cash == 1020000)
	assert(level_two.state.ability == 65)
	assert(level_two.state.morale == 81)
	assert(level_two.strategy_is_unlocked("incubator"))
	assert(not level_two.strategy_is_unlocked("franchise"))
	level_two.new_game("standard", "incubator")
	assert(level_two.state.strategy == "incubator")
	assert(level_two.state.ability == 71)
	assert(level_two.state.morale == 81)
	assert(level_two.state.brand == 2)
	assert(level_two.strategy_info().research_bonus == 8)
	level_two.state.patents = {"software": 2, "hardware": 2, "game": 2}
	assert(level_two.total_patent_levels() == 6)
	level_two.update_achievements()
	assert(level_two.state.achievements.has("incubator_patents"))
	assert(level_two.route_challenge().current == 6)
	assert(level_two.route_challenge().complete)
	level_two.new_game("standard", "franchise")
	assert(level_two.state.strategy == "balanced")
	level_two.state.cash = 10000000
	level_two.state.total_revenue = 20000000
	level_two.state.orders_completed = 100
	level_two.state.rep = 100
	level_two.state.brand = 100
	assert(level_two.record_career_archive("active").ok)
	assert(level_two.career_profile().fame == 3600)
	assert(level_two.career_profile().level == 3)
	assert(level_two.career_profile().nextThreshold == -1)

	var level_three = Sim.new()
	level_three.career_archive_file = progression_path
	level_three.new_game()
	assert(level_three.state.legacy_level == 3)
	assert(level_three.state.cash == 1030000)
	assert(level_three.state.ability == 67)
	assert(level_three.state.morale == 83)
	assert(level_three.state.brand == 5)
	assert(level_three.state.awareness == 17)
	var franchise = Sim.new()
	franchise.career_archive_file = progression_path
	franchise.new_game("standard", "franchise")
	assert(franchise.state.strategy == "franchise")
	assert(franchise.state.cash == 1030000)
	assert(franchise.state.ability == 65)
	assert(franchise.state.morale == 87)
	assert(franchise.state.awareness == 30)
	assert(franchise.state.brand == 15)
	assert(franchise.strategy_info().sales_factor == 1.2)
	franchise.state.agency.sold = 500
	franchise.customer_info("连锁路线客户").renewals = 4
	franchise.update_achievements()
	assert(not franchise.state.achievements.has("franchise_network"))
	franchise.customer_info("连锁路线客户").renewals = 5
	assert(franchise.total_renewals() == 5)
	franchise.update_achievements()
	assert(franchise.state.achievements.has("franchise_network"))
	assert(franchise.route_challenge().current == 500)
	assert(franchise.route_challenge().secondaryCurrent == 5)
	assert(franchise.route_challenge().complete)
	var progression_save := "res://artifacts/test_career_progression_save.json"
	assert(level_three.save_game(progression_save).ok)
	DirAccess.remove_absolute(progression_path)
	var restored = Sim.new()
	restored.career_archive_file = progression_path
	restored.new_game()
	assert(restored.state.legacy_level == 0)
	assert(restored.load_game(progression_save).ok)
	assert(restored.state.legacy_level == 3)
	assert(restored.state.legacy_fame == 3600)
	assert(restored.state.cash == 1030000)
	assert(restored.legacy_info().name == "中关村品牌传承")
	DirAccess.remove_absolute(progression_save)

	var old_archive_path := "res://artifacts/test_old_archive_fame.json"
	var old_archive := FileAccess.open(old_archive_path, FileAccess.WRITE)
	old_archive.store_string(JSON.stringify({"version": 1, "careers": [{"score": 600}, {"score": 500}], "bestByMode": {}}))
	old_archive.close()
	var old_profile = Sim.new()
	old_profile.career_archive_file = old_archive_path
	old_profile.new_game()
	assert(old_profile.career_profile().fame == 1100)
	assert(old_profile.career_profile().level == 1)
	assert(old_profile.state.cash == 1020000)
	DirAccess.remove_absolute(old_archive_path)

	var legacy = Sim.new()
	legacy.new_game()
	legacy.state.erase("difficulty")
	legacy.state.erase("strategy")
	legacy.state.erase("career_recorded")
	legacy.state.erase("legacy_level")
	legacy.state.erase("legacy_fame")
	legacy.state.erase("route_stats")
	legacy.migrate_state()
	assert(legacy.state.difficulty == "standard")
	assert(legacy.state.strategy == "balanced")
	assert(not legacy.state.career_recorded)
	assert(legacy.state.legacy_level == 0)
	assert(legacy.state.legacy_fame == 0)
	assert(legacy.route_stat_value("loansBorrowed") == 0)
	assert(legacy.route_stat_value("loansRepaid") == 0)
	legacy.new_game("missing", "missing")
	assert(legacy.state.difficulty == "standard")
	assert(legacy.state.strategy == "balanced")

	print("DIFFICULTY PASS · modes / career archive / legacy levels / advanced strategies / route stats / capital loan and repayment challenge / incubator patent challenge / franchise sales and renewal challenge / three advanced achievements / restored legacy state / invalid archive fallback / save-load / migration")
	quit(0)
