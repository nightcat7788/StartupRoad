extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	var sim = Sim.new()
	sim.new_game()
	assert(sim.state.next_business_event_month == 6)
	assert(sim.business_event_countdown() == 6)
	for month_index in range(5):
		assert(sim.advance_month().ok)
		assert(sim.state.pending_event.is_empty())
	assert(sim.state.months == 5)
	assert(sim.advance_month().ok)
	assert(sim.state.months == 6)
	assert(sim.state.pending_event.kind == "business")
	assert(sim.state.pending_event.id == "supplier_shortage")
	assert(sim.state.business_event_seq == 1)
	assert(sim.state.next_business_event_month == 18)
	assert(sim.business_event_countdown() == 12)
	assert(sim.state.seen_events.is_empty())
	var blocked_months: int = sim.state.months
	assert(not sim.advance_month().ok)
	assert(sim.state.months == blocked_months)
	assert(not sim.resolve_event("missing").ok)
	assert(sim.state.pending_event.id == "supplier_shortage")
	var cash_before: int = sim.state.cash
	var ability_before: int = sim.state.ability
	var morale_before: int = sim.state.morale
	assert(sim.resolve_event("substitute").ok)
	assert(sim.state.pending_event.is_empty())
	assert(sim.state.cash == cash_before)
	assert(sim.state.ability == ability_before + 2)
	assert(sim.state.morale == morale_before - 2)
	assert(sim.state.market_modifier.factor == 0.9)
	assert(sim.state.market_modifier.months == 3)
	assert(sim.state.business_event_history.size() == 1)
	assert(sim.state.business_event_history[0].choice == "substitute")
	assert(sim.state.seen_events.is_empty())
	assert(sim.advance_month().ok)
	assert(sim.state.market_modifier.months == 2)

	var poor = Sim.new()
	poor.new_game()
	for month_index in range(6):
		assert(poor.advance_month().ok)
	poor.state.cash = 100
	assert(not poor.resolve_event("spot").ok)
	assert(poor.state.cash == 100)
	assert(poor.state.pending_event.id == "supplier_shortage")
	assert(poor.state.business_event_history.is_empty())
	assert(poor.resolve_event("substitute").ok)

	var sequence = Sim.new()
	sequence.new_game()
	var triggered: Array[String] = []
	var selected_choices: Array[String] = []
	for month_index in range(18):
		assert(sequence.advance_month().ok)
		if not sequence.state.pending_event.is_empty():
			var choice_id: String = sequence.state.pending_event.choices[1].id
			if sequence.state.pending_event.kind == "business":
				triggered.append(sequence.state.pending_event.id)
				selected_choices.append(choice_id)
			assert(sequence.resolve_event(choice_id).ok)
	assert(triggered.size() == 2)
	assert(triggered[0] == "supplier_shortage")
	assert(triggered[1] in ["supplier_shortage", "enterprise_bulk", "engineer_retention"])
	assert(sequence.state.business_event_seq == 2)
	assert(sequence.state.business_event_history.size() == 2)
	assert(sequence.state.business_event_history[0].id == triggered[1])
	assert(sequence.state.business_event_history[1].id == "supplier_shortage")
	var save_path := "res://artifacts/test_business_events.json"
	assert(sequence.save_game(save_path).ok)
	var loaded = Sim.new()
	loaded.new_game()
	assert(loaded.load_game(save_path).ok)
	assert(loaded.state.business_event_seq == 2)
	assert(loaded.state.next_business_event_month == 30)
	assert(loaded.state.business_event_history.size() == 2)
	assert(loaded.state.business_event_history[0].choice == selected_choices[1])
	DirAccess.remove_absolute(save_path)

	var supply = Sim.new()
	supply.new_game()
	assert(supply.start_research("hardware").ok)
	supply.state.research.progress = 100
	assert(supply.release_product("供应联动电脑").ok)
	supply.state.pending_event = supply.Content.business_events()[0].duplicate(true)
	supply.state.pending_event["kind"] = "business"
	var supply_cash: int = supply.state.cash
	assert(supply.resolve_event("spot").ok)
	assert(supply.state.cash == supply_cash - 6000)
	assert(supply.state.supply_contract.type == "hardware")
	assert(supply.state.supply_contract.months == 3)
	assert(supply.state.supply_contract.factor == 1.15)
	assert(supply.state.supply_contract.cooldown == 3)
	assert(supply.effective_supply_factor("hardware") == 1.15)
	assert(supply.production_quote(supply.state.products[0]).supply_factor == 1.15)

	var empty_risk = Sim.new()
	empty_risk.new_game()
	empty_risk.state.business_event_seq = 1
	var empty_weights: Dictionary = empty_risk.business_event_weights()
	assert(not empty_weights.has("quality_crisis"))
	assert(not empty_weights.has("customer_data"))
	assert(empty_weights.has("supplier_shortage"))

	var risk = Sim.new()
	risk.new_game()
	risk.state.business_event_seq = 3
	assert(risk.start_research("hardware").ok)
	risk.state.research.progress = 100
	assert(risk.release_product("风险权重电脑").ok)
	risk.state.products[0].quality = 60
	risk.state.products[0].sold = 4
	risk.state.products[0].recall_required = true
	risk.customer_info("风险客户").trust = 50
	var risk_weights: Dictionary = risk.business_event_weights()
	assert(risk_weights.quality_crisis == 8.0)
	assert(risk_weights.quality_crisis > risk_weights.supplier_shortage)
	assert(risk_weights.quality_crisis > risk_weights.enterprise_bulk)
	assert(risk_weights.customer_data > 0.0)
	assert(risk.next_business_event_hint() == "售后投诉集中爆发")
	var first_selection: Dictionary = risk.select_business_event()
	var second_selection: Dictionary = risk.select_business_event()
	assert(first_selection.id == second_selection.id)
	assert(risk_weights.has(first_selection.id))
	risk.state.business_event_history.push_front({"id": "quality_crisis"})
	var discounted_weights: Dictionary = risk.business_event_weights()
	assert(discounted_weights.quality_crisis == 2.8)
	assert(discounted_weights.quality_crisis < risk_weights.quality_crisis)
	assert(risk.next_business_event_hint() == "企业集中采购窗口")
	risk.state.months = 6
	risk.state.next_business_event_month = 6
	risk.check_business_event()
	assert(not risk.state.pending_event.is_empty())
	assert(discounted_weights.has(risk.state.pending_event.id))
	assert(risk.state.pending_event.weight > 0.0)
	assert(risk.state.business_event_seq == 4)

	var relations = Sim.new()
	relations.new_game()
	relations.customer_info("联动客户").trust = 50
	relations.state.pending_event = relations.Content.business_events()[3].duplicate(true)
	relations.state.pending_event["kind"] = "business"
	var relations_cash: int = relations.state.cash
	assert(relations.resolve_event("compensate").ok)
	assert(relations.state.cash == relations_cash - 8000)
	assert(relations.customer_info("联动客户").trust == 55)

	var linked = Sim.new()
	linked.new_game()
	assert(linked.start_research("hardware").ok)
	linked.state.research.progress = 100
	assert(linked.release_product("召回联动电脑").ok)
	var linked_product: Dictionary = linked.state.products[0]
	linked_product.quality = 70
	linked_product.sold = 10
	linked_product.inventory = 40
	linked_product.recall_required = true
	linked.customer_info("召回客户").trust = 50
	var recall_cost: int = linked.quality_control_info(linked_product).recall_cost
	var linked_cash: int = linked.state.cash
	linked.state.pending_event = linked.Content.business_events()[4].duplicate(true)
	linked.state.pending_event["kind"] = "business"
	assert(linked.resolve_event("recall").ok)
	assert(linked.state.cash == linked_cash - recall_cost)
	assert(not linked_product.recall_required)
	assert(linked_product.quality == 77)
	assert(linked_product.inventory == 30)
	assert(linked.customer_info("召回客户").trust == 54)
	assert(linked.state.business_event_history[0].recalls == 1)
	var linked_review: Dictionary = linked.business_event_review()
	assert(linked_review.total == 1)
	assert(linked_review.yearEvents == 1)
	assert(linked_review.totalRecalls == 1)
	assert(linked_review.yearRecalls == 1)
	assert(linked_review.mostCommon == "售后投诉集中爆发")
	assert(linked_review.mostCommonCount == 1)
	assert(linked_review.recent[0].choice_name == "执行全面召回")
	var linked_annual: Array[Dictionary] = linked.business_event_annual_stats()
	assert(linked_annual.size() == 1)
	assert(linked_annual[0].year == linked.state.year)
	assert(linked_annual[0].events == 1)
	assert(linked_annual[0].recalls == 1)
	assert(linked_annual[0].qualityCrises == 1)
	assert(linked_annual[0].dataIncidents == 0)

	var patch = Sim.new()
	patch.new_game()
	assert(patch.start_research("software").ok)
	patch.state.research.progress = 100
	assert(patch.release_product("补丁联动系统").ok)
	var patch_product: Dictionary = patch.state.products[0]
	patch_product.quality = 60
	patch_product.recall_required = true
	patch.customer_info("补丁客户").trust = 50
	patch.state.cash = 3000
	patch.state.pending_event = patch.Content.business_events()[4].duplicate(true)
	patch.state.pending_event["kind"] = "business"
	assert(not patch.resolve_event("recall").ok)
	assert(patch.state.cash == 3000)
	assert(patch_product.quality == 60)
	assert(patch_product.recall_required)
	assert(patch.customer_info("补丁客户").trust == 50)
	assert(patch.state.business_event_history.is_empty())
	assert(patch.resolve_event("patch").ok)
	assert(patch.state.cash == 0)
	assert(patch_product.quality == 61)
	assert(patch_product.recall_required)
	assert(patch.customer_info("补丁客户").trust == 47)
	assert(patch.state.market_modifier.factor == 0.9)

	var era = Sim.new()
	era.new_game()
	era.state.year = 1985
	era.state.month = 3
	era.check_scheduled_event()
	assert(era.state.pending_event.kind == "era")
	assert(era.resolve_event("steady").ok)
	assert(era.state.seen_events == ["street_1985"])
	assert(era.state.business_event_history.is_empty())

	var legacy = Sim.new()
	legacy.new_game()
	for key in ["business_event_seq", "next_business_event_month", "business_event_history"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.business_event_seq == 0)
	assert(legacy.state.next_business_event_month == 6)
	assert(legacy.state.business_event_history.is_empty())
	assert(legacy.business_event_countdown() == 6)
	var empty_review: Dictionary = legacy.business_event_review()
	assert(empty_review.total == 0)
	assert(empty_review.yearEvents == 0)
	assert(empty_review.totalRecalls == 0)
	assert(empty_review.mostCommon == "暂无")
	assert(legacy.business_event_annual_stats().is_empty())
	legacy.state.business_event_history = [{
		"date": "1984 年 07 月", "id": "customer_data", "title": "客户数据意外丢失",
		"choice": "minimize", "choice_name": "尽量降低披露影响"
	}]
	var legacy_review: Dictionary = legacy.business_event_review()
	assert(legacy_review.total == 1)
	assert(legacy_review.yearEvents == 1)
	assert(legacy_review.totalRecalls == 0)
	var legacy_annual: Array[Dictionary] = legacy.business_event_annual_stats()
	assert(legacy_annual.size() == 1)
	assert(legacy_annual[0].year == 1984)
	assert(legacy_annual[0].events == 1)
	assert(legacy_annual[0].dataIncidents == 1)

	print("BUSINESS EVENT PASS · schedule / eligibility / risk weights / repeat damping / deterministic weighted choice / cash guard / supply link / trust link / atomic recall / decision review / annual risk stats / legacy date fallback / save-load / era isolation / migration")
	quit(0)
