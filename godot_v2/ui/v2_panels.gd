class_name V2Panels
extends RefCounted

# V2.8 兼容转发门面：100% 保持原签名不变，实现已模块化拆分至独立 Panel 脚本


static func render_stocks(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	selected_stock_id: int,
	on_select: Callable,
	on_action: Callable
) -> void:
	FinancePanel.render_stocks(box, state, data, selected_stock_id, on_select, on_action)


static func render_era_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	EventDialogPanel.render_era_event(box, state, on_choose)


static func render_saves(box: VBoxContainer, state: GameState, on_save_slot: Callable, on_load_slot: Callable, on_retire: Callable) -> void:
	SettingsSavesPanel.render_saves(box, state, on_save_slot, on_load_slot, on_retire)


static func render_settings(
	box: VBoxContainer,
	audio: AudioSynth,
	in_game: bool,
	on_sync_hud: Callable,
	on_replay_intro: Callable,
	on_return_title: Callable,
	on_quit_app: Callable,
	on_open_hof: Callable = Callable(),
	on_open_credits: Callable = Callable(),
	on_open_saves: Callable = Callable()
) -> void:
	SettingsSavesPanel.render_settings(box, audio, in_game, on_sync_hud, on_replay_intro, on_return_title, on_quit_app, on_open_hof, on_open_credits, on_open_saves)


static func render_ending(box: VBoxContainer, state: GameState, data: DataLoader, on_restart: Callable, on_continue: Callable, on_open_hof: Callable = Callable()) -> void:
	SettingsSavesPanel.render_ending(box, state, data, on_restart, on_continue, on_open_hof)


static func render_newspaper(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	issue_idx: int,
	on_select_issue: Callable
) -> void:
	NewspaperPanel.render_newspaper(box, state, data, issue_idx, on_select_issue)


static func render_npc_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	EventDialogPanel.render_npc_event(box, state, on_choose)


static func render_staff_chat(
	box: VBoxContainer,
	state: GameState,
	talent_id: int,
	on_action: Callable
) -> void:
	InteractionPanel.render_staff_chat(box, state, talent_id, on_action)


static func render_rival_interact(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	rival_id: int,
	on_action: Callable
) -> void:
	InteractionPanel.render_rival_interact(box, state, data, rival_id, on_action)


static func render_factory(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	on_goto_map: Callable,
	on_goto_research: Callable = Callable(),
	selected_foundry_id: String = "",
	on_select_foundry: Callable = Callable()
) -> void:
	FinancePanel.render_factory(box, state, data, on_action, on_goto_map, on_goto_research, selected_foundry_id, on_select_foundry)


static func render_product_launch(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	payload: Dictionary,
	on_action: Callable,
	on_open_panel: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	EventDialogPanel.render_product_launch(box, state, data, payload, on_action, on_open_panel, on_continue, remaining_count)


static func render_important_notice(
	box: VBoxContainer,
	state: GameState,
	payload: Dictionary,
	on_open_panel: Callable,
	on_goto_map: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	EventDialogPanel.render_important_notice(box, state, payload, on_open_panel, on_goto_map, on_continue, remaining_count)


static func render_monthly_gazette(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	payload: Dictionary,
	on_open_panel: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	NewspaperPanel.render_monthly_gazette(box, state, data, payload, on_open_panel, on_continue, remaining_count)


static func render_poach_negotiate(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	talent_id: int,
	target_room: String,
	on_select_room: Callable,
	on_action: Callable,
	on_back: Callable
) -> void:
	InteractionPanel.render_poach_negotiate(box, state, data, talent_id, target_room, on_select_room, on_action, on_back)


const _InboxPanel = preload("res://ui/panels/inbox_panel.gd")


static func reset_inbox_view_state() -> void:
	_InboxPanel.reset_view_state()


static func render_inbox(box: VBoxContainer, state: GameState, on_refresh: Callable, on_changed: Callable = Callable(), on_open_panel: Callable = Callable()) -> void:
	_InboxPanel.render(box, state, on_refresh, on_changed, on_open_panel)


static func compute_modal_context_summary(panel_id: String, state: GameState, data: DataLoader) -> String:
	if state == null or data == null:
		return ""
	match panel_id:
		"market":
			var cap_m: int = EstateSim.total_store_capacity(state)
			var max_ag_m: int = int(EstateSim.agency_slot_breakdown(state).get("total", 4))
			var pips: String = ""
			var show_p: int = mini(max_ag_m, 9)
			var lit_p: int = int(round(float(state.agencies.size()) * float(show_p) / float(maxi(1, max_ag_m))))
			for pi in range(show_p):
				pips += "●" if pi < lit_p else "○"
			return "月吞吐 %d台 · 代理柜位 %d/%d %s" % [cap_m, state.agencies.size(), max_ag_m, pips]
		"research":
			var lab_n: int = 0
			for emp in state.staff:
				if String((emp as Dictionary).get("room", "")) == "lab":
					lab_n += 1
			return "研发团队 %d人 · 并行项目 %d/%d" % [lab_n, state.active_projects.size(), EstateSim.max_rd_projects(state)]
		"talent":
			return "工位占用 %d/%d · 月薪总计 %s" % [state.staff.size(), EstateSim.total_staff_capacity(state), ThemeFactory.fmt_compact_money(TalentSim.total_monthly_payroll(state))]
		"stocks":
			return "可用现金 %s · 持仓市值 %s" % [ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.fmt_compact_money(state.stock_portfolio_value())]
		"estate":
			var vac_o: int = 0
			for lm_x in data.landmarks:
				if EstateSim.is_vacant_plot(lm_x) and EstateSim.is_landmark_open(lm_x, state.year) and EstateSim.get_site_by_landmark(state, int(lm_x["id"])).is_empty():
					vac_o += 1
			return "名下据点 %d处 · 当前可拍空地 %d处" % [state.owned_sites.size(), vac_o]
		"factory":
			return "自有基地 %d座 · 共享外协池 %d台/月" % [EstateSim.sites_by_role(state, "factory").size(), FactorySim.shared_outsource_pool_cap(state)]
		"report":
			var rk_d: Dictionary = RivalAiSim.company_rankings(state, data)
			return "企业估值 %s · 第 %d/%d 名" % [ThemeFactory.fmt_compact_money(int(rk_d.get("player_value", 0))), int(rk_d.get("player_rank", 1)), int(rk_d.get("total", 9))]
		"rivalry":
			return "法务防火墙：%s · 声望 %d" % ["已开启 ✓" if state.legal_shield_active else "未开启", state.reputation]
		"inbox":
			return "已存档 %d 条重要消息" % state.inbox_messages.size()
	return ""
