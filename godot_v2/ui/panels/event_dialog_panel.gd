class_name EventDialogPanel
extends RefCounted

# 时代号外抉择 (#13)、办公室汇报、自研新品上市揭晓盛典 (#20 左) 与月度核心经营快报汇总 (#20 右)


static func _resolve_era_art_key(ev: Dictionary, ev_id: String, chain_tag: String, title_s: String) -> String:
	var raw_art_key: Variant = ev.get("art_key", "")
	var explicit_key: String = String(raw_art_key).strip_edges() if raw_art_key != null else ""
	if not explicit_key.is_empty():
		return explicit_key
	var id_l: String = ev_id.to_lower()
	var hay: String = ("%s %s %s" % [id_l, chain_tag.to_lower(), title_s.to_lower()])
	if id_l.find("winter_") >= 0 or id_l.find("dotcom") >= 0 or id_l.find("gfc") >= 0 or id_l.find("asian_crisis") >= 0 \
			or hay.find("寒冬") >= 0 or hay.find("泡沫") >= 0 or hay.find("金融海啸") >= 0 or hay.find("金融风暴") >= 0:
		return "event_dotcom_winter"
	if id_l.find("ipo") >= 0 or id_l.find("stock_exchange") >= 0 or id_l.find("star_market") >= 0 \
			or hay.find("上市") >= 0 or hay.find("敲钟") >= 0 or hay.find("开市") >= 0:
		return "event_ipo_gong"
	if id_l.find("chip") >= 0 or id_l.find("std_") >= 0 or id_l.find("supply") >= 0 or id_l.find("xinchuang") >= 0 \
			or hay.find("芯片") >= 0 or hay.find("光刻") >= 0 or hay.find("半导体") >= 0 or hay.find("标准") >= 0 or hay.find("核心器件") >= 0:
		return "event_chip_breakthrough"
	var has_ai_kw: bool = id_l.find("_ai") >= 0 or id_l.find("llm") >= 0 or id_l.find("agi") >= 0 or id_l.find("alphago") >= 0 \
			or id_l.find("gpu") >= 0 or id_l.find("quantum") >= 0 or id_l.find("hundred_models") >= 0 or id_l.find("agent") >= 0 \
			or hay.find("大模型") >= 0 or hay.find("算力") >= 0 or hay.find("深度学习") >= 0 or hay.find("智能体") >= 0 or hay.find("量子") >= 0 \
			or id_l.split("_").has("ai")
	if has_ai_kw:
		return "event_ai_compute"
	if id_l.find("mobile") >= 0 or id_l.find("touch_dawn") >= 0 or id_l.find("app_store") >= 0 or id_l.find("3g") >= 0 or id_l.find("5g") >= 0 \
			or hay.find("移动") >= 0 or hay.find("3g") >= 0 or hay.find("4g") >= 0 or hay.find("5g") >= 0 or hay.find("手机") >= 0 or hay.find("智能终端") >= 0:
		return "event_mobile_wave"
	if id_l.find("cloud") >= 0 or hay.find("生态") >= 0 or hay.find("平台") >= 0 or hay.find("云") >= 0:
		return "event_ai_compute"
	return ""


static func _resolve_era_stamp(ev_id: String, chain_tag: String, title_s: String, is_danger: bool) -> Dictionary:
	if is_danger:
		return {"text": "⚠ 危急", "color": ThemeFactory.COL_RED}
	var id_l: String = ev_id.to_lower()
	var hay: String = ("%s %s %s" % [id_l, chain_tag.to_lower(), title_s.to_lower()])
	if id_l.find("std_") >= 0 or hay.find("标准之战") >= 0 or hay.find("标准") >= 0:
		return {"text": "⚡ 标准之战", "color": ThemeFactory.COL_GOLD_DARK}
	if id_l.find("winter_") >= 0 or id_l.find("dotcom") >= 0 or id_l.find("gfc") >= 0 or id_l.find("asian_crisis") >= 0 \
			or hay.find("寒冬") >= 0 or hay.find("金融海啸") >= 0 or hay.find("金融风暴") >= 0 or hay.find("泡沫") >= 0:
		return {"text": "❄ 资本寒冬", "color": ThemeFactory.COL_AGENCY_DARK}
	if id_l.find("overseas") >= 0 or id_l.find("wto") >= 0 or hay.find("出海") >= 0 or hay.find("海外") >= 0 or hay.find("跨境") >= 0 or hay.find("亚太") >= 0:
		return {"text": "🌏 出海远征", "color": ThemeFactory.COL_TEAL}
	if id_l.find("platform") >= 0 or id_l.find("eco") >= 0 or hay.find("平台生态") >= 0 or hay.find("生态") >= 0 or hay.find("超级应用") >= 0:
		return {"text": "🌐 平台生态", "color": ThemeFactory.COL_PRIMARY}
	return {"text": "★ 时代号外", "color": ThemeFactory.COL_NEWSPRINT_SEAL}


