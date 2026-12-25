extends RefCounted


static func _lab(data: DataLoader) -> GameState:
	var st := TurnEngine.create_new_game(data, "heir", "试产核算", 3627, 1, "1984", false, false, "pure_rd")
	st.staff.append({"id": 9001, "name": "工程师", "role": "hardware", "room": "lab",
		"tech_skill": 90, "biz_skill": 40, "loyalty": 90, "monthly_salary": 800})
	st.reset_month_ledger()
	return st


static func run(data: DataLoader, check: Callable) -> void:
	var st := _lab(data)
	var opening := st.cash
	var project := OperationsSim.start_project(st, data, 7, "", [4, 3, 3], 9001, false, 0, 0)
	check.call(project.ok, "Pilot: low-budget hardware can start in 1984")
	var cost := opening - st.cash
	var id := int(project.project.id)
	var before := st.month_ledger.duplicate()
	check.call(not OperationsSim.early_release_project(st, data, id).ok and st.month_ledger == before, "Pilot: refused release cannot transfer expenses")
	var cancelled := GameState.from_dict(st.to_dict())
	OperationsSim.cancel_project(cancelled, id)
	check.call(cancelled.total_inventory_cost() == 0 and cancelled.month_ledger.inventory_purchase == 0, "Pilot: abandoned R&D creates no inventory")
	st.active_projects[0].progress = 85.0
	var launch := OperationsSim.early_release_project(st, data, id)
	var trial := int(launch.init_stock_cost)
	check.call(trial > 0 and trial == st.total_inventory_cost() and trial <= cost * 0.60, "Pilot: hardware batch fits the original paid budget")
	check.call(st.cash == opening - cost and st.month_ledger.inventory_purchase == trial and st.month_ledger.pilot_stock_transfer == trial and st.month_ledger.operating_expense == cost - trial, "Pilot: reclassify exactly once without a second cash outflow")
	check.call(launch.product.dev_cost == cost - trial and not OperationsSim.early_release_project(st, data, id).ok, "Pilot: ROI excludes stock cost and duplicate release is rejected")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var retired := OperationsSim.retire_own_product(st, int(launch.product.id))
	check.call(retired.salvage < cost and st.month_ledger.sales_cogs == trial and st.month_ledger.sales_revenue - st.month_ledger.sales_cogs - st.month_ledger.operating_expense == st.cash - opening, "Pilot: immediate liquidation loses money and realized profit reconciles with cash")

	# A save predating pilot_limit can finish its V2 in a later month.
	var next := OperationsSim.start_project(st, data, 7)
	check.call(next.ok and next.project.version == 2, "Pilot: V2 remains available after V1 retirement")
	next.project.erase("pilot_limit")
	next.project.progress = 99.9
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	st.reset_month_ledger()
	var events := TurnEngine.advance_month(st, data)
	var booked := int(st.own_products[0].init_stock_cost)
	check.call(booked > 0 and st.own_products[0].version == 2 and st.total_inventory_cost() == booked and events.any(func(e): return e.type == "research_completed" and e.init_stock_cost == booked), "Pilot: legacy project and release event agree with the newly booked stock")
	check.call(st.last_month_summary.other_cash_net == 0 and st.last_month_summary.inventory_purchase == booked and st.last_month_summary.operating_expense == -booked, "Pilot: cross-month launch reverses the original expense and reconciles the cash ledger")

	var prototype := OperationsSim.expected_base_q(100, 1, 0, 5, false, 7)
	var routine := OperationsSim.expected_base_q(100, 10, 99, 5, false, 7)
	var polished := OperationsSim.expected_base_q(100, 10, 99, 9, false, 10, true)
	check.call(routine < prototype and routine < polished and OperationsSim.iteration_quality_floor(99, 10) < 77, "R&D: a mature brand must earn premium scores, specialization and refinement still help")
	var category: Dictionary = data.categories_by_id[7]
	var route: Dictionary = OperationsSim.RD_ROUTES[1]
	var early := OperationsSim._launch_unit_cost(1984, category, 2000, route, 1.0)
	var late := OperationsSim._launch_unit_cost(2026, category, 2000, route, 1.0)
	check.call(early == 920 and late == 1150 and late == OperationsSim._launch_unit_cost(2015, category, 2000, route, 1.0), "R&D: production cost preserves the 1984 rate and caps the late multiplier")
	_test_ip_payments(data, check)


