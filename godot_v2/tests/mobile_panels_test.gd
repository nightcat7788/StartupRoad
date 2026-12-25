extends SceneTree

# Exercise the real modal containers with asymmetric system insets and touch sizing.
const INSETS := Vector4(44, 32, 18, 28)
const TABS := {
	"market": 5, "research": 3, "stocks": 1, "talent": 3,
	"rivalry": 4, "estate": 4, "factory": 1, "report": 6,
	"global_trade": 4,
	"settings": 1, "saves": 1, "newspaper": 1, "inbox": 1,
	"hall_of_fame": 3, "credits": 1, "ending": 1, "exec_brief": 1,
}
var panels: GamePanels
var passed := 0
var failed := 0
var context := ""


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("[MOBILE] ", context, " ", detail)


func _settle() -> void:
	for i in 8:
		await process_frame


# A button below the fold is valid if scrolling can expose it. Check each nested
# scroller separately so a horizontal tab strip cannot hide an oversized parent.
func _reachable(button: BaseButton, card: Control) -> bool:
	var rect := button.get_global_rect()
	var node := button.get_parent_control()
	while node != null and node != card:
		if node is ScrollContainer:
			var scroll := node as ScrollContainer
			var frame := scroll.get_global_rect()
			var h := scroll.get_h_scroll_bar()
			var v := scroll.get_v_scroll_bar()
			if v.visible:
				frame.size.x -= v.size.x
			if h.visible:
				frame.size.y -= h.size.y
			var range_rect := frame
			range_rect.position -= Vector2(scroll.scroll_horizontal, scroll.scroll_vertical)
			if scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				range_rect.size.x += maxf(0.0, h.max_value - h.page)
			if scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				range_rect.size.y += maxf(0.0, v.max_value - v.page)
			if not range_rect.grow(1.0).encloses(rect):
				return false
			rect.position = rect.position.clamp(frame.position, frame.end - rect.size.min(frame.size))
			rect.size = rect.size.min(frame.size)
		elif node.clip_contents and not node.get_global_rect().grow(1).encloses(rect):
			return false
		node = node.get_parent_control()
	return card.get_global_rect().grow(1.0).encloses(rect)


func _inspect(key: String) -> void:
	_check(panels._current_panel == key, "expected %s, got %s" % [key, panels._current_panel])
	var drawer := key == "landmark" or key == "trade_incident"
	var shell := panels._drawer_card if drawer else panels._modal_card
	var scroll := panels._drawer_scroll if drawer else panels._modal_scroll
	var body := panels._drawer_body if drawer else panels._modal_body
	var inset := Vector2(INSETS.x, INSETS.y)
	var safe := Rect2(inset, panels.get_viewport_rect().size - inset - Vector2(INSETS.z, INSETS.w))
	if not drawer:
		safe.size.y -= maxf(0, -panels._modal_center.offset_bottom - INSETS.w)
		var clip := scroll.get_parent_control().get_global_rect()
		_check(clip.grow(1).encloses(scroll.get_global_rect()), "scroller %s clipped by %s" % [scroll.get_global_rect(), clip])
	var card := shell.get_global_rect()
	_check(shell.is_visible_in_tree() and safe.grow(1).encloses(card), "modal %s safe %s" % [card, safe])
	var bar := scroll.get_v_scroll_bar()
	var width := scroll.size.x - (bar.size.x if bar.visible else 0.0)
	_check(body.size.x <= width + 1.0, "content width %.0f available %.0f" % [body.size.x, width])
	_check(scroll.size.y >= 44 and body.get_child_count() > 0, "usable body")
	if not drawer and panels._modal_action_margin.visible:
		var footer := panels._modal_action_host.get_global_rect()
		_check(card.grow(1).encloses(footer) and footer.position.y >= scroll.get_global_rect().end.y - 1.0, "fixed actions %s" % footer)
	for node in shell.find_children("*", "BaseButton", true, false):
		var btn := node as BaseButton
		if not btn.is_visible_in_tree():
			continue
		var caption: String = btn.text.left(18) if btn is Button else str(btn.name)
		_check(_reachable(btn, shell), "clipped %s %s" % [caption, btn.get_global_rect()])
		if not btn.disabled and btn is Button and not UiWidgets._is_touch_exempt(btn, shell):
			_check(btn.size.y >= 44 and btn.size.x >= 44, "target %s %s" % [caption, btn.size])


