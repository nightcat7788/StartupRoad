extends RefCounted


static func run(data: DataLoader, check: Callable) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "夜校", 4205)
	# 无高管、没有在售产品也能收到第一封邀请，且不占现有剧情的强制弹窗。
	TurnEngine.advance_month(st, data)
	check.call(BusinessStories.view(st, data).is_empty(), "Stories: first two months stay quiet")
	TurnEngine.advance_month(st, data)
	var snapshot := st.to_dict()
	var letter := BusinessStories.view(st, data)
	check.call(letter.get("id") == "school_2" and letter.options.size() == 3, "Stories: optional letter in month three, even without executives")
	if letter.is_empty():
		return
	check.call(snapshot == st.to_dict(), "Stories: viewing the offer does not change its terms or roll a result")
	var skipped := GameState.from_dict(snapshot)
	var cash := skipped.cash
	var ledger := skipped.month_ledger.duplicate()
	var pending := skipped.pending_npc_event.duplicate(true)
	skipped.turn_index += 3
	BusinessStories.step(skipped, data, [])
	check.call(BusinessStories.view(skipped, data).is_empty() and not BusinessStories.choose(skipped, data, letter.id, "bid").ok, "Stories: unhandled letters expire and reject stale taps")
	check.call(skipped.cash == cash and skipped.month_ledger == ledger and skipped.pending_npc_event == pending, "Stories: ignoring is free and preserves other events")
	var poor := GameState.from_dict(snapshot)
	poor.cash = 0
	check.call(not BusinessStories.choose(poor, data, letter.id, "bid").ok and poor.month_ledger == ledger, "Stories: no unfunded promises")
	check.call(BusinessStories.choose(poor, data, letter.id, "pass").ok and poor.cash == 0 and BusinessStories.view(poor, data).is_empty(), "Stories: free decline")
	check.call(not BusinessStories.choose(st, data, letter.id, "fake").ok and st.cash == cash, "Stories: reject invalid choices")
	check.call(BusinessStories.choose(st, data, letter.id, "bid").ok and st.cash == cash - 2000 and st.month_ledger.operating_expense == 2000, "Stories: expense booked once")
	check.call(not BusinessStories.choose(st, data, letter.id, "alt").ok and st.cash == cash - 2000 and BusinessStories.view(st, data).options.is_empty(), "Stories: cannot double spend or revise an accepted offer")
	for field in ["due", "baseline"]:
		var damaged := GameState.from_dict(st.to_dict())
		damaged.executive_office.story[field] = null
		damaged.turn_index += 2
		BusinessStories.step(damaged, data, [])
		check.call(BusinessStories.view(damaged, data).is_empty() and damaged.cash == st.cash, "Stories: malformed saved %s cannot issue a bonus" % field)
	var empty_lab := GameState.from_dict(st.to_dict())
	empty_lab.staff.clear()
	empty_lab.turn_index += 2
	BusinessStories.step(empty_lab, data, [])
	check.call(empty_lab.cash == cash - 2000 and BusinessStories.view(empty_lab, data).text.contains("没有奖金"), "Stories: no engineer, no bonus")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	st.staff.append({"id": 19999, "room": "lab", "name": "夜校讲师", "loyalty": 95, "role": "software", "tech_skill": 72, "biz_skill": 60, "monthly_salary": 500})
	TurnEngine.advance_month(st, data)
	check.call(st.last_month_summary.operating_expense >= 2000 and st.last_month_summary.other_cash_net == 0 and not st.executive_office.story.has("result"), "Stories: waiting for the second month, no unaccounted spending")
	var events := TurnEngine.advance_month(st, data)
	check.call(events.any(func(e): return e.type == "business_story" and e.amount == 4000) and st.last_month_summary.other_cash_net == 0, "Stories: hiring before the deadline changes settlement and balances cash")
	var paid := st.cash
	st = GameState.from_dict(st.to_dict())
	BusinessStories.step(st, data, [])
	check.call(st.cash == paid and st.inbox_messages.any(func(m): return m.tag == "故事回音"), "Stories: single payout and a quiet inbox receipt")

	# 时段开局以实际开局月计时。强制排除上次的夜校，分别覆盖五种生意。
	for kind in ["dealer", "service", "counter", "expo"]:
		var test := GameState.new()
		test.year = 2000
		test.start_year = 2000
		test.turn_index = (test.year - 1984) * 12 + 1
		test.executive_office["story_last"] = "school"
		match kind:
			"dealer": test.distributors.append({"id": "demo", "name": "北站", "last_month_sold": 12, "total_sold": 500})
			"counter": test.agencies.append({"pid": 58, "name": "电脑", "months_left": 8})
			"service": test.own_products.append({"id": 13, "name": "字典", "total_sold": 30, "bug_risk": 11})
			"expo": test.active_projects.append({"id": 4, "name": "日历", "progress": 65.0, "category_id": 0, "version": 2})
		test = GameState.from_dict(JSON.parse_string(JSON.stringify(test.to_dict())))
		BusinessStories.step(test, data, [])
		check.call(BusinessStories.view(test, data).is_empty(), "Stories: scenario age excludes previous decades")
		test.turn_index += 1
		BusinessStories.step(test, data, [])
		var card := BusinessStories.view(test, data)
		check.call(card.get("id", "").begins_with(kind + "_"), "Stories: contextual offer " + kind)
		if card.is_empty():
			continue
		var entered := BusinessStories.choose(test, data, card.id, "alt" if kind == "counter" else "bid")
		test = GameState.from_dict(JSON.parse_string(JSON.stringify(test.to_dict())))
		match kind:
			"dealer": test.distributors[0].total_sold += 26
			"service": test.own_products[0].bug_risk = 0
			"expo":
				test.active_projects.clear()
				test.own_products.append({"id": 9, "name": "日历", "category_id": 0, "version": 2, "source_project_id": 4})
				var replaced := GameState.from_dict(test.to_dict())
				replaced.own_products[0].source_project_id = 5
				replaced.turn_index = int(replaced.executive_office.story.due)
				BusinessStories.step(replaced, data, [])
				check.call(replaced.cash == test.cash, "Stories: a different project with the same version cannot claim an expo bonus")
		test.turn_index = int(test.executive_office.story.due)
		BusinessStories.step(test, data, [])
		var earned: bool = test.agencies[0].get("awareness", 0) == 60.0 if kind == "counter" else test.cash > 100000
		check.call(entered.ok and earned and BusinessStories.view(test, data).options.is_empty(), "Stories: delayed outcome " + kind)
