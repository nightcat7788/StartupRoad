class_name RivalryPanel
extends RefCounted

static var _selected_rival_id: int = -1


static func reset_view_state() -> void:
	_selected_rival_id = -1

# 商业情报 (SPY)、法务外交 (LAW) 与战略并购 (M&A) 商战中心面板


static func _rival_by_id(state: GameState, rvid: int) -> Dictionary:
	for rv in state.rivals:
		if int(rv.get("id", -1)) == rvid:
			return rv
	return {}


static func _rival_business_tags(state: GameState, data: DataLoader, rvid: int) -> PackedStringArray:
	# 主营业务取自该友商真实在售竞品的品类（state.rival_products.rival_id/category_id → data.categories_by_id）；
	# 若尚无在售竞品，则回退其技术焦点赛道（state.rivals.tech_focus，即友商立项偏好的品类 id）。
	var tags: PackedStringArray = PackedStringArray()
	if data == null:
		return tags
	var cat_cnt: Dictionary = {}
	for rp in state.rival_products:
		if int(rp.get("rival_id", -1)) != rvid:
			continue
		var cid: int = int(rp.get("category_id", -1))
		if cid < 0:
			continue
		cat_cnt[cid] = int(cat_cnt.get(cid, 0)) + 1
	var ids: Array = cat_cnt.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return int(cat_cnt.get(a, 0)) > int(cat_cnt.get(b, 0)))
	for cid in ids:
		var cat: Dictionary = data.categories_by_id.get(int(cid), {})
		var nm: String = String(cat.get("name", ""))
		if nm.is_empty():
			continue
		tags.append(nm.split("/")[0].strip_edges())
		if tags.size() >= 2:
			break
	if tags.is_empty():
		var rv: Dictionary = _rival_by_id(state, rvid)
		var tf_cat: Dictionary = data.categories_by_id.get(int(rv.get("tech_focus", -1)), {})
		var tf_nm: String = String(tf_cat.get("name", ""))
		tags.append(tf_nm.split("/")[0].strip_edges() if not tf_nm.is_empty() else "综合科技")
	return tags


static func _make_business_pill(state: GameState, data: DataLoader, rvid: int) -> PanelContainer:
	# 设计稿 #07 主营业务胶囊
	var tags: PackedStringArray = _rival_business_tags(state, data, rvid)
	var txt: String = "主营 · " + (" / ".join(tags) if not tags.is_empty() else "综合科技")
	var pill: PanelContainer = UiWidgets.make_badge(txt, ThemeFactory.COL_SURFACE_SAGE, ThemeFactory.COL_PRIMARY)
	var lbl: Label = pill.get_child(0) as Label
	if lbl != null:
		lbl.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	return pill


static func _make_style_pill(state: GameState, rvid: int) -> PanelContainer:
	var rv: Dictionary = _rival_by_id(state, rvid)
	var pill: PanelContainer = UiWidgets.make_badge(String(rv.get("style", "稳健型")), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB)
	pill.tooltip_text = String(RivalAiSim.strategy_for(rv).hint)
	var lbl: Label = pill.get_child(0) as Label
	if lbl != null:
		lbl.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	return pill


static func _make_relation_spectrum_row(rel: int) -> Control:
	# 设计稿 #07 关系光谱行：只读刻度条（-100 敌对 → 0 中立 → +100 盟友）。
	# 数值不重复标注：外交卡与并购卡的标题行已带「关系 ±N」，再挂一枚数值标签只会把卡片最小宽度
	# 撑到超出模态框（双列网格被拉宽、右列被裁边）。
	return UiWidgets.RelationSpectrumBar.new(rel)


static func ma_cash_risk_info(state: GameState, price: int, data: DataLoader = null) -> Dictionary:
	var monthly_fixed: int = TurnEngine.estimate_monthly_fixed_cost(state, data)
	var remaining: int = state.cash - maxi(0, price)
	var spend_ratio: float = float(maxi(0, price)) / float(maxi(1, state.cash))
	var remaining_ratio: float = float(maxi(0, remaining)) / float(maxi(1, state.cash))
	var risky: bool = state.cash <= 0 or spend_ratio > 0.40 or remaining < monthly_fixed * 6
	return {
		"remaining": remaining,
		"remaining_ratio": remaining_ratio,
		"monthly_fixed": monthly_fixed,
		"risky": risky,
	}


