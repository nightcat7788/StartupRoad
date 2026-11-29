extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	var results: Array[Dictionary] = []
	for route in ["projects", "software", "hardware", "mixed"]:
		results.append(run_route(route))
	var survivors := 0
	var max_lead_ratio := 0.0
	var max_save_chars := 0
	var max_elapsed_ms := 0
	var failures: Array[String] = []
	for result in results:
		if result.reached_2027 and not result.game_over:
			survivors += 1
		if not result.failed_action.is_empty():
			failures.append(result.route + " 月结失败：" + result.failed_action)
		if result.min_cash < 0:
			failures.append(result.route + " 出现负现金")
		if result.reached_2027 and (result.annual_reports != 43 or result.events != 7):
			failures.append(result.route + " 年度或事件内容未完整结算")
		max_lead_ratio = max(max_lead_ratio, float(result.final_cash) / max(1, result.strongest_rival_asset))
		max_save_chars = max(max_save_chars, result.save_chars)
		max_elapsed_ms = max(max_elapsed_ms, result.elapsed_ms)
	if survivors < 3: failures.append("存活路线不足 3 条")
	if max_lead_ratio > 4.0: failures.append("玩家领先 NPC 超过 4 倍")
	if max_save_chars > 250000: failures.append("长局存档超过 250 KB")
	if max_elapsed_ms > 5000: failures.append("单路线长局耗时超过 5 秒")
	var report := {
		"months_per_route": 516, "survivors": survivors, "routes": results,
		"guardrails": {"max_lead_ratio": max_lead_ratio, "max_save_chars": max_save_chars, "max_elapsed_ms": max_elapsed_ms, "failures": failures}
	}
	var file := FileAccess.open("res://artifacts/long-run-balance.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report, "  "))
		file.close()
	print("LONG RUN BALANCE\n" + JSON.stringify(report, "  "))
	if not failures.is_empty():
		push_error("长局护栏失败：" + "；".join(failures))
		quit(1)
		return
	quit()

func run_route(route: String) -> Dictionary:
	var sim = Sim.new()
	sim.new_game()
	var min_cash: int = sim.state.cash
	var failed_action := ""
	var started := Time.get_ticks_msec()
	for step in range(516):
		policy(sim, route)
		var result: Dictionary = sim.advance_month()
		if not result.ok and sim.state.pending_event.is_empty():
			failed_action = result.message
			break
		min_cash = min(min_cash, int(sim.state.cash))
		if sim.state.game_over:
			break
	return {
		"route": route,
		"year": sim.state.year,
		"month": sim.state.month,
		"months": sim.state.months,
		"reached_2027": sim.state.year >= 2027,
		"game_over": sim.state.game_over,
		"failed_action": failed_action,
		"final_cash": sim.state.cash,
		"min_cash": min_cash,
		"total_revenue": sim.state.total_revenue,
		"annual_reports": sim.state.annual_reports.size(),
		"orders_completed": sim.state.orders_completed,
		"products": sim.state.products.size(),
		"properties": sim.state.properties.size(),
		"staff": sim.state.staff,
		"ability": sim.state.ability,
		"share": sim.state.share,
		"events": sim.state.seen_events.size(),
		"strongest_rival_asset": strongest_rival_asset(sim),
		"save_chars": JSON.stringify(sim.state).length(),
		"elapsed_ms": Time.get_ticks_msec() - started
	}

func policy(sim, route: String) -> void:
	if not sim.state.pending_event.is_empty():
		for choice in sim.state.pending_event.choices:
			var cash_effect := int(choice.effects.get("cash", 0))
			if sim.state.cash + cash_effect >= 0:
				sim.resolve_event(choice.id)
				break
	if sim.state.annual_goal.is_empty():
		sim.choose_annual_goal("revenue")
	if sim.state.npc_pressure.months > 0 and sim.state.cash > 30000:
		for rival in sim.state.rivals:
			if rival.cooldown == 0:
				sim.counter_rival(rival.id)
				break
	for order in sim.state.orders:
		if order.status != "open":
			continue
		if order.source == "agency":
			var attempts := 0
			while sim.state.agency.inventory < order.qty and attempts < 4:
				if not sim.restock_agency().ok:
					break
				attempts += 1
		else:
			var product: Dictionary = sim.find_product(order.product_id)
			var attempts := 0
			while not product.is_empty() and product.inventory < order.qty and attempts < 4:
				if not sim.produce_product(product.id).ok:
					break
				attempts += 1
		sim.deliver_order(order.id)
	if route in ["projects", "mixed"] and sim.state.project.is_empty() and sim.state.cash > 80000:
		sim.start_project("assembly" if sim.state.months < 60 else "network")
	if route in ["software", "hardware", "mixed"]:
		var target_products := 2 if route == "mixed" else 1
		if sim.state.research.is_empty() and sim.state.products.size() < target_products and sim.state.cash > 90000:
			var product_type: String = route if route in ["software", "hardware"] else ("software" if sim.state.products.is_empty() else "hardware")
			sim.start_research(product_type)
		if not sim.state.research.is_empty() and sim.state.research.progress >= 100:
			sim.release_product()
		for product in sim.state.products:
			var threshold := 220 if product.type != "hardware" else 60
			if product.inventory < threshold and sim.state.cash > 50000:
				sim.produce_product(product.id)
			if product.age_months >= 30 and product.update_cooldown == 0 and sim.state.cash > 150000:
				sim.update_product(product.id)
	if route == "mixed":
		if not sim.state.agency.signed and sim.state.cash > 100000:
			sim.sign_agency()
		if sim.state.agency.signed and sim.state.agency.inventory < 60 and sim.state.cash > 40000:
			sim.restock_agency()
		if sim.state.staff < 4 and sim.state.cash > 100000:
			sim.hire()
		if sim.state.staff >= sim.office_capacity() and sim.state.cash > 250000:
			sim.upgrade_office()
		if sim.state.properties.is_empty() and sim.state.cash > 400000:
			sim.buy_property("shop")
		if sim.state.properties.size() == 1 and sim.state.cash > 800000:
			sim.buy_property("office_floor")
		for property in sim.state.properties:
			if property.condition < 60 and sim.state.cash > 50000:
				sim.maintain_property(property.id)

func strongest_rival_asset(sim) -> int:
	var result := 0
	for rival in sim.state.rivals:
		result = max(result, int(rival.asset))
	return result
