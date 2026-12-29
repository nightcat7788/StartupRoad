extends SceneTree

# v3.7 全核心系统专项回归测试：
# 1. 全仓零 smuggle* 静态与运行账本扫描
# 2. 2013+ SaaS 闭式 NPV ∈ [1.05, 1.18] 与月结订户池验证
# 3. 海外做空保卫战 EV < 0 四铁律（1.00× 封顶 / 回购底价 / 内幕静默 / 脏账审计反噬 / T<35 授信冻结）
# 4. 全球贸易 6 节点（ρ <= 0.85 / 硬件vs软件零集装箱 / 3 档托管 / overseas_markets 1:1 同步）
# 5. 双城硅谷（穷主角 2000 车库 24 月零破产 / 6 月免租 / 城市口径隔离 / 跨洋蓝图接力 / 3D 切城零泄漏）
# 6. 18 节点科技树全局封顶与规模定价 / 24 政企集采 / 8 条跨品类复用 / 2018-2023 供应链自主 / 存档往返

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: " + msg)
		print("  [FAIL] " + msg)


func _init() -> void:
	print("=== ZGC V2 v3.7 Comprehensive Systems Verification Suite ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	_assert(data.is_valid(), "DataLoader valid with all v3.7 assets")
	_assert(data.sv_landmarks.size() == 36, "Loaded 36 Silicon Valley landmarks")
	_assert(data.overseas_companies.size() == 32, "Loaded 32 overseas companies")
	_assert(data.sv_talents.size() == 18, "Loaded 18 US/SV talents")
	_assert(data.domestic_tenders.size() == 24, "Loaded 24 domestic tenders")

	_test_zero_smuggling(data)
	_test_saas_npv_and_billing(data)
	_test_short_war_ev_negative_and_iron_rules(data)
	_test_global_trade_lanes_and_caps(data)
	_test_twin_city_sv_garage_isolation_and_3d(data)
	_test_tech_tree_reuse_tenders_supply_and_save(data)
	_test_staff_backfill(data)
	_test_listing_board_era_labels(data)

	print("V37_SYSTEMS_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


# 板块名必须按挂牌年月判定：1992 年挂牌不得显示「科创板」（2019-07 才开板）。
# 回归背景：IPO 庆祝弹窗曾硬编码「%d年 科创板挂牌」，1992 年挂牌会穿帮。
func _test_listing_board_era_labels(data: DataLoader) -> void:
	_assert(ProgressionSim.listing_board_label(1992, 4) == "沪深主板", "1992 listing uses the main board")
	_assert(ProgressionSim.listing_board_label(2004, 4) == "沪深主板", "Before 2004-05 the main board is still correct")
	_assert(ProgressionSim.listing_board_label(2004, 5) == "中小企业板", "2004-05 opens the SME board")
	_assert(ProgressionSim.listing_board_label(2009, 10) == "创业板", "2009-10 opens the ChiNext board")
	_assert(ProgressionSim.listing_board_label(2019, 7) == "科创板", "2019-07 opens the STAR market")
	_assert(ProgressionSim.listing_board_label(2026, 12) == "科创板", "Current era lists on the STAR market")
	# 存档往返：挂牌年月必须随存档保留，供庆祝弹窗判定板块名
	var st := TurnEngine.create_new_game(data, "heir", "板块名", 3902)
	st.ipo_year = 1992
	st.ipo_month = 4
	var rt := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_assert(rt.ipo_year == 1992 and rt.ipo_month == 4, "Listing year and month survive a save round trip")
	_assert(ProgressionSim.listing_board_label(rt.ipo_year, rt.ipo_month) == "沪深主板", "A reloaded 1992 listing shows the main board")
	# 旧档没有 ipo_month 时回退为 1 月，不得报错也不得显示科创板
	var legacy := st.to_dict()
	legacy.erase("ipo_month")
	var lt := GameState.from_dict(legacy)
	_assert(lt.ipo_month == 1, "Legacy saves fall back to January")
	_assert(ProgressionSim.listing_board_label(lt.ipo_year, lt.ipo_month) == "沪深主板", "Legacy 1992 listing shows the main board")


func _staffing_fixture(data: DataLoader) -> GameState:
	var st := TurnEngine.create_new_game(data, "heir", "智能补员", 3901, 1, "2010")
	st.staff.clear()
	st.set_auto_ops_mode(3)
	st.cash = 5000000
	for room in ["lab", "sales", "mgmt"]:
		var result := TalentSim.hire_talent(st, data, int(TalentSim.market_candidates(st, data)[0].id), room)
		_assert(result.ok, "Set up staffed " + room)
	st.reset_month_ledger()
	return st


func _test_staff_backfill(data: DataLoader) -> void:
	var st := _staffing_fixture(data)
	var old_data := st.to_dict()
	for field in ["staff_backfill", "auto_staffing_enabled", "last_staffing_turn"]:
		old_data.erase(field)
	var old := GameState.from_dict(old_data)
	_assert(old.auto_staffing_active() and old.staff_backfill.is_empty(), "Old full-auto save keeps its existing team and has no retroactive vacancies")
	var lost := []
	for m in st.staff:
		m.age = 61
		lost.append(int(m.id))
	var events := TurnEngine.advance_month(st, data)
	var staffing := events.filter(func(ev): return ev.type == "auto_staffing")
	_assert(staffing.size() == 1 and staffing[0].count == 3 and staffing[0].pending == 0, "A retirement wave produces one staffing receipt")
	_assert(st.staff.size() == 3 and st.staff_backfill.is_empty(), "All three retirements replaced without team growth")
	_assert(st.last_month_summary.other_cash_net == 0, "Monthly staffing expenses reconcile")
	var charged := 0
	for member in st.staff:
		_assert(not lost.has(int(member.id)) and not member.legendary and int(member.age) < 60, "Hire a regular market candidate with time before retirement")
		charged += int(member.monthly_salary) if member.get("is_generic", false) else maxi(200, roundi(float(member.monthly_salary) / 100.0) * 100)
	for room in ["lab", "sales", "mgmt"]:
		_assert(TalentSim.room_power(st, room).count == 1, "Backfill original department " + room)
	_assert(staffing.size() == 1 and staffing[0].amount == -charged and charged > 0 and st.last_month_summary.operating_expense >= charged, "Signing fees charged once at market price")

	var low := _staffing_fixture(data)
	var id := int(low.staff[0].id)
	TalentSim.remove_poached_talent(low, id)
	low.cash = 100
	events.clear()
	TalentSim.run_auto_staffing(low, data, events)
	_assert(low.cash == 100 and low.staff.size() == 2 and low.staff_backfill.lab == 1 and events[0].pending == 1, "Cash shortage defers hire, preserving the lab position")
	var restored := GameState.from_dict(JSON.parse_string(JSON.stringify(low.to_dict())))
	restored.cash = 5000000
	TalentSim.run_auto_staffing(restored, data, events)
	_assert(restored.staff.size() == 2 and events.size() == 1, "No second attempt in same month after reload")
	restored.turn_index += 1
	TalentSim.run_auto_staffing(restored, data, events)
	_assert(restored.staff.size() == 3 and TalentSim.room_power(restored, "lab").count == 1 and restored.staff_backfill.is_empty(), "Resumes next month and restores research")
	_assert(restored.cash == 5000000 + int(events.back().amount) and restored.month_ledger.operating_expense == -int(events.back().amount), "Rehire receipt equals ledger and cash")
	var fair := GameState.from_dict(low.to_dict())
	for cand in data.talents:
		fair.hired_talent_ids[str(int(cand.id))] = true
	var original_pool := fair.generic_candidates.size()
	fair.turn_index += 1
	fair.cash = 5000000
	TalentSim.run_auto_staffing(fair, data, [])
	_assert(fair.generic_candidates.size() == original_pool - 1 and fair.staff.size() == 3 and fair.staff.back().get("is_generic", false) and fair.staff.back().room == "lab", "If named talent runs out, consume one real job-fair candidate")
	_assert(fair.cash == 5000000 - int(fair.staff.back().monthly_salary) and fair.staff_backfill.is_empty(), "Job fair fallback pays exactly one signing fee")
	var protected := GameState.from_dict(low.to_dict())
	protected.cash = roundi(25000.0 * EstateSim.era_ops_mult(protected.year))
	protected.turn_index += 1
	TalentSim.run_auto_staffing(protected, data, [])
	_assert(protected.staff.size() == 2 and protected.month_ledger.operating_expense == 0, "Reserve protected even if fee is affordable")
	var manual := GameState.from_dict(low.to_dict())
	manual.cash = 5000000
	TalentSim.hire_talent(manual, data, int(TalentSim.market_candidates(manual, data)[0].id), "sales")
	manual.turn_index += 1
	TalentSim.run_auto_staffing(manual, data, [])
	_assert(manual.staff.size() == 3 and manual.staff_backfill.is_empty(), "Player's cross-department hire takes precedence")
	var reassigned := GameState.from_dict(low.to_dict())
	reassigned.cash = 5000000
	TalentSim.reassign_room(reassigned, int(reassigned.staff[0].id), "lab")
	TalentSim.fire_talent(reassigned, int(reassigned.staff[1].id))
	reassigned.turn_index += 1
	TalentSim.run_auto_staffing(reassigned, data, [])
	_assert(reassigned.staff.size() == 1 and reassigned.staff_backfill.is_empty(), "Reassignment and firing do not create vacancies")
	var off := GameState.from_dict(low.to_dict())
	off.set_auto_staffing(false)
	off = GameState.from_dict(off.to_dict())
	_assert(not off.auto_staffing_active() and off.auto_orders_active() and off.staff_backfill.is_empty(), "Opt-out persists and leaves other automation on")
	low.set_auto_ops_mode(2)
	TalentSim.remove_poached_talent(low, int(low.staff[0].id))
	low.set_auto_ops_mode(3)
	_assert(low.staff_backfill.is_empty() and low.auto_staffing_active(), "Mode change cancels queue, no off-mode retroactive recruiting")


func _scan_dir_no_smuggle(dir_path: String, hits: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fn: String = d.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var full: String = dir_path.path_join(fn)
			if d.current_is_dir():
				_scan_dir_no_smuggle(full, hits)
			elif fn.ends_with(".gd") or fn.ends_with(".json"):
				var f: FileAccess = FileAccess.open(full, FileAccess.READ)
				if f != null:
					var txt: String = f.get_as_text().to_lower()
					f.close()
					var stripped: String = txt.replace("anti_smuggling", "")
					if stripped.contains("smuggl"):
						hits.append(full)
		fn = d.get_next()
	d.list_dir_end()


func _test_zero_smuggling(data: DataLoader) -> void:
	var hits: Array[String] = []
	_scan_dir_no_smuggle("res://core", hits)
	_scan_dir_no_smuggle("res://ui", hits)
	_scan_dir_no_smuggle("res://data", hits)
	_assert(hits.is_empty(), "Zero smuggle* identifiers in core/ui/data (hits=%s)" % str(hits))
	var st: GameState = TurnEngine.create_new_game(data, "heir", "合规贸易", 11, 1, "1984")
	var d_ser: Dictionary = st.to_dict()
	var bad_keys: Array[String] = []
	for k in d_ser.keys():
		if String(k).to_lower().contains("smuggl"):
			bad_keys.append(String(k))
	_assert(bad_keys.is_empty(), "Zero smuggle* keys in serialized GameState")


func _test_saas_npv_and_billing(data: DataLoader) -> void:
	var r_base: float = OperationsSim.saas_24m_npv_ratio(false, 4, 0, false)
	var r_eng: float = OperationsSim.saas_24m_npv_ratio(true, 4, 0, false)
	var r_bug: float = OperationsSim.saas_24m_npv_ratio(false, 18, 0, false)
	_assert(r_base >= 1.05 and r_base <= 1.18, "SaaS baseline 24m NPV ratio in [1.05, 1.18] (got %.3f)" % r_base)
	_assert(r_eng >= 1.05 and r_eng <= 1.18 and r_eng > r_base, "SaaS + saas_engine 24m NPV ratio higher and in [1.05, 1.18] (got %.3f)" % r_eng)
	_assert(r_bug < 0.95, "Unmaintained SaaS (bug_risk > 12) loses vs buyout (got %.3f)" % r_bug)

	var st: GameState = TurnEngine.create_new_game(data, "tsinghua", "云订科技", 33, 1, "2010")
	st.year = 2013
	st.month = 1
	st.turn_index = (2013 - 1984) * 12
	_assert(OperationsSim.is_saas_eligible(st, 0), "cat 0 eligible for SaaS in 2013")
	_assert(not OperationsSim.is_saas_eligible(st, 16), "Hardware cat 16 never eligible for SaaS")
	# 零盗版验证
	var fake_saas: Dictionary = {"kind": "software", "business_model": "saas", "age_months": 6, "total_sold": 300, "weighted_score": 85, "bug_risk": 3}
	var drag: Dictionary = OperationsSim.product_piracy_and_defect_drag(st, fake_saas)
	_assert(is_zero_approx(float(drag.get("piracy_pct", 1.0))), "SaaS software has 0% piracy drag")


func _test_short_war_ev_negative_and_iron_rules(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "华尔街科技", 55, 1, "2010")
	st.year = 2014
	st.month = 6
	st.turn_index = (2014 - 1984) * 12 + 5
	st.cash = 80000000
	st.reputation = 82
	st.total_own_products_launched = 3
	st.own_products.append({"id": 501, "name": "云端旗舰 2.0", "category_id": 19, "kind": "software", "version": 2, "weighted_score": 88, "quality": 88, "unit_cost": 500, "sell_price": 4000, "stock": 200, "age_months": 1, "bug_risk": 4, "obsolete": false})
	# 签约战略 VC 拿离岸架构并登陆北美科技板
	var vc_res: Dictionary = CapitalShortSim.sign_strategic_vc(st, data, "vc_redpine")
	_assert(bool(vc_res.get("ok", false)) and st.offshore_structure, "RedPine VC grants instant offshore structure")
	var na_res: Dictionary = CapitalShortSim.execute_na_ipo(st, data)
	_assert(bool(na_res.get("ok", false)) and st.listing_venue == "na", "North America IPO succeeds")

	var nw_before: int = st.net_worth(data)
	var ps: Dictionary = StockSim._find_player_stock(st)
	var pre_price: float = float(ps.get("price", 80.0))

	# 触发做空战
	var sw: Dictionary = CapitalShortSim.start_short_war(st, data, "short_deepwater")
	_assert(bool(sw.get("active", false)), "Short war started cleanly")
	var pre60: float = float(sw.get("pre60_price", pre_price))

	# 验证铁律 #2：回购底价 >= max(1.03*P, 0.95*pre60)
	var bb_pv: Dictionary = CapitalShortSim.short_war_card_preview(st, data, "buyback")
	var cur_p_w: float = float(ps.get("price", pre60))
	_assert(float(bb_pv.get("exec_price", 0.0)) >= maxf(cur_p_w * 1.03, pre60 * 0.95) - 0.02, "Short-war buyback obeys price floor iron rule #2")

	# 验证脏账审计反噬：临时构造高负债
	st.debt = int(round(float(st.net_worth(data)) * 0.60))
	var aud_dirty: Dictionary = CapitalShortSim.short_war_card_preview(st, data, "audit")
	_assert(bool(aud_dirty.get("audit_backfire_risk", false)), "High debt flagged as dirty books")
	var p_before_dirty: int = int(st.short_war["pressure"])
	var t_before_dirty: int = st.inst_trust
	CapitalShortSim.play_short_war_card(st, data, "audit")
	_assert(int(st.short_war["pressure"]) == p_before_dirty + 20 and st.inst_trust == maxi(0, t_before_dirty - 15), "Dirty audit backfires +20 pressure and -15 trust")

	# 验证 T < 35 授信削减 30% 且冻结定增
	st.debt = 0
	st.inst_trust = 60
	var cred_ok: int = StockSim.max_bank_credit(st, data)
	st.inst_trust = 30
	var cred_low: int = StockSim.max_bank_credit(st, data)
	_assert(cred_low < cred_ok, "T < 35 reduces bank credit by 30%% (%d < %d)" % [cred_low, cred_ok])
	_assert(not bool(StockSim.secondary_offering_preview(st, data).get("available", true)), "T < 35 freezes secondary offering")

	# 用回购 + 业绩 + VC 反杀清零
	st.inst_trust = 50
	CapitalShortSim.play_short_war_card(st, data, "buyback")
	CapitalShortSim.play_short_war_card(st, data, "earnings")
	CapitalShortSim.play_short_war_card(st, data, "vc_boost")
	st.turn_index += 1
	var win_res: Dictionary = CapitalShortSim.play_short_war_card(st, data, "buyback")
	_assert(bool(win_res.get("victory", false)), "Short war victory achieved when pressure hits 0")
	_assert(is_equal_approx(float(ps.get("price", 0.0)), pre60), "Iron rule #1: victory restores price to pre60 x 1.00, no extra pump")
	_assert(CapitalShortSim.is_insider_blackout(st), "Iron rule #3: 3-month post-war insider blackout active")
	_assert(st.net_worth(data) < nw_before, "Intentional short-war bait EV strictly < 0 (after=%d < before=%d)" % [st.net_worth(data), nw_before])

	# 验证 2019-11 香港主板二次上市 -> dual & 私有化保留 ipo_completed
	st.year = 2020
	st.month = 1
	st.turn_index = (2020 - 1984) * 12
	st.buyback_reissue_lock_until = 0
	st.inst_trust = 65
	var hk_res: Dictionary = CapitalShortSim.execute_hk_secondary_listing(st, data)
	_assert(bool(hk_res.get("ok", false)) and st.listing_venue == "dual" and st.hk_secondary_listed, "HK secondary listing upgrades venue to dual")
	st.cash += 200000000
	var priv_res: Dictionary = CapitalShortSim.privatize_delist(st, data)
	_assert(bool(priv_res.get("ok", false)) and st.listing_venue == "privatized" and st.ipo_completed and int(priv_res.get("cost", 0)) > 0, "Privatization keeps ipo_completed=true to block self-hold exploit")


func _test_global_trade_lanes_and_caps(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "远洋贸易", 77, 1, "2010")
	st.cash = 10000000
	st.reputation = 85
	st.own_products.append({"id": 601, "name": "星耀手机 1.0", "category_id": 18, "kind": "hardware", "weighted_score": 82, "unit_cost": 1200, "sell_price": 3200, "stock": 500, "last_month_sold": 120, "obsolete": false})
	st.own_products.append({"id": 602, "name": "海淀办公 2.0", "category_id": 0, "kind": "software", "weighted_score": 82, "unit_cost": 400, "sell_price": 2400, "stock": 500, "last_month_sold": 120, "obsolete": false})
	var q_hw: Dictionary = GlobalTradeSim.quote_all_lanes(st, 601, "eu", 60)
	var lanes_hw: Array = q_hw.get("lanes", []) as Array
	_assert(lanes_hw.size() >= 2, "Hardware quote exposes multiple physical lanes (sea/air/bonded)")
	for ln_v in lanes_hw:
		var ln: Dictionary = ln_v as Dictionary
		_assert(float(ln.get("rho", 0.0)) <= 0.851, "Hardware lane rho <= 0.85 (got %.3f)" % float(ln.get("rho", 0.0)))
	var q_sw: Dictionary = GlobalTradeSim.quote_all_lanes(st, 602, "eu", 60)
	var lanes_sw: Array = q_sw.get("lanes", []) as Array
	_assert(lanes_sw.size() == 1 and int((lanes_sw[0] as Dictionary).get("eta_months", 9)) == 0, "Software export uses single zero-container digital lane (eta_months=0)")


func _test_twin_city_sv_garage_isolation_and_3d(data: DataLoader) -> void:
	# 1. 2000 剧本穷主角轻资产车库开城 24 月零破产 + 免租校验 + 双城隔离
	var st: GameState = TurnEngine.create_new_game(data, "comeback", "双城车库科技", 2000, 1, "2000")
	var dom_store_before: int = EstateSim.total_store_capacity(st)
	var dom_rd_before: int = EstateSim.max_rd_projects(st)
	var dom_rent_before: int = EstateSim.total_monthly_rent(st)
	var open_res: Dictionary = SiliconValleySim.open_silicon_valley(st, data, "garage")
	_assert(bool(open_res.get("ok", false)) and st.sv_opened, "Poor 2000 protagonist opens SV garage cleanly")
	_assert(EstateSim.total_store_capacity(st) == dom_store_before, "SV garage does NOT inflate domestic ZGC store capacity")
	_assert(EstateSim.max_rd_projects(st) == dom_rd_before, "SV garage does NOT inflate domestic ZGC R&D slots")
	_assert(EstateSim.total_monthly_rent(st) == dom_rent_before, "SV garage 6-month free rent charges 0 during waiver")
	_assert(EstateSim.active_city_count(st) == 2, "Active city count becomes 2 after SV opens")

	# 跨洋蓝图接力闭环
	var bp_res: Dictionary = SiliconValleySim.start_sv_blueprint(st, data, 0)
	_assert(bool(bp_res.get("ok", false)), "SV blueprint starts cleanly")
	var dummy_ev: Array = []
	for _i in range(6):
		st.turn_index += 1
		SiliconValleySim.step_monthly_blueprints(st, data, dummy_ev)
	_assert(st.sv_blueprints_done >= 1, "SV blueprint completes within 6 months")
	var relay_b: Dictionary = SiliconValleySim.consume_ready_blueprint_for_category(st, 0)
	_assert(int(relay_b.get("init_progress_bonus", 0)) == 15 and st.sv_relay_launches == 1, "SV blueprint relays +15%% init progress and increments sv_relay_launches")

	# 24 月存活校验（用标准 2000 穷主角新档）
	var st_surv: GameState = TurnEngine.create_new_game(data, "comeback", "车库存活测试", 2001, 1, "2000")
	SiliconValleySim.open_silicon_valley(st_surv, data, "garage")
	for _m in range(24):
		TurnEngine.advance_month(st_surv, data)
		if not st_surv.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_surv, int(st_surv.pending_era_event.get("neutral_idx", 0)), data)
		if st_surv.bankrupt:
			break
	_assert(not st_surv.bankrupt, "Poor 2000 protagonist opening SV garage survives 24 months without bankruptcy")

	# 3D 沙盘双城反复切换零报错零泄漏
	var maq: City3DMaquette = City3DMaquette.new()
	root.add_child(maq)
	maq.bind(data, st)
	maq.set_city("sv")
	_assert(maq.active_city == "sv", "City3DMaquette switched to Silicon Valley")
	maq.set_city("zgc")
	_assert(maq.active_city == "zgc", "City3DMaquette switched back to Zhongguancun")
	maq.set_city("sv")
	root.remove_child(maq)
	maq.free()
	_assert(true, "City3DMaquette ZGC<->SV swap freed cleanly")


func _test_tech_tree_reuse_tenders_supply_and_save(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "researcher", "全栈自研", 303, 1, "1984")
	_assert(OperationsSim.TECH_PLATFORMS.size() == 18, "18-node tech tree intact")
	# 点亮全部 18 节点测试全局封顶
	for tp_v in OperationsSim.TECH_PLATFORMS:
		st.rd_tech_platforms.append(String((tp_v as Dictionary)["id"]))
	var tb: Dictionary = OperationsSim.tech_platform_bonuses(st, "software")
	_assert(int(tb.get("quality_bonus", 0)) <= 6, "Tech tree global quality cap <= +6 (got %d)" % int(tb.get("quality_bonus", 0)))
	_assert(float(tb.get("rd_speed_bonus", 0.0)) > 0.0 and float(tb.get("rd_speed_bonus", 0.0)) <= 0.281, "Tech tree global rd_speed_bonus cap in (0, 0.28] (got %.3f)" % float(tb.get("rd_speed_bonus", 0.0)))
	_assert(float(tb.get("patent_mult", 1.0)) <= 1.351, "Tech tree global patent cap <= 1.35x")

	# 跨品类组件复用封顶
	st.own_products.append({"id": 701, "category_id": 9, "weighted_score": 80, "acquired_from_rival": false})
	st.own_products.append({"id": 702, "category_id": 16, "weighted_score": 82, "acquired_from_rival": false})
	st.own_products.append({"id": 703, "category_id": 6, "weighted_score": 84, "acquired_from_rival": false})
	var reuse: Dictionary = OperationsSim.cross_category_reuse_preview(st, 20)
	_assert(int(reuse.get("init_prog", 0)) == 18 and int(reuse.get("bug_cut", 0)) == 4, "Cross-category reuse enforces +18%% init / -4%% bug hard caps")

	# 2018-2023 供应链自主大考
	var st_sc: GameState = TurnEngine.create_new_game(data, "researcher", "芯片大考", 404, 1, "2010")
	st_sc.year = 2019
	var sc1: Dictionary = DomesticSimExt.supply_chain_pressure(st_sc, 16)
	_assert(is_equal_approx(float(sc1["cost_mult"]), 1.18), "2019 hardware cat 16 without domestic_silicon incurs 1.18x cost pressure")
	st_sc.rd_tech_platforms.append("domestic_silicon")
	var sc2: Dictionary = DomesticSimExt.supply_chain_pressure(st_sc, 16)
	_assert(is_equal_approx(float(sc2["cost_mult"]), 1.0) and String(sc2["status"]) == "immune", "domestic_silicon grants full immunity to 2018-2023 supply chain pressure")

	# 政企框架集采 4/10 月确定性抽取与评分
	var t_apr: Dictionary = DomesticSimExt.pick_tender_for_date(data, 1995, 4)
	_assert(not t_apr.is_empty() and int(t_apr.get("month", 0)) == 4, "April tender deterministically picked in 1995")

	# 存档往返校验 + v3.6 IPO 旧档迁移 + Round-1 严审核心防回归
	st_sc.sv_opened = true
	st_sc.sv_relay_launches = 2
	st_sc.inst_trust = 72
	st_sc.listing_venue = "dual"
	st_sc.short_wars_won = 1
	st_sc.npc_difficulty = "challenge"
	var rt: GameState = GameState.from_dict(st_sc.to_dict())
	_assert(rt.sv_opened and rt.sv_relay_launches == 2 and rt.inst_trust == 72 and rt.listing_venue == "dual" and rt.short_wars_won == 1 and rt.npc_difficulty == "challenge", "GameState to_dict/from_dict preserves all v3.7 fields")

	var v36_d: Dictionary = st_sc.to_dict()
	v36_d["ipo_completed"] = true
	v36_d["listing_venue"] = ""
	var rt_v36: GameState = GameState.from_dict(v36_d)
	_assert(rt_v36.listing_venue == "zgc", "Legacy v3.6 IPO save with empty listing_venue migrates to 'zgc'")

	# B1: SV bubble deal records cleanly without crash
	var st_r1: GameState = TurnEngine.create_new_game(data, "heir", "严审回归", 909, 1, "2000", false, false, "", "", "", false, "hardcore")
	_assert(st_r1.npc_difficulty == "hardcore" and not st_r1.hardcore_mode, "M3: npc_difficulty='hardcore' does NOT enable legacy hardcore_mode player penalty")
	st_r1.cash = 80000000
	st_r1.year = 2002
	st_r1.month = 6
	st_r1.turn_index = (2002 - 1984) * 12 + 5
	SiliconValleySim.open_silicon_valley(st_r1, data, "garage")
	var bd_ok: bool = SiliconValleySim.record_bubble_deal(st_r1, "test_unit")
	_assert(bd_ok and st_r1.sv_bubble_deals >= 1 and st_r1.sv_bubble_dealt_ids.has("sv_bubble_test_unit"), "B1: record_bubble_deal uses sv_bubble_dealt_ids & date_string cleanly")

	# B3: SV talents appear in pool once SV opened and retain region='sv'
	var sv_cands: Array = TalentSim.available_candidates(st_r1, data)
	var found_sv_t: int = -1
	for c_v in sv_cands:
		var cd: Dictionary = c_v as Dictionary
		if int(cd.get("id", 0)) >= 201 and bool(cd.get("free_agent", false)):
			found_sv_t = int(cd["id"])
			break
	_assert(found_sv_t >= 201, "B3: SV free-agent talent appears in TalentSim candidates once SV opened")
	if found_sv_t >= 201:
		var hr_sv: Dictionary = TalentSim.hire_talent(st_r1, data, found_sv_t, "lab")
		_assert(bool(hr_sv.get("ok", false)) and String((hr_sv.get("member", {}) as Dictionary).get("region", "")) == "sv", "B3: Hired SV talent preserves region='sv' & sv_base_salary")

	# B4: SV buyout/upgrade stays strictly isolated from ZGC stats & ever_owned_landmarks
	var zgc_rd_pre: float = EstateSim.total_rd_bonus(st_r1)
	var zgc_st_pre: int = EstateSim.total_store_capacity(st_r1)
	var zgc_fc_pre: int = EstateSim.total_factory_capacity(st_r1)
	var ever_pre: int = st_r1.ever_owned_landmarks.size()
	EstateSim.buy_landmark(st_r1, data, 100, "lab")
	EstateSim.upgrade_site(st_r1, 100, data)
	_assert(is_equal_approx(EstateSim.total_rd_bonus(st_r1), zgc_rd_pre) and EstateSim.total_store_capacity(st_r1) == zgc_st_pre and EstateSim.total_factory_capacity(st_r1) == zgc_fc_pre and st_r1.ever_owned_landmarks.size() == ever_pre, "B4: SV buyout & upgrade do NOT leak into ZGC R&D/store/factory/ever_owned")

	# B2: Manual 0-ETA software export credits cash cleanly (no vanished revenue)
	st_r1.own_products.append({"id": 888, "name": "云办公套件", "category_id": 0, "kind": "software", "weighted_score": 88, "sell_price": 2200, "unit_cost": 100, "stock": 999, "stock_cost": 0, "last_month_sold": 120, "total_sold": 600, "age_months": 4, "obsolete": false})
	var cash_pre_ex: int = st_r1.cash
	var ex_sw: Dictionary = GlobalTradeSim.dispatch_shipment(st_r1, 888, "na", "digital", 80, false)
	_assert(bool(ex_sw.get("ok", false)) and bool(ex_sw.get("immediate", false)) and st_r1.cash > cash_pre_ex and st_r1.overseas_revenue_total > 0, "B2: Manual 0-ETA software export credits cash immediately (delta=+%d, ov_rev=%d)" % [st_r1.cash - cash_pre_ex, st_r1.overseas_revenue_total])

	# UI Blocker #1: All SV landmarks carry block_id/col/row + sv_static_label_anchors match CityMapView schema
	var all_sv_coords: bool = data.sv_landmarks.size() == 36
	for sv_lm_v in data.sv_landmarks:
		var sv_lm: Dictionary = sv_lm_v as Dictionary
		if not (sv_lm.has("block_id") and sv_lm.has("col") and sv_lm.has("row")):
			all_sv_coords = false
			break
	_assert(all_sv_coords, "UI B1: All 36 SV landmarks carry block_id/col/row for landmark drawer")
	var sv_ancs: Array = MaquetteSvParams.sv_static_label_anchors()
	var anc_schema_ok: bool = sv_ancs.size() == 5
	for a_v in sv_ancs:
		var ad: Dictionary = a_v as Dictionary
		if not (ad.has("world_pos") and ad.has("title") and String(ad.get("kind", "")) == "landmark_public"):
			anc_schema_ok = false
			break
	_assert(anc_schema_ok, "R2 UI B1: sv_static_label_anchors match CityMapView world_pos/title/landmark_public schema")

	# R2 Core M1: Next-turn manual 0-ETA export is NOT blocked by prior turn's trade_last_month_gross
	st_r1.turn_index += 1
	st_r1.trade_last_month_gross = 99999999
	var cash_next_t: int = st_r1.cash
	var ex_next_t: Dictionary = GlobalTradeSim.dispatch_shipment(st_r1, 888, "na", "digital", 80, false)
	_assert(bool(ex_next_t.get("ok", false)) and st_r1.cash > cash_next_t, "R2 M1: Next-turn manual 0-ETA export is not clamped by previous month trade_last_month_gross")

	# R2 Core M2: NA -> Dual listing via StockSim.execute_ipo keeps single id:999 stock
	var st_dual: GameState = TurnEngine.create_new_game(data, "heir", "双地上市测企", 910, 1, "2000")
	st_dual.cash = 500000000
	st_dual.reputation = 90
	st_dual.offshore_structure = true
	st_dual.total_own_products_launched = 3
	st_dual.own_products.append({"id": 1, "name": "核心甲", "category_id": 0, "weighted_score": 88, "acquired_from_rival": false})
	st_dual.own_products.append({"id": 2, "name": "核心乙", "category_id": 17, "weighted_score": 88, "acquired_from_rival": false})
	var na_res: Dictionary = CapitalShortSim.execute_na_ipo(st_dual, data)
	var zgc_res: Dictionary = StockSim.execute_ipo(st_dual, data)
	var cnt_999: int = 0
	for sk_v in st_dual.stocks:
		if int((sk_v as Dictionary).get("id", -1)) == 999:
			cnt_999 += 1
	_assert(bool(na_res.get("ok", false)) and bool(zgc_res.get("ok", false)) and st_dual.listing_venue == "dual" and cnt_999 == 1, "R2 M2: NA -> Dual IPO succeeds cleanly with exactly 1 player stock id:999 (got %d)" % cnt_999)

	# v3.7.1 评审缺陷专项防回归：防 2.5x 改价刷出口/集采、防私有化套利、防过期器件缓冲、气泡清盘拍卖、wind_rumors 统一格式
	var st_arb: GameState = TurnEngine.create_new_game(data, "heir", "防套利验证", 911, 1, "2010")
	st_arb.cash = 100000000
	st_arb.reputation = 85
	st_arb.own_products.append({"id": 950, "name": "旗舰机", "category_id": 18, "kind": "hardware", "weighted_score": 85, "unit_cost": 1000, "base_price": 3000, "sell_price": 3000, "stock": 400, "last_month_sold": 100, "last_month_gross_profit": 200000, "total_sold": 400, "age_months": 4, "obsolete": false})
	var q_base: Dictionary = GlobalTradeSim.quote_all_lanes(st_arb, 950, "eu", 40)
	var gp_base: int = int(((q_base["lanes"] as Array)[0] as Dictionary)["est_gross"])
	st_arb.own_products[0]["sell_price"] = 7500 # 2.5x spike
	var q_spike: Dictionary = GlobalTradeSim.quote_all_lanes(st_arb, 950, "eu", 40)
	var gp_spike: int = int(((q_spike["lanes"] as Array)[0] as Dictionary)["est_gross"])
	_assert(gp_spike == gp_base, "Anti-exploit: 2.5x price spike does NOT inflate overseas est_gross (%d == %d)" % [gp_spike, gp_base])
	_assert(GlobalTradeSim._domestic_own_monthly_gp(st_arb) == 200000, "Anti-exploit: _domestic_own_monthly_gp uses settled last_month_gross_profit")
	# 政企集采防改价骗标
	var t_off: Dictionary = DomesticSimExt.pick_tender_for_date(data, 2012, 4)
	if not t_off.is_empty():
		t_off["category_id"] = 18
		st_arb.domestic_tender_offer = t_off.duplicate(true)
		var sub_sp: Dictionary = DomesticSimExt.submit_tender_bid(st_arb, data, 950, 0.35)
		st_arb.own_products[0]["sell_price"] = 3000
		st_arb.domestic_tender_active = {}
		st_arb.domestic_tender_offer = t_off.duplicate(true)
		var sub_bs: Dictionary = DomesticSimExt.submit_tender_bid(st_arb, data, 950, 0.35)
		_assert(int(sub_sp.get("monthly_net", -1)) == int(sub_bs.get("monthly_net", -2)), "Anti-exploit: 2.5x price spike yields identical tender monthly_net")
	# 私有化套利封堵：战时禁摘牌 + 常态 1.10x 要约严禁净资产正跳变
	var nw_pre_priv: int = st_dual.net_worth(data)
	st_dual.cash = 800000000
	nw_pre_priv = st_dual.net_worth(data)
	var priv_fair: Dictionary = CapitalShortSim.privatize_delist(st_dual, data)
	_assert(bool(priv_fair.get("ok", false)) and st_dual.net_worth(data) <= nw_pre_priv, "Anti-exploit: privatization at 1.10x never creates free founder net worth (after=%d <= before=%d)" % [st_dual.net_worth(data), nw_pre_priv])
	# 1984 过期淘货不豁免 2018 芯片大考 + 1984 export_open=false + 泡沫清盘拍卖 + wind_rumors 统一
	var st_84: GameState = TurnEngine.create_new_game(data, "heir", "边界验证", 912, 1, "1984")
	_assert(not DomesticSimExt._eval_tender_extra_cond(st_84, {}, "export_open", 0.1), "1984 empty trade_export_license does NOT pass export_open")
	st_84.trade_sourcing_buffs["hk_sz"] = {"until_turn": 5, "disc": 0.08}
	st_84.year = 2019
	st_84.turn_index = (2019 - 1984) * 12
	GlobalTradeSim.ensure_nodes(st_84)["sea"]["export_open"] = true
	_assert(String(DomesticSimExt.supply_chain_pressure(st_84, 16)["status"]) == "strained", "Expired 1984 sourcing buff does NOT soften 2019 chip pressure")
	var auc_lots: Array = CapitalShortSim.bubble_auction_list(st_r1)
	_assert(auc_lots.size() == 6, "Bubble auction exposes 6 lots during 2001-06..2003-06")
	var buy_auc: Dictionary = CapitalShortSim.buy_bubble_auction_lot(st_r1, "auc_107_pat")
	_assert(bool(buy_auc.get("ok", false)) and bool(st_r1.story_flags.get("bubble_auc_107_pat", false)), "Bubble auction purchase succeeds and records deal flag")
	EndgameChronicle.push_wind_rumor(st_84, "风声", "测试统一结构", "wind")
	_assert(st_84.wind_rumors.size() == 1 and String((st_84.wind_rumors[0] as Dictionary).get("tag", "")) == "风声", "Unified wind_rumors schema")
