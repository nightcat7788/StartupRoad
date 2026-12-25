class_name V37PanelRegistry
extends RefCounted

# v3.7 模块化面板集中分发器：保持满编旧文件 game_panels.gd 仅增 1–3 行转发

static var _trade_tab: int = 0
static var _trade_tab_user_set: bool = false
static var _trade_prod_id: int = -1
static var _trade_node_id: String = "hk_sz"
static var _trade_qty: int = 0


static func reset_view_state() -> void:
	_trade_tab = 0
	_trade_tab_user_set = false
	_trade_prod_id = -1
	_trade_node_id = "hk_sz"
	_trade_qty = 0
	ResearchTechTreeView.reset_view_state()
	HofProgressView.reset_view_state()
	V37DomesticWidgets.reset_view_state()


static func set_trade_tab(tab_idx: int) -> void:
	_trade_tab = clampi(tab_idx, 0, 3)
	_trade_tab_user_set = true


static func is_v37_modal(panel_id: String) -> bool:
	return panel_id == "global_trade"


static func is_v37_drawer(panel_id: String) -> bool:
	return panel_id == "trade_incident"


static func header_info(panel_id: String, state: GameState) -> Dictionary:
	if panel_id == "global_trade":
		var lic: String = GlobalTradeSim.effective_export_license(state) if state != null else ""
		var sub: String = "1984–1993 港深/日韩台反向淘货与批文采购" if (state != null and state.year < 1994) else ("6 节点全合法贸易调度 · %s · 汇率 1 USD ≈ ¥%.2f" % ["自营出口" if lic == "self" else "外贸代理 8%", GlobalTradeSim.usd_cny_rate(state.year if state != null else 1994)])
		return {"title": "全球贸易与跨洋调度台", "sub": sub, "icon": "projects"}
	return {}


static func render_modal(
	panel_id: String,
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_refresh: Callable,
	on_open_panel: Callable
) -> bool:
	if panel_id != "global_trade":
		return false
	if state != null and state.year < 1994 and not _trade_tab_user_set:
		_trade_tab = 2
	elif state != null and state.year >= 1994 and not _trade_tab_user_set and _trade_tab == 2:
		_trade_tab = 0
	GlobalTradePanel.render(
		body, state, data,
		_trade_tab, _trade_prod_id, _trade_node_id, _trade_qty,
		func(t: int) -> void:
			_trade_tab = t
			_trade_tab_user_set = true
			var sc: Node = body.get_parent()
			while sc != null and not (sc is ScrollContainer):
				sc = sc.get_parent()
			if sc is ScrollContainer:
				(sc as ScrollContainer).scroll_vertical = 0
			on_refresh.call(),
		func(pid: int) -> void: _trade_prod_id = pid; _trade_qty = 0; on_refresh.call(),
		func(nid: String) -> void: _trade_node_id = nid; _trade_qty = 0; on_refresh.call(),
		func(q: int) -> void: _trade_qty = maxi(0, q); on_refresh.call(),
		on_notify, on_open_panel
	)
	return true


static func render_drawer(
	panel_id: String,
	body: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	on_notify: Callable,
	on_close: Callable
) -> bool:
	if panel_id != "trade_incident":
		return false
	TradeIncidentDrawer.render(body, state, on_notify, on_close)
	return true
