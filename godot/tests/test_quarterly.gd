extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func advance_times(sim, count: int) -> void:
	for index in range(count):
		sim.state.pending_event = {}
		assert(sim.advance_month().ok)

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 8.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Quarterly challenge test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()

	var sim = Sim.new()
	sim.new_game()
	var initial: Dictionary = sim.quarterly_challenge_info()
	assert(initial.id == "delivery")
	assert(initial.quarter == 1)
	assert(initial.current == 0)
	assert(initial.target == 2)
	assert(initial.remainingMonths == 3)
	assert(not initial.complete)
	assert(sim.state.quarterly_history.is_empty())
	assert(sim.state.quarterly_competition_history.is_empty())
	var initial_competition: Dictionary = sim.quarterly_competition_info()
	assert(initial_competition.playerScore == 0)
	assert(initial_competition.rank == 4)
	assert(initial_competition.rivals.size() == 3)
	assert(initial_competition.leader.name == "远东电脑")
	assert(initial_competition.leader.score == 91)
	assert(initial_competition.leader.actionId == "tech_push")
	assert(initial_competition.leader.actionBonus == 4)
	assert(initial_competition.leader.styleName == "技术突破")
	assert(not initial_competition.projectedWin)
	var adaptive = Sim.new()
	adaptive.new_game()
	assert(adaptive.state.quarterly_rival_history.is_empty())
	assert(adaptive.state.quarterly_counter.is_empty())
	assert(adaptive.quarterly_rival_scaling("yuandong").adjustment == 0)
	assert(adaptive.quarterly_rival_scaling("yuandong").label == "满 4 轮后动态调整")
	adaptive.state.quarterly_rival_history = {
		"yuandong": [{"won": true}, {"won": true}, {"won": true}, {"won": false}],
		"xinghe": [{"won": true}, {"won": true}, {"won": false}, {"won": false}],
		"beichen": [{"won": true}, {"won": false}, {"won": false}, {"won": false}]
	}
	var strong_scaling: Dictionary = adaptive.quarterly_rival_scaling("yuandong")
	assert(strong_scaling.rounds == 4)
	assert(strong_scaling.winRate == 75)
	assert(strong_scaling.adjustment == 10)
	assert(adaptive.quarterly_rival_scaling("xinghe").winRate == 50)
	assert(adaptive.quarterly_rival_scaling("xinghe").adjustment == 0)
	assert(adaptive.quarterly_rival_scaling("beichen").winRate == 25)
	assert(adaptive.quarterly_rival_scaling("beichen").adjustment == -10)
	var adaptive_info: Dictionary = adaptive.quarterly_competition_info()
	assert(adaptive_info.scalingMode == "individual")
	assert(adaptive_info.leader.id == "yuandong")
	assert(adaptive_info.leader.score == 101)
	assert(adaptive_info.rivals[0].strengthAdjustment == 10)
	assert(adaptive_info.rivals[1].id == "xinghe" and adaptive_info.rivals[1].score == 70)
	assert(adaptive_info.rivals[1].strengthAdjustment == 0)
	assert(adaptive_info.rivals[2].id == "beichen" and adaptive_info.rivals[2].score == 54)
	assert(adaptive_info.rivals[2].strengthAdjustment == -10)
	var adaptive_history_before := JSON.stringify(adaptive.state.quarterly_rival_history)
	var losing_forecast: Dictionary = adaptive.quarterly_rival_forecast("yuandong")
	assert(losing_forecast.available)
	assert(not losing_forecast.projectedWon)
	assert(losing_forecast.projectedRounds == 5)
	assert(losing_forecast.projectedWinRate == 60)
	assert(losing_forecast.currentAdjustment == 10)
	assert(losing_forecast.nextAdjustment == 0)
	assert(losing_forecast.delta == -10)
	assert(JSON.stringify(adaptive.state.quarterly_rival_history) == adaptive_history_before)
	assert(not adaptive.quarterly_rival_forecast("unknown").available)
	var losing_strategy: Dictionary = adaptive.quarterly_counterstrategy()
	assert(losing_strategy.available)
	assert(losing_strategy.challengeId == "delivery")
	assert(losing_strategy.action == "market")
	assert(losing_strategy.actionLabel == "前往市场订单")
	assert(losing_strategy.gap == 102)
	assert(losing_strategy.detail.contains("再交付 2 笔订单"))
	assert(not losing_strategy.projectedWin)
	adaptive.state.orders_completed = 3
	var winning_forecast: Dictionary = adaptive.quarterly_rival_forecast("yuandong")
	assert(winning_forecast.projectedWon)
	assert(winning_forecast.projectedRounds == 5)
	assert(winning_forecast.projectedWinRate == 80)
	assert(winning_forecast.nextAdjustment == 10)
	assert(winning_forecast.delta == 0)
	var recovering_forecast: Dictionary = adaptive.quarterly_rival_forecast("beichen")
	assert(recovering_forecast.projectedWon)
	assert(recovering_forecast.projectedWinRate == 40)
	assert(recovering_forecast.currentAdjustment == -10)
	assert(recovering_forecast.nextAdjustment == 0)
	assert(recovering_forecast.delta == 10)
	var winning_strategy: Dictionary = adaptive.quarterly_counterstrategy()
	assert(winning_strategy.projectedWin)
	assert(winning_strategy.title == "巩固比拼优势")
	assert(winning_strategy.gap == 0)
	assert(winning_strategy.nextAdjustment == 10)
	var counter_routes = Sim.new()
	counter_routes.new_game()
	counter_routes.state.months = 3
	counter_routes.start_quarterly_challenge()
	assert(counter_routes.quarterly_counterstrategy().challengeId == "research")
	assert(counter_routes.quarterly_counterstrategy().action == "research")
	counter_routes.state.months = 6
	counter_routes.start_quarterly_challenge()
	assert(counter_routes.quarterly_counterstrategy().challengeId == "cash")
	assert(counter_routes.quarterly_counterstrategy().action == "finance")
	counter_routes.state.months = 9
	counter_routes.start_quarterly_challenge()
	assert(counter_routes.quarterly_counterstrategy().challengeId == "quality")
	assert(counter_routes.quarterly_counterstrategy().action == "research")
	assert(counter_routes.quarterly_counterstrategy().actionLabel == "前往品质管理")
	var forecast_cap = Sim.new()
	forecast_cap.new_game()
	var full_history: Array = []
	for index in range(12):
		full_history.append({"won": true})
	forecast_cap.state.quarterly_rival_history = {"yuandong": full_history}
	var capped_forecast: Dictionary = forecast_cap.quarterly_rival_forecast("yuandong")
	assert(capped_forecast.projectedRounds == 12)
	assert(capped_forecast.projectedWinRate == 92)
	assert(capped_forecast.nextAdjustment == 10)
	assert(forecast_cap.state.quarterly_rival_history.yuandong.size() == 12)
	adaptive.state.quarterly_rival_history["yuandong"] = [
		{"won": true}, {"won": true}, {"won": false}, {"won": false}
	]
	assert(adaptive.quarterly_rival_scaling("yuandong").winRate == 50)
	assert(adaptive.quarterly_rival_scaling("yuandong").adjustment == 0)
	assert(adaptive.quarterly_competition_info().leader.score == 91)
	assert(adaptive.quarterly_competition_info().rivals[2].score == 54)
	adaptive.state.quarterly_rival_history["yuandong"] = [
		{"won": true}, {"won": false}, {"won": false}, {"won": false}
	]
	assert(adaptive.quarterly_rival_scaling("yuandong").winRate == 25)
	assert(adaptive.quarterly_rival_scaling("yuandong").adjustment == -10)
	assert(adaptive.quarterly_competition_info().leader.score == 81)

	var counterplay = Sim.new()
	counterplay.new_game()
	assert(counterplay.quarterly_rival_action("yuandong", 1).id == "tech_push")
	assert(counterplay.quarterly_rival_action("yuandong", 2).id == "hardware_update")
	assert(counterplay.quarterly_rival_action("yuandong", 3).id == "patent_layout")
	assert(counterplay.quarterly_rival_action("yuandong", 4).id == "tech_push")
	assert(counterplay.quarterly_rival_action("unknown", 1).is_empty())
	var counter_cash: int = counterplay.state.cash
	var counter_brand: int = counterplay.state.brand
	assert(not counterplay.counter_quarterly_rival("unknown").ok)
	assert(counterplay.state.cash == counter_cash)
	assert(counterplay.counter_quarterly_rival("yuandong").ok)
	assert(counterplay.state.cash == counter_cash - 5000)
	assert(counterplay.state.quarterly_counter.targetWasLeader)
	var countered_info: Dictionary = counterplay.quarterly_competition_info()
	assert(countered_info.leader.id == "yuandong")
	assert(countered_info.leader.score == 87)
	assert(countered_info.leader.countered)
	assert(countered_info.leader.effectiveActionBonus == 0)
	assert(not counterplay.counter_quarterly_rival("yuandong").ok)
	assert(counterplay.state.cash == counter_cash - 5000)
	counterplay.state.orders_completed = 2
	var counter_summary: Array[String] = []
	counterplay.close_quarterly_competition(counter_summary)
	assert(counterplay.state.quarterly_competition_history[0].won)
	assert(counterplay.state.quarterly_competition_history[0].reward == 3000)
	assert(counterplay.state.quarterly_competition_history[0].counterReward == 2000)
	assert(counterplay.state.quarterly_competition_history[0].counterRivalId == "yuandong")
	assert(counterplay.state.quarterly_competition_history[0].rivalActionId == "tech_push")
	assert(counterplay.state.cash == counter_cash)
	assert(counterplay.state.brand == counter_brand + 3)
	assert(counterplay.state.quarterly_rival_history.yuandong[0].countered)
	var successful_counter_stats: Dictionary = counterplay.quarterly_counter_stats()
	assert(successful_counter_stats.attempts == 1)
	assert(successful_counter_stats.eligibleAttempts == 1)
	assert(successful_counter_stats.successes == 1)
	assert(successful_counter_stats.successRate == 100)
	assert(successful_counter_stats.totalRewards == 2000)
	assert(successful_counter_stats.totalCost == 5000)
	assert(successful_counter_stats.netReward == -3000)
	var successful_counter_review: Array[Dictionary] = counterplay.quarterly_counter_review()
	assert(successful_counter_review.size() == 1)
	assert(successful_counter_review[0].title == "克制成功")
	assert(successful_counter_review[0].rivalName == "远东电脑")
	assert(successful_counter_review[0].cost == 5000 and successful_counter_review[0].reward == 2000)
	var counter_ledger_found := false
	for entry in counterplay.state.ledger:
		if String(entry.category) == "季度克制奖励" and int(entry.amount) == 2000:
			counter_ledger_found = true
	assert(counter_ledger_found)
	counterplay.state.months = 3
	counterplay.start_quarterly_challenge()
	assert(counterplay.counter_quarterly_rival("yuandong").ok)
	assert(counterplay.state.quarterly_counter.actionId == "hardware_update")

	var nonleader_counter = Sim.new()
	nonleader_counter.new_game()
	assert(nonleader_counter.counter_quarterly_rival("xinghe").ok)
	assert(not nonleader_counter.state.quarterly_counter.targetWasLeader)
	nonleader_counter.state.orders_completed = 3
	var nonleader_summary: Array[String] = []
	nonleader_counter.close_quarterly_competition(nonleader_summary)
	assert(nonleader_counter.state.quarterly_competition_history[0].won)
	assert(nonleader_counter.state.quarterly_competition_history[0].counterReward == 0)
	assert(nonleader_counter.state.quarterly_rival_history.xinghe[0].countered)
	assert(nonleader_counter.quarterly_counter_stats().attempts == 1)
	assert(nonleader_counter.quarterly_counter_stats().eligibleAttempts == 0)
	assert(nonleader_counter.quarterly_counter_stats().successRate == 0)
	assert(nonleader_counter.quarterly_counter_stats().netReward == -4000)
	assert(nonleader_counter.quarterly_counter_review()[0].title == "目标非当季最强")

	var losing_counter = Sim.new()
	losing_counter.new_game()
	var losing_cash: int = losing_counter.state.cash
	assert(losing_counter.counter_quarterly_rival("yuandong").ok)
	var losing_summary: Array[String] = []
	losing_counter.close_quarterly_competition(losing_summary)
	assert(not losing_counter.state.quarterly_competition_history[0].won)
	assert(losing_counter.state.quarterly_competition_history[0].counterReward == 0)
	assert(losing_counter.state.cash == losing_cash - 5000)
	assert(losing_counter.quarterly_counter_review()[0].title == "比拼未获胜")
	assert(losing_counter.quarterly_counter_review()[0].eligible)
	var poor_counter = Sim.new()
	poor_counter.new_game()
	poor_counter.state.cash = 0
	assert(not poor_counter.counter_quarterly_rival("yuandong").ok)
	assert(poor_counter.state.quarterly_counter.is_empty())

	var planning = Sim.new()
	planning.new_game()
	var plans: Array[Dictionary] = planning.quarterly_counter_plans("yuandong")
	assert(plans.size() == 3)
	var standard_plan: Dictionary = planning.quarterly_counter_plan("yuandong", "standard")
	var economy_plan: Dictionary = planning.quarterly_counter_plan("yuandong", "economy")
	var overdrive_plan: Dictionary = planning.quarterly_counter_plan("yuandong", "overdrive")
	assert(standard_plan.cost == 5000 and standard_plan.reduction == 4)
	assert(standard_plan.reward == 2000 and standard_plan.brandReward == 1)
	assert(standard_plan.cashAfter == 995000 and standard_plan.reserveSafe)
	assert(standard_plan.monthlyReserve == 3640)
	assert(economy_plan.cost == 3000 and economy_plan.reduction == 2)
	assert(economy_plan.reward == 1000 and economy_plan.brandReward == 0)
	assert(overdrive_plan.cost == 7500 and overdrive_plan.reduction == 6)
	assert(overdrive_plan.reward == 3000 and overdrive_plan.brandReward == 2)
	assert(overdrive_plan.lossBrandPenalty == 2)
	assert(not overdrive_plan.unlocked)
	var planning_cash: int = planning.state.cash
	assert(not planning.counter_quarterly_rival("yuandong", "overdrive").ok)
	assert(not planning.counter_quarterly_rival("yuandong", "invalid").ok)
	assert(planning.state.cash == planning_cash)
	assert(planning.state.quarterly_counter.is_empty())
	assert(planning.quarterly_counter_plan("unknown", "standard").is_empty())
	var planning_recommendation: Dictionary = planning.quarterly_counter_recommendation()
	assert(planning_recommendation.available)
	assert(planning_recommendation.planId == "standard")
	assert(planning_recommendation.cost == 5000)
	assert(planning_recommendation.reserveSafe)
	assert(planning_recommendation.reason == "现金安全，完整抵消行动加成且无额外风险")

	var winning_recommendation = Sim.new()
	winning_recommendation.new_game()
	winning_recommendation.state.orders_completed = 3
	var winning_recommendation_info: Dictionary = winning_recommendation.quarterly_counter_recommendation()
	assert(winning_recommendation_info.available)
	assert(winning_recommendation_info.planId == "economy")
	assert(winning_recommendation_info.reason.contains("当前已可获胜"))

	var minimum_budget = Sim.new()
	minimum_budget.new_game()
	minimum_budget.state.cash = 3000
	var minimum_recommendation: Dictionary = minimum_budget.quarterly_counter_recommendation()
	assert(minimum_recommendation.available)
	assert(minimum_recommendation.planId == "economy")
	assert(not minimum_recommendation.reserveSafe)
	assert(minimum_recommendation.cashAfter == 0)

	var economy_counter = Sim.new()
	economy_counter.new_game()
	var economy_cash: int = economy_counter.state.cash
	var economy_brand: int = economy_counter.state.brand
	assert(economy_counter.counter_quarterly_rival("yuandong", "economy").ok)
	assert(economy_counter.state.cash == economy_cash - 3000)
	var economy_info: Dictionary = economy_counter.quarterly_competition_info()
	assert(economy_info.leader.score == 89)
	assert(economy_info.leader.effectiveActionBonus == 2)
	assert(economy_info.leader.counterReduction == 2)
	assert(economy_info.leader.counterPlanId == "economy")
	economy_counter.state.orders_completed = 2
	var economy_summary: Array[String] = []
	economy_counter.close_quarterly_competition(economy_summary)
	assert(economy_counter.state.quarterly_competition_history[0].counterReward == 1000)
	assert(economy_counter.state.quarterly_competition_history[0].counterBrandReward == 0)
	assert(economy_counter.state.quarterly_competition_history[0].counterPlanName == "节约反制")
	assert(economy_counter.state.cash == economy_cash + 1000)
	assert(economy_counter.state.brand == economy_brand + 2)
	assert(economy_counter.quarterly_counter_review()[0].detail.contains("¥1,000"))

	var risk_counter = Sim.new()
	risk_counter.new_game()
	risk_counter.state.quarterly_competition_history = [{"counterUsed": true, "counterReward": 2000}]
	assert(risk_counter.quarterly_counter_plan("yuandong", "overdrive").unlocked)
	var risk_recommendation: Dictionary = risk_counter.quarterly_counter_recommendation()
	assert(risk_recommendation.available)
	assert(risk_recommendation.planId == "overdrive")
	assert(risk_recommendation.reason.contains("强攻可额外压低 2 分"))
	assert(risk_recommendation.lossBrandPenalty == 2)
	var risk_cash: int = risk_counter.state.cash
	var risk_brand: int = risk_counter.state.brand
	assert(risk_counter.counter_quarterly_rival("yuandong", "overdrive").ok)
	assert(risk_counter.state.cash == risk_cash - 7500)
	var risk_info: Dictionary = risk_counter.quarterly_competition_info()
	assert(risk_info.leader.score == 85)
	assert(risk_info.leader.effectiveActionBonus == -2)
	assert(risk_info.leader.counterReduction == 6)
	risk_counter.state.orders_completed = 2
	var risk_summary: Array[String] = []
	risk_counter.close_quarterly_competition(risk_summary)
	assert(risk_counter.state.quarterly_competition_history[0].counterReward == 3000)
	assert(risk_counter.state.quarterly_competition_history[0].counterBrandReward == 2)
	assert(risk_counter.state.quarterly_competition_history[0].counterLossBrandPenalty == 0)
	assert(risk_counter.state.cash == risk_cash - 1500)
	assert(risk_counter.state.brand == risk_brand + 4)

	var risk_loss = Sim.new()
	risk_loss.new_game()
	risk_loss.state.quarterly_competition_history = [{"counterUsed": true, "counterReward": 2000}]
	risk_loss.state.brand = 10
	var risk_loss_cash: int = risk_loss.state.cash
	assert(risk_loss.counter_quarterly_rival("yuandong", "overdrive").ok)
	var risk_loss_summary: Array[String] = []
	risk_loss.close_quarterly_competition(risk_loss_summary)
	assert(not risk_loss.state.quarterly_competition_history[0].won)
	assert(risk_loss.state.quarterly_competition_history[0].counterReward == 0)
	assert(risk_loss.state.quarterly_competition_history[0].counterLossBrandPenalty == 2)
	assert(risk_loss.state.cash == risk_loss_cash - 7500)
	assert(risk_loss.state.brand == 8)
	assert(risk_loss.quarterly_counter_review()[0].lossBrandPenalty == 2)

	var budget_counter = Sim.new()
	budget_counter.new_game()
	budget_counter.state.cash = 2500
	assert(not budget_counter.quarterly_counter_plan("yuandong", "standard").affordable)
	assert(not budget_counter.quarterly_counter_plan("yuandong", "economy").affordable)
	assert(not budget_counter.quarterly_counter_recommendation().available)
	assert(budget_counter.quarterly_counter_recommendation().reason.contains("无法承担"))
	budget_counter.state.cash = 3200
	var risky_budget: Dictionary = budget_counter.quarterly_counter_plan("yuandong", "economy")
	assert(risky_budget.affordable)
	assert(not risky_budget.reserveSafe)
	assert(risky_budget.cashAfter == 200)
	var budget_recommendation: Dictionary = budget_counter.quarterly_counter_recommendation()
	assert(budget_recommendation.available)
	assert(budget_recommendation.planId == "economy")
	assert(budget_recommendation.reason.contains("控制成本"))
	assert(budget_counter.counter_quarterly_rival("yuandong", budget_recommendation.planId).ok)
	assert(budget_counter.state.cash == 200)
	assert(not budget_counter.quarterly_counter_recommendation().available)
	assert(not sim.season_final_info().active)

	var season = Sim.new()
	season.new_game()
	season.state.months = 9
	season.start_quarterly_challenge()
	var season_stage_one: Dictionary = season.season_final_info()
	assert(season_stage_one.active)
	assert(season_stage_one.stage == 1)
	assert(season_stage_one.stageName == "入围赛")
	assert(season_stage_one.bonus == 0)
	assert(season_stage_one.remainingMonths == 3)
	var season_one_info: Dictionary = season.quarterly_competition_info()
	assert(season_one_info.leader.score == 97)
	assert(season_one_info.leader.seasonBonus == 0)
	season.state.months = 10
	var season_stage_two: Dictionary = season.season_final_info()
	assert(season_stage_two.stage == 2)
	assert(season_stage_two.stageName == "淘汰赛")
	assert(season_stage_two.bonus == 2)
	assert(season.quarterly_competition_info().leader.score == 99)
	season.state.months = 11
	var season_stage_three: Dictionary = season.season_final_info()
	assert(season_stage_three.stage == 3)
	assert(season_stage_three.stageName == "冠军战")
	assert(season_stage_three.bonus == 4)
	assert(season_stage_three.reward == 10000)
	assert(season_stage_three.brandReward == 5)
	var season_three_info: Dictionary = season.quarterly_competition_info()
	assert(season_three_info.leader.score == 101)
	assert(season_three_info.leader.seasonBonus == 4)
	season.state.total_quality_audits = int(season.state.quarterly_active.startValue) + 4
	assert(season.quarterly_competition_info().playerScore == 150)
	assert(season.quarterly_competition_info().projectedWin)
	var season_preview: Dictionary = season.season_reward_preview()
	assert(season_preview.available)
	assert(season_preview.projectedWin)
	assert(season_preview.potentialCash == 13000)
	assert(season_preview.potentialBrand == 7)
	assert(season_preview.cashReward == 13000)
	assert(season_preview.brandReward == 7)
	assert(not sim.season_reward_preview().available)
	assert(sim.season_reward_preview().nextFinalQuarter == 4)
	var season_cash: int = season.state.cash
	var season_brand: int = season.state.brand
	var season_summary: Array[String] = []
	season.close_quarterly_competition(season_summary)
	assert(season.state.quarterly_competition_history[0].won)
	assert(season.state.quarterly_competition_history[0].seasonFinal)
	assert(season.state.quarterly_competition_history[0].seasonStage == 3)
	assert(season.state.quarterly_competition_history[0].seasonStageName == "冠军战")
	assert(season.state.quarterly_competition_history[0].seasonReward == 10000)
	assert(season.state.quarterly_competition_history[0].seasonBrandReward == 5)
	assert(season.state.cash == season_cash + 13000)
	assert(season.state.brand == season_brand + 7)
	var season_ledger_found := false
	for entry in season.state.ledger:
		if String(entry.category) == "赛季冠军奖励" and int(entry.amount) == 10000:
			season_ledger_found = true
	assert(season_ledger_found)
	var season_stats: Dictionary = season.season_champion_stats()
	assert(season_stats.finals == 1)
	assert(season_stats.championships == 1)
	assert(season_stats.winRate == 100)
	assert(season_stats.currentStreak == 1)
	assert(season_stats.bestStreak == 1)
	assert(season_stats.totalRewards == 10000)
	var season_trend: Array[Dictionary] = season.season_champion_trend()
	assert(season_trend.size() == 1)
	assert(season_trend[0].label == "Q4")
	assert(season_trend[0].winRate == 100)
	assert(season_trend[0].streak == 1)
	assert(season_trend[0].totalRewards == 10000)
	var season_review: Array[Dictionary] = season.season_final_review()
	assert(season_review.size() == 1)
	assert(season_review[0].title == "夺冠")
	assert(season_review[0].playerScore == 150)
	assert(season_review[0].rivalScore == 101)
	assert(season_review[0].difference == 49)
	assert(season_review[0].reward == 10000 and season_review[0].brandReward == 5)

	var champion_records = Sim.new()
	champion_records.new_game()
	champion_records.state.quarterly_competition_history = [
		{"quarter": 8, "seasonFinal": true, "seasonReward": 10000, "won": true},
		{"quarter": 7, "seasonFinal": false, "seasonReward": 0, "won": true},
		{"quarter": 6, "seasonFinal": true, "seasonReward": 10000, "won": true},
		{"quarter": 5, "seasonFinal": true, "seasonReward": 0, "won": false},
		{"quarter": 4, "seasonFinal": true, "seasonReward": 10000, "won": true},
		{"quarter": 3, "seasonFinal": false, "seasonReward": 0, "won": true}
	]
	var champion_stats: Dictionary = champion_records.season_champion_stats()
	assert(champion_stats.finals == 4)
	assert(champion_stats.championships == 3)
	assert(champion_stats.winRate == 75)
	assert(champion_stats.currentStreak == 2)
	assert(champion_stats.bestStreak == 2)
	assert(champion_stats.totalRewards == 30000)
	var champion_trend: Array[Dictionary] = champion_records.season_champion_trend()
	assert(champion_trend.size() == 4)
	var champion_labels := ["Q4", "Q5", "Q6", "Q8"]
	var champion_rates := [100, 50, 67, 75]
	var champion_streaks := [1, 0, 1, 2]
	var champion_totals := [10000, 10000, 20000, 30000]
	for index in range(4):
		assert(String(champion_trend[index].label) == String(champion_labels[index]))
		assert(int(champion_trend[index].winRate) == int(champion_rates[index]))
		assert(int(champion_trend[index].streak) == int(champion_streaks[index]))
		assert(int(champion_trend[index].totalRewards) == int(champion_totals[index]))
	var champion_review: Array[Dictionary] = champion_records.season_final_review()
	assert(champion_review.size() == 3)
	assert(champion_review[0].quarter == 8 and champion_review[0].title == "夺冠")
	assert(champion_review[1].quarter == 6 and champion_review[1].title == "夺冠")
	assert(champion_review[2].quarter == 5 and champion_review[2].title == "未夺冠")
	champion_records.update_achievements()
	assert(champion_records.state.achievements.has("season_champion_first"))
	assert(champion_records.state.achievements.has("season_champion_streak"))
	assert(champion_records.achievement_list().size() == 21)
	var champion_cash: int = champion_records.state.cash
	assert(champion_records.claim_achievement("season_champion_first").ok)
	assert(champion_records.claim_achievement("season_champion_streak").ok)
	assert(champion_records.state.cash == champion_cash + 23000)

	var first_champion = Sim.new()
	first_champion.new_game()
	first_champion.state.quarterly_competition_history = [{"quarter": 4, "seasonFinal": true, "seasonReward": 10000, "won": true}]
	first_champion.update_achievements()
	assert(first_champion.state.achievements.has("season_champion_first"))
	assert(not first_champion.state.achievements.has("season_champion_streak"))

	var season_loss = Sim.new()
	season_loss.new_game()
	season_loss.state.months = 9
	season_loss.start_quarterly_challenge()
	season_loss.state.months = 11
	var loss_preview: Dictionary = season_loss.season_reward_preview()
	assert(loss_preview.available)
	assert(not loss_preview.projectedWin)
	assert(loss_preview.potentialCash == 13000)
	assert(loss_preview.cashReward == 0 and loss_preview.brandReward == 0)
	var season_loss_cash: int = season_loss.state.cash
	var season_loss_summary: Array[String] = []
	season_loss.close_quarterly_competition(season_loss_summary)
	assert(not season_loss.state.quarterly_competition_history[0].won)
	assert(season_loss.state.quarterly_competition_history[0].seasonReward == 0)
	assert(season_loss.state.cash == season_loss_cash)

	var season_counter = Sim.new()
	season_counter.new_game()
	season_counter.state.months = 9
	season_counter.start_quarterly_challenge()
	season_counter.state.months = 11
	assert(season_counter.counter_quarterly_rival("yuandong", "standard").ok)
	var season_counter_info: Dictionary = season_counter.quarterly_competition_info()
	assert(season_counter_info.leader.score == 97)
	assert(season_counter_info.leader.effectiveActionBonus == 0)
	assert(season_counter_info.leader.seasonBonus == 4)
	var counter_preview: Dictionary = season_counter.season_reward_preview()
	assert(counter_preview.potentialCash == 15000)
	assert(counter_preview.potentialBrand == 8)
	assert(counter_preview.counterReward == 2000)
	assert(counter_preview.cashReward == 0)
	season_counter.state.total_quality_audits = int(season_counter.state.quarterly_active.startValue) + 4
	counter_preview = season_counter.season_reward_preview()
	assert(counter_preview.projectedWin)
	assert(counter_preview.cashReward == 15000)
	assert(counter_preview.brandReward == 8)
	assert(not sim.choose_season_preparation("training").ok)
	assert(not sim.choose_season_reward("brand").ok)
	assert(sim.annual_league_info().completedQuarters == 0)

	var league_rank = Sim.new()
	league_rank.new_game()
	league_rank.state.months = 9
	league_rank.start_quarterly_challenge()
	league_rank.state.quarterly_competition_history = [
		{"quarter": 4, "won": true, "rank": 1, "seasonReward": 10000},
		{"quarter": 3, "won": false, "rank": 2},
		{"quarter": 2, "won": false, "rank": 3},
		{"quarter": 1, "won": true, "rank": 1}
	]
	league_rank.state.quarterly_rival_history = {
		"yuandong": [{"quarter": 4, "won": false}, {"quarter": 3, "won": false}, {"quarter": 2, "won": false}, {"quarter": 1, "won": false}],
		"xinghe": [{"quarter": 4, "won": true}, {"quarter": 3, "won": true}, {"quarter": 2, "won": true}, {"quarter": 1, "won": true}],
		"beichen": [{"quarter": 4, "won": true}, {"quarter": 3, "won": true}, {"quarter": 2, "won": true}, {"quarter": 1, "won": true}]
	}
	var league_info: Dictionary = league_rank.annual_league_info()
	assert(league_info.year == 1984)
	assert(league_info.completedQuarters == 4)
	assert(league_info.playerPoints == 9)
	assert(league_info.playerRank == 2)
	assert(league_info.rows.size() == 4)
	assert(league_info.leader.id == "yuandong" and league_info.leader.points == 12)
	assert(not league_info.projectedChampion)

	var grand_champion = Sim.new()
	grand_champion.new_game()
	grand_champion.state.months = 9
	grand_champion.start_quarterly_challenge()
	grand_champion.state.months = 11
	grand_champion.state.quarterly_competition_history = [
		{"quarter": 3, "won": true, "rank": 1}, {"quarter": 2, "won": true, "rank": 1}, {"quarter": 1, "won": true, "rank": 1}
	]
	for rival in grand_champion.state.rivals:
		grand_champion.state.quarterly_rival_history[String(rival.id)] = [
			{"quarter": 3, "won": true}, {"quarter": 2, "won": true}, {"quarter": 1, "won": true}
		]
	grand_champion.state.total_quality_audits = int(grand_champion.state.quarterly_active.startValue) + 4
	var grand_cash: int = grand_champion.state.cash
	var grand_brand: int = grand_champion.state.brand
	var grand_summary: Array[String] = []
	grand_champion.close_quarterly_competition(grand_summary)
	var grand_league: Dictionary = grand_champion.annual_league_info()
	assert(grand_league.completedQuarters == 4)
	assert(grand_league.playerPoints == 14)
	assert(grand_league.playerRank == 1)
	assert(grand_league.projectedChampion)
	assert(grand_champion.state.quarterly_competition_history[0].annualLeagueRank == 1)
	assert(grand_champion.state.quarterly_competition_history[0].annualLeaguePoints == 14)
	assert(grand_champion.state.quarterly_competition_history[0].grandChampion)
	assert(grand_champion.state.quarterly_competition_history[0].grandReward == 20000)
	assert(grand_champion.state.quarterly_competition_history[0].grandBrandReward == 10)
	assert(grand_champion.state.cash == grand_cash + 33000)
	assert(grand_champion.state.brand == grand_brand + 17)
	var grand_ledger_found := false
	for entry in grand_champion.state.ledger:
		if String(entry.category) == "年度联赛冠军" and int(entry.amount) == 20000:
			grand_ledger_found = true
	assert(grand_ledger_found)
	assert(not season.state.quarterly_competition_history[0].grandChampion)

	var preparation = Sim.new()
	preparation.new_game()
	preparation.state.months = 9
	preparation.start_quarterly_challenge()
	preparation.state.months = 11
	var preparation_options: Array[Dictionary] = preparation.season_preparation_options()
	assert(preparation_options.size() == 2)
	assert(preparation_options[0].id == "training" and preparation_options[0].cost == 6000)
	assert(preparation_options[1].id == "marketing" and preparation_options[1].cost == 4000)
	var preparation_cash: int = preparation.state.cash
	assert(preparation.choose_season_preparation("training").ok)
	assert(preparation.state.cash == preparation_cash - 6000)
	var training_info: Dictionary = preparation.season_final_info()
	assert(training_info.preparationId == "training")
	assert(training_info.bonus == 2)
	assert(preparation.quarterly_competition_info().leader.score == 99)
	assert(not preparation.choose_season_preparation("marketing").ok)
	assert(preparation.state.cash == preparation_cash - 6000)
	preparation.state.months = 21
	preparation.start_quarterly_challenge()
	assert(preparation.season_final_info().preparationId.is_empty())
	assert(preparation.choose_season_preparation("marketing").ok)

	var poor_preparation = Sim.new()
	poor_preparation.new_game()
	poor_preparation.state.months = 9
	poor_preparation.start_quarterly_challenge()
	poor_preparation.state.cash = 0
	assert(not poor_preparation.choose_season_preparation("training").ok)
	assert(poor_preparation.state.season_preparation.is_empty())
	assert(not poor_preparation.season_preparation_recommendation().available)

	var early_preparation = Sim.new()
	early_preparation.new_game()
	early_preparation.state.months = 9
	early_preparation.start_quarterly_challenge()
	var early_recommendation: Dictionary = early_preparation.season_preparation_recommendation()
	assert(early_recommendation.available)
	assert(early_recommendation.id == "marketing")
	assert(early_recommendation.reason.contains("无阶段压力"))

	var winning_preparation = Sim.new()
	winning_preparation.new_game()
	winning_preparation.state.months = 9
	winning_preparation.start_quarterly_challenge()
	winning_preparation.state.months = 11
	winning_preparation.state.total_quality_audits = int(winning_preparation.state.quarterly_active.startValue) + 4
	var winning_preparation_recommendation: Dictionary = winning_preparation.season_preparation_recommendation()
	assert(winning_preparation_recommendation.available)
	assert(winning_preparation_recommendation.id == "marketing")
	assert(winning_preparation_recommendation.reason.contains("已可获胜"))

	var default_comparison: Dictionary = season.season_reward_comparison()
	assert(default_comparison.available)
	assert(default_comparison.rows[0].totalCash == 13000 and default_comparison.rows[0].totalBrand == 7)
	assert(default_comparison.rows[1].totalCash == 8000 and default_comparison.rows[1].totalBrand == 12)
	assert(default_comparison.cashDifference == 5000 and default_comparison.brandDifference == 5)
	var counter_comparison: Dictionary = season_counter.season_reward_comparison()
	assert(counter_comparison.rows[0].totalCash == 15000 and counter_comparison.rows[0].totalBrand == 8)
	assert(counter_comparison.rows[1].totalCash == 10000 and counter_comparison.rows[1].totalBrand == 13)
	assert(not sim.season_reward_comparison().available)

	var brand_champion = Sim.new()
	brand_champion.new_game()
	brand_champion.state.months = 9
	brand_champion.start_quarterly_challenge()
	brand_champion.state.months = 11
	var brand_champion_cash: int = brand_champion.state.cash
	var brand_champion_brand: int = brand_champion.state.brand
	assert(brand_champion.choose_season_preparation("marketing").ok)
	assert(brand_champion.choose_season_reward("brand").ok)
	var brand_season: Dictionary = brand_champion.season_final_info()
	assert(brand_season.reward == 5000)
	assert(brand_season.brandReward == 13)
	assert(brand_season.rewardChoiceId == "brand")
	assert(brand_season.preparationId == "marketing")
	brand_champion.state.total_quality_audits = int(brand_champion.state.quarterly_active.startValue) + 4
	var brand_preview: Dictionary = brand_champion.season_reward_preview()
	assert(brand_preview.potentialCash == 8000)
	assert(brand_preview.potentialBrand == 15)
	assert(brand_preview.cashReward == 8000)
	var brand_comparison: Dictionary = brand_champion.season_reward_comparison()
	assert(brand_comparison.currentChoiceId == "brand")
	assert(brand_comparison.rows[0].totalCash == 13000 and brand_comparison.rows[0].totalBrand == 10)
	assert(brand_comparison.rows[1].totalCash == 8000 and brand_comparison.rows[1].totalBrand == 15)
	var brand_summary: Array[String] = []
	brand_champion.close_quarterly_competition(brand_summary)
	assert(brand_champion.state.quarterly_competition_history[0].seasonReward == 5000)
	assert(brand_champion.state.quarterly_competition_history[0].seasonBrandReward == 13)
	assert(brand_champion.state.quarterly_competition_history[0].seasonPreparationId == "marketing")
	assert(brand_champion.state.quarterly_competition_history[0].seasonRewardChoice == "brand")
	assert(brand_champion.state.cash == brand_champion_cash + 4000)
	assert(brand_champion.state.brand == brand_champion_brand + 15)
	assert(brand_champion.state.quarterly_competition_history[0].seasonPreparationCost == 4000)
	var brand_investment: Dictionary = brand_champion.season_preparation_analytics()
	assert(brand_investment.attempts == 1)
	assert(brand_investment.totalCost == 4000)
	assert(brand_investment.totalRewards == 5000)
	assert(brand_investment.netReward == 1000)
	assert(brand_investment.successRate == 100)
	assert(brand_investment.roi == 25)
	assert(brand_investment.byType.marketing.uses == 1)
	assert(brand_investment.byType.marketing.brandRewards == 13)
	var brand_route_review: Array[Dictionary] = brand_champion.season_route_review()
	assert(brand_route_review[0].choiceName == "品牌跃升")
	assert(brand_route_review[0].preparationName == "品牌备战")
	assert(brand_route_review[0].cost == 4000)
	assert(brand_route_review[0].netReward == 1000)
	assert(brand_route_review[0].brandReward == 13)

	var investment_history = Sim.new()
	investment_history.new_game()
	investment_history.state.quarterly_competition_history = [
		{"quarter": 8, "seasonFinal": true, "seasonPreparationId": "training", "seasonPreparationName": "技术备战", "seasonPreparationCost": 6000, "seasonReward": 10000, "seasonBrandReward": 5, "seasonRewardChoiceName": "现金扩张", "won": true},
		{"quarter": 7, "seasonFinal": false, "seasonReward": 0, "won": true},
		{"quarter": 6, "seasonFinal": true, "seasonPreparationId": "marketing", "seasonPreparationName": "品牌备战", "seasonPreparationCost": 4000, "seasonReward": 0, "seasonBrandReward": 0, "seasonRewardChoice": "brand", "seasonRewardChoiceName": "品牌跃升", "won": false},
		{"quarter": 5, "seasonFinal": true, "seasonPreparationId": "training", "seasonPreparationName": "技术备战", "seasonReward": 10000, "seasonBrandReward": 5, "won": true},
		{"quarter": 4, "seasonFinal": true, "seasonReward": 10000, "seasonBrandReward": 5, "won": true}
	]
	var investment_stats: Dictionary = investment_history.season_preparation_analytics()
	assert(investment_stats.attempts == 3)
	assert(investment_stats.successes == 2)
	assert(investment_stats.totalCost == 16000)
	assert(investment_stats.totalRewards == 20000)
	assert(investment_stats.netReward == 4000)
	assert(investment_stats.successRate == 67)
	assert(investment_stats.roi == 25)
	assert(investment_stats.byType.training.uses == 2)
	assert(investment_stats.byType.training.wins == 2)
	assert(investment_stats.byType.training.netReward == 8000)
	assert(investment_stats.byType.training.roi == 67)
	assert(investment_stats.byType.marketing.uses == 1)
	assert(investment_stats.byType.marketing.wins == 0)
	assert(investment_stats.byType.marketing.netReward == -4000)
	assert(investment_stats.byType.marketing.roi == -100)
	var investment_review: Array[Dictionary] = investment_history.season_route_review()
	assert(investment_review.size() == 3)
	assert(investment_review[0].quarter == 8 and investment_review[0].preparationId == "training")
	assert(investment_review[1].quarter == 6 and investment_review[1].choiceId == "brand")
	assert(investment_review[1].netReward == -4000)
	assert(investment_review[2].quarter == 5 and investment_review[2].cost == 6000)
	assert(not brand_champion.choose_season_reward("cash").ok)
	assert(not sim.sign_season_sponsor("techfund").ok)

	var sponsor = Sim.new()
	sponsor.new_game()
	sponsor.state.months = 9
	sponsor.start_quarterly_challenge()
	sponsor.state.months = 11
	var sponsor_offers: Array[Dictionary] = sponsor.season_sponsor_offers()
	assert(sponsor_offers.size() == 2)
	assert(sponsor_offers[0].id == "techfund" and sponsor_offers[0].upfront == 8000)
	assert(sponsor_offers[1].id == "media" and sponsor_offers[1].contractBrand == 4)
	var sponsor_recommendation: Dictionary = sponsor.season_sponsor_recommendation()
	assert(sponsor_recommendation.available)
	assert(sponsor_recommendation.id == "techfund")
	assert(sponsor_recommendation.reason.contains("降低备战成本"))
	var sponsor_cash: int = sponsor.state.cash
	var sponsor_brand: int = sponsor.state.brand
	assert(sponsor.sign_season_sponsor("techfund").ok)
	assert(not sponsor.season_sponsor_recommendation().available)
	assert(sponsor.state.cash == sponsor_cash + 8000)
	assert(not sponsor.sign_season_sponsor("media").ok)
	assert(sponsor.state.cash == sponsor_cash + 8000)
	var discounted_options: Array[Dictionary] = sponsor.season_preparation_options()
	assert(discounted_options[0].cost == 3000 and discounted_options[0].baseCost == 6000)
	assert(discounted_options[1].cost == 2000 and discounted_options[1].baseCost == 4000)
	assert(sponsor.choose_season_preparation("training").ok)
	var sponsor_season: Dictionary = sponsor.season_final_info()
	assert(sponsor_season.sponsorId == "techfund")
	assert(sponsor_season.sponsorCash == 4000)
	assert(sponsor_season.sponsorPrepDiscount == 50)
	assert(sponsor_season.preparationCost == 3000)
	sponsor.state.total_quality_audits = int(sponsor.state.quarterly_active.startValue) + 4
	var sponsor_preview: Dictionary = sponsor.season_reward_preview()
	assert(sponsor_preview.potentialCash == 17000)
	assert(sponsor_preview.potentialBrand == 7)
	assert(sponsor_preview.sponsorCash == 4000)
	var sponsor_summary: Array[String] = []
	sponsor.close_quarterly_competition(sponsor_summary)
	assert(sponsor.state.quarterly_competition_history[0].sponsorReward == 4000)
	assert(sponsor.state.quarterly_competition_history[0].sponsorId == "techfund")
	assert(sponsor.state.quarterly_competition_history[0].seasonPreparationCost == 3000)
	assert(sponsor.state.cash == sponsor_cash + 22000)
	assert(sponsor.state.brand == sponsor_brand + 7)
	var sponsor_ledger_found := false
	for entry in sponsor.state.ledger:
		if String(entry.category) == "赛季赞助合约" and int(entry.amount) == 4000:
			sponsor_ledger_found = true
	assert(sponsor_ledger_found)
	assert(sponsor.state.quarterly_competition_history[0].sponsorUpfront == 8000)
	var tech_sponsor_stats: Dictionary = sponsor.season_sponsor_analytics()
	assert(tech_sponsor_stats.contracts == 1)
	assert(tech_sponsor_stats.fulfilled == 1)
	assert(tech_sponsor_stats.fulfillmentRate == 100)
	assert(tech_sponsor_stats.upfront == 8000)
	assert(tech_sponsor_stats.tail == 4000)
	assert(tech_sponsor_stats.savings == 3000)
	assert(tech_sponsor_stats.totalIncome == 12000)
	assert(tech_sponsor_stats.netValue == 15000)
	var tech_sponsor_review: Array[Dictionary] = sponsor.season_sponsor_review()
	assert(tech_sponsor_review.size() == 1)
	assert(tech_sponsor_review[0].fulfilled)
	assert(tech_sponsor_review[0].totalValue == 15000)
	sponsor.state.months = 21
	sponsor.start_quarterly_challenge()
	assert(sponsor.season_final_info().sponsorId.is_empty())
	var renewal_info: Dictionary = sponsor.season_sponsor_renewal_info("techfund")
	assert(renewal_info.available)
	assert(renewal_info.upfrontBonus == 2000 and renewal_info.tailBonus == 1000)
	var renewal_cash: int = sponsor.state.cash
	assert(sponsor.negotiate_season_sponsor("techfund").ok)
	assert(sponsor.state.cash == renewal_cash)
	assert(not sponsor.negotiate_season_sponsor("techfund").ok)
	assert(sponsor.sign_season_sponsor("techfund").ok)
	assert(sponsor.state.cash == renewal_cash + 10000)
	assert(sponsor.state.season_sponsor.upfront == 10000)
	assert(sponsor.state.season_sponsor.contractCash == 5000)
	assert(sponsor.state.season_sponsor.renewed)

	var winning_sponsor_recommendation = Sim.new()
	winning_sponsor_recommendation.new_game()
	winning_sponsor_recommendation.state.months = 9
	winning_sponsor_recommendation.start_quarterly_challenge()
	winning_sponsor_recommendation.state.months = 11
	winning_sponsor_recommendation.state.total_quality_audits = int(winning_sponsor_recommendation.state.quarterly_active.startValue) + 4
	assert(winning_sponsor_recommendation.season_sponsor_recommendation().id == "media")
	winning_sponsor_recommendation.state.brand = 70
	assert(winning_sponsor_recommendation.season_sponsor_recommendation().id == "techfund")

	var media_sponsor = Sim.new()
	media_sponsor.new_game()
	media_sponsor.state.months = 9
	media_sponsor.start_quarterly_challenge()
	media_sponsor.state.months = 11
	var media_cash: int = media_sponsor.state.cash
	var media_brand: int = media_sponsor.state.brand
	assert(media_sponsor.sign_season_sponsor("media").ok)
	assert(media_sponsor.season_preparation_options()[0].cost == 6000)
	assert(media_sponsor.choose_season_reward("brand").ok)
	var media_season: Dictionary = media_sponsor.season_final_info()
	assert(media_season.reward == 5000)
	assert(media_season.brandReward == 14)
	assert(media_season.sponsorCash == 2000)
	media_sponsor.state.total_quality_audits = int(media_sponsor.state.quarterly_active.startValue) + 4
	var media_preview: Dictionary = media_sponsor.season_reward_preview()
	assert(media_preview.potentialCash == 10000)
	assert(media_preview.potentialBrand == 16)
	var media_summary: Array[String] = []
	media_sponsor.close_quarterly_competition(media_summary)
	assert(media_sponsor.state.quarterly_competition_history[0].sponsorReward == 2000)
	assert(media_sponsor.state.cash == media_cash + 15000)
	assert(media_sponsor.state.brand == media_brand + 16)

	var sponsor_loss = Sim.new()
	sponsor_loss.new_game()
	sponsor_loss.state.months = 9
	sponsor_loss.start_quarterly_challenge()
	sponsor_loss.state.months = 11
	var sponsor_loss_cash: int = sponsor_loss.state.cash
	assert(sponsor_loss.sign_season_sponsor("techfund").ok)
	var sponsor_loss_summary: Array[String] = []
	sponsor_loss.close_quarterly_competition(sponsor_loss_summary)
	assert(sponsor_loss.state.quarterly_competition_history[0].sponsorReward == 0)
	assert(sponsor_loss.state.cash == sponsor_loss_cash + 8000)
	var media_sponsor_stats: Dictionary = media_sponsor.season_sponsor_analytics()
	assert(media_sponsor_stats.contracts == 1 and media_sponsor_stats.fulfilled == 1)
	assert(media_sponsor_stats.upfront == 5000 and media_sponsor_stats.tail == 2000)
	assert(media_sponsor_stats.savings == 0)
	assert(media_sponsor_stats.brandBonus == 4)
	assert(media_sponsor_stats.netValue == 7000)
	media_sponsor.state.months = 21
	media_sponsor.start_quarterly_challenge()
	assert(media_sponsor.season_sponsor_renewal_info("media").available)
	assert(media_sponsor.negotiate_season_sponsor("media").ok)
	assert(media_sponsor.sign_season_sponsor("media").ok)
	assert(media_sponsor.state.season_sponsor.upfront == 7000)
	assert(media_sponsor.state.season_sponsor.contractCash == 3000)
	assert(media_sponsor.state.season_sponsor.renewed)
	sponsor_loss.state.months = 21
	sponsor_loss.start_quarterly_challenge()
	assert(not sponsor_loss.season_sponsor_renewal_info("techfund").available)
	assert(sponsor_loss.season_sponsor_renewal_info("techfund").reason.contains("未履约"))
	assert(not sponsor_loss.negotiate_season_sponsor("techfund").ok)
	var no_renewal = Sim.new()
	no_renewal.new_game()
	no_renewal.state.months = 9
	no_renewal.start_quarterly_challenge()
	assert(not no_renewal.season_sponsor_renewal_info("techfund").available)
	assert(not sim.negotiate_season_sponsor("techfund").ok)

	var long_term_sponsor = Sim.new()
	long_term_sponsor.new_game()
	long_term_sponsor.state.quarterly_competition_history = [
		{"quarter": 8, "seasonFinal": true, "sponsorId": "techfund", "sponsorName": "技术基金", "sponsorUpfront": 10000, "sponsorReward": 5000, "sponsorRenewed": true, "won": true},
		{"quarter": 4, "seasonFinal": true, "sponsorId": "techfund", "sponsorName": "技术基金", "sponsorUpfront": 8000, "sponsorReward": 4000, "won": true}
	]
	long_term_sponsor.state.season_sponsor = {"quarter": 8, "id": "techfund", "name": "技术基金"}
	long_term_sponsor.state.months = 33
	long_term_sponsor.start_quarterly_challenge()
	var loyalty: Dictionary = long_term_sponsor.season_sponsor_loyalty("techfund")
	assert(loyalty.contracts == 2)
	assert(loyalty.fulfilled == 2)
	assert(loyalty.renewals == 1)
	assert(loyalty.points == 4)
	assert(loyalty.tier == 2 and loyalty.tierName == "长期伙伴")
	var sponsor_trend: Array[Dictionary] = long_term_sponsor.season_sponsor_trend()
	assert(sponsor_trend.size() == 2)
	assert(sponsor_trend[0].label == "Q4" and sponsor_trend[0].totalValue == 12000)
	assert(sponsor_trend[0].cumulativeValue == 12000)
	assert(sponsor_trend[1].label == "Q8" and sponsor_trend[1].totalValue == 15000)
	assert(sponsor_trend[1].cumulativeValue == 27000)
	assert(sponsor_trend[1].cumulativeRenewals == 1)
	var long_term_cash: int = long_term_sponsor.state.cash
	var long_term_brand: int = long_term_sponsor.state.brand
	assert(long_term_sponsor.negotiate_season_sponsor("techfund").ok)
	assert(long_term_sponsor.sign_season_sponsor("techfund").ok)
	assert(long_term_sponsor.state.season_sponsor.upfront == 13000)
	assert(long_term_sponsor.state.season_sponsor.contractCash == 5000)
	assert(long_term_sponsor.state.season_sponsor.longTerm)
	assert(long_term_sponsor.state.cash == long_term_cash + 13000)
	assert(long_term_sponsor.state.brand == long_term_brand + 2)

	var combined_sponsors = Sim.new()
	combined_sponsors.new_game()
	combined_sponsors.state.quarterly_competition_history = sponsor.state.quarterly_competition_history.duplicate(true)
	combined_sponsors.state.quarterly_competition_history.append_array(media_sponsor.state.quarterly_competition_history.duplicate(true))
	combined_sponsors.state.quarterly_competition_history.append_array(sponsor_loss.state.quarterly_competition_history.duplicate(true))
	var combined_stats: Dictionary = combined_sponsors.season_sponsor_analytics()
	assert(combined_stats.contracts == 3)
	assert(combined_stats.fulfilled == 2)
	assert(combined_stats.fulfillmentRate == 67)
	assert(combined_stats.upfront == 21000)
	assert(combined_stats.tail == 6000)
	assert(combined_stats.savings == 3000)
	assert(combined_stats.totalIncome == 27000)
	assert(combined_stats.netValue == 30000)
	assert(combined_stats.brandBonus == 4)
	assert(combined_stats.byType.techfund.uses == 2)
	assert(combined_stats.byType.techfund.fulfilled == 1)
	assert(combined_stats.byType.media.uses == 1)
	var combined_review: Array[Dictionary] = combined_sponsors.season_sponsor_review()
	assert(combined_review.size() == 3)
	assert(combined_review[0].totalValue == 15000)
	assert(combined_review[1].totalValue == 7000)
	assert(not combined_review[2].fulfilled)
	assert(combined_review[2].totalValue == 8000)
	assert(not sim.quarterly_review().available)
	var initial_recommendation: Dictionary = sim.quarterly_recommendation()
	assert(initial_recommendation.available)
	assert(initial_recommendation.id == "research")
	assert(initial_recommendation.driver == "morale")
	assert(initial_recommendation.matched)
	assert(initial_recommendation.reason.contains("先组织培训"))
	assert(sim.state.quarterly_options == ["delivery", "research", "cash"])
	var options: Array[Dictionary] = sim.quarterly_challenge_options()
	assert(options.size() == 3)
	assert(options[0].id == "delivery" and options[1].id == "research" and options[2].id == "cash")
	assert(options[1].target == 1 and options[1].reward == 15000)
	assert(not sim.choose_quarterly_challenge("quality").ok)
	assert(sim.choose_quarterly_challenge("research").ok)
	assert(sim.state.quarterly_active.id == "research")
	assert(sim.state.quarterly_options.size() == 3)
	assert(sim.choose_quarterly_challenge("cash").ok)
	assert(sim.state.quarterly_active.id == "cash")
	assert(sim.state.quarterly_active.startValue == sim.state.cash)
	assert(sim.choose_quarterly_challenge("delivery").ok)
	assert(sim.state.quarterly_active.id == "delivery")
	assert(sim.state.quarterly_active.startValue == sim.state.orders_completed)
	assert(sim.sign_agency().ok)
	assert(sim.restock_agency().ok)
	sim.create_order("季度订单一", "agency", "agency", 1, 680, "季度客户一")
	sim.create_order("季度订单二", "agency", "agency", 1, 680, "季度客户二")
	assert(sim.deliver_order("SO1").ok)
	assert(sim.deliver_order("SO2").ok)
	assert(sim.quarterly_challenge_info().current == 2)
	assert(sim.quarterly_challenge_info().complete)
	var winning_competition: Dictionary = sim.quarterly_competition_info()
	assert(winning_competition.playerScore == 100)
	assert(winning_competition.rank == 1)
	assert(winning_competition.projectedWin)
	assert(sim.quarterly_challenge_info().selectionLocked)
	var before_locked_switch := JSON.stringify(sim.state.quarterly_active)
	assert(not sim.choose_quarterly_challenge("research").ok)
	assert(JSON.stringify(sim.state.quarterly_active) == before_locked_switch)
	advance_times(sim, 3)
	assert(sim.state.quarterly_history.size() == 1)
	assert(sim.state.quarterly_history[0].id == "delivery")
	assert(sim.state.quarterly_history[0].complete)
	assert(sim.state.quarterly_history[0].reward == 10000)
	assert(sim.state.quarterly_competition_history.size() == 1)
	assert(sim.state.quarterly_competition_history[0].won)
	assert(sim.state.quarterly_competition_history[0].playerScore == 100)
	assert(sim.state.quarterly_competition_history[0].rivalScore == 91)
	assert(sim.state.quarterly_competition_history[0].reward == 3000)
	assert(sim.state.quarterly_competition_history[0].rivalId == "yuandong")
	assert(sim.quarterly_competition_stats().wins == 1)
	assert(sim.quarterly_competition_stats().winRate == 100)
	assert(sim.state.quarterly_rival_history.size() == 3)
	for rival in sim.state.rivals:
		var id := String(rival.id)
		assert(sim.state.quarterly_rival_history[id].size() == 1)
		assert(sim.state.quarterly_rival_history[id][0].won)
		assert(sim.state.quarterly_rival_history[id][0].nextAdjustment == 0)
		assert(sim.quarterly_rival_stats(id).winRate == 100)
		assert(sim.quarterly_rival_strength_trend(id).size() == 1)
		assert(sim.quarterly_rival_strength_trend(id)[0].label == "Q1")
	assert(sim.quarterly_rival_strength_trend("yuandong")[0].playerScore == 100)
	assert(sim.quarterly_rival_strength_trend("yuandong")[0].rivalScore == 91)
	assert(sim.quarterly_rival_wins("yuandong") == 1)
	assert(sim.quarterly_rival_wins("xinghe") == 0)
	assert(sim.state.achievements.has("rival_yuandong"))
	assert(not sim.state.achievements.has("rival_xinghe"))
	assert(not sim.state.achievements.has("rival_beichen"))
	var first_competition_trend: Array[Dictionary] = sim.quarterly_competition_trend()
	assert(first_competition_trend.size() == 1)
	assert(first_competition_trend[0].label == "Q1")
	assert(first_competition_trend[0].difference == 9)
	assert(first_competition_trend[0].won == 100)
	assert(first_competition_trend[0].playerScore == 100)
	assert(first_competition_trend[0].rivalScore == 91)
	var competition_reward_found := false
	for entry in sim.state.ledger:
		if String(entry.category) == "季度比拼奖励" and int(entry.amount) == 3000:
			competition_reward_found = true
			break
	assert(competition_reward_found)
	var successful_review: Dictionary = sim.quarterly_review()
	assert(successful_review.available)
	assert(successful_review.title == "已达成")
	assert(successful_review.detail.contains("2/2 笔"))
	assert(successful_review.detail.contains("¥10,000"))
	assert(sim.state.quarterly_active.id == "research")
	assert(sim.state.quarterly_active.quarter == 2)
	assert(sim.state.quarterly_options == ["research", "cash", "quality"])
	assert(not sim.state.quarterly_active.selectionLocked)
	var delivery_reward_found := false
	for entry in sim.state.ledger:
		if String(entry.category) == "季度挑战奖励" and int(entry.amount) == 10000:
			delivery_reward_found = true
			break
	assert(delivery_reward_found)

	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	assert(sim.release_product("季度研发系统").ok)
	assert(sim.quarterly_challenge_info().current == 1)
	assert(sim.quarterly_challenge_info().complete)
	advance_times(sim, 3)
	assert(sim.state.quarterly_history[0].id == "research")
	assert(sim.state.quarterly_history[0].complete)
	assert(sim.state.quarterly_history[0].baseReward == 15000)
	assert(sim.state.quarterly_history[0].streakBonus == 2000)
	assert(sim.state.quarterly_history[0].reward == 17000)
	assert(sim.state.quarterly_history[0].streak == 2)
	assert(sim.state.quarterly_active.id == "cash")

	var cash_start := int(sim.state.quarterly_active.startValue)
	sim.state.cash = cash_start + 50000
	advance_times(sim, 3)
	assert(sim.state.quarterly_history[0].id == "cash")
	assert(sim.state.quarterly_history[0].complete)
	assert(sim.state.quarterly_history[0].current >= 20000)
	assert(sim.state.quarterly_history[0].streakBonus == 4000)
	assert(sim.state.quarterly_history[0].reward == 12000)
	assert(sim.state.quarterly_active.id == "quality")

	for product_name in ["季度品质系统一", "季度品质系统二"]:
		assert(sim.start_research("software").ok)
		sim.state.research.progress = 100
		assert(sim.release_product(product_name).ok)
	for product in sim.state.products:
		product.quality = 60
	var audits_before := int(sim.state.total_quality_audits)
	assert(sim.audit_product("P1").ok)
	assert(sim.audit_product("P2").ok)
	assert(sim.state.total_quality_audits == audits_before + 2)
	assert(sim.quarterly_challenge_info().current == 2)
	assert(sim.quarterly_challenge_info().complete)
	advance_times(sim, 3)
	assert(sim.state.quarterly_history.size() == 4)
	assert(sim.state.quarterly_history[0].id == "quality")
	assert(sim.state.quarterly_history[0].complete)
	assert(sim.state.quarterly_history[0].streakBonus == 6000)
	assert(sim.state.quarterly_history[0].reward == 15000)
	assert(sim.state.quarterly_active.id == "delivery")
	assert(sim.state.quarterly_active.quarter == 5)
	for rival in sim.state.rivals:
		var id := String(rival.id)
		assert(sim.state.quarterly_rival_history[id].size() == 4)
		var strength_trend: Array[Dictionary] = sim.quarterly_rival_strength_trend(id)
		assert(strength_trend.size() == 4)
		assert(strength_trend[0].label == "Q1" and strength_trend[3].label == "Q4")
		assert(int(strength_trend[3].adjustment) == int(sim.quarterly_rival_scaling(id).adjustment))
	var expected_rewards := [15000, 12000, 17000, 10000]
	for index in range(4):
		assert(int(sim.state.quarterly_history[index].reward) == int(expected_rewards[index]))
	var four_quarter_stats: Dictionary = sim.quarterly_statistics()
	assert(four_quarter_stats.total == 4)
	assert(four_quarter_stats.completed == 4)
	assert(four_quarter_stats.completionRate == 100)
	assert(four_quarter_stats.currentStreak == 4)
	assert(four_quarter_stats.bestStreak == 4)
	assert(four_quarter_stats.totalBonus == 12000)
	assert(four_quarter_stats.nextBonus == 8000)
	var trend_rows: Array[Dictionary] = sim.quarterly_trend()
	assert(trend_rows.size() == 4)
	var chronological_rewards := [10000, 17000, 12000, 15000]
	for index in range(4):
		assert(trend_rows[index].label == "Q%d" % (index + 1))
		assert(trend_rows[index].completion == 100)
		assert(int(trend_rows[index].reward) == int(chronological_rewards[index]))
		assert(int(trend_rows[index].streak) == index + 1)
	var summary: Array[String] = []
	for index in range(15):
		sim.close_quarterly_challenge(summary)
	assert(sim.state.quarterly_history.size() == 12)
	assert(sim.state.quarterly_competition_history.size() == 12)
	for rival in sim.state.rivals:
		assert(sim.state.quarterly_rival_history[String(rival.id)].size() == 12)
	assert(sim.state.quarterly_streak == 0)
	assert(sim.state.quarterly_best_streak == 4)

	var failed = Sim.new()
	failed.new_game()
	var failed_cash: int = failed.state.cash
	advance_times(failed, 3)
	assert(failed.state.quarterly_history.size() == 1)
	assert(not failed.state.quarterly_history[0].complete)
	assert(failed.state.quarterly_history[0].reward == 0)
	assert(failed.state.quarterly_history[0].streakBonus == 0)
	assert(failed.state.quarterly_streak == 0)
	assert(failed.state.quarterly_best_streak == 0)
	var failed_review: Dictionary = failed.quarterly_review()
	assert(failed_review.title == "未达成")
	assert(failed_review.detail.contains("还差 2 笔"))
	assert(failed.state.quarterly_active.id == "research")
	for entry in failed.state.ledger:
		assert(String(entry.category) != "季度挑战奖励")
	assert(failed.state.cash != failed_cash)
	assert(failed.state.quarterly_competition_history.size() == 1)
	assert(not failed.state.quarterly_competition_history[0].won)

	var strong_rivals = Sim.new()
	strong_rivals.new_game()
	strong_rivals.state.orders_completed = 2
	for rival in strong_rivals.state.rivals:
		rival.tech = 200
	var strong_info: Dictionary = strong_rivals.quarterly_competition_info()
	assert(strong_info.playerScore == 100)
	assert(strong_info.leader.score == 105)
	assert(strong_info.rank == 2)
	assert(not strong_info.projectedWin)
	var strong_summary: Array[String] = []
	strong_rivals.close_quarterly_challenge(strong_summary)
	assert(not strong_rivals.state.quarterly_competition_history[0].won)
	assert(strong_rivals.state.quarterly_competition_history[0].reward == 0)
	assert(strong_rivals.quarterly_competition_trend()[0].difference == -5)
	assert(strong_rivals.quarterly_competition_trend()[0].won == 0)

	var overachiever = Sim.new()
	overachiever.new_game()
	overachiever.state.orders_completed = 3
	for rival in overachiever.state.rivals:
		rival.tech = 200
	var over_info: Dictionary = overachiever.quarterly_competition_info()
	assert(over_info.playerScore == 150)
	assert(over_info.rank == 1)
	assert(over_info.projectedWin)
	var over_summary: Array[String] = []
	overachiever.close_quarterly_challenge(over_summary)
	assert(overachiever.state.quarterly_competition_history[0].won)
	assert(overachiever.state.quarterly_competition_history[0].reward == 3000)
	assert(overachiever.quarterly_competition_stats().winRate == 100)
	assert(overachiever.quarterly_competition_trend()[0].difference == 45)

	var rival_achievements = Sim.new()
	rival_achievements.new_game()
	rival_achievements.state.quarterly_competition_history = [
		{"rivalId": "xinghe", "won": true}, {"rivalId": "beichen", "won": true},
		{"rivalId": "yuandong", "won": false}
	]
	assert(rival_achievements.quarterly_rival_wins("xinghe") == 1)
	assert(rival_achievements.quarterly_rival_wins("beichen") == 1)
	assert(rival_achievements.quarterly_rival_wins("yuandong") == 0)
	rival_achievements.update_achievements()
	assert(rival_achievements.state.achievements.has("rival_xinghe"))
	assert(rival_achievements.state.achievements.has("rival_beichen"))
	assert(not rival_achievements.state.achievements.has("rival_yuandong"))
	assert(rival_achievements.achievement_list().size() == 21)
	var rival_cash: int = rival_achievements.state.cash
	assert(rival_achievements.claim_achievement("rival_xinghe").ok)
	assert(rival_achievements.state.cash == rival_cash + 8000)

	var counter_mastery = Sim.new()
	counter_mastery.new_game()
	assert(counter_mastery.quarterly_counter_stats().attempts == 0)
	assert(counter_mastery.quarterly_counter_review().is_empty())
	counter_mastery.state.quarterly_competition_history = [
		{"quarter": 4, "counterUsed": true, "counterTargetWasLeader": true, "counterReward": 2000, "counterCost": 5000, "counterRivalId": "yuandong", "counterRivalName": "远东电脑", "counterName": "技术路线反制", "won": true},
		{"quarter": 3, "counterUsed": true, "counterTargetWasLeader": true, "counterReward": 2000, "counterCost": 4000, "counterRivalId": "xinghe", "counterRivalName": "星河电子", "counterName": "渠道联合拦截", "won": true},
		{"quarter": 2, "counterUsed": true, "counterTargetWasLeader": false, "counterReward": 0, "counterCost": 4000, "counterRivalId": "beichen", "counterRivalName": "北辰软件", "counterName": "品质标杆反制", "won": true},
		{"quarter": 1, "counterUsed": true, "counterTargetWasLeader": true, "counterReward": 2000, "counterCost": 5000, "counterRivalId": "yuandong", "counterRivalName": "远东电脑", "counterName": "技术路线反制", "won": true}
	]
	var mastery_stats: Dictionary = counter_mastery.quarterly_counter_stats()
	assert(mastery_stats.attempts == 4)
	assert(mastery_stats.eligibleAttempts == 3)
	assert(mastery_stats.successes == 3)
	assert(mastery_stats.successRate == 75)
	assert(mastery_stats.totalRewards == 6000)
	assert(mastery_stats.totalCost == 18000)
	assert(mastery_stats.netReward == -12000)
	var mastery_review: Array[Dictionary] = counter_mastery.quarterly_counter_review()
	assert(mastery_review.size() == 3)
	assert(mastery_review[0].quarter == 4 and mastery_review[0].title == "克制成功")
	assert(mastery_review[2].quarter == 2 and mastery_review[2].title == "目标非当季最强")
	var mastery_trend: Array[Dictionary] = counter_mastery.quarterly_counter_trend()
	assert(mastery_trend.size() == 4)
	var expected_rates := [100, 50, 67, 75]
	var expected_attempts := [1, 2, 3, 4]
	var expected_successes := [1, 1, 2, 3]
	for index in range(4):
		assert(mastery_trend[index].label == "Q%d" % (index + 1))
		assert(int(mastery_trend[index].successRate) == int(expected_rates[index]))
		assert(int(mastery_trend[index].attempts) == int(expected_attempts[index]))
		assert(int(mastery_trend[index].successes) == int(expected_successes[index]))
	counter_mastery.update_achievements()
	assert(counter_mastery.state.achievements.has("quarterly_counter_first"))
	assert(counter_mastery.state.achievements.has("quarterly_counter_mastery"))
	assert(counter_mastery.achievement_list().size() == 21)
	var mastery_cash: int = counter_mastery.state.cash
	assert(counter_mastery.claim_achievement("quarterly_counter_first").ok)
	assert(counter_mastery.claim_achievement("quarterly_counter_mastery").ok)
	assert(counter_mastery.state.cash == mastery_cash + 17000)
	assert(not counter_mastery.claim_achievement("quarterly_counter_mastery").ok)

	var counter_threshold = Sim.new()
	counter_threshold.new_game()
	counter_threshold.state.quarterly_competition_history = [
		{"quarter": 3, "counterUsed": true, "counterTargetWasLeader": true, "counterReward": 2000, "counterCost": 5000, "won": true},
		{"quarter": 2, "counterUsed": true, "counterTargetWasLeader": true, "counterReward": 0, "counterCost": 5000, "won": false},
		{"quarter": 1, "counterUsed": true, "counterTargetWasLeader": true, "counterReward": 0, "counterCost": 5000, "won": false}
	]
	assert(counter_threshold.quarterly_counter_stats().successRate == 33)
	counter_threshold.update_achievements()
	assert(counter_threshold.state.achievements.has("quarterly_counter_first"))
	assert(not counter_threshold.state.achievements.has("quarterly_counter_mastery"))

	var streak_cap = Sim.new()
	streak_cap.new_game()
	streak_cap.state.quarterly_streak = 7
	streak_cap.state.quarterly_best_streak = 7
	streak_cap.state.orders_completed = 3
	var cap_summary: Array[String] = []
	streak_cap.close_quarterly_challenge(cap_summary)
	assert(streak_cap.quarterly_review().title == "超额完成")
	assert(streak_cap.quarterly_review().detail.contains("3/2 笔"))
	assert(streak_cap.state.quarterly_streak == 8)
	assert(streak_cap.state.quarterly_best_streak == 8)
	assert(streak_cap.state.quarterly_history[0].baseReward == 10000)
	assert(streak_cap.state.quarterly_history[0].streakBonus == 10000)
	assert(streak_cap.state.quarterly_history[0].reward == 20000)
	assert(streak_cap.quarterly_streak_bonus(9) == 10000)
	assert(streak_cap.quarterly_streak_bonus(2) == 2000)
	assert(streak_cap.quarterly_streak_bonus(1) == 0)
	assert(streak_cap.quarterly_statistics().completionRate == 100)
	assert(streak_cap.quarterly_statistics().nextBonus == 10000)

	var cash_recommendation = Sim.new()
	cash_recommendation.new_game()
	cash_recommendation.state.cash = 0
	var cash_rec: Dictionary = cash_recommendation.quarterly_recommendation()
	assert(cash_rec.id == "cash")
	assert(cash_rec.driver == "cash")
	assert(cash_rec.matched)
	assert(cash_rec.reason.contains("现金安全扣分 30"))
	cash_recommendation.state.quarterly_history = [
		{"id": "cash", "complete": false}, {"id": "cash", "complete": false},
		{"id": "research", "complete": true}, {"id": "research", "complete": true}
	]
	var protected_cash_rec: Dictionary = cash_recommendation.quarterly_recommendation()
	assert(protected_cash_rec.id == "cash")
	assert(protected_cash_rec.score == 60)
	assert(protected_cash_rec.historyRate == 0)
	assert(protected_cash_rec.historyTotal == 2)

	var quality_recommendation = Sim.new()
	quality_recommendation.new_game()
	assert(quality_recommendation.start_research("software").ok)
	quality_recommendation.state.research.progress = 100
	assert(quality_recommendation.release_product("季度推荐品质系统").ok)
	quality_recommendation.state.products[0].quality = 60
	quality_recommendation.state.products[0].recall_required = true
	var fallback_rec: Dictionary = quality_recommendation.quarterly_recommendation()
	assert(fallback_rec.driver == "quality")
	assert(fallback_rec.id == "delivery")
	assert(not fallback_rec.matched)
	assert(fallback_rec.reason.contains("本季无对应挑战"))
	quality_recommendation.state.months = 9
	quality_recommendation.start_quarterly_challenge()
	var quality_rec: Dictionary = quality_recommendation.quarterly_recommendation()
	assert(quality_rec.id == "quality")
	assert(quality_rec.driver == "quality")
	assert(quality_rec.matched)
	quality_recommendation.state.quarterly_history = [
		{"id": "quality", "complete": false}, {"id": "quality", "complete": false},
		{"id": "delivery", "complete": true}, {"id": "delivery", "complete": true}
	]
	var delivery_performance: Dictionary = quality_recommendation.quarterly_type_performance("delivery")
	assert(delivery_performance.total == 2)
	assert(delivery_performance.completed == 2)
	assert(delivery_performance.successRate == 100)
	var history_override: Dictionary = quality_recommendation.quarterly_recommendation()
	assert(history_override.id == "delivery")
	assert(history_override.driver == "quality")
	assert(not history_override.matched)
	assert(history_override.historyRate == 100)
	assert(history_override.historyTotal == 2)
	assert(history_override.score == 40)
	assert(history_override.reason.contains("高于对应挑战的 0%"))
	quality_recommendation.state.quarterly_history = [
		{"id": "quality", "complete": true}, {"id": "quality", "complete": true},
		{"id": "quality", "complete": true}, {"id": "quality", "complete": true},
		{"id": "delivery", "complete": false}, {"id": "delivery", "complete": false}
	]
	var restored_quality: Dictionary = quality_recommendation.quarterly_recommendation()
	assert(restored_quality.id == "quality")
	assert(restored_quality.matched)
	assert(restored_quality.historyRate == 100)
	assert(restored_quality.score == 54)

	var adopted_tracking = Sim.new()
	adopted_tracking.new_game()
	assert(adopted_tracking.state.quarterly_active.recommendedId == "research")
	assert(adopted_tracking.choose_quarterly_challenge("research").ok)
	adopted_tracking.state.patents = {"software": 1}
	var adopted_summary: Array[String] = []
	adopted_tracking.close_quarterly_challenge(adopted_summary)
	assert(adopted_tracking.state.quarterly_history[0].recommendedId == "research")
	assert(adopted_tracking.state.quarterly_history[0].recommendationAdopted)
	assert(adopted_tracking.state.quarterly_history[0].adoptedCompleted)
	var adopted_stats: Dictionary = adopted_tracking.quarterly_recommendation_effectiveness()
	assert(adopted_stats.shown == 1)
	assert(adopted_stats.adopted == 1)
	assert(adopted_stats.adoptedCompleted == 1)
	assert(adopted_stats.adoptionRate == 100)
	assert(adopted_stats.adoptedCompletionRate == 100)
	assert(adopted_tracking.state.quarterly_recommendation_outcomes.research.adopted == 1)
	assert(adopted_tracking.state.quarterly_recommendation_outcomes.research.completed == 1)
	assert(adopted_tracking.quarterly_adoption_adjustment("research") == 0)
	var adopted_types: Array[Dictionary] = adopted_tracking.quarterly_recommendation_type_stats()
	assert(adopted_types.size() == 4)
	assert(adopted_types[1].id == "research")
	assert(adopted_types[1].adopted == 1)
	assert(adopted_types[1].completed == 1)
	assert(adopted_types[1].completionRate == 100)
	assert(adopted_types[1].adjustment == 0)
	var adopted_trend: Array[Dictionary] = adopted_tracking.quarterly_recommendation_trend()
	assert(adopted_trend.size() == 1)
	assert(adopted_trend[0].label == "Q1")
	assert(adopted_trend[0].adoption == 100)
	assert(adopted_trend[0].outcome == 100)
	assert(adopted_trend[0].recommendedId == "research")
	assert(adopted_trend[0].selectedId == "research")

	var ignored_tracking = Sim.new()
	ignored_tracking.new_game()
	var ignored_summary: Array[String] = []
	ignored_tracking.close_quarterly_challenge(ignored_summary)
	assert(ignored_tracking.state.quarterly_history[0].recommendedId == "research")
	assert(not ignored_tracking.state.quarterly_history[0].recommendationAdopted)
	var ignored_stats: Dictionary = ignored_tracking.quarterly_recommendation_effectiveness()
	assert(ignored_stats.shown == 1)
	assert(ignored_stats.adopted == 0)
	assert(ignored_stats.adoptedCompleted == 0)
	assert(ignored_stats.adoptionRate == 0)
	var ignored_trend: Array[Dictionary] = ignored_tracking.quarterly_recommendation_trend()
	assert(ignored_trend.size() == 1)
	assert(ignored_trend[0].adoption == 0)
	assert(ignored_trend[0].outcome == 0)
	assert(ignored_trend[0].recommendedId == "research")
	assert(ignored_trend[0].selectedId == "delivery")

	var corrected = Sim.new()
	corrected.new_game()
	corrected.state.quarterly_recommendation_outcomes = {
		"research": {"adopted": 2, "completed": 0},
		"delivery": {"adopted": 2, "completed": 2}
	}
	assert(corrected.quarterly_adoption_adjustment("research") == -10)
	assert(corrected.quarterly_adoption_adjustment("delivery") == 10)
	var corrected_rec: Dictionary = corrected.quarterly_recommendation()
	assert(corrected_rec.id == "delivery")
	assert(corrected_rec.adoptionAdjustment == 10)
	assert(corrected_rec.score == 30)
	assert(corrected_rec.reason.contains("采纳效果校正 +10 分"))
	var corrected_types: Array[Dictionary] = corrected.quarterly_recommendation_type_stats()
	assert(corrected_types[0].id == "delivery")
	assert(corrected_types[0].adopted == 2)
	assert(corrected_types[0].completed == 2)
	assert(corrected_types[0].completionRate == 100)
	assert(corrected_types[0].adjustment == 10)
	assert(corrected_types[1].id == "research")
	assert(corrected_types[1].completionRate == 0)
	assert(corrected_types[1].adjustment == -10)

	var legacy = Sim.new()
	legacy.new_game()
	legacy.state.months = 5
	legacy.state.erase("quarterly_active")
	legacy.state.erase("quarterly_history")
	legacy.state.erase("quarterly_streak")
	legacy.state.erase("quarterly_best_streak")
	legacy.state.erase("quarterly_recommendation_stats")
	legacy.state.erase("quarterly_recommendation_outcomes")
	legacy.state.erase("quarterly_competition_history")
	legacy.state.erase("quarterly_rival_history")
	legacy.state.erase("quarterly_counter")
	legacy.state.erase("season_preparation")
	legacy.state.erase("season_reward_choice")
	legacy.state.erase("season_sponsor")
	legacy.state.erase("season_sponsor_negotiation")
	legacy.state.erase("legacy_competition_rate")
	legacy.state.erase("legacy_competition_bonus")
	legacy.state.erase("legacy_counter_rate")
	legacy.state.erase("legacy_counter_discount")
	legacy.state.erase("legacy_championships")
	legacy.state.erase("legacy_champion_streak")
	legacy.state.erase("legacy_champion_cash")
	legacy.state.erase("total_quality_audits")
	legacy.migrate_state()
	assert(legacy.state.total_quality_audits == 0)
	assert(legacy.state.legacy_competition_rate == 0)
	assert(legacy.state.legacy_competition_bonus == 0)
	assert(legacy.state.legacy_counter_rate == 0)
	assert(legacy.state.legacy_counter_discount == 0)
	assert(legacy.state.legacy_championships == 0)
	assert(legacy.state.legacy_champion_streak == 0)
	assert(legacy.state.legacy_champion_cash == 0)
	assert(legacy.state.quarterly_competition_history.is_empty())
	assert(legacy.state.quarterly_rival_history.is_empty())
	assert(legacy.state.quarterly_counter.is_empty())
	assert(legacy.state.season_preparation.is_empty())
	assert(legacy.state.season_reward_choice.is_empty())
	assert(legacy.state.season_sponsor.is_empty())
	assert(legacy.state.season_sponsor_negotiation.is_empty())
	assert(legacy.quarterly_competition_stats().total == 0)
	assert(legacy.state.quarterly_recommendation_stats.shown == 0)
	assert(legacy.state.quarterly_recommendation_stats.adopted == 0)
	assert(legacy.state.quarterly_recommendation_outcomes.is_empty())
	assert(legacy.quarterly_recommendation_effectiveness().adoptionRate == 0)
	assert(legacy.state.quarterly_streak == 0)
	assert(legacy.state.quarterly_best_streak == 0)
	assert(legacy.quarterly_statistics().currentStreak == 0)
	assert(legacy.state.quarterly_history.is_empty())
	assert(legacy.state.quarterly_active.id == "research")
	assert(legacy.state.quarterly_active.quarter == 2)
	assert(legacy.quarterly_challenge_info().remainingMonths == 1)
	assert(legacy.state.quarterly_options == ["research", "cash", "quality"])

	var imported_rivals = Sim.new()
	imported_rivals.new_game()
	imported_rivals.state.quarterly_competition_history = [
		{"quarter": 4, "rivalId": "yuandong", "won": false, "playerScore": 50, "rivalScore": 87},
		{"quarter": 3, "rivalId": "yuandong", "won": true, "playerScore": 100, "rivalScore": 87},
		{"quarter": 2, "rivalId": "yuandong", "won": true, "playerScore": 100, "rivalScore": 87},
		{"quarter": 1, "rivalId": "yuandong", "won": true, "playerScore": 100, "rivalScore": 87}
	]
	imported_rivals.state.erase("quarterly_rival_history")
	imported_rivals.migrate_state()
	assert(imported_rivals.state.quarterly_rival_history.yuandong.size() == 4)
	assert(imported_rivals.quarterly_rival_stats("yuandong").winRate == 75)
	assert(imported_rivals.quarterly_rival_scaling("yuandong").adjustment == 10)
	var imported_trend: Array[Dictionary] = imported_rivals.quarterly_rival_strength_trend("yuandong")
	assert(imported_trend.size() == 4)
	assert(imported_trend[0].label == "Q1" and imported_trend[3].label == "Q4")
	var imported_history_before := JSON.stringify(imported_rivals.state.quarterly_rival_history)
	imported_rivals.migrate_state()
	assert(JSON.stringify(imported_rivals.state.quarterly_rival_history) == imported_history_before)

	var legacy_progress = Sim.new()
	legacy_progress.new_game()
	legacy_progress.state.orders_completed = 1
	assert(legacy_progress.quarterly_challenge_info().selectionLocked)
	var legacy_active_before := JSON.stringify(legacy_progress.state.quarterly_active)
	legacy_progress.state.erase("quarterly_options")
	legacy_progress.migrate_state()
	assert(JSON.stringify(legacy_progress.state.quarterly_active) == legacy_active_before)
	assert(legacy_progress.state.quarterly_options == ["delivery", "research", "cash"])
	assert(legacy_progress.state.quarterly_active.selectionLocked)
	assert(not legacy_progress.choose_quarterly_challenge("research").ok)

	var scaled = Sim.new()
	scaled.new_game()
	scaled.state.months = 12
	scaled.start_quarterly_challenge()
	var year_two: Dictionary = scaled.quarterly_challenge_info()
	assert(year_two.id == "delivery")
	assert(year_two.target == 3)
	assert(year_two.reward == 12000)
	assert(year_two.challengeLevel == 2)
	assert(is_equal_approx(year_two.targetFactor, 1.2))
	assert(is_equal_approx(year_two.rewardFactor, 1.15))
	assert(year_two.desc.contains("3 笔"))
	scaled.state.months = 60
	scaled.state.legacy_level = 3
	assert(scaled.quarterly_challenge_info().target == 3)
	assert(scaled.quarterly_challenge_info().challengeLevel == 2)
	scaled.state.months = 15
	scaled.state.legacy_level = 0
	scaled.start_quarterly_challenge()
	assert(scaled.state.quarterly_active.id == "research")
	assert(scaled.state.quarterly_active.target == 2)
	assert(scaled.state.quarterly_active.reward == 17000)
	assert(scaled.state.quarterly_active.desc.contains("2 级"))

	var hard = Sim.new()
	hard.new_game("hard")
	assert(hard.state.quarterly_active.target == 3)
	assert(hard.state.quarterly_active.reward == 12000)
	assert(hard.state.quarterly_active.challengeLevel == 2)
	hard.state.months = 3
	hard.start_quarterly_challenge()
	assert(hard.state.quarterly_active.id == "research")
	assert(hard.state.quarterly_active.target == 2)
	assert(hard.state.quarterly_active.reward == 18000)
	hard.state.months = 600
	hard.state.legacy_level = 3
	hard.start_quarterly_challenge()
	var capped: Dictionary = hard.quarterly_challenge_info()
	assert(capped.id == "delivery")
	assert(capped.target == 4)
	assert(capped.reward == 21000)
	assert(capped.challengeLevel == 9)
	assert(is_equal_approx(capped.targetFactor, 2.0))
	assert(is_equal_approx(capped.rewardFactor, 2.1))
	hard.state.months = 606
	hard.start_quarterly_challenge()
	assert(hard.state.quarterly_active.id == "cash")
	assert(hard.state.quarterly_active.target == 40000)
	assert(hard.state.quarterly_active.reward == 17000)

	var story = Sim.new()
	story.new_game("story")
	assert(story.state.quarterly_active.target == 2)
	assert(story.state.quarterly_active.reward == 9000)
	assert(story.state.quarterly_active.challengeLevel == 1)
	assert(is_equal_approx(story.state.quarterly_active.targetFactor, 0.9))

	var archive_path := "res://artifacts/test_quarterly_career_archive.json"
	DirAccess.remove_absolute(archive_path)
	var career = Sim.new()
	career.career_archive_file = archive_path
	career.new_game()
	var score_without_quarters := career.career_score()
	for index in range(4):
		career.state.quarterly_history.append({"complete": true, "streakBonus": 0})
	career.state.quarterly_streak = 4
	career.state.quarterly_best_streak = 4
	assert(career.career_score() - score_without_quarters == 700)
	var career_rows: Array = career.career_score_breakdown().rows
	assert(career_rows[7].label == "季度完成" and int(career_rows[7].points) == 200)
	assert(career_rows[8].label == "季度完成率" and int(career_rows[8].points) == 100)
	assert(career_rows[9].label == "最佳连胜" and int(career_rows[9].points) == 400)
	career.update_achievements()
	assert(career.state.achievements.has("quarterly_first"))
	assert(career.state.achievements.has("quarterly_streak_four"))
	assert(career.achievement_list().size() == 21)
	var unlocked_overview: Dictionary = career.achievement_overview()
	assert(unlocked_overview.total == 21)
	assert(unlocked_overview.unlocked == 2)
	assert(unlocked_overview.claimed == 0)
	assert(unlocked_overview.completionRate == 10)
	assert(unlocked_overview.pendingReward == 17000)
	var achievement_cash: int = career.state.cash
	assert(career.claim_achievement("quarterly_first").ok)
	assert(career.claim_achievement("quarterly_streak_four").ok)
	assert(career.state.cash == achievement_cash + 17000)
	var claimed_overview: Dictionary = career.achievement_overview()
	assert(claimed_overview.unlocked == 2)
	assert(claimed_overview.claimed == 2)
	assert(claimed_overview.pendingReward == 0)
	assert(career.record_career_archive("active").ok)
	var archive: Dictionary = career.load_career_archive()
	assert(archive.bestQuarterlyStreak == 4)
	assert(archive.careers[0].quarterlyCompleted == 4)
	assert(archive.careers[0].quarterlyCompletionRate == 100)
	assert(archive.careers[0].quarterlyBestStreak == 4)

	var second_career = Sim.new()
	second_career.career_archive_file = archive_path
	second_career.new_game()
	var second_profile: Dictionary = second_career.career_profile()
	assert(second_profile.quarterlyStreak == 4)
	assert(second_profile.quarterlyCashBonus == 10000)
	assert(second_career.state.legacy_quarterly_streak == 4)
	assert(second_career.state.legacy_quarterly_bonus == 10000)
	assert(second_career.state.cash == 1000000 + int(second_profile.cashBonus) + 10000)
	assert(second_career.legacy_info().bonusDesc.contains("季度最佳连胜 4"))
	second_career.state.quarterly_best_streak = 8
	second_career.state.quarterly_history.clear()
	for index in range(8):
		second_career.state.quarterly_history.append({"complete": true, "streakBonus": 0})
	assert(second_career.record_career_archive("active").ok)
	assert(second_career.load_career_archive().bestQuarterlyStreak == 8)

	var third_career = Sim.new()
	third_career.career_archive_file = archive_path
	third_career.new_game()
	assert(third_career.state.legacy_quarterly_bonus == 20000)
	var capped_archive: Dictionary = third_career.load_career_archive()
	capped_archive.bestQuarterlyStreak = 20
	var archive_file := FileAccess.open(archive_path, FileAccess.WRITE)
	archive_file.store_string(JSON.stringify(capped_archive))
	archive_file.close()
	var fourth_career = Sim.new()
	fourth_career.career_archive_file = archive_path
	fourth_career.new_game()
	assert(fourth_career.career_profile().quarterlyCashBonus == 30000)
	assert(fourth_career.state.legacy_quarterly_bonus == 30000)
	DirAccess.remove_absolute(archive_path)

	var competition_archive_path := "res://artifacts/test_competition_career_archive.json"
	DirAccess.remove_absolute(competition_archive_path)
	var competition_career = Sim.new()
	competition_career.career_archive_file = competition_archive_path
	competition_career.new_game()
	var competition_base_score := competition_career.career_score()
	competition_career.state.quarterly_competition_history = [
		{"won": true}, {"won": true}, {"won": true}, {"won": false}
	]
	assert(competition_career.career_score() - competition_base_score == 300)
	var competition_rows: Array = competition_career.career_score_breakdown().rows
	assert(competition_rows[10].label == "比拼胜场" and int(competition_rows[10].points) == 225)
	assert(competition_rows[11].label == "比拼胜率" and int(competition_rows[11].points) == 75)
	assert(competition_career.record_career_archive("active").ok)
	var competition_archive: Dictionary = competition_career.load_career_archive()
	assert(competition_archive.bestCompetitionWinRate == 75)
	assert(competition_archive.bestCompetitionRounds == 4)
	assert(competition_archive.careers[0].competitionRounds == 4)
	assert(competition_archive.careers[0].competitionWins == 3)
	assert(competition_archive.careers[0].competitionWinRate == 75)

	var brand_career = Sim.new()
	brand_career.career_archive_file = competition_archive_path
	brand_career.new_game()
	var brand_profile: Dictionary = brand_career.career_profile()
	assert(brand_profile.competitionWinRate == 75)
	assert(brand_profile.competitionRounds == 4)
	assert(brand_profile.competitionBrandBonus == 5)
	assert(brand_career.state.legacy_competition_rate == 75)
	assert(brand_career.state.legacy_competition_bonus == 5)
	assert(brand_career.state.brand == int(brand_profile.brandBonus) + 5)
	assert(brand_career.legacy_info().bonusDesc.contains("季度比拼胜率 75%"))
	brand_career.state.quarterly_competition_history = [
		{"won": true}, {"won": true}, {"won": true}, {"won": true}
	]
	assert(brand_career.record_career_archive("active").ok)
	assert(brand_career.load_career_archive().bestCompetitionWinRate == 100)
	var perfect_career = Sim.new()
	perfect_career.career_archive_file = competition_archive_path
	perfect_career.new_game()
	assert(perfect_career.career_profile().competitionBrandBonus == 10)
	assert(perfect_career.state.legacy_competition_bonus == 10)
	var early_archive: Dictionary = perfect_career.load_career_archive()
	early_archive.bestCompetitionWinRate = 100
	early_archive.bestCompetitionRounds = 1
	var early_file := FileAccess.open(competition_archive_path, FileAccess.WRITE)
	early_file.store_string(JSON.stringify(early_archive))
	early_file.close()
	var early_career = Sim.new()
	early_career.career_archive_file = competition_archive_path
	early_career.new_game()
	assert(early_career.career_profile().competitionBrandBonus == 0)
	assert(early_career.state.legacy_competition_bonus == 0)
	DirAccess.remove_absolute(competition_archive_path)

	var counter_archive_path := "res://artifacts/test_counter_career_archive.json"
	DirAccess.remove_absolute(counter_archive_path)
	var counter_career = Sim.new()
	counter_career.career_archive_file = counter_archive_path
	counter_career.new_game()
	counter_career.state.quarterly_competition_history = counter_mastery.state.quarterly_competition_history.duplicate(true)
	assert(counter_career.record_career_archive("active").ok)
	var counter_archive: Dictionary = counter_career.load_career_archive()
	assert(counter_archive.bestCounterSuccessRate == 75)
	assert(counter_archive.bestCounterAttempts == 4)
	assert(counter_archive.bestCounterSuccesses == 3)
	assert(counter_archive.careers[0].counterAttempts == 4)
	assert(counter_archive.careers[0].counterSuccesses == 3)
	assert(counter_archive.careers[0].counterSuccessRate == 75)
	assert(counter_archive.careers[0].counterNetReward == -12000)

	var counter_legacy = Sim.new()
	counter_legacy.career_archive_file = counter_archive_path
	counter_legacy.new_game()
	var counter_profile: Dictionary = counter_legacy.career_profile()
	assert(counter_profile.counterSuccessRate == 75)
	assert(counter_profile.counterAttempts == 4)
	assert(counter_profile.counterSuccesses == 3)
	assert(counter_profile.counterDiscount == 10)
	assert(counter_legacy.state.legacy_counter_rate == 75)
	assert(counter_legacy.state.legacy_counter_discount == 10)
	assert(counter_legacy.legacy_info().bonusDesc.contains("克制成功率 75%"))
	assert(counter_legacy.legacy_info().bonusDesc.contains("克制成本 -10%"))
	assert(counter_legacy.quarterly_rival_action("yuandong", 1).baseCounterCost == 5000)
	assert(counter_legacy.quarterly_rival_action("yuandong", 1).counterCost == 4500)
	assert(counter_legacy.quarterly_rival_action("xinghe", 1).counterCost == 3600)
	var legacy_cash: int = counter_legacy.state.cash
	assert(counter_legacy.counter_quarterly_rival("yuandong").ok)
	assert(counter_legacy.state.cash == legacy_cash - 4500)
	assert(counter_legacy.state.quarterly_counter.cost == 4500)
	assert(counter_legacy.state.quarterly_counter.baseCost == 5000)
	assert(counter_legacy.state.quarterly_counter.discount == 10)

	var boosted_archive: Dictionary = counter_legacy.load_career_archive()
	boosted_archive.bestCounterSuccessRate = 80
	boosted_archive.bestCounterAttempts = 5
	boosted_archive.bestCounterSuccesses = 4
	var boosted_file := FileAccess.open(counter_archive_path, FileAccess.WRITE)
	boosted_file.store_string(JSON.stringify(boosted_archive))
	boosted_file.close()
	var boosted_career = Sim.new()
	boosted_career.career_archive_file = counter_archive_path
	boosted_career.new_game()
	assert(boosted_career.career_profile().counterDiscount == 20)
	assert(boosted_career.state.legacy_counter_discount == 20)
	assert(boosted_career.quarterly_rival_action("yuandong", 1).counterCost == 4000)
	assert(boosted_career.quarterly_rival_action("xinghe", 1).counterCost == 3200)

	boosted_archive.bestCounterAttempts = 3
	boosted_file = FileAccess.open(counter_archive_path, FileAccess.WRITE)
	boosted_file.store_string(JSON.stringify(boosted_archive))
	boosted_file.close()
	var insufficient_counter_career = Sim.new()
	insufficient_counter_career.career_archive_file = counter_archive_path
	insufficient_counter_career.new_game()
	assert(insufficient_counter_career.career_profile().counterDiscount == 0)
	assert(insufficient_counter_career.quarterly_rival_action("yuandong", 1).counterCost == 5000)

	boosted_archive.bestCounterAttempts = 4
	boosted_archive.bestCounterSuccesses = 2
	boosted_archive.bestCounterSuccessRate = 100
	boosted_file = FileAccess.open(counter_archive_path, FileAccess.WRITE)
	boosted_file.store_string(JSON.stringify(boosted_archive))
	boosted_file.close()
	var insufficient_success_career = Sim.new()
	insufficient_success_career.career_archive_file = counter_archive_path
	insufficient_success_career.new_game()
	assert(insufficient_success_career.career_profile().counterDiscount == 0)

	boosted_archive.bestCounterAttempts = 5
	boosted_archive.bestCounterSuccesses = 3
	boosted_archive.bestCounterSuccessRate = 50
	boosted_file = FileAccess.open(counter_archive_path, FileAccess.WRITE)
	boosted_file.store_string(JSON.stringify(boosted_archive))
	boosted_file.close()
	var low_rate_counter_career = Sim.new()
	low_rate_counter_career.career_archive_file = counter_archive_path
	low_rate_counter_career.new_game()
	assert(low_rate_counter_career.career_profile().counterDiscount == 0)
	DirAccess.remove_absolute(counter_archive_path)

	var champion_archive_path := "res://artifacts/test_champion_career_archive.json"
	DirAccess.remove_absolute(champion_archive_path)
	var champion_career = Sim.new()
	champion_career.career_archive_file = champion_archive_path
	champion_career.new_game()
	champion_career.state.quarterly_competition_history = champion_records.state.quarterly_competition_history.duplicate(true)
	assert(champion_career.record_career_archive("active").ok)
	var champion_archive: Dictionary = champion_career.load_career_archive()
	assert(champion_archive.bestSeasonChampionships == 3)
	assert(champion_archive.bestSeasonStreak == 2)
	assert(champion_archive.careers[0].seasonFinals == 4)
	assert(champion_archive.careers[0].seasonChampionships == 3)
	assert(champion_archive.careers[0].seasonWinRate == 75)
	assert(champion_archive.careers[0].seasonBestStreak == 2)
	assert(champion_archive.careers[0].seasonRewards == 30000)

	var champion_legacy = Sim.new()
	champion_legacy.career_archive_file = champion_archive_path
	champion_legacy.new_game()
	var champion_profile: Dictionary = champion_legacy.career_profile()
	assert(champion_profile.seasonChampionships == 3)
	assert(champion_profile.seasonStreak == 2)
	assert(champion_profile.championCashBonus == 20000)
	assert(champion_legacy.state.legacy_championships == 3)
	assert(champion_legacy.state.legacy_champion_streak == 2)
	assert(champion_legacy.state.legacy_champion_cash == 20000)
	assert(champion_legacy.state.cash == int(champion_legacy.difficulty_info().cash) + int(champion_profile.cashBonus) + int(champion_profile.quarterlyCashBonus) + 20000)
	assert(champion_legacy.legacy_info().bonusDesc.contains("赛季冠军 3"))
	assert(champion_legacy.legacy_info().bonusDesc.contains("最佳连冠 2"))

	champion_archive.bestSeasonChampionships = 1
	champion_archive.bestSeasonStreak = 1
	var champion_file := FileAccess.open(champion_archive_path, FileAccess.WRITE)
	champion_file.store_string(JSON.stringify(champion_archive))
	champion_file.close()
	var single_champion_legacy = Sim.new()
	single_champion_legacy.career_archive_file = champion_archive_path
	single_champion_legacy.new_game()
	assert(single_champion_legacy.career_profile().championCashBonus == 10000)
	assert(single_champion_legacy.state.legacy_champion_cash == 10000)

	champion_archive.bestSeasonChampionships = 0
	champion_archive.bestSeasonStreak = 0
	champion_file = FileAccess.open(champion_archive_path, FileAccess.WRITE)
	champion_file.store_string(JSON.stringify(champion_archive))
	champion_file.close()
	var no_champion_legacy = Sim.new()
	no_champion_legacy.career_archive_file = champion_archive_path
	no_champion_legacy.new_game()
	assert(no_champion_legacy.career_profile().championCashBonus == 0)
	assert(no_champion_legacy.state.legacy_champion_cash == 0)
	DirAccess.remove_absolute(champion_archive_path)

	var sponsor_archive_path := "res://artifacts/test_sponsor_career_archive.json"
	DirAccess.remove_absolute(sponsor_archive_path)
	var sponsor_career = Sim.new()
	sponsor_career.career_archive_file = sponsor_archive_path
	sponsor_career.new_game()
	sponsor_career.state.quarterly_competition_history = [
		{"quarter": 12, "seasonFinal": true, "sponsorId": "media", "sponsorName": "媒体合约", "sponsorUpfront": 5000, "sponsorReward": 2000, "won": true},
		{"quarter": 8, "seasonFinal": true, "sponsorId": "techfund", "sponsorName": "技术基金", "sponsorUpfront": 8000, "sponsorReward": 4000, "won": true},
		{"quarter": 4, "seasonFinal": true, "sponsorId": "techfund", "sponsorName": "技术基金", "sponsorUpfront": 8000, "sponsorReward": 4000, "won": true}
	]
	assert(sponsor_career.record_career_archive("active").ok)
	var sponsor_archive: Dictionary = sponsor_career.load_career_archive()
	assert(sponsor_archive.bestSponsorFulfilled.techfund == 2)
	assert(sponsor_archive.bestSponsorFulfilled.media == 1)
	assert(sponsor_archive.careers[0].sponsorFulfilled.techfund == 2)
	assert(sponsor_archive.careers[0].sponsorFulfilled.media == 1)

	var sponsor_legacy = Sim.new()
	sponsor_legacy.career_archive_file = sponsor_archive_path
	sponsor_legacy.new_game()
	var sponsor_profile: Dictionary = sponsor_legacy.career_profile()
	assert(sponsor_profile.sponsorFulfilled.techfund == 2)
	assert(sponsor_profile.sponsorFulfilled.media == 1)
	assert(sponsor_profile.sponsorPartners.size() == 1)
	assert(sponsor_profile.sponsorPartners[0] == "技术基金")
	assert(sponsor_legacy.state.legacy_sponsor_fulfilled.techfund == 2)
	assert(sponsor_legacy.state.legacy_sponsor_fulfilled.media == 1)
	assert(sponsor_legacy.legacy_info().bonusDesc.contains("赞助传承：技术基金"))
	var tech_legacy_loyalty: Dictionary = sponsor_legacy.season_sponsor_loyalty("techfund")
	assert(tech_legacy_loyalty.contracts == 0 and tech_legacy_loyalty.fulfilled == 0)
	assert(tech_legacy_loyalty.legacyFulfilled == 2)
	assert(tech_legacy_loyalty.legacyPartner)
	assert(tech_legacy_loyalty.tier == 2 and tech_legacy_loyalty.tierName == "传承伙伴")
	assert(not sponsor_legacy.season_sponsor_loyalty("media").legacyPartner)
	assert(sponsor_legacy.season_sponsor_loyalty("media").tier == 0)

	sponsor_legacy.state.months = 9
	sponsor_legacy.start_quarterly_challenge()
	sponsor_legacy.state.months = 11
	var sponsor_legacy_cash: int = sponsor_legacy.state.cash
	var sponsor_legacy_brand: int = sponsor_legacy.state.brand
	assert(sponsor_legacy.sign_season_sponsor("techfund").ok)
	assert(sponsor_legacy.state.cash == sponsor_legacy_cash + 11000)
	assert(sponsor_legacy.state.brand == sponsor_legacy_brand + 2)
	assert(sponsor_legacy.state.season_sponsor.upfront == 11000)
	assert(sponsor_legacy.state.season_sponsor.longTerm)
	assert(sponsor_legacy.state.season_sponsor.legacyPartner)
	assert(sponsor_legacy.season_final_info().sponsorLegacyPartner)
	sponsor_legacy.state.total_quality_audits = int(sponsor_legacy.state.quarterly_active.startValue) + 4
	var sponsor_legacy_summary: Array[String] = []
	sponsor_legacy.close_quarterly_competition(sponsor_legacy_summary)
	assert(sponsor_legacy.state.quarterly_competition_history[0].sponsorLegacyPartner)
	assert(sponsor_legacy.state.quarterly_competition_history[0].sponsorLongTerm)
	assert(sponsor_legacy.season_sponsor_loyalty("techfund").fulfilled == 1)
	var sponsor_score: Dictionary = sponsor_legacy.sponsor_career_score()
	assert(sponsor_score.fulfilled == 1)
	assert(sponsor_score.legacySignings == 1)
	assert(sponsor_score.legacyFulfilled == 1)
	assert(sponsor_score.points == 60)
	assert(sponsor_legacy.career_score_breakdown().rows.any(func(row: Dictionary) -> bool: return row.label == "赞助合作" and int(row.points) == 60))
	sponsor_legacy.update_achievements()
	assert(sponsor_legacy.state.achievements.has("sponsor_legacy_first"))
	var sponsor_achievement_cash: int = sponsor_legacy.state.cash
	assert(sponsor_legacy.claim_achievement("sponsor_legacy_first").ok)
	assert(sponsor_legacy.state.cash == sponsor_achievement_cash + 10000)
	assert(not sponsor_legacy.claim_achievement("sponsor_legacy_first").ok)
	assert(sponsor_legacy.record_career_archive("active").ok)
	sponsor_archive = sponsor_legacy.load_career_archive()
	assert(sponsor_archive.bestSponsorFulfilled.techfund == 2)
	assert(sponsor_archive.bestSponsorFulfilled.media == 1)

	sponsor_archive.bestSponsorFulfilled.techfund = 1
	var sponsor_threshold_file := FileAccess.open(sponsor_archive_path, FileAccess.WRITE)
	sponsor_threshold_file.store_string(JSON.stringify(sponsor_archive))
	sponsor_threshold_file.close()
	var below_sponsor_threshold = Sim.new()
	below_sponsor_threshold.career_archive_file = sponsor_archive_path
	below_sponsor_threshold.new_game()
	assert(not below_sponsor_threshold.season_sponsor_loyalty("techfund").legacyPartner)
	assert(below_sponsor_threshold.season_sponsor_loyalty("techfund").tier == 0)
	below_sponsor_threshold.state.erase("legacy_sponsor_fulfilled")
	below_sponsor_threshold.migrate_state()
	assert(below_sponsor_threshold.state.legacy_sponsor_fulfilled.techfund == 0)
	assert(below_sponsor_threshold.state.legacy_sponsor_fulfilled.media == 0)
	DirAccess.remove_absolute(sponsor_archive_path)

	var unfulfilled_sponsor_legacy = Sim.new()
	unfulfilled_sponsor_legacy.career_archive_file = "res://artifacts/test_unfulfilled_sponsor_legacy_archive.json"
	unfulfilled_sponsor_legacy.new_game()
	unfulfilled_sponsor_legacy.state.quarterly_competition_history = [
		{"quarter": 4, "seasonFinal": true, "sponsorId": "techfund", "sponsorReward": 0, "sponsorLegacyPartner": true}
	]
	var unfulfilled_sponsor_score: Dictionary = unfulfilled_sponsor_legacy.sponsor_career_score()
	assert(unfulfilled_sponsor_score.fulfilled == 0)
	assert(unfulfilled_sponsor_score.legacySignings == 1)
	assert(unfulfilled_sponsor_score.legacyFulfilled == 0)
	assert(unfulfilled_sponsor_score.points == 20)
	unfulfilled_sponsor_legacy.update_achievements()
	assert(not unfulfilled_sponsor_legacy.state.achievements.has("sponsor_legacy_first"))
	assert(not unfulfilled_sponsor_legacy.claim_achievement("sponsor_legacy_first").ok)

	var sponsor_score_cap = Sim.new()
	sponsor_score_cap.career_archive_file = "res://artifacts/test_sponsor_score_cap_archive.json"
	sponsor_score_cap.new_game()
	for index in range(8):
		sponsor_score_cap.state.quarterly_competition_history.append({"quarter": (index + 1) * 4, "seasonFinal": true, "sponsorId": "media", "sponsorReward": 2000})
	assert(sponsor_score_cap.sponsor_career_score().fulfilled == 8)
	assert(sponsor_score_cap.sponsor_career_score().points == 300)
	sponsor_score_cap.update_achievements()
	assert(not sponsor_score_cap.state.achievements.has("sponsor_legacy_first"))

	print("QUARTERLY PASS · rotation and choices / dynamic scaling / streak and rival achievements / career score / cross-career quarterly competition counter champion and sponsor legacy with thresholds / sponsor legacy achievement and score cap / counter trend / season finals / migration")
	watchdog.free()
	quit(0)
