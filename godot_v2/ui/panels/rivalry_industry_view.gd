class_name RivalryIndustryView
extends RefCounted

# 商战中心「标准与洗牌」子视图（A1-a 行业标准之战 / A1-b 技术断崖转型 / A1-c 资本寒冬 6 折抄底）


static func render(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable = Callable(),
	ma_open: bool = false,
	on_action: Callable = Callable()
) -> void:
	var sum: Dictionary = IndustrySim.active_summary(state)
	var held_active: int = int(sum.get("standards_active_count", 0))
	var monthly_roy: int = int(sum.get("monthly_std_royalty", 0))
	var cliff_succ: int = int(sum.get("cliff_success_count", 0))
	var active_cliffs: int = int(sum.get("active_cliff_count", 0))
	var dist_cnt: int = int(sum.get("distressed_count", 0))

	box.add_child(UiWidgets.make_metric_triplet_bay([
		{
			"label": "已持行业标准",
			"value": "%d 项生效" % held_active,
			"sub": "月授权 %s" % ThemeFactory.fmt_compact_money(monthly_roy) if monthly_roy > 0 else "累计持标 %d 项" % int(sum.get("standards_held_count", 0)),
			"color": ThemeFactory.COL_PRIMARY if held_active > 0 else ThemeFactory.COL_TEXT,
		},
		{
			"label": "技术断崖转型",
			"value": "%d 次成功" % cliff_succ,
			"sub": "进行中 %d 项" % active_cliffs if active_cliffs > 0 else "跨品类继承口碑",
			"color": ThemeFactory.COL_AGENCY if (cliff_succ > 0 or active_cliffs > 0) else ThemeFactory.COL_TEXT,
		},
		{
			"label": "寒冬待购窗口",
			"value": "%d 家特惠" % dist_cnt,
			"sub": "6 折逆周期抄底" if dist_cnt > 0 else "2001/2008/2015/2022 触发",
			"color": ThemeFactory.COL_AMBER_HOVER if dist_cnt > 0 else ThemeFactory.COL_MUTED,
		},
	], true))

	_render_ecosystem_section(box, state, data, on_action)
	_render_overseas_section(box, state, data, on_action)
	_render_wonders_section(box, state, data, on_action)
	_render_standards_section(box, state, data, sum)
	_render_cliff_section(box, state, data)
	_render_winter_section(box, state, data, on_tab, ma_open)


