class_name FinancePanel
extends RefCounted

# 科创股市、银行信贷、公司 IPO 资本终端（子模块 FinanceStocksView）与自有生产工厂/代工中心
const _StocksView = preload("res://ui/panels/finance_stocks_view.gd")

# 对照设计稿 #12《生产制造中心》：三大页签（自研硬件排产与产能 / 合作代工厂切换 / 承接外部 OEM 代工订单）
static var factory_tab: int = 0


static func reset_view_state() -> void:
	factory_tab = 0


static func render_stocks(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	selected_stock_id: int,
	on_select: Callable,
	on_action: Callable
) -> void:
	_StocksView.render_stocks(box, state, data, selected_stock_id, on_select, on_action)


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
	var factories: Array = EstateSim.sites_by_role(state, "factory")
	var total_cap: int = EstateSim.total_factory_capacity(state)
	var avail_cap: int = FactorySim.available_capacity(state)
	var hw_mult: float = EstateSim.hardware_cost_multiplier(state)
	var disc_pct: int = int(round((1.0 - hw_mult) * 100.0))
	var ext_foundries: Array = FactorySim.external_foundries_for_state(state)
	var active_foundry: Dictionary = FactorySim.resolve_external_foundry(state, selected_foundry_id)
	var af_id: String = String(active_foundry.get("id", "haidian_coop"))
	var af_name: String = String(active_foundry.get("name", "海淀联营无线电代工厂"))
	var af_rem: int = int(active_foundry.get("remaining_cap", 0))
	var af_mult: float = float(active_foundry.get("cost_mult", 1.20))

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("自有生产工厂", "%d 座基地" % factories.size() if not factories.is_empty() else "外部代工模式", ThemeFactory.COL_TEAL if not factories.is_empty() else ThemeFactory.COL_AMBER_HOVER))
	if total_cap > 0:
		krow.add_child(UiWidgets.make_kpi_tile("本月空闲 / 总产能", "%d / %d 台" % [avail_cap, total_cap], ThemeFactory.COL_PRIMARY if avail_cap > 0 else ThemeFactory.COL_AMBER_HOVER))
	else:
		var pool_cap_ui: int = FactorySim.shared_outsource_pool_cap(state)
		var pool_rem_ui: int = maxi(0, pool_cap_ui - state.outsource_used_this_month)
		krow.add_child(UiWidgets.make_kpi_tile("外协共享产能池", "%d / %d 台" % [pool_rem_ui, pool_cap_ui], ThemeFactory.COL_PRIMARY if pool_rem_ui > 0 else ThemeFactory.COL_RED_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("自有硬件制造成本", "直降 %d%%" % disc_pct if disc_pct > 0 else "代工 %.2f× (+%d%%)" % [af_mult, int(round((af_mult - 1.0) * 100.0))], ThemeFactory.COL_GREEN_DARK if disc_pct > 0 else ThemeFactory.COL_TEXT_SUB))
	krow.add_child(UiWidgets.make_kpi_tile("累计 OEM 代工净利", ThemeFactory.fmt_compact_money(state.total_oem_profit), ThemeFactory.COL_AMBER_HOVER))

	var cap_bar: UiWidgets.FactoryCapacityBar = null
	if total_cap > 0:
		var cap_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(cap_card)
		var cap_v: VBoxContainer = VBoxContainer.new()
		cap_v.add_theme_constant_override("separation", 6)
		cap_card.add_child(cap_v)
		var ch2: HBoxContainer = HBoxContainer.new()
		cap_v.add_child(ch2)
		var f_names: Array = []
		for f in factories:
			f_names.append("%s(Lv.%d)" % [String(f["name"]), int(f["level"])])
		var flbl: Label = UiWidgets.make_label("在产基地：%s" % (" · ".join(f_names) if not f_names.is_empty() else "自有买断大楼附带产线"), 13, ThemeFactory.COL_TEXT, true)
		flbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch2.add_child(flbl)
		var b_more: Button = Button.new()
		b_more.text = "地图扩建工厂 →"
		b_more.custom_minimum_size = Vector2(128, 30)
		ThemeFactory.style_role_button(b_more, "secondary", 8)
		UiWidgets.attach_button_juice(b_more)
		b_more.pressed.connect(on_goto_map)
		ch2.add_child(b_more)
		cap_bar = UiWidgets.FactoryCapacityBar.new(state.factory_used_this_month, total_cap)
		cap_v.add_child(cap_bar)

	# ---------------- 对照设计稿 #12：三大页签 ----------------
	# 页签 1 自研硬件排产与产能 / 页签 2 合作代工厂切换 / 页签 3 承接外部 OEM 代工订单
	var unlocked_foundries: int = 0
	for ef_cnt in ext_foundries:
		if bool((ef_cnt as Dictionary).get("unlocked", false)):
			unlocked_foundries += 1
	var tab_labels: Array = [
		"自研硬件排产与产能",
		"合作代工厂切换 (%d家)" % unlocked_foundries,
		"承接外部OEM代工订单 (%d)" % state.oem_contracts.size(),
	]
	var tab1_v: VBoxContainer = VBoxContainer.new()
	tab1_v.add_theme_constant_override("separation", 8)
	var tab2_v: VBoxContainer = VBoxContainer.new()
	tab2_v.add_theme_constant_override("separation", 8)
	var tab3_v: VBoxContainer = VBoxContainer.new()
	tab3_v.add_theme_constant_override("separation", 8)
	var tab_roots: Array = [tab1_v, tab2_v, tab3_v]
	var tab_btns: Array = []
	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	box.add_child(tab_bar)
	for ti in range(tab_labels.size()):
		var tb: Button = Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(36.0))
		tb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		tb.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(13))
		tab_bar.add_child(tb)
		tab_btns.append(tb)
	for r_tab in tab_roots:
		box.add_child(r_tab)
	for ti2 in range(tab_btns.size()):
		var tb2: Button = tab_btns[ti2]
		var ti2_cap: int = ti2
		tb2.pressed.connect(func() -> void: _switch_factory_tab(tab_roots, tab_btns, tab_labels, ti2_cap, true))
	_switch_factory_tab(tab_roots, tab_btns, tab_labels, factory_tab)

	if total_cap <= 0:
		var cta_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_PRIMARY_SOFT)
		tab2_v.add_child(cta_c)
		var ch: HBoxContainer = HBoxContainer.new()
		ch.add_theme_constant_override("separation", 12)
		cta_c.add_child(ch)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 3)
		ch.add_child(cv)
		cv.add_child(UiWidgets.make_label("外部代工起步模式 · 资金充裕后再自建工厂", 15, ThemeFactory.COL_TEXT, true))
		var cd: Label = UiWidgets.make_label("当前可直接在下方选用现成【外部合作代工厂】委托生产自研硬件；等规模起来后再到【地图】租建自有工厂，即可直降 15%~36% 成本并承接高利 OEM 订单！", 12, ThemeFactory.COL_TEXT_SUB)
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(cd)
		var b_map: Button = UiWidgets.make_icon_button("去地图选址建厂 →", "estate", 168)
		b_map.custom_minimum_size = Vector2(168, 42)
		ThemeFactory.style_accent_button(b_map, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
		b_map.pressed.connect(on_goto_map)
		ch.add_child(b_map)
	else:
		# 对照设计稿 #12《生产制造中心》：自有工厂「扩建升级卡」
		# 真实数据：等级 site.level（上限 Lv.5，见 EstateSim.upgrade_site）、费用 EstateSim.current_upgrade_cost、
		# 产能增量沿用 EstateSim.upgrade_site 的 factory 分支（基础 +260 台/级，再按 EstateSim.site_factory_capacity 换算成实际月产能）
		var up_hdr: HBoxContainer = HBoxContainer.new()
		up_hdr.add_theme_constant_override("separation", 8)
		tab1_v.add_child(up_hdr)
		var up_sh: VBoxContainer = UiWidgets.make_section_header("自有工厂扩建升级（Lv.1 → Lv.5 上限）", "扩建即时生效：产能与工位同步提升，无工期")
		up_sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		up_hdr.add_child(up_sh)
		for f_site in factories:
			var f_lid: int = int(f_site.get("landmark_id", -1))
			var f_lv: int = int(f_site.get("level", 1))
			var f_cap: int = int(f_site.get("factory_capacity", 0))
			var f_lm: Dictionary = data.landmarks_by_id.get(f_lid, {}) if data != null else {}
			var up_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_ALT)
			tab1_v.add_child(up_card)
			var up_v: VBoxContainer = VBoxContainer.new()
			up_v.add_theme_constant_override("separation", 6)
			up_card.add_child(up_v)
			var up_row: HBoxContainer = HBoxContainer.new()
			up_row.add_theme_constant_override("separation", 8)
			up_v.add_child(up_row)
			var is_max_f: bool = f_lv >= 5
			var f_title: String = ("%s（已满级 Lv.5）" % String(f_site.get("name", "自有工厂"))) if is_max_f else ("扩建%s 至 Lv.%d" % [String(f_site.get("name", "自有工厂")), f_lv + 1])
			var up_lbl: Label = UiWidgets.make_label(f_title, 14, ThemeFactory.COL_TEXT, true)
			up_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			up_row.add_child(up_lbl)
			var up_cost: int = EstateSim.current_upgrade_cost(state, f_lv, f_lm, "factory")
			if is_max_f:
				up_row.add_child(UiWidgets.make_badge("已达最高等级 Lv.5", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
			var up_cap_now: int = EstateSim.site_factory_capacity(state, f_cap)
			var up_cap_next: int = EstateSim.site_factory_capacity(state, f_cap + 260)
			if is_max_f:
				up_v.add_child(UiWidgets.make_metric_triplet_bay([
					{"label": "当前状态", "value": "满级产线", "color": ThemeFactory.COL_AMBER_HOVER},
					{"label": "当前月产能", "value": "%d 台" % up_cap_now, "color": ThemeFactory.COL_PRIMARY},
					{"label": "工厂等级", "value": "Lv.5 (上限)", "color": ThemeFactory.COL_TEXT},
				], true))
			else:
				up_v.add_child(UiWidgets.make_metric_triplet_bay([
					{"label": "扩建费用", "value": ThemeFactory.fmt_compact_money(up_cost), "color": ThemeFactory.COL_AMBER_HOVER},
					{"label": "月产能", "value": "%d → %d 台" % [up_cap_now, up_cap_next], "color": ThemeFactory.COL_PRIMARY},
					{"label": "扩建后等级", "value": "Lv.%d" % (f_lv + 1), "color": ThemeFactory.COL_TEXT},
				], true))
			var up_btn_row: HBoxContainer = HBoxContainer.new()
			up_btn_row.add_theme_constant_override("separation", 8)
			up_v.add_child(up_btn_row)
			var b_up: Button = Button.new()
			var can_up_now: bool = (not is_max_f) and state.cash >= up_cost
			b_up.text = "已满级" if is_max_f else ("立即扩建" if can_up_now else "现金不足 · 差%s" % ThemeFactory.fmt_compact_money(up_cost - state.cash))
			b_up.custom_minimum_size = Vector2(148 if not can_up_now and not is_max_f else 120, 34)
			if is_max_f:
				b_up.disabled = true
				b_up.tooltip_text = "该工厂已达最高等级 Lv.5"
				ThemeFactory.style_ghost_button(b_up, ThemeFactory.COL_MUTED)
			else:
				ThemeFactory.style_role_button(b_up, "primary", 8)
				UiWidgets.attach_button_juice(b_up)
				UiWidgets.apply_affordability(b_up, state.cash, up_cost)
				b_up.pressed.connect(func() -> void: on_action.call(EstateSim.upgrade_site(state, f_lid, data), "cash"))
			up_btn_row.add_child(b_up)
			var up_note_s: String = "该厂区已达最高等级 Lv.5，当前月产能 %d 台。" % up_cap_now if is_max_f else ("扩建即时生效：月产能 +%d 台、工位 +8 人/级" % (up_cap_next - up_cap_now))
			var up_note: Label = UiWidgets.make_label(up_note_s, 12, ThemeFactory.COL_TEXT_SUB)
			up_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			# autowrap Label 在 HBox 里必须 EXPAND_FILL：否则 HBox 只给最小宽度（趋近 0），
			# 文字会被压成 1 字宽的竖条，卡片高度暴涨 500px 以上。
			up_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			up_btn_row.add_child(up_note)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 8)
	tab3_v.add_child(left_v)
	var oem_hdr: HBoxContainer = HBoxContainer.new()
	oem_hdr.add_theme_constant_override("separation", 8)
	left_v.add_child(oem_hdr)
	var oem_sh: VBoxContainer = UiWidgets.make_section_header("中关村硬件 OEM 代工订单（每月刷新）", "悬停订单可预演产能占用 · 接单即赚纯利与声望")
	oem_sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oem_hdr.add_child(oem_sh)
	if not state.oem_contracts.is_empty() and total_cap > 0:
		var b_fill_oem: Button = Button.new()
		b_fill_oem.text = "一键排满高利 OEM"
		b_fill_oem.custom_minimum_size = Vector2(138, 30)
		# 与单笔「接单」按钮同一前置：有空闲产能 + 研发室至少 1 名工程师品控（FactorySim.accept_best_oem_fill 的门槛）
		var has_qc_eng_fill: bool = int(TalentSim.room_power(state, "lab").get("count", 0)) >= 1
		b_fill_oem.disabled = avail_cap <= 0 or not has_qc_eng_fill
		if avail_cap <= 0:
			b_fill_oem.tooltip_text = "本月工厂空闲产能为 0，无法再承接 OEM 委托"
		elif not has_qc_eng_fill:
			b_fill_oem.tooltip_text = "须在研发室配置至少 1 名工程师负责品控方可接单"
		ThemeFactory.style_accent_button(b_fill_oem, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN, Color.WHITE, 8)
		b_fill_oem.pressed.connect(func() -> void: on_action.call(FactorySim.accept_best_oem_fill(state), "cash"))
		oem_hdr.add_child(b_fill_oem)

	if state.oem_contracts.is_empty():
		var e_oem: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		left_v.add_child(e_oem)
		e_oem.add_child(UiWidgets.make_label("本月硬件代工委托已全部承接完毕，推进下一月将刷新全新 OEM 订单！", 12, ThemeFactory.COL_MUTED))
	else:
		for c in state.oem_contracts:
			var cid_o: int = int(c["id"])
			var units: int = int(c["units"])
			var prof: int = int(c["total_profit"])
			var oc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE)
			left_v.add_child(oc)
			if cap_bar != null:
				var u_cap: int = units
				oc.mouse_entered.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(u_cap)
				)
				oc.mouse_exited.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(0)
				)
			var oh: HBoxContainer = HBoxContainer.new()
			oh.add_theme_constant_override("separation", 10)
			oc.add_child(oh)
			oh.add_child(UiWidgets.make_product_thumb(int(c.get("category_id", 15)), 48, ThemeFactory.COL_AMBER_SOFT))
			var ov: VBoxContainer = VBoxContainer.new()
			ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ov.add_theme_constant_override("separation", 3)
			oh.add_child(ov)
			ov.add_child(UiWidgets.make_label(String(c["item_name"]), 14, ThemeFactory.COL_TEXT, true))
			var gross_t: int = int(c.get("gross_total", prof))
			var mat_c: int = int(c.get("material_cost", 0))
			ov.add_child(UiWidgets.make_label("委托方：%s · 需 %d / 剩 %d 台（品控需≥1工程师）" % [String(c["client_name"]), units, avail_cap], 11, ThemeFactory.COL_MUTED))
			var eff_oem_rep: int = 0 if state.factory_used_this_month > 0 else int(c["rep_gain"])
			var rep_oem_txt: String = "声望+%d" % eff_oem_rep if eff_oem_rep > 0 else "声望+0(本月已获)"
			ov.add_child(UiWidgets.make_label("合同 %s − 耗材 %s = 净赚 %s · %s" % [ThemeFactory.fmt_compact_money(gross_t), ThemeFactory.fmt_compact_money(mat_c), ThemeFactory.fmt_money(prof), rep_oem_txt], 12, ThemeFactory.COL_GREEN_DARK, true))
			var b_acc: Button = Button.new()
			b_acc.text = "接单赚 %s" % ThemeFactory.fmt_compact_money(prof)
			b_acc.custom_minimum_size = Vector2(126, 38)
			var has_qc_eng: bool = int(TalentSim.room_power(state, "lab").get("count", 0)) >= 1
			var can_accept_oem: bool = total_cap > 0 and avail_cap >= units and has_qc_eng
			if can_accept_oem:
				ThemeFactory.style_accent_button(b_acc, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			else:
				ThemeFactory.style_ghost_button(b_acc, ThemeFactory.COL_MUTED)
				b_acc.disabled = true
				if total_cap <= 0:
					b_acc.tooltip_text = "请先前往地图租建【生产工厂】"
				elif not has_qc_eng:
					b_acc.tooltip_text = "须在研发室配置至少 1 名工程师负责品控方可接单"
				else:
					b_acc.tooltip_text = "本月空闲产能不足（需 %d / 剩 %d 台）" % [units, avail_cap]
			if cap_bar != null:
				var u_cap2: int = units
				b_acc.mouse_entered.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(u_cap2)
				)
				b_acc.mouse_exited.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(0)
				)
			b_acc.pressed.connect(func() -> void: on_action.call(FactorySim.accept_oem_contract(state, cid_o), "cash"))
			oh.add_child(b_acc)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.custom_minimum_size = Vector2(400, 0)
	right_v.add_theme_constant_override("separation", 8)
	tab1_v.add_child(right_v)
	right_v.add_child(UiWidgets.make_section_header(
		"自有硬件排产 · 自有工厂 / 外部代工" if total_cap > 0 else "外部代工厂委托生产（无需先建厂）",
		"优先使用低成本自有产线，满产时也可临时委外代工" if total_cap > 0 else "挑选现成外部代工厂直接委产上市硬件，日后再建自有工厂降本"
	))

	# 对照设计稿 #12：页签 2「合作代工厂切换」—— 外部代工厂清单常驻该页签
	var ext_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if total_cap <= 0 else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	tab2_v.add_child(ext_card)
	var ext_v: VBoxContainer = VBoxContainer.new()
	ext_v.add_theme_constant_override("separation", 5)
	ext_card.add_child(ext_v)
	ext_v.add_child(UiWidgets.make_label("外部合作代工厂（点击切换委产厂）", 12, ThemeFactory.COL_TEXT, true))
	var pool_cap_n: int = FactorySim.shared_outsource_pool_cap(state)
	var pool_used_n: int = state.outsource_used_this_month
	ext_v.add_child(UiWidgets.make_label("共享外协月产能池 %d 台（已用 %d · 剩 %d）· 各厂另有自身接单上限" % [pool_cap_n, pool_used_n, maxi(0, pool_cap_n - pool_used_n)], 12, ThemeFactory.COL_TEXT_SUB))
	for ef in ext_foundries:
		var ef_id: String = String(ef["id"])
		var ef_unlk: bool = bool(ef["unlocked"])
		if not ef_unlk:
			continue
		var is_sel_ef: bool = (ef_id == af_id)
		var b_ef: Button = Button.new()
		b_ef.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b_ef.custom_minimum_size = Vector2(0, 32)
		b_ef.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var ef_rem: int = int(ef["remaining_cap"])
		var ef_own: int = int(ef.get("own_remaining_cap", 0))
		var ef_pool: int = int(ef.get("pool_remaining_cap", 0))
		var lim_note: String = "该厂已接满" if ef_own <= 0 else ("共享池已满" if ef_pool <= 0 else "可接")
		b_ef.text = "%s%s · +%d%% · 本厂剩%d/%d台 · %s" % ["✓ " if is_sel_ef else "", String(ef["name"]), int(ef["markup_pct"]), ef_rem, int(ef["monthly_cap"]), lim_note]
		b_ef.tooltip_text = "%s（单批 %d / %d 台）\n本厂本月已接 %d 台，自身还剩 %d 台；共享池还剩 %d 台。实际可接 %d 台。" % [String(ef["desc"]), int(ef["batch_small"]), int(ef["batch_large"]), int(ef.get("used_this_month", 0)), ef_own, ef_pool, ef_rem]
		ThemeFactory.style_role_button(b_ef, "agency" if is_sel_ef else "secondary", 7)
		if on_select_foundry.is_valid():
			var fid_cap: String = ef_id
			b_ef.pressed.connect(func() -> void: on_select_foundry.call(fid_cap))
		ext_v.add_child(b_ef)

	var hw_prods: Array = []
	for op in state.own_products:
		if String(op.get("kind", "software")) == "hardware":
			hw_prods.append(op)
	if hw_prods.is_empty():
		var e_hw: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		right_v.add_child(e_hw)
		var ehv: VBoxContainer = VBoxContainer.new()
		ehv.add_theme_constant_override("separation", 7)
		e_hw.add_child(ehv)
		ehv.add_child(UiWidgets.make_label("暂无自有硬件自研产品", 14, ThemeFactory.COL_TEXT, true))
		var ehd: Label = UiWidgets.make_label("前往【研发中心】立项硬件赛道（如软盘驱动器、显卡、汉卡、主板、CPU 或 AI 算力卡）上市后，即可在此由自有工厂低成本量产，同时可先承接外部 OEM 硬件代工稳定盈利！", 12, ThemeFactory.COL_TEXT_SUB)
		ehd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ehv.add_child(ehd)
		if on_goto_research.is_valid():
			var rd_ok: bool = ProgressionSim.is_unlocked(state, "research")
			var b_go_rd: Button = Button.new()
			b_go_rd.text = "前往研发中心立项硬件 →" if rd_ok else "招募研发员以开启研发中心"
			b_go_rd.disabled = not rd_ok
			b_go_rd.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b_go_rd.custom_minimum_size = Vector2(236, 36)
			ThemeFactory.style_role_button(b_go_rd, "primary" if rd_ok else "secondary", 8)
			if rd_ok:
				UiWidgets.attach_button_juice(b_go_rd)
				b_go_rd.pressed.connect(on_goto_research)
			ehv.add_child(b_go_rd)

		var eff_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
		right_v.add_child(eff_c)
		var efv: VBoxContainer = VBoxContainer.new()
		efv.add_theme_constant_override("separation", 7)
		eff_c.add_child(efv)
		efv.add_child(UiWidgets.make_label("工厂效能与硬件制造成本阶梯", 14, ThemeFactory.COL_TEXT, true))
		var eng_cnt: int = int(TalentSim.room_power(state, "lab").get("count", 0))
		var tier_rows: Array = [
			{"name": "无自有工厂（外协代工）", "rate": "1.20× 外协加价 (+20%)", "active": disc_pct == 0},
			{"name": "商办型生产基地", "rate": "0.85× 直降 15%+", "active": disc_pct > 0 and disc_pct < 24},
			{"name": "工业基地 / 规模产线", "rate": ("当前 %.2f× (直降%d%%)" % [hw_mult, disc_pct]) if disc_pct >= 24 else "0.72× 最高直降 36%", "active": disc_pct >= 24},
		]
		for tr_item in tier_rows:
			var is_act: bool = bool(tr_item["active"])
			var tr_box: PanelContainer = PanelContainer.new()
			tr_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if is_act else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 6))
			efv.add_child(tr_box)
			var thb2: HBoxContainer = HBoxContainer.new()
			tr_box.add_child(thb2)
			var tnl: Label = UiWidgets.make_label(("✓ " if is_act else "") + String(tr_item["name"]), 12, ThemeFactory.COL_GREEN_DARK if is_act else ThemeFactory.COL_TEXT_SUB, is_act)
			tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			thb2.add_child(tnl)
			thb2.add_child(UiWidgets.make_badge(String(tr_item["rate"]), ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_SURFACE_SOFT, Color.WHITE if is_act else ThemeFactory.COL_TEXT_SUB))
		var qc_wrap: PanelContainer = PanelContainer.new()
		qc_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if eng_cnt >= 1 else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GREEN if eng_cnt >= 1 else ThemeFactory.COL_AMBER, 7, 1, 9, 5))
		efv.add_child(qc_wrap)
		var qc_lbl: Label = UiWidgets.make_label("品控工程师在编：%d 人（%s）" % [eng_cnt, "已达 OEM 接单品控标准" if eng_cnt >= 1 else "须招募至少 1 名研发工程师方可接单"], 12, ThemeFactory.COL_GREEN_DARK if eng_cnt >= 1 else ThemeFactory.COL_AMBER_HOVER, true)
		qc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qc_wrap.add_child(qc_lbl)
		var bot_pad: Control = Control.new()
		bot_pad.custom_minimum_size = Vector2(0, 12)
		right_v.add_child(bot_pad)
	else:
		for hp in hw_prods:
			var hpid: int = int(hp["id"])
			var eff_c: int = int(OperationsSim.restock_unit_cost(state, hp)["unit_cost"])
			var ext_c: int = int(FactorySim.foundry_unit_cost(state, hp, af_id)["unit_cost"])
			var hc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if total_cap > 0 else ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE)
			right_v.add_child(hc)
			var hv: VBoxContainer = VBoxContainer.new()
			hv.add_theme_constant_override("separation", 6)
			hc.add_child(hv)
			var hh: HBoxContainer = HBoxContainer.new()
			hh.add_theme_constant_override("separation", 8)
			hv.add_child(hh)
			hh.add_child(UiWidgets.make_product_thumb(int(hp.get("category_id", 15)), 42, ThemeFactory.COL_PRIMARY_SOFT))
			var htv: VBoxContainer = VBoxContainer.new()
			htv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hh.add_child(htv)
			htv.add_child(UiWidgets.make_label("%s（%d分）" % [String(hp["name"]), int(hp["weighted_score"])], 13, ThemeFactory.COL_TEXT, true))
			if total_cap > 0:
				htv.add_child(UiWidgets.make_label("库存 %d · 自有工厂单价 ¥%d → 售价 ¥%d" % [int(hp["stock"]), eff_c, int(hp["sell_price"])], 11, ThemeFactory.COL_MUTED))
			else:
				htv.add_child(UiWidgets.make_label("库存 %d · %s单价 ¥%d → 售价 ¥%d" % [int(hp["stock"]), af_name.left(6), ext_c, int(hp["sell_price"])], 11, ThemeFactory.COL_MUTED))
			var hbr: HBoxContainer = HBoxContainer.new()
			hbr.add_theme_constant_override("separation", 8)
			hv.add_child(hbr)
			var bp_f: Dictionary = MarketSim.restock_batch_profile(state)
			var fq1: int = int(bp_f["fac_small"])
			var fq2: int = int(bp_f["fac_large"])
			if total_cap > 0:
				var b120: Button = Button.new()
				b120.text = "工厂排产 +%d" % fq1
				if avail_cap < fq1:
					b120.disabled = true
					b120.tooltip_text = "本月剩余产能不足（需 %d / 剩 %d 台）" % [fq1, avail_cap]
					ThemeFactory.style_ghost_button(b120, ThemeFactory.COL_MUTED)
				else:
					ThemeFactory.style_accent_button(b120, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
					UiWidgets.apply_affordability(b120, state.cash, eff_c * fq1)
				b120.pressed.connect(func() -> void: on_action.call(FactorySim.produce_own_hardware(state, hpid, fq1), "cash"))
				hbr.add_child(b120)
				if avail_cap >= fq2:
					var b240: Button = Button.new()
					b240.text = "批量排产 +%d" % fq2
					ThemeFactory.style_ghost_button(b240, ThemeFactory.COL_TEAL)
					UiWidgets.apply_affordability(b240, state.cash, eff_c * fq2)
					b240.pressed.connect(func() -> void: on_action.call(FactorySim.produce_own_hardware(state, hpid, fq2), "cash"))
					hbr.add_child(b240)
				elif af_rem > 0:
					var ov_q: int = mini(int(active_foundry.get("batch_small", 40)), af_rem)
					var b_ov: Button = Button.new()
					b_ov.text = "委外补产 +%d" % ov_q
					b_ov.tooltip_text = "自有产能已满，临时委托【%s】补产（单价 ¥%d）" % [af_name, ext_c]
					ThemeFactory.style_ghost_button(b_ov, ThemeFactory.COL_AMBER_HOVER)
					UiWidgets.apply_affordability(b_ov, state.cash, ext_c * ov_q)
					b_ov.pressed.connect(func() -> void: on_action.call(FactorySim.commission_external_foundry(state, hpid, af_id, ov_q), "cash"))
					hbr.add_child(b_ov)
			else:
				var eb1: int = int(active_foundry.get("batch_small", 40))
				var eb2: int = int(active_foundry.get("batch_large", 80))
				var q1_eff: int = mini(eb1, af_rem)
				var q2_eff: int = mini(eb2, af_rem)
				var b_ext1: Button = Button.new()
				b_ext1.text = "委托代工 +%d" % (q1_eff if q1_eff > 0 else eb1)
				if af_rem <= 0:
					b_ext1.disabled = true
					b_ext1.tooltip_text = "本月【%s】代工配额已用尽（%s），可切换更高档代工厂或下月再产" % [af_name, ("该厂自身产能已接满" if int(active_foundry.get("own_remaining_cap", 0)) <= 0 else "共享外协池已用尽")]
					ThemeFactory.style_ghost_button(b_ext1, ThemeFactory.COL_MUTED)
				else:
					ThemeFactory.style_accent_button(b_ext1, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
					UiWidgets.apply_affordability(b_ext1, state.cash, ext_c * q1_eff)
					b_ext1.pressed.connect(func() -> void: on_action.call(FactorySim.commission_external_foundry(state, hpid, af_id, q1_eff), "cash"))
				hbr.add_child(b_ext1)
				var b_ext2: Button = Button.new()
				b_ext2.text = "批量代工 +%d" % (q2_eff if q2_eff > 0 else eb2)
				if af_rem <= q1_eff:
					b_ext2.disabled = true
					b_ext2.tooltip_text = "剩余代工配额不足大批量（剩 %d 台）" % af_rem
					ThemeFactory.style_ghost_button(b_ext2, ThemeFactory.COL_MUTED)
				else:
					ThemeFactory.style_ghost_button(b_ext2, ThemeFactory.COL_TEAL)
					UiWidgets.apply_affordability(b_ext2, state.cash, ext_c * q2_eff)
					b_ext2.pressed.connect(func() -> void: on_action.call(FactorySim.commission_external_foundry(state, hpid, af_id, q2_eff), "cash"))
				hbr.add_child(b_ext2)


static func _switch_factory_tab(roots: Array, btns: Array, labels: Array, idx: int, reset_scroll: bool = false) -> void:
	# 生产制造中心页签切换（对照设计稿 #12）：仅切换可见性与页签样式，不触发整面板重绘
	factory_tab = clampi(idx, 0, maxi(0, roots.size() - 1))
	for i in range(roots.size()):
		var r: Control = roots[i]
		if is_instance_valid(r):
			r.visible = (i == factory_tab)
	for j in range(btns.size()):
		var b: Button = btns[j]
		if not is_instance_valid(b):
			continue
		var is_act: bool = (j == factory_tab)
		if j < labels.size():
			b.text = ("✓ " if is_act else "") + String(labels[j])
		ThemeFactory.style_pill_tab(b, is_act, ThemeFactory.COL_TEAL)
	if reset_scroll and not roots.is_empty() and is_instance_valid(roots[0]):
		var sc: ScrollContainer = UiWidgets.resolve_modal_scroll(roots[0])
		if sc != null:
			sc.scroll_vertical = 0
