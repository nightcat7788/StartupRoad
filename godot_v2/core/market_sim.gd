class_name MarketSim
extends RefCounted


const AD_TIERS: Array = [
	{"name": "自然口碑", "cost": 0, "boost": 1.00},
	{"name": "报刊广宣", "cost": 4000, "boost": 1.18},
	{"name": "大牌电视推广", "cost": 12000, "boost": 1.36},
]


static func init_category_markets(state: GameState, data: DataLoader) -> void:
	state.category_markets.clear()
	for c in data.categories:
		var cid: int = int(c.get("id", 0))
		var base_cap: int = maxi(1000, int(c.get("market_cap_base", 10000)))
		state.category_markets[str(cid)] = {
			"capacity": base_cap,
			"base": base_cap,
			"trend_pct": 2.4,
		}


static func step_category_markets(state: GameState, data: DataLoader, rng: RandomNumberGenerator) -> void:
	if state.category_markets.is_empty():
		init_category_markets(state, data)
	for c in data.categories:
		var cid: int = int(c.get("id", 0))
		var key: String = str(cid)
		var rec: Dictionary = state.category_markets.get(key, {"capacity": int(c.get("market_cap_base", 10000)), "base": int(c.get("market_cap_base", 10000)), "trend_pct": 2.0})
		var unlock_m: int = int(c.get("unlock_month", 0))
		var base_cap: int = maxi(1000, int(rec.get("base", 10000)))
		var cur_cap: int = maxi(500, int(rec.get("capacity", base_cap)))
		var age_m: int = state.turn_index - unlock_m
		var drift: float = 0.0
		if age_m < 0:
			drift = 0.005
		elif age_m < 96:
			# 上升成长期（还原 DOS 1983-1998 跨月市场容量持续扩张）
			drift = rng.randf_range(0.012, 0.036)
		elif age_m < 240:
			# 成熟震荡期
			drift = rng.randf_range(-0.010, 0.018)
		else:
			# 老品类迭代分化期（传统软盘/Modem温和回落，核心软件/芯片保持韧性）
			var is_legacy_hw: bool = cid in [8, 11, 12, 13]
			drift = rng.randf_range(-0.022, 0.004) if is_legacy_hw else rng.randf_range(-0.008, 0.014)
		var next_cap: int = clampi(int(round(float(cur_cap) * (1.0 + drift))), int(round(float(base_cap) * 0.45)), base_cap * 12)
		rec["capacity"] = next_cap
		rec["trend_pct"] = snappedf(drift * 100.0, 0.1)
		state.category_markets[key] = rec


static func category_market_info(state: GameState, data: DataLoader, category_id: int) -> Dictionary:
	var rec: Dictionary = state.category_markets.get(str(category_id), {})
	if rec.is_empty():
		var c: Dictionary = data.categories_by_id.get(category_id, {})
		var b: int = maxi(1000, int(c.get("market_cap_base", 10000)))
		return {"capacity": b, "base": b, "trend_pct": 2.0, "mult": 1.0, "badge": "稳健"}
	var cap: int = int(rec.get("capacity", 10000))
	var base: int = maxi(1000, int(rec.get("base", 10000)))
	var tr: float = float(rec.get("trend_pct", 0.0))
	var ratio: float = float(cap) / float(base)
	var mult: float = clampf(0.92 + log(maxf(0.45, ratio)) * 0.11 + tr * 0.015, 0.88, 1.18)
	var badge: String = "↑景气爆增" if tr >= 2.2 else ("↓代际退潮" if tr <= -0.8 else "→稳步扩张")
	return {"capacity": cap, "base": base, "trend_pct": tr, "mult": mult, "badge": badge}


static func ad_tier_cost(state: GameState, tier: int) -> int:
	var clamped: int = clampi(tier, 0, AD_TIERS.size() - 1)
	var base_c: int = int(AD_TIERS[clamped]["cost"])
	if base_c <= 0:
		return 0
	var mult: float = EstateSim.era_economy_mult(state.year) if state != null else 1.0
	return int(round(float(base_c) * mult / 500.0)) * 500


static func set_product_ad_tier(state: GameState, product_key: String, tier: int) -> Dictionary:
	var target: Dictionary = _find_product_by_key(state, product_key)
	if target.is_empty():
		return {"ok": false, "msg": "未找到该在售产品。"}
	var clamped: int = clampi(tier, 0, AD_TIERS.size() - 1)
	target["ad_tier"] = clamped
	var info: Dictionary = AD_TIERS[clamped]
	var cost: int = ad_tier_cost(state, clamped)
	var pct: int = int(round((float(info["boost"]) - 1.0) * 100.0))
	return {"ok": true, "msg": "【%s】已设为「%s」（月费 ¥%d，销量与市占 +%d%%）。" % [String(target.get("name", "")), String(info["name"]), cost, pct]}


static func total_monthly_ad_spend(state: GameState) -> int:
	var total: int = 0
	for ag in state.agencies:
		total += ad_tier_cost(state, int(ag.get("ad_tier", 0)))
	for op in state.own_products:
		total += ad_tier_cost(state, int(op.get("ad_tier", 0)))
	return total


