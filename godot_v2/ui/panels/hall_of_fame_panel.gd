class_name HallOfFamePanel
extends RefCounted

# 中关村创业名人堂（跨局成就图鉴 + 历代企业家荣耀榜）与商业合规关于致谢面板

# 对照设计稿 #23：大幅金属勋章插画（代码绘制，不新增任何图片资源）
# 已解锁 = 暖金金属盘 + 艾草绿绶带 + 内嵌真实成就图标；未解锁 = 灰化金属盘 + 锁扣
class MetalMedal extends Control:
	var unlocked: bool = false
	var emblem: Texture2D = null
	var rank_text: String = ""
	var medal_col: Color = ThemeFactory.COL_GOLD

	func _init(p_unlocked: bool = false, p_emblem: Texture2D = null, p_col: Color = ThemeFactory.COL_GOLD, p_rank: String = "") -> void:
		unlocked = p_unlocked
		emblem = p_emblem
		medal_col = p_col
		rank_text = p_rank
		custom_minimum_size = Vector2(54, 54)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var sq: float = minf(w, h)
		var cx: float = w * 0.5
		var cy: float = h * 0.44
		var r: float = sq * 0.34
		var base_c: Color = medal_col if unlocked else ThemeFactory.COL_MEDAL_SILVER
		var dark_c: Color = base_c.darkened(0.36)
		var lite_c: Color = base_c.lightened(0.30)
		var rib_c: Color = ThemeFactory.COL_PRIMARY if unlocked else ThemeFactory.COL_BORDER
		# 两条下垂绶带
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - r * 0.50, cy + r * 0.60), Vector2(cx - r * 0.08, cy + r * 0.56),
			Vector2(cx - r * 0.20, cy + r * 1.42), Vector2(cx - r * 0.64, cy + r * 1.26),
		]), rib_c)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx + r * 0.50, cy + r * 0.60), Vector2(cx + r * 0.08, cy + r * 0.56),
			Vector2(cx + r * 0.20, cy + r * 1.42), Vector2(cx + r * 0.64, cy + r * 1.26),
		]), rib_c)
		# 金属盘：外深环 + 主色盘 + 高光内环（金属反光层次）
		draw_circle(Vector2(cx, cy), r, dark_c)
		draw_circle(Vector2(cx, cy), r * 0.90, base_c)
		draw_circle(Vector2(cx, cy), r * 0.76, lite_c)
		draw_circle(Vector2(cx, cy), r * 0.68, base_c if unlocked else lite_c)
		if emblem != null:
			var em: Vector2 = emblem.get_size()
			var sc: float = minf(r * 1.05 / maxf(1.0, em.x), r * 1.05 / maxf(1.0, em.y))
			var dw: float = em.x * sc
			var dh: float = em.y * sc
			var lock_tint: Color = Color(ThemeFactory.COL_TEXT.r, ThemeFactory.COL_TEXT.g, ThemeFactory.COL_TEXT.b, 0.85)
			var mod_c: Color = ThemeFactory.COL_BRAND_CREAM_TEXT if unlocked else lock_tint
			draw_texture_rect(emblem, Rect2(cx - dw * 0.5, cy - dh * 0.5, dw, dh), false, mod_c)
		elif not rank_text.is_empty():
			var bf: Font = ThemeFactory.get_bold_font()
			var ts: Vector2 = bf.get_string_size(rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			draw_string(bf, Vector2(cx - ts.x * 0.5, cy + ts.y * 0.35), rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_BRAND_CREAM_TEXT if unlocked else ThemeFactory.COL_TEXT_SUB)
		if not unlocked:
			# 未解锁：右下角高对比锁扣徽标（不遮挡中央图徽轮廓）
			var lx: float = cx + r * 0.56
			var ly: float = cy + r * 0.48
			draw_circle(Vector2(lx, ly), r * 0.36, ThemeFactory.COL_SURFACE_RAISED)
			draw_arc(Vector2(lx, ly - r * 0.04), r * 0.16, PI, TAU, 14, ThemeFactory.COL_TEXT, 1.8)
			draw_rect(Rect2(lx - r * 0.18, ly - r * 0.04, r * 0.36, r * 0.24), ThemeFactory.COL_TEXT, true)



static func build_ending_gala_payload(state: GameState, data: DataLoader) -> Dictionary:
	# 终局成就殿堂演出的真实数据打包（六维 104 分制分项 + 总分 + 评级 + 企业称号 + 商业流派）。
	# 全部取自 ProgressionSim.evaluate_final_score 的终局评定结果，绝不虚构任何分数。
	if state == null or data == null:
		return {}
	var ev: Dictionary = ProgressionSim.evaluate_final_score(state, data)
	var rows: Array = []
	for bd_raw in ev.get("breakdown", []):
		var bd_d: Dictionary = bd_raw as Dictionary
		rows.append({
			"title": String(bd_d.get("title", "")),
			"score": int(bd_d.get("score", 0)),
			"max": int(bd_d.get("max", 1)),
		})
	return {
		"company": state.company_name,
		"bankrupt": state.bankrupt,
		"grade": String(ev.get("grade", "")),
		"rank_title": String(ev.get("rank_title", "")),
		"archetype_tag": String(ev.get("archetype_tag", "")),
		"score": int(ev.get("score", 0)),
		"score_max": int(ev.get("score_max", ProgressionSim.SCORE_MAX)),
		"rows": rows,
	}


static func render_hall_of_fame(
	body: VBoxContainer,
	active_tab: int,
	on_tab: Callable,
	profile_path: String = ""
) -> void:
	var unlocked_map: Dictionary = ProfileStore.get_unlocked_map(profile_path)
	var hof_runs: Array = ProfileStore.get_hall_of_fame(profile_path)
	var total_ach: int = ProfileStore.ACHIEVEMENTS.size()
	var unlocked_cnt: int = 0
	for ach in ProfileStore.ACHIEVEMENTS:
		var aid: String = String(ach.get("id", ""))
		if _is_unlocked(unlocked_map, aid):
			unlocked_cnt += 1

	# 统一圆角槽底双页签（外层模态标题已展示名人堂主副标题，此处不重复叠双层深色横幅）
	# 对照设计稿 #23：第三段签「关于致谢与合规声明」并入名人堂页签组（原先只有两段）
	body.add_child(UiWidgets.make_segmented_tab_bar([
		{"id": 0, "label": "商业成就图鉴 (%d / %d)" % [unlocked_cnt, total_ach], "icon": "trophy"},
		{"id": 1, "label": "历代企业家荣耀榜 (%d / 10)" % hof_runs.size(), "icon": "report"},
		{"id": 2, "label": "关于致谢与合规声明", "icon": "projects"},
	], active_tab, on_tab, ThemeFactory.COL_PRIMARY))

	if active_tab == 2:
		render_credits(body)
		return
	if active_tab == 0:
		_render_achievements_tab(body, unlocked_map, unlocked_cnt, total_ach)
	else:
		_render_leaderboard_tab(body, hof_runs)


static func _is_unlocked(unlocked_map: Dictionary, ach_id: String) -> bool:
	if not unlocked_map.has(ach_id):
		return false
	var val: Variant = unlocked_map[ach_id]
	if val is bool:
		return bool(val)
	if val is String:
		return not String(val).is_empty()
	return val != null


static func _render_achievements_tab(
	body: VBoxContainer,
	unlocked_map: Dictionary,
	unlocked_cnt: int,
	total_ach: int
) -> void:
	var pct: int = int(round(float(unlocked_cnt) * 100.0 / float(maxi(1, total_ach))))
	var prog_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE)
	body.add_child(prog_card)
	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	prog_card.add_child(pv)

	var ph: HBoxContainer = HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	pv.add_child(ph)
	var pl: Label = UiWidgets.make_label("商业传奇成就收集进度", 14, ThemeFactory.COL_TEXT, true)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pl)
	var st_lbl_ach: String = "Steam 成就已同步" if PlatformBridge.is_steam_active() else "本地档案已就绪"
	ph.add_child(UiWidgets.make_badge(st_lbl_ach, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
	# 对照设计稿 #23：页签行右侧的「成就同步: N/M」真实同步计数
	ph.add_child(UiWidgets.make_badge("成就同步: %d/%d" % [unlocked_cnt, total_ach], ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	ph.add_child(UiWidgets.make_label("%d / %d（%d%%）" % [unlocked_cnt, total_ach, pct], 13, ThemeFactory.COL_GOLD_DARK, true))

	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = float(maxi(1, total_ach))
	pb.value = float(unlocked_cnt)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 10)
	pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 5, 0, 0, 0))
	pv.add_child(pb)

	var vp_w_hof: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w_hof, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	for ach in ProfileStore.ACHIEVEMENTS:
		var aid: String = String(ach.get("id", ""))
		var done: bool = _is_unlocked(unlocked_map, aid)
		var card_bg: Color = ThemeFactory.COL_AMBER_SOFT if done else ThemeFactory.COL_SURFACE_ALT
		var card_acc: Color = ThemeFactory.COL_GOLD if done else ThemeFactory.COL_BORDER
		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(card_acc, card_bg, done, 12, 9)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var icon_name: String = String(ach.get("icon", "report"))
		var tex: Texture2D = ThemeFactory.get_icon(icon_name)
		if tex == null:
			tex = ThemeFactory.get_icon("report")
		# 对照设计稿 #23：成就图鉴改为大幅金属勋章插画（代码绘制，无新增图片资源）
		row.add_child(MetalMedal.new(done, tex, ThemeFactory.COL_GOLD))

		var tv: VBoxContainer = VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 3)
		row.add_child(tv)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		tv.add_child(top_r)
		var tl: Label = UiWidgets.make_label(String(ach.get("title", aid)), 14, ThemeFactory.COL_TEXT if done else ThemeFactory.COL_MUTED, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(tl)

		var status_txt: String = "未解锁"
		if done:
			var raw_v: Variant = unlocked_map.get(aid, true)
			status_txt = String(raw_v) if (raw_v is String and not String(raw_v).is_empty() and String(raw_v) != "true") else "已解锁"
		var badge: PanelContainer = UiWidgets.make_badge(
			status_txt,
			ThemeFactory.COL_GOLD if done else ThemeFactory.COL_SURFACE_SOFT,
			Color.WHITE if done else ThemeFactory.COL_MUTED
		)
		top_r.add_child(badge)

		var dl: Label = UiWidgets.make_label(String(ach.get("desc", "")), 12, ThemeFactory.COL_TEXT_SUB if done else ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(dl)


static func _render_leaderboard_tab(body: VBoxContainer, hof_runs: Array) -> void:
	if hof_runs.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(empty_c)
		var ev: VBoxContainer = VBoxContainer.new()
		ev.add_theme_constant_override("separation", 6)
		empty_c.add_child(ev)
		ev.add_child(UiWidgets.make_label("荣耀榜虚位以待", 16, ThemeFactory.COL_TEXT, true))
		var el: Label = UiWidgets.make_label("完成一局 1984—2026 创业征程，或在【存档与功成身退】殿堂结算终局评价后，您的公司净资产、评级与商业战绩将自动铭刻至 Top 10 荣耀榜。", 13, ThemeFactory.COL_TEXT_SUB)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev.add_child(el)
		return

	var count_show: int = mini(10, hof_runs.size())
	var rank_idx: int = 0
	for i in range(count_show):
		if not (hof_runs[i] is Dictionary):
			continue
		var run: Dictionary = hof_runs[i] as Dictionary
		rank_idx += 1
		var is_top3: bool = rank_idx <= 3
		var medal_bg: Color = ThemeFactory.COL_GOLD if rank_idx == 1 else (ThemeFactory.COL_MEDAL_SILVER if rank_idx == 2 else (ThemeFactory.COL_MEDAL_BRONZE if rank_idx == 3 else ThemeFactory.COL_BRAND_NAVY_RAISED))
		var card_bg: Color = ThemeFactory.COL_AMBER_SOFT if rank_idx == 1 else ThemeFactory.COL_SURFACE
		var card: PanelContainer = UiWidgets.make_card(medal_bg if is_top3 else ThemeFactory.COL_BORDER, card_bg)
		body.add_child(card)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		var medal_txt: String = "1ST" if rank_idx == 1 else ("2ND" if rank_idx == 2 else ("3RD" if rank_idx == 3 else "#%d" % rank_idx))
		# 对照设计稿 #23：荣耀榜行首改用同一套金属勋章插画（1ST/2ND/3RD 刻在金属盘上）
		var medal: MetalMedal = MetalMedal.new(true, null, medal_bg, medal_txt)
		medal.custom_minimum_size = Vector2(54, 54)
		hb.add_child(medal)

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 4)
		hb.add_child(info_v)

		var title_h: HFlowContainer = HFlowContainer.new()
		title_h.add_theme_constant_override("h_separation", 8)
		title_h.add_theme_constant_override("v_separation", 4)
		info_v.add_child(title_h)
		var co_name: String = String(run.get("company_name", "中关村科技企业"))
		title_h.add_child(UiWidgets.make_label(co_name, 15, ThemeFactory.COL_TEXT, true))
		var protag_t: String = String(run.get("protagonist_title", run.get("protag_title", run.get("protagonist_id", ""))))
		if not protag_t.is_empty():
			title_h.add_child(UiWidgets.make_badge(protag_t, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		var rtitle: String = String(run.get("rank_title", ""))
		if not rtitle.is_empty():
			title_h.add_child(UiWidgets.make_badge(rtitle, ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
		# 破产局打红标：其 score 已按 BANKRUPT_SCORE_RATIO 折算，且在榜单中恒排在
		# 所有通关局之后（见 ProfileStore._hof_ranks_before），标记可避免误读为 bug
		if bool(run.get("hardcore_mode", false)):
			title_h.add_child(UiWidgets.make_badge("★ 硬核", ThemeFactory.COL_RED_DARK, Color.WHITE))
		var ch_m_r: String = String(run.get("challenge_mode", ""))
		if ch_m_r == "pure_rd":
			title_h.add_child(UiWidgets.make_badge("⚡ 纯自研", ThemeFactory.COL_GREEN_DARK, Color.WHITE))
		elif ch_m_r == "no_loan":
			title_h.add_child(UiWidgets.make_badge("⚡ 零借贷", ThemeFactory.COL_GOLD_DARK, Color.WHITE))
		var sc_id_r: String = String(run.get("scenario_id", "1984"))
		if sc_id_r != "1984" and not sc_id_r.is_empty():
			title_h.add_child(UiWidgets.make_badge("%s剧本" % sc_id_r, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
		if bool(run.get("endless_mode", false)):
			title_h.add_child(UiWidgets.make_badge("无尽长青", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		var is_bk: bool = bool(run.get("bankrupt", false))
		if is_bk:
			title_h.add_child(UiWidgets.make_badge("资金链断裂", ThemeFactory.COL_RED_DARK, Color.WHITE))

		var nw: int = int(run.get("net_worth", run.get("peak_net_worth", 0)))
		var ipo_yr: int = int(run.get("ipo_year", 0))
		var ipo_done: bool = bool(run.get("ipo_completed", false))
		var ipo_str: String = "%d年IPO" % ipo_yr if ipo_yr > 0 else ("已上市" if ipo_done else "未上市")
		var ma_cnt: int = int(run.get("ma_deals", run.get("ma_deals_done", 0)))
		var own_cnt: int = int(run.get("own_products", 0))
		var date_str: String = String(run.get("end_date", run.get("date", run.get("recorded_at", ""))))
		var meta_parts: PackedStringArray = PackedStringArray([
			"净资产 %s" % ThemeFactory.fmt_compact_money(nw),
			ipo_str,
			"自研 %d 款" % own_cnt,
			"并购 %d 家" % ma_cnt,
		])
		if not date_str.is_empty():
			meta_parts.append(date_str)
		var meta_l: Label = UiWidgets.make_label(" · ".join(meta_parts), 12, ThemeFactory.COL_TEXT_SUB)
		meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_v.add_child(meta_l)

		var grade_s: String = String(run.get("grade", "B"))
		var score_v: int = int(run.get("score", 0))
		var g_col: Color = ThemeFactory.COL_GOLD_DARK if (grade_s == "SSS" or grade_s == "SS") else (ThemeFactory.COL_GREEN_DARK if grade_s == "S" else (ThemeFactory.COL_PRIMARY if grade_s == "A" else ThemeFactory.COL_MUTED))
		var right_v: VBoxContainer = VBoxContainer.new()
		right_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right_v.alignment = BoxContainer.ALIGNMENT_CENTER
		right_v.add_theme_constant_override("separation", 3)
		hb.add_child(right_v)
		right_v.add_child(UiWidgets.make_badge("评级 %s" % grade_s, g_col, Color.WHITE))
		var sc_l: Label = UiWidgets.make_label("%d 分" % score_v, 11, ThemeFactory.COL_MUTED, true)
		sc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right_v.add_child(sc_l)


static func render_credits(body: VBoxContainer) -> void:
	var ver_s: String = String(ProjectSettings.get_setting("application/config/version", "3.1.0"))

	# 1. 品牌与版本主卡片（Opt1 浅瓷白鎏金典藏卡）
	var hero: PanelContainer = PanelContainer.new()
	var hero_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD, 14, 1, 18, 12, 4)
	hero_sb.border_width_bottom = 2
	hero.add_theme_stylebox_override("panel", hero_sb)
	body.add_child(hero)

	var hero_h: HBoxContainer = HBoxContainer.new()
	hero_h.add_theme_constant_override("separation", 14)
	hero.add_child(hero_h)

	var emb_c_tex: Texture2D = ThemeFactory.get_brand_emblem_tex()
	if emb_c_tex != null:
		var emb_c_tr: TextureRect = TextureRect.new()
		emb_c_tr.texture = emb_c_tex
		emb_c_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb_c_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb_c_tr.custom_minimum_size = Vector2(64, 64)
		emb_c_tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hero_h.add_child(emb_c_tr)

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_theme_constant_override("separation", 5)
	hero_h.add_child(hv)

	var htop: HBoxContainer = HBoxContainer.new()
	htop.add_theme_constant_override("separation", 10)
	hv.add_child(htop)
	htop.add_child(UiWidgets.make_label("《创业之路》", 22, ThemeFactory.COL_TEXT, true))
	htop.add_child(UiWidgets.make_badge("v%s · 1984 典藏版" % ver_s, ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_NAVY))
	hv.add_child(UiWidgets.make_label("1984 — 2026  ·  中关村实景沙盘与现代科技公司双主视图商业模拟经营游戏", 13, ThemeFactory.COL_TEXT_SUB))

	var wide_tex: Texture2D = ThemeFactory.get_brand_logo_wide_tex()
	if wide_tex != null:
		var wwrap: PanelContainer = PanelContainer.new()
		wwrap.custom_minimum_size = Vector2(186, 70)
		wwrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wwrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		wwrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 10, 1, 0, 0))
		hero_h.add_child(wwrap)
		var wtr: TextureRect = TextureRect.new()
		wtr.texture = wide_tex
		wtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		wtr.set_anchors_preset(Control.PRESET_FULL_RECT)
		wwrap.add_child(wtr)

	# 2. 引擎与开源许可声明
	_add_credits_card(
		body,
		ThemeFactory.COL_PRIMARY,
		ThemeFactory.COL_SURFACE,
		"引擎技术与开源组件致谢",
		"MIT 开源合规",
		"本作基于 Godot Engine 4.3（GL Compatibility 渲染管线）开发。Godot Engine 版权归 Juan Linietsky、Ariel Manzur 及全体 Godot 贡献者所有，遵循 MIT 开源协议（godotengine.org/license）。内置 FreeType、HarfBuzz、Ogg Vorbis 与 Zlib 等第三方组件均遵循其对应开源许可条款。"
	)

	# 3. 音频系统与可选原声插槽
	_add_credits_card(
		body,
		ThemeFactory.COL_TEAL,
		ThemeFactory.COL_SURFACE,
		"自适应时代配乐与音效系统",
		"64步合成 · OGG扩展",
		"内置 4 个历史年代（1980s / 1990s / 2000s / 2020s）64 步自适应程序化合成配乐引擎，支持 1.2 秒平滑淡入淡出与重大事件音频闪避；同时预留标准本地 OGG 原声覆写插槽（res://assets/audio/bgm_<era>.ogg），支持无损替换自定义或母带级配乐。"
	)

	# 4. Steam 透明 AI 辅助创作声明
	_add_credits_card(
		body,
		ThemeFactory.COL_GOLD,
		ThemeFactory.COL_AMBER_SOFT,
		"AI 辅助创作透明声明（Steam Store 合规披露）",
		"预生成资产 · 零联网",
		"本作部分预渲染静态 2D 美术资产（标题主视觉、时代横幅、2.5D 建筑与角色肖像底图）及部分文案初稿使用了预生成式 AI 辅助工作流，并经人工筛选、重绘合成、风格统一与全面质量审校后随版本打包发布。游戏运行期间不包含任何在线生成式 AI 调用，100% 本地离线可玩。"
	)

	# 5. 原创虚构与时代致敬声明
	_add_credits_card(
		body,
		ThemeFactory.COL_BORDER,
		ThemeFactory.COL_SURFACE_ALT,
		"原创虚构与时代致敬声明",
		"独立原创",
		"本作灵感致敬中国中关村自 1984 年以来的科技创业浪潮与黄金年代商业模拟经典。游戏中全部企业商号、产品名称、人物角色、资本市场标的及历史事件分支均为艺术化虚构创作，不映射现实中的任何特定机构或个人，亦不构成任何投资或商业建议。"
	)


static func _add_credits_card(
	body: VBoxContainer,
	accent: Color,
	bg: Color,
	title: String,
	badge_text: String,
	content: String
) -> void:
	var card: PanelContainer = UiWidgets.make_card(accent, bg)
	body.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)
	var tl: Label = UiWidgets.make_label(title, 15, ThemeFactory.COL_TEXT, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tl)
	top.add_child(UiWidgets.make_badge(badge_text, ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))

	var bl: Label = UiWidgets.make_label(content, 12, ThemeFactory.COL_TEXT_SUB)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(bl)
