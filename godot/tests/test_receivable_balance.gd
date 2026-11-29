extends SceneTree

const OUTPUT_PATH := "res://artifacts/v9.6-receivable-balance.json"
const SAMPLE_COUNT := 120
const SETTLE_MONTHS := 5

func _initialize() -> void:
	call_deferred("_run")

func _scenario(amount: int, reliability: int, strategy_id: String) -> Dictionary:
	var sim = preload("res://scripts/simulation.gd").new()
	sim.new_game()
	sim.state.cash = 100000000
	sim.state.receivables = []
	for index in range(SAMPLE_COUNT):
		sim.state.receivables.append({
			"id": "BAL-%d-%d-%d" % [amount, reliability, index], "customer": "平衡客户",
			"amount": amount, "due_months": 2, "reliability": reliability,
			"overdue_months": 0, "status": "pending"
		})
	if strategy_id != "none":
		for receivable in sim.state.receivables:
			assert(sim.dun_receivable(String(receivable.id), strategy_id).ok)
	for month in range(SETTLE_MONTHS):
		sim.state.months += 1
		var summary: Array[String] = []
		sim.settle_receivables(summary)
	var collected := 0
	var bad := 0
	var pending := 0
	for receivable in sim.state.receivables:
		if receivable.status == "collected":
			collected += 1
		elif receivable.status == "bad_debt":
			bad += 1
		else:
			pending += 1
	var gross := collected * amount
	var cost := 0
	if strategy_id != "none":
		for definition in sim.receivable_dun_definitions():
			if String(definition.id) == strategy_id:
				cost = SAMPLE_COUNT * int(definition.cost)
				break
	assert(int(sim.state.cash) - 100000000 == gross - cost)
	return {
		"amount": amount, "reliability": reliability, "strategy": strategy_id,
		"sampleCount": SAMPLE_COUNT, "collected": collected, "bad": bad, "pending": pending,
		"collectionRate": int(round(100.0 * collected / SAMPLE_COUNT)),
		"badRate": int(round(100.0 * bad / SAMPLE_COUNT)),
		"grossCollections": gross, "dunCost": cost, "netCash": gross - cost
	}

func _run() -> void:
	var strategies := ["none", "gentle", "standard", "legal"]
	var amounts := [5000, 10000, 25000, 50000]
	var reliabilities := [40, 60, 80]
	var rows: Array[Dictionary] = []
	var aggregate: Dictionary = {}
	for strategy in strategies:
		aggregate[strategy] = {"incrementalNetTotal": 0, "collectionRateTotal": 0, "wins": 0, "scenarios": 0}
	for amount in amounts:
		for reliability in reliabilities:
			var scenario: Dictionary = {}
			for strategy in strategies:
				var row := _scenario(amount, reliability, strategy)
				scenario[strategy] = row
			var baseline_net := int(scenario.none.netCash)
			var best_increment := -1000000000
			for strategy in strategies:
				best_increment = maxi(best_increment, int(scenario[strategy].netCash) - baseline_net)
			for strategy in strategies:
				var row: Dictionary = scenario[strategy]
				row["incrementalNet"] = int(row.netCash) - baseline_net
				row["incrementalCollectionRate"] = int(row.collectionRate) - int(scenario.none.collectionRate)
				if amount == 5000 and strategy != "none":
					assert(int(row.incrementalNet) < 0)
				if amount == 10000 and strategy == "gentle":
					assert(int(row.incrementalNet) > 0)
				if amount == 50000 and strategy == "legal":
					assert(int(row.incrementalNet) > int(scenario.gentle.netCash) - baseline_net)
					assert(int(row.incrementalNet) > int(scenario.standard.netCash) - baseline_net)
					assert(int(row.incrementalNet) > 0)
				rows.append(row)
				var total: Dictionary = aggregate[strategy]
				total.incrementalNetTotal = int(total.incrementalNetTotal) + int(row.incrementalNet)
				total.collectionRateTotal = int(total.collectionRateTotal) + int(row.collectionRate)
				total.scenarios = int(total.scenarios) + 1
				if int(row.incrementalNet) == best_increment:
					total.wins = int(total.wins) + 1
	for strategy in strategies:
		var total: Dictionary = aggregate[strategy]
		total["averageIncrementalNet"] = int(round(float(total.incrementalNetTotal) / float(total.scenarios)))
		total["averageCollectionRate"] = int(round(float(total.collectionRateTotal) / float(total.scenarios)))
		total.erase("incrementalNetTotal")
		total.erase("collectionRateTotal")
	var report := {
		"label": "v9.6-receivable-balance", "sampleCountPerScenario": SAMPLE_COUNT,
		"settleMonths": SETTLE_MONTHS, "scenarioCount": amounts.size() * reliabilities.size(),
		"note": "Deterministic same-ID comparisons; gross full collections only, no discount collection or bad-debt recovery.",
		"guards": {"smallPaidDunningNegative": true, "mediumGentlePositive": true, "largeLegalHighestNet": true},
		"aggregate": aggregate, "rows": rows
	}
	var file := FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	assert(rows.size() == 48)
	for strategy in strategies:
		print("BALANCE · %s · avg incremental net %d · avg collection %d%% · best-net scenarios %d/12" % [strategy, int(aggregate[strategy].averageIncrementalNet), int(aggregate[strategy].averageCollectionRate), int(aggregate[strategy].wins)])
	print("BALANCE PROBE PASS · 48 comparisons · report " + OUTPUT_PATH)
	quit(0)