static func _test_ip_payments(data: DataLoader, check: Callable) -> void:
	var st := _lab(data)
	st.own_products = [{"id": 71, "name": "软件", "category_id": 0, "weighted_score": 89, "stock": 10,
		"unit_cost": 100, "sell_price": 900, "base_price": 900, "age_months": 1}]
	st.rivals = [st.rivals[0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var buyer: Dictionary = st.rivals[0]
	buyer.cash = 1
	check.call(not NpcEventSim.try_spawn_rival_product_bid(st, rng, []) and st.pending_npc_event.is_empty(), "IP: no unfunded offers")
	buyer.cash = 1000000
	NpcEventSim.try_spawn_rival_product_bid(st, rng, [])
	var bid := st.pending_npc_event.duplicate(true)
	var license_fee := int(bid.choices[0].upfront)
	var price := int(bid.choices[1].buyout_price)
	var opening := st.cash
	buyer.cash = 1
	for i in [0, 1]:
		st.pending_npc_event = bid
		NpcEventSim.apply_npc_choice(st, i)
		check.call(st.cash == opening and buyer.cash == 1 and st.own_products.size() == 1 and st.total_inventory_cost() == 1000 and st.active_patent_royalties.is_empty() and st.pending_npc_event.is_empty(), "IP: stale offer closes without a transfer or loss of inventory")
	st.pending_npc_event = bid
	buyer.cash = license_fee + 313
	NpcEventSim.apply_npc_choice(st, 0)
	check.call(st.cash == opening + license_fee and buyer.cash == 313 and st.active_patent_royalties.size() == 1, "IP: visitor pays license fee exactly once")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	buyer = st.rivals[0]
	var paid := OperationsSim.settle_monthly_patent_royalties(st, [])
	check.call(paid == 313 and buyer.cash == 0 and st.total_patent_income == license_fee + 313 and st.own_products[0].patent_income_total == license_fee + 313 and st.month_ledger.other_operating_rev == license_fee + 313, "IP: loaded contract only credits the cash actually collected")
	check.call(OperationsSim.settle_monthly_patent_royalties(st, []) == 0 and st.active_patent_royalties[0].months_left == 10, "IP: no cash, no royalty, term still advances")
	buyer.cash = price
	st.pending_npc_event = bid
	NpcEventSim.apply_npc_choice(st, 0)
	check.call(buyer.cash == price and st.active_patent_royalties.size() == 1, "IP: duplicate license after reload cannot debit the buyer")
	st.pending_npc_event = bid
	NpcEventSim.apply_npc_choice(st, 1)
	check.call(st.cash == opening + license_fee + 313 + price and buyer.cash == 0 and st.month_ledger.sales_cogs == 1000 and st.own_products.is_empty() and st.active_patent_royalties.is_empty(), "IP: full buyout funded by the buyer transfers inventory and closes royalties")

	var manual := _lab(data)
	manual.own_products = [{"id": 72, "name": "手动授权", "category_id": 0, "weighted_score": 85, "base_price": 1000}]
	manual.rivals = [manual.rivals[0]]
	buyer = manual.rivals[0]
	buyer.cash = 1000000
	var deal := OperationsSim.license_out_product_patent(manual, data, 72)
	paid = OperationsSim.settle_monthly_patent_royalties(manual, [])
	check.call(deal.ok and paid == deal.monthly_royalty and buyer.cash == 1000000 - deal.upfront - paid, "IP: manual license pays exactly one upfront fee and one monthly royalty")
	manual = GameState.from_dict(JSON.parse_string(JSON.stringify(manual.to_dict())))
	manual.turn_index += 3
	check.call(not OperationsSim.license_out_product_patent(manual, data, 72).ok and manual.active_patent_royalties.size() == 1, "IP: manual license cannot reuse the same loaded buyer after cooldown")
	manual.acquired_rival_ids[str(int(buyer.id))] = true
	check.call(OperationsSim.settle_monthly_patent_royalties(manual, []) == 0 and manual.active_patent_royalties.is_empty(), "IP: acquired payer is not charged again")