func _dialogs(layout: Array) -> void:
	var st := panels.state
	var emp: Dictionary = st.staff[0]
	var legend: Dictionary = TalentSim.rival_legends(st, panels.data)[0]
	st.pending_era_event = panels.data.era_events[0].duplicate(true)
	st.pending_npc_event = {
		"kind": "morale_proposal", "staff_id": emp.id, "staff_name": emp.name, "staff_member": emp,
		"title": "团队建言", "dialogue": "举办技术交流会，给新人一点上台的机会。",
		"choices": [
			{"label": "批准团队沙龙", "desc": "全员忠诚提升", "action": "team_salon", "cost": 3000},
			{"label": "口头表彰", "desc": "感谢建议", "action": "encourage_free", "cost": 0},
		],
	}
	for item in [["era_event", -1], ["npc_event", -1], ["staff_chat", emp.id], ["rival_interact", st.rivals[0].id], ["poach_negotiate", legend.id]]:
		context = "%s %s" % [layout, item[0]]
		panels.open_panel(item[0], item[1])
		await _settle()
		_inspect(item[0])
	st.pending_era_event.clear()
	st.pending_npc_event.clear()
	var sample := {"id": 9900, "name": "远山数据平台", "category_id": 1, "weighted_score": 90,
		"dim_names": ["数据处理", "安全性", "易用性"], "dim_scores": [98, 90, 82], "bug_risk": 10}
	var notices := {
		"monthly_gazette": {"edition": st.newspapers[0]},
		"important_notice": {"items": [{"title": "库存告急", "text": "热销品库存不足。", "action_panel": "market", "action_label": "前往卖场"}]},
		"product_launch": {"product_id": sample.id, "product": sample},
	}
	for key in notices:
		context = "%s %s" % [layout, key]
		panels.open_notice_panel(key, notices[key])
		await _settle()
		_inspect(key)


func _run() -> void:
	ThemeFactory.set_touch_mode(true)
	var data := DataLoader.load_all()
	var state := TurnEngine.create_new_game(data, "heir", "中关村国际高科技研究与开发有限公司", 4205, 1, "2010")
	state.cash = 10000000
	for pid in data.catalog_by_pid:
		if MarketSim.sign_agency(state, data, pid, 20).ok:
			break
	state.staff.append({"id": 7811, "name": "欧阳临江", "legendary": true, "role": "software",
		"room": "lab", "loyalty": 90, "monthly_salary": 800, "tech_skill": 85, "biz_skill": 90})
	state.executives["cto"] = 7811
	state.trade_incidents.append({
		"id": "inc_mob_test", "batch_label": "10-02 第 1 批", "title": "鹿特丹口岸查验",
		"desc": "欧盟口岸例行抽检型号认证文件。", "settle_turn": state.turn_index + 3, "default_idx": 0,
		"options": [
			{"label": "补交完整认证文件", "desc": "稳妥放行", "cost": 12000},
			{"label": "申请复核", "desc": "延迟 1 月", "cost": 0},
		],
	})
	TurnEngine.advance_month(state, data)
	_check(not state.agencies.is_empty() and not state.newspapers.is_empty(), "stocked shop and first edition")
	_check(StockSim.is_market_open(state) and RivalrySim.can_acquire_rivals(state), "stock exchange and M&A tab unlocked")
	panels = GamePanels.new()
	panels.theme = ThemeFactory.build_app_theme()
	root.add_child(panels)
	panels.bind(data, state)
	panels.set_safe_insets(INSETS)
	for layout in [[3184, 2232, 1.35], [2400, 1080, 1.25], [2400, 1080, 1.35], [1920, 1080, 1.25], [3184, 2232, 1.0], [2232, 1008, 1.35]]:
		root.size = Vector2i(layout[0], layout[1])
		root.content_scale_factor = layout[2]
		await _settle()
		print("[LAYOUT] ", layout, " logical ", panels.get_viewport_rect().size)
		for key in TABS:
			for tab in TABS[key]:
				context = "%s %s/%d" % [layout, key, tab]
				if key == "rivalry":
					panels._rivalry_tab = tab
				elif key == "global_trade":
					V37PanelRegistry.set_trade_tab(tab)
				panels.open_panel(key, tab)
				await _settle()
				_inspect(key)
		context = "%s landmark" % str(layout)
		panels.open_panel("landmark", 1)
		await _settle()
		_inspect("landmark")
		context = "%s trade_incident" % str(layout)
		panels.open_panel("trade_incident", -1)
		await _settle()
		_inspect("trade_incident")
		await _dialogs(layout)
	for key in ["market", "talent", "settings", "rivalry", "research", "report", "newspaper", "stocks", "factory", "estate", "saves", "exec_brief"]:
		root.size = Vector2i(2232, 1008)
		root.content_scale_factor = 1.35
		await _settle()
		if key == "rivalry":
			panels._rivalry_tab = 0
		panels.open_panel(key, 0)
		await _settle()
		root.size = Vector2i(3184, 2232)
		await _settle()
		context = "unfold " + key
		_inspect(key)
	panels.close_panel(true)
	panels.queue_free()
	await process_frame
	print("MOBILE_PANELS_RESULTS: passed=", passed, " failed=", failed)
	print("[SUITE_COMPLETE]")
	quit(1 if failed else 0)