static func render_era_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	var ev: Dictionary = state.pending_era_event
	if ev.is_empty():
		box.add_child(UiWidgets.make_label("暂无待决定的时代事件，可关闭本窗口继续经营。", 13, ThemeFactory.COL_MUTED))
		return
	var ev_year: int = int(ev.get("year", state.year))
	var ev_id: String = String(ev.get("id", ""))
	var ev_theme: String = String(ev.get("theme", ""))
	var raw_chain_tag: Variant = ev.get("chain_tag", "")
	var chain_tag: String = String(raw_chain_tag) if raw_chain_tag != null else ""
	var is_danger: bool = (ev_theme == "danger") or ev_id.begins_with("liquidity_crisis") or (chain_tag == "财务危急")
	if is_danger:
		var danger_bar: PanelContainer = PanelContainer.new()
		var d_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED, 9, 1, 12, 8, 0)
		d_sb.border_width_left = 4
		danger_bar.add_theme_stylebox_override("panel", d_sb)
		box.add_child(danger_bar)
		var d_hb: HBoxContainer = HBoxContainer.new()
		d_hb.add_theme_constant_override("separation", 10)
		danger_bar.add_child(d_hb)
		d_hb.add_child(UiWidgets.make_badge("⚠ 财务危急警报", ThemeFactory.COL_RED, Color.WHITE))
		var d_msg: Label = UiWidgets.make_label("现金流已触及生死警戒线（当前现金 %s），请立即拍板流动性处置方案！" % ThemeFactory.fmt_compact_money(state.cash), 12, ThemeFactory.COL_RED_DARK, true)
		d_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_hb.add_child(d_msg)
	var title_s: String = String(ev.get("title", ""))
	var art_key: String = _resolve_era_art_key(ev, ev_id, chain_tag, title_s)
	var b_tex: Texture2D = ThemeFactory.get_era_banner_tex(ev_year, art_key)
	if b_tex != null:
		var art_frame: PanelContainer = PanelContainer.new()
		art_frame.custom_minimum_size = Vector2(0, 156)
		art_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		art_frame.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_RED if is_danger else ThemeFactory.COL_CARD_BORDER, 11, 2 if is_danger else 1, 0, 0, 4))
		box.add_child(art_frame)

		var art_ov: Control = Control.new()
		art_frame.add_child(art_ov)

		var tr: TextureRect = TextureRect.new()
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.texture = b_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art_ov.add_child(tr)

		var badge_row: HBoxContainer = HBoxContainer.new()
		badge_row.position = Vector2(12, 10)
		badge_row.add_theme_constant_override("separation", ThemeFactory.SPACE_SM)
		art_ov.add_child(badge_row)

		var badge_tag: PanelContainer = UiWidgets.make_badge("【危急处置 · %d】" % ev_year if is_danger else "【时代号外 · %d】" % ev_year, ThemeFactory.COL_RED if is_danger else ThemeFactory.COL_SURFACE, Color.WHITE if is_danger else ThemeFactory.COL_BRAND_NAVY)
		badge_row.add_child(badge_tag)

		if not chain_tag.is_empty():
			var chain_badge: PanelContainer = UiWidgets.make_badge(chain_tag, ThemeFactory.COL_RED_DARK if is_danger else ThemeFactory.COL_GOLD, Color.WHITE if is_danger else ThemeFactory.COL_BRAND_NAVY)
			badge_row.add_child(chain_badge)

		# 插画框右上角非重叠斜角动态印章（锚定右上角，不与左侧徽章或下方正文重叠）
		var stamp_info: Dictionary = _resolve_era_stamp(ev_id, chain_tag, title_s, is_danger)
		var stamp: UiWidgets.AngledClearStamp = UiWidgets.AngledClearStamp.new(
			String(stamp_info["text"]),
			stamp_info["color"] as Color
		)
		stamp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		stamp.offset_left = -98.0
		stamp.offset_right = -12.0
		stamp.offset_top = 10.0
		stamp.offset_bottom = 46.0
		stamp.pivot_offset = Vector2(43.0, 18.0)
		art_ov.add_child(stamp)
		if DisplayServer.get_name() != "headless":
			stamp.scale = Vector2(1.42, 1.42)
			stamp.modulate.a = 0.0
			var stw: Tween = stamp.create_tween().set_parallel(true)
			stw.tween_property(stamp, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			stw.tween_property(stamp, "modulate:a", 1.0, 0.12)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 5)
	box.add_child(title_box)
	var era_ttl: Label = UiWidgets.make_label(String(ev.get("title", "")), ThemeFactory.FONT_HERO, ThemeFactory.COL_RED_DARK if is_danger else ThemeFactory.COL_TEXT, true)
	era_ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(era_ttl)
	var dl: Label = UiWidgets.make_label(String(ev.get("desc", "")), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(dl)
	var era_note_s: String = String(ev.get("era_note", "")).strip_edges()
	if not era_note_s.is_empty():
		var en_bar: PanelContainer = PanelContainer.new()
		var en_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_BORDER, 7, 1, 10, 5, 0)
		en_sb.border_width_left = 3
		en_bar.add_theme_stylebox_override("panel", en_sb)
		title_box.add_child(en_bar)
		var en_l: Label = UiWidgets.make_label("时代回声 · " + era_note_s, ThemeFactory.FONT_META, ThemeFactory.COL_AGENCY_DARK, false)
		en_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		en_bar.add_child(en_l)

	var choices: Array = ev.get("choices", [])
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var act_s: String = String(ch.get("action", ""))
		var raw_lbl: String = String(ch.get("label", "确定")).replace("-¥", "−¥").replace("- ", "−")
		var accent_c: Color = ThemeFactory.COL_RED if act_s == "liquidity_hold" else (ThemeFactory.COL_GOLD if i == 0 else (ThemeFactory.COL_PRIMARY if i == 1 else ThemeFactory.COL_AGENCY))
		var main_title: String = raw_lbl
		var effect_chips: Array = []
		var lp: int = raw_lbl.find("（")
		var rp: int = raw_lbl.rfind("）")
		if lp < 0:
			lp = raw_lbl.find("(")
			rp = raw_lbl.rfind(")")
		if lp > 0 and rp > lp:
			main_title = raw_lbl.left(lp).strip_edges()
			var inner_s: String = raw_lbl.substr(lp + 1, rp - lp - 1)
			for tok in inner_s.replace("，", "·").replace("、", "·").replace("；", "·").replace(", ", "·").split("·"):
				var ts: String = tok.strip_edges()
				if not ts.is_empty():
					effect_chips.append(ts)

		var eff_era_c: int = ProgressionSim.effective_era_choice_cash(state, ch)
		var eff_era_d: int = ProgressionSim.effective_era_choice_debt(state, ch)
		if eff_era_c != int(ch.get("cash", 0)) or eff_era_d != int(ch.get("debt", 0)):
			var scale_s: String = "%s%s" % ["+" if eff_era_c > 0 else "−", ThemeFactory.fmt_compact_money(absi(eff_era_c))]
			if eff_era_d > 0:
				scale_s += " / 债 +%s" % ThemeFactory.fmt_compact_money(eff_era_d)
			effect_chips.append("时代折算：" + scale_s)
		if act_s in ["winter_hunt", "cliff_buyout"]:
			effect_chips.append("拍板后直达【商战中心 · 标准与洗牌】")
		var aff_era: Dictionary = ProgressionSim.era_choice_affordability(state, choices, i)
		var can_pick: bool = bool(aff_era.get("allowed", true))
		var em_debt: int = int(aff_era.get("emergency_debt", 0))
		# 对照设计稿 #13 01：抉择项右侧的类型标签（标签与图标均由该选项的真实效果字段推导，不新增玩法分支）
		var c_style: Dictionary = _era_choice_style(ch, can_pick, em_debt)

		var dec_card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(accent_c, ThemeFactory.COL_SURFACE, false, 12, 9)
		box.add_child(dec_card)
		var dh: HBoxContainer = HBoxContainer.new()
		dh.add_theme_constant_override("separation", 12)
		dec_card.add_child(dh)

		dh.add_child(UiWidgets.make_inline_icon(String(c_style["icon"]), 32))

		var dv: VBoxContainer = VBoxContainer.new()
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_theme_constant_override("separation", 4)
		dh.add_child(dv)
		var mt_lbl: Label = UiWidgets.make_label(main_title, ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		mt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(mt_lbl)
		if not effect_chips.is_empty():
			var sub_eff: Label = UiWidgets.make_label(" · ".join(effect_chips), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
			sub_eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dv.add_child(sub_eff)

		if not can_pick:
			var wl1: Label = UiWidgets.make_label("⚠ " + String(aff_era.get("reason", "现金不足")), 12, ThemeFactory.COL_RED_DARK, true)
			wl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dv.add_child(wl1)
		elif em_debt > 0:
			var wl2: Label = UiWidgets.make_label("当前现金 %s（不足部分自动转过桥贷 %s，避免破产）" % [ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.fmt_compact_money(em_debt)], 12, ThemeFactory.COL_AMBER_HOVER, true)
			wl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dv.add_child(wl2)

		# 右侧类型标签（设计稿 #13 01：战略重投·研发基地 / 产学研合作·引智 / 渠道稳健·过桥贷防破产 的语义位）
		var type_tag: PanelContainer = UiWidgets.make_badge(String(c_style["tag"]), c_style["bg"], c_style["fg"])
		type_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dh.add_child(type_tag)

		var cb: Button = Button.new()
		cb.text = "现金不足" if not can_pick else "拍板执行 →"
		cb.disabled = not can_pick
		cb.custom_minimum_size = Vector2(124, 38)
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ThemeFactory.style_accent_button(cb, accent_c, accent_c.lightened(0.08), Color.WHITE, 7)
		if can_pick:
			UiWidgets.attach_button_juice(cb)
		var ci: int = i
		cb.pressed.connect(func() -> void: on_choose.call(ci))
		dh.add_child(cb)


static func render_npc_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	var ev: Dictionary = state.pending_npc_event
	if ev.is_empty():
		box.add_child(UiWidgets.make_label("暂无待处理的来访或员工事件，可关闭本窗口继续经营。", 13, ThemeFactory.COL_MUTED))
		return
	var member: Dictionary = ev.get("staff_member", {})
	var ev_kind: String = String(ev.get("kind", ""))
	var is_exec_arc: bool = ev_kind.begins_with("exec_arc_")
	var is_crisis: bool = ev_kind == "poach_crisis"
	var is_rival_bid: bool = ev_kind == "rival_product_bid"
	var is_visitor: bool = (not is_exec_arc) and (ev_kind.begins_with("visitor_") or int(ev.get("staff_id", -1)) < 0)
	var accent: Color = ThemeFactory.COL_RED if is_crisis else (ThemeFactory.COL_GOLD if (is_rival_bid or is_exec_arc) else ThemeFactory.COL_PRIMARY)

	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	box.add_child(hh)

	var nm_line: String = String(member.get("name", "商界来宾"))
	var raw_exec_role: Variant = ev.get("exec_role_label", "传奇高管")
	var exec_role_lbl: String = String(raw_exec_role) if raw_exec_role != null else "传奇高管"
	if exec_role_lbl.is_empty():
		exec_role_lbl = "传奇高管"
	var sub_role: String = "友商掌门" if is_rival_bid else (exec_role_lbl if is_exec_arc else ("商界贵宾" if is_visitor else NpcEventSim.personality_tag(member)))
	hh.add_child(UiWidgets.make_framed_npc_card(ThemeFactory.get_staff_portrait(member), nm_line, sub_role, accent))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 6)
	hh.add_child(hv)

	var ttl_l: Label = UiWidgets.make_label(String(ev.get("title", "员工汇报")), ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true)
	ttl_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(ttl_l)

	var meta_flow: HFlowContainer = HFlowContainer.new()
	meta_flow.add_theme_constant_override("h_separation", 8)
	meta_flow.add_theme_constant_override("v_separation", 4)
	hv.add_child(meta_flow)
	if is_exec_arc:
		var raw_exec_code: Variant = ev.get("exec_code", "高管")
		var exec_code: String = String(raw_exec_code) if raw_exec_code != null else "高管"
		if exec_code.is_empty():
			exec_code = "高管"
		var arc_step: int = int(ev.get("arc_step", 1))
		meta_flow.add_child(UiWidgets.make_badge("【%s 专属战略剧情 · 第%d/2幕】" % [exec_code, arc_step], ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_NAVY))
	if is_rival_bid:
		meta_flow.add_child(UiWidgets.make_badge("友商掌门 · 代理与版权洽购", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_NAVY))
		meta_flow.add_child(UiWidgets.make_badge("当前现金 %s" % ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_TEXT_SUB))
	elif is_visitor:
		meta_flow.add_child(UiWidgets.make_badge("外部商界贵宾 · 会客室洽谈", ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
		meta_flow.add_child(UiWidgets.make_badge("当前现金 %s" % ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_TEXT_SUB))
	else:
		meta_flow.add_child(UiWidgets.make_label("技术 %d · 商务 %d · 忠诚 %d · 月薪 %s" % [
			int(member.get("tech_skill", 65)),
			int(member.get("biz_skill", 65)),
			int(member.get("loyalty", 75)),
			ThemeFactory.fmt_money(TalentSim.effective_monthly_salary(state, member) if member.has("monthly_salary") else 600),
		], 12, ThemeFactory.COL_TEXT_SUB, true))

	hv.add_child(UiWidgets.SpeechQuoteBox.new(String(ev.get("dialogue", "")), accent))

	var choices: Array = ev.get("choices", [])
	var has_free_ch: bool = false
	for chk0 in choices:
		if int((chk0 as Dictionary).get("cost", 0)) <= 0:
			has_free_ch = true
			break
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var ch_acc: Color = ThemeFactory.COL_PRIMARY if i == 0 else (ThemeFactory.COL_GOLD if (is_rival_bid and i == 1) else ThemeFactory.COL_AGENCY)
		var cc: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ch_acc, ThemeFactory.COL_SURFACE, false, 12, 8)
		box.add_child(cc)
		var ch_h: HBoxContainer = HBoxContainer.new()
		ch_h.add_theme_constant_override("separation", 12)
		cc.add_child(ch_h)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 3)
		ch_h.add_child(cv)
		var clbl: Label = UiWidgets.make_label(String(ch.get("label", "方案")), 14, ThemeFactory.COL_TEXT, true)
		clbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(clbl)
		var cd: Label = UiWidgets.make_label(String(ch.get("desc", "")), 12, ThemeFactory.COL_TEXT_SUB)
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(cd)

		var ch_cost: int = int(ch.get("cost", 0))
		var btn: Button = Button.new()
		btn.text = "拍板执行 →"
		btn.custom_minimum_size = Vector2(122, 38)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if i == 0:
			ThemeFactory.style_role_button(btn, "positive", 7)
		elif is_rival_bid and i == 1:
			ThemeFactory.style_role_button(btn, "gold", 7)
		else:
			ThemeFactory.style_role_button(btn, "agency", 7)
		if ch_cost > 0 and has_free_ch:
			UiWidgets.apply_affordability(btn, state.cash, ch_cost)
		if not btn.disabled:
			UiWidgets.attach_button_juice(btn)
		var ci: int = i
		btn.pressed.connect(func() -> void: on_choose.call(ci))
		ch_h.add_child(btn)


static func build_launch_gala_payload(state: GameState, prod: Dictionary) -> Dictionary:
	# 新品上市盛典演出的真实数据打包（产品名 / 评分 / 5 轴评测 / 首发定价 / 首批铺货）。
	# 口径与 render_product_launch 的雷达图完全一致：所有数值都取自真实产品记录，绝不虚构。
	if prod.is_empty():
		return {}
	var p: Dictionary = prod
	# 优先取 state.own_products 里的完整记录（含 dim_scores / 换机潮等仿真字段）
	if state != null:
		for op in state.own_products:
			if int(op.get("id", -1)) == int(prod.get("id", -2)):
				p = op as Dictionary
				break
	var p_name: String = String(p.get("name", ""))
	if p_name.is_empty():
		return {}
	var ver: int = int(p.get("version", 1))
	var score: int = int(p.get("weighted_score", 0))
	var cat_name: String = String(p.get("category_name", ""))
	var bug_risk: int = int(p.get("bug_risk", 0))
	var wave_pct: int = int(round(float(p.get("upgrade_wave_boost", 0.0)) * 100.0))
	var focus_trait: String = String(p.get("focus_trait", ""))
	var media_rating: String = String(p.get("media_rating", ""))
	var dim_scores: Array = p.get("dim_scores", [])
	var s_d0: int = int(dim_scores[0]) if dim_scores.size() > 0 else score
	var s_d1: int = int(dim_scores[1]) if dim_scores.size() > 1 else score
	var s_d2: int = int(dim_scores[2]) if dim_scores.size() > 2 else score
	var s_stab: int = clampi(100 - bug_risk * 2, 48, 99)
	var s_comm: int = clampi(int(round(float(score) * 0.92 + (8.0 if wave_pct > 0 else 4.0))), 52, 99)
	var tier_short := OperationsSim.product_grade(score)
	return {
		"product_name": p_name,
		"version": ver,
		"category_name": cat_name,
		"score": score,
		"tier": tier_short,
		"trait": ("★ " + focus_trait) if not focus_trait.is_empty() else ("★ " + media_rating),
		"axes": ["外观易用", "核心性能", "稳定品质", "技术拓展", "商业前景"],
		"values": [s_d2, s_d0, s_stab, s_d1, s_comm],
		"sell_price": int(p.get("sell_price", 0)),
		"stock": int(p.get("stock", 0)),
	}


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
	# 对照规范图 #20 01-自研新品上市揭晓盛典弹窗：金色燕尾绶带 + 镀金S级月桂盾章 + 5轴暖金评测雷达图 + 功勋团队与首发规格槽
	var prod_id: int = int(payload.get("product_id", -1))
	var prod: Dictionary = {}
	for op in state.own_products:
		if int(op.get("id", -1)) == prod_id:
			prod = op
			break
	if prod.is_empty() and (payload.get("product", null) is Dictionary):
		prod = payload["product"] as Dictionary

	var p_name: String = String(prod.get("name", payload.get("product_name", "自研新品")))
	var cat_id: int = int(prod.get("category_id", payload.get("category_id", 0)))
	var cat_name: String = String(prod.get("category_name", String((data.categories_by_id.get(cat_id, {}) as Dictionary).get("name", "自研科技"))))
	var ver: int = int(prod.get("version", payload.get("version", 1)))
	var score: int = int(prod.get("weighted_score", payload.get("weighted_score", 70)))
	var early_ship: bool = bool(payload.get("early_ship", prod.get("early_shipped", prod.get("early_ship", false))))
	var lead_nm: String = String(prod.get("lead_name", payload.get("lead_name", "")))
	var sell_p: int = int(prod.get("sell_price", 0))
	var unit_c: int = int(prod.get("unit_cost", 0))
	var margin_p: int = maxi(0, sell_p - unit_c)
	var stock_n: int = int(prod.get("stock", 0))
	var bug_risk: int = int(prod.get("bug_risk", 0))
	var focus_trait: String = String(prod.get("focus_trait", ""))
	var wave_m: int = int(prod.get("upgrade_wave_months", 0))
	var wave_pct: int = int(round(float(prod.get("upgrade_wave_boost", 0.0)) * 100.0))
	var media_rating: String = String(prod.get("media_rating", "行业首测推荐"))
	var media_review: String = String(prod.get("media_review", "研发团队攻克关键瓶颈，顺利推向中关村市场！"))
	var retired_names: Array = payload.get("retired_old_names", [])

	var tier_short := OperationsSim.product_grade(score)
	var is_hw_launch: bool = String(prod.get("kind", "software")) == "hardware"

	box.add_child(UiWidgets.GoldenRibbonBanner.new("✦ 新品研发圆满收官 · 挂牌上市盛典 ✦"))

	var ttl_center: Label = UiWidgets.make_label("%s · V%d.0 荣耀上市（%s）" % [p_name, ver, cat_name], ThemeFactory.FONT_HERO, ThemeFactory.COL_TEXT, true)
	ttl_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ttl_center)

	# 核心双栏盛典舞台：左 镀金盾形月桂勋章 | 右 5轴暖金综合评测雷达图
	var stage_card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE, false, 16, 10)
	box.add_child(stage_card)
	if DisplayServer.get_name() != "headless":
		stage_card.scale = Vector2(0.92, 0.92)
		stage_card.call_deferred("set_pivot_offset", Vector2(320.0, 96.0))
		var ltw: Tween = stage_card.create_tween()
		ltw.tween_property(stage_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var center_split: HBoxContainer = HBoxContainer.new()
	center_split.add_theme_constant_override("separation", 18)
	stage_card.add_child(center_split)

	var trait_rib: String = ("★ " + focus_trait) if not focus_trait.is_empty() else ("★ " + media_rating)
	var crest: UiWidgets.GoldenLaunchCrest = UiWidgets.GoldenLaunchCrest.new("%d分" % score, tier_short, p_name, trait_rib)
	crest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_split.add_child(crest)

	center_split.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 148))

	var radar_vb: VBoxContainer = VBoxContainer.new()
	radar_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radar_vb.add_theme_constant_override("separation", 2)
	center_split.add_child(radar_vb)

	var dim_scores: Array = prod.get("dim_scores", [])
	var s_d0: int = int(dim_scores[0]) if dim_scores.size() > 0 else score
	var s_d1: int = int(dim_scores[1]) if dim_scores.size() > 1 else score
	var s_d2: int = int(dim_scores[2]) if dim_scores.size() > 2 else score
	var s_stab: int = clampi(100 - bug_risk * 2, 48, 99)
	var s_comm: int = clampi(int(round(float(score) * 0.92 + (8.0 if wave_pct > 0 else 4.0))), 52, 99)
	var radar_axes: Array = ["外观易用", "核心性能", "稳定品质", "技术拓展", "商业前景"]
	var radar_vals: Array = [s_d2, s_d0, s_stab, s_d1, s_comm]
	radar_vb.add_child(UiWidgets.WarmGoldRadarChart.new(radar_axes, radar_vals))

	var rad_cap: Label = UiWidgets.make_label("三维加权 %d/99（%s） · %s" % [score, tier_short, media_review], 12, ThemeFactory.COL_TEXT, true)
	rad_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rad_cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radar_vb.add_child(rad_cap)

	# 《游戏开发物语》式 4 家年代媒体逐一翻牌评分条（支持点击跳过，满分 40）
	var launch_yr_p: int = int(prod.get("launch_year", state.year))
	var rev_key_p: String = "%d:%d" % [state.get_instance_id(), int(prod.get("id", prod_id))]
	var is_narrow_p: bool = box.is_inside_tree() and box.get_viewport_rect().size.x < 680.0
	box.add_child(PressReviewStrip.build_strip(prod if not prod.is_empty() else {"id": prod_id, "weighted_score": score, "bug_risk": bug_risk}, launch_yr_p, rev_key_p, is_narrow_p))

	# 功勋团队与生态加成徽章条
	var team_row: HFlowContainer = HFlowContainer.new()
	team_row.add_theme_constant_override("h_separation", 8)
	team_row.add_theme_constant_override("v_separation", 5)
	box.add_child(team_row)
	team_row.add_child(UiWidgets.make_label("功勋团队与加成：", 12, ThemeFactory.COL_TEXT, true))
	if not lead_nm.is_empty():
		team_row.add_child(UiWidgets.make_badge("★ 主程 · %s" % lead_nm, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK))
	var lab_cnt_show: int = 0
	for sm_p in state.staff:
		if String((sm_p as Dictionary).get("room", "")) == "lab" and String((sm_p as Dictionary).get("name", "")) != lead_nm and lab_cnt_show < 3:
			team_row.add_child(UiWidgets.make_badge("%s · 研发骨干" % String((sm_p as Dictionary).get("name", "")), ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_TEXT_SUB))
			lab_cnt_show += 1
	var acq_from: String = String(prod.get("acquired_from", payload.get("acquired_from", "")))
	if not acq_from.is_empty():
		team_row.add_child(UiWidgets.make_badge("版权并购自 %s" % acq_from, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
	elif early_ship:
		team_row.add_child(UiWidgets.make_badge("RC 抢先发售", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	if wave_m > 0 and wave_pct > 0:
		team_row.add_child(UiWidgets.make_badge("V%d 换机潮 %d月+%d%%" % [ver, wave_m, wave_pct], ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	for ps_pl in OperationsSim.potential_suites_for_category(state, cat_id):
		if bool(ps_pl.get("already_active", false)):
			team_row.add_child(UiWidgets.make_badge("套装协同·%s +%d%%" % [String(ps_pl["name"]), int(ps_pl["bonus_pct"])], ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
	var launch_rep_gain: int = 2 if not acq_from.is_empty() else (3 if early_ship else 5)
	team_row.add_child(UiWidgets.make_badge("企业声望 +%d" % launch_rep_gain, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	if not state.distributors.is_empty():
		team_row.add_child(UiWidgets.make_badge("同步铺货 %d 家分销商" % state.distributors.size(), ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))

	# 三列商业上市核心规格槽（MetricTripletBay）
	var bug_txt: String = "零隐患 · 稳定" if bug_risk <= 0 else ("%d%% · 良好" % bug_risk if bug_risk < 18 else "%d%% · 需打补丁" % bug_risk)
	var hype_txt: String = "S级爆款 · 全城热议" if score >= OperationsSim.EXCEPTIONAL_SCORE else ("A级力作 · 迅速走量" if score >= 78 else ("稳定放量 · 值得推广" if score >= 65 else "试水初版 · 建议迭代"))
	box.add_child(UiWidgets.make_metric_triplet_bay([
		{"label": "首发零售定价", "value": ThemeFactory.fmt_money(sell_p), "sub": "单位成本 " + ThemeFactory.fmt_money(unit_c), "color": ThemeFactory.COL_PRIMARY},
		{"label": "单套预估毛利", "value": "+" + ThemeFactory.fmt_money(margin_p), "sub": hype_txt, "color": ThemeFactory.COL_GREEN_DARK},
		{"label": "首批压盘铺货", "value": "%d 套" % stock_n, "sub": ("品质 " + bug_txt + (" · 产线补货" if is_hw_launch else " · 随时压盘")), "color": ThemeFactory.COL_TEXT},
	]))

	if not retired_names.is_empty():
		var ret_l: Label = UiWidgets.make_label("代际传承：前代【%s】已自动退役下架，老用户口碑已继承至新品。" % "、".join(retired_names), 12, ThemeFactory.COL_TEXT_SUB)
		ret_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(ret_l)
	if not state.distributors.is_empty():
		var dist_sync_l: Label = UiWidgets.make_label("渠道联发：已自动同步给 %d 家签约下游分销商，次月起批量从现货提货铺向全国市场。" % state.distributors.size(), 12, ThemeFactory.COL_AGENCY_DARK, true)
		dist_sync_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(dist_sync_l)

	# 底部庆典行动按钮组
	var act_flow: HFlowContainer = HFlowContainer.new()
	act_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	act_flow.add_theme_constant_override("h_separation", 10)
	act_flow.add_theme_constant_override("v_separation", 8)
	box.add_child(act_flow)

	if not prod.is_empty():
		var pid_st: int = int(prod.get("id", prod_id))
		var cur_stance: String = String(prod.get("launch_stance", ""))
		var stance_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if cur_stance.is_empty() else ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM)
		box.add_child(stance_card)
		var st_hb: HBoxContainer = HBoxContainer.new()
		st_hb.add_theme_constant_override("separation", 8)
		stance_card.add_child(st_hb)
		if cur_stance.is_empty():
			var st_lbl: Label = UiWidgets.make_label("首销定位拍板（二选一 · 锁定后生效）：", 12, ThemeFactory.COL_TEXT, true)
			st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			st_hb.add_child(st_lbl)
			for st_spec in [
				{"k": "value", "t": "性价比走量 (0.88×价 · 销量+22% · 分销+18%)", "role": "secondary"},
				{"k": "flagship", "t": "旗舰溢价 (1.16×价 · 销量-22% · 分销-12%)", "role": "gold"},
			]:
				var b_st: Button = Button.new()
				b_st.text = String(st_spec["t"])
				b_st.custom_minimum_size = Vector2(0, 32)
				b_st.add_theme_font_size_override("font_size", 11)
				ThemeFactory.style_role_button(b_st, String(st_spec["role"]), 7)
				UiWidgets.attach_button_juice(b_st)
				var sk_cap: String = String(st_spec["k"])
				b_st.pressed.connect(func() -> void:
					on_action.call(MarketSim.set_own_product_launch_stance(state, pid_st, sk_cap), "click")
				)
				st_hb.add_child(b_st)
		else:
			var st_def_c: Dictionary = MarketSim.LAUNCH_STANCES.get(cur_stance, {}) as Dictionary
			var st_done_l: Label = UiWidgets.make_label("✓ 已锁定首销定位：【%s】 · %s" % [
				String(st_def_c.get("label", cur_stance)), String(st_def_c.get("desc", ""))
			], 12, ThemeFactory.COL_GREEN_DARK if cur_stance == "value" else ThemeFactory.COL_AMBER_HOVER, true)
			st_done_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			st_done_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			st_hb.add_child(st_done_l)

		var last_promo: int = int(prod.get("last_launch_promo_turn", -99))
		if state.turn_index - last_promo >= 12:
			var gamble_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_ALT)
			box.add_child(gamble_card)
			var gv: VBoxContainer = VBoxContainer.new()
			gv.add_theme_constant_override("separation", 6)
			gamble_card.add_child(gv)
			var risk2: Dictionary = MarketSim.launch_event_risk_info(prod, 2)
			var g_hdr: Label = UiWidgets.make_label("新品发布会策略博弈 · 豪赌评估：%s" % String(risk2.get("hint", "")), 12, ThemeFactory.COL_RED_DARK if bool(risk2.get("backfire", false)) else ThemeFactory.COL_AMBER_HOVER, true)
			g_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			gv.add_child(g_hdr)
			gv.add_child(UiWidgets.make_label("最高档要求隐患低于 15% 且评分至少 68 分，达到 76 分可破圈。新品已上市，可选低档规避翻车。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))
			var g_row: HBoxContainer = HBoxContainer.new()
			g_row.add_theme_constant_override("separation", 8)
			gv.add_child(g_row)
			for t_raw in MarketSim.LAUNCH_EVENT_TIERS:
				var td: Dictionary = t_raw as Dictionary
				var tidx: int = int(td["tier"])
				var lcost: int = MarketSim.launch_event_cost(state, prod, tidx)
				var b_evt: Button = Button.new()
				b_evt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_evt.custom_minimum_size = Vector2(0, 38)
				b_evt.add_theme_font_size_override("font_size", 11)
				var risk_tag: String = " · ⚠会翻车" if (tidx == 2 and bool(risk2.get("backfire", false))) else (" · ★破圈" if (tidx == 2 and bool(risk2.get("viral", false))) else "")
				b_evt.text = "%s (%s%s)" % [String(td["name"]), ThemeFactory.fmt_compact_money(lcost), risk_tag]
				b_evt.tooltip_text = String(td["desc"])
				var btn_role: String = "secondary" if tidx == 0 else ("gold" if tidx == 1 else ("danger" if bool(risk2.get("backfire", false)) else "primary"))
				ThemeFactory.style_role_button(b_evt, btn_role, 8)
				UiWidgets.apply_affordability(b_evt, state.cash, lcost)
				UiWidgets.attach_button_juice(b_evt)
				var tidx_cap: int = tidx
				b_evt.pressed.connect(func() -> void:
					var res_ev: Dictionary = MarketSim.run_product_launch_event(state, data, pid_st, null, tidx_cap)
					on_action.call(res_ev, "alert" if String(res_ev.get("outcome", "")) == "backfire" else "fanfare")
				)
				g_row.add_child(b_evt)
		else:
			var out_k: String = String(prod.get("launch_event_outcome", "boom"))
			var out_txt: String = "⚠ 发布会翻车 · 热度 %d · 3月-15%%（请速打补丁）" % int(round(float(prod.get("awareness", 30.0)))) if out_k == "backfire" else ("★ 发布会轰动破圈 · 热度 %d · 4月热销 +32%%" % int(round(float(prod.get("awareness", 100.0)))) if out_k == "viral" else "✓ 已举办新品发布会 · 热度 %d" % int(round(float(prod.get("awareness", 75.0)))))
			act_flow.add_child(UiWidgets.make_badge(out_txt, ThemeFactory.COL_RED_SOFT if out_k == "backfire" else (ThemeFactory.COL_AMBER_SOFT if out_k == "viral" else ThemeFactory.COL_GREEN_SOFT), ThemeFactory.COL_RED_DARK if out_k == "backfire" else (ThemeFactory.COL_AMBER_HOVER if out_k == "viral" else ThemeFactory.COL_GREEN_DARK)))

	var b_mkt: Button = Button.new()
	b_mkt.text = "前往卖场定价 / 补货 →"
	b_mkt.custom_minimum_size = Vector2(174, 40)
	ThemeFactory.style_ghost_button(b_mkt, ThemeFactory.COL_PRIMARY, 8)
	b_mkt.pressed.connect(func() -> void: on_open_panel.call("market", 0))
	act_flow.add_child(b_mkt)

	if is_hw_launch:
		var b_fac: Button = Button.new()
		b_fac.text = "前往制造中心代工/扩产 →"
		b_fac.custom_minimum_size = Vector2(182, 40)
		ThemeFactory.style_ghost_button(b_fac, ThemeFactory.COL_GOLD, 8)
		b_fac.pressed.connect(func() -> void: on_open_panel.call("factory", -1))
		act_flow.add_child(b_fac)

	if bug_risk >= 18:
		var b_patch: Button = Button.new()
		b_patch.text = "前往自研图鉴打补丁 →"
		b_patch.custom_minimum_size = Vector2(170, 40)
		ThemeFactory.style_ghost_button(b_patch, ThemeFactory.COL_RED, 8)
		b_patch.pressed.connect(func() -> void: on_open_panel.call("research", 1))
		act_flow.add_child(b_patch)

	var b_ok: Button = Button.new()
	b_ok.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "盛大挂牌推向市场 →"
	b_ok.custom_minimum_size = Vector2(204, 40)
	ThemeFactory.style_role_button(b_ok, "positive", 8)
	UiWidgets.attach_button_juice(b_ok)
	b_ok.pressed.connect(on_continue)
	act_flow.add_child(b_ok)


static func render_important_notice(
	box: VBoxContainer,
	state: GameState,
	payload: Dictionary,
	on_open_panel: Callable,
	on_goto_map: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	# 对照规范图 #20 02-月度核心经营快报与重要通知汇总（朱砂红警报卡 / 黄铜风口卡 / 艾草绿喜讯卡）
	var items: Array = payload.get("items", [])
	var date_s: String = String(payload.get("date", state.date_string()))

	var hdr_vb: VBoxContainer = VBoxContainer.new()
	hdr_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_vb.add_theme_constant_override("separation", 3)
	box.add_child(hdr_vb)
	var h_main: Label = UiWidgets.make_label("月度核心经营快报 · 重要通知汇总", ThemeFactory.FONT_HERO, ThemeFactory.COL_TEXT, true)
	h_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr_vb.add_child(h_main)
	var h_eng: Label = UiWidgets.make_label("MONTHLY BUSINESS NOTICE & ALERT HUB", 11, ThemeFactory.COL_MUTED, true)
	h_eng.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr_vb.add_child(h_eng)
	var pill_row: HBoxContainer = HBoxContainer.new()
	pill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_vb.add_child(pill_row)
	pill_row.add_child(UiWidgets.make_badge("%s 汇总（共 %d 项经营动态）" % [date_s, items.size()], ThemeFactory.COL_BAY_BG, ThemeFactory.COL_TEXT))

	for raw_it in items:
		var it: Dictionary = raw_it as Dictionary
		var sev: String = String(it.get("severity", "info"))
		# 对照设计稿 #20 02-月度核心经营快报：快报卡按「类型」配色并各配专属图标
		#   合约警报 = 朱砂红 + 喇叭 ｜ 时代新风口 = 铜金 + 时机 ｜ 年度峰会喜讯 = 墨绿 + 奖杯
		# 同一批次的三张卡若 severity 同源，旧实现会退化成同色同图标；此处改由类型决定视觉语义。
		var card_style: Dictionary = _notice_card_style(sev)
		var border_c: Color = card_style["border"]
		var bg_c: Color = card_style["bg"]
		var ic_key: String = String(card_style["icon"])
		var type_tag: String = String(card_style["tag"])
		var tag_txt: String = String(it.get("category_tag", type_tag))

		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(border_c, bg_c, false, 14, 10)
		box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		# 左侧图标列：专属类型图标 + 类型色标签（设计稿红/金/绿三色专属图标位）
		var ic_col: VBoxContainer = VBoxContainer.new()
		ic_col.add_theme_constant_override("separation", 3)
		ic_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic_col)
		var ic_badge: PanelContainer = PanelContainer.new()
		ic_badge.custom_minimum_size = Vector2(44, 44)
		ic_badge.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, border_c, 22, 1, 8, 8))
		ic_badge.add_child(UiWidgets.make_inline_icon(ic_key, 26))
		ic_col.add_child(ic_badge)
		ic_col.add_child(UiWidgets.make_badge(type_tag, border_c, Color.WHITE))

		var lv: VBoxContainer = VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_theme_constant_override("separation", 3)
		row.add_child(lv)

		var ttl_line: Label = UiWidgets.make_label("【%s】%s" % [tag_txt, String(it.get("title", "重要通知"))], 15, border_c.darkened(0.22), true)
		ttl_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(ttl_line)

		var body_l: Label = UiWidgets.make_label(String(it.get("text", "")), 13, ThemeFactory.COL_TEXT)
		body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(body_l)

		var act_lbl: String = String(it.get("action_label", ""))
		var act_panel: String = String(it.get("action_panel", ""))
		var act_arg: int = int(it.get("action_arg", -1))
		if not act_lbl.is_empty() and not act_panel.is_empty():
			var b_go: Button = Button.new()
			b_go.text = act_lbl if act_lbl.ends_with("→") else (act_lbl + " →")
			b_go.custom_minimum_size = Vector2(142, 36)
			b_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ThemeFactory.style_role_button(b_go, String(card_style["btn"]), 7)
			UiWidgets.attach_button_juice(b_go)
			var p_cap: String = act_panel
			var a_cap: int = act_arg
			b_go.pressed.connect(func() -> void:
				if p_cap == "__map__":
					on_goto_map.call("已切回中关村 3D 沙盘大地图，可点选新竣工地标查看。")
				else:
					on_open_panel.call(p_cap, a_cap)
			)
			row.add_child(b_go)

	var div_f: ColorRect = ColorRect.new()
	div_f.color = ThemeFactory.COL_CARD_BORDER
	div_f.custom_minimum_size = Vector2(0, 1)
	box.add_child(div_f)

	# 对照设计稿 #20 02 页脚左键「查看历史通知记录」：既有按钮文案受"一个字都不能改"约束不可重写，
	# 这里以真实归档数据补足历史入口说明（历月《中关村商报》即历史通知存档，可回看往期头条）。
	var hist_row: HBoxContainer = HBoxContainer.new()
	hist_row.add_theme_constant_override("separation", 8)
	box.add_child(hist_row)
	var hist_lbl: Label = UiWidgets.make_label("历史通知记录：《中关村商报》已归档 %d 期 · 历月要闻与经营动态可回看" % state.newspapers.size(), 12, ThemeFactory.COL_MUTED)
	hist_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hist_row.add_child(hist_lbl)

	var fh: HBoxContainer = HBoxContainer.new()
	fh.add_theme_constant_override("separation", 10)
	box.add_child(fh)

	var b_news: Button = Button.new()
	b_news.text = "查阅《中关村商报》完整版"
	b_news.custom_minimum_size = Vector2(182, 38)
	ThemeFactory.style_ghost_button(b_news, ThemeFactory.COL_PRIMARY, 7)
	b_news.pressed.connect(func() -> void: on_open_panel.call("newspaper", 0))
	fh.add_child(b_news)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(sp)

	var b_done: Button = Button.new()
	b_done.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "确认并关闭 (Esc)"
	b_done.custom_minimum_size = Vector2(176, 38)
	ThemeFactory.style_role_button(b_done, "agency", 7)
	UiWidgets.attach_button_juice(b_done)
	b_done.pressed.connect(on_continue)
	fh.add_child(b_done)


# 对照设计稿 #20 02-月度核心经营快报：三色三类型快报卡的语义样式表
#   合约警报 = 朱砂红 COL_RED + 喇叭图标（触发合约续约操作）
#   时代新风口 = 铜金 COL_GOLD + 时机图标（触发自研立项操作）
#   年度峰会喜讯 = 艾草绿 COL_PRIMARY + 奖杯图标（触发荣誉跳转）
static func _notice_card_style(sev: String) -> Dictionary:
	match sev:
		"danger":
			return {
				"kind": "alarm",
				"tag": "合约警报",
				"icon": "promo",
				"border": ThemeFactory.COL_RED,
				"bg": ThemeFactory.COL_SURFACE_DANGER,
				"btn": "danger",
			}
		"gold":
			return {
				"kind": "summit",
				"tag": "年度峰会喜讯",
				"icon": "trophy",
				"border": ThemeFactory.COL_PRIMARY,
				"bg": ThemeFactory.COL_SURFACE_SAGE,
				"btn": "positive",
			}
		_:
			return {
				"kind": "window",
				"tag": "时代新风口",
				"icon": "advance",
				"border": ThemeFactory.COL_GOLD,
				"bg": ThemeFactory.COL_SURFACE_WARNING,
				"btn": "gold",
			}


# 对照设计稿 #13 01：时代号外抉择项右侧的类型标签。
# 标签与图标 100% 由该选项在 data/events_milestones.json 里的真实效果字段推导
# （cash / debt / rd_perm / rd_boost / rd_progress / sales_temp / sales_perm / loyalty_all / rival_rel），
# 以及 ProgressionSim.era_choice_affordability 返回的真实可负担性，不新增也不虚构任何玩法分支。
static func _era_choice_style(ch: Dictionary, can_pick: bool, em_debt: int) -> Dictionary:
	if not can_pick:
		return {"icon": "finance", "tag": "现金不足·待筹资", "bg": ThemeFactory.COL_RED_SOFT, "fg": ThemeFactory.COL_RED_DARK}
	var act_s: String = String(ch.get("action", ""))
	match act_s:
		"liquidity_sell":
			return {"icon": "finance", "tag": "紧急变卖·止血", "bg": ThemeFactory.COL_AMBER_SOFT, "fg": ThemeFactory.COL_AMBER_HOVER}
		"liquidity_bridge":
			return {"icon": "finance", "tag": "抵押过桥·保流", "bg": ThemeFactory.COL_AGENCY_SOFT, "fg": ThemeFactory.COL_AGENCY_DARK}
		"liquidity_hold":
			return {"icon": "finance", "tag": "高风险·硬扛一月", "bg": ThemeFactory.COL_RED_SOFT, "fg": ThemeFactory.COL_RED_DARK}
		"std_fund":
			return {"icon": "projects", "tag": "产业联盟·出资", "bg": ThemeFactory.COL_AMBER_SOFT, "fg": ThemeFactory.COL_AMBER_HOVER}
		"std_ally":
			return {"icon": "company", "tag": "专利授权·结盟", "bg": ThemeFactory.COL_PRIMARY_SOFT, "fg": ThemeFactory.COL_PRIMARY}
		"std_watch":
			return {"icon": "projects", "tag": "袖手观望·守成", "bg": ThemeFactory.COL_SURFACE_SOFT, "fg": ThemeFactory.COL_MUTED}
		"cliff_harvest":
			return {"icon": "market", "tag": "存量收割·提价", "bg": ThemeFactory.COL_AMBER_SOFT, "fg": ThemeFactory.COL_AMBER_HOVER}
		"cliff_pivot":
			return {"icon": "research", "tag": "跨品转型·押注", "bg": ThemeFactory.COL_PRIMARY_SOFT, "fg": ThemeFactory.COL_PRIMARY}
		"cliff_buyout", "winter_hunt":
			return {"icon": "company", "tag": "特惠抄底·直达商战", "bg": ThemeFactory.COL_AMBER_SOFT, "fg": ThemeFactory.COL_AMBER_HOVER}
		"winter_hold":
			return {"icon": "finance", "tag": "持币观望·避险", "bg": ThemeFactory.COL_SURFACE_SOFT, "fg": ThemeFactory.COL_MUTED}
	if em_debt > 0 or int(ch.get("debt", 0)) > 0:
		return {"icon": "finance", "tag": "过桥贷·防破产", "bg": ThemeFactory.COL_AMBER_SOFT, "fg": ThemeFactory.COL_AMBER_HOVER}
	var rd_gain: float = float(ch.get("rd_perm", 0.0)) + float(ch.get("rd_boost", 0.0)) + float(ch.get("rd_progress", 0.0))
	if rd_gain > 0.0:
		return {"icon": "research", "tag": "战略重投·研发基地", "bg": ThemeFactory.COL_AMBER_SOFT, "fg": ThemeFactory.COL_AMBER_HOVER}
	if int(ch.get("loyalty_all", 0)) != 0:
		return {"icon": "talent", "tag": "团队凝聚·忠诚", "bg": ThemeFactory.COL_GREEN_SOFT, "fg": ThemeFactory.COL_GREEN_DARK}
	if int(ch.get("rival_rel", 0)) != 0:
		return {"icon": "company", "tag": "同业外交·关系", "bg": ThemeFactory.COL_PRIMARY_SOFT, "fg": ThemeFactory.COL_PRIMARY}
	if absf(float(ch.get("sales_temp", 0.0))) > 0.001 or float(ch.get("sales_perm", 0.0)) > 0.0:
		return {"icon": "market", "tag": "渠道稳健·市场", "bg": ThemeFactory.COL_AGENCY_SOFT, "fg": ThemeFactory.COL_AGENCY_DARK}
	var cash_gain: int = int(ch.get("cash", 0))
	if cash_gain > 0:
		return {"icon": "finance", "tag": "现金回笼·周转", "bg": ThemeFactory.COL_SURFACE_SOFT, "fg": ThemeFactory.COL_TEXT}
	if cash_gain < 0:
		return {"icon": "finance", "tag": "重投入·现金消耗", "bg": ThemeFactory.COL_SURFACE_SOFT, "fg": ThemeFactory.COL_TEXT_SUB}
	return {"icon": "projects", "tag": "稳健经营·守成", "bg": ThemeFactory.COL_SURFACE_SOFT, "fg": ThemeFactory.COL_MUTED}