static func product_last_month_net(state: GameState, prod: Dictionary, is_agency: bool) -> Dictionary:
	var sold: int = int(prod.get("last_month_sold", 0))
	var sell_p: int = int(prod.get("sell_price", 0))
	var unit_c: int = int(prod.get("cost_price", 0)) if is_agency else int(prod.get("unit_cost", 0))
	var gross_profit: int = sold * (sell_p - unit_c)
	var ad_t: int = clampi(int(prod.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
	var ad_c: int = ad_tier_cost(state, ad_t)
	return {
		"sold": sold,
		"unit_margin": sell_p - unit_c,
		"gross_profit": gross_profit,
		"ad_cost": ad_c,
		"net_profit": gross_profit - ad_c,
	}


static func estimate_ad_roi(state: GameState, prod: Dictionary, is_agency: bool, tier: int) -> Dictionary:
	var clamped: int = clampi(tier, 0, AD_TIERS.size() - 1)
	var ad_c: int = ad_tier_cost(state, clamped)
	var boost: float = float(AD_TIERS[clamped]["boost"]) - 1.0
	var cur_sold: int = maxi(10, int(prod.get("last_month_sold", 16)))
	var unit_m: int = maxi(1, int(prod.get("sell_price", 0)) - (int(prod.get("cost_price", 0)) if is_agency else int(prod.get("unit_cost", 0))))
	var est_extra_profit: int = int(round(float(cur_sold) * boost * float(unit_m)))
	return {"cost": ad_c, "est_gain": est_extra_profit, "net_delta": est_extra_profit - ad_c}


static func bulk_restock_plan(state: GameState) -> Dictionary:
	var items: Array = []
	var total_cost: int = 0
	var fac_avail: int = FactorySim.available_capacity(state)
	var has_fac: bool = EstateSim.total_factory_capacity(state) > 0
	var out_rem: int = maxi(0, 120 - state.outsource_used_this_month)
	for op in state.own_products:
		if bool(op.get("obsolete", false)):
			continue
		var stock: int = int(op.get("stock", 0))
		var target_stk: int = maxi(40, int(op.get("last_month_sold", 20)) * 2)
		if stock >= target_stk:
			continue
		var is_hw: bool = String(op.get("kind", "software")) == "hardware"
		var need: int = mini(120, maxi(30, target_stk - stock))
		if is_hw:
			if has_fac:
				need = mini(need, fac_avail)
				fac_avail -= need
			else:
				need = mini(need, mini(60, out_rem))
				out_rem -= need
			if need <= 0:
				continue
		var mult_o: float = (EstateSim.hardware_cost_multiplier(state) if has_fac else 1.20) if is_hw else 1.0
		var leg_hw_disc: float = 0.0
		if is_hw:
			for m in state.staff:
				leg_hw_disc = maxf(leg_hw_disc, float(TalentSim.legend_trait_bonus(m, "hardware").get("hw_cost_discount", 0.0)))
		var uc_o: int = maxi(40, int(round(float(int(op.get("unit_cost", 120))) * mult_o * (1.0 - leg_hw_disc))))
		var c_o: int = uc_o * need
		items.append({"kind": "own", "id": int(op["id"]), "name": String(op["name"]), "qty": need, "cost": c_o, "is_hw": is_hw})
		total_cost += c_o
	for ag in state.agencies:
		if bool(ag.get("retired", false)):
			continue
		var stock_a: int = int(ag.get("stock", 0))
		var target_a: int = maxi(35, int(ag.get("last_month_sold", 16)) * 2)
		if stock_a >= target_a:
			continue
		var need_a: int = 50 if (target_a - stock_a) <= 60 else 100
		var uc_a: int = int(ag.get("cost_price", 500))
		var disc_a: float = 0.88 if need_a >= 100 else 0.94
		var c_a: int = int(round(float(uc_a * need_a) * disc_a))
		items.append({"kind": "ag", "id": int(ag["pid"]), "name": String(ag["name"]), "qty": need_a, "cost": c_a, "is_hw": false})
		total_cost += c_a
	return {"items": items, "count": items.size(), "total_cost": total_cost}


static func execute_bulk_restock(state: GameState) -> Dictionary:
	var plan: Dictionary = bulk_restock_plan(state)
	var items: Array = plan.get("items", [])
	if items.is_empty():
		return {"ok": false, "msg": "当前所有在售商品库存充足（均达到安全库存线），无需批量补货！"}
	var done_cnt: int = 0
	var spent: int = 0
	var skipped: int = 0
	for it in items:
		var res: Dictionary = {}
		if String(it["kind"]) == "own":
			res = OperationsSim.restock_own_product(state, int(it["id"]), int(it["qty"]))
		else:
			res = restock_agency(state, int(it["id"]), int(it["qty"]))
		if bool(res.get("ok", false)):
			done_cnt += 1
			spent += int(it["cost"])
		else:
			skipped += 1
	if done_cnt <= 0:
		return {"ok": false, "msg": "现金不足以执行批量补货，请先单品精选补货或回笼资金。"}
	var skip_txt: String = "（另有 %d 款因现金/产能不足跳过）" % skipped if skipped > 0 else ""
	return {"ok": true, "msg": "一键补货完成：已为 %d 款低库存商品补齐货源，合计投入 ¥%d！%s" % [done_cnt, spent, skip_txt]}


static func available_catalog(state: GameState, data: DataLoader) -> Array:
	var signed: Dictionary = {}
	for ag in state.agencies:
		signed[int(ag.get("pid", -1))] = true
	var out: Array = []
	for p in data.catalog_products:
		var rel: int = int(p.get("release_month", 0))
		var ret: int = int(p.get("retire_month", 48))
		# 严格按上市时间逐步释放，到达淘汰时间立刻下架不再显示！
		if rel <= state.turn_index and state.turn_index < ret:
			var copy: Dictionary = p.duplicate(true)
			copy["is_signed"] = signed.has(int(p.get("pid", -1)))
			copy["months_to_retire"] = ret - state.turn_index
			copy["release_year"] = 1984 + (rel / 12)
			out.append(copy)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = int(a.get("release_month", 0))
		var rb: int = int(b.get("release_month", 0))
		if ra != rb:
			return ra > rb
		return int(a.get("quality", 0)) > int(b.get("quality", 0))
	)
	return out


static func next_upcoming_product(state: GameState, data: DataLoader) -> Dictionary:
	var best: Dictionary = {}
	var best_rel: int = 999999
	for p in data.catalog_products:
		var rel: int = int(p.get("release_month", 0))
		if rel > state.turn_index and rel < best_rel:
			best_rel = rel
			best = {
				"pid": int(p.get("pid", -1)),
				"name": String(p.get("name", "")),
				"release_month": rel,
				"year": 1984 + (rel / 12),
				"month": (rel % 12) + 1,
			}
	return best


static func sign_agency(state: GameState, data: DataLoader, pid: int, initial_qty: int = 25) -> Dictionary:
	if not data.catalog_by_pid.has(pid):
		return {"ok": false, "msg": "货架中不存在该商品。"}
	var p: Dictionary = data.catalog_by_pid[pid]
	var rel: int = int(p.get("release_month", 0))
	var ret: int = int(p.get("retire_month", 48))
	if state.turn_index < rel:
		return {"ok": false, "msg": "【%s】尚未到上市年代（预计 %d年%02d月发布）。" % [String(p.get("name", "")), 1984 + (rel / 12), (rel % 12) + 1]}
	if state.turn_index >= ret:
		return {"ok": false, "msg": "【%s】已随技术换代停产淘汰下架，无法新签代理。" % String(p.get("name", ""))}
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			return {"ok": false, "msg": "您已代理该产品，可直接进货或调价。"}
	var max_ag: int = EstateSim.max_agency_slots(state)
	if state.agencies.size() >= max_ag:
		return {"ok": false, "msg": "当前卖场代理柜位已满（%d/%d），可一键升级【销售展厅设施】(+3/级，最高Lv.6共+18)、扩建【专卖卖场】(+2/级) / 【总部】(+1/级)，或先在货架清仓腾位！" % [state.agencies.size(), max_ag]}
	var raw_sign_fee: int = int(p.get("sign_fee", 5000))
	var perk: Dictionary = EstateSim.protagonist_perk_info(state.protagonist_id)
	var sign_disc: float = float(perk.get("agency_sign_disc", 0.0))
	var sign_fee: int = maxi(500, int(round(float(raw_sign_fee) * (1.0 - sign_disc))))
	var cost_price: int = int(p.get("cost_price", 600))
	var qty: int = maxi(10, initial_qty)
	var total_cost: int = sign_fee + cost_price * qty
	if state.cash < total_cost:
		return {"ok": false, "msg": "签约费 ¥%d + 首批 %d 台进货共需 ¥%d，现金不足。" % [sign_fee, qty, total_cost]}
	state.cash -= total_cost
	var ag_rec: Dictionary = {
		"pid": pid,
		"name": String(p.get("name", "代理产品")),
		"vendor": String(p.get("vendor", "")),
		"category_id": int(p.get("category_id", 0)),
		"cost_price": cost_price,
		"wholesale_price": int(p.get("wholesale_price", int(round(cost_price * 1.3)))),
		"retail_price": int(p.get("retail_price", int(round(cost_price * 1.5)))),
		"sell_price": int(p.get("retail_price", int(round(cost_price * 1.5)))),
		"max_price": int(p.get("max_price", cost_price * 2)),
		"stock": qty,
		"quality": int(p.get("quality", 25)),
		"months_left": 12,
		"total_sold": 0,
		"total_revenue": 0,
	}
	state.agencies.append(ag_rec)
	state.reputation = mini(100, state.reputation + 1)
	return {"ok": true, "msg": "签约代理【%s】并进货 %d 台（总计支出 ¥%d）。" % [String(ag_rec["name"]), qty, total_cost], "agency": ag_rec}


static func restock_agency(state: GameState, pid: int, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "进货数量必须大于 0。"}
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			if bool(ag.get("retired", false)):
				return {"ok": false, "msg": "【%s】已停产进入清仓期，厂商不再供货，请改签新一代产品。" % String(ag.get("name", ""))}
			var unit_c: int = int(ag.get("cost_price", 500))
			# 批量进货折扣（>=50台 94折，>=100台 88折）
			var disc: float = 0.88 if qty >= 100 else (0.94 if qty >= 50 else 1.0)
			var total_c: int = int(round(float(unit_c * qty) * disc))
			if state.cash < total_c:
				return {"ok": false, "msg": "进货 %d 台需 ¥%d，当前现金不足。" % [qty, total_c]}
			state.cash -= total_c
			ag["stock"] = int(ag.get("stock", 0)) + qty
			return {"ok": true, "msg": "【%s】补货 %d 台（实付 ¥%d），当前库存 %d。" % [String(ag["name"]), qty, total_c, int(ag["stock"])]}
	return {"ok": false, "msg": "尚未代理该产品。"}


static func set_agency_price(state: GameState, pid: int, new_price: int) -> Dictionary:
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			var lo: int = int(ag.get("cost_price", 500)) + 20
			var hi: int = int(ag.get("max_price", lo * 2))
			var clamped: int = clampi(new_price, lo, hi)
			ag["sell_price"] = clamped
			return {"ok": true, "msg": "【%s】零售价已调整为 ¥%d。" % [String(ag["name"]), clamped]}
	return {"ok": false, "msg": "未找到该代理产品。"}


static func catalog_trend_tag(state: GameState, data: DataLoader, p: Dictionary) -> Dictionary:
	var pid: int = int(p.get("pid", -1))
	var src: Dictionary = p
	if not p.has("release_month") and data != null and data.catalog_by_pid.has(pid):
		src = data.catalog_by_pid[pid]
	var rel: int = int(src.get("release_month", 0))
	var ret: int = int(src.get("retire_month", 9999))
	if state.turn_index >= ret or bool(p.get("retired", false)):
		return {"code": "clearance", "label": "🏷️ 清仓期", "color": "#C95246"}
	if (ret - state.turn_index) <= 6:
		return {"code": "fading", "label": "⏳ 临近退潮", "color": "#C98528"}
	var cat_info: Dictionary = category_market_info(state, data, int(src.get("category_id", 0)))
	var cat_mult: float = float(cat_info.get("mult", 1.0))
	var rel_yr: int = 1984 + (rel / 12)
	# 时代风口按年代品质基准线动态抬升（1984=30 -> 2000=68 -> 2020=88），避免 1990 后全员无条件标风口
	var era_q_bar: int = clampi(30 + int(round(float(maxi(0, rel_yr - 1984)) * 1.85)), 30, 88)
	if (state.turn_index - rel) <= 12 and (cat_mult >= 1.08 or int(src.get("quality", 0)) >= era_q_bar):
		return {"code": "hotspot", "label": "🔥 时代风口", "color": "#D94A38"}
	return {"code": "steady", "label": "稳健在售", "color": "#4C7A67"}


static func clearance_liquidate_agency(state: GameState, pid: int) -> Dictionary:
	for i in range(state.agencies.size()):
		var ag: Dictionary = state.agencies[i]
		if int(ag.get("pid", -1)) != pid:
			continue
		var nm: String = String(ag.get("name", "代理产品"))
		var stock: int = maxi(0, int(ag.get("stock", 0)))
		var unit_salvage: int = maxi(1, int(round(float(int(ag.get("cost_price", 500))) * 0.65)))
		var payout: int = stock * unit_salvage
		state.cash += payout
		state.total_revenue += payout
		state.agencies.remove_at(i)
		var pkey: String = "ag:%d" % pid
		var kept_orders: Array = []
		for od in state.pending_orders:
			if String(od.get("product_key", "")) != pkey:
				kept_orders.append(od)
		state.pending_orders = kept_orders
		var msg_clr: String = "已将已售空的【%s】下架移出货架，代理柜位已立刻腾出！" % nm if stock <= 0 else "已将【%s】剩余 %d 台库存按进价 65%% 清仓变现 ¥%d，代理柜位已立刻腾出！" % [nm, stock, payout]
		return {
			"ok": true,
			"msg": msg_clr,
			"payout": payout,
			"units": stock,
		}
	return {"ok": false, "msg": "未找到该在售代理产品。"}


static func renew_agency(state: GameState, data: DataLoader, pid: int) -> Dictionary:
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			var base_p: Dictionary = data.catalog_by_pid.get(pid, {})
			var ret: int = int(base_p.get("retire_month", 9999))
			if state.turn_index >= ret:
				return {"ok": false, "msg": "【%s】已到达技术淘汰期正式停产，无法继续续约，建议改签新一代产品！" % String(ag.get("name", ""))}
			var fee: int = int(round(float(base_p.get("sign_fee", 4000)) * 0.45))
			if state.cash < fee:
				return {"ok": false, "msg": "续约费需 ¥%d，现金不足。" % fee}
			state.cash -= fee
			ag["months_left"] = int(ag.get("months_left", 0)) + 12
			return {"ok": true, "msg": "【%s】已续约 12 个月（费用 ¥%d）。" % [String(ag["name"]), fee]}
	return {"ok": false, "msg": "未找到该代理产品。"}


static func fulfill_order(state: GameState, order_id: int) -> Dictionary:
	for i in range(state.pending_orders.size()):
		var od: Dictionary = state.pending_orders[i]
		if int(od.get("id", -1)) != order_id:
			continue
		var pkey: String = String(od.get("product_key", ""))
		var qty: int = int(od.get("qty", 0))
		var unit_price: int = int(od.get("unit_price", 0))
		var target: Dictionary = _find_product_by_key(state, pkey)
		if target.is_empty():
			state.pending_orders.remove_at(i)
			return {"ok": false, "msg": "对应产品已下架，订单已自动取消。"}
		var stock: int = int(target.get("stock", 0))
		if stock < qty:
			return {"ok": false, "msg": "库存不足（需 %d / 现存 %d），请先补货再履约！" % [qty, stock]}
		target["stock"] = stock - qty
		var rev: int = qty * unit_price
		target["total_sold"] = int(target.get("total_sold", 0)) + qty
		target["total_revenue"] = int(target.get("total_revenue", 0)) + rev
		state.cash += rev
		state.total_revenue += rev
		state.reputation = mini(100, state.reputation + (3 if String(od.get("kind", "")) == "tender" else 1))
		state.pending_orders.remove_at(i)
		return {"ok": true, "msg": "成功交付 %s【%s】×%d，立即回款 ¥%d！" % [String(od["client_name"]), String(od["product_name"]), qty, rev], "revenue": rev}
	return {"ok": false, "msg": "订单已失效。"}


static func order_fulfill_preview(state: GameState, od: Dictionary) -> Dictionary:
	var pkey: String = String(od.get("product_key", ""))
	var qty: int = int(od.get("qty", 0))
	var unit_price: int = int(od.get("unit_price", 0))
	var target: Dictionary = _find_product_by_key(state, pkey)
	var stock: int = int(target.get("stock", 0)) if not target.is_empty() else 0
	var deficit: int = maxi(0, qty - stock)
	var restock_cost: int = 0
	if deficit > 0 and not target.is_empty():
		if pkey.begins_with("ag:"):
			var uc: int = int(target.get("cost_price", 500))
			var disc: float = 0.88 if deficit >= 100 else (0.94 if deficit >= 50 else 1.0)
			restock_cost = int(round(float(uc * deficit) * disc))
		else:
			var is_hw_o: bool = String(target.get("kind", "software")) == "hardware"
			var fcap_o: int = EstateSim.total_factory_capacity(state)
			var mult_o: float = (EstateSim.hardware_cost_multiplier(state) if fcap_o > 0 else 1.20) if is_hw_o else 1.0
			var leg_hw_disc_o: float = 0.0
			if is_hw_o:
				for m_o in state.staff:
					leg_hw_disc_o = maxf(leg_hw_disc_o, float(TalentSim.legend_trait_bonus(m_o, "hardware").get("hw_cost_discount", 0.0)))
			var uc_o: int = maxi(40, int(round(float(int(target.get("unit_cost", 120))) * mult_o * (1.0 - leg_hw_disc_o))))
			restock_cost = uc_o * deficit
	var gross_rev: int = qty * unit_price
	return {
		"valid": not target.is_empty(),
		"retired_block": pkey.begins_with("ag:") and bool(target.get("retired", false)) and deficit > 0,
		"stock": stock,
		"deficit": deficit,
		"restock_cost": restock_cost,
		"gross_rev": gross_rev,
		"net_gain": gross_rev - restock_cost,
	}


static func restock_and_fulfill_order(state: GameState, order_id: int) -> Dictionary:
	for i in range(state.pending_orders.size()):
		var od: Dictionary = state.pending_orders[i]
		if int(od.get("id", -1)) != order_id:
			continue
		var pv: Dictionary = order_fulfill_preview(state, od)
		if not bool(pv["valid"]):
			state.pending_orders.remove_at(i)
			return {"ok": false, "msg": "对应产品已下架，订单已自动取消。"}
		var deficit: int = int(pv["deficit"])
		if deficit <= 0:
			return fulfill_order(state, order_id)
		if bool(pv.get("retired_block", false)):
			return {"ok": false, "msg": "该代理产品已停产无法继续补货，仅能以现有库存履约。"}
		var pkey: String = String(od.get("product_key", ""))
		var target: Dictionary = _find_product_by_key(state, pkey)
		var is_hw_r: bool = (not pkey.begins_with("ag:")) and String(target.get("kind", "software")) == "hardware"
		var fcap_r: int = EstateSim.total_factory_capacity(state)
		if is_hw_r:
			if fcap_r > 0:
				if FactorySim.available_capacity(state) < deficit:
					return {"ok": false, "msg": "本月工厂空闲产能不足以补齐 %d 台硬件缺口（剩余 %d 台）。" % [deficit, FactorySim.available_capacity(state)]}
			else:
				var out_rem: int = maxi(0, 120 - state.outsource_used_this_month)
				if deficit > 80 or deficit > out_rem:
					return {"ok": false, "msg": "无自有工厂时硬件外协单批上限 80 台、本月剩余配额 %d/120 台（本单缺口 %d 台），请先建自有工厂或分批备货！" % [out_rem, deficit]}
		var rcost: int = int(pv["restock_cost"])
		if state.cash < rcost:
			return {"ok": false, "msg": "补齐 %d 台缺口需垫付采购/生产费 ¥%d，现金不足。" % [deficit, rcost]}
		state.cash -= rcost
		if is_hw_r:
			if fcap_r > 0:
				state.factory_used_this_month += deficit
			else:
				state.outsource_used_this_month += deficit
		target["stock"] = int(target.get("stock", 0)) + deficit
		var f_res: Dictionary = fulfill_order(state, order_id)
		if bool(f_res.get("ok", false)):
			var rev: int = int(f_res.get("revenue", 0))
			f_res["msg"] = "已紧急补齐 %d 台（成本 ¥%d）并完成交付，净入账 ¥%d！" % [deficit, rcost, rev - rcost]
			f_res["net_gain"] = rev - rcost
		return f_res
	return {"ok": false, "msg": "订单已失效。"}


static func _find_product_by_key(state: GameState, pkey: String) -> Dictionary:
	if pkey.begins_with("ag:"):
		var pid: int = int(pkey.substr(3))
		for ag in state.agencies:
			if int(ag.get("pid", -1)) == pid:
				return ag
	elif pkey.begins_with("own:"):
		var oid: int = int(pkey.substr(4))
		for op in state.own_products:
			if int(op.get("id", -1)) == oid:
				return op
	return {}


static func settle_monthly_market(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> Dictionary:
	var store_cap: int = EstateSim.total_store_capacity(state)
	var sales_info: Dictionary = TalentSim.room_power(state, "sales")
	var sales_count: int = int(sales_info.get("count", 0))
	var partner_sales: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "sales")) * 0.08)

	# 门店店长与销售团队 biz_skill 正式进入带货公式 + 传奇渠道特质
	var manager_ids: Dictionary = {}
	var biz_w_sum: float = 0.0
	var biz_w_tot: float = 0.0
	for s in state.owned_sites:
		var r_s: String = String(s.get("role", ""))
		if String(s.get("mode", "")) == "land_only" or (r_s != "store" and r_s != "hq"):
			continue
		var mgr: Dictionary = EstateSim.get_site_manager(state, s)
		if not mgr.is_empty():
			var mid: int = int(mgr.get("id", -1))
			manager_ids[mid] = true
			biz_w_sum += float(int(mgr.get("biz_skill", 60))) * 2.0
			biz_w_tot += 2.0
	var leg_sales_bonus: float = 0.0
	for m in state.staff:
		if String(m.get("room", "")) == "sales":
			var mid2: int = int(m.get("id", -1))
			if not manager_ids.has(mid2):
				biz_w_sum += float(int(m.get("biz_skill", 60)))
				biz_w_tot += 1.0
			var tb_s: float = float(TalentSim.legend_trait_bonus(m, "sales").get("sales_mult_bonus", 0.0))
			if tb_s > 0.0:
				leg_sales_bonus += tb_s * (1.25 if manager_ids.has(mid2) else 1.0)
	leg_sales_bonus = minf(0.20, leg_sales_bonus)
	var eff_biz: float = (biz_w_sum / biz_w_tot) if biz_w_tot > 0.0 else 55.0
	var biz_bonus: float = clampf((eff_biz - 55.0) * 0.006, -0.06, 0.28)

	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var fac_sales_bonus: float = float(fac_b.get("sales_demand_bonus", 0.0))
	var dist_b: Dictionary = EstateSim.district_bonus_summary(state, data)
	var district_traffic_mult: float = float(dist_b.get("mall_traffic_mult", 1.0))

	# 重归一化销售乘数：人数系数收紧至 0.07/人（上限 0.30），引入 biz_skill、展厅设施、传奇渠道与商圈客流
	var headcount_bonus: float = minf(0.30, float(sales_count) * 0.07)
	var sales_mult: float = maxf(0.55, 1.0 + state.sales_bonus + state.temp_sales_boost + partner_sales + headcount_bonus + biz_bonus + leg_sales_bonus + fac_sales_bonus + (float(state.reputation) / 260.0))

	# Pass 1：去 SKU 稀释，独立计算每款在售商品的期望月需求
	var ag_plans: Array = []
	var own_plans: Array = []
	var total_raw_units: int = 0

	for ag in state.agencies:
		var base_cat_p: Dictionary = data.catalog_by_pid.get(int(ag.get("pid", -1)), {})
		var ret_m: int = int(base_cat_p.get("retire_month", 9999))
		var is_retired_era: bool = state.turn_index >= ret_m
		ag["retired"] = is_retired_era
		var stock: int = int(ag.get("stock", 0))
		var raw_u: int = 0
		var comp_ag: Dictionary = {}
		if stock > 0:
			var retail_ref: float = maxf(1.0, float(ag.get("retail_price", int(round(float(ag.get("cost_price", 500)) * 1.5)))))
			var price_ratio: float = float(ag.get("sell_price", int(retail_ref))) / retail_ref
			# 陡峭化高价区需求弹性：超公允价 >1.10 后二次衰减，消除无脑拉满 max_price 必胜定式
			var price_factor: float = clampf(1.42 - (price_ratio - 0.80) * 1.05, 0.06, 1.55)
			if price_ratio > 1.10:
				price_factor = clampf(price_factor - pow(price_ratio - 1.10, 1.45) * 1.85, 0.06, 1.10)
			# 价位销量阶梯：低单价软件走量，高单价 CPU/AI 卡高客单低台数
			var price_tier_vol: float = clampf(pow(1500.0 / maxf(400.0, retail_ref), 0.42), 0.42, 1.55)
			var ad_t: int = clampi(int(ag.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
			var ad_boost: float = float(AD_TIERS[ad_t]["boost"])
			var mkt_f: float = float(category_market_info(state, data, int(ag.get("category_id", 0)))["mult"])
			comp_ag = RivalAiSim.category_competition_info(state, int(ag.get("category_id", 0)), int(ag.get("quality", 50)) + 22, int(ag.get("sell_price", 600)))
			var comp_f: float = float(comp_ag.get("comp_factor", 1.0))
			var retire_decay: float = 0.45 if is_retired_era else 1.0
			var raw_f: float = 17.5 * price_tier_vol * sales_mult * price_factor * comp_f * mkt_f * ad_boost * district_traffic_mult * retire_decay * rng.randf_range(0.92, 1.12)
			raw_u = mini(stock, maxi(1, int(round(raw_f))))
			total_raw_units += raw_u
		ag_plans.append({"ag": ag, "is_retired": is_retired_era, "raw": raw_u, "comp": comp_ag})

	for op in state.own_products:
		var age_m: int = int(op.get("age_months", 0)) + 1
		op["age_months"] = age_m
		var extra_life: int = int(op.get("focus_extra_life", 0))
		var max_life: int = (60 if String(op.get("kind", "software")) == "hardware" else 66) + extra_life
		var is_obsolete: bool = age_m >= max_life - 12
		op["obsolete"] = is_obsolete
		var wave_m: int = int(op.get("upgrade_wave_months", 0))
		var wave_mult: float = 1.0 + (float(op.get("upgrade_wave_boost", 0.0)) if wave_m > 0 else 0.0)
		if wave_m > 0:
			op["upgrade_wave_months"] = wave_m - 1
		var hype_m: int = int(op.get("launch_hype_months", 0))
		var hype_mult: float = 1.0 + (float(op.get("launch_hype_boost", 0.0)) if hype_m > 0 else 0.0)
		if hype_m > 0:
			op["launch_hype_months"] = hype_m - 1
		var stock: int = int(op.get("stock", 0))
		var raw_u_o: int = 0
		var comp_o: Dictionary = {}
		if stock > 0:
			var score_f: float = 0.72 + float(int(op.get("weighted_score", 65))) / 80.0
			var age_decay: float = 1.05
			var decay_slow: float = clampf(1.0 - float(extra_life) * 0.025, 0.72, 1.0)
			if age_m <= 24:
				age_decay = 1.05
			elif age_m <= 48:
				age_decay = clampf(1.05 - float(age_m - 24) * 0.020 * decay_slow, 0.55, 1.05)
			else:
				age_decay = clampf(0.55 - float(age_m - 48) * 0.022 * decay_slow, 0.14, 0.55)
			var base_ref: float = maxf(1.0, float(op.get("base_price", op.get("sell_price", 1000))))
			var price_ratio: float = float(op.get("sell_price", int(base_ref))) / base_ref
			var price_factor: float = clampf(1.38 - (price_ratio - 0.85) * 0.95, 0.06, 1.55)
			if price_ratio > 1.15:
				price_factor = clampf(price_factor - pow(price_ratio - 1.15, 1.45) * 1.65, 0.06, 1.10)
			var price_tier_o: float = clampf(pow(1600.0 / maxf(450.0, base_ref), 0.35), 0.50, 1.45)
			var ad_to: int = clampi(int(op.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
			var ad_boosto: float = float(AD_TIERS[ad_to]["boost"])
			var mkt_fo: float = float(category_market_info(state, data, int(op.get("category_id", 0)))["mult"])
			comp_o = RivalAiSim.category_competition_info(state, int(op.get("category_id", 0)), int(op.get("weighted_score", 68)), int(op.get("sell_price", 1000)))
			var comp_of: float = float(comp_o.get("comp_factor", 1.0))
			var raw_fo: float = 24.0 * price_tier_o * sales_mult * score_f * age_decay * price_factor * comp_of * mkt_fo * ad_boosto * district_traffic_mult * wave_mult * hype_mult * rng.randf_range(0.94, 1.15)
			raw_u_o = mini(stock, maxi(1, int(round(raw_fo))))
			total_raw_units += raw_u_o
		own_plans.append({"op": op, "age_m": age_m, "max_life": max_life, "raw": raw_u_o, "comp": comp_o})

	# Pass 2：卖场总容量作为真实软天花板（超容按比例缩放并记录客流溢出百分比）
	var cap_scale: float = 1.0
	if total_raw_units > store_cap and total_raw_units > 0:
		cap_scale = float(store_cap) / float(total_raw_units)
		state.last_store_overflow_pct = clampi(int(round((float(total_raw_units - store_cap) / float(store_cap)) * 100.0)), 1, 999)
	else:
		state.last_store_overflow_pct = 0

	var month_rev: int = 0
	var month_units: int = 0

	# 1. 代理产品结算与清仓退场
	var kept_agencies: Array = []
	for item in ag_plans:
		var ag: Dictionary = item["ag"]
		var is_retired_era: bool = bool(item["is_retired"])
		var raw_u: int = int(item["raw"])
		var comp_ag: Dictionary = item["comp"]
		var stock: int = int(ag.get("stock", 0))
		if raw_u > 0 and stock > 0:
			var sold: int = mini(stock, maxi(1, int(floor(float(raw_u) * cap_scale)))) if cap_scale < 1.0 else mini(stock, raw_u)
			var rev: int = sold * int(ag.get("sell_price", 600))
			ag["stock"] = stock - sold
			ag["last_month_sold"] = sold
			ag["market_share_pct"] = int(comp_ag.get("share_pct", 30))
			ag["top_rival"] = String(comp_ag.get("top_rival_name", ""))
			ag["total_sold"] = int(ag.get("total_sold", 0)) + sold
			ag["total_revenue"] = int(ag.get("total_revenue", 0)) + rev
			month_rev += rev
			month_units += sold
		else:
			ag["last_month_sold"] = 0
		var left: int = int(ag.get("months_left", 12)) - 1
		if is_retired_era:
			left = mini(left, 2)
			if int(ag.get("stock", 0)) <= 0:
				left = 0
		elif state.auto_renew_agencies and left <= 1:
			var r_auto: Dictionary = renew_agency(state, data, int(ag.get("pid", -1)))
			if bool(r_auto.get("ok", false)):
				left = int(ag.get("months_left", 12))
				events.append({
					"type": "agency_renewed",
					"room": "sales",
					"title": "代理自动续约",
					"text": String(r_auto.get("msg", "")),
				})
		ag["months_left"] = left
		if left <= 0:
			var rem_stk: int = maxi(0, int(ag.get("stock", 0)))
			var salvage_cash: int = 0
			if rem_stk > 0:
				salvage_cash = rem_stk * maxi(1, int(round(float(int(ag.get("cost_price", 500))) * 0.50)))
				state.cash += salvage_cash
				state.total_revenue += salvage_cash
			var salv_note: String = "（余货 %d 台按 5 折折价回收 ¥%d）" % [rem_stk, salvage_cash] if salvage_cash > 0 else ""
			events.append({
				"type": "agency_retired" if is_retired_era else "agency_expired",
				"room": "sales",
				"title": "时代淘汰下架" if is_retired_era else "代理合同到期",
				"text": ("【%s】已随技术换代正式停产淘汰，现已从货架下架。%s" % [String(ag.get("name", "")), salv_note]) if is_retired_era else ("【%s】代理期满，已自动终止合作。%s" % [String(ag.get("name", "")), salv_note]),
			})
		else:
			if left == 2:
				events.append({
					"type": "agency_warning",
					"room": "sales",
					"title": "停产清仓预警" if is_retired_era else "代理即将到期",
					"text": "【%s】已停产淘汰，剩余 2 个月清仓（可一键 65%% 折价清仓）。" % String(ag.get("name", "")) if is_retired_era else "【%s】仅剩 2 个月代理期，请及时续约。" % String(ag.get("name", "")),
				})
			kept_agencies.append(ag)
	state.agencies = kept_agencies

	# 2. 自研产品结算与生命周期退市
	var kept_own: Array = []
	for item_o in own_plans:
		var op: Dictionary = item_o["op"]
		var age_m: int = int(item_o["age_m"])
		var max_life: int = int(item_o["max_life"])
		var raw_u_o: int = int(item_o["raw"])
		var comp_o: Dictionary = item_o["comp"]
		var stock: int = int(op.get("stock", 0))
		if raw_u_o > 0 and stock > 0:
			var sold: int = mini(stock, maxi(1, int(floor(float(raw_u_o) * cap_scale)))) if cap_scale < 1.0 else mini(stock, raw_u_o)
			var rev: int = sold * int(op.get("sell_price", 1000))
			op["stock"] = stock - sold
			op["last_month_sold"] = sold
			op["market_share_pct"] = int(comp_o.get("share_pct", 40))
			op["top_rival"] = String(comp_o.get("top_rival_name", ""))
			op["total_sold"] = int(op.get("total_sold", 0)) + sold
			op["total_revenue"] = int(op.get("total_revenue", 0)) + rev
			month_rev += rev
			month_units += sold
			var ck: String = str(int(op.get("category_id", 0)))
			if state.category_markets.has(ck):
				var crec: Dictionary = state.category_markets[ck]
				crec["prev_units"] = maxi(int(crec.get("prev_units", 0)), int(op["total_sold"]))
				crec["prev_best_q"] = maxi(int(crec.get("prev_best_q", 0)), int(op.get("weighted_score", 0)))
		else:
			op["last_month_sold"] = 0
		if (age_m >= max_life and int(op.get("stock", 0)) <= 0) or age_m >= max_life + 12:
			events.append({
				"type": "own_product_retired",
				"room": "sales",
				"title": "自研老品功成退市",
				"text": "自研产品【%s】历经 %d 个月市场洗礼已随技术换代正式停产退市，建议在研发中心推出迭代新品！" % [String(op.get("name", "")), age_m],
			})
		else:
			kept_own.append(op)
	state.own_products = kept_own

	if month_rev > 0:
		state.cash += month_rev
		state.total_revenue += month_rev
		var ov_tip: String = "（客流溢出 %d%%，扩建卖场或升级展厅可释放全部销量！）" % state.last_store_overflow_pct if state.last_store_overflow_pct > 0 else ""
		events.append({
			"type": "store_sales",
			"room": "sales",
			"title": "门店月度回款",
			"amount": month_rev,
			"units": month_units,
			"overflow_pct": state.last_store_overflow_pct,
			"text": "本月门店共售出 %d 台/套，入账 ¥%d！%s" % [month_units, month_rev, ov_tip],
		})

	# 3. 清理过期及关联产品已下架的僵尸订单，并生成新的普单 / 大客户招标单
	var active_orders: Array = []
	for od in state.pending_orders:
		var exp_in: int = int(od.get("expires_in", 1)) - 1
		if exp_in > 0 and not _find_product_by_key(state, String(od.get("product_key", ""))).is_empty():
			od["expires_in"] = exp_in
			active_orders.append(od)
	state.pending_orders = active_orders

	_spawn_monthly_orders(state, rng, events, data)
	return {
		"revenue": month_rev,
		"units": month_units,
		"overflow_pct": state.last_store_overflow_pct,
		"sales_mult": snappedf(sales_mult, 0.01),
		"district_mult": snappedf(district_traffic_mult, 0.01),
		"biz_bonus": snappedf(biz_bonus, 0.02),
		"fac_sales_bonus": snappedf(fac_sales_bonus, 0.02),
	}


static func _spawn_monthly_orders(state: GameState, rng: RandomNumberGenerator, events: Array, data: DataLoader = null) -> void:
	var pool: Array = []
	for ag in state.agencies:
		if bool(ag.get("retired", false)):
			continue
		var fair_ag: int = mini(int(ag["sell_price"]), int(round(float(int(ag.get("retail_price", ag["sell_price"]))) * 1.25)))
		pool.append({"key": "ag:%d" % int(ag["pid"]), "name": String(ag["name"]), "price": fair_ag})
	for op in state.own_products:
		if bool(op.get("obsolete", false)):
			continue
		var base_op: int = int(op.get("base_price", op["sell_price"]))
		# 机构招标单价受市场公允价上限约束（最高 1.35× base_price），杜绝临时拉满 2.5× 抬价套利
		var fair_op: int = mini(int(op["sell_price"]), int(round(float(base_op) * 1.35)))
		pool.append({"key": "own:%d" % int(op["id"]), "name": String(op["name"]), "price": fair_op})
	if pool.is_empty():
		return

	var clients: Array = ["海淀高校采购办", "中关村企服中心", "京西机电研究所", "华北金融信息部", "北京设计院", "燕山石化信息处"]
	# 普通大宗单（最多保持 4 单）
	if state.pending_orders.size() < 4:
		var item: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
		var qty: int = 12 + (state.turn_index % 3) * 10
		var price: int = int(round(float(item["price"]) * rng.randf_range(0.96, 1.05)))
		var od: Dictionary = {
			"id": state.next_order_id,
			"kind": "order",
			"client_name": String(clients[rng.randi_range(0, clients.size() - 1)]),
			"product_key": String(item["key"]),
			"product_name": String(item["name"]),
			"qty": qty,
			"unit_price": price,
			"expires_in": 2,
		}
		state.next_order_id += 1
		state.pending_orders.append(od)

	# 大客户招标单（基础每隔 2 月必刷 + 中央商办大道 & 战略管理部提升额外刷新率，总部三阶与商办红利期提升大单成交价）
	var dist_o: Dictionary = EstateSim.district_bonus_summary(state, data)
	var mgmt_o: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var tier_o: Dictionary = EstateSim.office_tier_bonuses(state)
	var extra_tender_prob: float = clampf(float(dist_o.get("office_tender_bonus", 0.0)) + float(mgmt_o.get("tender_bonus", 0.0)), 0.0, 0.45)
	var spawn_tender: bool = (state.turn_index % 2 == 1) or (rng.randf() < extra_tender_prob)
	if spawn_tender and state.pending_orders.size() < 4:
		var item2: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
		var qty2: int = 50 + (state.turn_index % 4) * 25
		var tender_price_mult: float = 1.0 + float(dist_o.get("office_tender_price_bonus", 0.0)) + float(tier_o.get("tender_price_bonus", 0.0)) + float(EstateSim.protagonist_perk_info(state.protagonist_id).get("tender_price_bonus", 0.0))
		var price2: int = int(round(float(item2["price"]) * rng.randf_range(1.04, 1.12) * tender_price_mult))
		var tender: Dictionary = {
			"id": state.next_order_id,
			"kind": "tender",
			"client_name": "重点部委集中招标",
			"product_key": String(item2["key"]),
			"product_name": String(item2["name"]),
			"qty": qty2,
			"unit_price": price2,
			"expires_in": 2,
		}
		state.next_order_id += 1
		state.pending_orders.append(tender)
		events.append({
			"type": "tender_arrived",
			"room": "mgmt",
			"title": "大客户招标邀请",
			"text": "收到【%s】×%d 台重点招标（单价 ¥%d）！" % [String(tender["product_name"]), qty2, price2],
		})