static func render(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	on_visit_rival: Callable = Callable(),
	rivalry_tab: int = 0,
	on_tab: Callable = Callable()
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 3571 + state.spy_ops_done * 97 + state.lawsuits_won * 53

	var law_open: bool = ProgressionSim.is_unlocked(state, "espionage_law")
	var ma_open: bool = RivalrySim.can_acquire_rivals(state)
	var eff_tab: int = 0 if (rivalry_tab == 2 and not ma_open) else rivalry_tab
	var active_rvs: Array = RivalAiSim.active_rivals(state)
	var active_rv_cnt: int = active_rvs.size()
	var ma_done: int = state.ma_deals_done

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	if law_open:
		krow.add_child(UiWidgets.make_kpi_tile("法务防火墙", "已开启 (防窃密)" if state.legal_shield_active else "未开启", ThemeFactory.COL_GREEN_DARK if state.legal_shield_active else ThemeFactory.COL_MUTED))
		krow.add_child(UiWidgets.make_kpi_tile("待处理诉讼", "%d 起案件" % state.active_lawsuits.size(), ThemeFactory.COL_RED_DARK if not state.active_lawsuits.is_empty() else ThemeFactory.COL_TEXT))
	krow.add_child(UiWidgets.make_kpi_tile("累计情报行动", "%d 次" % state.spy_ops_done, ThemeFactory.COL_PURPLE))
	var rv_kpi_val: String = ("%d 家 · 已并购 %d" % [active_rv_cnt, ma_done]) if ma_done > 0 else ("%d 家" % active_rv_cnt)
	krow.add_child(UiWidgets.make_kpi_tile("活跃中关村友商", rv_kpi_val, ThemeFactory.COL_AMBER_HOVER))
	var race := state.channel_race
	if not race.is_empty() and not state.acquired_rival_ids.has(str(race.rival_id)):
		var summary := "渠道争夺 · %s发起%s，你已夺冠 %d/%d 季。可在卖场 → 下游分销渠道调整选品。" % [
			race.rival_name, RivalAiSim.CHANNEL_ROUNDS[int(race.focus)].name, race.titles, race.completed]
		if race.has("last_profit"):
			summary += " 上次交锋，%s批发 %d 件，获利 %s。" % [race.last_rival, race.last_volume, ThemeFactory.fmt_compact_money(int(race.last_profit))]
			if int(race.get("last_spent", 0)) > 0:
				summary += " 投入 %s 扩仓，新仓下月启用。" % ThemeFactory.fmt_compact_money(int(race.last_spent))
			elif int(race.get("last_warehouse", 0)) > 0:
				summary += " 当前仓配能力 +%.1f%%。" % (100.0 * RivalAiSim.warehouse_bonus(state.year, int(race.last_warehouse)))
		var secondary: Dictionary = race.get("last_secondary", {})
		if not secondary.is_empty():
			summary += " %s在区域渠道售出 %d 件，获利 %s。" % [secondary.name, secondary.volume, ThemeFactory.fmt_compact_money(int(secondary.profit))]
			if int(secondary.get("spent", 0)) > 0:
				summary += " 本月扩仓支出 %s。" % ThemeFactory.fmt_compact_money(int(secondary.spent))
		var line := UiWidgets.make_label(summary, ThemeFactory.FONT_META, ThemeFactory.COL_PRIMARY_HOVER, true)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(line)

	# P0 核心宿敌动态锁定带（2-3 家同赛道重点对手：性格标签 + 资金/关系 + 一键直达掌门谈判）
	var nemeses_top: Array = RivalAiSim.get_nemeses(state, data)
	if not nemeses_top.is_empty():
		var nem_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED_DARK, ThemeFactory.COL_SURFACE_WARM)
		box.add_child(nem_card)
		var nem_v: VBoxContainer = VBoxContainer.new()
		nem_v.add_theme_constant_override("separation", 5)
		nem_card.add_child(nem_v)
		nem_v.add_child(UiWidgets.make_label("★ 当前核心宿敌（%d 家 · 已击败 %d 家 · 并购或 2× 净资产甩开可获声望 +4 并递补）" % [
			nemeses_top.size(), state.defeated_nemesis_ids.size()
		], 12, ThemeFactory.COL_RED_DARK, true))
		var nem_row: HBoxContainer = HBoxContainer.new()
		nem_row.add_theme_constant_override("separation", 8)
		nem_v.add_child(nem_row)
		for n_raw in nemeses_top:
			var nd: Dictionary = n_raw as Dictionary
			var nid_c: int = int(nd.get("id", -1))
			var arch_c: Dictionary = nd.get("archetype", {}) as Dictionary
			var n_btn: Button = Button.new()
			n_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n_btn.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(32.0))
			n_btn.add_theme_font_size_override("font_size", 11)
			n_btn.text = "★ %s · %s (%s)" % [
				String(nd.get("name", "")),
				String(arch_c.get("label", "劲敌")),
				ThemeFactory.fmt_compact_money(int(nd.get("cash", 0))),
			]
			n_btn.tooltip_text = "【%s · %s】%s · 点击直接聚焦谈判" % [
				String(nd.get("name", "")), String(arch_c.get("label", "劲敌")), String(arch_c.get("desc", ""))
			]
			ThemeFactory.style_ghost_button(n_btn, ThemeFactory.COL_RED_DARK, 7)
			UiWidgets.attach_button_juice(n_btn)
			var nid_cap: int = nid_c
			n_btn.pressed.connect(func() -> void:
				_selected_rival_id = nid_cap
				if on_visit_rival.is_valid():
					on_visit_rival.call(nid_cap)
				else:
					on_action.call({"ok": true, "msg": ""}, "click")
			)
			nem_row.add_child(n_btn)

	# v3.1 友商定向价格战应急反制条（仅激活时展示，平常 0 占地）
	if not state.rival_price_war.is_empty() and int(state.rival_price_war.get("months_left", 0)) > 0:
		var pw_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED_SOFT)
		box.add_child(pw_card)
		var pw_h: HBoxContainer = HBoxContainer.new()
		pw_h.add_theme_constant_override("separation", 8)
		pw_card.add_child(pw_h)
		var pw_cost: int = maxi(12000, int(round(16000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000)
		var pw_lbl: Label = UiWidgets.make_label("⚡ 价格战警戒：【%s】正针对【%s】补贴狙击（剩 %d 月 · 品类需求 -14%%）" % [
			String(state.rival_price_war.get("rival_name", "友商")), String(state.rival_price_war.get("product_name", "主力产品")), int(state.rival_price_war.get("months_left", 1))
		], 12, ThemeFactory.COL_RED_DARK, true)
		pw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pw_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pw_h.add_child(pw_lbl)
		var b_pw_brand: Button = Button.new()
		b_pw_brand.text = "品牌护城河反击 (%s)" % ThemeFactory.fmt_compact_money(pw_cost)
		b_pw_brand.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_pw_brand, "gold", 6)
		UiWidgets.apply_affordability(b_pw_brand, state.cash, pw_cost)
		b_pw_brand.pressed.connect(func() -> void: on_action.call(RivalrySim.counter_price_war(state, "brand"), "fanfare"))
		pw_h.add_child(b_pw_brand)
		var b_pw_match: Button = Button.new()
		b_pw_match.text = "让利硬刚 (¥0)"
		b_pw_match.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_pw_match, "danger", 6)
		b_pw_match.pressed.connect(func() -> void: on_action.call(RivalrySim.counter_price_war(state, "match"), "click"))
		pw_h.add_child(b_pw_match)

	# v3.1 并购整合期进度提示条（仅激活时展示）
	var integrations := RivalrySim.ma_integrations(state)
	if not integrations.is_empty():
		var aggressive_count := integrations.filter(func(deal: Dictionary) -> bool: return deal.get("mode", "steady") == "aggressive").size()
		var mi_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER_HOVER if aggressive_count > 0 else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_SOFT)
		box.add_child(mi_card)
		var capacity := RivalrySim.ma_capacity(state)
		var mi_txt := "整合中 %d 笔 · " % integrations.size()
		mi_txt += ("%d 个月后可再签约。" % capacity.wait) if capacity.wait > 0 else "还可以签约 1 家。"
		if aggressive_count > 0:
			mi_txt += " 激进吸收 %d 笔，本月全员忠诚 -%d。" % [aggressive_count, aggressive_count * 2]
		if integrations.size() > aggressive_count:
			mi_txt += " 平稳融合 %d 笔，每笔完成时全员忠诚 +4、声望 +2。" % (integrations.size() - aggressive_count)
		var fees := 0
		for deal in integrations:
			fees += int(deal.get("integration_fee", 0))
		if fees > 0:
			mi_txt += " 本月整合费 %s。" % ThemeFactory.fmt_compact_money(fees)
		var mi_label := UiWidgets.make_label(mi_txt, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
		mi_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mi_card.add_child(mi_label)

	# 顶部页签分流胶囊（仅展示已解锁模块：情报商战 / 外交法务 / 已解锁时展示战略并购 M&A）
	var tabs_r: Array = [
		{"id": 0, "label": "商业情报与商战 (SPY)", "accent": ThemeFactory.COL_AMBER_HOVER},
		{"id": 1, "label": ("友商外交与法务 (%d家 · %d案)" % [active_rv_cnt, state.active_lawsuits.size()]) if law_open else ("友商外交 (%d家)" % active_rv_cnt), "accent": ThemeFactory.COL_AMBER_HOVER},
	]
	if ma_open:
		var ma_tab_lbl: String = ("战略并购 M&A (已收%d家)" % ma_done) if ma_done > 0 else "战略并购 (M&A)"
		tabs_r.append({"id": 2, "label": ma_tab_lbl, "accent": ThemeFactory.COL_AMBER_HOVER})
	var ind_sum: Dictionary = IndustrySim.active_summary(state)
	var ind_tab_lbl: String = "标准与洗牌·生态" if state.year >= IndustrySim.ECOSYSTEM_UNLOCK_YEAR else "标准与洗牌"
	if int(ind_sum.get("war_share_pct", -1)) >= 0:
		ind_tab_lbl = "标准与洗牌 (%d%%)" % int(ind_sum["war_share_pct"])
	elif int(ind_sum.get("distressed_count", 0)) > 0:
		ind_tab_lbl = "标准与洗牌 (%d家6折)" % int(ind_sum["distressed_count"])
	elif int(ind_sum.get("ecosystem_level", 0)) > 0 or int(ind_sum.get("overseas_count", 0)) > 0:
		ind_tab_lbl = "标准与洗牌 (Lv%d/%d区)" % [int(ind_sum.get("ecosystem_level", 0)), int(ind_sum.get("overseas_count", 0))]
	elif int(ind_sum.get("standards_active_count", 0)) > 0:
		ind_tab_lbl = "标准与洗牌 (持%d标)" % int(ind_sum["standards_active_count"])
	tabs_r.append({"id": 3, "label": ind_tab_lbl, "accent": ThemeFactory.COL_AMBER_HOVER})
	box.add_child(UiWidgets.make_segmented_tab_bar(tabs_r, eff_tab, func(sel_id: Variant) -> void:
		if on_tab.is_valid():
			on_tab.call(int(sel_id))
	, ThemeFactory.COL_AMBER_HOVER))

	if eff_tab == 0:
		_render_spy_tab(box, state, data, on_action, rng, law_open, on_tab)
		return
	if eff_tab == 2:
		_render_ma_tab(box, state, data, on_action, active_rvs)
		return
	if eff_tab == 3:
		RivalryIndustryView.render(box, state, data, on_tab, ma_open, on_action)
		return
	_render_diplomacy_law_tab(box, state, data, on_action, on_visit_rival, rng, law_open, active_rvs)


static func _render_spy_tab(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	rng: RandomNumberGenerator,
	law_open: bool,
	on_tab: Callable = Callable()
) -> void:
	if not state.active_lawsuits.is_empty():
		var law_alert: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		box.add_child(law_alert)
		var la_hb: HBoxContainer = HBoxContainer.new()
		la_hb.add_theme_constant_override("separation", 10)
		law_alert.add_child(la_hb)
		var la_lbl: Label = UiWidgets.make_label("⚠ 海淀法院待处理诉讼 %d 起 — 请尽快出庭应诉或和解，避免缺席判赔与声望受损！" % state.active_lawsuits.size(), 13, ThemeFactory.COL_RED_DARK, true)
		la_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		la_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		la_hb.add_child(la_lbl)
		var b_go_law: Button = Button.new()
		b_go_law.text = "前往法务应诉 →"
		ThemeFactory.style_role_button(b_go_law, "danger", 7)
		UiWidgets.attach_button_juice(b_go_law)
		b_go_law.pressed.connect(func() -> void:
			if on_tab.is_valid():
				on_tab.call(1)
		)
		la_hb.add_child(b_go_law)

	if law_open:
		var sh_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if state.legal_shield_active else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if state.legal_shield_active else ThemeFactory.COL_SURFACE)
		box.add_child(sh_card)
		var shb: HBoxContainer = HBoxContainer.new()
		shb.add_theme_constant_override("separation", 12)
		sh_card.add_child(shb)
		var sh_fee: int = RivalrySim.current_shield_fee(state)
		var shl: Label = UiWidgets.make_label("企业反间谍与知识产权防火墙（当季月费 %s）：拦截敌对窃密反获赔偿、诉讼胜率 +18%%" % ThemeFactory.fmt_money(sh_fee), 13, ThemeFactory.COL_TEXT, true)
		shl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shb.add_child(shl)
		var b_sh: Button = Button.new()
		b_sh.text = "关闭防火墙" if state.legal_shield_active else "开启防火墙"
		if state.legal_shield_active:
			ThemeFactory.style_ghost_button(b_sh, ThemeFactory.COL_RED_DARK)
		else:
			ThemeFactory.style_accent_button(b_sh, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		b_sh.pressed.connect(func() -> void: on_action.call(RivalrySim.toggle_legal_shield(state), "click"))
		shb.add_child(b_sh)

	# 中后期战略玩法：行业技术标准峰会与生态联盟（1995 年或 IPO 后可见）
	var sm_info: Dictionary = RivalrySim.industry_summit_info(state)
	if bool(sm_info["unlocked"]):
		var sm_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if bool(sm_info["can_host"]) else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_WARNING if bool(sm_info["can_host"]) else ThemeFactory.COL_SURFACE)
		box.add_child(sm_card)
		var sm_hb: HBoxContainer = HBoxContainer.new()
		sm_hb.add_theme_constant_override("separation", 12)
		sm_card.add_child(sm_hb)
		var sm_vb: VBoxContainer = VBoxContainer.new()
		sm_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sm_vb.add_theme_constant_override("separation", 3)
		sm_hb.add_child(sm_vb)
		var sm_hosted: int = int(sm_info["hosted_count"])
		sm_vb.add_child(UiWidgets.make_label("行业技术标准峰会与生态联盟（已主办 %d 届 · 年度战略）" % sm_hosted, 13, ThemeFactory.COL_AMBER_HOVER, true))
		var sm_desc: Label = UiWidgets.make_label("经费 %s（预计回收生态会费 %s）：永久研发 +3%%、全线销量 +2.5%%、3月热销 +20%%、声望 +8、全员忠诚 +6！" % [
			ThemeFactory.fmt_compact_money(int(sm_info["cost"])),
			ThemeFactory.fmt_compact_money(int(sm_info["est_dues"])),
		], 11, ThemeFactory.COL_TEXT_SUB)
		sm_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sm_vb.add_child(sm_desc)
		var b_sm: Button = Button.new()
		b_sm.custom_minimum_size = Vector2(148, 32)
		if bool(sm_info["can_host"]):
			b_sm.text = "主办生态标准峰会"
			ThemeFactory.style_accent_button(b_sm, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
			b_sm.pressed.connect(func() -> void: on_action.call(RivalrySim.host_industry_summit(state), "fanfare"))
		else:
			b_sm.text = String(sm_info["reason"]).left(14)
			b_sm.tooltip_text = String(sm_info["reason"])
			b_sm.disabled = true
			ThemeFactory.style_ghost_button(b_sm, ThemeFactory.COL_MUTED, 8)
		sm_hb.add_child(b_sm)

	var spy_sec_v: VBoxContainer = VBoxContainer.new()
	spy_sec_v.add_theme_constant_override("separation", 6)
	box.add_child(spy_sec_v)
	spy_sec_v.add_child(UiWidgets.make_section_header("商业情报与商战行动（SPY）", "善用市场刺探掌握风口；1987年版权暗战开启后可启用技术逆向与猎头渗透"))
	var ops_row: HBoxContainer = HBoxContainer.new()
	ops_row.add_theme_constant_override("separation", 12)
	spy_sec_v.add_child(ops_row)

	var c_mi: int = RivalrySim.spy_op_cost(state, "market_intel")
	var c_te: int = RivalrySim.spy_op_cost(state, "tech_espionage")
	var c_pi: int = RivalrySim.spy_op_cost(state, "poach_infiltrate")
	var spy_defs: Array = [
		{"id": "market_intel", "title": "市场景气刺探", "cost_val": c_mi, "cost": ThemeFactory.fmt_money(c_mi), "risk": "合法 · 零风险", "desc": "探明下季热门科技赛道，同步拉升相关板块与己方 3 个月渠道销量 +14%。", "btn": "执行市场刺探", "col": ThemeFactory.COL_PRIMARY},
	]
	if law_open:
		spy_defs.append({"id": "tech_espionage", "title": "技术逆向情报", "cost_val": c_te, "cost": ThemeFactory.fmt_money(c_te), "risk": "中风险 · 进度+28%", "desc": "为主力在研项目注入架构参考，进度立刻 +28%（低概率暴露引发声望与诉讼风险）。", "btn": "执行技术刺探", "col": ThemeFactory.COL_PURPLE})
		spy_defs.append({"id": "poach_infiltrate", "title": "友商高管渗透", "cost_val": c_pi, "cost": ThemeFactory.fmt_money(c_pi), "risk": "低风险 · 动心+35/5折", "desc": "私下接洽友商核心高管，直赠 +35% 跳槽动心度、违约金打 5 折、签约把握 +15% 并免声望门槛！", "btn": "执行猎头渗透", "col": ThemeFactory.COL_AMBER_HOVER})
	for sd in spy_defs:
		var sc: PanelContainer = UiWidgets.make_card(sd["col"], ThemeFactory.COL_SURFACE)
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ops_row.add_child(sc)
		var sv: VBoxContainer = VBoxContainer.new()
		sv.add_theme_constant_override("separation", 6)
		sc.add_child(sv)
		var th: HBoxContainer = HBoxContainer.new()
		sv.add_child(th)
		var tl: Label = UiWidgets.make_label(String(sd["title"]), 15, ThemeFactory.COL_TEXT, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tl)
		th.add_child(UiWidgets.make_badge(String(sd["cost"]), ThemeFactory.COL_SURFACE_SOFT, sd["col"]))
		var r_badge: PanelContainer = UiWidgets.make_badge(String(sd["risk"]), (sd["col"] as Color).lightened(0.86), sd["col"])
		r_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sv.add_child(r_badge)
		var dl: Label = UiWidgets.make_label(String(sd["desc"]), 12, ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(dl)
		var sb: Button = Button.new()
		sb.text = String(sd["btn"])
		sb.custom_minimum_size = Vector2(0, 34)
		ThemeFactory.style_role_button(sb, ThemeFactory.button_role_for(sd["col"] as Color))
		var cost_v: int = int(sd["cost_val"])
		UiWidgets.apply_affordability(sb, state.cash, cost_v)
		var op_id: String = String(sd["id"])
		sb.pressed.connect(func() -> void: on_action.call(RivalrySim.run_spy_operation(state, data, op_id, rng), "alert"))
		sv.add_child(sb)

	# 机密情报简报栏（紧接商战行动，收紧上方间距）
	spy_sec_v.add_child(UiWidgets.make_section_header("机密情报简报", "近期情报行动回传与竞争动向摘要"))
	if state.intel_reports.is_empty():
		var emp_i: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		box.add_child(emp_i)
		var emp_i_lbl: Label = UiWidgets.make_label("暂无回传密报。点击上方「执行市场刺探」即可获知下季领涨赛道并激活 3 个月全渠道销量增益。", 12, ThemeFactory.COL_MUTED)
		emp_i_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp_i.add_child(emp_i_lbl)
	else:
		for i in range(mini(4, state.intel_reports.size())):
			var rep: Dictionary = state.intel_reports[i]
			var rc: PanelContainer = PanelContainer.new()
			rc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_WARNING_BORDER, 10, 1, 14, 9, 2))
			box.add_child(rc)
			var rh_i: HBoxContainer = HBoxContainer.new()
			rh_i.add_theme_constant_override("separation", 10)
			rc.add_child(rh_i)
			rh_i.add_child(UiWidgets.make_badge(String(rep["kind"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
			var rl_i: Label = UiWidgets.make_label(String(rep["text"]), 12, ThemeFactory.COL_TEXT)
			rl_i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rl_i.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rh_i.add_child(rl_i)


static func _render_diplomacy_law_tab(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	on_visit_rival: Callable,
	rng: RandomNumberGenerator,
	law_open: bool,
	active_rvs: Array
) -> void:
	if law_open:
		box.add_child(UiWidgets.make_section_header("海淀法院 · 知识产权与商战诉讼（LAW）", "高分自研产品若遭友商山寨可起诉索赔；若收到传票请在期限内应诉"))
		# 对照设计稿 #22：红色「海淀法院知识产权维权」主动维权卡
		# 真实数据源：海淀法院维权立案 = state.active_lawsuits 中 kind="plaintiff" 的案件
		#   （由 RivalrySim.settle_monthly_rivalry 在我方 72 分以上自研产品遭友商抄袭时按每回合 8% 概率立案）
		# 起诉动作走 RivalrySim.resolve_lawsuit 的 plaintiff 分支（同一真实 API，无自造诉讼系统）
		var pl_case: Dictionary = {}
		for lw2 in state.active_lawsuits:
			if String(lw2.get("kind", "")) == "plaintiff":
				pl_case = lw2
				break
		var pl_claim: int = 0
		var pl_est: Dictionary = {}
		var ip_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		box.add_child(ip_card)
		var ipv: VBoxContainer = VBoxContainer.new()
		ipv.add_theme_constant_override("separation", 5)
		ip_card.add_child(ipv)
		ipv.add_child(UiWidgets.make_label("海淀法院知识产权维权", 14, ThemeFactory.COL_RED_DARK, true))
		var ip_best: int = 0
		for op2 in state.own_products:
			ip_best = maxi(ip_best, int(op2.get("weighted_score", 0)))
		if pl_case.is_empty():
			var ip_empty_l: Label = UiWidgets.make_label("当前暂无海淀法院维权立案：需我方 72 分以上自研产品遭友商抄袭后由法院立案，每回合 8% 概率触发（同时在办 ≤2 起）。", 12, ThemeFactory.COL_TEXT_SUB)
			ip_empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ipv.add_child(ip_empty_l)
			var ip_best_l: Label = UiWidgets.make_label("我方最高分自研产品：%d 分%s" % [ip_best, "（未达 72 分立案门槛）" if ip_best < 72 else "（已达标，等待友商侵权线索）"], 12, ThemeFactory.COL_MUTED)
			ip_best_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ipv.add_child(ip_best_l)
		else:
			pl_claim = int(pl_case.get("claim_amount", 50000))
			pl_est = RivalrySim.estimate_lawsuit_outcome(state, pl_claim)
			var pl_op_l: Label = UiWidgets.make_label("对手：%s · 案由：%s" % [String(pl_case.get("opponent", "友商")), String(pl_case.get("reason", "知识产权侵权"))], 12, ThemeFactory.COL_TEXT_SUB)
			pl_op_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ipv.add_child(pl_op_l)
			var pl_cl_l: Label = UiWidgets.make_label("索赔标的 %s · 预估开庭胜率 %d%% · 律师费 %s（应诉期限剩 %d 月）" % [ThemeFactory.fmt_money(pl_claim), int(pl_est.get("win_pct", 0)), ThemeFactory.fmt_compact_money(int(pl_est.get("lawyer_fee", 0))), int(pl_case.get("months_left", 0))], 12, ThemeFactory.COL_RED_DARK, true)
			pl_cl_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ipv.add_child(pl_cl_l)
		var ip_btn_row: HBoxContainer = HBoxContainer.new()
		ip_btn_row.add_theme_constant_override("separation", 8)
		ipv.add_child(ip_btn_row)
		var b_ip: Button = Button.new()
		b_ip.text = "提起维权起诉"
		b_ip.custom_minimum_size = Vector2(140, 34)
		if pl_case.is_empty():
			b_ip.disabled = true
			b_ip.tooltip_text = "暂无海淀法院维权立案：需我方 72 分以上自研产品遭友商抄袭后由法院立案"
			ThemeFactory.style_ghost_button(b_ip, ThemeFactory.COL_MUTED)
		else:
			ThemeFactory.style_accent_button(b_ip, ThemeFactory.COL_RED, ThemeFactory.COL_RED_DARK, Color.WHITE, 8)
			UiWidgets.attach_button_juice(b_ip)
			var pl_id: int = int(pl_case.get("id", -1))
			UiWidgets.apply_affordability(b_ip, state.cash, int(pl_est.get("lawyer_fee", 0)))
			b_ip.pressed.connect(func() -> void:
				var lres: Dictionary = RivalrySim.resolve_lawsuit(state, pl_id, "litigate", rng)
				on_action.call(lres, "fanfare" if bool(lres.get("won", false)) else "alert")
			)
		ip_btn_row.add_child(b_ip)
		if state.active_lawsuits.is_empty():
			var lc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
			box.add_child(lc)
			var lc_empty_l: Label = UiWidgets.make_label("当前无待决法律纠纷。研发出 72 分以上爆款产品后，如遇友商盗版侵权可在此发起维权索赔。", 12, ThemeFactory.COL_MUTED)
			lc_empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lc.add_child(lc_empty_l)
		else:
			for lw in state.active_lawsuits:
				var lwid: int = int(lw["id"])
				var is_pl: bool = String(lw["kind"]) == "plaintiff"
				var lc2: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if is_pl else ThemeFactory.COL_RED, ThemeFactory.COL_AMBER_SOFT if is_pl else ThemeFactory.COL_RED_SOFT)
				box.add_child(lc2)
				var lhb: HBoxContainer = HBoxContainer.new()
				lhb.add_theme_constant_override("separation", 10)
				lc2.add_child(lhb)
				var lvb: VBoxContainer = VBoxContainer.new()
				lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lhb.add_child(lvb)
				var lw_t_l: Label = UiWidgets.make_label("%s · 对手：%s · 标的 %s（剩 %d 月）" % ["维权起诉" if is_pl else "应诉抗辩", String(lw["opponent"]), ThemeFactory.fmt_money(int(lw["claim_amount"])), int(lw["months_left"])], 14, ThemeFactory.COL_TEXT, true)
				lw_t_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				lvb.add_child(lw_t_l)
				var est_law: Dictionary = RivalrySim.estimate_lawsuit_outcome(state, int(lw["claim_amount"]))
				var law_fee: int = int(est_law["lawyer_fee"])
				var settle_amt: int = int(round(float(int(lw["claim_amount"])) * (0.48 if is_pl else 0.55)))
				var lw_r_l: Label = UiWidgets.make_label("案由：%s · 预估开庭胜率 %d%%" % [String(lw["reason"]), int(est_law["win_pct"])], 12, ThemeFactory.COL_TEXT_SUB)
				lw_r_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				lvb.add_child(lw_r_l)

				var b_lit: Button = Button.new()
				b_lit.text = "律师开庭 (%s·胜%d%%)" % [ThemeFactory.fmt_compact_money(law_fee), int(est_law["win_pct"])]
				ThemeFactory.style_accent_button(b_lit, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
				UiWidgets.apply_affordability(b_lit, state.cash, law_fee)
				b_lit.pressed.connect(func() -> void:
					var lres2: Dictionary = RivalrySim.resolve_lawsuit(state, lwid, "litigate", rng)
					on_action.call(lres2, "fanfare" if bool(lres2.get("won", false)) else "alert")
				)
				lhb.add_child(b_lit)

				var b_set: Button = Button.new()
				b_set.text = ("和解获%s" if is_pl else "和解赔%s") % ThemeFactory.fmt_compact_money(settle_amt)
				ThemeFactory.style_ghost_button(b_set, ThemeFactory.COL_AMBER_HOVER)
				if not is_pl:
					# 应诉和解要真金白银赔付：按支付能力置灰，避免误点把现金扣穿
					UiWidgets.apply_affordability(b_set, state.cash, settle_amt)
				b_set.pressed.connect(func() -> void: on_action.call(RivalrySim.resolve_lawsuit(state, lwid, "settle", rng), "cash"))
				lhb.add_child(b_set)

	var top_dip: Array = active_rvs.duplicate()
	box.add_child(UiWidgets.make_section_header("中关村友商掌门外交谈判台（活跃 %d 家）" % top_dip.size(), "左侧点选劲敌，右侧直视掌门档案、关系光谱并一键发起登门谈判或茶话结盟"))
	top_dip.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var na: bool = RivalAiSim.is_nemesis(state, int(a.get("id", -1)))
		var nb: bool = RivalAiSim.is_nemesis(state, int(b.get("id", -1)))
		if na != nb:
			return na
		return int(a.get("cash", 0)) > int(b.get("cash", 0))
	)
	if not top_dip.is_empty():
		var sel_rv: Dictionary = top_dip[0]
		for cand in top_dip:
			if int((cand as Dictionary).get("id", -1)) == _selected_rival_id:
				sel_rv = cand as Dictionary
				break
		_selected_rival_id = int(sel_rv.get("id", -1))

		# v3.0 Master-Detail 商战外交台：左侧劲敌竖列表 + 右侧掌门全息谈判台
		var md_hb: HBoxContainer = HBoxContainer.new()
		md_hb.add_theme_constant_override("separation", 12)
		box.add_child(md_hb)

		var rail_card: PanelContainer = PanelContainer.new()
		rail_card.custom_minimum_size = Vector2(268, 0)
		rail_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 12, 1, 8, 8))
		md_hb.add_child(rail_card)
		var rail_scroll: ScrollContainer = ScrollContainer.new()
		rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		rail_scroll.custom_minimum_size = Vector2(0, mini(320, maxi(120, top_dip.size() * 40)))
		rail_card.add_child(rail_scroll)
		var rail_vb: VBoxContainer = VBoxContainer.new()
		rail_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rail_vb.add_theme_constant_override("separation", 5)
		rail_scroll.add_child(rail_vb)
		for ri in range(top_dip.size()):
			var rv_i: Dictionary = top_dip[ri]
			var rvid_i: int = int(rv_i.get("id", -1))
			var rel_i: int = int(rv_i.get("relation", 0))
			var is_sel_r: bool = (rvid_i == _selected_rival_id)
			var rb_row: Button = Button.new()
			rb_row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			rb_row.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
			var r_tag_s: String = RivalrySim.relation_label(rel_i)
			var nem_pre: String = "★ " if RivalAiSim.is_nemesis(state, rvid_i) else ""
			rb_row.text = "%s%s%s  [%s]" % ["▸ " if is_sel_r else "", nem_pre, String(rv_i.get("name", "")), r_tag_s]
			rb_row.clip_text = true
			rb_row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ThemeFactory.style_segmented_tab(rb_row, is_sel_r, ThemeFactory.COL_AGENCY, 10, 5)
			UiWidgets.attach_button_juice(rb_row)
			var rvid_cap: int = rvid_i
			rb_row.pressed.connect(func() -> void:
				_selected_rival_id = rvid_cap
				on_action.call({"ok": true, "msg": ""}, "click")
			)
			rail_vb.add_child(rb_row)

		var sel_id: int = int(sel_rv.get("id", -1))
		var sel_rel: int = int(sel_rv.get("relation", 0))
		var sel_rel_lbl: String = RivalrySim.relation_label(sel_rel)
		var sel_rel_col: Color = ThemeFactory.COL_GREEN_DARK if sel_rel >= 15 else (ThemeFactory.COL_RED_DARK if sel_rel <= -10 else ThemeFactory.COL_AGENCY)
		var stage_card: PanelContainer = UiWidgets.make_stage_card(sel_rel_col, ThemeFactory.COL_SURFACE_RAISED, false, 14, 12)
		stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		md_hb.add_child(stage_card)
		var st_vb: VBoxContainer = VBoxContainer.new()
		st_vb.add_theme_constant_override("separation", 10)
		stage_card.add_child(st_vb)

		var st_top: HBoxContainer = HBoxContainer.new()
		st_top.add_theme_constant_override("separation", 14)
		st_vb.add_child(st_top)
		var ceo_mem: Dictionary = NpcEventSim.rival_ceo_portrait_member(sel_rv)
		var ceo_nm: String = String(ceo_mem.get("name", "企业掌门"))
		st_top.add_child(UiWidgets.make_framed_npc_card(
			ThemeFactory.get_staff_portrait(ceo_mem),
			ceo_nm,
			"%s · %s" % [String(sel_rv.get("name", "")), String(sel_rv.get("style", "稳健型"))],
			sel_rel_col
		))

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 6)
		st_top.add_child(info_v)
		var title_hb: HBoxContainer = HBoxContainer.new()
		title_hb.add_theme_constant_override("separation", 8)
		info_v.add_child(title_hb)
		title_hb.add_child(UiWidgets.make_label(String(sel_rv.get("name", "")), 18, ThemeFactory.COL_TEXT, true))
		if RivalAiSim.is_nemesis(state, sel_id):
			var arch_sel: Dictionary = RivalAiSim.nemesis_archetype(sel_rv)
			title_hb.add_child(UiWidgets.make_badge("★ 宿敌 · %s" % String(arch_sel.get("label", "劲敌")), ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		title_hb.add_child(UiWidgets.make_badge(sel_rel_lbl, ThemeFactory.COL_GREEN_SOFT if sel_rel >= 15 else (ThemeFactory.COL_RED_SOFT if sel_rel <= -10 else ThemeFactory.COL_AGENCY_SOFT), sel_rel_col))
		info_v.add_child(_make_business_pill(state, data, sel_id))
		var rsign_u: String = "+" if sel_rel > 0 else ("−" if sel_rel < 0 else "")
		var rv_stat_l: Label = UiWidgets.make_label("资金储备 %s  ·  行业声望 %d  ·  双方关系 %s%d" % [
			ThemeFactory.fmt_compact_money(int(sel_rv.get("cash", 0))),
			int(sel_rv.get("reputation", 25)),
			rsign_u,
			absi(sel_rel),
		], 13, ThemeFactory.COL_TEXT_SUB, true)
		rv_stat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_v.add_child(rv_stat_l)
		info_v.add_child(_make_relation_spectrum_row(sel_rel))

		var warehouse := clampi(int(sel_rv.get("warehouse_level", 0)), 0, 3)
		var tactics := UiWidgets.make_label("%s · 区域仓 %d 级　%s" % [
			String(sel_rv.get("style", "稳健型")), warehouse, String(RivalAiSim.strategy_for(sel_rv).hint)
		], 12, ThemeFactory.COL_TEXT_SUB)
		tactics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st_vb.add_child(tactics)

		var quote_card: PanelContainer = PanelContainer.new()
		quote_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 12, 8))
		st_vb.add_child(quote_card)
		var quote_txt: String = "“中关村蛋糕足够大，贵司若有诚意，随时可谈渠道联促与技术合作。”" if sel_rel >= 15 else ("“贵司近期锋芒太盛，若想相安无事，不妨当面把边界划清楚。”" if sel_rel <= -10 else "“商场如战场，保持沟通比贸然摩擦更划算，欢迎来我司会谈。”")
		var q_lbl: Label = UiWidgets.make_label("%s：%s" % [ceo_nm, quote_txt], 12, ThemeFactory.COL_TEXT_SUB)
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quote_card.add_child(q_lbl)

		var act_hb: HBoxContainer = HBoxContainer.new()
		act_hb.add_theme_constant_override("separation", 10)
		st_vb.add_child(act_hb)
		var b_bf: Button = Button.new()
		b_bf.text = "登门谈判 →"
		b_bf.custom_minimum_size = Vector2(148, ThemeFactory.eff_btn_height(38.0))
		ThemeFactory.style_role_button(b_bf, "gold", 9)
		UiWidgets.attach_button_juice(b_bf)
		b_bf.pressed.connect(func() -> void:
			if on_visit_rival.is_valid():
				on_visit_rival.call(sel_id)
			else:
				on_action.call(RivalrySim.befriend_rival(state, sel_id), "fanfare")
		)
		act_hb.add_child(b_bf)

		var b_tea: Button = Button.new()
		b_tea.text = "举办行业茶话会（改善关系）"
		b_tea.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(38.0))
		b_tea.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeFactory.style_ghost_button(b_tea, ThemeFactory.COL_AGENCY, 9)
		UiWidgets.attach_button_juice(b_tea)
		b_tea.pressed.connect(func() -> void: on_action.call(RivalrySim.befriend_rival(state, sel_id), "fanfare"))
		act_hb.add_child(b_tea)

	_append_acquired_recap(box, state)