static func _render_ecosystem_section(box: VBoxContainer, state: GameState, data: DataLoader, on_action: Callable) -> void:
	box.add_child(UiWidgets.make_section_header(
		"平台开放生态（2014+ 开发者护城河）",
		"Lv1 开放 SDK → Lv2 云应用市场 → Lv3 生态底座标准：吸引第三方开发者分成，并为全系自研构筑 +6%/+12%/+18% 需求护城河"
	))
	var eco: Dictionary = IndustrySim.ecosystem_upgrade_info(state, data)
	var lv: int = int(eco.get("level", 0))
	var is_max: bool = bool(eco.get("is_max", false))
	var can_up: bool = bool(eco.get("can_upgrade", false))
	var shield_pct: int = int(eco.get("shield_pct", 0))
	var devs: int = int(eco.get("devs", 0))
	var rev_tot: int = int(eco.get("revenue_total", 0))
	var acc_c: Color = ThemeFactory.COL_PRIMARY if lv > 0 else ThemeFactory.COL_AGENCY
	var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(acc_c, ThemeFactory.COL_SURFACE_SAGE if lv > 0 else ThemeFactory.COL_SURFACE, false, 12, 10)
	box.add_child(card)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	card.add_child(hb)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	var ttl_hb: HBoxContainer = HBoxContainer.new()
	ttl_hb.add_theme_constant_override("separation", 8)
	vb.add_child(ttl_hb)
	ttl_hb.add_child(UiWidgets.make_label("🌐 Lv%d · %s" % [lv, String(eco.get("level_name", "未建平台生态"))], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
	if shield_pct > 0:
		ttl_hb.add_child(UiWidgets.make_badge("需求护城河 +%d%%" % shield_pct, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
	if devs > 0:
		ttl_hb.add_child(UiWidgets.make_badge("开发者 %d 人" % devs, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))

	var meta_s: String = "累计生态分成 %s · 持续研发高分自研可稳定吸引第三方开发者（缺自研迭代将流失 10%%/月）" % ThemeFactory.fmt_compact_money(rev_tot)
	if not is_max:
		var nxt_nm: String = String(eco.get("next_name", ""))
		var nxt_sh: int = int(eco.get("next_shield_pct", 0))
		var nxt_m: int = int(eco.get("next_maint", 0))
		var f_net: int = int(eco.get("next_first_net", 0))
		var be_devs: int = int(eco.get("next_breakeven_devs", 100))
		var f_net_txt: String = ("+%s" % ThemeFactory.fmt_compact_money(f_net)) if f_net >= 0 else ("首月培育投入 %s" % ThemeFactory.fmt_compact_money(f_net))
		meta_s = "下一阶 Lv%d【%s】：护城河 +%d%% · 月运维 %s（%s · 约 %d 名开发者转正盈利）· 累计分成 %s" % [
			int(eco.get("next_level", lv + 1)), nxt_nm, nxt_sh, ThemeFactory.fmt_compact_money(nxt_m), f_net_txt, be_devs, ThemeFactory.fmt_compact_money(rev_tot)
		]
	var ml: Label = UiWidgets.make_label(meta_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(ml)
	if not is_max and not can_up:
		var blk_l: Label = UiWidgets.make_label("解锁条件：%s" % String(eco.get("block_reason", "")), ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true)
		blk_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(blk_l)

	var btn_up: Button = Button.new()
	btn_up.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_up.custom_minimum_size = Vector2(156, ThemeFactory.eff_btn_height(36.0))
	if is_max:
		btn_up.text = "✓ 已臻最高生态"
		btn_up.disabled = true
		ThemeFactory.style_role_button(btn_up, "neutral", 7)
	else:
		var cost_s: String = ThemeFactory.fmt_compact_money(int(eco.get("next_cost", 0)))
		btn_up.text = "升Lv%d · %s" % [int(eco.get("next_level", lv + 1)), cost_s]
		btn_up.tooltip_text = "升级开放平台至 Lv%d【%s】（需投入 %s）" % [int(eco.get("next_level", lv + 1)), String(eco.get("next_name", "")), cost_s]
		btn_up.disabled = not can_up
		ThemeFactory.style_role_button(btn_up, "positive" if can_up else "neutral", 7)
		if can_up:
			UiWidgets.attach_button_juice(btn_up)
		btn_up.pressed.connect(func() -> void:
			var res: Dictionary = IndustrySim.upgrade_ecosystem(state, data)
			if on_action.is_valid():
				on_action.call(res, "overseas_bell" if bool(res.get("ok", false)) else "alert")
		)
	hb.add_child(btn_up)


static func _render_overseas_section(box: VBoxContainer, state: GameState, data: DataLoader, on_action: Callable) -> void:
	box.add_child(UiWidgets.make_section_header(
		"全球化出海远征（2016+ 国际市场）",
		"面向东南亚 / 欧洲合规 / 北美核心市场开拓海外业务，按在售自研毛利创收高溢价海外营收（已累计 %s）" % ThemeFactory.fmt_compact_money(state.overseas_revenue_total)
	))
	var regions: Array = IndustrySim.overseas_market_info(state, data)
	var vp_w_ov: float = box.get_viewport_rect().size.x if box.is_inside_tree() else 1366.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w_ov, 3, 300.0)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	for r_v in regions:
		var r: Dictionary = r_v as Dictionary
		var rid: String = String(r.get("id", ""))
		var expanded: bool = bool(r.get("expanded", false))
		var can_exp: bool = bool(r.get("can_expand", false))
		var cost_s: String = ThemeFactory.fmt_compact_money(int(r.get("cost", 0)))
		var acc_c: Color = ThemeFactory.COL_PRIMARY if expanded else (ThemeFactory.COL_AGENCY if can_exp else ThemeFactory.COL_BORDER)
		var rc: PanelContainer = UiWidgets.make_card(acc_c, ThemeFactory.COL_SURFACE_SAGE if expanded else ThemeFactory.COL_SURFACE)
		rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rc)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		rc.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		vb.add_child(top_r)
		var nm_l: Label = UiWidgets.make_label("🌏 %s" % String(r.get("short_name", rid)), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(nm_l)
		var badge_txt: String = "✓ 已落地" if expanded else ("%d年解锁" % int(r.get("unlock_year", 2016)))
		top_r.add_child(UiWidgets.make_badge(badge_txt, ThemeFactory.COL_PRIMARY_SOFT if expanded else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_PRIMARY if expanded else ThemeFactory.COL_TEXT_SUB))

		var nd_def: Dictionary = GlobalTradeSim.NODES.get(rid, {}) as Dictionary
		var eff_t: float = GlobalTradeSim.node_effective_tariff(state, rid, "ocean") * 100.0
		var desc_l: Label = UiWidgets.make_label("%s · 当地售价溢价 ×%.2f · 品牌容量 %.0f%% · 海运关税 %.0f%%" % [
			String(r.get("name", "")), float(nd_def.get("pi", 1.15)), float(nd_def.get("mu", 0.20)) * 100.0, eff_t
		], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(desc_l)

		var gnd_ov: Dictionary = GlobalTradeSim.ensure_nodes(state).get(rid, {}) as Dictionary
		var already_exp_ui: bool = bool(gnd_ov.get("export_open", false))
		var aff_hint: String = String(r.get("affinity_hint", ""))
		var trade_stat_txt: String = ("全球贸易品牌驻地运行中 · 上月净结 %s%s" % [ThemeFactory.fmt_compact_money(int(gnd_ov.get("last_net", 0))), " · 海外仓已建" if bool(gnd_ov.get("warehouse", false)) else ""]) if expanded else ("外贸出口已通 · 仅需补海外仓差价升级【品牌直营驻地】（容量翻倍）" if already_exp_ui else "一步开通【全球贸易】出口 + 海外仓品牌直营驻地（与贸易面板同价联动）")
		var maint_l: Label = UiWidgets.make_label(trade_stat_txt, ThemeFactory.FONT_META, ThemeFactory.COL_PRIMARY if expanded else ThemeFactory.COL_TEXT_SUB)
		maint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(maint_l)
		if not aff_hint.is_empty():
			var aff_l: Label = UiWidgets.make_label("适配赛道：%s" % aff_hint, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
			aff_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(aff_l)

		if not expanded and not can_exp:
			var bl: Label = UiWidgets.make_label(String(r.get("block_reason", "")), ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER)
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(bl)

		var act_row: HBoxContainer = HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 6)
		vb.add_child(act_row)
		var btn_ex: Button = Button.new()
		btn_ex.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
		btn_ex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if expanded:
			btn_ex.text = "✓ 运行中"
			btn_ex.disabled = true
			ThemeFactory.style_role_button(btn_ex, "neutral", 7)
			act_row.add_child(btn_ex)
			var wd_rid: String = rid
			var btn_wd: Button = UiWidgets.make_confirm_action_button(
				"撤出止损",
				"确认撤出该区？",
				func() -> void:
					var w_res: Dictionary = IndustrySim.withdraw_overseas_market(state, wd_rid)
					if on_action.is_valid():
						on_action.call(w_res, "click" if bool(w_res.get("ok", false)) else "alert"),
				"danger", 3.0, ThemeFactory.eff_btn_height(34.0))
			btn_wd.tooltip_text = "撤出【%s】海外市场与全球贸易品牌节点（保留历史营收，日后可重新开拓）" % String(r.get("name", rid))
			btn_wd.custom_minimum_size = Vector2(104, ThemeFactory.eff_btn_height(34.0))
			act_row.add_child(btn_wd)
		else:
			btn_ex.text = "开拓出海 · %s" % cost_s
			btn_ex.tooltip_text = "开拓【%s】海外市场（投入 %s）" % [String(r.get("name", rid)), cost_s]
			btn_ex.disabled = not can_exp
			ThemeFactory.style_role_button(btn_ex, "primary" if can_exp else "neutral", 7)
			if can_exp:
				UiWidgets.attach_button_juice(btn_ex)
			var cap_rid: String = rid
			btn_ex.pressed.connect(func() -> void:
				var res: Dictionary = IndustrySim.expand_overseas_market(state, data, cap_rid)
				if on_action.is_valid():
					on_action.call(res, "overseas_bell" if bool(res.get("ok", false)) else "alert")
			)
			act_row.add_child(btn_ex)


static func _cat_names(data: DataLoader, cats: Array) -> String:
	var out: PackedStringArray = PackedStringArray()
	for cid_v in cats:
		var cid: int = int(cid_v)
		var c: Dictionary = data.categories_by_id.get(cid, {}) if data != null else {}
		var nm: String = String(c.get("name", "赛道#%d" % cid))
		out.append(nm.split("/")[0].strip_edges())
	return " / ".join(out)


static func _render_wonders_section(box: VBoxContainer, state: GameState, data: DataLoader, on_action: Callable) -> void:
	var built_n: int = state.wonders_built.size()
	box.add_child(UiWidgets.make_section_header(
		"战略产业奇观（2016+ · 已竣工 %d/3）" % built_n,
		"回收后期盈余现金的国家级产业工程，竣工后在 3D 沙盘主总部同步点亮专属光冠与天际线升阶，并计入终局评级（+2/座）"
	))
	var wonders: Array = IndustrySim.wonder_info(state, data)
	var vp_w_wd: float = box.get_viewport_rect().size.x if box.is_inside_tree() else 1366.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w_wd, 3, 300.0)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	for w_v in wonders:
		var w: Dictionary = w_v as Dictionary
		var wid: String = String(w.get("id", ""))
		var built: bool = bool(w.get("built", false))
		var can_b: bool = bool(w.get("can_build", false))
		var cost_s: String = ThemeFactory.fmt_compact_money(int(w.get("cost", 0)))
		var maint_s: String = ThemeFactory.fmt_compact_money(int(w.get("maint", 0)))
		var acc_c: Color = ThemeFactory.COL_GOLD if built else (ThemeFactory.COL_AGENCY if can_b else ThemeFactory.COL_BORDER)
		var wc: PanelContainer = UiWidgets.make_card(acc_c, ThemeFactory.COL_AMBER_SOFT if built else ThemeFactory.COL_SURFACE_RAISED)
		wc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(wc)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		wc.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		vb.add_child(top_r)
		var nm_l: Label = UiWidgets.make_label("★ %s" % String(w.get("short_name", wid)), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(nm_l)
		top_r.add_child(UiWidgets.make_badge(
			"✓ 已落成" if built else ("%d年解锁" % int(w.get("unlock_year", 2016))),
			ThemeFactory.COL_GOLD if built else ThemeFactory.COL_SURFACE_SOFT,
			ThemeFactory.COL_BRAND_NAVY if built else ThemeFactory.COL_TEXT_SUB
		))

		var eff_l: Label = UiWidgets.make_label(String(w.get("effect_summary", "")), ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if built else ThemeFactory.COL_AGENCY_DARK, true)
		eff_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(eff_l)
		if wid == "chip_fab":
			var savings := 0
			var units := 0
			for product in state.own_products:
				if product.get("kind", "") != "hardware" or product.get("retired", false):
					continue
				var qty := int(product.get("store_last_month_sold", 0))
				if qty <= 0:
					continue
				var normal := OperationsSim.restock_unit_cost(state, product, 0.0)
				var with_fab := OperationsSim.restock_unit_cost(state, product, 0.10)
				savings += qty * (int(normal.unit_cost) - int(with_fab.unit_cost))
				units += qty
			var net := savings - int(w.maint)
			var estimate := UiWidgets.make_label("按上月零售补产 %d 台，预计节省 %s/月，扣运维后 %s。未计订单和建造款。" % [units, ThemeFactory.fmt_money(savings), ThemeFactory.fmt_money(net)], ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if net >= 0 else ThemeFactory.COL_RED_DARK, true)
			estimate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(estimate)
		var d_l: Label = UiWidgets.make_label("%s（月运维 %s）" % [String(w.get("desc", "")), maint_s], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		d_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(d_l)
		if not built and not can_b:
			var blk_l: Label = UiWidgets.make_label(String(w.get("block_reason", "")), ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER)
			blk_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(blk_l)

		var btn_w: Button = Button.new()
		btn_w.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
		if built:
			btn_w.text = "✓ 已点亮天际线"
			btn_w.disabled = true
			ThemeFactory.style_role_button(btn_w, "neutral", 7)
		else:
			btn_w.text = "立项投建 · %s" % cost_s
			btn_w.disabled = not can_b
			ThemeFactory.style_role_button(btn_w, "gold" if can_b else "neutral", 7)
			if can_b:
				UiWidgets.attach_button_juice(btn_w)
			var wid_cap: String = wid
			btn_w.pressed.connect(func() -> void:
				var w_res: Dictionary = IndustrySim.build_wonder(state, data, wid_cap)
				if on_action.is_valid():
					on_action.call(w_res, "fanfare" if bool(w_res.get("ok", false)) else "alert")
			)
		vb.add_child(btn_w)


static func _render_standards_section(box: VBoxContainer, state: GameState, data: DataLoader, sum: Dictionary) -> void:
	box.add_child(UiWidgets.make_section_header(
		"行业标准之战与持标授权（Standards War）",
		"1997 / 2003 / 2012 / 2019 四次定标窗口：胜方持标 96 月抽友商 4% 标准授权费 + 竞争力 +6%，败方受罚 24–36 月"
	))
	var active_war: Dictionary = sum.get("active_war", {}) as Dictionary
	var held: Array = IndustrySim.get_standards_held(state)
	var wars: Array = IndustrySim.get_standard_wars(state)

	if not active_war.is_empty():
		var share_pct: int = clampi(int(round(float(active_war.get("share", 0.0)) * 100.0)), 0, 100)
		var rem_m: int = maxi(0, int(active_war.get("end_turn", state.turn_index)) - state.turn_index)
		var bar_col: Color = ThemeFactory.COL_PRIMARY if share_pct >= 55 else (ThemeFactory.COL_RED if share_pct <= 40 else ThemeFactory.COL_AMBER)
		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(bar_col, ThemeFactory.COL_SURFACE_RAISED, false, 12, 10)
		box.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var hdr: HBoxContainer = HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		vb.add_child(hdr)
		var ttl: Label = UiWidgets.make_label("🔥 进行中 · %s" % String(active_war.get("name", "行业标准")), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hdr.add_child(ttl)
		var mode_s: String = "联盟基金" if String(active_war.get("mode", "")) == "fund" else "专利结盟"
		hdr.add_child(UiWidgets.make_badge(mode_s, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
		hdr.add_child(UiWidgets.make_badge("剩 %d 月定标" % rem_m, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

		var cats_l: Label = UiWidgets.make_label("竞争赛道：%s · 我方积分 %.1f vs 对手 %.1f（≥55%% 必胜 / ≤40%% 必败）" % [
			_cat_names(data, active_war.get("cats", []) as Array),
			float(active_war.get("p_score", 0.0)),
			float(active_war.get("r_score", 0.0)),
		], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		cats_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(cats_l)

		var bar_row: HBoxContainer = HBoxContainer.new()
		bar_row.add_theme_constant_override("separation", 8)
		vb.add_child(bar_row)
		bar_row.add_child(UiWidgets.make_label("实时份额", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true))
		var pb: ProgressBar = ProgressBar.new()
		pb.max_value = 100.0
		pb.value = float(share_pct)
		pb.show_percentage = false
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 12)
		pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 6, 1, 0, 0))
		pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(bar_col, bar_col, 6, 0, 0, 0))
		bar_row.add_child(pb)
		bar_row.add_child(UiWidgets.make_label("%d%%" % share_pct, ThemeFactory.FONT_BODY, bar_col, true))

	for w_v in wars:
		var w: Dictionary = w_v as Dictionary
		if String(w.get("status", "")) == "lost" and int(w.get("loser_until", -1)) >= state.turn_index:
			var pen_m: int = int(w.get("loser_until", 0)) - state.turn_index
			var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
			box.add_child(pc)
			var pl: Label = UiWidgets.make_label("⚠ 标准失利承压【%s】：需缴纳 2%% 营收授权费（剩 %d 月），相关赛道需求受压。" % [
				String(w.get("name", "行业标准")), pen_m
			], ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true)
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pc.add_child(pl)

	if not held.is_empty():
		for sh_v in held:
			var sh: Dictionary = sh_v as Dictionary
			var until_t: int = int(sh.get("until_turn", -1))
			var is_act: bool = until_t >= state.turn_index
			var sc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if is_act else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_SAGE if is_act else ThemeFactory.COL_SURFACE)
			box.add_child(sc)
			var shb: HBoxContainer = HBoxContainer.new()
			shb.add_theme_constant_override("separation", 10)
			sc.add_child(shb)
			var svb: VBoxContainer = VBoxContainer.new()
			svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			svb.add_theme_constant_override("separation", 2)
			shb.add_child(svb)
			svb.add_child(UiWidgets.make_label("★ 持标 · %s" % String(sh.get("name", "行业标准")), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
			var s_sub: Label = UiWidgets.make_label("覆盖赛道：%s · 上月授权费 %s · 竞争力 +6%%" % [
				_cat_names(data, sh.get("cats", []) as Array),
				ThemeFactory.fmt_compact_money(int(sh.get("last_monthly_royalty", 0))),
			], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
			s_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			svb.add_child(s_sub)
			var badge_txt: String = ("生效中 · 剩%d月" % maxi(0, until_t - state.turn_index)) if is_act else "历史持标(已届满)"
			shb.add_child(UiWidgets.make_badge(badge_txt, ThemeFactory.COL_PRIMARY_SOFT if is_act else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_PRIMARY if is_act else ThemeFactory.COL_MUTED))
	elif active_war.is_empty():
		box.add_child(UiWidgets.make_empty_state(
			"当前暂无进行中或已持有的行业标准",
			"进入 1997 / 2003 / 2012 / 2019 年标准窗口后将弹出定标抉择；提前研发相关赛道精品并与友商结盟可显著拉高胜率。",
			"rivalry"
		))


static func _render_cliff_section(box: VBoxContainer, state: GameState, data: DataLoader) -> void:
	box.add_child(UiWidgets.make_section_header(
		"技术断崖与代际转型（Tech Cliff）",
		"传统硬件进入退潮巅峰时触发：可选择顺势收割、押注继任赛道继承口碑，或 85 折并购继任赛道头部友商"
	))
	var cliffs: Dictionary = IndustrySim.get_cliff_decisions(state)
	if cliffs.is_empty():
		box.add_child(UiWidgets.make_empty_state(
			"暂未触发技术断崖抉择",
			"当汉卡(1994)、软驱(2002)、Modem(2004)、声网卡(2007)、光驱(2010) 步入退潮巅峰且我方有在售主力产品时将自动触发。"
		))
		return
	for ck_v in cliffs.keys():
		var ck: String = String(ck_v)
		var cd: Dictionary = cliffs[ck] as Dictionary
		var old_c: Dictionary = data.categories_by_id.get(int(ck), {}) if data != null else {}
		var succ_c: Dictionary = data.categories_by_id.get(int(cd.get("successor_id", -1)), {}) if data != null else {}
		var old_nm: String = String(old_c.get("name", "旧赛道")).split("/")[0]
		var succ_nm: String = String(succ_c.get("name", "继任赛道")).split("/")[0]
		var ch_idx: int = int(cd.get("choice", 0))
		var ch_txt: String = "顺势收割 (+10%价格容忍)" if ch_idx == 0 else ("押注继任 (+20%研速/跨品继承)" if ch_idx == 1 else "85折并购领头羊")
		var resolved: bool = bool(cd.get("resolved", false))
		var success: bool = bool(cd.get("success", false))
		var win_s: int = int(cd.get("window_start", maxi(int(cd.get("trigger_turn", 0)), int(succ_c.get("unlock_month", 0)))))
		var rem_m: int = maxi(0, win_s + IndustrySim.CLIFF_SUCCESS_WINDOW - state.turn_index)
		var acc_c: Color = ThemeFactory.COL_PRIMARY if success else (ThemeFactory.COL_MUTED if resolved else ThemeFactory.COL_AGENCY)
		var cc: PanelContainer = UiWidgets.make_card(acc_c, ThemeFactory.COL_SURFACE_SAGE if success else ThemeFactory.COL_SURFACE)
		box.add_child(cc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		cc.add_child(hb)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		vb.add_child(UiWidgets.make_label("%s → %s · %s" % [old_nm, succ_nm, ch_txt], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
		var sub_s: String = "已在 24 个月内推出 ≥75 分继任自研，生态转型成功！" if success else ("24 个月转型窗口已结束" if resolved else "24 个月内上市 ≥75 分【%s】自研即可完成转型（剩 %d 月）" % [succ_nm, rem_m])
		var sub_l: Label = UiWidgets.make_label(sub_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sub_l)
		var st_badge: String = "✓ 转型成功" if success else ("已结束" if resolved else "冲刺中 · 剩%d月" % rem_m)
		hb.add_child(UiWidgets.make_badge(st_badge, ThemeFactory.COL_PRIMARY_SOFT if success else ThemeFactory.COL_AGENCY_SOFT, acc_c))


static func _render_winter_section(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	ma_open: bool
) -> void:
	box.add_child(UiWidgets.make_section_header(
		"资本寒冬洗牌与特惠并购名单（Capital Winter）",
		"2001 / 2008 / 2015 / 2022 寒冬年 3 月弱势友商 6 折待售（6 月有效）；断崖并购目标享 85 折"
	))
	if IndustrySim.get_winter_credit_penalty_year(state) == state.year:
		var wc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		box.add_child(wc)
		var wl: Label = UiWidgets.make_label("⚠ 寒冬授信收缩：本年度寒冬压力测试现金不足 6 月固定支出，%d 年银行授信额度暂收紧 -30%%。" % state.year, ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true)
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wc.add_child(wl)

	var distressed: Dictionary = IndustrySim.get_winter_distressed_rivals(state)
	var cliff_disc: Dictionary = IndustrySim.get_cliff_buyout_discounts(state)
	var targets: Array = []
	for rv_v in RivalAiSim.active_rivals(state):
		var rv: Dictionary = rv_v as Dictionary
		var rvid: int = int(rv.get("id", -1))
		var rk: String = str(rvid)
		var w_until: int = int(distressed.get(rk, -1))
		var c_until: int = int(cliff_disc.get(rk, -1))
		if w_until >= state.turn_index or c_until >= state.turn_index:
			targets.append({"rv": rv, "w_until": w_until, "c_until": c_until})

	if targets.is_empty():
		box.add_child(UiWidgets.make_empty_state(
			"当前暂无寒冬 6 折或断崖 85 折待售友商",
			"留足 ≥6 个月固定支出的现金储备，在 2001 / 2008 / 2015 / 2022 年资本寒冬中即可 6 折逆周期抄底濒危友商！"
		))
		return

	for item_v in targets:
		var item: Dictionary = item_v as Dictionary
		var rv: Dictionary = item["rv"] as Dictionary
		var rvid: int = int(rv.get("id", -1))
		var w_until: int = int(item["w_until"])
		var c_until: int = int(item["c_until"])
		var is_w: bool = w_until >= state.turn_index
		var rem_m: int = maxi(0, (w_until if is_w else c_until) - state.turn_index)
		var pv: Dictionary = RivalrySim.ma_buyout_preview(state, data, rvid)
		var price_s: String = ThemeFactory.fmt_compact_money(int(pv.get("buyout_price", 0))) if bool(pv.get("ok", false)) else "待估"
		var rc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER_HOVER if is_w else ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_WARM)
		box.add_child(rc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		rc.add_child(hb)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		vb.add_child(UiWidgets.make_label("%s · 声望 %d · 参考报价 %s" % [String(rv.get("name", "友商")), int(rv.get("reputation", 25)), price_s], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
		vb.add_child(UiWidgets.make_label("资金储备 %s · 窗口剩余 %d 个月" % [ThemeFactory.fmt_compact_money(int(rv.get("cash", 0))), rem_m], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))
		var d_tag: String = "寒冬 6 折抄底" if is_w else "断崖 85 折特惠"
		hb.add_child(UiWidgets.make_badge(d_tag, ThemeFactory.COL_AMBER_SOFT if is_w else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AMBER_HOVER if is_w else ThemeFactory.COL_AGENCY_DARK))
		if ma_open and on_tab.is_valid():
			var b_go: Button = Button.new()
			b_go.text = "去并购 →"
			b_go.custom_minimum_size = Vector2(96, ThemeFactory.eff_btn_height(32.0))
			ThemeFactory.style_role_button(b_go, "gold", 7)
			UiWidgets.attach_button_juice(b_go)
			b_go.pressed.connect(func() -> void: on_tab.call(2))
			hb.add_child(b_go)