static func _render_ma_tab(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	active_rvs: Array
) -> void:
	var capacity := RivalrySim.ma_capacity(state)
	var fin_hint := "上市后可贷款支付四成。" if state.challenge_mode != "no_loan" else "本局仅限现金。"
	var rule := "前两家可同时整合，各需 3 个月。第 3 家起逐家接管，集团越大，整合越久。"
	if capacity.limit == 1:
		rule = "本地已收购 %d/%d 家，逐家接管，基础整合期 %d 个月。" % [capacity.acquired, capacity.local, capacity.base_months]
		rule += "强企通常另需 2 个月，关系达 40 可省 1 个月。"
	if capacity.concentrated:
		rule += "占比达三分之一，已计入 3 个月审查及 %d%% 溢价。" % capacity.concentration_pct
	box.add_child(UiWidgets.make_section_header(
		"中关村战略并购与资产整合（M&A · 已完成 %d 宗）" % state.ma_deals_done,
		rule + fin_hint
	))
	var policy := UiWidgets.make_label("整合结束次月自动经营。月净贡献按当前景气估算，集团分摊另计。管理团队可降低协调费。2021 年起管理超负荷会逐步压低子公司估值。", 12, ThemeFactory.COL_TEXT_SUB)
	policy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(policy)

	var previews: Array = []
	var branches := PackedStringArray()
	var extra_coordination := RivalrySim.ma_extra_coordination_cost(state)
	var tax := TurnEngine.expansion_tax_reserve(state)
	for rv in active_rvs:
		if rv.get("regional_branch", false):
			branches.append(rv.name)
			continue
		var rvid: int = int(rv.get("id", -1))
		if RivalrySim.is_rival_acquired(state, rvid):
			continue
		var pv: Dictionary = RivalrySim.ma_buyout_preview(state, data, rvid, true, extra_coordination)
		if bool(pv.get("ok", false)):
			previews.append(pv)
	previews.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("buyout_price", 0)) < int(b.get("buyout_price", 0))
	)

	if not branches.is_empty():
		var branch_note := UiWidgets.make_label("外埠对手 · %s由总部控股，不单独出售。可在产品和渠道上与它们竞争。" % "、".join(branches), 12, ThemeFactory.COL_TEXT_SUB)
		branch_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(branch_note)
	if previews.is_empty():
		var emp_ma: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_AMBER_SOFT)
		box.add_child(emp_ma)
		emp_ma.add_child(UiWidgets.make_label("本地企业已全部整合。留意商报中的新对手。", 13, ThemeFactory.COL_TEXT, true))
	else:
		var vp_w_ma: float = box.get_viewport_rect().size.x if box.is_inside_tree() else 1280.0
		var grid: GridContainer = GridContainer.new()
		grid.columns = ThemeFactory.responsive_grid_columns(vp_w_ma, 2, 430.0)
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		box.add_child(grid)

		for pv in previews:
			var rvid: int = int(pv["rival_id"])
			var price: int = int(pv["buyout_price"])
			var base_val: int = maxi(1, int(pv.get("valuation", price)))
			var prem: float = float(pv.get("premium", 1.35))
			var prem_pct: int = roundi((float(price) / base_val - 1.0) * 100.0)
			var months := int(pv.integration_months)
			var rel_v: int = int(pv.get("relation", 0))
			var risk: Dictionary = ma_cash_risk_info(state, price, data)
			var is_risky: bool = bool(risk.get("risky", false))
			var is_hostile: bool = (rel_v < -5) or (prem >= 1.48)
			# 设计稿 #07：关系为负（敌对）→ 走高风险强行并购的两步确认分支
			var rel_hostile: bool = rel_v < 0
			var high_risk_ma: bool = rel_hostile or (is_hostile and is_risky)
			var use_danger_frame: bool = is_hostile or is_risky or rel_hostile

			# 对照设计稿 #07：友好稳健绿框卡 vs 竞争/高风险朱砂红框卡
			var card_acc: Color = ThemeFactory.COL_RED if use_danger_frame else ThemeFactory.COL_PRIMARY
			var card_bg: Color = ThemeFactory.COL_SURFACE_DANGER if use_danger_frame else ThemeFactory.COL_SURFACE_WARM
			var mc: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(card_acc, card_bg, false, 11, 9)
			mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(mc)
			var mv: VBoxContainer = VBoxContainer.new()
			mv.add_theme_constant_override("separation", 7)
			mc.add_child(mv)

			# 头部：建筑缩略图 + 友商名/关系进度条 + 溢价标签
			var top_h: HBoxContainer = HBoxContainer.new()
			top_h.add_theme_constant_override("separation", 10)
			mv.add_child(top_h)

			# 对照设计稿 #07：友商卡主视觉改为大幅建筑插画（原先 54×54 缩略图读成小图标）
			var b_thumb: PanelContainer = PanelContainer.new()
			b_thumb.custom_minimum_size = Vector2(116, 108)
			b_thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_thumb.add_theme_stylebox_override("panel", ThemeFactory.make_box(
				ThemeFactory.COL_RED_SOFT if use_danger_frame else ThemeFactory.COL_SURFACE_SAGE,
				ThemeFactory.COL_BORDER_LIGHT, 12, 1, 4, 4
			))
			var b_tex: Texture2D = ThemeFactory.get_icon("estate")
			if not (pv.get("sites", []) as Array).is_empty():
				var first_site: Dictionary = (pv["sites"] as Array)[0] as Dictionary
				var lm_d: Dictionary = data.landmarks_by_id.get(int(first_site.get("landmark_id", 0)), {})
				var cand_t: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm_d, "") if not lm_d.is_empty() else null
				if cand_t != null:
					b_tex = cand_t
			if b_tex != null:
				var b_tr: TextureRect = TextureRect.new()
				b_tr.texture = b_tex
				b_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				b_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				b_tr.custom_minimum_size = Vector2(108, 100)
				b_thumb.add_child(b_tr)
			top_h.add_child(b_thumb)

			var title_v: VBoxContainer = VBoxContainer.new()
			title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title_v.add_theme_constant_override("separation", 4)
			top_h.add_child(title_v)

			var rel_tag: String = ("友好 +%d" % rel_v) if rel_v >= 10 else (("竞争 %d" % rel_v) if rel_v < 0 else ("中立 %d" % rel_v))
			var nm_l: Label = UiWidgets.make_label("%s · 关系：%s" % [String(pv["rival_name"]), rel_tag], 14, ThemeFactory.COL_RED_DARK if is_hostile else ThemeFactory.COL_TEXT, true)
			nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm_l.clip_text = true
			title_v.add_child(nm_l)
			var tier_label := UiWidgets.make_label(pv.tier_label, 11, ThemeFactory.COL_RED_DARK if is_hostile else ThemeFactory.COL_GREEN_DARK, true)
			tier_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			title_v.add_child(tier_label)

			# 对照设计稿 #07：关系光谱条（-100 敌对 → 0 中立 → +100 盟友，只读刻度）
			# 原先的 6px 简易关系 ProgressBar 已被光谱条取代（无文字、不参与 E2E 契约），移除避免同卡两条关系条
			title_v.add_child(_make_relation_spectrum_row(rel_v))

			var site_cnt: int = (pv.get("sites", []) as Array).size()
			var leg_cnt: int = (pv.get("legends", []) as Array).size()
			var rd_pct: int = int(round(float(pv.get("rd_boost", 0.02)) * 100.0))
			# 掌门行允许收缩（clip_text）：卡片最小宽度由长文案撑爆会把双列网格拉宽、右列被模态框裁边
			var ceo_lbl: Label = UiWidgets.make_label("整合 %d 个月 · 掌门 %s" % [months, String(pv.get("ceo_name", "掌门"))], 11, ThemeFactory.COL_TEXT_SUB)
			ceo_lbl.clip_text = true
			title_v.add_child(ceo_lbl)

			# 对照设计稿 #07：主营业务胶囊 + 经营风格胶囊（真实字段：tech_focus / 在售品类 / style）
			var biz_row: HBoxContainer = HBoxContainer.new()
			biz_row.add_theme_constant_override("separation", 6)
			biz_row.add_child(_make_business_pill(state, data, rvid))
			biz_row.add_child(_make_style_pill(state, rvid))
			mv.add_child(biz_row)

			# 对照 #07：三列数据槽（友商估值 / 收购总报价 / 并购收益）
			var gain_short: String = "+%d%%研速" % rd_pct
			if site_cnt > 0:
				gain_short += "/%d楼" % site_cnt
			if leg_cnt > 0:
				gain_short += "/%d名将" % leg_cnt
			mv.add_child(UiWidgets.make_metric_triplet_bay([
				{
					"label": "友商估值",
					"value": ThemeFactory.fmt_compact_money(base_val),
					"sub": "经营与资产",
					"color": ThemeFactory.COL_TEXT,
				},
				{
					"label": "收购总报价",
					"value": ThemeFactory.fmt_compact_money(price),
					"sub": "较估值 %s%d%%" % ["+" if prem_pct >= 0 else "", prem_pct],
					"color": ThemeFactory.COL_RED_DARK if is_hostile else ThemeFactory.COL_AMBER_HOVER,
				},
				{
					"label": "并购收益",
					"value": gain_short,
					"sub": "接管专利与资产",
					"color": ThemeFactory.COL_PRIMARY,
				},
			], true))
			var fee_total := int(pv.integration_fee) * months
			var fee_tight := state.cash - price - fee_total < int(risk.monthly_fixed) * 6
			var fee_note := "整合费 %s/月，共 %s。" % [ThemeFactory.fmt_compact_money(pv.integration_fee), ThemeFactory.fmt_compact_money(fee_total)]
			fee_note += EmpireView.takeover_note(state, pv.sites)
			var contribution := int(pv.subsidiary_incremental_net)
			if pv.subsidiary_basis <= 0:
				fee_note += "仅接管资产，无独立业务收入。"
			if pv.subsidiary_basis > 0 or extra_coordination > 0:
				fee_note += "整合后预计月净贡献 %s%s" % ["+" if contribution > 0 else "", ThemeFactory.fmt_compact_money(contribution)]
				if extra_coordination > 0:
					fee_note += "，已扣现有业务新增协调和售后成本约 %s" % ThemeFactory.fmt_compact_money(extra_coordination)
				fee_note += "。"
			if tax > 0 and state.cash >= price and state.cash - price - fee_total < tax:
				fee_note += "全款并预留整合费后不足以支付预计年税 %s。" % ThemeFactory.fmt_compact_money(tax)
			elif fee_tight and not is_risky:
				fee_note += "预留整合费后不足半年固定支出。"
			var added_factories := 0
			for acquired_site in pv.sites:
				var target_lm: Dictionary = data.landmarks_by_id.get(acquired_site.landmark_id, {})
				if EstateSim.allowed_roles_for_landmark(target_lm).front() == "factory":
					added_factories += 1
			var group_rate := TurnEngine.group_admin_rate(state, pv.sites.size(), 1, added_factories)
			if group_rate > 0:
				fee_note += "交割后集团运营预计共分摊当月正经营结余的 %.1f%%。" % (group_rate * 100.0)
			var fee_label := UiWidgets.make_label(fee_note, 11, ThemeFactory.COL_AMBER_HOVER if fee_tight or contribution < 0 else ThemeFactory.COL_TEXT_SUB)
			fee_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mv.add_child(fee_label)
			if pv.property_bid_extra > 0:
				mv.add_child(UiWidgets.make_label("总价含产权竞价 %s" % ThemeFactory.fmt_compact_money(pv.property_bid_extra), 11, ThemeFactory.COL_AMBER_HOVER))
			if leg_cnt > 0:
				var salaries := 0
				for legend in pv.legends:
					salaries += int(legend.monthly_salary)
				var pay_note := UiWidgets.make_label("名将全部留任需月薪 %s，工位不足时改为半价邀约。" % ThemeFactory.fmt_compact_money(salaries), 11, ThemeFactory.COL_TEXT_SUB)
				pay_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				mv.add_child(pay_note)
			if not pv.can_acquire:
				mv.add_child(UiWidgets.make_label(pv.blocked_reason, 12, ThemeFactory.COL_TEXT_SUB, true))
				continue

			# 对照 #07：现金安全胶囊条（绿色充裕 / 朱砂红预警）
			var safety_pill: PanelContainer = PanelContainer.new()
			safety_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(
				ThemeFactory.COL_RED if is_risky else ThemeFactory.COL_PRIMARY,
				ThemeFactory.COL_RED_DARK if is_risky else ThemeFactory.COL_PRIMARY_HOVER,
				8, 1, 10, 4
			))
			mv.add_child(safety_pill)
			var rem_pct_i: int = int(round(float(risk["remaining_ratio"]) * 100.0))
			var risk_txt: String = ("报价超现金 40%% 或余资不足当前 6 个月固定支出，余 %s" % ThemeFactory.fmt_compact_money(int(risk["remaining"]))) if is_risky else ("✓ 收购后仍留 %s · 占当前 %d%%" % [ThemeFactory.fmt_compact_money(int(risk["remaining"])), rem_pct_i])
			var risk_l: Label = UiWidgets.make_label(risk_txt, 11, Color.WHITE, true)
			risk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			risk_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			safety_pill.add_child(risk_l)

			# 按钮行改为可换行流式容器：并购/强并购两个长按钮不再把卡片最小宽度撑到超出模态框
			# （双列网格被拉宽导致右列被裁边），宽度不足时自动折行。
			var btn_row: HFlowContainer = HFlowContainer.new()
			btn_row.add_theme_constant_override("h_separation", 8)
			btn_row.add_theme_constant_override("v_separation", 6)
			mv.add_child(btn_row)

			# 设计稿 #07：敌对（关系为负）或高风险目标 → 两步确认强行并购
			# 第一次点击只进入待确认态（按钮文案变为「确认强行并购 …? (3s)」），第二次点击才真正交割。
			if high_risk_ma and state.cash >= price:
				var b_hostile: Button = UiWidgets.make_confirm_action_button(
					"高风险强行并购 (%s)" % ThemeFactory.fmt_compact_money(price),
					"确认强行并购 %s?" % ThemeFactory.fmt_compact_money(price),
					func() -> void: on_action.call(RivalrySim.acquire_rival(state, data, rvid, false), "fanfare"),
					"danger",
					3.0,
					34.0
				)
				b_hostile.tooltip_text = ("敌对关系（%d）：需二次确认才会强行并购" % rel_v) if rel_hostile else "高风险目标：需二次确认才会强行并购"
				b_hostile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn_row.add_child(b_hostile)
			else:
				var b_cash: Button = Button.new()
				b_cash.text = "发起战略并购 · 全现金并购 (%s)" % ThemeFactory.fmt_compact_money(price)
				b_cash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_cash.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
				ThemeFactory.style_role_button(b_cash, "danger" if use_danger_frame else "gold", 7)
				UiWidgets.apply_affordability(b_cash, state.cash, price)
				b_cash.pressed.connect(func() -> void:
					on_action.call(RivalrySim.acquire_rival(state, data, rvid, false), "fanfare")
				)
				btn_row.add_child(b_cash)

			if bool(pv.get("can_finance", false)):
				var f_cash: int = int(pv.get("finance_cash", price))
				var f_loan: int = int(pv.get("finance_loan", 0))
				var b_fin: Button
				if high_risk_ma and state.cash >= f_cash:
					b_fin = UiWidgets.make_confirm_action_button(
						"60%%现金+并购贷 (%s)" % ThemeFactory.fmt_compact_money(f_cash),
						"确认杠杆并购 %s?" % ThemeFactory.fmt_compact_money(f_cash),
						func() -> void: on_action.call(RivalrySim.acquire_rival(state, data, rvid, true, "steady"), "fanfare"),
						"danger", 3.0, 34.0
					)
				else:
					b_fin = Button.new()
					b_fin.text = "60%%现金+并购贷 (%s)" % ThemeFactory.fmt_compact_money(f_cash)
					b_fin.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
					ThemeFactory.style_role_button(b_fin, "positive", 7)
					UiWidgets.apply_affordability(b_fin, state.cash, f_cash)
					b_fin.pressed.connect(func() -> void:
						on_action.call(RivalrySim.acquire_rival(state, data, rvid, true, "steady"), "fanfare")
					)
				b_fin.tooltip_text = "IPO 上市公司专属杠杆：首付现金 %s + 并购贷 %s" % [ThemeFactory.fmt_money(f_cash), ThemeFactory.fmt_money(f_loan)]
				b_fin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn_row.add_child(b_fin)

			if not high_risk_ma:
				var b_agg: Button = Button.new()
				b_agg.text = "激进吸收 · 忠诚 -2/月 × %d" % months
				b_agg.tooltip_text = "全款交割，扣除产权竞价后回笼 10% 资产，子公司经营规模同步缩减。额外研发 +1%，整合期间全员每月忠诚 -2。"
				b_agg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_agg.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
				ThemeFactory.style_role_button(b_agg, "neutral", 7)
				UiWidgets.apply_affordability(b_agg, state.cash, price)
				b_agg.pressed.connect(func() -> void:
					on_action.call(RivalrySim.acquire_rival(state, data, rvid, false, "aggressive"), "fanfare")
				)
				btn_row.add_child(b_agg)

	_append_acquired_recap(box, state)


static func _append_acquired_recap(box: VBoxContainer, state: GameState) -> void:
	if state.acquired_rival_ids.is_empty():
		return
	var acq_names: PackedStringArray = PackedStringArray()
	for rv in state.rivals:
		if RivalrySim.is_rival_acquired(state, int(rv.get("id", -1))):
			acq_names.append(String(rv.get("name", "友商")))
	if acq_names.is_empty():
		return
	var ac: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_SOFT)
	box.add_child(ac)
	var ah: HBoxContainer = HBoxContainer.new()
	ah.add_theme_constant_override("separation", 8)
	ac.add_child(ah)
	ah.add_child(UiWidgets.make_badge("已并入旗下 (%d家)" % acq_names.size(), Color(0.85, 0.61, 0.17, 0.22), ThemeFactory.COL_AMBER_HOVER))
	var al: Label = UiWidgets.make_label(" · ".join(acq_names), 12, ThemeFactory.COL_TEXT_SUB, true)
	al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ah.add_child(al)
