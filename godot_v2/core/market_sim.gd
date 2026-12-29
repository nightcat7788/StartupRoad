class_name MarketSim
extends RefCounted


# 单品广宣档位。当前定价与销量公式下，全档边际为正且高档不劣化：
# ad0→ad1 与 ad1→ad2 均有真实增量收益，高投放不再成为纯亏损按钮；
# 后期仍需结合产品毛利、渠道和库存判断，而非无脑拉满。
const AD_TIERS: Array = [
	{"name": "自然口碑", "cost": 0, "boost": 1.00},
	{"name": "报刊广宣", "cost": 4000, "boost": 1.18},
	{"name": "大牌电视推广", "cost": 10000, "boost": 1.40},
]

# 公司级全城品牌广告（直接在中关村 3D 地图上投放，作为独立品牌乘区提升全线零售与总代提货量、知名度及企业声望）
const COMPANY_AD_TIERS: Array = [
	{"tier": 0, "name": "未投放", "short": "未投放", "cost": 0, "sales_bonus": 0.00, "rep_gain": 0, "rep_every": 1, "rep_cap": 0, "aw_gain": 0.0, "spots": "未占用地图品牌广告位"},
	{"tier": 1, "name": "运河街景灯箱", "short": "街景灯箱", "cost": 12000, "sales_bonus": 0.10, "rep_gain": 1, "rep_every": 2, "rep_cap": 89, "aw_gain": 3.0, "spots": "总部/卖场楼顶灯箱 + 运河 2 组街景灯箱"},
	{"tier": 2, "name": "电子城巨幕冠名", "short": "巨幕冠名", "cost": 28000, "sales_bonus": 0.20, "rep_gain": 1, "rep_every": 1, "rep_cap": 92, "aw_gain": 5.5, "spots": "硅街电子城巨幕 + 跨河金拱 + 4 组灯箱"},
	{"tier": 3, "name": "全城飞艇霸屏", "short": "飞艇霸屏", "cost": 55000, "sales_bonus": 0.32, "rep_gain": 2, "rep_every": 1, "rep_cap": 95, "aw_gain": 8.5, "spots": "电子城巨幕 + 跨河金拱 + 鎏金广告飞艇巡航"},
]

# 零售铺货和下游提货分开报价。总部自营保留门店毛利，跨区分销需自担更多仓配。
const SALES_CHANNELS: Array = [
	{"idx": 0, "name": "总部直销", "fee_rate": 0.00, "vol_mult": 1.00, "store_load_ratio": 1.00, "desc": "门店零抽成，占用全部门店吞吐。管理部每人增加 2% 需求，最多 6%，跨区分销另计仓配"},
	{"idx": 1, "name": "中关村联销", "fee_rate": 0.08, "vol_mult": 1.24, "store_load_ratio": 0.65, "desc": "分销让利 8% · 销量 +24% · 35% 销量走外部摊位不挤占自有门店"},
	{"idx": 2, "name": "全国总代分销", "fee_rate": 0.15, "vol_mult": 1.48, "store_load_ratio": 0.45, "desc": "渠道让利 15% · 销量 +48% · 55% 外部消化大幅缓解溢出 · 热度衰减减半"},
]

# 下游自研分销代理商返利政策（全局作用于已签约下游代理商的拿货折扣、提货量与签约门槛）
const DISTRIBUTOR_POLICIES: Array = [
	{"idx": 0, "name": "标准返点 10%", "rebate": 0.10, "vol_mult": 1.00, "req_mod": 0, "desc": "渠道让利 10% · 提货量标准 1.00× · 兼顾毛利与动销"},
	{"idx": 1, "name": "重赏冲量 16%", "rebate": 0.16, "vol_mult": 1.28, "req_mod": -6, "desc": "渠道让利 16% · 提货量 +28% · 签约竞争力门槛降低 6 分"},
	{"idx": 2, "name": "严格控价 6%", "rebate": 0.06, "vol_mult": 0.80, "req_mod": 6, "desc": "渠道让利 6% · 提货量 -20% · 高毛利严控价盘（适合品类领跑旗舰）"},
]

# 8 家按年代逐步开放的下游自研分销代理商（无真实商标，覆盖从白颐路柜台到全国信创政企渠道）
const DISTRIBUTOR_CATALOG: Array = [
	{"id": "haidian_stall", "name": "海淀电子城联销行", "region": "华北中关村", "open_year": 1984, "req_rep": 10, "req_comp": 0, "base_units": 26, "sign_fee": 12000, "kind_pref": "any", "desc": "扎根白颐路柜台集群，有任意自研现货即可铺货走量"},
	{"id": "jjj_edu", "name": "京津冀政教集采商", "region": "京津冀政教", "open_year": 1986, "req_rep": 18, "req_comp": 58, "base_units": 40, "sign_fee": 24000, "kind_pref": "software", "desc": "主攻高校院所与机关采购，自研软件优先拿货且回款稳健"},
	{"id": "huadong_sh", "name": "华东申城科技总代", "region": "华东长三角", "open_year": 1989, "req_rep": 28, "req_comp": 65, "base_units": 62, "sign_fee": 42000, "kind_pref": "any", "desc": "覆盖沪宁杭数码商圈，对产品竞争力与口碑有一定要求"},
	{"id": "huanan_prd", "name": "华南珠三角外贸行", "region": "华南珠三角", "open_year": 1992, "req_rep": 36, "req_comp": 68, "base_units": 82, "sign_fee": 60000, "kind_pref": "hardware", "desc": "擅长板卡/整机外贸与装机渠道，自研硬件提货量额外 +20%"},
	{"id": "xinan_chain", "name": "西南华中电脑城联盟", "region": "西南/华中", "open_year": 1996, "req_rep": 44, "req_comp": 72, "base_units": 104, "sign_fee": 85000, "kind_pref": "any", "desc": "辐射蓉渝汉大型电脑城，下沉市场消化现货能力极强"},
	{"id": "national_mega", "name": "全国连锁数码大卖场", "region": "全国一二线", "open_year": 2001, "req_rep": 54, "req_comp": 75, "base_units": 138, "sign_fee": 130000, "kind_pref": "any", "desc": "全国重点城市连锁展柜，大幅分流爆款单品不挤占自有门店"},
	{"id": "xunda_ecom", "name": "迅达全网电商自营", "region": "全网线上", "open_year": 2010, "req_rep": 62, "req_comp": 78, "base_units": 185, "sign_fee": 210000, "kind_pref": "any", "desc": "仓配一体线上自营通道，爆款自研产品放量效率翻倍"},
	{"id": "yuntu_gov", "name": "云途政企信创生态伙伴", "region": "全国信创政企", "open_year": 2018, "req_rep": 70, "req_comp": 82, "base_units": 235, "sign_fee": 320000, "kind_pref": "any", "desc": "面向全国智算与政企集采生态，专收高竞争力旗舰产品"},
]


# 直销团队统一派单和仓配，手动与托管都受益。
static func _dispatch_team(state: GameState) -> int:
	var count := 0
	for member in state.staff:
		if member.get("room", "") == "mgmt":
			count += 1
			if count == 3:
				break
	return count


static func sales_channel_info(state: GameState, channel_idx: int) -> Dictionary:
	var ci: int = clampi(channel_idx, 0, SALES_CHANNELS.size() - 1)
	var base: Dictionary = (SALES_CHANNELS[ci] as Dictionary).duplicate()
	if ci == 0 and state != null:
		base["vol_mult"] = 1.0 + 0.02 * _dispatch_team(state)
	if ci == 2 and state != null and state.year >= 2010:
		base["name"] = "全网+全国分销"
	return base


# 纯读推演：若把全部自研产品切到 target_channel，门店溢出将变为多少。
# 门店负载 = Σ(raw 销量 × store_load_ratio)，而切换渠道同时改变两者：
#   ① store_load_ratio 下降（外部摊位分担）→ 负载降
#   ② vol_mult 上升（渠道带来客流）→ raw 销量升，抵消一部分降幅
# 故 new_load_i = raw_i × (vol_t/vol_c) × (ratio_t/ratio_c)。不改状态，供 UI 提示用。
# 实测校验：ch0→ch1 预测 190% / 实际 192%；ch0→ch2 预测 140% / 实际 142%。
static func preview_overflow_after_channel(state: GameState, target_channel: int) -> int:
	if state == null or state.last_store_load <= 0 or state.last_store_cap <= 0:
		return 0
	var ti: int = clampi(target_channel, 0, SALES_CHANNELS.size() - 1)
	var t_ratio: float = float((SALES_CHANNELS[ti] as Dictionary)["store_load_ratio"])
	var direct_vol := float(sales_channel_info(state, 0).vol_mult)
	var t_vol := direct_vol if ti == 0 else float(SALES_CHANNELS[ti].vol_mult)
	# 按各产品库存加权求当前平均「负载因子」load = raw × vol × ratio 中的 (vol×ratio) 贡献。
	# 库存近似销量权重；无库存产品权重为 1。
	var w_sum: float = 0.0
	var f_sum: float = 0.0
	for op in state.own_products:
		var w: float = maxf(1.0, float(op.get("stock", 0)))
		var ci: int = clampi(int(op.get("sales_channel", 0)), 0, SALES_CHANNELS.size() - 1)
		var c_ratio: float = float((SALES_CHANNELS[ci] as Dictionary)["store_load_ratio"])
		var c_vol := direct_vol if ci == 0 else float(SALES_CHANNELS[ci].vol_mult)
		w_sum += w
		f_sum += w * (c_vol * c_ratio)
	if w_sum <= 0.0 or f_sum <= 0.0:
		return 0
	var avg_f: float = f_sum / w_sum
	var new_load: float = float(state.last_store_load) * (t_vol * t_ratio) / avg_f
	if new_load <= float(state.last_store_cap):
		return 0
	return clampi(int(round((new_load - float(state.last_store_cap)) / float(state.last_store_cap) * 100.0)), 1, 999)


static func set_own_product_channel(state: GameState, prod_id: int, channel_idx: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) == prod_id:
			var ci: int = clampi(channel_idx, 0, SALES_CHANNELS.size() - 1)
			# 首次改渠道时锁定在途订单的原报价渠道。旧档、发布会与引荐订单同样适用。
			var previous := int(p.get("sales_channel", 0))
			if ci != previous:
				var key := "own:%d" % prod_id
				for order in state.pending_orders:
					if order.get("product_key", "") == key and not order.has("quoted_channel"):
						order["quoted_channel"] = previous
			p["sales_channel"] = ci
			var info: Dictionary = sales_channel_info(state, ci)
			return {
				"ok": true,
				"msg": "【%s】销售渠道已切换为「%s」（让利 %d%% · 需求 +%d%%）。" % [
					String(p.get("name", "")),
					String(info["name"]),
					int(round(float(info["fee_rate"]) * 100.0)),
					int(round((float(info["vol_mult"]) - 1.0) * 100.0)),
				],
				"channel": ci,
			}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func awareness_multiplier(awareness: float) -> float:
	# 知名度 45 为精确中性基准 1.00x；低知名 18 -> 0.935x，高知名 100 -> 1.132x（鼓励 DOS 经典“前期打广告蓄热度 -> 高热度转自然口碑收割”）
	return clampf(1.0 + (clampf(awareness, 0.0, 100.0) - 45.0) * 0.0024, 0.90, 1.14)


static func _step_product_awareness(prod: Dictionary, ad_tier: int, slow_decay: bool) -> float:
	var aw: float = float(prod.get("awareness", 45.0))
	if ad_tier >= 2:
		aw = minf(100.0, aw + 14.0)
	elif ad_tier == 1:
		aw = minf(82.0, aw + 7.0)
	else:
		var dec: float = 2.0 if slow_decay else 4.0
		aw = maxf(18.0, aw - dec)
	prod["awareness"] = snappedf(aw, 0.5)
	return aw


static func price_demand_factor(price_ratio: float, p_tol: float) -> float:
	# 自研产品定价→需求系数。p_tol 由竞争力档位决定（1.15 + price_tol_bonus）。
	# 竞争力 k = (p_tol - 1.15) / 0.09 ∈ [-0.22, +1.0]：同时调制线性段斜率与基准需求，
	# 让「品类领跑」真正拥有定价权（最优 ratio 1.15→1.23，毛利 +42%）。
	# k=0（旗鼓相当）时逐位等于旧曲线：slope=0.95、base=1.38，非领跑产品平衡不变。
	# k<0（承压）仅由基准需求下调体现，斜率保持 0.95——否则斜率变陡反而抬高最优价。
	var k: float = clampf((p_tol - 1.15) / 0.09, -1.0, 1.0)
	var slope: float = 0.95 * (1.0 - 0.45 * maxf(0.0, k))
	var base_demand: float = 1.38 + 0.10 * k
	var f: float = clampf(base_demand - (price_ratio - 0.85) * slope, 0.06, 1.55)
	if price_ratio > p_tol:
		f = clampf(f - pow(price_ratio - p_tol, 1.45) * 1.65, 0.06, 1.10)
	return f


# 给定竞争力档位，求该档位下毛利最高的定价倍率（供 UI 建议价与 tooltip 使用，
# 与结算共用 price_demand_factor，避免「文案说的」与「数值算的」再次脱节）。
static func best_price_ratio(p_tol: float, cost_ratio: float = 0.5, fee_rate: float = 0.0) -> float:
	var best_r: float = 1.00
	var best_g: float = -1e9
	var r: float = 0.70
	while r <= 1.90:
		var g: float = (r * (1.0 - fee_rate) - cost_ratio) * price_demand_factor(r, p_tol)
		if g > best_g:
			best_g = g
			best_r = r
		r += 0.01
	return snappedf(best_r, 0.01)


# 上市满一年后，旧款的市场参考价逐月回落。保留首发基价，不在月结时复利扣减。
static func market_reference_price(op: Dictionary) -> int:
	var base := maxi(1, int(op.get("base_price", op.get("sell_price", 800))))
	var maturity := clampf((float(op.get("age_months", 0)) - 12.0) / 36.0, 0.0, 1.0)
	return maxi(1, roundi(base * (1.0 - maturity * 0.28)))


# 同类自研品共享终端客户。按有货的实际需求分配，超过常规客群后拓客的边际收益递减；
# 扩建连锁卖场、扩编销售团队与投放广告会显著拓宽单品类触达客群基数 reach_mult。
static func category_reach_ratio(units: int, market_scale: float, months: int, reach_mult: float = 1.0) -> float:
	var normal := maxf(120.0, 215.0 * market_scale) * maxf(1.0, reach_mult)
	if units <= normal or months <= 18:
		return 1.0
	var excess := units - normal
	var demand := normal + excess / (1.0 + excess / normal)
	return lerpf(1.0, demand / units, clampf((months - 18.0) / 24.0, 0.0, 1.0))


static func pricing_advice(prod: Dictionary, is_agency: bool, p_tol: float = 1.15) -> Dictionary:
	var sell_p: int = int(prod.get("sell_price", 800))
	var cost_p: int = maxi(1, int(prod.get("cost_price", 500)) if is_agency else int(prod.get("unit_cost", 200)))
	var ref_p: int = maxi(1, int(prod.get("retail_price", int(round(float(cost_p) * 1.5)))) if is_agency else market_reference_price(prod))
	var ratio: float = float(sell_p) / float(ref_p)
	var fee_r: float = 0.0 if is_agency else float((SALES_CHANNELS[clampi(int(prod.get("sales_channel", 0)), 0, SALES_CHANNELS.size() - 1)] as Dictionary)["fee_rate"])
	var net_sell: float = float(sell_p) * (1.0 - fee_r)
	var margin_pct: int = int(round(((net_sell - float(cost_p)) / maxf(1.0, net_sell)) * 100.0))
	var lo_bound: int = (cost_p + 20) if is_agency else (cost_p + 40)
	var hi_bound: int = int(prod.get("max_price", lo_bound * 2)) if is_agency else maxi(lo_bound + 200, int(round(float(ref_p) * 2.5)))
	var p_low: int = clampi(int(round(float(ref_p) * 0.86 / 10.0)) * 10, lo_bound, hi_bound)
	var p_fair: int = clampi(int(round(float(ref_p) / 10.0)) * 10, lo_bound, hi_bound)
	var p_high: int = clampi(int(round(float(ref_p) * 1.14 / 10.0)) * 10, lo_bound, hi_bound)
	# 标签不再按固定 ratio 阈值硬编码，改为按「该档位下真实毛利」判定：
	# 旧实现把 0.86 标成「薄利抢市」，但低价只换到量、换不到利润（毛利最低），方向误导。
	var cost_ratio: float = float(cost_p) / float(maxi(1, ref_p))
	var best_r: float = best_price_ratio(p_tol, cost_ratio, fee_r) if not is_agency else 1.14
	var tag: String = "稳健均衡"
	var code: String = "fair"
	if not is_agency:
		if ratio < 0.90:
			tag = "走量清仓"
			code = "low"
		elif ratio > best_r + 0.10:
			tag = "溢价滞销预警"
			code = "high"
		elif ratio > best_r + 0.03:
			tag = "偏高溢价"
			code = "mid_high"
		elif ratio >= best_r - 0.03:
			tag = "高毛利推荐"
			code = "best"
		else:
			tag = "稳健均衡"
			code = "fair"
	else:
		# 代理品无 comp_eval（无竞争力档位），沿用固定阈值口径
		if ratio < 0.90:
			tag = "薄利抢市"
			code = "low"
		elif ratio > 1.16:
			tag = "溢价滞销预警"
			code = "high"
		elif ratio > 1.07:
			tag = "轻度溢价"
			code = "mid_high"
	return {
		"ratio": snappedf(ratio, 0.01),
		"margin_pct": margin_pct,
		"tag": tag,
		"code": code,
		"low_price": p_low,
		"fair_price": p_fair,
		"high_price": p_high,
		"ref_price": ref_p,
		"best_ratio": best_r,
		"best_price": clampi(int(round(float(ref_p) * best_r / 10.0)) * 10, lo_bound, hi_bound),
	}


static func _clean_batch_qty(raw: float, min_q: int = 10) -> int:
	if raw >= 1000.0:
		return maxi(min_q, int(round(raw / 100.0)) * 100)
	if raw >= 200.0:
		return maxi(min_q, int(round(raw / 50.0)) * 50)
	if raw >= 50.0:
		return maxi(min_q, int(round(raw / 10.0)) * 10)
	return maxi(min_q, int(round(raw / 5.0)) * 5)


static func vendor_loyalty_info(state: GameState, vendor: String) -> Dictionary:
	var vn: String = vendor.strip_edges()
	if vn.is_empty() or state == null:
		return {"tier": 0, "sold": 0, "sign_disc": 0.0, "label": ""}
	var hist_sold: int = int(state.vendor_sales_history.get(vn, 0))
	var live_sold: int = 0
	for ag in state.agencies:
		if String(ag.get("vendor", "")).strip_edges() == vn:
			live_sold += int(ag.get("total_sold", 0))
	var total_v: int = maxi(hist_sold, live_sold)
	if total_v >= 300:
		return {"tier": 2, "sold": total_v, "sign_disc": 0.20, "label": "战略厂商伙伴 -20%签约费"}
	if total_v >= 100:
		return {"tier": 1, "sold": total_v, "sign_disc": 0.10, "label": "老牌合作厂商 -10%签约费"}
	return {"tier": 0, "sold": total_v, "sign_disc": 0.0, "label": ""}


static func _record_vendor_sales(state: GameState, ag: Dictionary, sold: int) -> void:
	if state == null or sold <= 0:
		return
	var vn: String = String(ag.get("vendor", "")).strip_edges()
	if vn.is_empty():
		return
	state.vendor_sales_history[vn] = int(state.vendor_sales_history.get(vn, 0)) + sold


static func effective_sign_fee(state: GameState, p: Dictionary) -> int:
	var raw_sf: int = int(p.get("sign_fee", 5000))
	var yr: int = state.year if state != null else 1984
	var mo: int = state.month if state != null else 6
	var rel_yr: int = 1984 + int(int(p.get("release_month", 0)) / 12)
	var era_m: float = pow(maxf(1.0, EstateSim.era_ops_mult(yr) / maxf(1.0, EstateSim.era_ops_mult(rel_yr))), 0.65)
	var cyc_sign_m: float = float(EstateSim.macro_cycle_info(yr, mo).get("sign_mult", 1.0))
	var perk: Dictionary = state.founder_talent() if state != null else {}
	var sign_disc: float = float(perk.get("agency_sign_disc", 0.0))
	var v_disc: float = float(vendor_loyalty_info(state, String(p.get("vendor", ""))).get("sign_disc", 0.0)) if state != null else 0.0
	var raw_v: float = float(raw_sf) * era_m * cyc_sign_m * (1.0 - sign_disc) * (1.0 - v_disc)
	var step: float = 5000.0 if raw_v >= 100000.0 else (1000.0 if raw_v >= 20000.0 else 500.0)
	var fee := maxi(500, int(round(raw_v / step)) * int(step))
	return roundi(fee * 0.9) if state != null and TradeContracts.partner(state) == "supplier" else fee


static func agency_exclusive_cost(state: GameState, ag: Dictionary) -> int:
	var ref_sf: int = maxi(4000, int(ag.get("sign_fee", 5000)))
	var cyc_m: float = float(EstateSim.macro_cycle_info(state.year, state.month).get("sign_mult", 1.0)) if state != null else 1.0
	var raw: float = float(ref_sf) * 0.80 * cyc_m
	var step: float = 5000.0 if raw >= 100000.0 else 1000.0
	return roundi(maxi(6000, int(round(raw / step)) * int(step)) * (1.0 - AgencyCareer.tier(state) * 0.10))


static func upgrade_agency_exclusive(state: GameState, pid: int) -> Dictionary:
	for ag in state.agencies:
		if int(ag.get("pid", -1)) != pid:
			continue
		if bool(ag.get("retired", false)):
			return {"ok": false, "msg": "【%s】已进入停产清仓期，无法签订区域独家协议。" % String(ag.get("name", ""))}
		if bool(ag.get("exclusive", false)):
			return {"ok": false, "msg": "【%s】已拥有区域独家总代权。" % String(ag.get("name", ""))}
		var t_inf: Dictionary = agency_tier_info(ag)
		if int(t_inf.get("tier", 1)) < 2:
			return {"ok": false, "msg": "需先累计出货达 120 台晋升「核心代理」，方可申请【%s】区域独家权。" % String(ag.get("name", ""))}
		var cost: int = agency_exclusive_cost(state, ag)
		if state.cash < cost:
			return {"ok": false, "msg": "签订区域独家总代权需保证金 ¥%d，当前现金不足。" % cost}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		ag["exclusive"] = true
		state.add_reputation(1)
		return {
			"ok": true,
			"msg": "拿下【%s】区域独家总代权（押金 ¥%d）：进货返点再减 -5%%、销量 +16%%、免疫友商低价压制、大单派发翻倍！" % [String(ag.get("name", "")), cost],
			"cost": cost,
		}
	return {"ok": false, "msg": "未找到该代理产品。"}


static func start_agency_flash_sale(state: GameState, pid: int) -> Dictionary:
	for ag in state.agencies:
		if int(ag.get("pid", -1)) != pid:
			continue
		if int(ag.get("flash_sale_months", 0)) > 0:
			return {"ok": false, "msg": "【%s】正在开展限时冲量促销（剩 %d 月）。" % [String(ag.get("name", "")), int(ag.get("flash_sale_months", 0))]}
		if int(ag.get("stock", 0)) < 15:
			return {"ok": false, "msg": "【%s】现货不足 15 台，无需开启限时促销。" % String(ag.get("name", ""))}
		var cost_p: int = int(ag.get("cost_price", 500))
		var old_p: int = int(ag.get("sell_price", cost_p + 100))
		var promo_p: int = maxi(cost_p + 20, int(round(float(old_p) * 0.78 / 10.0)) * 10)
		ag["sell_price"] = promo_p
		ag["flash_sale_months"] = 2
		ag["pre_flash_price"] = old_p
		ag["flash_promo_price"] = promo_p
		ag["awareness"] = snappedf(minf(100.0, float(ag.get("awareness", 45.0)) + 5.0), 0.5)
		return {
			"ok": true,
			"msg": "【%s】开启 2 个月限时促销：售价 ¥%d → ¥%d，去化提速 +45%%，热度 +5！" % [String(ag["name"]), old_p, promo_p],
			"promo_price": promo_p,
		}
	return {"ok": false, "msg": "未找到该代理产品。"}


static func distributor_policy_info(policy_idx: int) -> Dictionary:
	var pi: int = clampi(policy_idx, 0, DISTRIBUTOR_POLICIES.size() - 1)
	return (DISTRIBUTOR_POLICIES[pi] as Dictionary).duplicate()


static func set_distributor_policy(state: GameState, policy_idx: int) -> Dictionary:
	var pi: int = clampi(policy_idx, 0, DISTRIBUTOR_POLICIES.size() - 1)
	state.distributor_policy = pi
	var info: Dictionary = distributor_policy_info(pi)
	return {
		"ok": true,
		"msg": "全网下游代理商返利政策已调整为「%s」（%s）。" % [String(info["name"]), String(info["desc"])],
		"policy": pi,
	}


static func distributor_tier_info(dist: Dictionary) -> Dictionary:
	var sold: int = int(dist.get("total_sold", 0))
	if sold >= 700:
		return {"tier": 3, "label": "战略总代", "vol_bonus": 0.30, "next_units": 0, "sold": sold}
	if sold >= 240:
		return {"tier": 2, "label": "核心伙伴", "vol_bonus": 0.15, "next_units": 700, "sold": sold}
	return {"tier": 1, "label": "签约代理", "vol_bonus": 0.0, "next_units": 240, "sold": sold}


static func distributor_sign_cost(state: GameState, def: Dictionary) -> int:
	var raw_fee: int = int(def.get("sign_fee", 15000))
	var era_m: float = maxf(1.0, EstateSim.era_ops_mult(state.year) * 0.55) if state != null else 1.0
	var cyc_m: float = float(EstateSim.macro_cycle_info(state.year, state.month).get("sign_mult", 1.0)) if state != null else 1.0
	var raw_v: float = float(raw_fee) * era_m * cyc_m
	var step: float = 10000.0 if raw_v >= 100000.0 else 1000.0
	return maxi(5000, int(round(raw_v / step)) * int(step))


static func available_distributors(state: GameState, data: DataLoader) -> Array:
	var signed_map: Dictionary = {}
	for d_s in state.distributors:
		signed_map[String(d_s.get("id", ""))] = d_s
	var pol: Dictionary = distributor_policy_info(state.distributor_policy)
	var req_mod: int = int(pol.get("req_mod", 0))
	# 缺货产品仍计入签约资格。月提货预估沿用真实选品、渠道报价和返利政策。
	var offers := distributor_offers(state, data, true)
	var best_comp := 0
	for offer in offers:
		best_comp = maxi(best_comp, int(offer.ci.index))
	var bid_first := bool(state.channel_race.get("bid_first", false))
	var volume := float(pol.vol_mult) * RivalAiSim.channel_volume_factor(state) * float(ProgressionSim.era_and_strategy_bonuses(state).get("sales_vol_mult", 1.0))
	var mkt_scale: float = EstateSim.era_market_scale(state.year)
	var out: Array = []
	for raw_d in DISTRIBUTOR_CATALOG:
		var def: Dictionary = (raw_d as Dictionary).duplicate()
		var did: String = String(def["id"])
		var open_yr: int = int(def["open_year"])
		if state.year < open_yr:
			continue
		var eff_req_comp: int = maxi(0, int(def["req_comp"]) + req_mod) if int(def["req_comp"]) > 0 else 0
		var req_rep: int = int(def["req_rep"])
		var lock_reason: String = ""
		if offers.is_empty():
			lock_reason = "需先推出至少 1 款在售自研产品"
		elif state.reputation < req_rep:
			lock_reason = "需企业声望 ≥ %d（当前 %d）" % [req_rep, state.reputation]
		elif eff_req_comp > 0 and best_comp < eff_req_comp:
			lock_reason = "需主力自研竞争力 ≥ %d（当前 %d，切「重赏冲量」可降门槛）" % [eff_req_comp, best_comp]
		var rec: Dictionary = signed_map.get(did, {})
		var is_signed: bool = not rec.is_empty()
		var tier_m: float = 1.0 + float(distributor_tier_info(rec).get("vol_bonus", 0.0)) if is_signed else 1.0
		var chosen := _select_distributor_offer(offers, String(def.kind_pref), bid_first)
		var est_u := 0 if chosen.is_empty() else maxi(1, roundi(_distributor_pull(def, chosen) * mkt_scale * volume * tier_m))
		def["signed"] = is_signed
		def["record"] = rec
		def["sign_cost"] = distributor_sign_cost(state, def)
		def["eff_req_comp"] = eff_req_comp
		def["best_comp"] = best_comp
		def["can_recruit"] = (not is_signed) and lock_reason.is_empty()
		def["lock_reason"] = lock_reason
		def["est_monthly_units"] = est_u
		out.append(def)
	return out


static func recruit_distributor(state: GameState, data: DataLoader, dist_id: String) -> Dictionary:
	for d_old in state.distributors:
		if String(d_old.get("id", "")) == dist_id:
			return {"ok": false, "msg": "已与该下游分销代理商签约合作。"}
	var avail: Array = available_distributors(state, data)
	for item in avail:
		if String(item.get("id", "")) != dist_id:
			continue
		if not bool(item.get("can_recruit", false)):
			return {"ok": false, "msg": "暂未满足签约条件：%s。" % String(item.get("lock_reason", "条件不足"))}
		var cost: int = int(item.get("sign_cost", 12000))
		if state.cash < cost:
			return {"ok": false, "msg": "渠道建网与展陈签约费需 ¥%d，现金不足。" % cost}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		var rec: Dictionary = {
			"id": dist_id,
			"name": String(item["name"]),
			"region": String(item["region"]),
			"base_units": int(item["base_units"]),
			"kind_pref": String(item.get("kind_pref", "any")),
			"total_sold": 0,
			"total_revenue": 0,
			"last_month_sold": 0,
			"last_month_rev": 0,
			"last_product": "",
			"starve_months": 0,
			"joined_turn": state.turn_index,
		}
		state.distributors.append(rec)
		state.add_reputation(1)
		if state.distributors.size() == 1:
			state.add_chronicle("自研建渠", "签约首家下游代理商【%s】，正式开启全国分销网络！" % String(rec["name"]))
		return {
			"ok": true,
			"msg": "成功招募下游代理商【%s】（支出 ¥%d）：每月将自动从高竞争力自研现货中批量提货分销，且不占用自有门店客流上限！" % [String(rec["name"]), cost],
			"distributor": rec,
			"cost": cost,
		}
	return {"ok": false, "msg": "未找到该下游分销代理商或尚未到开放年代。"}


static func terminate_distributor(state: GameState, dist_id: String) -> Dictionary:
	for i in range(state.distributors.size()):
		if String((state.distributors[i] as Dictionary).get("id", "")) == dist_id:
			var nm: String = String((state.distributors[i] as Dictionary).get("name", "代理商"))
			state.distributors.remove_at(i)
			return {"ok": true, "msg": "已与下游代理商【%s】解除分销合作。" % nm}
	return {"ok": false, "msg": "未找到该已签约代理商。"}


static func set_channel_priority(state: GameState, bid_first: bool) -> Dictionary:
	if state.channel_race.is_empty():
		return {"ok": false, "msg": "渠道争夺尚未开始。"}
	state.channel_race["bid_first"] = bid_first
	return {"ok": true, "msg": "优先分销本季竞标得分最高的现货。" if bid_first else "优先按代理商偏好和产品热度分销。"}


# 前两家分销商由本地仓供货，扩区后按铺货方式计入下游报价。不影响零售和直接订单。
static func distribution_logistics_rate(state: GameState, channel: int) -> float:
	if channel >= 2 or state.distributors.size() <= 2:
		return 0.0
	var regions := clampf((state.distributors.size() - 2) / 4.0, 0.0, 1.0)
	# 管理部合并跨区发运，前三人可分担仓配。相同团队在手动、托管下执行同一净价。
	return regions * (0.13 - 0.015 * _dispatch_team(state) if channel == 0 else 0.05)


static func distributor_quote(state: GameState, op: Dictionary, ci: Dictionary) -> Dictionary:
	# 分销商只认可竞争力支持的溢价。超过上限后溢价逐步退回公允价，
	# 避免履约带宽受限时仅靠提高标价就能以相同销量获得额外利润。
	var price := maxi(1, int(op.get("sell_price", 1000)))
	var base := market_reference_price(op)
	var max_price := roundi(base * (1.15 + float(ci.get("price_tol_bonus", 0.0))))
	var excess := maxi(0, price - max_price)
	var accepted := mini(price, maxi(base, max_price - excess))
	var demand_mult := pow(float(max_price) / price, 3.0) if excess > 0 else 1.0
	var rebate := float(distributor_policy_info(state.distributor_policy).rebate)
	var logistics := distribution_logistics_rate(state, int(op.get("sales_channel", 0)))
	var net_unit := maxi(int(op.get("unit_cost", 100)) + 20, roundi(accepted * (1.0 - rebate - 0.04 - logistics)))
	return {"net_unit": net_unit, "logistics_rate": logistics, "max_price": max_price, "overpriced": excess > 0, "demand_mult": demand_mult}


# 只有正式发售的本公司新品会分走旧版客户。清仓或降价可以留住部分价格敏感客户。
static func generation_demand_factor(state: GameState, op: Dictionary) -> float:
	var latest := int(state.category_max_version.get(str(int(op.get("category_id", -1))), 0))
	var gap := latest - int(op.get("version", 1))
	if gap <= 0:
		return 1.0
	var base := maxi(1, int(op.get("base_price", 1)))
	var discount := clampf(1.0 - float(op.get("sell_price", base)) / base, 0.0, 0.25)
	return maxf(0.12, pow(0.52, gap)) + discount * 0.80


static func distributor_offers(state: GameState, data: DataLoader, include_unstocked: bool = false) -> Array:
	var offers := []
	var race := state.channel_race
	var meeting_factor := ExecMeeting.demand_factor(state, true)
	var sales_cnt_d: int = int(TalentSim.room_power(state, "sales").get("count", 0)) if state != null else 0
	var co_ad_b_d: float = float(company_ad_info(state, state.company_ad_tier).get("sales_bonus", 0.0)) if state != null else 0.0
	var b2b_push_m: float = (1.0 + minf(0.38, float(maxi(0, sales_cnt_d - 2)) * 0.055)) * (1.0 + co_ad_b_d * 0.80)
	for op in state.own_products:
		if bool(op.get("obsolete", false)) or (not include_unstocked and int(op.get("stock", 0)) <= 0):
			continue
		var ci := OperationsSim.own_product_competitiveness(state, data, op)
		var bid := 0 if race.is_empty() else RivalAiSim.channel_bid(ci, int(race.focus), state.distributor_policy, op)
		var quote := distributor_quote(state, op, ci)
		var ad_t_op: int = clampi(int(op.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
		var prod_ad_m: float = 1.0 + (float((AD_TIERS[ad_t_op] as Dictionary)["boost"]) - 1.0) * 0.70
		var pull := float(ci.dist_pull_mult) * float(quote.demand_mult) * meeting_factor * generation_demand_factor(state, op) * b2b_push_m * prod_ad_m
		offers.append({"op": op, "ci": ci, "bid": bid, "quote": quote, "pull": pull})
	return offers


static func _select_distributor_offer(offers: Array, pref: String, bid_first: bool) -> Dictionary:
	var best := {}
	var best_score := -1.0
	var best_bid := -1
	for offer in offers:
		var op: Dictionary = offer.op
		if int(op.get("stock", 0)) <= 0:
			continue
		var score := float(offer.ci.index) * float(offer.pull)
		if pref != "any" and String(op.get("kind", "software")) == pref:
			score *= 1.22
		var bid := int(offer.bid) if bid_first else 0
		if bid > best_bid or (bid == best_bid and score > best_score):
			best = offer
			best_score = score
			best_bid = bid
	return best


static func _distributor_pull(dist: Dictionary, offer: Dictionary) -> float:
	var op: Dictionary = offer.op
	var pref := String(dist.get("kind_pref", "any"))
	var pref_m := 1.20 if pref != "any" and String(op.get("kind", "software")) == pref else 1.0
	var stance := String(op.get("launch_stance", ""))
	var stance_m := float(LAUNCH_STANCES.get(stance, {}).get("dist_mult", 1.0))
	var base := maxf(450.0, float(op.get("base_price", op.get("sell_price", 1000))))
	var tier := clampf(pow(1600.0 / base, 0.45), 0.38, 1.35)
	return float(dist.get("base_units", 28)) * tier * pref_m * stance_m * float(offer.pull)


static func _settle_distributors_monthly(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array, season_mult: float) -> Dictionary:
	if state.distributors.is_empty() or state.own_products.is_empty():
		return {"units": 0, "revenue": 0, "sw_revenue": 0, "hw_revenue": 0, "cogs": 0}
	var pol: Dictionary = distributor_policy_info(state.distributor_policy)
	var allotment := RivalAiSim.channel_volume_factor(state)
	var pol_vol_m: float = float(pol.get("vol_mult", 1.0)) * allotment
	var mkt_scale: float = EstateSim.era_market_scale(state.year)
	# 下游分销需受企业销售/技术运维带宽与渠道体量约束，杜绝单款软件零门店靠分销商月入数千万
	var sales_cnt_d: int = int(TalentSim.room_power(state, "sales").get("count", 0))
	var lab_cnt_d: int = int(TalentSim.room_power(state, "lab").get("count", 0))
	var cap_s_d: float = EstateSim.era_capacity_scale(state.year)
	var store_cap_d: int = EstateSim.total_store_capacity(state)
	var era_b_d: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var exec_dist_bw_mult: float = 1.0 + float(TalentSim.executive_bonus_summary(state).get("dist_bw_bonus", 0.0))
	var dist_bw_rem: int = maxi(90, int(round((120.0 + float(sales_cnt_d * 45 + lab_cnt_d * 25) * maxf(1.0, cap_s_d * 0.55) + float(store_cap_d) * 0.60) * float(era_b_d.get("dist_bw_mult", 1.0)) * exec_dist_bw_mult * allotment)))
	var bw_capped: bool = false
	var tot_u: int = 0
	var tot_rev: int = 0
	var sw_rev: int = 0
	var hw_rev: int = 0
	var tot_cogs: int = 0
	var recent_sales := 0
	var active_names: Array[String] = []
	var offers := distributor_offers(state, data)
	var bid_first := bool(state.channel_race.get("bid_first", false))
	for d_raw in state.distributors:
		var dist: Dictionary = d_raw as Dictionary
		var pref: String = String(dist.get("kind_pref", "any"))
		var best := _select_distributor_offer(offers, pref, bid_first)
		if best.is_empty():
			dist["last_month_sold"] = 0
			dist["last_month_rev"] = 0
			dist["last_product"] = ""
			dist["starve_months"] = int(dist.get("starve_months", 0)) + 1
			if int(dist["starve_months"]) == 2:
				events.append({
					"type": "distributor_starve",
					"room": "sales",
					"title": "下游渠道断货预警",
					"text": "下游代理商【%s】已连续 2 个月提不到自研现货，请及时压盘/排产补货或开启自动补货！" % String(dist.get("name", "")),
				})
			continue
		dist["starve_months"] = 0
		var best_op: Dictionary = best.op
		var tier_inf: Dictionary = distributor_tier_info(dist)
		var prev_lv: int = int(tier_inf.get("tier", 1))
		var tier_m: float = 1.0 + float(tier_inf.get("vol_bonus", 0.0))
		var raw_pull := _distributor_pull(dist, best) * mkt_scale * pol_vol_m * tier_m * float(era_b_d.get("sales_vol_mult", 1.0)) * season_mult * rng.randf_range(0.90, 1.12)
		var avail_stk: int = int(best_op.get("stock", 0))
		var want_pull: int = mini(avail_stk, maxi(1, int(round(raw_pull))))
		if dist_bw_rem <= 0:
			bw_capped = true
			dist["last_month_sold"] = 0
			dist["last_month_rev"] = 0
			dist["last_product"] = String(best_op.get("name", ""))
			continue
		if want_pull > dist_bw_rem:
			bw_capped = true
		var pulled: int = mini(want_pull, dist_bw_rem)
		dist_bw_rem -= pulled
		# 分销渠道含 4% 履约运维与技术支持成本，不再零成本无上限白嫖；SaaS 同步走 0.55× 首年包 + 12% 云成本实扣 + 订户群组入池
		var is_saas_d: bool = String(best_op.get("business_model", "buyout")) == "saas"
		var rev := _sale_revenue(pulled, int(best.quote.net_unit), is_saas_d)
		var cogs_d: int = GameState.consume_stock_cost(best_op, false, pulled)
		var cloud_d := _start_subscription(state, best_op, pulled, rev) if is_saas_d else 0
		var gp_d: int = rev - cloud_d - cogs_d
		best_op["total_sold"] = int(best_op.get("total_sold", 0)) + pulled
		best_op["total_revenue"] = int(best_op.get("total_revenue", 0)) + rev
		best_op["total_gross_profit"] = int(best_op.get("total_gross_profit", 0)) + gp_d
		best_op["last_month_sold"] = int(best_op.get("last_month_sold", 0)) + pulled
		best_op["last_month_gross_profit"] = int(best_op.get("last_month_gross_profit", 0)) + gp_d
		dist["total_sold"] = int(dist.get("total_sold", 0)) + pulled
		dist["total_revenue"] = int(dist.get("total_revenue", 0)) + rev
		dist["last_month_sold"] = pulled
		dist["last_month_rev"] = rev
		dist["last_trade_turn"] = state.turn_index
		if not state.channel_race.is_empty():
			dist["bid_score"] = int(best.bid)
		dist["last_product"] = String(best_op.get("name", ""))
		tot_u += pulled
		tot_rev += rev
		if String(best_op.get("kind", "software")) == "hardware":
			hw_rev += rev
		else:
			sw_rev += rev
		if not best_op.get("acquired_from_rival", false) and int(best_op.get("age_months", 0)) <= 24:
			recent_sales += rev
		tot_cogs += cogs_d
		if active_names.size() < 3:
			active_names.append(String(dist.get("name", "")))
		var nxt_inf: Dictionary = distributor_tier_info(dist)
		if int(nxt_inf.get("tier", 1)) > prev_lv:
			events.append({
				"type": "distributor_tier_up",
				"room": "sales",
				"title": "下游渠道升级",
				"text": "下游代理商【%s】累计分销突破 %d 套，晋级为「%s」（月提货量 +%d%%）！" % [
					String(dist.get("name", "")),
					int(dist["total_sold"]),
					String(nxt_inf["label"]),
					int(round(float(nxt_inf["vol_bonus"]) * 100.0)),
				],
			})
	if tot_u > 0:
		var who_txt: String = "、".join(active_names) + ("等 %d 家" % state.distributors.size() if state.distributors.size() > 3 else "")
		var bw_note: String = "（触达渠道履约带宽上限，增聘销售/研发或扩建卖场可进一步释放分销量）" if bw_capped else "（由团队渠道支持履约）"
		events.append({
			"type": "distributor_sales",
			"room": "sales",
			"title": "下游代理商提货回款",
			"amount": tot_rev,
			"units": tot_u,
			"text": "%s 下游分销代理商本月批量提走 %d 套自研现货，渠道净回款 %s%s！" % [who_txt, tot_u, ThemeFactory.fmt_compact_money(tot_rev), bw_note],
		})
	return {"units": tot_u, "revenue": tot_rev, "sw_revenue": sw_rev, "hw_revenue": hw_rev, "cogs": tot_cogs, "recent_sales": recent_sales}


static func restock_batch_profile(state: GameState) -> Dictionary:
	var yr: int = state.year if state != null else 1984
	var cap_s: float = EstateSim.era_market_scale(yr)
	var ag_small: int = _clean_batch_qty(50.0 * cap_s, 50)
	var ag_large: int = ag_small * 2
	var low_cash_bar: int = int(round(45000.0 * EstateSim.era_ops_mult(yr)))
	var ag_init: int = _clean_batch_qty((15.0 if (state != null and state.cash < low_cash_bar) else 25.0) * cap_s, 15)
	var own_batch: int = _clean_batch_qty(80.0 * cap_s, 80)
	var out_batch: int = _clean_batch_qty(60.0 * cap_s, 60)
	var fac_small: int = _clean_batch_qty(120.0 * cap_s, 120)
	var fac_large: int = fac_small * 2
	return {
		"scale": cap_s,
		"ag_small": ag_small,
		"ag_large": ag_large,
		"ag_init": ag_init,
		"own_batch": own_batch,
		"out_batch": out_batch,
		"fac_small": fac_small,
		"fac_large": fac_large,
	}


# P0 三档新品发布会策略（稳健口碑 / 媒体造势 / 豪赌全城旗舰）与首销市场定位（性价比走量 / 旗舰溢价）
const LAUNCH_EVENT_TIERS: Array = [
	{
		"tier": 0,
		"name": "稳健口碑会",
		"cost_mult": 0.55,
		"desc": "低成本小规模行业品鉴：热度 +18、3月热销 +10%、声望 +1，零翻车风险",
	},
	{
		"tier": 1,
		"name": "举办新品发布会",
		"cost_mult": 1.00,
		"desc": "经典中关村媒体造势：热度 +30、3月热销 +16%、声望 +2，并现场收获机构大单",
	},
	{
		"tier": 2,
		"name": "豪赌全城旗舰发布",
		"cost_mult": 2.10,
		"desc": "重金全城造势：评分 ≥76 且隐患 <15% 触发「轰动破圈」（热度100·4月+32%·声望+4·1.5×大单）；隐患 ≥15% 或评分 <68 强行豪赌会触发「发布会翻车」！",
	},
]

const LAUNCH_STANCES: Dictionary = {
	"value": {
		"label": "性价比走量",
		"price_mult": 0.88,
		"vol_mult": 1.22,
		"dist_mult": 1.18,
		"desc": "定价基准 0.88× · 自然销量 +22% · 下游分销提货 +18%（以量取胜抢占市场）",
	},
	"flagship": {
		"label": "旗舰溢价",
		"price_mult": 1.16,
		"vol_mult": 0.78,
		"dist_mult": 0.88,
		"desc": "定价基准 1.16× · 高价耐受度提升 · 自然销量 -22% · 分销提货 -12% · 评分 ≥75 声望 +2",
	},
}


static func launch_event_cost(state: GameState, prod: Dictionary, tier: int = 1) -> int:
	var t_idx: int = clampi(tier, 0, LAUNCH_EVENT_TIERS.size() - 1)
	var t_mult: float = float((LAUNCH_EVENT_TIERS[t_idx] as Dictionary).get("cost_mult", 1.0))
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	var ops_m: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	return maxi(4000, int(round(float(base_p) * 10.0 * ops_m * t_mult / 1000.0)) * 1000)


static func launch_event_risk_info(prod: Dictionary, tier: int) -> Dictionary:
	var w_score: int = int(prod.get("weighted_score", 68))
	var bug_r: int = int(prod.get("bug_risk", 0))
	if tier < 2:
		return {"backfire": false, "viral": false, "hint": "稳妥零翻车"}
	if bug_r >= 15 or w_score < 68:
		var gaps := PackedStringArray()
		if bug_r >= 15:
			gaps.append("隐患需降 %d 个百分点至 14%%" % (bug_r - 14))
		if w_score < 68:
			gaps.append("评分距安全线差 %d 分" % (68 - w_score))
		return {"backfire": true, "viral": false, "hint": "豪赌将翻车 · " + "，".join(gaps)}
	if w_score >= 76:
		return {"backfire": false, "viral": true, "hint": "★ 必触发「轰动破圈」"}
	return {"backfire": false, "viral": false, "hint": "全城热议（4 个月 +24%%）· 距破圈差 %d 分" % (76 - w_score)}


static func set_own_product_launch_stance(state: GameState, prod_id: int, stance: String) -> Dictionary:
	if not LAUNCH_STANCES.has(stance):
		return {"ok": false, "msg": "未知的首销定位方案。"}
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		var cur_st: String = String(p.get("launch_stance", ""))
		if not cur_st.is_empty():
			return {"ok": false, "msg": "【%s】已锁定首销定位为「%s」，不可重复修改。" % [String(p.get("name", "")), String((LAUNCH_STANCES.get(cur_st, {}) as Dictionary).get("label", cur_st))]}
		var st_def: Dictionary = LAUNCH_STANCES[stance] as Dictionary
		var raw_bp: int = int(p.get("base_price", p.get("sell_price", 800)))
		var unit_c: int = int(p.get("unit_cost", 120))
		var new_bp: int = maxi(unit_c + 40, int(round(float(raw_bp) * float(st_def["price_mult"]) / 10.0)) * 10)
		p["launch_stance"] = stance
		p["base_price"] = new_bp
		p["sell_price"] = new_bp
		var rep_note: String = ""
		if stance == "flagship" and int(p.get("weighted_score", 0)) >= 75:
			state.add_reputation(2)
			rep_note = "，高分旗舰立牌声望 %s" % GameState.fmt_rep_delta(state.rep_last_delta)
		state.add_chronicle("产品定调", "【%s】首销定调为「%s」（定价 ¥%d）" % [String(p.get("name", "")), String(st_def["label"]), new_bp])
		return {
			"ok": true,
			"msg": "【%s】已锁定「%s」路线（指导价调至 ¥%d · %s）%s！" % [
				String(p.get("name", "")), String(st_def["label"]), new_bp,
				"自然销量 +22% · 分销提货 +18%" if stance == "value" else "自然销量 -22% · 分销提货 -12%",
				rep_note,
			],
			"stance": stance,
			"new_price": new_bp,
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func run_product_launch_event(state: GameState, data: DataLoader, prod_id: int, rng: RandomNumberGenerator = null, tier: int = 1) -> Dictionary:
	# 三档新品发布会博弈：0 稳健口碑 / 1 中关村媒体造势 / 2 豪赌全城旗舰（可破圈或翻车）
	var t_idx: int = clampi(tier, 0, LAUNCH_EVENT_TIERS.size() - 1)
	var t_def: Dictionary = LAUNCH_EVENT_TIERS[t_idx] as Dictionary
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		var last_t: int = int(p.get("last_launch_promo_turn", -99))
		if state.turn_index - last_t < 12:
			var wait_m: int = 12 - (state.turn_index - last_t)
			return {"ok": false, "msg": "【%s】近期刚办过新品发布会，还需冷却 %d 个月。" % [String(p.get("name", "")), wait_m]}
		var cost: int = launch_event_cost(state, p, t_idx)
		if state.cash < cost:
			return {"ok": false, "msg": "筹办「%s」需会务与媒体费 ¥%d，现金不足。" % [String(t_def["name"]), cost]}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		p["last_launch_promo_turn"] = state.turn_index
		p["launch_event_tier"] = t_idx

		var risk_d: Dictionary = launch_event_risk_info(p, t_idx)
		var cur_aw: float = float(p.get("awareness", 45.0))
		var outcome: String = "steady"
		var new_aw: float = cur_aw
		var hype_m: int = 3
		var hype_b: float = 0.10
		var rep_d: int = 1
		var order_mult: float = 0.0

		if t_idx == 0:
			outcome = "steady"
			new_aw = minf(100.0, cur_aw + 18.0)
			hype_m = 3
			hype_b = 0.10
			rep_d = 1
			order_mult = 0.0
		elif t_idx == 1:
			outcome = "boom"
			new_aw = minf(100.0, cur_aw + 30.0)
			hype_m = 3
			hype_b = 0.16
			rep_d = 2
			order_mult = 1.0
		else:
			if bool(risk_d["backfire"]):
				outcome = "backfire"
				new_aw = maxf(15.0, cur_aw - 18.0)
				hype_m = 3
				hype_b = -0.15
				rep_d = -2
				order_mult = 0.0
			elif bool(risk_d["viral"]):
				outcome = "viral"
				new_aw = 100.0
				hype_m = 4
				hype_b = 0.32
				rep_d = 4
				order_mult = 1.5
			else:
				outcome = "boom"
				new_aw = minf(100.0, cur_aw + 42.0)
				hype_m = 4
				hype_b = 0.24
				rep_d = 3
				order_mult = 1.25

		p["awareness"] = snappedf(new_aw, 0.5)
		p["launch_hype_months"] = hype_m
		p["launch_hype_boost"] = hype_b
		p["launch_event_outcome"] = outcome
		state.add_reputation(rep_d)
		var promo_rep_txt: String = GameState.fmt_rep_delta(state.rep_last_delta)

		if outcome == "backfire":
			state.add_chronicle("发布会翻车", "重金举办【%s】全城发布会现场暴露缺陷/口碑不达预期，热度骤降！" % String(p.get("name", "")))
			return {
				"ok": true,
				"outcome": outcome,
				"tier": t_idx,
				"msg": "⚠ 发布会翻车！【%s】高调造势却现场露怯（支出 ¥%d）：热度跌至 %d、3 月销量 -15%%、声望 %s！请速去【自研图鉴】打补丁挽回口碑！" % [
					String(p["name"]), cost, int(round(new_aw)), promo_rep_txt
				],
				"cost": cost,
				"awareness": new_aw,
			}

		if last_t < 0 or outcome == "viral":
			var ch_tag: String = "发布会破圈" if outcome == "viral" else "新品发布"
			var ch_txt: String = ("举办【%s】全城旗舰发布会轰动中关村，口碑破圈引爆抢购！" if outcome == "viral" else "举办【%s】%s，打响渠道热度！") % ([String(p.get("name", ""))] if outcome == "viral" else [String(p.get("name", "")), String(t_def["name"])])
			state.add_chronicle(ch_tag, ch_txt)

		var eff_rng: RandomNumberGenerator = rng
		if eff_rng == null:
			eff_rng = RandomNumberGenerator.new()
			eff_rng.seed = state.rng_seed + state.turn_index * 1997 + prod_id * 37
		var order_note: String = ""
		if order_mult > 0.0 and state.pending_orders.size() < 5:
			var base_op: int = int(p.get("base_price", p.get("sell_price", 800)))
			var fair_op: int = mini(int(p.get("sell_price", base_op)), int(round(float(base_op) * 1.35)))
			var prot_info: Dictionary = OperationsSim.product_piracy_and_defect_drag(state, p)
			var u_price: int = int(round(float(fair_op) * (1.08 + float(prot_info.get("tender_bonus", 0.0)))))
			var mkt_s_lp: float = EstateSim.era_market_scale(state.year)
			var qty: int = _clean_batch_qty(float(24 + (state.turn_index % 3) * 10) * mkt_s_lp * order_mult, 12)
			var od: Dictionary = {
				"id": state.next_order_id,
				"kind": "tender",
				"client_name": "全城旗舰发布会机构抢订团" if outcome == "viral" else "发布会特邀渠道采购团",
				"product_key": "own:%d" % prod_id,
				"product_name": String(p.get("name", "")),
				"qty": qty,
				"unit_price": u_price,
				"expires_in": 3,
			}
			state.next_order_id += 1
			state.pending_orders.append(od)
			order_note = " 并现场收获 %d 套意向大单！" % qty
		var title_pre: String = "★ 轰动破圈！" if outcome == "viral" else "成功举办"
		return {
			"ok": true,
			"outcome": outcome,
			"tier": t_idx,
			"msg": "%s【%s】%s（支出 ¥%d）：热度升至 %d、%d 月热销 +%d%%、声望 %s%s" % [
				title_pre, String(p["name"]), String(t_def["name"]), cost, int(round(new_aw)), hype_m, int(round(hype_b * 100.0)), promo_rep_txt, order_note
			],
			"cost": cost,
			"awareness": new_aw,
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func expo_campaign_cost(state: GameState) -> int:
	var ops_m: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	return maxi(12000, int(round(16000.0 * ops_m / 1000.0)) * 1000)


static func run_expo_campaign(state: GameState, data: DataLoader, rng: RandomNumberGenerator = null) -> Dictionary:
	# DOS 经典中关村电脑展销订货会：每 6 月可办一次，全货架热度 +12、2 月全店客流 +14%，并现场签下渠道批发单
	if state.agencies.is_empty() and state.own_products.is_empty():
		return {"ok": false, "msg": "货架暂无在售商品，请先签约代理或上架自研产品后再办展销会。"}
	var cd: int = state.turn_index - state.last_expo_turn
	if cd < 6:
		return {"ok": false, "msg": "展销订货会每半年举办一次，还需等待 %d 个月。" % (6 - cd)}
	var cost: int = expo_campaign_cost(state)
	if state.cash < cost:
		return {"ok": false, "msg": "参展布展与订货会经费需 ¥%d，现金不足。" % cost}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.last_expo_turn = state.turn_index
	state.temp_sales_boost = maxf(state.temp_sales_boost, 0.14)
	state.temp_sales_months = maxi(state.temp_sales_months, 2)
	state.add_reputation(1)
	var expo_rep_txt: String = GameState.fmt_rep_delta(state.rep_last_delta)
	var pool: Array = []
	for op in state.own_products:
		op["awareness"] = snappedf(minf(100.0, float(op.get("awareness", 45.0)) + 12.0), 0.5)
		if not bool(op.get("obsolete", false)):
			var base_op: int = int(op.get("base_price", op["sell_price"]))
			pool.append({"key": "own:%d" % int(op["id"]), "name": String(op["name"]), "price": mini(int(op["sell_price"]), int(round(float(base_op) * 1.35)))})
	for ag in state.agencies:
		ag["awareness"] = snappedf(minf(100.0, float(ag.get("awareness", 45.0)) + 12.0), 0.5)
		if not bool(ag.get("retired", false)):
			var fair_ag: int = mini(int(ag["sell_price"]), int(round(float(int(ag.get("retail_price", ag["sell_price"]))) * 1.25)))
			pool.append({"key": "ag:%d" % int(ag["pid"]), "name": String(ag["name"]), "price": fair_ag})
	var eff_rng: RandomNumberGenerator = rng
	if eff_rng == null:
		eff_rng = RandomNumberGenerator.new()
		eff_rng.seed = state.rng_seed + state.turn_index * 4099
	var spawned_n: int = 0
	if not pool.is_empty():
		var want: int = mini(2, 5 - state.pending_orders.size())
		for _i in range(maxi(0, want)):
			var it: Dictionary = pool[eff_rng.randi_range(0, pool.size() - 1)]
			var qty_e: int = _clean_batch_qty(float(20 + eff_rng.randi_range(0, 2) * 10) * EstateSim.era_market_scale(state.year), 10)
			var pr_e: int = int(round(float(it["price"]) * eff_rng.randf_range(1.03, 1.10)))
			state.pending_orders.append({
				"id": state.next_order_id,
				"kind": "order",
				"client_name": "中关村展销会渠道批发商",
				"product_key": String(it["key"]),
				"product_name": String(it["name"]),
				"qty": qty_e,
				"unit_price": pr_e,
				"expires_in": 3,
			})
			state.next_order_id += 1
			spawned_n += 1
	var expo_title: String = "海淀科技峰会订货会" if state.year >= 2012 else "中关村电脑展销会"
	var ord_txt: String = "并现场斩获 %d 笔批发大单！" % spawned_n if spawned_n > 0 else "订单池已满，清单后可接新单。"
	return {
		"ok": true,
		"msg": "成功举办「%s」（支出 ¥%d）：全货架热度 +12、未来 2 月客流 +14%%、声望 %s，%s" % [expo_title, cost, expo_rep_txt, ord_txt],
		"cost": cost,
		"spawned_orders": spawned_n,
	}


static func agency_tier_info(ag: Dictionary) -> Dictionary:
	# 真实中关村渠道进阶：累计出货决定厂商授权等级与进货/续约返点（普通经销 -> 核心代理 -> 区域总代）
	var sold: int = int(ag.get("total_sold", 0))
	if sold >= 350:
		return {"tier": 3, "label": "区域总代", "restock_disc": 0.12, "sales_bonus": 0.12, "renew_disc": 0.50, "next_units": 0, "sold": sold}
	if sold >= 120:
		return {"tier": 2, "label": "核心代理", "restock_disc": 0.06, "sales_bonus": 0.06, "renew_disc": 0.25, "next_units": 350, "sold": sold}
	return {"tier": 1, "label": "普通经销", "restock_disc": 0.0, "sales_bonus": 0.0, "renew_disc": 0.0, "next_units": 120, "sold": sold}


static func seasonal_demand_info(month: int) -> Dictionary:
	# 现实中国 IT/数码零售与政企采购季节波峰（开学装机季 / 年终预算集采 / 春节淡季微调）
	if month in [11, 12]:
		return {"mult": 1.10, "label": "年终政企集采旺季 +10%", "code": "peak"}
	if month in [8, 9]:
		return {"mult": 1.08, "label": "高校开学装机季 +8%", "code": "peak"}
	if month in [1, 2]:
		return {"mult": 0.95, "label": "春节淡季微调 -5%", "code": "low"}
	return {"mult": 1.00, "label": "常态稳健", "code": "normal"}


static func agency_leap_info(state: GameState, category_id: int) -> Dictionary:
	# v3.7「贸→工→技」主动跃迁：同赛道代理达到核心代理（tier >= 2）且未跃迁时解锁
	if state == null:
		return {"available": false}
	var ck: String = str(category_id)
	if state.agency_leaps_done.has(ck):
		return {"available": false, "done": true, "route": String(state.agency_leaps_done[ck])}
	var best_ag: Dictionary = {}
	for ag_v in state.agencies:
		var ag: Dictionary = ag_v as Dictionary
		if int(ag.get("category_id", -1)) == category_id and int(agency_tier_info(ag).get("tier", 1)) >= 2:
			best_ag = ag
			break
	if best_ag.is_empty():
		return {"available": false, "done": false}
	var cost_a: int = int(round(20000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
	return {
		"available": true,
		"done": false,
		"category_id": category_id,
		"agency_pid": int(best_ag.get("pid", -1)),
		"product_name": String(best_ag.get("name", "")),
		"vendor": String(best_ag.get("vendor", "原厂")),
		"joint_cost": cost_a,
	}


static func execute_agency_leap(state: GameState, data: DataLoader, category_id: int, route: String) -> Dictionary:
	var info: Dictionary = agency_leap_info(state, category_id)
	if not bool(info.get("available", false)):
		return {"ok": false, "msg": "该赛道尚未满足核心代理跃迁条件或已完成跃迁。"}
	var ck: String = str(category_id)
	var cat_nm: String = String(data.categories_by_id.get(category_id, {}).get("name", "该赛道")) if data != null else "该赛道"
	var vendor: String = String(info.get("vendor", "原厂"))
	if route == "joint":
		var cost: int = int(info["joint_cost"])
		if state.cash < cost:
			return {"ok": false, "msg": "签署联合本土化协议需 %s，现金不足。" % ThemeFactory.fmt_compact_money(cost)}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		state.agency_leaps_done[ck] = "joint"
		state.add_reputation(2)
		state.add_chronicle("联合本土化", "与%s签署%s联合本土化协议，保留代理权且同赛道自研起步 +10%%、关联科技提速 15%%。" % [vendor, cat_nm])
		return {"ok": true, "route": "joint", "cost": cost, "msg": "联合实验室挂牌。下一款自研%s立项起步 +10%%，关联科技节点攻关提速 15%%。" % cat_nm}
	elif route == "independent":
		state.agency_leaps_done[ck] = "independent"
		state.vendor_block_until[vendor] = state.turn_index + 24
		# 收回该原厂在该赛道的独家代理（保留库存 90 日内售完 -> 设为剩余 3 月）
		for ag_v in state.agencies:
			var ag: Dictionary = ag_v as Dictionary
			if int(ag.get("category_id", -1)) == category_id and String(ag.get("vendor", "")) == vendor:
				ag["months_left"] = mini(int(ag.get("months_left", 3)), 3)
				ag["no_renew"] = true
		state.add_reputation(3)
		state.add_chronicle("自立门户", "结束%s的%s独家代理并转做自主研发，同赛道自研起步 +20%%、品质 +3、关联科技经费 -20%%。" % [vendor, cat_nm])
		return {"ok": true, "route": "independent", "cost": 0, "msg": "独家代理已收回。下一款自研%s起步 +20%%、品质 +3，对应科技节点经费 -20%%。" % cat_nm}
	return {"ok": false, "msg": "未知的跃迁路线。"}


static func agency_category_expertise(state: GameState, category_id: int) -> Dictionary:
	# 真实“贸→工→技”知识沉淀：通过代理分销深度吃透某赛道客户与硬件/软件痛点后，反哺同赛道自研立项
	var rec: Dictionary = state.category_markets.get(str(category_id), {})
	var sold: int = int(rec.get("agency_sold", 0))
	if sold <= 0:
		for ag in state.agencies:
			if int(ag.get("category_id", -1)) == category_id:
				sold += int(ag.get("total_sold", 0))
	var base_p: float = 14.0 if sold >= 240 else (8.0 if sold >= 80 else 0.0)
	var base_q: int = 3 if sold >= 240 else (2 if sold >= 80 else 0)
	var leap: String = String(state.agency_leaps_done.get(str(category_id), ""))
	if leap == "joint":
		base_p = maxf(base_p, 10.0)
	elif leap == "independent":
		base_p = maxf(base_p, 20.0)
		base_q = maxi(base_q, 3)
	var grey_b: float = float(state.grey_market_rd_boost.get(str(category_id), 0.0))
	base_p = maxf(base_p, grey_b)
	if base_p > 0.0 or base_q > 0:
		return {"sold": sold, "tier": 2 if base_p >= 14.0 else 1, "init_progress": base_p, "quality_bonus": base_q, "label": "贸工技反哺（起步+%d%% · 品质+%d）" % [int(round(base_p)), base_q]}
	return {"sold": sold, "tier": 0, "init_progress": 0.0, "quality_bonus": 0, "label": ""}


static func catalog_realworld_brief(p: Dictionary, cat: Dictionary) -> Dictionary:
	var cid: int = int(p.get("category_id", 0))
	var cost_p: int = maxi(1, int(p.get("cost_price", 500)))
	var retail_p: int = int(p.get("retail_price", int(round(cost_p * 1.4))))
	var margin_pct: float = float(retail_p - cost_p) / float(cost_p)
	var rel_yr: int = 1984 + (int(p.get("release_month", 0)) / 12)
	var channel_tag: String = "走量爆款"
	if retail_p >= 5000:
		channel_tag = "政企重器"
	elif margin_pct >= 0.42:
		channel_tag = "高毛利利器"
	elif int(p.get("quality", 40)) >= 82:
		channel_tag = "口碑旗舰"
	var era_ctx: String = ""
	match cid:
		0, 1:
			era_ctx = "机关院校办公自动化刚需，政企采购回头客稳健" if rel_yr < 2000 else "企业数字化协同与财务合规标配，客户黏性极高"
		2, 4:
			era_ctx = "电脑城家庭装机与学生消费热点，开学季走量极快" if rel_yr < 2005 else "数字文娱与互动内容浪潮热门，口碑扩散迅速"
		3, 5, 6:
			era_ctx = "中关村装机必备系统工具，单套毛利率突出" if rel_yr < 2012 else "行业智能化升级核心软件，适合搭配政企招标走单"
		7, 8, 13:
			era_ctx = "机房与商用整机标配外设存储，现金流周转快" if rel_yr < 2010 else "企业数据中心扩容刚需硬件，大宗集采频发"
		9, 10, 12:
			era_ctx = "多媒体与拨号上网升级换代主力配件，风口期溢价足" if rel_yr < 2005 else "图形渲染与高速互联关键板卡，极客与商用两旺"
		11:
			era_ctx = "中文信息化与激光照排时代经典硬件，部委报社热抢"
		15, 16:
			era_ctx = "兼容机攒机与国产微机核心部件，中关村硬通货" if rel_yr < 2012 else "自主可控算力与服务器底座，政企信创订单丰厚"
		17, 18:
			era_ctx = "全民触网与移动换机大潮焦点，渠道动销势头强劲"
		19, 20:
			era_ctx = "企业上云与国产大模型智算核心方案，高客单长周期"
		_:
			era_ctx = "%s 时代热销科技产品，适合作为卖场主力引流货架" % String(cat.get("name", "科技")).split("/")[0]
	return {"channel_tag": channel_tag, "brief": era_ctx}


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


static func step_category_markets(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array = []) -> void:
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
		var lc_c: Dictionary = OperationsSim.category_lifecycle(state, c)
		var lc_phase: String = String(lc_c.get("phase", "alive"))
		if lc_phase == "sunset":
			# 已退市品类：容量逐年缩向谷底，仅余温清仓需求
			drift = rng.randf_range(-0.030, -0.012)
		elif age_m < 0:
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
		# 品类生命周期两次一次性提示：进入退潮期（预警，给玩家 24+ 个月转向）与正式退市
		if lc_phase == "decline" and state.turn_index == int(lc_c.get("peak_month", -99)):
			var decline_txt: String = "【%s】传统形态进入换代期：%s。旧代际需求温和过渡，%d 年起赛道将全面升级为新一代高速架构，请及时立项换代新品！" % [String(c.get("name", "")), String(lc_c.get("note", "新一代架构演进")), 1984 + int(lc_c.get("sunset_month", 0)) / 12] if bool(c.get("evolves_at_sunset", false)) else "【%s】赛道进入退潮期：%s。未来 %d 个月需求将逐步滑落至 25%%，%d 年正式退市后禁止新立项，建议提前布局迭代或新赛道！" % [String(c.get("name", "")), String(lc_c.get("note", "替代技术成熟")), int(lc_c.get("months_left", 0)), 1984 + int(lc_c.get("sunset_month", 0)) / 12]
			events.append({
				"type": "category_decline",
				"room": "lab",
				"title": "产业退潮预警 · %s" % String(c.get("name", "")),
				"text": decline_txt,
			})
		elif lc_phase == "sunset" and state.turn_index == int(lc_c.get("sunset_month", -99)):
			events.append({
				"type": "category_sunset",
				"room": "lab",
				"title": "赛道终结 · %s" % String(c.get("name", "")),
				"text": "【%s】赛道正式退出市场——%s。存量产品仅剩余温清仓需求，研发中心不再接受该品类立项。" % [String(c.get("name", "")), String(lc_c.get("note", "技术已被替代"))],
			})


static func legacy_category_demand_mult(category_id: int, year: int) -> float:
	# v3.7 C5 老品类需求退潮曲线（作用于自研/代理/友商三方，不与产品跨代衰减叠乘）
	match category_id:
		8:
			return maxf(0.15, pow(0.88, float(maxi(0, year - 1998 + 1)))) if year >= 1998 else 1.0
		11:
			return maxf(0.10, pow(0.82, float(maxi(0, year - 1996 + 1)))) if year >= 1996 else 1.0
		12:
			return maxf(0.12, pow(0.86, float(maxi(0, year - 2005 + 1)))) if year >= 2005 else 1.0
		13:
			return maxf(0.20, pow(0.90, float(maxi(0, year - 2011 + 1)))) if year >= 2011 else 1.0
		10:
			return maxf(0.25, pow(0.92, float(maxi(0, year - 2009 + 1)))) if year >= 2009 else 1.0
		_:
			return 1.0


static func category_market_info(state: GameState, data: DataLoader, category_id: int) -> Dictionary:
	var rec: Dictionary = state.category_markets.get(str(category_id), {})
	var leg_m: float = legacy_category_demand_mult(category_id, state.year if state != null else 1984)
	if rec.is_empty():
		var c: Dictionary = data.categories_by_id.get(category_id, {})
		var b: int = maxi(1000, int(c.get("market_cap_base", 10000)))
		return {"capacity": b, "base": b, "trend_pct": 2.0, "mult": leg_m, "badge": "稳健"}
	var cap: int = int(rec.get("capacity", 10000))
	var base: int = maxi(1000, int(rec.get("base", 10000)))
	var tr: float = float(rec.get("trend_pct", 0.0))
	var ratio: float = float(cap) / float(base)
	# 品类生命周期与老品类退潮取较严值，避免同一退潮品类双重惩罚
	var lc: Dictionary = OperationsSim.category_lifecycle(state, data.categories_by_id.get(category_id, {}))
	var lc_mult: float = minf(float(lc.get("mult", 1.0)), leg_m)
	var mult: float = clampf(0.92 + log(maxf(0.45, ratio)) * 0.11 + tr * 0.015, 0.88, 1.18) * lc_mult
	var badge: String = "↑景气爆增" if tr >= 2.2 else ("↓代际退潮" if tr <= -0.8 else "→稳步扩张")
	var lc_phase: String = String(lc.get("phase", "alive"))
	if lc_phase == "sunset":
		badge = "已退市·余温清仓"
	elif lc_phase == "decline":
		badge = "退潮中·剩%d月退市" % int(lc.get("months_left", 0))
	return {"capacity": cap, "base": base, "trend_pct": tr, "mult": mult, "badge": badge, "lifecycle": lc}


static func ad_tier_label(state: GameState, tier: int, short: bool = false) -> String:
	var clamped: int = clampi(tier, 0, AD_TIERS.size() - 1)
	if clamped == 0:
		return "无广宣" if short else "自然口碑"
	var yr: int = state.year if state != null else 1984
	if yr >= 2012:
		if clamped == 1:
			return "信息流" if short else "精准信息流"
		return "顶流" if short else "全网顶流推广"
	if yr >= 1998:
		if clamped == 1:
			return "门户" if short else "门户首页推广"
		return "卫视" if short else "卫视科技专题"
	if clamped == 1:
		return "报刊" if short else "报刊广宣"
	return "电视" if short else "电视黄金广告"


static func ad_tier_cost(state: GameState, tier: int) -> int:
	var clamped: int = clampi(tier, 0, AD_TIERS.size() - 1)
	var base_c: int = int(AD_TIERS[clamped]["cost"])
	if base_c <= 0:
		return 0
	var mult: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	return int(round(float(base_c) * mult / 500.0)) * 500


static func set_product_ad_tier(state: GameState, product_key: String, tier: int) -> Dictionary:
	var target: Dictionary = _find_product_by_key(state, product_key)
	if target.is_empty():
		return {"ok": false, "msg": "未找到该在售产品。"}
	if bool(target.get("retired", false)) or bool(target.get("obsolete", false)):
		return {"ok": false, "msg": "【%s】已停产清仓 / 技术老化，不再投放广宣。" % String(target.get("name", ""))}
	var clamped: int = clampi(tier, 0, AD_TIERS.size() - 1)
	target["ad_tier"] = clamped
	var info: Dictionary = AD_TIERS[clamped]
	var cost: int = ad_tier_cost(state, clamped)
	var pct: int = int(round((float(info["boost"]) - 1.0) * 100.0))
	var lbl: String = ad_tier_label(state, clamped, false)
	var map_hint: String = "，地图广告牌已同步点亮！" if clamped > 0 else "。"
	var stock_warn: String = ""
	if clamped > 0 and state != null and not state.auto_restock_active():
		var cur_stk_a: int = int(target.get("stock", 0))
		var need_stk_a: int = maxi(25, int(round(float(maxi(15, int(target.get("last_month_sold", 18)))) * float(info["boost"]) * 1.2)))
		if cur_stk_a < need_stk_a:
			stock_warn = "（提示：未开自动补货且当前库存 %d 偏少，建议点「批量操作 → 一键补齐低库存」备货以免热推断货）" % cur_stk_a
	return {"ok": true, "msg": "【%s】已设为「%s」（月费 ¥%d，销量与市占 +%d%%）%s%s" % [String(target.get("name", "")), lbl, cost, pct, map_hint, stock_warn]}


static func company_ad_cost(state: GameState, tier: int) -> int:
	var clamped: int = clampi(tier, 0, COMPANY_AD_TIERS.size() - 1)
	var base_c: int = int((COMPANY_AD_TIERS[clamped] as Dictionary)["cost"])
	if base_c <= 0:
		return 0
	var mult: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	return maxi(1000, int(round(float(base_c) * mult / 1000.0)) * 1000)


static func company_ad_info(state: GameState, tier: int = -1) -> Dictionary:
	var t: int = (state.company_ad_tier if state != null else 0) if tier < 0 else tier
	var clamped: int = clampi(t, 0, COMPANY_AD_TIERS.size() - 1)
	var d: Dictionary = (COMPANY_AD_TIERS[clamped] as Dictionary).duplicate()
	d["cost"] = company_ad_cost(state, clamped)
	return d


static func company_ad_capacity_warning(state: GameState) -> String:
	if state == null or state.company_ad_tier <= 0 or state.last_store_overflow_pct <= 15:
		return ""
	var gain: Dictionary = store_overflow_gain_hint(state)
	if not String(gain.get("text", "")).is_empty():
		return "当前门店溢出 %d%%，新增曝光无法完全转化为销量；%s" % [state.last_store_overflow_pct, String(gain["text"])]
	return "当前门店溢出 %d%%，新增曝光无法完全转化为销量；请先启用分销渠道或扩建门店。" % state.last_store_overflow_pct


# 下游提货不占门店容量。旧存档没有零售明细时用综合毛利估算，units 已包含分销量。
static func store_overflow_gain_hint(state: GameState) -> Dictionary:
	if state == null or state.last_store_overflow_pct <= 15:
		return {}
	var pct: int = state.last_store_overflow_pct
	var load_i: int = maxi(0, state.last_store_load)
	var units_lost := load_i - state.last_store_cap if state.last_store_cap > 0 else roundi(float(load_i) * pct / (100 + pct))
	if units_lost <= 0:
		return {}
	var bd: Dictionary = state.last_turn_breakdown
	var gp: int = int(bd.get("gross_profit", 0))
	var denom: int = int(bd.get("units", 0))
	var retail: Variant = state.last_month_summary.get("retail")
	if retail is Dictionary and retail.has_all(["margin", "volume"]):
		gp = int(retail.margin)
		denom = int(retail.volume)
	var yuan_per_month: int = 0
	if denom > 0 and gp > 0:
		yuan_per_month = int(round(float(gp) * float(units_lost) / float(denom)))
	var text: String = ""
	if yuan_per_month >= 10000:
		text = "扩建后月毛利可增约 %s" % ThemeFactory.fmt_compact_money(yuan_per_month)
	return {
		"pct": pct,
		"units_lost": units_lost,
		"yuan_per_month": yuan_per_month,
		"text": text,
	}


static func set_company_ad_tier(state: GameState, tier: int, slogan: Variant = null) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "未加载公司状态。"}
	var clamped: int = clampi(tier, 0, COMPANY_AD_TIERS.size() - 1)
	var info: Dictionary = company_ad_info(state, clamped)
	var cost: int = int(info["cost"])
	if clamped > 0 and clamped > state.company_ad_tier and state.cash < cost:
		return {"ok": false, "msg": "启动「%s」需至少持有首月预算 ¥%d，现金不足。" % [String(info["name"]), cost]}
	state.company_ad_tier = clamped
	if slogan is String:
		state.company_ad_slogan = String(slogan).strip_edges().left(16)
	if clamped == 0:
		return {"ok": true, "msg": "已停止公司级全城品牌广告，地图品牌广告位已撤下。"}
	var pct: int = int(round(float(info["sales_bonus"]) * 100.0))
	var capacity_warning: String = company_ad_capacity_warning(state)
	var restock_tip_co: String = ""
	if not state.auto_restock_active() and int(bulk_restock_plan(state, false).get("count", 0)) > 0:
		restock_tip_co = "（提示：未开自动补货，建议顺手执行「批量操作 → 一键补齐低库存」以承接广宣客流增量）"
	return {
		"ok": true,
		"msg": "已开启公司级广告「%s」（月费 ¥%d，全线需求 ×%.2f）：%s！%s%s" % [
			String(info["name"]), cost, 1.0 + float(info["sales_bonus"]), String(info["spots"]), ("（%s）" % capacity_warning) if not capacity_warning.is_empty() else "", restock_tip_co
		],
	}


static func settle_company_ad_monthly(state: GameState, events: Array) -> void:
	if state == null or state.company_ad_tier <= 0:
		if state != null:
			state.ad_low_roi_months = 0
		return
	var ad_roi: Dictionary = company_ad_roi_info(state, state.company_ad_tier)
	if bool(ad_roi.get("capped", false)):
		state.ad_low_roi_months += 1
		if state.ad_low_roi_months >= 2 and (state.auto_ops_mode >= 2 or int(state.executives.get("coo", -1)) >= 0):
			var old_t: int = state.company_ad_tier
			state.company_ad_tier = maxi(0, old_t - 1)
			state.ad_low_roi_months = 0
			events.append({
				"type": "company_ad_downgrade",
				"room": "market",
				"title": "满载广宣自动降档",
				"text": "门店吞吐已达物理满载（利用率 %d%%），托管系统已将全司广告由 %d 档调降至 %d 档以节省经费；扩建卖场后可重新拉满。" % [int(round(float(ad_roi.get("utilization", 1.0)) * 100.0)), old_t, state.company_ad_tier],
			})
			if state.company_ad_tier <= 0:
				return
	else:
		state.ad_low_roi_months = 0
	var info: Dictionary = company_ad_info(state, state.company_ad_tier)
	var rep_every: int = maxi(1, int(info.get("rep_every", 1)))
	var rep_gain: int = int(info.get("rep_gain", 0))
	var rep_cap: int = int(info.get("rep_cap", 90))
	if rep_gain > 0 and (state.turn_index % rep_every) == 0 and state.reputation < rep_cap:
		var actual_rep: int = state.add_reputation(mini(rep_cap - state.reputation, rep_gain))
		if actual_rep > 0:
			events.append({
				"type": "company_ad",
				"room": "market",
				"title": "全城品牌曝光 · %s" % String(info["name"]),
				"text": "中关村品牌广告持续发酵：销售需求修正 +%d%%，企业声望 %s（当前 %s）。" % [
					int(round(float(info["sales_bonus"]) * 100.0)), GameState.fmt_rep_delta(state.rep_last_delta), state.fmt_rep()
				],
			})


static func active_ad_summary(state: GameState) -> Dictionary:
	if state == null:
		return {
			"active_count": 0, "max_tier": 0, "tier2_count": 0, "monthly_cost": 0,
			"company_ad_tier": 0, "company_ad_cost": 0, "company_ad_name": "未投放",
			"company_ad_short": "未投放", "company_ad_slogan": "", "company_ad_sales_pct": 0,
			"has_expo": false, "has_rooftop_and_canal": false, "has_mall_screen_and_arch": false,
			"has_airship": false, "featured_name": "", "featured_tier": 0,
			"featured_tier_label": "", "featured_boost_pct": 0, "products": [], "sig": "ad0",
		}
	var prods: Array = []
	var prod_cost: int = 0
	var max_tier: int = 0
	var tier2_count: int = 0
	for op in state.own_products:
		if bool(op.get("obsolete", false)):
			continue
		var t: int = clampi(int(op.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
		if t <= 0:
			continue
		var c: int = ad_tier_cost(state, t)
		prod_cost += c
		max_tier = maxi(max_tier, t)
		if t >= 2:
			tier2_count += 1
		prods.append({
			"name": String(op.get("name", "")),
			"tier": t,
			"tier_label": ad_tier_label(state, t, true),
			"cost": c,
			"is_own": true,
			"awareness": float(op.get("awareness", 45.0)),
		})
	for ag in state.agencies:
		if bool(ag.get("retired", false)):
			continue
		var t2: int = clampi(int(ag.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
		if t2 <= 0:
			continue
		var c2: int = ad_tier_cost(state, t2)
		prod_cost += c2
		max_tier = maxi(max_tier, t2)
		if t2 >= 2:
			tier2_count += 1
		prods.append({
			"name": String(ag.get("name", "")),
			"tier": t2,
			"tier_label": ad_tier_label(state, t2, true),
			"cost": c2,
			"is_own": false,
			"awareness": float(ag.get("awareness", 45.0)),
		})
	prods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["tier"]) != int(b["tier"]):
			return int(a["tier"]) > int(b["tier"])
		if bool(a["is_own"]) != bool(b["is_own"]):
			return bool(a["is_own"])
		return float(a["awareness"]) > float(b["awareness"])
	)
	var co_t: int = clampi(state.company_ad_tier, 0, COMPANY_AD_TIERS.size() - 1)
	var co_info: Dictionary = company_ad_info(state, co_t)
	var co_cost: int = int(co_info["cost"])
	var has_expo: bool = state.temp_sales_months > 0 and state.last_expo_turn >= 0 and (state.turn_index - state.last_expo_turn) <= 2
	var has_rooftop: bool = co_t >= 1 or max_tier >= 1 or has_expo
	var has_mall: bool = co_t >= 2 or max_tier >= 2 or has_expo
	var has_airship: bool = co_t >= 3 or max_tier >= 2 or has_expo
	var feat_name: String = String(prods[0]["name"]) if not prods.is_empty() else ""
	var feat_tier: int = int(prods[0]["tier"]) if not prods.is_empty() else 0
	var feat_lbl: String = ad_tier_label(state, feat_tier, true) if feat_tier > 0 else (String(co_info["short"]) if co_t > 0 else ("展销会" if has_expo else ""))
	var feat_pct: int = int(round((float(AD_TIERS[feat_tier]["boost"]) - 1.0) * 100.0)) if feat_tier > 0 else (int(round(float(co_info["sales_bonus"]) * 100.0)) if co_t > 0 else (14 if has_expo else 0))
	var sig: String = "ad:%d:%d:%d:%s:%d:co%d:%s" % [prods.size(), max_tier, tier2_count, feat_name, 1 if has_expo else 0, co_t, state.company_ad_slogan]
	return {
		"active_count": prods.size(),
		"max_tier": max_tier,
		"tier2_count": tier2_count,
		"monthly_cost": prod_cost + co_cost,
		"company_ad_tier": co_t,
		"company_ad_cost": co_cost,
		"company_ad_name": String(co_info["name"]),
		"company_ad_short": String(co_info["short"]),
		"company_ad_slogan": state.company_ad_slogan,
		"company_ad_sales_pct": int(round(float(co_info["sales_bonus"]) * 100.0)),
		"has_expo": has_expo,
		"has_rooftop_and_canal": has_rooftop,
		"has_mall_screen_and_arch": has_mall,
		"has_airship": has_airship,
		"featured_name": feat_name,
		"featured_tier": feat_tier,
		"featured_tier_label": feat_lbl,
		"featured_boost_pct": feat_pct,
		"products": prods,
		"sig": sig,
	}


static func clear_all_ads(state: GameState) -> Dictionary:
	var cleared: int = 0
	for op in state.own_products:
		if int(op.get("ad_tier", 0)) > 0:
			op["ad_tier"] = 0
			cleared += 1
	for ag in state.agencies:
		if int(ag.get("ad_tier", 0)) > 0:
			ag["ad_tier"] = 0
			cleared += 1
	var had_co: bool = state.company_ad_tier > 0
	if had_co:
		state.company_ad_tier = 0
	if cleared == 0 and not had_co:
		return {"ok": false, "msg": "当前没有开启中的广宣投放。"}
	var extra: String = "及公司级品牌广告" if had_co else ""
	if cleared > 0:
		return {"ok": true, "msg": "已停止 %d 款单品广宣%s，地图广告位已撤下。" % [cleared, extra]}
	return {"ok": true, "msg": "已停止公司级品牌广告，地图广告位已撤下。"}


static func ecosystem_synergy_info(state: GameState) -> Dictionary:
	# DOS/现实中关村经典软硬捆绑协同：同时在售现货自研软件与自研硬件，触发 +8% 全线自研生态联动销量
	var has_sw: bool = false
	var has_hw: bool = false
	for op in state.own_products:
		if int(op.get("stock", 0)) <= 0:
			continue
		if String(op.get("kind", "software")) == "hardware":
			has_hw = true
		else:
			has_sw = true
	var active: bool = has_sw and has_hw
	return {
		"active": active,
		"bonus": 0.08 if active else 0.0,
		"label": "软硬生态捆绑 +8%" if active else "",
	}


static func start_own_flash_sale(state: GameState, prod_id: int) -> Dictionary:
	# DOS 经典库存去化策略：对压库或换代前老品开启 2 月 75 折限时特卖（去化提速 +55%），迅速回笼现金流
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		if int(p.get("flash_sale_months", 0)) > 0:
			return {"ok": false, "msg": "【%s】正在进行限时清仓特卖（剩 %d 月）。" % [String(p.get("name", "")), int(p.get("flash_sale_months", 0))]}
		var stk: int = int(p.get("stock", 0))
		if stk < 15:
			return {"ok": false, "msg": "【%s】当前现货不足 15 套，无需开启清仓特卖。" % String(p.get("name", ""))}
		var unit_c: int = int(p.get("unit_cost", 100))
		var old_p: int = int(p.get("sell_price", 800))
		var promo_p: int = maxi(unit_c + 40, int(round(float(old_p) * 0.75 / 10.0)) * 10)
		p["sell_price"] = promo_p
		p["flash_sale_months"] = 2
		p["pre_flash_price"] = old_p
		p["flash_promo_price"] = promo_p
		p["awareness"] = snappedf(minf(100.0, float(p.get("awareness", 45.0)) + 6.0), 0.5)
		return {
			"ok": true,
			"msg": "【%s】开启 2 个月限时清仓特卖：售价 ¥%d → ¥%d，去化速度 +55%%，热度 +6！" % [String(p["name"]), old_p, promo_p],
			"promo_price": promo_p,
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func finish_flash_sale(item: Dictionary) -> void:
	# 限时特卖只应持续 2 个月：到期时若玩家未另行调价（售价仍是特卖价），把售价还原到特卖前原价。
	# 否则特卖价会被永久保留，且再次开启特卖会按上一次特卖价复利下探，直到成本线。
	var promo_p: int = int(item.get("flash_promo_price", -1))
	var pre_p: int = int(item.get("pre_flash_price", -1))
	if promo_p >= 0 and pre_p >= 0 and int(item.get("sell_price", -1)) == promo_p:
		item["sell_price"] = pre_p
	item.erase("flash_promo_price")
	item.erase("pre_flash_price")


static func total_monthly_ad_spend(state: GameState) -> int:
	var total: int = company_ad_cost(state, state.company_ad_tier)
	for ag in state.agencies:
		total += ad_tier_cost(state, int(ag.get("ad_tier", 0)))
	for op in state.own_products:
		total += ad_tier_cost(state, int(op.get("ad_tier", 0)))
	return total


static func product_last_month_net(state: GameState, prod: Dictionary, is_agency: bool) -> Dictionary:
	var sold: int = int(prod.get("last_month_sold", 0))
	var sell_p: int = int(prod.get("sell_price", 0))
	var fee_r: float = 0.0 if is_agency else float((SALES_CHANNELS[clampi(int(prod.get("sales_channel", 0)), 0, SALES_CHANNELS.size() - 1)] as Dictionary)["fee_rate"])
	var eff_sell_p: int = int(round(float(sell_p) * (1.0 - fee_r)))
	var unit_c: int = int(prod.get("cost_price", 0)) if is_agency else int(prod.get("unit_cost", 0))
	# 本月调价或切换返利政策不能改写上月门店与分销实收。老存档缺少实绩时沿用估算。
	var gross_profit := int(prod.get("last_month_gross_profit", sold * (eff_sell_p - unit_c)))
	var ad_t: int = clampi(int(prod.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
	var ad_c: int = ad_tier_cost(state, ad_t)
	return {
		"sold": sold,
		"unit_margin": roundi(float(gross_profit) / sold) if sold > 0 else eff_sell_p - unit_c,
		"channel_fee_rate": fee_r,
		"gross_profit": gross_profit,
		"ad_cost": ad_c,
		"net_profit": gross_profit - ad_c,
	}


static func own_product_roi(prod: Dictionary) -> Dictionary:
	var dev_c: int = int(prod.get("dev_cost", 0))
	if dev_c <= 0:
		dev_c = maxi(10000, int(prod.get("init_stock_cost", int(prod.get("unit_cost", 200)) * 40)) * 2)
	var pat_inc: int = int(prod.get("patent_income_total", 0))
	var gp := int(prod.total_gross_profit) if prod.has("total_gross_profit") else roundi(float(prod.get("total_revenue", 0)) * 0.72)
	var total_return: int = gp + pat_inc
	var pct: int = int(round(float(total_return) / float(maxi(1, dev_c)) * 100.0))
	var mult: float = float(total_return) / float(maxi(1, dev_c))
	var broken: bool = total_return >= dev_c
	var hit: bool = total_return >= dev_c * 3
	var lbl: String = ("回报 %.1f×" % mult) if hit else (("已回本 %d%%" % pct) if broken else ("回本 %d%%" % pct))
	return {
		"dev_cost": dev_c,
		"total_return": total_return,
		"roi_pct": pct,
		"roi_mult": mult,
		"broken_even": broken,
		"blockbuster": hit,
		"label": lbl,
	}


static func store_capacity_utilization(state: GameState) -> float:
	if state == null:
		return 0.0
	var cap: int = maxi(1, state.last_store_cap if state.last_store_cap > 0 else EstateSim.total_store_capacity(state))
	return float(maxi(0, state.last_store_load)) / float(cap)


static func company_ad_roi_info(state: GameState, tier: int = -1) -> Dictionary:
	var t: int = clampi(state.company_ad_tier if tier < 0 else tier, 0, 3)
	var u: float = store_capacity_utilization(state)
	var cost: int = company_ad_cost(state, t)
	if t <= 0 or cost <= 0:
		return {"tier": t, "cost": 0, "utilization": u, "roi_ad": 0.0, "est_gain": 0, "capped": u >= 0.98}
	var info: Dictionary = company_ad_info(state, t)
	var boost: float = float(info.get("sales_bonus", 0.0))
	var last_gp: int = maxi(0, int(state.last_turn_breakdown.get("gross_profit", 0)))
	var headroom: float = clampf(1.0 - maxf(0.0, u - 0.88) / 0.14, 0.0, 1.0)
	var est_gain: int = int(round(float(last_gp) * boost * headroom))
	var roi_ad: float = float(est_gain) / float(maxi(1, cost))
	return {"tier": t, "cost": cost, "utilization": u, "roi_ad": roi_ad, "est_gain": est_gain, "capped": u >= 0.98}


static func estimate_ad_roi(state: GameState, prod: Dictionary, is_agency: bool, tier: int) -> Dictionary:
	var clamped: int = clampi(tier, 0, AD_TIERS.size() - 1)
	var ad_c: int = ad_tier_cost(state, clamped)
	var boost: float = float(AD_TIERS[clamped]["boost"]) - 1.0
	# 单品广告只提升零售需求，并受剩余门店吞吐约束（v3.7 B6 广告 × 产能联动）
	var cur_sold := maxi(0, int(prod.get("store_last_month_sold", prod.get("last_month_sold", 16))))
	var net_price := order_net_unit_price(prod, is_agency, int(prod.get("sell_price", 0)))
	var unit_m := net_price - int(prod.get("cost_price" if is_agency else "unit_cost", 0))
	var u: float = store_capacity_utilization(state)
	var cap: int = maxi(1, state.last_store_cap if state != null and state.last_store_cap > 0 else EstateSim.total_store_capacity(state))
	var load_now: int = maxi(0, state.last_store_load) if state != null else 0
	var extra_raw: float = float(cur_sold) * boost
	var eff_extra: float = minf(extra_raw, float(maxi(0, cap - load_now))) if state != null and state.last_store_cap > 0 else extra_raw
	var est_extra_profit: int = int(round(eff_extra * float(unit_m)))
	var dist_sold: int = 0
	if not is_agency and state != null and not state.distributors.is_empty():
		dist_sold = maxi(0, int(prod.get("last_month_sold", 0)) - int(prod.get("store_last_month_sold", 0)))
	var dist_extra_u: float = float(dist_sold) * boost * 0.70
	var dist_est_gain: int = maxi(0, int(round(dist_extra_u * float(maxi(0, unit_m)) * 0.86)))
	var total_est_gain: int = est_extra_profit + dist_est_gain
	var roi_ad: float = float(est_extra_profit) / float(maxi(1, ad_c)) if ad_c > 0 else 0.0
	return {
		"cost": ad_c,
		"est_gain": est_extra_profit,
		"net_delta": est_extra_profit - ad_c,
		"dist_est_gain": dist_est_gain,
		"total_est_gain": total_est_gain,
		"total_net_delta": total_est_gain - ad_c,
		"roi_ad": roi_ad,
		"utilization": u,
		"capped": u >= 0.95,
	}


static func is_catalog_retired(state: GameState, retire_month: int) -> bool:
	# 商品退市判定的唯一口径：2027+ 无尽模式下常青现代货架（retire_month >= 516）保持持续供应，不判退市。
	# 结算、签约、续约、选品大厅、提示面板必须全部走这里，否则常青代理会被月结强制判退市并 5 折清仓。
	if state == null:
		return false
	if state.endless_mode and retire_month >= 516:
		return false
	return state.turn_index >= retire_month


static func sync_product_lifecycle_flags(state: GameState, data: DataLoader) -> void:
	for ag in state.agencies:
		var is_ret: bool = false
		if bool(ag.get("is_rival_agency", false)):
			is_ret = _find_rival_product(state, int(ag.get("rival_prod_id", -1))).is_empty()
		elif data != null:
			var base_cat_p: Dictionary = data.catalog_by_pid.get(int(ag.get("pid", -1)), {})
			var ret_m: int = int(base_cat_p.get("retire_month", 9999))
			is_ret = is_catalog_retired(state, ret_m)
		else:
			is_ret = bool(ag.get("retired", false))
		ag["retired"] = is_ret
		if is_ret:
			# 退市即退出广告：否则月结仍按 ad_tier 计提广宣月费，而广告面板 / 地图广告位已显示未投放
			ag["ad_tier"] = 0
	for op in state.own_products:
		var age_m: int = int(op.get("age_months", 0))
		var max_life: int = OperationsSim.product_max_life(op, state.year)
		# 品类退市后存量自研品视同技术老化：停自动补货、退出广告/招标/分销选品，仅余温清仓
		var cat_dead: bool = false
		if data != null:
			cat_dead = OperationsSim.is_own_product_sunset(state, data.categories_by_id.get(int(op.get("category_id", -1)), {}), op)
		op["obsolete"] = cat_dead or age_m >= OperationsSim.product_obsolete_age(max_life)
		if bool(op["obsolete"]):
			op["ad_tier"] = 0


# 销售前检查约 1.25 个月的库存，触发后补到 3 个月，避免每月都追补到同一条线。
static func _restock_need(stock: int, sold: int, base: int, months: int = 3) -> int:
	var threshold := maxi(ceili(base * 0.5), ceili(sold * 1.25))
	if stock > threshold:
		return 0
	var target := maxi(base, sold * 3)
	if months < 3:
		target = mini(target, maxi(1, sold) * maxi(1, months))
	return maxi(0, target - stock)


# 阶梯折扣会使跨档后的总价反而更低，先找可负担的最高档，再在档内二分。
static func _affordable_agency_qty(state: GameState, ag: Dictionary, qty: int, budget: int, bp: Dictionary) -> int:
	var high := qty
	var low := 0
	for threshold in [int(bp["ag_large"]), int(bp["ag_small"])]:
		if high >= threshold:
			if agency_restock_cost(state, ag, threshold) <= budget:
				low = threshold
				break
			high = threshold - 1
	while high > low:
		var mid := (high + low + 1) >> 1
		if agency_restock_cost(state, ag, mid) <= budget:
			low = mid
		else:
			high = mid - 1
	return low


static func agency_restock_closed(state: GameState, data: DataLoader, ag: Dictionary) -> bool:
	if bool(ag.get("retired", false)):
		return true
	if data == null or bool(ag.get("is_rival_agency", false)):
		return false
	var entry: Dictionary = data.catalog_by_pid.get(int(ag.get("pid", -1)), {})
	return is_catalog_retired(state, int(entry.get("retire_month", 9999)))


# 没货时销量会被库存截断，沿用最近一次有货时的需求。没有记录的空架先小批试销。
static func _monthly_demand(product: Dictionary, base: int) -> int:
	var sold := int(product.get("last_month_sold", 0))
	if int(product.get("stock", 0)) > 0:
		return sold
	return maxi(sold, int(product.get("in_stock_demand", maxi(1, ceili(base / 5.0)))))


static func _agency_sale_window(state: GameState, data: DataLoader, ag: Dictionary) -> int:
	var limit := maxi(0, int(ag.get("months_left", 0))) if bool(ag.get("no_renew", false)) else 9999
	if data == null or bool(ag.get("is_rival_agency", false)):
		return limit
	var entry: Dictionary = data.catalog_by_pid.get(int(ag.get("pid", -1)), {})
	var end := int(entry.get("retire_month", 9999))
	return limit if state.endless_mode and end >= 516 else mini(limit, maxi(0, end - state.turn_index))


static func _order_needs(state: GameState, managed: Dictionary) -> Dictionary:
	var needs := {}
	if not state.auto_orders_active() or not state.protect_retail:
		return needs
	for order in state.pending_orders:
		var key := String(order.get("product_key", ""))
		if not managed.has(key):
			continue
		var preview := order_fulfill_preview(state, order)
		if preview.valid and not preview.retired_block and preview.true_profit > 0:
			needs[key] = int(needs.get(key, 0)) + int(order.qty)
	return needs


static func bulk_restock_plan(state: GameState, automatic: bool = false, data: DataLoader = null, delegated_budget: int = -1, pre_step_age: bool = false) -> Dictionary:
	var items: Array = []
	var total_cost := 0
	var managed: Dictionary = auto_ops_coverage(state)["keys"] if automatic else {}
	var orders := _order_needs(state, managed) if automatic else {}
	var available_cash := maxi(0, state.cash - _auto_ops_safe_reserve(state, data)) if automatic else 0
	var budget := mini(available_cash, delegated_budget) if delegated_budget >= 0 else available_cash
	var has_fac := EstateSim.total_factory_capacity(state) > 0
	var out_lim := OperationsSim.outsource_limits(state)
	var capacity := FactorySim.available_capacity(state) if has_fac else maxi(0, int(out_lim["monthly_cap"]) - state.outsource_used_this_month)
	var bp := restock_batch_profile(state)
	var own_base := _clean_batch_qty(40.0 * float(bp.scale), 30)
	var retiring_cats := {}
	for ap in state.active_projects:
		if bool(ap.get("retire_predecessor", false)) and float(ap.get("progress", 0.0)) >= 85.0:
			retiring_cats[int(ap.get("category_id", -1))] = true
	var pending := []
	var skipped_cap := 0
	var status := {}
	for product in state.own_products + state.agencies:
		if automatic and delegated_budget >= 0 and int(product.get("flash_sale_months", 0)) > 0:
			continue
		var agency: bool = product.has("pid")
		if agency:
			if agency_restock_closed(state, data, product):
				continue
		elif not product.has("id") or bool(product.get("obsolete", false)) or retiring_cats.has(int(product.get("category_id", -1))):
			continue
		elif pre_step_age and int(product.get("age_months", 0)) + 1 >= OperationsSim.product_obsolete_age(OperationsSim.product_max_life(product, state.year)):
			continue
		var kind := "ag" if agency else "own"
		var id := int(product["pid" if agency else "id"])
		var key := "%s:%d" % [kind, id]
		var stock := int(product.get("stock", 0))
		var base := int(bp.ag_small) if agency else own_base
		var demand := _monthly_demand(product, base)
		var prod_ad_t: int = clampi(int(product.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
		var cur_store_cap_r: int = EstateSim.total_store_capacity(state)
		var cap_expanded_after_ov: bool = state.last_store_overflow_pct > 0 and state.last_store_cap > 0 and cur_store_cap_r > state.last_store_cap
		if prod_ad_t > 0 or state.company_ad_tier > 0 or cap_expanded_after_ov:
			var ad_m_r: float = float((AD_TIERS[prod_ad_t] as Dictionary)["boost"]) * (1.0 + float(company_ad_info(state, state.company_ad_tier).get("sales_bonus", 0.0)))
			var cap_rel_m: float = clampf(float(cur_store_cap_r) / float(maxi(1, state.last_store_cap)), 1.0, 2.2) if cap_expanded_after_ov else 1.0
			demand = maxi(demand, ceili(float(maxi(demand, ceili(float(base) * 0.35))) * ad_m_r * cap_rel_m))
		var months := 3
		if agency:
			months = mini(3, _agency_sale_window(state, data, product))
			if not state.auto_renew_active() or not managed.has(key):
				months = mini(months, int(product.get("months_left", 12)))
		var booked := int(orders.get(key, 0))
		var need := _restock_need(stock - booked, demand, base, months)
		if need <= 0:
			continue
		if automatic and not managed.has(key):
			skipped_cap += 1
			status[key] = "超出托管上限，可在商品详情设为优先托管"
			continue
		var hardware := not agency and String(product.get("kind", "software")) == "hardware"
		if hardware and not has_fac:
			need = mini(need, int(out_lim.batch_cap))
		pending.append({"kind": kind, "id": id, "key": key, "product": product, "hw": hardware,
			"minimum": clampi(demand - stock, 0, need), "target": need, "qty": 0, "cost": 0,
			"unit": 0 if agency else int(OperationsSim.restock_unit_cost(state, product).unit_cost),
			"priority": bool(product.get("managed_first", false)), "empty": stock <= 0})

	# 先满足一个月的门店需求，再补足订单与余量。两次分配合成一笔采购，折扣和产能只结算一次。
	pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.priority != b.priority: return a.priority
		if a.empty != b.empty: return a.empty
		if a.minimum != b.minimum: return a.minimum > b.minimum
		return a.key < b.key
	)
	for phase in ["minimum", "target"]:
		# 先保本月销售，再用扣除年末税款后的现金备远期库存。订单交付另按原有预算处理。
		if phase == "target" and automatic:
			budget = maxi(total_cost, mini(budget, available_cash - TurnEngine.expansion_tax_reserve(state)))
		for row in pending:
			var qty := int(row[phase])
			if row.hw:
				qty = mini(qty, int(row.qty) + capacity)
			if qty <= int(row.qty):
				continue
			var available := budget - total_cost + int(row.cost)
			var cost: int
			if row.kind == "ag":
				cost = agency_restock_cost(state, row.product, qty)
				if automatic and cost > available:
					qty = _affordable_agency_qty(state, row.product, qty, available, bp)
					cost = agency_restock_cost(state, row.product, qty)
			else:
				if automatic and row.unit > 0:
					qty = mini(qty, floori(float(available) / int(row.unit)))
				cost = qty * int(row.unit)
			if qty > int(row.qty):
				if row.hw:
					capacity -= qty - int(row.qty)
				total_cost += cost - int(row.cost)
				row.qty = qty
				row.cost = cost
	for row in pending:
		if row.qty <= 0:
			status[row.key] = "本月生产额度已用完" if row.hw and capacity <= 0 else "预留运营资金后余额不足"
			continue
		status[row.key] = ""
		items.append({"kind": row.kind, "id": row.id, "name": String(row.product.get("name", "商品")), "qty": row.qty, "cost": row.cost, "is_hw": row.hw})
	return {"items": items, "count": items.size(), "total_cost": total_cost, "status": status, "skipped_cap": skipped_cap}


static func _apply_restock_plan(state: GameState, plan: Dictionary) -> Dictionary:
	var done := 0
	var spent := 0
	for item in plan["items"]:
		var res: Dictionary
		if item["kind"] == "own":
			res = OperationsSim.restock_own_product(state, int(item["id"]), int(item["qty"]))
		else:
			res = restock_agency(state, int(item["id"]), int(item["qty"]))
		if bool(res.get("ok", false)):
			done += 1
			spent += int(res.get("cost", item["cost"]))
	return {"count": done, "cost": spent}


static func execute_bulk_restock(state: GameState, data: DataLoader = null) -> Dictionary:
	var plan := bulk_restock_plan(state, false, data)
	if int(plan["count"]) == 0:
		return {"ok": false, "msg": "暂无可批量补货的商品，请检查库存与生产额度。"}
	var result := _apply_restock_plan(state, plan)
	var done := int(result["count"])
	if done <= 0:
		return {"ok": false, "msg": "现金不足以执行批量补货，请先单品补货或回笼资金。"}
	var skipped := int(plan["count"]) - done
	var note := "（另有 %d 款因现金或产能不足跳过）" % skipped if skipped > 0 else ""
	return {"ok": true, "msg": "已为 %d 款商品补货，合计投入 ¥%d。%s" % [done, int(result["cost"]), note]}


# 仅在确实有空货架时预估，避免每次刷新 HUD 都计算采购成本。
static func stockout_hints(state: GameState, data: DataLoader, include_scheduled: bool = false) -> Dictionary:
	var empty := {}
	for op in state.own_products:
		if op.has("id") and int(op.get("stock", 0)) <= 0 and not bool(op.get("obsolete", false)):
			empty["own:%d" % int(op["id"])] = true
	for ag in state.agencies:
		if ag.has("pid") and int(ag.get("stock", 0)) <= 0 and not agency_restock_closed(state, data, ag):
			empty["ag:%d" % int(ag["pid"])] = true
	var hints := {}
	if not empty.is_empty():
		var auto := state.auto_restock_active()
		var status: Dictionary = bulk_restock_plan(state, auto, data)["status"]
		for key in empty:
			if status.has(key):
				var reason := String(status[key])
				if not reason.is_empty() or not auto:
					hints[key] = reason if not reason.is_empty() else "请补货或开启自动补货"
				elif include_scheduled:
					hints[key] = ""
	return hints


static func optimize_all_prices(state: GameState, data: DataLoader = null) -> Dictionary:
	# 结合当期宏观景气周期与单品真实竞争力档位（p_tol / 渠道费率 / 成本率）批量校准最优毛利售价
	var eff_data: DataLoader = EstateSim.resolve_data(data)
	var cyc: Dictionary = EstateSim.macro_cycle_info(state.year, state.month)
	var bias: float = float(cyc.get("price_bias", 1.0))
	var own_bias: float = clampf(1.0 + (bias - 1.0) * 0.5, 0.98, 1.02)
	var changed: int = 0
	for op in state.own_products:
		if int(op.get("flash_sale_months", 0)) > 0:
			continue
		var fair_o: int = maxi(280, int(op.get("base_price", op.get("sell_price", 800))))
		var unit_c: int = int(op.get("unit_cost", 150))
		var ci_o: Dictionary = OperationsSim.own_product_competitiveness(state, eff_data, op)
		var ptol_o: float = 1.15 + float(ci_o.get("price_tol_bonus", 0.0))
		var padv_o: Dictionary = pricing_advice(op, false, ptol_o)
		var best_p: int = int(padv_o.get("best_price", fair_o))
		var target_o: int = clampi(int(round(float(best_p) * own_bias / 10.0)) * 10, unit_c + 40, maxi(unit_c + 240, int(round(float(fair_o) * 2.5))))
		var cur_o: int = int(op.get("sell_price", fair_o))
		if abs(target_o - cur_o) >= maxi(10, int(round(float(fair_o) * 0.03))):
			op["sell_price"] = target_o
			changed += 1
	for ag in state.agencies:
		if bool(ag.get("retired", false)) or int(ag.get("flash_sale_months", 0)) > 0:
			continue
		var cost_a: int = int(ag.get("cost_price", 500))
		var fair_a: int = maxi(cost_a + 40, int(ag.get("retail_price", int(round(float(cost_a) * 1.5)))))
		var max_a: int = int(ag.get("max_price", fair_a * 2))
		var target_a: int = clampi(int(round(float(fair_a) * 1.03 * bias / 10.0)) * 10, cost_a + 20, max_a)
		var cur_a: int = int(ag.get("sell_price", fair_a))
		if abs(target_a - cur_a) >= maxi(10, int(round(float(fair_a) * 0.03))):
			ag["sell_price"] = target_a
			changed += 1
	if changed <= 0:
		return {"ok": false, "msg": "没有需要校准建议价的常规在售商品。"}
	return {"ok": true, "msg": "已按「%s」行情为 %d 款在售商品应用建议价，仍可逐款手动微调。" % [String(cyc.get("label", "稳健扩张")), changed], "changed": changed}


static func fulfill_all_ready_orders(state: GameState) -> Dictionary:
	var ready_ids: Array = []
	for od in state.pending_orders:
		var pv: Dictionary = order_fulfill_preview(state, od)
		if int(pv.get("deficit", 1)) == 0:
			ready_ids.append(int(od.get("id", -1)))
	if ready_ids.is_empty():
		return {"ok": false, "msg": "当前暂无现货充足的可交付订单，请先补货或使用单笔「补齐并交付」。"}
	var done_n: int = 0
	var total_rev: int = 0
	for oid in ready_ids:
		var res: Dictionary = fulfill_order(state, int(oid))
		if bool(res.get("ok", false)):
			done_n += 1
			total_rev += int(res.get("revenue", 0))
	if done_n <= 0:
		return {"ok": false, "msg": "当前库存不足以连续交付多笔同品订单，请补货后再交付。"}
	return {"ok": true, "msg": "一键交付 %d 笔现货大单，合计回款 ¥%d！" % [done_n, total_rev], "count": done_n, "revenue": total_rev}


static func _auto_ops_safe_reserve(state: GameState, data: DataLoader = null) -> int:
	var monthly_fixed: int = TurnEngine.estimate_monthly_fixed_cost(state, data)
	return maxi(int(round(25000.0 * EstateSim.era_ops_mult(state.year))), int(round(float(monthly_fixed) * 1.5)))


static func toggle_managed_priority(state: GameState, product: Dictionary) -> Dictionary:
	if bool(product.get("managed_first", false)):
		product.erase("managed_first")
		return {"ok": true, "msg": "已取消优先托管，按销量自动安排。"}
	var cov := auto_ops_coverage(state)
	if int(cov.priority_count) >= int(cov.cap):
		return {"ok": false, "msg": "托管名额均已指定。请先取消另一款的优先托管，或增招管理部员工。"}
	product["managed_first"] = true
	return {"ok": true, "msg": "已优先托管「%s」，即使断货也会保留名额。" % product.get("name", "商品")}


static func auto_ops_coverage(state: GameState) -> Dictionary:
	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var cap: int = int(mgmt_b.get("auto_ops_cap", 3))
	var mgmt_cnt: int = int(mgmt_b.get("count", 0))
	var active: Array = []
	for op in state.own_products:
		if bool(op.get("obsolete", false)):
			continue
		active.append({
			"key": "own:%d" % int(op.get("id", -1)),
			"priority": bool(op.get("managed_first", false)),
			"sold": int(op.get("last_month_sold", 0)),
			"is_own": 1,
			"price": int(op.get("sell_price", 0)),
		})
	for ag in state.agencies:
		if bool(ag.get("retired", false)):
			continue
		active.append({
			"key": "ag:%d" % int(ag.get("pid", -1)),
			"priority": bool(ag.get("managed_first", false)),
			"sold": int(ag.get("last_month_sold", 0)),
			"is_own": 0,
			"price": int(ag.get("sell_price", 0)),
		})
	active.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.priority != b.priority:
			return a.priority
		if int(a["sold"]) != int(b["sold"]):
			return int(a["sold"]) > int(b["sold"])
		if int(a["is_own"]) != int(b["is_own"]):
			return int(a["is_own"]) > int(b["is_own"])
		return int(a["price"]) > int(b["price"])
	)
	var managed_keys: Dictionary = {}
	var priority_count := 0
	var take_n: int = mini(cap, active.size())
	for i in range(take_n):
		managed_keys[String(active[i]["key"])] = true
		if active[i].priority:
			priority_count += 1
	return {
		"keys": managed_keys,
		"priority_count": priority_count,
		"cap": cap,
		"mgmt_count": mgmt_cnt,
		"total_active": active.size(),
		"managed_count": take_n,
		"overflow": maxi(0, active.size() - cap),
	}


static func _run_auto_restock_if_enabled(state: GameState, events: Array, data: DataLoader = null) -> void:
	if not state.auto_restock_active():
		return
	var plan := bulk_restock_plan(state, true, data, -1, true)
	var result := _apply_restock_plan(state, plan)
	var done_cnt := int(result["count"])
	var spent := int(result["cost"])
	if done_cnt > 0:
		var skipped := int(plan["skipped_cap"])
		var cap_note := "另有 %d 款超出托管上限。" % skipped if skipped > 0 else ""
		events.append({
			"type": "auto_restock",
			"room": "sales",
			"title": "自动补货执行",
			"count": done_cnt,
			"cost": spent,
			"amount": -spent,
			"text": "已为 %d 款商品自动补货，投入 ¥%d，已预留运营资金。%s" % [done_cnt, spent, cap_note],
		})


static func retail_hold_qty(state: GameState, key: String) -> int:
	if not state.protect_retail or not state.auto_orders_active():
		return 0
	var product := _find_product_by_key(state, key)
	if product.is_empty() or bool(product.get("retired", false)) or bool(product.get("obsolete", false)):
		return 0
	var bp := restock_batch_profile(state)
	var base := int(bp.ag_small) if key.begins_with("ag:") else _clean_batch_qty(40.0 * float(bp.scale), 30)
	return maxi(1, _monthly_demand(product, base))


static func _run_auto_orders_if_enabled(state: GameState, events: Array, data: DataLoader = null) -> void:
	if not state.auto_orders_active() or state.pending_orders.is_empty():
		return
	var cov: Dictionary = auto_ops_coverage(state)
	var managed_keys: Dictionary = cov["keys"]
	var safe_reserve: int = _auto_ops_safe_reserve(state, data)
	var queue: Array = state.pending_orders.duplicate()
	queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ea: int = int(a.get("expires_in", 9))
		var eb: int = int(b.get("expires_in", 9))
		if ea != eb:
			return ea < eb
		return int(a.get("qty", 0)) * int(a.get("unit_price", 0)) > int(b.get("qty", 0)) * int(b.get("unit_price", 0))
	)
	var done_n: int = 0
	var total_rev: int = 0
	var total_net: int = 0
	var total_cloud: int = 0
	var skipped_cap: int = 0
	for od in queue:
		var oid: int = int(od.get("id", -1))
		var pkey: String = String(od.get("product_key", ""))
		if not managed_keys.has(pkey):
			skipped_cap += 1
			continue
		var pv: Dictionary = order_fulfill_preview(state, od)
		if not bool(pv.get("valid", false)):
			continue
		var deficit: int = int(pv.get("deficit", 0))
		var true_profit: int = int(pv.get("true_profit", pv.get("net_gain", 0)))
		if true_profit <= 0:
			continue
		var hold := retail_hold_qty(state, pkey)
		if hold > 0 and int(pv.stock) - int(od.qty) < hold:
			continue
		if deficit > 0 and (pv.retired_block or state.cash - int(pv.restock_cost) < safe_reserve):
			continue
		var result := fulfill_order(state, oid) if deficit == 0 else restock_and_fulfill_order(state, oid)
		if result.ok:
			done_n += 1
			total_rev += int(result.revenue)
			total_net += int(result.net_gain)
			total_cloud += int(result.cloud_cost)
	if done_n > 0:
		var costs: Array[String] = []
		var total_restock_cost := total_rev - total_net - total_cloud
		if total_restock_cost > 0:
			costs.append("补货垫付 %s" % ThemeFactory.fmt_compact_money(total_restock_cost))
		if total_cloud > 0:
			costs.append("云成本 %s" % ThemeFactory.fmt_compact_money(total_cloud))
		var cost_note := "（%s，净入账 %s）" % ["，".join(costs), ThemeFactory.fmt_compact_money(total_net)] if not costs.is_empty() else ""
		var cap_note: String = "（另有 %d 笔订单因对应货品超出管理部托管上限需手动交付）" % skipped_cap if skipped_cap > 0 else ""
		events.append({
			"type": "auto_orders",
			"room": "sales",
			"title": "托管自动交付订单",
			"amount": total_net,
			"count": done_n,
			"revenue": total_rev,
			"text": "供销托管本月自动交付 %d 笔客户订单，回款 %s%s。%s" % [done_n, ThemeFactory.fmt_compact_money(total_rev), cost_note, cap_note],
		})


static func auto_restock_exceptions(state: GameState, data: DataLoader) -> Array:
	# P2-1 / v2.9：保留日常零干扰托管，仅在会改变玩家计划的例外时给出原因与可选动作提示
	var alerts: Array = []
	if state == null:
		return alerts
	# 例外 1：已开启托管补货且当前无在研项目，但下月预计补货将挤占即将立项的研发预算
	if state.auto_restock_active() and state.active_projects.is_empty() and data != null and ProgressionSim.is_unlocked(state, "research"):
		var plan: Dictionary = bulk_restock_plan(state, true, data)
		var plan_cost: int = int(plan.get("total_cost", 0))
		var plan_cnt: int = (plan.get("items", []) as Array).size()
		if plan_cost > 0 and plan_cnt > 0:
			var avail_cats: Array = OperationsSim.rd_open_categories(state, data)
			var min_rd_cost: int = -1
			var min_rd_name: String = ""
			for cat in avail_cats:
				var c_est: int = OperationsSim.estimate_project_cost(state, data, int(cat["id"]), 1, 1)
				if min_rd_cost < 0 or c_est < min_rd_cost:
					min_rd_cost = c_est
					min_rd_name = String(cat.get("name", "新品"))
			if min_rd_cost > 0 and state.cash >= min_rd_cost and (state.cash - plan_cost) < min_rd_cost:
				alerts.append({
					"kind": "rd_budget_conflict",
					"title": "托管补货可能推迟研发立项",
					"text": "下月托管补货预计投入 %s（覆盖 %d 款低库存货品），现金将降至 %s，低于【%s】标准立项预算 %s；若暂不补货则可能断货减收。" % [
						ThemeFactory.fmt_compact_money(plan_cost),
						plan_cnt,
						ThemeFactory.fmt_compact_money(state.cash - plan_cost),
						min_rd_name,
						ThemeFactory.fmt_compact_money(min_rd_cost),
					],
					"plan_cost": plan_cost,
					"rd_cost": min_rd_cost,
				})
	# 例外 2：代理合同临近到期（未开自动续约）或产品即将停产退潮，但仍有较大积货面临 5 折折价回收风险
	for ag in state.agencies:
		var stk: int = maxi(0, int(ag.get("stock", 0)))
		if stk <= 0:
			continue
		var ml: int = int(ag.get("months_left", 12))
		var is_ret: bool = bool(ag.get("retired", false))
		var ret_left: int = 999
		if not bool(ag.get("is_rival_agency", false)) and data != null and data.catalog_by_pid.has(int(ag.get("pid", -1))):
			var bp_c: Dictionary = data.catalog_by_pid[int(ag.get("pid", -1))]
			var retire_m: int = int(bp_c.get("retire_month", 9999))
			# 与 is_catalog_retired 同口径：无尽模式下的常青现代货架（retire_month >= 516）不退市，不报「停产退市」积货
			ret_left = 999 if (state.endless_mode and retire_m >= 516) else (retire_m - state.turn_index)
		var near_end: bool = is_ret or ret_left <= 3 or bool(ag.get("no_renew", false)) or (ml <= 2 and not state.auto_renew_active())
		var slow_bar: int = maxi(25, int(ag.get("last_month_sold", 0)) * 2)
		if near_end and stk >= slow_bar:
			var rem_m: int = mini(ml, maxi(1, ret_left)) if not is_ret else maxi(1, ml)
			var stk_val: int = GameState.item_stock_cost(ag, true)
			alerts.append({
				"kind": "expiring_overstock",
				"pid": int(ag.get("pid", -1)),
				"name": String(ag.get("name", "代理货品")),
				"title": "临期积货预警",
				"text": "【%s】仅剩约 %d 个月%s，现有 %d 台（库存成本 %s）。提前清仓和到期回收均按进价的 65%%，每台 ¥%d，当前可回收 %s。" % [
					String(ag.get("name", "代理货品")),
					rem_m,
					"停产退市" if (is_ret or ret_left <= 3) else "合同期满",
					stk,
					ThemeFactory.fmt_compact_money(stk_val),
					agency_salvage_unit(ag),
					ThemeFactory.fmt_money(stk * agency_salvage_unit(ag)),
				],
			})
	# 例外 3：在售商品数超出管理部托管上限，提示增招管理部员工或手动照看超出货品
	if state.auto_restock_active():
		var cov_ex: Dictionary = auto_ops_coverage(state)
		var ov_n: int = int(cov_ex.get("overflow", 0))
		if ov_n > 0:
			var cap_n: int = int(cov_ex.get("cap", 3))
			var tot_n: int = int(cov_ex.get("total_active", 0))
			var mc_n: int = int(cov_ex.get("mgmt_count", 0))
			alerts.append({
				"kind": "auto_ops_cap_exceeded",
				"title": "托管规模超出管理部上限",
				"text": "在售 %d 款，管理部上限 %d 款（管理部 %d 人）。已托管 %d 款，其余 %d 款需手动维护。可在商品详情指定优先托管。" % [
					tot_n, cap_n, mc_n, cap_n, ov_n
				],
				"cap": cap_n,
				"total_active": tot_n,
				"overflow": ov_n,
			})
	return alerts


static func available_catalog(state: GameState, data: DataLoader) -> Array:
	var signed: Dictionary = {}
	for ag in state.agencies:
		signed[int(ag.get("pid", -1))] = true
	var out: Array = []
	var early_m_cat: int = int(state.founder_talent().get("early_overseas_years", 0)) * 12
	for p in data.catalog_products:
		var rel: int = int(p.get("release_month", 0))
		var eff_rel: int = maxi(0, rel - early_m_cat)
		var ret: int = int(p.get("retire_month", 48))
		# 严格按上市时间逐步释放，到达淘汰时间立刻下架；2026+ 无尽模式下常青现代货架（ret >= 516）保持持续供应
		var endless_evergreen: bool = state.endless_mode and state.turn_index >= 516 and ret >= 516
		if eff_rel <= state.turn_index and not is_catalog_retired(state, ret):
			var copy: Dictionary = p.duplicate(true)
			copy["is_signed"] = signed.has(int(p.get("pid", -1)))
			copy["months_to_retire"] = maxi(24, ret - state.turn_index) if endless_evergreen else (ret - state.turn_index)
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


const RIVAL_AGENCY_PID_BASE: int = 100000


static func rival_product_agency_pid(rival_prod_id: int) -> int:
	return RIVAL_AGENCY_PID_BASE + rival_prod_id


static func _find_rival_by_id(state: GameState, rival_id: int) -> Dictionary:
	for r in state.rivals:
		if int(r.get("id", -1)) == rival_id:
			return r
	return {}


static func _find_rival_product(state: GameState, rival_prod_id: int) -> Dictionary:
	for rp in state.rival_products:
		if int(rp.get("id", -1)) == rival_prod_id:
			return rp
	return {}


static func rival_product_terms(state: GameState, data: DataLoader, rp: Dictionary) -> Dictionary:
	var rpid: int = int(rp.get("id", -1))
	var rid: int = int(rp.get("rival_id", -1))
	var rv: Dictionary = _find_rival_by_id(state, rid)
	var rel: int = int(rv.get("relation", 0))
	var retail_p: int = maxi(260, int(rp.get("price", 800)))
	var qual: int = clampi(int(rp.get("quality", 60)), 35, 99)
	var cost_ratio: float = 0.62 if rel >= 25 else (0.70 if rel <= -20 else 0.66)
	var cost_p: int = maxi(120, int(round(float(retail_p) * cost_ratio / 10.0)) * 10)
	var perk: Dictionary = state.founder_talent()
	var sign_disc: float = float(perk.get("agency_sign_disc", 0.0))
	var rel_sign_mult: float = 0.80 if rel >= 25 else (1.25 if rel <= -20 else 1.0)
	var raw_sf: float = float(retail_p) * (2.6 + float(qual) / 48.0) * EstateSim.era_ops_mult(state.year)
	var sign_fee: int = maxi(2000, int(round(raw_sf * (1.0 - sign_disc) * rel_sign_mult / 500.0)) * 500)
	var init_qty: int = int(restock_batch_profile(state)["ag_init"])
	var agency_total: int = sign_fee + cost_p * init_qty

	var rel_buy_mult: float = 0.88 if rel >= 25 else (1.18 if rel <= -20 else 1.0)
	var ma_disc: float = float(perk.get("ma_disc", 0.0))
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var raw_buy: float = maxf(35000.0 * ops_m, float(retail_p) * (20.0 + float(qual) * 0.55) * ops_m)
	# 畅销品的原厂会要求补偿剩余销售期的预期毛利，单月数据最多外推十二个月。
	var remaining := clampi(33 - int(rp.get("age_months", 0)), 1, 12)
	var foregone := maxi(0, int(rp.get("monthly_sales", 0))) * retail_p * 0.42 * EstateSim.era_market_scale(state.year) * remaining
	raw_buy = maxf(raw_buy, foregone)
	var buyout_price: int = maxi(30000, int(round(raw_buy * rel_buy_mult * (1.0 - ma_disc) / 1000.0)) * 1000)

	var ag_pid: int = rival_product_agency_pid(rpid)
	var is_signed: bool = false
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == ag_pid:
			is_signed = true
			break
	return {
		"rival_prod_id": rpid,
		"rival_id": rid,
		"rival_name": String(rp.get("rival_name", "友商")),
		"relation": rel,
		"agency_pid": ag_pid,
		"is_signed": is_signed,
		"agency_blocked_hostile": rel <= -40,
		"cost_price": cost_p,
		"retail_price": retail_p,
		"sign_fee": sign_fee,
		"init_qty": init_qty,
		"agency_total": agency_total,
		"buyout_price": buyout_price,
		"cat_name": String((data.categories_by_id.get(int(rp.get("category_id", 0)), {}) as Dictionary).get("name", "科技")),
	}


static func sign_rival_product_agency(state: GameState, data: DataLoader, rival_prod_id: int, initial_qty: int = -1) -> Dictionary:
	if state.challenge_mode == "pure_rd":
		return {"ok": false, "msg": "【纯自研挑战】已开启：本局禁止代理任何外部或友商产品，请专注自主研发！"}
	var rp: Dictionary = _find_rival_product(state, rival_prod_id)
	if rp.is_empty():
		return {"ok": false, "msg": "该友商产品已下架或已被收购。"}
	var terms: Dictionary = rival_product_terms(state, data, rp)
	if bool(terms["is_signed"]):
		return {"ok": false, "msg": "您已代理【%s】，可直接前往货架进货或调价。" % String(rp.get("name", ""))}
	if bool(terms["agency_blocked_hostile"]):
		return {"ok": false, "msg": "与【%s】关系过于敌对（%d），对方拒绝授权代理；请先在【商战外交】缓和关系，或直接买断其产品版权！" % [String(terms["rival_name"]), int(terms["relation"])]}
	var max_ag: int = EstateSim.max_agency_slots(state)
	if state.agencies.size() >= max_ag:
		if max_ag >= EstateSim.AGENCY_SLOT_CAP:
			return {"ok": false, "msg": "当前卖场代理柜位已达全司上限（%d/%d），请先回【我的在售货架】清仓或等旧约到期腾位！" % [state.agencies.size(), max_ag]}
		return {"ok": false, "msg": "当前卖场代理柜位已满（%d/%d），请先升级展厅/扩建卖场或清仓腾位！" % [state.agencies.size(), max_ag]}
	var qty: int = maxi(10, initial_qty if initial_qty > 0 else int(terms["init_qty"]))
	var sign_fee: int = int(terms["sign_fee"])
	var cost_p: int = int(terms["cost_price"])
	var retail_p: int = int(terms["retail_price"])
	var total_cost: int = sign_fee + cost_p * qty
	if state.cash < total_cost:
		return {"ok": false, "msg": "签约代理【%s】需授权费 ¥%d + 首进 %d 台共 ¥%d，现金不足。" % [String(rp["name"]), sign_fee, qty, total_cost]}
	state.cash -= total_cost
	state.record_ledger("operating_expense", sign_fee)
	state.record_ledger("inventory_purchase", cost_p * qty)
	var rv: Dictionary = _find_rival_by_id(state, int(terms["rival_id"]))
	if not rv.is_empty():
		rv["relation"] = clampi(int(rv.get("relation", 0)) + 4, -100, 100)
		rv["cash"] = mini(RivalAiSim.CASH_LIMIT, int(rv.get("cash", 200000)) + int(round(float(total_cost) * 0.55)))
	var ag_rec: Dictionary = {
		"pid": int(terms["agency_pid"]),
		"is_rival_agency": true,
		"rival_prod_id": rival_prod_id,
		"rival_id": int(terms["rival_id"]),
		"sign_fee": sign_fee,
		"name": String(rp.get("name", "友商产品")),
		"vendor": String(terms["rival_name"]),
		"category_id": int(rp.get("category_id", 0)),
		"cost_price": cost_p,
		"wholesale_price": int(round(float(cost_p) * 1.25)),
		"retail_price": retail_p,
		"sell_price": retail_p,
		"max_price": int(round(float(retail_p) * 1.45)),
		"stock": qty,
		"stock_cost": cost_p * qty,
		"quality": int(rp.get("quality", 60)),
		"months_left": 12,
		"total_sold": 0,
		"total_revenue": 0,
		"awareness": 54.0,
	}
	state.agencies.append(ag_rec)
	state.add_reputation(1)
	return {
		"ok": true,
		"msg": "成功签约代理【%s · %s】并首进 %d 台（支出 ¥%d，与对方关系 +4）！" % [String(terms["rival_name"]), String(ag_rec["name"]), qty, total_cost],
		"agency": ag_rec,
	}


static func acquire_rival_product(state: GameState, data: DataLoader, rival_prod_id: int) -> Dictionary:
	var target_idx: int = -1
	for i in range(state.rival_products.size()):
		if int((state.rival_products[i] as Dictionary).get("id", -1)) == rival_prod_id:
			target_idx = i
			break
	if target_idx < 0:
		return {"ok": false, "msg": "该友商产品已下架或已被收购。"}
	var rp: Dictionary = state.rival_products[target_idx] as Dictionary
	var terms: Dictionary = rival_product_terms(state, data, rp)
	var buyout_price: int = int(terms["buyout_price"])
	if state.cash < buyout_price:
		return {"ok": false, "msg": "买断收购【%s】产品版权需 ¥%d，现金不足。" % [String(rp.get("name", "")), buyout_price]}

	state.cash -= buyout_price
	# 买断友商产品版权是资本性支出（换取可长期销售的产品资产），归投资流出
	state.record_ledger("investing_out", buyout_price)
	var rv: Dictionary = _find_rival_by_id(state, int(terms["rival_id"]))
	if not rv.is_empty():
		rv["cash"] = mini(RivalAiSim.CASH_LIMIT, int(rv.get("cash", 200000)) + int(round(float(buyout_price) * 0.70)))
	state.rival_products.remove_at(target_idx)

	# 若我方此前正在代理该产品，平滑并入余货并腾出代理柜位
	var carried_stock: int = 0
	var carried_stock_cost: int = 0
	var ag_pid: int = int(terms["agency_pid"])
	for ai in range(state.agencies.size() - 1, -1, -1):
		var ag_it: Dictionary = state.agencies[ai] as Dictionary
		if int(ag_it.get("pid", -1)) == ag_pid:
			carried_stock += maxi(0, int(ag_it.get("stock", 0)))
			carried_stock_cost += GameState.item_stock_cost(ag_it, true)
			state.agencies.remove_at(ai)
			var pkey_old: String = "ag:%d" % ag_pid
			var kept_od: Array = []
			for od in state.pending_orders:
				if String(od.get("product_key", "")) != pkey_old:
					kept_od.append(od)
			state.pending_orders = kept_od

	var cat_id: int = int(rp.get("category_id", 0))
	var cat: Dictionary = data.categories_by_id.get(cat_id, {})
	var kind: String = String(cat.get("kind", "software"))
	var dims: Array = cat.get("dims", [])
	var dim_names: Array = []
	for di in range(3):
		dim_names.append(String(dims[di].get("name", "指标%d" % (di + 1))) if di < dims.size() else "指标%d" % (di + 1))
	var qual: int = clampi(int(rp.get("quality", 65)), 40, 96)
	var dim_scores: Array = [clampi(qual - 1, 38, 98), qual, clampi(qual + 1, 38, 98)]
	var sell_p: int = maxi(280, int(rp.get("price", 800)))
	var unit_c: int = maxi(70, int(round(float(sell_p) * float(cat.get("unit_cost_ratio", 0.24)))))
	# 买断品只推进版本号连续性，不得推进 category_max_version：
	# 否则下一款自研品会被判定为「已有正式上市前代」，白拿起步进度、换机潮与品质保底。
	var next_ver: int = maxi(1, int(state.category_max_version.get(str(cat_id), 0)) + 1)
	var rv_nm: String = String(terms["rival_name"])
	var owned_prod: Dictionary = {
		"id": state.next_product_id,
		"name": String(rp.get("name", "收购科技新品")),
		"category_id": cat_id,
		"category_name": String(cat.get("name", "科技")),
		"kind": kind,
		"version": next_ver,
		"acquired_from_rival": true,
		"dim_names": dim_names,
		"dim_scores": dim_scores,
		"weighted_score": qual,
		"unit_cost": unit_c,
		"base_price": sell_p,
		"sell_price": sell_p,
		"stock": 45 + carried_stock,
		"stock_cost": 45 * unit_c + carried_stock_cost,
		"age_months": maxi(0, int(rp.get("age_months", 0))),
		"launch_year": state.year,
		"total_sold": 0,
		"total_revenue": 0,
		"awareness": 66.0,
		"ad_tier": 0,
		"protection_level": 0,
		"sales_channel": 0,
		"bug_risk": 4,
		"early_shipped": false,
		"acquired_from": rv_nm,
		"lead_name": "%s原研团队" % rv_nm.left(4),
		"focus_trait": "版权买断整合",
		"media_rating": "中关村版权收购特评",
		"media_review": "斥资 %s 成功买断原【%s】核心产品版权并纳入自主产品线，现可自主定价、量产、发补丁并研发下一代升级版！" % [ThemeFactory.fmt_compact_money(buyout_price), rv_nm],
	}
	state.next_product_id += 1
	state.own_products.append(owned_prod)
	# 买断版权 ≠ 自主研发：产品带 acquired_from_rival 标记，不计入自研/精品计数。
	state.add_reputation(2)
	state.add_chronicle("产品收购", "斥资 %s 收购【%s】旗下产品【%s】（%d分），纳入自主产品线！" % [ThemeFactory.fmt_compact_money(buyout_price), rv_nm, String(owned_prod["name"]), qual])
	return {
		"ok": true,
		"msg": "成功斥资 ¥%d 买断收购【%s · %s】（%d分），已转入我方自研产品线（库存 %d 套）！" % [buyout_price, rv_nm, String(owned_prod["name"]), qual, int(owned_prod["stock"])],
		"product": owned_prod,
		"acquired_product": true,
		"buyout_price": buyout_price,
	}


static func sign_agency(state: GameState, data: DataLoader, pid: int, initial_qty: int = 25) -> Dictionary:
	if state.challenge_mode == "pure_rd":
		return {"ok": false, "msg": "【纯自研挑战】已开启：本局禁止签约外部代理，请专注自主研发！"}
	if not data.catalog_by_pid.has(pid):
		return {"ok": false, "msg": "货架中不存在该商品。"}
	var p: Dictionary = data.catalog_by_pid[pid]
	var rel: int = int(p.get("release_month", 0))
	var eff_rel: int = maxi(0, rel - int(state.founder_talent().get("early_overseas_years", 0)) * 12)
	var ret: int = int(p.get("retire_month", 48))
	if state.turn_index < eff_rel:
		return {"ok": false, "msg": "【%s】尚未到上市年代（预计 %d年%02d月发布）。" % [String(p.get("name", "")), 1984 + (rel / 12), (rel % 12) + 1]}
	if is_catalog_retired(state, ret):
		return {"ok": false, "msg": "【%s】已随技术换代停产淘汰下架，无法新签代理。" % String(p.get("name", ""))}
	var v_name: String = String(p.get("vendor", ""))
	if int(state.vendor_block_until.get(v_name, 0)) > state.turn_index:
		return {"ok": false, "msg": "原厂【%s】处于自立门户后的 24 个月禁签期内，暂无法签约其代理产品。" % v_name}
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			return {"ok": false, "msg": "您已代理该产品，可直接进货或调价。"}
	var max_ag: int = EstateSim.max_agency_slots(state)
	if state.agencies.size() >= max_ag:
		if max_ag >= EstateSim.AGENCY_SLOT_CAP:
			return {"ok": false, "msg": "当前卖场代理柜位已达全司上限（%d/%d），请先回【我的在售货架】清仓或等旧约到期腾位！" % [state.agencies.size(), max_ag]}
		return {"ok": false, "msg": "当前卖场代理柜位已满（%d/%d），可一键升级【销售展厅设施】(+3/级，最高Lv.6共+18)、扩建【专卖卖场】(+2/级) / 【总部】(+1/级)，或先在货架清仓腾位！" % [state.agencies.size(), max_ag]}
	var sign_fee: int = effective_sign_fee(state, p)
	var cost_price: int = int(p.get("cost_price", 600))
	var qty: int = maxi(10, initial_qty)
	var total_cost: int = sign_fee + cost_price * qty
	if state.cash < total_cost:
		return {"ok": false, "msg": "签约费 ¥%d + 首批 %d 台进货共需 ¥%d，现金不足。" % [sign_fee, qty, total_cost]}
	state.cash -= total_cost
	state.record_ledger("operating_expense", sign_fee)
	state.record_ledger("inventory_purchase", cost_price * qty)
	var ag_rec: Dictionary = {
		"pid": pid,
		"sign_fee": sign_fee,
		"name": String(p.get("name", "代理产品")),
		"vendor": String(p.get("vendor", "")),
		"category_id": int(p.get("category_id", 0)),
		"cost_price": cost_price,
		"wholesale_price": int(p.get("wholesale_price", int(round(cost_price * 1.3)))),
		"retail_price": int(p.get("retail_price", int(round(cost_price * 1.5)))),
		"sell_price": int(p.get("retail_price", int(round(cost_price * 1.5)))),
		"max_price": int(p.get("max_price", cost_price * 2)),
		"stock": qty,
		"stock_cost": cost_price * qty,
		"quality": int(p.get("quality", 25)),
		"months_left": 12,
		"total_sold": 0,
		"total_revenue": 0,
		"awareness": 49.0,
	}
	state.agencies.append(ag_rec)
	var ag_rep_k: String = "ag_rep_%d" % pid
	if not bool(state.story_flags.get(ag_rep_k, false)):
		state.story_flags[ag_rep_k] = true
		state.add_reputation(1)
	state.record_decision("sign_agency", String(ag_rec["name"]), "签约新品代理", {"pid": pid, "cost": total_cost})
	return {"ok": true, "msg": "签约代理【%s】并进货 %d 台（总计支出 ¥%d）。" % [String(ag_rec["name"]), qty, total_cost], "agency": ag_rec}


static func agency_rebate(state: GameState, ag: Dictionary) -> float:
	return float(agency_tier_info(ag).restock_disc) + (0.05 if bool(ag.get("exclusive", false)) else 0.0) + 0.01 * AgencyCareer.tier(state)


static func agency_restock_cost(state: GameState, ag: Dictionary, qty: int) -> int:
	var unit_c: int = int(ag.get("cost_price", 500))
	var bp_r: Dictionary = restock_batch_profile(state)
	var disc: float = 0.88 if qty >= int(bp_r["ag_large"]) else (0.94 if qty >= int(bp_r["ag_small"]) else 1.0)
	var perk_r_disc: float = float(state.founder_talent().get("agency_restock_disc", 0.0))
	var tier_r_disc: float = agency_rebate(state, ag)
	return int(round(float(unit_c * qty) * disc * (1.0 - perk_r_disc) * (1.0 - tier_r_disc)))


static func restock_agency(state: GameState, pid: int, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "进货数量必须大于 0。"}
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			if bool(ag.get("retired", false)):
				return {"ok": false, "msg": "【%s】已停产进入清仓期，厂商不再供货，请改签新一代产品。" % String(ag.get("name", ""))}
			var tier_info: Dictionary = agency_tier_info(ag)
			var tier_r_disc: float = agency_rebate(state, ag)
			var total_c: int = agency_restock_cost(state, ag, qty)
			if state.cash < total_c:
				return {"ok": false, "msg": "进货 %d 台需 ¥%d，当前现金不足。" % [qty, total_c]}
			state.cash -= total_c
			GameState.add_stock_with_cost(ag, true, qty, total_c)
			state.record_ledger("inventory_purchase", total_c)
			var tier_note: String = "（%s返点 -%d%%）" % [String(tier_info["label"]), int(round(tier_r_disc * 100.0))] if tier_r_disc > 0.0 else ""
			return {"ok": true, "msg": "【%s】补货 %d 台（实付 ¥%d%s），当前库存 %d。" % [String(ag["name"]), qty, total_c, tier_note, int(ag["stock"])], "cost": total_c}
	return {"ok": false, "msg": "尚未代理该产品。"}


static func set_agency_price(state: GameState, pid: int, new_price: int) -> Dictionary:
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			var lo: int = int(ag.get("cost_price", 500)) + 20
			var hi: int = int(ag.get("max_price", lo * 2))
			var old_p: int = int(ag.get("sell_price", lo))
			var clamped: int = clampi(new_price, lo, hi)
			ag["sell_price"] = clamped
			var note: String = ""
			if clamped > old_p and int(ag.get("flash_sale_months", 0)) > 0:
				ag["flash_sale_months"] = 0
				finish_flash_sale(ag)
				note = "（已提价，原限时促销自动结束）"
			return {"ok": true, "msg": "【%s】零售价已调整为 ¥%d%s。" % [String(ag["name"]), clamped, note]}
	return {"ok": false, "msg": "未找到该代理产品。"}


static func catalog_trend_tag(state: GameState, data: DataLoader, p: Dictionary) -> Dictionary:
	if bool(p.get("is_rival_agency", false)):
		if bool(p.get("retired", false)):
			return {"code": "clearance", "label": "友商停产清仓", "color": "#C95246"}
		return {"code": "steady", "label": "友商授权代理", "color": "#0F766E"}
	var pid: int = int(p.get("pid", -1))
	var src: Dictionary = p
	if not p.has("release_month") and data != null and data.catalog_by_pid.has(pid):
		src = data.catalog_by_pid[pid]
	var rel: int = int(src.get("release_month", 0))
	var ret: int = int(src.get("retire_month", 9999))
	if is_catalog_retired(state, ret) or bool(p.get("retired", false)):
		return {"code": "clearance", "label": "▪ 清仓期", "color": "#C95246"}
	if (ret - state.turn_index) <= 6:
		return {"code": "fading", "label": "临近退潮", "color": "#C98528"}
	var cat_info: Dictionary = category_market_info(state, data, int(src.get("category_id", 0)))
	var cat_mult: float = float(cat_info.get("mult", 1.0))
	var rel_yr: int = 1984 + (rel / 12)
	# 时代风口按年代品质基准线动态抬升（1984=30 -> 2000=68 -> 2020=88），避免 1990 后全员无条件标风口
	var era_q_bar: int = clampi(30 + int(round(float(maxi(0, rel_yr - 1984)) * 1.85)), 30, 88)
	if (state.turn_index - rel) <= 12 and (cat_mult >= 1.08 or int(src.get("quality", 0)) >= era_q_bar):
		return {"code": "hotspot", "label": "时代风口", "color": "#D94A38"}
	return {"code": "steady", "label": "稳健在售", "color": "#4C7A67"}


static func _preview_next_awareness(ag: Dictionary, is_retired: bool, co_ad_aw_gain: float) -> float:
	var ad_t: int = clampi(int(ag.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
	var aw: float = float(ag.get("awareness", 49.0))
	if ad_t >= 2:
		aw = minf(100.0, aw + 14.0)
	elif ad_t == 1:
		aw = minf(82.0, aw + 7.0)
	else:
		aw = maxf(18.0, aw - 4.0)
	if co_ad_aw_gain > 0.0 and not is_retired:
		aw = minf(100.0, aw + co_ad_aw_gain)
	return snappedf(aw, 0.5)


static func _market_demand_context(state: GameState, data: DataLoader) -> Dictionary:
	if state == null:
		return {
			"store_cap": 85,
			"sales_mult": 1.0,
			"district_traffic_mult": 1.0,
			"co_ad_aw_gain": 0.0,
			"season_mult": 1.0,
			"eco_mult": 1.0,
			"suite_cat_map": {},
			"mkt_era_scale": 0.45,
			"strat_b_mkt": ProgressionSim.era_and_strategy_bonuses(null),
			"strat_vol_m": 1.0,
			"biz_bonus": 0.0,
			"fac_sales_bonus": 0.0,
		}
	var store_cap: int = EstateSim.total_store_capacity(state)
	var sales_info: Dictionary = TalentSim.room_power(state, "sales")
	var sales_count: int = int(sales_info.get("count", 0))
	var partner_sales: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "sales")) * 0.08)

	# 门店店长、连锁专卖卖场引流与销售团队 biz_skill（骨干锚定防新人稀释）+ 传奇渠道特质
	var manager_ids: Dictionary = {}
	var biz_w_sum: float = 0.0
	var biz_w_tot: float = 0.0
	var top_biz: float = 55.0
	var active_store_cnt: int = 0
	var store_extra_lvs: int = 0
	for s in state.owned_sites:
		var r_s: String = String(s.get("role", ""))
		if EstateSim.is_site_inactive(String(s.get("mode", ""))) or (r_s != "store" and r_s != "hq"):
			continue
		if r_s == "store":
			active_store_cnt += 1
			store_extra_lvs += maxi(0, int(s.get("level", 1)) - 1)
		var mgr: Dictionary = EstateSim.get_site_manager(state, s)
		if not mgr.is_empty():
			var mid: int = int(mgr.get("id", -1))
			manager_ids[mid] = true
			var m_biz: float = float(int(mgr.get("biz_skill", 60)))
			top_biz = maxf(top_biz, m_biz)
			biz_w_sum += m_biz * 2.0
			biz_w_tot += 2.0
	var leg_sales_bonus: float = 0.0
	for m in state.staff:
		if String(m.get("room", "")) == "sales":
			var mid2: int = int(m.get("id", -1))
			var s_biz: float = float(int(m.get("biz_skill", 60)))
			top_biz = maxf(top_biz, s_biz)
			if not manager_ids.has(mid2):
				biz_w_sum += s_biz
				biz_w_tot += 1.0
			var tb_s: float = float(TalentSim.legend_trait_bonus(m, "sales").get("sales_mult_bonus", 0.0))
			if tb_s > 0.0:
				leg_sales_bonus += tb_s * (1.25 if manager_ids.has(mid2) else 1.0)
	leg_sales_bonus = minf(0.20, leg_sales_bonus)
	var avg_biz: float = (biz_w_sum / biz_w_tot) if biz_w_tot > 0.0 else 55.0
	var eff_biz: float = maxf(avg_biz, top_biz * 0.65 + avg_biz * 0.35) if biz_w_tot > 0.0 else 55.0
	if sales_count >= 2 and top_biz >= 55.0:
		eff_biz = maxf(55.0, eff_biz)
	var biz_bonus: float = clampf((eff_biz - 55.0) * 0.0065, -0.06, 0.32)
	# 专卖卖场街头曝光引流：首座专卖卖场 +8%，第 2 座起每座连锁卖场 +14%，卖场扩建升级每级 +5%（上限 +56%）
	var first_store_b: float = 0.08 if active_store_cnt >= 1 else 0.0
	var store_network_bonus: float = minf(0.56, first_store_b + float(maxi(0, active_store_cnt - 1)) * 0.14 + float(store_extra_lvs) * 0.05)

	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var fac_sales_bonus: float = float(fac_b.get("sales_demand_bonus", 0.0))
	var dist_b: Dictionary = EstateSim.district_bonus_summary(state, data)
	var district_traffic_mult: float = float(dist_b.get("mall_traffic_mult", 1.0))

	# 销售团队人数平滑成长（解除原 4 人 0.30 硬墙，扩编至 10~12 人持续贡献带货）+ 品牌广告独立乘区（不被其他加成稀释）
	var co_ad_info: Dictionary = company_ad_info(state, state.company_ad_tier)
	var co_ad_sales_bonus: float = float(co_ad_info.get("sales_bonus", 0.0))
	var retail_hype_m: float = float(V38StrategySim.mandate_modifiers(state).get("retail_hype_mult", 1.0))
	var co_ad_aw_gain: float = float(co_ad_info.get("aw_gain", 0.0)) * retail_hype_m
	var headcount_bonus: float = minf(
		0.68,
		float(mini(sales_count, 3)) * 0.07
		+ float(clampi(sales_count - 3, 0, 5)) * 0.065
		+ float(maxi(0, sales_count - 8)) * 0.035
	)
	var exec_sales_bonus: float = float(TalentSim.executive_bonus_summary(state).get("sales_mult_bonus", 0.0))
	var sales_mult: float = maxf(0.55, 1.0 + state.sales_bonus + state.temp_sales_boost + state.temp_sales_penalty + store_network_bonus + partner_sales + headcount_bonus + biz_bonus + leg_sales_bonus + exec_sales_bonus + fac_sales_bonus + (float(state.reputation) / 260.0))
	sales_mult *= (1.0 + co_ad_sales_bonus) * ExecMeeting.demand_factor(state, false) * retail_hype_m

	var macro_demand_m: float = float(EstateSim.macro_cycle_info(state.year, state.month).get("demand_mult", 1.0))
	var season_mult: float = float(seasonal_demand_info(state.month).get("mult", 1.0)) * macro_demand_m
	var eco_mult: float = 1.0 + float(ecosystem_synergy_info(state).get("bonus", 0.0))
	var suite_cat_map: Dictionary = OperationsSim.active_product_suites(state).get("cat_bonus_map", {}) as Dictionary
	var mkt_era_scale: float = EstateSim.era_market_scale(state.year)
	var strat_b_mkt: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var strat_vol_m: float = float(strat_b_mkt.get("sales_vol_mult", 1.0))
	return {
		"store_cap": store_cap,
		"shelf_capacity": agency_attention_capacity(state),
		"sales_mult": sales_mult,
		"district_traffic_mult": district_traffic_mult,
		"co_ad_aw_gain": co_ad_aw_gain,
		"season_mult": season_mult,
		"eco_mult": eco_mult,
		"suite_cat_map": suite_cat_map,
		"mkt_era_scale": mkt_era_scale,
		"strat_b_mkt": strat_b_mkt,
		"strat_vol_m": strat_vol_m,
		"biz_bonus": biz_bonus,
		"fac_sales_bonus": fac_sales_bonus,
		"store_network_bonus": store_network_bonus,
		"headcount_bonus": headcount_bonus,
		"co_ad_sales_bonus": co_ad_sales_bonus,
		"active_store_cnt": active_store_cnt,
		"sales_count": sales_count,
	}


static func sales_power_breakdown(state: GameState, data: DataLoader = null) -> Dictionary:
	var ctx: Dictionary = _market_demand_context(state, data)
	var sm: float = float(ctx.get("sales_mult", 1.0)) * float(ctx.get("district_traffic_mult", 1.0))
	return {
		"total_mult": sm,
		"total_lift_pct": int(round((sm - 1.0) * 100.0)),
		"store_pct": int(round(float(ctx.get("store_network_bonus", 0.0)) * 100.0)),
		"team_pct": int(round((float(ctx.get("headcount_bonus", 0.0)) + float(ctx.get("biz_bonus", 0.0))) * 100.0)),
		"brand_ad_pct": int(round(float(ctx.get("co_ad_sales_bonus", 0.0)) * 100.0)),
		"showroom_pct": int(round(float(ctx.get("fac_sales_bonus", 0.0)) * 100.0)),
		"store_count": int(ctx.get("active_store_cnt", 0)),
		"sales_count": int(ctx.get("sales_count", 0)),
	}


# 单一真相代理需求公式：供 settle_monthly_market 结算与 estimate_catalog_economics 签约预览共同调用，消除两套公式漂移与特判补丁
static func agency_expected_monthly_units(
	state: GameState,
	data: DataLoader,
	ag: Dictionary,
	is_retired: bool = false,
	aw_val: float = -1.0,
	flash_mult: float = 1.0,
	ctx: Dictionary = {}
) -> Dictionary:
	var c: Dictionary = ctx if not ctx.is_empty() else _market_demand_context(state, data)
	var ag_cat_id: int = int(ag.get("category_id", 0))
	var retail_ref: float = maxf(1.0, float(ag.get("retail_price", int(round(float(ag.get("cost_price", 500)) * 1.5)))))
	var sell_p: int = int(ag.get("sell_price", int(retail_ref)))
	var price_ratio: float = float(sell_p) / retail_ref
	# 陡峭化高价区需求弹性：超公允价 >1.10 后二次衰减，消除无脑拉满 max_price 必胜定式（断崖顺势收割衰退期容忍度 +10%）
	var ag_p_tol: float = 1.10 + (0.10 if (state != null and data != null and _has_cliff_harvest_bonus(state, data, ag_cat_id)) else 0.0)
	var price_factor: float = clampf(1.42 - (price_ratio - 0.80) * 1.05, 0.06, 1.55)
	if price_ratio > ag_p_tol:
		price_factor = clampf(price_factor - pow(price_ratio - ag_p_tol, 1.45) * 1.85, 0.06, 1.10)
	# 价位销量阶梯：低单价软件走量，高单价 CPU/AI 卡高客单低台数
	var price_tier_vol: float = clampf(pow(1500.0 / maxf(400.0, retail_ref), 0.42), 0.42, 1.55)
	var ad_t: int = clampi(int(ag.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
	var ad_boost: float = float((AD_TIERS[ad_t] as Dictionary)["boost"])
	if state != null and ad_t > 0:
		var ad_roi_ag: float = float(OperationsSim.tech_platform_bonuses(state, "").get("ad_roi_mult", 1.0))
		ad_boost = 1.0 + (ad_boost - 1.0) * ad_roi_ag
	var erp_ag_m: float = 1.15 if (state != null and state.rd_tech_platforms.has("erp_workflow") and String(ag.get("channel_mode", "")) in ["ecom_solution", "xinchuang_sv"]) else 1.0
	var eff_aw: float = aw_val if aw_val >= 0.0 else float(ag.get("awareness", 45.0))
	var aw_mult: float = awareness_multiplier(eff_aw)
	var mkt_f: float = float(category_market_info(state, data, ag_cat_id)["mult"]) if (state != null and data != null) else 1.0
	var comp_ag: Dictionary = RivalAiSim.category_competition_info(state, ag_cat_id, int(ag.get("quality", 50)) + 22, sell_p) if state != null else {"comp_factor": 1.0}
	var is_excl: bool = bool(ag.get("exclusive", false))
	var comp_f: float = maxf(float(comp_ag.get("comp_factor", 1.0)), 1.04) if is_excl else float(comp_ag.get("comp_factor", 1.0))
	if state != null and _category_effect_active(state.standards_held, "until_turn", state.turn_index, ag_cat_id):
		comp_f += 0.06
	var std_pen_ag: float = 0.90 if (state != null and _category_effect_active(state.standard_wars, "demand_penalty_until", state.turn_index, ag_cat_id)) else 1.0
	var excl_m: float = 1.16 if is_excl else 1.0
	var retire_decay: float = 0.45 if is_retired else 1.0
	var tier_sales_m: float = 1.0 + float(agency_tier_info(ag).get("sales_bonus", 0.0))
	var raw_base: float = 17.5 * float(c["mkt_era_scale"]) * price_tier_vol * float(c["sales_mult"]) * float(c["strat_vol_m"]) * price_factor * comp_f * std_pen_ag * mkt_f * ad_boost * aw_mult * float(c["district_traffic_mult"]) * retire_decay * tier_sales_m * excl_m * flash_mult * erp_ag_m * float(c["season_mult"])
	return {"raw_base": raw_base, "comp": comp_ag}


# 代理预估和月结按相同方式排名。同销量保留原顺序，避免改变货架权重。
static func _insert_by_demand(entries: Array, entry: Dictionary) -> void:
	var pos := entries.size()
	while pos > 0 and entries[pos - 1]["raw"] < entry["raw"]:
		pos -= 1
	entries.insert(pos, entry)


static func _add_demand_plans(buckets: Dictionary, plans: Array, agency: bool) -> PackedInt32Array:
	var order: Array = []
	for i in plans.size():
		var plan: Dictionary = plans[i]
		if plan.raw <= 0:
			continue
		var entry := {"idx": i, "is_ag": agency, "raw": plan.raw}
		if not buckets.has(plan.cat_id):
			buckets[plan.cat_id] = []
		_insert_by_demand(buckets[plan.cat_id], entry)
		if agency:
			_insert_by_demand(order, entry)
	var ranks := PackedInt32Array()
	if agency:
		ranks.resize(plans.size())
		for rank in order.size():
			ranks[order[rank].idx] = rank
	return ranks


# 只在一批只读预估内共用代理需求，签约、采购或跨月后重新计算。
static func estimate_catalog_batch(state: GameState, data: DataLoader, products: Array) -> Array[Dictionary]:
	var estimates: Array[Dictionary] = []
	if products.is_empty():
		return estimates
	var ctx := _market_demand_context(state, data)
	var demand := {}
	for p in products:
		estimates.append(_estimate_product(state, data, p, ctx, demand))
	return estimates


# v2.8 代理选品只读经济测算：单台毛利、预估月销、预估月净利、预计回本月数与投资评级
# 与 settle_monthly_market 共用 agency_expected_monthly_units + Pass 1.5 排位/蚕食 + Pass 2 门店吞吐约束（无任何特判补丁）
static func estimate_catalog_economics(state: GameState, data: DataLoader, p: Dictionary) -> Dictionary:
	return _estimate_product(state, data, p, _market_demand_context(state, data), {})


static func _estimate_product(state: GameState, data: DataLoader, p: Dictionary, mkt_ctx: Dictionary, demand: Dictionary) -> Dictionary:
	var cost_p: int = maxi(1, int(p.get("cost_price", 100)))
	var retail_p: int = maxi(cost_p, int(p.get("retail_price", cost_p)))
	var unit_margin: int = maxi(0, retail_p - cost_p)
	var margin_pct: int = int(round(float(unit_margin) / float(maxi(1, retail_p)) * 100.0))
	var sign_fee: int = effective_sign_fee(state, p)
	var init_qty: int = int(restock_batch_profile(state)["ag_init"])
	var need_cash: int = sign_fee + cost_p * init_qty
	var m_ret: int = int(p.get("months_to_retire", maxi(1, int(p.get("retire_month", 48)) - (state.turn_index if state != null else 0))))

	var cid: int = int(p.get("category_id", 0))
	var cat: Dictionary = data.categories_by_id.get(cid, {}) if data != null else {}
	var kind: String = String(cat.get("kind", "software"))
	var store_cap: int = int(mkt_ctx["store_cap"])
	var co_ad_aw_gain: float = float(mkt_ctx["co_ad_aw_gain"])

	var est_rank: int = 0
	var shelf_m: float = 1.0
	var cannib_m: float = 1.0
	var est_units: int = 1

	var p_pid: int = int(p.get("pid", -1))
	var candidate := {
		"pid": p_pid, "category_id": cid, "cost_price": cost_p,
		"retail_price": retail_p, "sell_price": retail_p, "quality": int(p.get("quality", 50)),
		"awareness": 49.0, "ad_tier": 0, "total_sold": 0, "exclusive": false,
	}
	if state == null:
		var exp_null := agency_expected_monthly_units(null, data, candidate, false, 45.0, 1.0, mkt_ctx)
		est_units = mini(store_cap, maxi(1, int(round(float(exp_null["raw_base"]) * 1.02))))
	else:
		var ag_entries: Array = []
		var target_entry_idx: int = -1
		for agency_idx in range(state.agencies.size()):
			var agency: Dictionary = state.agencies[agency_idx] as Dictionary
			var is_target := target_entry_idx < 0 and int(agency.get("pid", -2)) == p_pid
			if not is_target and int(agency.get("stock", 0)) <= 0 and int(agency.get("last_month_sold", 0)) <= 0:
				continue
			if not demand.has(agency_idx):
				var retired: bool = bool(agency.get("retired", false))
				if not retired and not bool(agency.get("is_rival_agency", false)) and data != null:
					var product: Dictionary = data.catalog_by_pid.get(int(agency.get("pid", -1)), {})
					retired = is_catalog_retired(state, int(product.get("retire_month", 9999)))
				var awareness: float = _preview_next_awareness(agency, retired, co_ad_aw_gain)
				var flash: float = 1.45 if int(agency.get("flash_sale_months", 0)) > 0 else 1.0
				var expected: Dictionary = agency_expected_monthly_units(state, data, agency, retired, awareness, flash, mkt_ctx)
				var raw_units: int = maxi(1, int(round(float(expected["raw_base"]) * 1.02)))
				demand[agency_idx] = {"cat_id": int(agency.get("category_id", 0)), "raw": raw_units}
			if is_target:
				target_entry_idx = ag_entries.size()
			ag_entries.append(demand[agency_idx])

		if target_entry_idx < 0:
			var is_ret_cand: bool = is_catalog_retired(state, int(p.get("retire_month", 9999)))
			var aw_cand: float = _preview_next_awareness(candidate, is_ret_cand, co_ad_aw_gain)
			var exp_cand: Dictionary = agency_expected_monthly_units(state, data, candidate, is_ret_cand, aw_cand, 1.0, mkt_ctx)
			var raw_cand: int = maxi(1, int(round(float(exp_cand["raw_base"]) * 1.02)))
			target_entry_idx = ag_entries.size()
			ag_entries.append({"cat_id": cid, "raw": raw_cand})

		var est_total := ag_entries.size()
		var cat_buckets := {}
		var rank_map := _add_demand_plans(cat_buckets, ag_entries, true)
		est_rank = rank_map[target_entry_idx]
		var target_adj := 1
		var own_load_sum: int = 0
		var strat_b_p: Dictionary = mkt_ctx["strat_b_mkt"] as Dictionary
		var mandate_load_p: float = float(V38StrategySim.mandate_modifiers(state).get("store_load_mult", 1.0))
		var ecom_load_p: float = float(strat_b_p.get("ecom_store_load_mult", 1.0)) * mandate_load_p
		for op_e in state.own_products:
			var op_d: Dictionary = op_e as Dictionary
			if bool(op_d.get("obsolete", false)):
				continue
			var op_sold: int = int(op_d.get("store_last_month_sold", op_d.get("last_month_sold", 0)))
			if int(op_d.get("stock", 0)) <= 0 and op_sold <= 0:
				continue
			var op_raw_est: int = maxi(1, op_sold) if op_sold > 0 else maxi(1, int(round(24.0 * float(mkt_ctx["mkt_era_scale"]))))
			var ocid: int = int(op_d.get("category_id", -1))
			if not cat_buckets.has(ocid):
				cat_buckets[ocid] = []
			_insert_by_demand(cat_buckets[ocid], {"is_ag": false, "idx": -1, "raw": op_raw_est})
			var ch_i: int = clampi(int(op_d.get("sales_channel", 0)), 0, SALES_CHANNELS.size() - 1)
			var ch_lr: float = float((SALES_CHANNELS[ch_i] as Dictionary)["store_load_ratio"]) * ecom_load_p
			own_load_sum += maxi(1, int(round(float(op_raw_est) * ch_lr)))

		var ag_load_sum: int = 0
		for bucket in cat_buckets.values():
			for rk in range(bucket.size()):
				var eb: Dictionary = bucket[rk] as Dictionary
				if not bool(eb["is_ag"]):
					continue
				var idx_b: int = int(eb["idx"])
				var ent_b: Dictionary = ag_entries[idx_b] as Dictionary
				var c_m: float = category_cannibalization_mult(rk + 1)
				var s_m: float = agency_effective_shelf_mult(state, rank_map[idx_b], est_total, mkt_ctx.shelf_capacity)
				var adj_u: int = maxi(1, int(round(float(int(ent_b["raw"])) * c_m * s_m)))
				ag_load_sum += maxi(1, int(round(float(adj_u) * mandate_load_p))) if absf(mandate_load_p - 1.0) > 0.0001 else adj_u
				if idx_b == target_entry_idx:
					target_adj = adj_u
					shelf_m = s_m
					cannib_m = c_m

		var total_load_est: int = ag_load_sum + own_load_sum
		var cap_scale_est: float = float(store_cap) / float(total_load_est) if (total_load_est > store_cap and total_load_est > 0) else 1.0
		est_units = maxi(1, int(floor(float(target_adj) * cap_scale_est))) if cap_scale_est < 1.0 else maxi(1, target_adj)

	var exposure_m: float = shelf_m * cannib_m
	var exposure_pct: int = clampi(int(round(exposure_m * 100.0)), 1, 100)
	# 首批按实际签约进价计算。需求保留给满库存情景，未采购的商品不计入首月。
	var first_units := mini(est_units, init_qty)
	var first_gross := first_units * unit_margin
	var est_monthly_profit := est_units * unit_margin
	var fee_recovery := float(sign_fee) / est_monthly_profit if est_monthly_profit > 0 else 999.0
	var payback_months := clampi(ceili(fee_recovery), 1, 99)
	var eff_life: int = mini(24, maxi(1, m_ret))
	var lifetime_profit_est: int = est_monthly_profit * eff_life - sign_fee

	var roi_grade: String = "steady"
	var roi_label: String = "稳健现金流"
	if m_ret <= 5:
		roi_grade = "sunset"
		roi_label = "临淘汰慎签"
	elif payback_months <= 2 and margin_pct >= 26:
		roi_grade = "high"
		roi_label = "★ 高回报产品"
	elif payback_months <= 3:
		roi_grade = "good"
		roi_label = "快速回本"
	if state != null and (exposure_pct < 100 or est_rank >= 2):
		roi_label = "%s · 第%d席 · 曝光%d%%" % [roi_label, est_rank + 1, exposure_pct]

	return {
		"kind": kind,
		"cost_price": cost_p,
		"retail_price": retail_p,
		"unit_margin": unit_margin,
		"margin_pct": margin_pct,
		"sign_fee": sign_fee,
		"init_qty": init_qty,
		"need_cash": need_cash,
		"months_to_retire": m_ret,
		"est_monthly_units": est_units,
		"first_units": first_units,
		"first_gross": first_gross,
		"first_after_fee": first_gross - sign_fee,
		"balance_after": state.cash - need_cash if state != null else 0,
		"fee_recovery": fee_recovery,
		"est_monthly_profit": est_monthly_profit,
		"payback_months": payback_months,
		"lifetime_profit_est": lifetime_profit_est,
		"roi_grade": roi_grade,
		"roi_label": roi_label,
		"seat_rank": est_rank + 1,
		"exposure_pct": exposure_pct,
	}


static func agency_attention_summary(state: GameState, data: DataLoader) -> Dictionary:
	var out_of_stock: Array[int] = []
	var expiring_soon: Array[int] = []
	var retired_clearing: Array[int] = []
	var overpriced: Array[int] = []
	var exclusive_ready: Array[int] = []
	var alert_pids: Dictionary = {}
	if state == null:
		return {
			"total_alerts": 0,
			"out_of_stock": out_of_stock,
			"expiring_soon": expiring_soon,
			"retired_clearing": retired_clearing,
			"overpriced": overpriced,
			"exclusive_ready": exclusive_ready,
			"alert_pids": alert_pids,
			"expiring_count": 0,
			"expiring_renew_cost": 0,
			"retired_count": 0,
		}
	var expiring_renew_cost: int = 0
	for raw_ag in state.agencies:
		var ag: Dictionary = raw_ag as Dictionary
		var pid: int = int(ag.get("pid", -1))
		var stk: int = int(ag.get("stock", 0))
		var ml: int = int(ag.get("months_left", 12))
		var ret_m: int = int((data.catalog_by_pid.get(pid, {}) as Dictionary).get("retire_month", 9999)) if data != null else 9999
		var is_ret: bool = bool(ag.get("retired", false)) or (not bool(ag.get("is_rival_agency", false)) and is_catalog_retired(state, ret_m))
		if is_ret:
			retired_clearing.append(pid)
			alert_pids[pid] = true
			continue
		if stk <= 0:
			out_of_stock.append(pid)
			alert_pids[pid] = true
		if ml <= 3 and not bool(ag.get("no_renew", false)):
			expiring_soon.append(pid)
			alert_pids[pid] = true
			# 与 renew_all_expiring_agencies 完全同口径的续约费用，供货架「一键续约临期」按钮展示与置灰
			var is_rv_exp: bool = bool(ag.get("is_rival_agency", false))
			var base_exp: Dictionary = {"sign_fee": int(ag.get("sign_fee", 4000))} if is_rv_exp else (data.catalog_by_pid.get(pid, {}) if data != null else {})
			expiring_renew_cost += agency_renew_fee(base_exp, ag, state)
		var padv: Dictionary = pricing_advice(ag, true)
		if String(padv.get("code", "fair")) == "high":
			overpriced.append(pid)
			alert_pids[pid] = true
		if not bool(ag.get("exclusive", false)) and int(agency_tier_info(ag).get("tier", 1)) >= 2:
			exclusive_ready.append(pid)
	return {
		"total_alerts": alert_pids.size(),
		"out_of_stock": out_of_stock,
		"expiring_soon": expiring_soon,
		"retired_clearing": retired_clearing,
		"overpriced": overpriced,
		"exclusive_ready": exclusive_ready,
		"alert_pids": alert_pids,
		"expiring_count": expiring_soon.size(),
		"expiring_renew_cost": expiring_renew_cost,
		"retired_count": retired_clearing.size(),
	}


static func renew_all_expiring_agencies(state: GameState, data: DataLoader, max_months_left: int = 3) -> Dictionary:
	var renewed: int = 0
	var spent: int = 0
	for raw_ag in state.agencies:
		var ag: Dictionary = raw_ag as Dictionary
		var pid: int = int(ag.get("pid", -1))
		if bool(ag.get("no_renew", false)) or int(ag.get("months_left", 12)) > max_months_left:
			continue
		var is_rv_ag: bool = bool(ag.get("is_rival_agency", false))
		var base_p: Dictionary = {"sign_fee": int(ag.get("sign_fee", 4000))} if is_rv_ag else data.catalog_by_pid.get(pid, {})
		var fee: int = agency_renew_fee(base_p, ag, state)
		if state.cash < fee:
			continue
		var res: Dictionary = renew_agency(state, data, pid)
		if bool(res.get("ok", false)):
			renewed += 1
			spent += fee
	if renewed <= 0:
		return {"ok": false, "msg": "暂无可续约的临期代理（或已停产 / 现金不足）。"}
	return {"ok": true, "msg": "已一键续约 %d 款临期代理（共支出 %s）。" % [renewed, ThemeFactory.fmt_compact_money(spent)], "count": renewed, "spent": spent}


static func liquidate_all_retired_agencies(state: GameState, data: DataLoader) -> Dictionary:
	var pids_to_clear: Array[int] = []
	for raw_ag in state.agencies:
		var ag: Dictionary = raw_ag as Dictionary
		var pid: int = int(ag.get("pid", -1))
		var ret_m: int = int((data.catalog_by_pid.get(pid, {}) as Dictionary).get("retire_month", 9999)) if data != null else 9999
		var is_ret: bool = bool(ag.get("retired", false)) or (not bool(ag.get("is_rival_agency", false)) and is_catalog_retired(state, ret_m))
		if is_ret:
			pids_to_clear.append(pid)
	if pids_to_clear.is_empty():
		return {"ok": false, "msg": "当前货架无已停产待清仓代理产品。"}
	var total_payout: int = 0
	var total_units: int = 0
	var cleared: int = 0
	for pid_c in pids_to_clear:
		var r: Dictionary = clearance_liquidate_agency(state, pid_c)
		if bool(r.get("ok", false)):
			cleared += 1
			total_payout += int(r.get("payout", 0))
			total_units += int(r.get("units", 0))
	return {
		"ok": true,
		"msg": "已一键清仓 %d 款停产代理（回收库存 %d 台 · 变现 %s），腾出 %d 个柜位！" % [cleared, total_units, ThemeFactory.fmt_compact_money(total_payout), cleared],
		"count": cleared,
		"payout": total_payout,
	}


static func agency_salvage_unit(ag: Dictionary) -> int:
	return maxi(1, roundi(float(ag.get("cost_price", 500)) * 0.65))


static func clearance_liquidate_agency(state: GameState, pid: int) -> Dictionary:
	for i in range(state.agencies.size()):
		var ag: Dictionary = state.agencies[i]
		if int(ag.get("pid", -1)) != pid:
			continue
		var nm: String = String(ag.get("name", "代理产品"))
		var stock: int = maxi(0, int(ag.get("stock", 0)))
		var unit_salvage := agency_salvage_unit(ag)
		var payout: int = stock * unit_salvage
		var clr_cogs: int = GameState.consume_stock_cost(ag, true, stock)
		state.cash += payout
		state.total_revenue += payout
		state.record_ledger("sales_revenue", payout)
		state.record_ledger("sales_cogs", clr_cogs)
		state.agencies.remove_at(i)
		state.record_off_shelf(
			"agency", nm, stock, payout,
			"售空下架" if stock <= 0 else "6.5折清仓"
		)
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


static func agency_renew_fee(base_p: Dictionary, ag: Dictionary = {}, state: GameState = null) -> int:
	var sf_ref: int = int(ag.get("sign_fee", 0))
	if sf_ref <= 0:
		sf_ref = effective_sign_fee(state, base_p) if state != null else int(base_p.get("sign_fee", 4000))
	var raw_fee: float = float(sf_ref) * 0.45
	var renew_disc: float = float(agency_tier_info(ag).get("renew_disc", 0.0)) if not ag.is_empty() else 0.0
	return maxi(500, int(round(raw_fee * (1.0 - renew_disc) * (1.0 - AgencyCareer.tier(state) * 0.05))))


static func renew_agency(state: GameState, data: DataLoader, pid: int) -> Dictionary:
	for ag in state.agencies:
		if int(ag.get("pid", -1)) == pid:
			if bool(ag.get("no_renew", false)):
				return {"ok": false, "msg": "【%s】已因自立门户收回独家代理权，不可继续续约。" % String(ag.get("name", ""))}
			var is_rv_ag: bool = bool(ag.get("is_rival_agency", false))
			var base_p: Dictionary = {"sign_fee": int(ag.get("sign_fee", 4000))} if is_rv_ag else data.catalog_by_pid.get(pid, {})
			if is_rv_ag:
				if _find_rival_product(state, int(ag.get("rival_prod_id", -1))).is_empty():
					return {"ok": false, "msg": "友商已停产下架【%s】，无法继续续约。" % String(ag.get("name", ""))}
			else:
				var ret: int = int(base_p.get("retire_month", 9999))
				if is_catalog_retired(state, ret):
					return {"ok": false, "msg": "【%s】已到达技术淘汰期正式停产，无法继续续约，建议改签新一代产品！" % String(ag.get("name", ""))}
			var fee: int = agency_renew_fee(base_p, ag, state)
			if state.cash < fee:
				return {"ok": false, "msg": "续约费需 ¥%d，现金不足。" % fee}
			state.cash -= fee
			state.record_ledger("operating_expense", fee)
			ag["months_left"] = int(ag.get("months_left", 0)) + 12
			return {"ok": true, "msg": "【%s】已续约 12 个月（费用 ¥%d）。" % [String(ag["name"]), fee], "fee": fee}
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
		var is_ag_od: bool = pkey.begins_with("ag:")
		var od_cogs: int = GameState.consume_stock_cost(target, is_ag_od, qty)
		var is_saas_od: bool = (not is_ag_od) and String(target.get("business_model", "buyout")) == "saas"
		var net_u_od: int = order_net_unit_price(target, is_ag_od, unit_price, od)
		var rev := _sale_revenue(qty, net_u_od, is_saas_od)
		var cloud_od := _start_subscription(state, target, qty, rev) if is_saas_od else 0
		target["total_sold"] = int(target.get("total_sold", 0)) + qty
		target["total_revenue"] = int(target.get("total_revenue", 0)) + rev
		if is_ag_od:
			_record_vendor_sales(state, target, qty)
			AgencyCareer.record_sale(state, target, qty, rev, od_cogs)
			state.record_ledger("agency_order_rev", rev)
		else:
			state.record_ledger("own_hw_order_rev" if target.get("kind", "software") == "hardware" else "own_sw_order_rev", rev)
			target["total_gross_profit"] = int(target.get("total_gross_profit", 0)) + (rev - od_cogs - cloud_od)
		state.cash += rev
		state.total_revenue += rev
		state.record_ledger("sales_revenue", rev)
		state.record_ledger("sales_cogs", od_cogs)
		var is_late: bool = bool(od.get("late", false))
		var rep_gain_od: int = 0 if is_late else ((2 if state.reputation < 70 else 1) if String(od.get("kind", "")) == "tender" else (1 if state.reputation < 45 else 0))
		if rep_gain_od > 0:
			state.add_reputation(rep_gain_od)
		state.pending_orders.remove_at(i)
		var delivery_label: String = "迟交履约" if is_late else "成功交付"
		var receipt := "首年回款 ¥%d，扣除云成本后净入账 ¥%d" % [rev, rev - cloud_od] if is_saas_od else "立即回款 ¥%d" % rev
		return {"ok": true, "msg": "%s %s【%s】×%d，%s！" % [delivery_label, String(od["client_name"]), String(od["product_name"]), qty, receipt], "revenue": rev, "cloud_cost": cloud_od, "net_gain": rev - cloud_od, "late": is_late}
	return {"ok": false, "msg": "订单已失效。"}


static func tender_bid_preview(state: GameState, data: DataLoader, od: Dictionary) -> Dictionary:
	var pkey: String = String(od.get("product_key", ""))
	var target: Dictionary = _find_product_by_key(state, pkey)
	var base_u_price: int = int(od.get("unit_price", 0))
	var bid_unit_price: int = int(round(float(base_u_price) * 1.12))
	var comp_s: int = int(od.get("comp_score", 68))
	var prot_lv: int = 0
	if not target.is_empty():
		if pkey.begins_with("own:"):
			comp_s = int(OperationsSim.own_product_competitiveness(state, data, target).get("index", comp_s))
			prot_lv = clampi(int(target.get("protection_level", 0)), 0, 2)
		else:
			comp_s = clampi(int(target.get("quality", 55)) + (16 if bool(target.get("exclusive", false)) else 8), 40, 96)
	var sales_biz: float = 55.0
	var s_cnt: int = 0
	var s_sum: float = 0.0
	for m in state.staff:
		if String(m.get("room", "")) == "sales":
			s_sum += float(int(m.get("biz_skill", 60)))
			s_cnt += 1
	if s_cnt > 0:
		sales_biz = s_sum / float(s_cnt)
	var fac_sales_lv: int = EstateSim.facility_level(state, "sales")
	var rep_term_t: float = 0.16 if bool(state.founder_talent().get("tender_rep_bypass", false)) else clampf(float(state.reputation) * 0.0018, 0.0, 0.16)
	var chance: float = 0.42 + clampf(float(comp_s - 50) * 0.0065, -0.08, 0.28) + rep_term_t + clampf((sales_biz - 55.0) * 0.0025, -0.04, 0.10) + float(prot_lv) * 0.03 + float(fac_sales_lv) * 0.015
	var win_pct: int = clampi(int(round(chance * 100.0)), 48, 92)
	# 成交回款与额外溢价都按 fulfill_order 的净价口径（自研品扣销售渠道让利），否则页面与成功提示会多报 8%~15%
	var bid_total: int = order_payout(state, od, bid_unit_price)
	return {
		"bid_unit_price": bid_unit_price,
		"bid_total": bid_total,
		"extra_rev": bid_total - order_payout(state, od, base_u_price),
		"win_pct": win_pct,
		"comp_score": comp_s,
	}


static func bid_tender_order(state: GameState, data: DataLoader, order_id: int, rng: RandomNumberGenerator = null) -> Dictionary:
	for i in range(state.pending_orders.size()):
		var od: Dictionary = state.pending_orders[i]
		if int(od.get("id", -1)) != order_id:
			continue
		if String(od.get("kind", "")) != "tender":
			return {"ok": false, "msg": "仅重点招标单支持加价议价冲标。"}
		if bool(od.get("late", false)):
			return {"ok": false, "msg": "迟交订单已锁定 7 折补救价，不能再加价冲标；请尽快直接交付。"}
		var pkey: String = String(od.get("product_key", ""))
		var target: Dictionary = _find_product_by_key(state, pkey)
		if target.is_empty():
			state.pending_orders.remove_at(i)
			return {"ok": false, "msg": "对应产品已下架，招标已取消。"}
		var qty: int = int(od.get("qty", 0))
		var stock: int = int(target.get("stock", 0))
		if stock < qty:
			return {"ok": false, "msg": "加价冲标需先备齐现货（需 %d / 现存 %d），请先补货或使用右侧直接「补齐并交付」。" % [qty, stock]}
		var pv: Dictionary = tender_bid_preview(state, data, od)
		var win_pct: int = int(pv["win_pct"])
		var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
		if rng == null:
			r.seed = state.rng_seed + state.turn_index * 131 + order_id * 37
		var roll: int = r.randi_range(1, 100)
		if roll <= win_pct:
			var bid_up: int = int(pv["bid_unit_price"])
			od["unit_price"] = bid_up
			var res: Dictionary = fulfill_order(state, order_id)
			if bool(res.get("ok", false)):
				state.add_reputation(1)
				res["won"] = true
				res["win_pct"] = win_pct
				res["msg"] = "议价冲标成功（胜率 %d%%）！以 +12%% 溢价交付【%s】×%d，回款 ¥%d（多收 %s · 声望%s）！" % [
					win_pct, String(od["product_name"]), qty, int(res.get("revenue", 0)), ThemeFactory.fmt_compact_money(int(pv["extra_rev"])), GameState.fmt_rep_delta(state.rep_last_delta)
				]
			return res
		state.pending_orders.remove_at(i)
		return {
			"ok": false,
			"won": false,
			"win_pct": win_pct,
			"msg": "冲标失利（胜率 %d%%）：%s 认为报价偏高转而签约友商，本笔招标流标。" % [win_pct, String(od.get("client_name", "招标方"))],
		}
	return {"ok": false, "msg": "招标单已失效。"}


static func order_net_unit_price(target: Dictionary, is_agency: bool, unit_price: int, order: Dictionary = {}) -> int:
	# 议价和迟交只改变含让利的单价，手动与托管都按接单时的渠道结算。
	if is_agency or target.is_empty():
		return unit_price
	var ch_idx := clampi(int(order.get("quoted_channel", target.get("sales_channel", 0))), 0, SALES_CHANNELS.size() - 1)
	var fee_r: float = float((SALES_CHANNELS[ch_idx] as Dictionary)["fee_rate"])
	return int(round(float(unit_price) * (1.0 - fee_r)))


# 零售、订单和分销均先扣渠道让利，再按整单计算首年回款和云成本，续费另计。
static func _sale_revenue(qty: int, net_unit: int, is_saas: bool) -> int:
	return roundi(float(qty * net_unit) * 0.55) if is_saas else qty * net_unit


static func _cloud_cost(rev: int) -> int:
	return roundi(float(rev) * 0.12)


static func _start_subscription(state: GameState, product: Dictionary, qty: int, rev: int) -> int:
	var cost := _cloud_cost(rev)
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	var cohorts: Array = product.get("saas_cohorts", [])
	cohorts.append({"signed_turn": state.turn_index, "age": 0, "subs": float(qty)})
	product["saas_cohorts"] = cohorts
	return cost


static func order_payout(state: GameState, od: Dictionary, unit_price: int = -1) -> int:
	var pkey: String = String(od.get("product_key", ""))
	var up: int = int(od.get("unit_price", 0)) if unit_price < 0 else unit_price
	var target := _find_product_by_key(state, pkey)
	var is_agency := pkey.begins_with("ag:")
	var net_unit := order_net_unit_price(target, is_agency, up, od)
	return _sale_revenue(maxi(0, int(od.get("qty", 0))), net_unit, not is_agency and target.get("business_model") == "saas")


static func order_fulfill_preview(state: GameState, od: Dictionary) -> Dictionary:
	var pkey: String = String(od.get("product_key", ""))
	var is_ag_pv: bool = pkey.begins_with("ag:")
	var qty: int = maxi(0, int(od.get("qty", 0)))
	var unit_price: int = int(od.get("unit_price", 0))
	var target: Dictionary = _find_product_by_key(state, pkey)
	var net_unit: int = order_net_unit_price(target, is_ag_pv, unit_price, od)
	var stock: int = maxi(0, int(target.get("stock", 0))) if not target.is_empty() else 0
	var deficit: int = maxi(0, qty - stock)
	var existing_cogs: int = 0
	if not target.is_empty() and stock > 0 and qty > 0:
		var take_existing: int = mini(stock, qty)
		var cur_stock_cost: int = GameState.item_stock_cost(target, is_ag_pv)
		existing_cogs = cur_stock_cost if take_existing >= stock else clampi(int(round(float(cur_stock_cost) * float(take_existing) / float(stock))), 0, cur_stock_cost)
	var restock_cost: int = 0
	if deficit > 0 and not target.is_empty():
		if is_ag_pv:
			restock_cost = agency_restock_cost(state, target, deficit)
		else:
			var uc_o: int = int(OperationsSim.restock_unit_cost(state, target)["unit_cost"])
			restock_cost = uc_o * deficit
	var is_saas: bool = not is_ag_pv and target.get("business_model") == "saas"
	var gross_rev := _sale_revenue(qty, net_unit, is_saas)
	var cloud_cost := _cloud_cost(gross_rev) if is_saas else 0
	var total_cogs: int = existing_cogs + restock_cost
	return {
		"valid": not target.is_empty(),
		"retired_block": is_ag_pv and bool(target.get("retired", false)) and deficit > 0,
		"stock": stock,
		"deficit": deficit,
		"existing_cogs": existing_cogs,
		"restock_cost": restock_cost,
		"total_cogs": total_cogs,
		"net_unit_price": net_unit,
		"gross_rev": gross_rev,
		"is_saas": is_saas,
		"cloud_cost": cloud_cost,
		"net_gain": gross_rev - restock_cost - cloud_cost,
		"true_profit": gross_rev - total_cogs - cloud_cost,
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
		var out_lim_r: Dictionary = OperationsSim.outsource_limits(state)
		if is_hw_r:
			if fcap_r > 0:
				if FactorySim.available_capacity(state) < deficit:
					return {"ok": false, "msg": "本月工厂空闲产能不足以补齐 %d 台硬件缺口（剩余 %d 台）。" % [deficit, FactorySim.available_capacity(state)]}
			else:
				var out_cap_m: int = int(out_lim_r["monthly_cap"])
				var out_cap_b: int = int(out_lim_r["batch_cap"])
				var out_rem: int = maxi(0, out_cap_m - state.outsource_used_this_month)
				if deficit > out_cap_b or deficit > out_rem:
					return {"ok": false, "msg": "无自有工厂时硬件外协单批上限 %d 台、本月剩余配额 %d/%d 台（本单缺口 %d 台），请先建自有工厂或分批备货！" % [out_cap_b, out_rem, out_cap_m, deficit]}
		var rcost: int = int(pv["restock_cost"])
		if state.cash < rcost:
			return {"ok": false, "msg": "补齐 %d 台缺口需垫付采购/生产费 ¥%d，现金不足。" % [deficit, rcost]}
		state.cash -= rcost
		state.record_ledger("inventory_purchase", rcost)
		if is_hw_r:
			if fcap_r > 0:
				state.factory_used_this_month += deficit
			else:
				state.outsource_used_this_month += deficit
				# 按厂分账（与工厂面板代工同一口径）：紧急补齐走当前最高已解锁代工厂
				var efid: String = String(out_lim_r.get("foundry_id", ""))
				if not efid.is_empty():
					state.outsource_used_by_foundry[efid] = int(state.outsource_used_by_foundry.get(efid, 0)) + deficit
		GameState.add_stock_with_cost(target, pkey.begins_with("ag:"), deficit, rcost)
		var f_res: Dictionary = fulfill_order(state, order_id)
		if bool(f_res.get("ok", false)):
			f_res["net_gain"] = int(f_res.net_gain) - rcost
			f_res["msg"] = "已紧急补齐 %d 台（成本 ¥%d）并完成交付，净入账 ¥%d！" % [deficit, rcost, f_res.net_gain]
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


static func _run_auto_fair_pricing_if_enabled(state: GameState, events: Array, data: DataLoader = null) -> void:
	if state == null or not state.auto_fair_pricing_active():
		return
	var res: Dictionary = optimize_all_prices(state, data)
	var changed: int = int(res.get("changed", 0))
	if bool(res.get("ok", false)) and changed > 0:
		events.append({
			"type": "auto_pricing",
			"count": changed,
			"text": "智能公允调价：已按当季行情自动校准 %d 款在售商品售价。" % changed,
		})


static func monthly_decision_alerts(state: GameState, data: DataLoader) -> Array:
	# v3.0.1 月度「威胁 / 机会」双通道真决策聚合：威胁报险(应对) + 机会窗口(抓住，最多 2 条防刷屏)
	var threats: Array = []
	var opps: Array = []
	if state == null:
		return []
	# 1. [机会·高优] 新品研发已达 80% RC 封测或 100% 就绪可发售
	for p_raw in state.active_projects:
		var p: Dictionary = p_raw as Dictionary
		var prog: float = float(p.get("progress", 0.0))
		if prog >= 80.0:
			var p_nm: String = String(p.get("name", "在研新品"))
			opps.append({
				"kind": "ready_launch",
				"channel": "opportunity",
				"severity": "high",
				"title": "新品发售窗口：%s" % p_nm,
				"detail": "研发进度已达 %d%%，可立刻抢发卡位或封测打磨。" % int(round(prog)),
				"goto_panel": "research",
				"goto_tab": 0,
				"goto_view": "",
			})
			break
	# 2. [威胁·高优] 活跃法务诉讼待应对
	if not state.active_lawsuits.is_empty():
		var lw: Dictionary = state.active_lawsuits[0] as Dictionary
		threats.append({
			"kind": "active_lawsuit",
			"channel": "threat",
			"severity": "high",
			"title": "海淀法务诉讼待应对（%d 宗）" % state.active_lawsuits.size(),
			"detail": "涉诉方【%s】· 前往商战与法务中心应诉或和解。" % String(lw.get("opponent", lw.get("rival_name", "友商"))),
			"goto_panel": "rivalry",
			"goto_tab": 0,
			"goto_view": "",
		})
	# 2b. [威胁·高优] 友商定向价格战狙击
	if not state.rival_price_war.is_empty() and int(state.rival_price_war.get("months_left", 0)) > 0:
		threats.append({
			"kind": "rival_price_war",
			"channel": "threat",
			"severity": "high",
			"title": "友商定向价格战：%s" % String(state.rival_price_war.get("rival_name", "友商")),
			"detail": "针对【%s】发动补贴战（剩 %d 月 · 需求 -14%%），前往商战面板反击。" % [String(state.rival_price_war.get("product_name", "主力产品")), int(state.rival_price_war.get("months_left", 1))],
			"goto_panel": "rivalry",
			"goto_tab": 0,
			"goto_view": "",
		})
	# 3. [威胁·高优] 核心员工低忠离职/被挖角风险
	var low_loy_names: Array[String] = []
	for m_raw in state.staff:
		var m: Dictionary = m_raw as Dictionary
		if int(m.get("loyalty", 80)) < 55:
			low_loy_names.append(String(m.get("name", "员工")))
	if not low_loy_names.is_empty():
		threats.append({
			"kind": "low_loyalty",
			"channel": "threat",
			"severity": "high",
			"title": "员工低忠预警（%d 人 <55）" % low_loy_names.size(),
			"detail": "%s 忠诚度偏低，建议稳忠加薪或开启全托管。" % "、".join(low_loy_names.slice(0, 3)),
			"goto_panel": "talent",
			"goto_tab": 0,
			"goto_view": "",
		})
	# 4. [威胁·高优] 现金流紧张告警（低于 2 个月固定开销或现金告负）
	var runway := TurnEngine.cash_runway_info(state, data)
	var fixed_cost := int(runway.fixed_cost)
	var has_cash_crunch: bool = runway.status == "danger"
	if has_cash_crunch:
		threats.append({
			"kind": "cash_crunch",
			"channel": "threat",
			"severity": "high",
			"title": "现金流警戒 · 余额 %s" % ThemeFactory.fmt_compact_money(state.cash),
			"detail": "现金不足两个月固定支出（约 %s/月），%s" % [ThemeFactory.fmt_compact_money(fixed_cost), "零借贷模式下先查库存和订单。" if state.challenge_mode == "no_loan" else "请核对还款与资金需求。"],
			"goto_panel": "market" if state.challenge_mode == "no_loan" else "stocks",
			"goto_tab": 0,
			"goto_view": "",
		})
	# 5. [威胁·提示] 托管例外提醒（复用 auto_restock_exceptions，零重复逻辑）
	for ex_raw in auto_restock_exceptions(state, data):
		var ex: Dictionary = ex_raw as Dictionary
		var ek: String = String(ex.get("kind", ""))
		var g_panel: String = "research" if ek == "rd_budget_conflict" else ("talent" if ek == "auto_ops_cap_exceeded" else "market")
		threats.append({
			"kind": ek,
			"channel": "threat",
			"severity": "info",
			"title": String(ex.get("title", "托管例外提醒")),
			"detail": String(ex.get("text", "")),
			"goto_panel": g_panel,
			"goto_tab": 0,
			"goto_view": "",
		})
	# 6. [机会] 失血友商抄底并购窗口（复用 RivalrySim.ma_buyout_preview，零重复逻辑）
	if state.turn_index >= 2 and data != null and RivalrySim.can_acquire_rivals(state):
		var best_ma: Dictionary = {}
		for r_raw in state.rivals:
			var r_d: Dictionary = r_raw as Dictionary
			var rid: int = int(r_d.get("id", -1))
			if rid < 0 or RivalrySim.is_rival_acquired(state, rid):
				continue
			if int(r_d.get("found_year", 1984)) > state.year:
				continue
			var pv_m: Dictionary = RivalrySim.ma_buyout_preview(state, data, rid)
			if not pv_m.get("can_acquire", false):
				continue
			var prem: float = float(pv_m.get("premium", 1.35))
			var need_cash: int = int(pv_m.finance_cash) if pv_m.can_finance else int(pv_m.buyout_price)
			if prem <= 1.20 and state.cash >= need_cash:
				if best_ma.is_empty() or int(pv_m.get("buyout_price", 0)) < int(best_ma.get("buyout_price", 0)):
					best_ma = pv_m
		if not best_ma.is_empty():
			opps.append({
				"kind": "rival_buyout_window",
				"channel": "opportunity",
				"severity": "info",
				"title": "抄底并购窗口：%s" % String(best_ma.get("rival_name", "友商")),
				"detail": "%s · 净对价约 %s，可顺势收入地标与研发加成。" % [String(best_ma.get("tier_label", "折价窗口")), ThemeFactory.fmt_compact_money(int(best_ma.get("buyout_price", 0)))],
				"goto_panel": "rivalry",
				"goto_tab": 2,
				"goto_view": "",
			})
	# 7. [机会] 时代蓝海热品刚解锁可抢签（空柜位且现金足够）
	if state.turn_index >= 2 and data != null and state.challenge_mode != "pure_rd":
		var max_ag_s: int = EstateSim.max_agency_slots(state)
		if state.agencies.size() < max_ag_s:
			var signed_pids: Dictionary = {}
			for ag_s in state.agencies:
				signed_pids[int((ag_s as Dictionary).get("pid", -1))] = true
			var best_cat: Dictionary = {}
			var best_margin: int = 0
			for p_cat_raw in available_catalog(state, data):
				var p_cat: Dictionary = p_cat_raw as Dictionary
				var pid_c: int = int(p_cat.get("pid", -1))
				if signed_pids.has(pid_c):
					continue
				var rel_m: int = int(p_cat.get("release_month", 0))
				if state.turn_index - rel_m > 8:
					continue
				var need_c: int = effective_sign_fee(state, p_cat) + int(p_cat.get("cost_price", 600)) * 20
				if state.cash < need_c:
					continue
				var mgn: int = int(p_cat.get("retail_price", 0)) - int(p_cat.get("cost_price", 0))
				if mgn > best_margin:
					best_margin = mgn
					best_cat = p_cat
			if not best_cat.is_empty():
				opps.append({
					"kind": "era_hot_product",
					"channel": "opportunity",
					"severity": "info",
					"title": "时代新品可抢签：%s" % String(best_cat.get("name", "新品")),
					"detail": "刚上市蓝海窗口（单台毛利约 %s），现有空柜位可优先抢占首波红利。" % ThemeFactory.fmt_compact_money(best_margin),
					"goto_panel": "market",
					"goto_tab": 2,
					"goto_view": "",
				})
	# 8. [机会] 地标扩建时机提示（代理柜位满载且未达全司上限、现金充裕，跳过开局首月以免打扰新手引导）
	if state.turn_index >= 2 and data != null and state.challenge_mode != "pure_rd":
		var used_slots: int = state.agencies.size()
		var max_slots: int = EstateSim.max_agency_slots(state)
		if max_slots > 0 and max_slots < EstateSim.AGENCY_SLOT_CAP and used_slots >= max_slots:
			var cheapest_r: int = 999999999
			for lm_raw in data.landmarks:
				var lm_d: Dictionary = lm_raw as Dictionary
				if not EstateSim.is_landmark_open(lm_d, state.year) or EstateSim.is_vacant_plot(lm_d):
					continue
				if not EstateSim.get_site_by_landmark(state, int(lm_d["id"])).is_empty():
					continue
				var r_lm: int = EstateSim.current_rent(lm_d, state.year)
				if r_lm > 0 and r_lm < cheapest_r:
					cheapest_r = r_lm
			if cheapest_r < 999999999 and state.cash >= cheapest_r * 3:
				opps.append({
					"kind": "expand_ready",
					"channel": "opportunity",
					"severity": "info",
					"title": "卖场柜位已满（%d/%d）可扩建地标" % [used_slots, max_slots],
					"detail": "资金充裕，可在 3D 沙盘租入新专卖卖场或升级总部扩充柜位。",
					"goto_panel": "",
					"goto_tab": 0,
					"goto_view": "city",
				})
	# 机会通道上限 2 条，避免提醒通胀；若同月现金告警则明示张力
	if opps.size() > 2:
		opps = opps.slice(0, 2)
	if has_cash_crunch:
		for op_i in range(opps.size()):
			var op_d: Dictionary = opps[op_i] as Dictionary
			op_d["detail"] = String(op_d.get("detail", "")) + "（现金偏紧，请量力押注）"
	# 排序：高优提醒（含新品发售窗口与高危威胁）在前，常规机会紧随其后，保证威胁与机会同屏可见
	var alerts: Array = []
	for a_hi in opps:
		if String((a_hi as Dictionary).get("severity", "info")) == "high":
			alerts.append(a_hi)
	for t_hi in threats:
		if String((t_hi as Dictionary).get("severity", "info")) == "high":
			alerts.append(t_hi)
	for a_lo in opps:
		if String((a_lo as Dictionary).get("severity", "info")) != "high":
			alerts.append(a_lo)
	for t_lo in threats:
		if String((t_lo as Dictionary).get("severity", "info")) != "high":
			alerts.append(t_lo)
	return alerts


static func category_cannibalization_mult(rank_1based: int) -> float:
	return 1.0 / (1.0 + 0.65 * float(maxi(0, rank_1based - 1)))


static func agency_attention_capacity(state: GameState) -> int:
	if state == null:
		return 4
	var store_cnt: int = 0
	var hq_lv_bonus: int = 0
	for s in state.owned_sites:
		var sd: Dictionary = s as Dictionary
		if EstateSim.is_site_inactive(String(sd.get("mode", ""))):
			continue
		var role_s: String = String(sd.get("role", ""))
		if role_s == "store":
			store_cnt += 1
		elif role_s == "hq":
			hq_lv_bonus += maxi(0, int(sd.get("level", 1)) - 1)
	var showroom_lv: int = EstateSim.facility_level(state, "sales")
	var doc_bonus: int = maxi(0, int(ProgressionSim.era_and_strategy_bonuses(state).get("agency_slot_bonus", 0)))
	return maxi(4, 4 + store_cnt + showroom_lv + (1 if state.office_tier >= 3 else 0) + (1 if hq_lv_bonus >= 2 else 0) + (1 if doc_bonus >= 3 else 0))


static func agency_shelf_attention_mult(state: GameState, agency_count: int = -1) -> float:
	if state == null:
		return 1.0
	return _shelf_attention(agency_count if agency_count >= 0 else state.agencies.size(), agency_attention_capacity(state))


static func _shelf_attention(s_cnt: int, s_ref: int) -> float:
	if s_cnt <= s_ref:
		return 1.0
	# 严格单调递增：总有效销量 = s_ref + 0.15*(S - s_ref)，绝不倒扣总销量且扩店/展厅/总部/实业流派均正向收益
	return (float(s_ref) + 0.15 * float(s_cnt - s_ref)) / float(maxi(1, s_cnt))


static func agency_portfolio_rank_mult(rank_0based: int, s_ref: int, year: int) -> float:
	# 1984–1992 倒爷起步期及前 2 款主力代理全额曝光；1993 起第 3 款起按货架容量 s_ref 单调释放（2 座以上卖场/展厅 s_ref>=6 显著抬升多柜位曝光）
	if year < 1993 or rank_0based < 2:
		return 1.0
	var base_w: float = clampf(0.13 + 0.045 * float(maxi(0, s_ref - 4)) + 0.135 * float(maxi(0, s_ref - 5)), 0.13, 0.88)
	return base_w / (1.0 + 0.32 * float(rank_0based - 2))


static func agency_effective_shelf_mult(state: GameState, rank_0based: int, total_count: int = -1, capacity: int = -1) -> float:
	# 1993-01（turn 108）至 1995-01（turn 132）两年线性过渡，消除 1992-12 -> 1993-01 断崖跳变
	if state == null:
		return 1.0
	if capacity < 0:
		capacity = agency_attention_capacity(state)
	var ag_attn := _shelf_attention(total_count if total_count >= 0 else state.agencies.size(), capacity)
	if state.turn_index < 108:
		return ag_attn
	var port_m: float = agency_portfolio_rank_mult(rank_0based, capacity, state.year)
	var t: float = clampf(float(state.turn_index - 108) / 24.0, 0.0, 1.0)
	return lerpf(ag_attn, port_m, t)


# 截止回合仍有效，三种效果使用各自的到期字段。
static func _category_effect_active(records: Array, expiry_key: String, turn: int, cat_id: int) -> bool:
	for entry in records:
		if not (entry is Dictionary) or int(entry.get(expiry_key, -1)) < turn:
			continue
		var cats: Variant = entry.get("cats")
		if cats is Array:
			for c in cats:
				if int(c) == cat_id:
					return true
	return false


static func _has_cliff_harvest_bonus(state: GameState, data: DataLoader, cat_id: int) -> bool:
	if state == null or data == null:
		return false
	var cd_v: Variant = state.get("cliff_decisions")
	if not (cd_v is Dictionary):
		return false
	var cd: Dictionary = cd_v as Dictionary
	var key: String = str(cat_id)
	if not cd.has(key) or not (cd[key] is Dictionary):
		return false
	var entry: Dictionary = cd[key] as Dictionary
	if int(entry.get("choice", -1)) != 0:
		return false
	var cat_d: Dictionary = data.categories_by_id.get(cat_id, {}) as Dictionary
	var phase: String = String(OperationsSim.category_lifecycle(state, cat_d).get("phase", "alive"))
	return phase == "decline"


static func settle_monthly_market(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> Dictionary:
	# 自动补货与供销托管前先同步退市与淘汰标记，避免替已退市或即将淘汰商品买进废库存
	sync_product_lifecycle_flags(state, data)
	# 同一月的补货、交单和续约使用销售前的托管名单。
	var renew_managed: Dictionary = auto_ops_coverage(state).keys if state.auto_renew_active() else {}
	_run_auto_restock_if_enabled(state, events, data)
	_run_auto_orders_if_enabled(state, events, data)
	_run_auto_fair_pricing_if_enabled(state, events, data)
	var mkt_ctx: Dictionary = _market_demand_context(state, data)
	var store_cap: int = int(mkt_ctx["store_cap"])
	var sales_mult: float = float(mkt_ctx["sales_mult"])
	var district_traffic_mult: float = float(mkt_ctx["district_traffic_mult"])
	var co_ad_aw_gain: float = float(mkt_ctx["co_ad_aw_gain"])
	var biz_bonus: float = float(mkt_ctx["biz_bonus"])
	var fac_sales_bonus: float = float(mkt_ctx["fac_sales_bonus"])

	# Pass 1：去 SKU 稀释，独立计算每款在售商品的期望月需求（叠加季节波峰、知名度蓄势、三级分销渠道与防盗版/品控因子）
	var ag_plans: Array = []
	var own_plans: Array = []
	var total_store_load: int = 0
	var season_mult: float = float(mkt_ctx["season_mult"])
	var eco_mult: float = float(mkt_ctx["eco_mult"])
	var suite_cat_map: Dictionary = mkt_ctx["suite_cat_map"] as Dictionary
	var mkt_era_scale: float = float(mkt_ctx["mkt_era_scale"])
	var strat_b_mkt: Dictionary = mkt_ctx["strat_b_mkt"] as Dictionary
	var strat_vol_m: float = float(mkt_ctx["strat_vol_m"])

	for ag in state.agencies:
		var is_retired_era: bool = false
		if bool(ag.get("is_rival_agency", false)):
			is_retired_era = _find_rival_product(state, int(ag.get("rival_prod_id", -1))).is_empty()
		else:
			var base_cat_p: Dictionary = data.catalog_by_pid.get(int(ag.get("pid", -1)), {})
			var ret_m: int = int(base_cat_p.get("retire_month", 9999))
			is_retired_era = is_catalog_retired(state, ret_m)
		ag["retired"] = is_retired_era
		if is_retired_era:
			ag["ad_tier"] = 0
		var ag_flash_m: int = int(ag.get("flash_sale_months", 0))
		var ag_flash_mult: float = 1.45 if ag_flash_m > 0 else 1.0
		var ag_end_flash: bool = (ag_flash_m == 1)
		if ag_flash_m > 0:
			ag["flash_sale_months"] = ag_flash_m - 1
		var ad_t: int = clampi(int(ag.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
		var aw_ag: float = _step_product_awareness(ag, ad_t, false)
		if co_ad_aw_gain > 0.0 and not is_retired_era:
			aw_ag = snappedf(minf(100.0, aw_ag + co_ad_aw_gain), 0.5)
			ag["awareness"] = aw_ag
		var stock: int = int(ag.get("stock", 0))
		var raw_u: int = 0
		var comp_ag: Dictionary = {}
		var ag_cat_id: int = int(ag.get("category_id", 0))
		var ag_jitter: float = 1.0
		if stock > 0:
			var ag_exp: Dictionary = agency_expected_monthly_units(state, data, ag, is_retired_era, aw_ag, ag_flash_mult, mkt_ctx)
			comp_ag = ag_exp["comp"] as Dictionary
			# 先按确定性期望需求排位，再把随机波动挂在 Pass 1.5 结算后，避免第 2/3 名因 ±10% 掷骰在 100% 与 11% 曝光间跳崖
			ag_jitter = rng.randf_range(0.92, 1.12)
			raw_u = maxi(1, int(round(float(ag_exp["raw_base"]))))
		ag_plans.append({"ag": ag, "cat_id": ag_cat_id, "is_retired": is_retired_era, "raw": raw_u, "jitter": ag_jitter, "comp": comp_ag, "end_flash": ag_end_flash})

	for op in state.own_products:
		var age_m: int = int(op.get("age_months", 0)) + 1
		op["age_months"] = age_m
		var extra_life: int = int(op.get("focus_extra_life", 0))
		var base_life: int = OperationsSim.product_base_life(op, state.year)
		var max_life: int = OperationsSim.product_max_life(op, state.year)
		# 与 sync_product_lifecycle_flags 同口径：品类退市的存量自研品同样视同技术老化（防止本行覆盖回 false）
		var cat_dead_m: bool = OperationsSim.is_own_product_sunset(state, data.categories_by_id.get(int(op.get("category_id", -1)), {}), op)
		var is_obsolete: bool = cat_dead_m or age_m >= OperationsSim.product_obsolete_age(max_life)
		op["obsolete"] = is_obsolete
		if is_obsolete:
			op["ad_tier"] = 0
		var wave_m: int = int(op.get("upgrade_wave_months", 0))
		var wave_mult: float = 1.0 + (float(op.get("upgrade_wave_boost", 0.0)) if wave_m > 0 else 0.0)
		if wave_m > 0:
			op["upgrade_wave_months"] = wave_m - 1
		var hype_m: int = int(op.get("launch_hype_months", 0))
		var hype_mult: float = maxf(0.65, 1.0 + (float(op.get("launch_hype_boost", 0.0)) if hype_m > 0 else 0.0))
		if hype_m > 0:
			op["launch_hype_months"] = hype_m - 1
		var flash_m: int = int(op.get("flash_sale_months", 0))
		var flash_mult: float = 1.55 if flash_m > 0 else 1.0
		var own_end_flash: bool = (flash_m == 1)
		if flash_m > 0:
			op["flash_sale_months"] = flash_m - 1
		var ad_to: int = clampi(int(op.get("ad_tier", 0)), 0, AD_TIERS.size() - 1)
		var ch_idx: int = clampi(int(op.get("sales_channel", 0)), 0, SALES_CHANNELS.size() - 1)
		var ch_info: Dictionary = sales_channel_info(state, ch_idx)
		var slow_dec: bool = (ch_idx == 2) or (int(op.get("weighted_score", 65)) >= 82)
		var aw_op: float = _step_product_awareness(op, ad_to, slow_dec)
		if co_ad_aw_gain > 0.0 and not is_obsolete:
			aw_op = snappedf(minf(100.0, aw_op + co_ad_aw_gain), 0.5)
			op["awareness"] = aw_op
		var prot_drag: Dictionary = OperationsSim.product_piracy_and_defect_drag(state, op)
		var stock: int = int(op.get("stock", 0))
		var raw_u_o: int = 0
		var comp_o: Dictionary = {}
		if stock > 0:
			var score_f: float = 0.72 + float(int(op.get("weighted_score", 65))) / 80.0
			var age_decay: float = 1.05
			var decay_slow: float = clampf(1.0 - float(extra_life) * 0.025, 0.72, 1.0)
			var ref_life: float = 60.0 if String(op.get("kind", "software")) == "hardware" else 66.0
			var life_scale: float = clampf(float(base_life) / ref_life, 0.65, 1.0)
			var peak_end: int = maxi(20, int(round(24.0 * life_scale)))
			var mid_end: int = maxi(peak_end + 12, int(round(48.0 * life_scale)))
			var mid_slope: float = 0.48 / float(mid_end - peak_end)
			var tail_slope: float = 0.022 / life_scale
			if op.has("era_gen") and OperationsSim.category_era_gen(int(op.get("category_id", 0)), state.year) > int(op.get("era_gen", 0)):
				mid_slope *= 1.45
				tail_slope *= 1.45
			if age_m <= peak_end:
				age_decay = 1.05
			elif age_m <= mid_end:
				age_decay = clampf(1.05 - float(age_m - peak_end) * mid_slope * decay_slow, 0.55, 1.05)
			else:
				age_decay = clampf(0.55 - float(age_m - mid_end) * tail_slope * decay_slow, 0.14, 0.55)
			var comp_eval: Dictionary = OperationsSim.own_product_competitiveness(state, data, op)
			op["comp_index"] = int(comp_eval.get("index", 60))
			op["comp_tier"] = String(comp_eval.get("tier", "even"))
			var op_cat_id: int = int(op.get("category_id", 0))
			var op_stance: String = String(op.get("launch_stance", ""))
			var stance_tol_b: float = 0.14 if op_stance == "flagship" else 0.0
			var stance_vol_m: float = float(LAUNCH_STANCES.get(op_stance, {}).get("vol_mult", 1.0))
			var p_tol: float = 1.15 + stance_tol_b + float(comp_eval.get("price_tol_bonus", 0.0)) + (0.10 if _has_cliff_harvest_bonus(state, data, op_cat_id) else 0.0)
			var base_ref := float(market_reference_price(op))
			var price_ratio: float = float(op.get("sell_price", int(base_ref))) / base_ref
			var price_factor: float = price_demand_factor(price_ratio, p_tol)
			var price_tier_o: float = clampf(pow(1600.0 / maxf(450.0, base_ref), 0.43), 0.41, 1.45)
			var ad_boosto: float = float(AD_TIERS[ad_to]["boost"])
			var plat_mkt_o: Dictionary = OperationsSim.tech_platform_bonuses(state, String(op.get("kind", "software")), op_cat_id)
			if ad_to > 0:
				ad_boosto = 1.0 + (ad_boosto - 1.0) * float(plat_mkt_o.get("ad_roi_mult", 1.0))
			var search_cat_m: float = 1.10 if (state.rd_tech_platforms.has("search_bigdata") and op_cat_id in [7, 17, 19]) else 1.0
			var aw_mult_o: float = awareness_multiplier(aw_op)
			var ch_vol_m: float = float(ch_info["vol_mult"])
			var prot_net_m: float = float(prot_drag.get("net_mult", 1.0))
			var mkt_fo: float = float(category_market_info(state, data, op_cat_id)["mult"])
			comp_o = RivalAiSim.category_competition_info(state, op_cat_id, int(op.get("weighted_score", 68)), int(op.get("sell_price", 1000)))
			var base_comp_o: float = float(comp_o.get("comp_factor", 1.0)) + (0.06 if _category_effect_active(state.standards_held, "until_turn", state.turn_index, op_cat_id) else 0.0)
			var std_pen_o: float = 0.90 if _category_effect_active(state.standard_wars, "demand_penalty_until", state.turn_index, op_cat_id) else 1.0
			var comp_of: float = base_comp_o * float(comp_eval.get("demand_mult", 1.0)) * std_pen_o
			# 对外专利授权给友商后，每授权 1 家稀释自有直销量 -14%（真实权衡授权现金与终端市占）
			var pat_lic_cnt: int = (op.get("patent_licensed_rivals", []) as Array).size()
			var pat_dilute: float = maxf(0.72, 1.0 - float(pat_lic_cnt) * 0.14)
			var suite_mult: float = 1.0 + float(suite_cat_map.get(op_cat_id, 0.0))
			var eco_shield_m: float = (1.0 + IndustrySim.ecosystem_demand_shield(state)) * (1.0 + IndustrySim.wonder_demand_bonus(state))
			var strat_sales_m: float = (1.0 + float(strat_b_mkt.get("sales_mult_bonus", 0.0))) * strat_vol_m
			var raw_fo: float = 24.0 * mkt_era_scale * price_tier_o * sales_mult * strat_sales_m * stance_vol_m * score_f * age_decay * price_factor * comp_of * mkt_fo * ad_boosto * search_cat_m * aw_mult_o * ch_vol_m * prot_net_m * eco_mult * eco_shield_m * suite_mult * flash_mult * district_traffic_mult * wave_mult * hype_mult * pat_dilute * season_mult * rng.randf_range(0.94, 1.15)
			# 与代理同口径：Pass 1 保留未截断原始期望需求参与同品类排位，Pass 1.5 叠加蚕食后再按库存上限截断
			raw_u_o = maxi(1, roundi(raw_fo * generation_demand_factor(state, op)))
			# 软件盗版高发预警（每 8 月最多提示一次，引导升级反盗版加密）
			var p_drag_val: float = float(prot_drag.get("piracy_pct", 0.0))
			if p_drag_val >= 0.07 and (state.turn_index - int(op.get("last_piracy_alert_turn", -99))) >= 8:
				op["last_piracy_alert_turn"] = state.turn_index
				events.append({
					"type": "piracy_alert",
					"room": "sales",
					"title": "盗版分流预警",
					"text": "海淀街头出现【%s】盗版拷贝，正版销量遭分流 -%d%%！建议在自研图鉴升级反盗版加密防护。" % [String(op.get("name", "")), int(round(p_drag_val * 100.0))],
				})
		var mandate_load_o: float = float(V38StrategySim.mandate_modifiers(state).get("store_load_mult", 1.0))
		var eff_load_r_o: float = float(ch_info["store_load_ratio"]) * float(strat_b_mkt.get("ecom_store_load_mult", 1.0)) * mandate_load_o
		own_plans.append({"op": op, "cat_id": int(op.get("category_id", 0)), "age_m": age_m, "max_life": max_life, "raw": raw_u_o, "load_ratio": eff_load_r_o, "comp": comp_o, "ch": ch_info, "end_flash": own_end_flash})

	# Pass 1.5（A3-e M11）：同品类 SKU 按需求降序蚕食 1/(1+0.65*(k-1)) + 代理货架注意力稀释
	var cat_buckets: Dictionary = {}
	var elapsed_months := state.turn_index - (state.start_year - 1984) * 12 + 1
	var saturated_categories := 0
	var ag_rank_map := _add_demand_plans(cat_buckets, ag_plans, true)
	_add_demand_plans(cat_buckets, own_plans, false)
	var reach_store_cnt: int = EstateSim.sites_by_role(state, "store").size()
	var reach_sales_cnt: int = int(TalentSim.room_power(state, "sales").get("count", 0))
	var base_reach_m: float = 1.0 + float(maxi(0, reach_store_cnt - 1)) * 0.25 + minf(0.45, float(maxi(0, reach_sales_cnt - 2)) * 0.06) + float(state.company_ad_tier) * 0.20
	for bucket in cat_buckets.values():
		var asked := 0
		var max_cat_ad: int = 0
		for rk in range(bucket.size()):
			var entry_b: Dictionary = bucket[rk] as Dictionary
			var c_mult: float = category_cannibalization_mult(rk + 1)
			var idx_b: int = int(entry_b["idx"])
			if bool(entry_b["is_ag"]):
				var ag_p: Dictionary = ag_plans[idx_b] as Dictionary
				var ag_rk_i: int = ag_rank_map[idx_b]
				# 1984–1992 走货架注意力 ag_attn_mult；1993–1995 两年平滑过渡至尾席权重 port_m
				var shelf_m: float = agency_effective_shelf_mult(state, ag_rk_i, -1, mkt_ctx.shelf_capacity)
				var ag_adj: int = maxi(1, int(round(float(int(ag_p["raw"])) * c_mult * shelf_m * float(ag_p.get("jitter", 1.0)))))
				ag_p["raw"] = mini(int((ag_p["ag"] as Dictionary).get("stock", 0)), ag_adj)
			else:
				var ow_p: Dictionary = own_plans[idx_b] as Dictionary
				var ow_op_d: Dictionary = ow_p["op"] as Dictionary
				max_cat_ad = maxi(max_cat_ad, clampi(int(ow_op_d.get("ad_tier", 0)), 0, 2))
				var ow_adj: int = maxi(1, int(round(float(int(ow_p["raw"])) * c_mult)))
				ow_p["raw"] = mini(int(ow_op_d.get("stock", 0)), ow_adj)
				asked += int(ow_p.raw)
		var reach := category_reach_ratio(asked, mkt_era_scale, elapsed_months, base_reach_m + float(max_cat_ad) * 0.22)
		if reach < 1.0:
			saturated_categories += 1
			for entry in bucket:
				if not entry.is_ag:
					var plan: Dictionary = own_plans[entry.idx]
					plan.raw = roundi(int(plan.raw) * reach)
	var mandate_load_ag: float = float(V38StrategySim.mandate_modifiers(state).get("store_load_mult", 1.0))
	for ag_l in ag_plans:
		var r_al: int = int((ag_l as Dictionary)["raw"])
		if r_al > 0:
			total_store_load += maxi(1, int(round(float(r_al) * mandate_load_ag))) if absf(mandate_load_ag - 1.0) > 0.0001 else r_al
	for ow_l in own_plans:
		var ow_ld: Dictionary = ow_l as Dictionary
		var r_ol: int = int(ow_ld["raw"])
		if r_ol > 0:
			total_store_load += maxi(1, int(round(float(r_ol) * float(ow_ld.get("load_ratio", 1.0)))))

	# Pass 2：卖场总容量作为真实软天花板（采用联销/全国分销的自研新品可由外部渠道分担客流负载）
	var cap_scale: float = 1.0
	state.last_store_load = total_store_load
	state.last_store_cap = store_cap
	if total_store_load > store_cap and total_store_load > 0:
		cap_scale = float(store_cap) / float(total_store_load)
		state.last_store_overflow_pct = clampi(int(round((float(total_store_load - store_cap) / float(store_cap)) * 100.0)), 1, 999)
	else:
		state.last_store_overflow_pct = 0

	var month_rev: int = 0
	var month_cogs: int = 0
	var month_units: int = 0
	var agency_rev_total: int = 0
	var own_sw_rev_total: int = 0
	var own_hw_rev_total: int = 0
	var recent_sales := 0
	var original_units := 0
	var own_salvage_total: int = 0
	var std_loss_royalty_fee: int = 0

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
			var sold_cost := GameState.consume_stock_cost(ag, true, sold)
			month_cogs += sold_cost
			AgencyCareer.record_sale(state, ag, sold, rev, sold_cost)
			ag["last_month_sold"] = sold
			if sold < stock:
				ag["in_stock_demand"] = sold
			ag["market_share_pct"] = int(comp_ag.get("share_pct", 30))
			ag["top_rival"] = String(comp_ag.get("top_rival_name", ""))
			var prev_tier: int = int(agency_tier_info(ag).get("tier", 1))
			ag["total_sold"] = int(ag.get("total_sold", 0)) + sold
			ag["total_revenue"] = int(ag.get("total_revenue", 0)) + rev
			_record_vendor_sales(state, ag, sold)
			var ck_ag: String = str(int(ag.get("category_id", 0)))
			if state.category_markets.has(ck_ag):
				var crec_ag: Dictionary = state.category_markets[ck_ag]
				crec_ag["agency_sold"] = int(crec_ag.get("agency_sold", 0)) + sold
			var next_tier_info: Dictionary = agency_tier_info(ag)
			if int(next_tier_info.get("tier", 1)) > prev_tier:
				events.append({
					"type": "agency_tier_up",
					"room": "sales",
					"title": "厂商渠道授权晋级",
					"text": "凭借出色出货表现，【%s】晋升为「%s」（进货返点 -%d%% · 客流信任 +%d%%）！" % [
						String(ag.get("name", "")),
						String(next_tier_info["label"]),
						int(round(float(next_tier_info["restock_disc"]) * 100.0)),
						int(round(float(next_tier_info["sales_bonus"]) * 100.0)),
					],
				})
			month_rev += rev
			agency_rev_total += rev
			month_units += sold
			if _category_effect_active(state.standard_wars, "loser_until", state.turn_index, int(ag.get("category_id", 0))):
				std_loss_royalty_fee += int(round(float(rev) * 0.02))
		else:
			ag["last_month_sold"] = 0
		if bool(item.get("end_flash", false)):
			finish_flash_sale(ag)
		var left: int = int(ag.get("months_left", 12)) - 1
		if is_retired_era:
			left = mini(left, 2)
			if int(ag.get("stock", 0)) <= 0:
				left = 0
		ag["months_left"] = left
		kept_agencies.append({"ag": ag, "retired": is_retired_era})

	# 2. 自研产品结算与生命周期退市
	var kept_own: Array = []
	for item_o in own_plans:
		var op: Dictionary = item_o["op"]
		var age_m: int = int(item_o["age_m"])
		var max_life: int = int(item_o["max_life"])
		var raw_u_o: int = int(item_o["raw"])
		var comp_o: Dictionary = item_o["comp"]
		var ch_o: Dictionary = item_o["ch"]
		var stock: int = int(op.get("stock", 0))
		if raw_u_o > 0 and stock > 0:
			var load_r: float = float(item_o.get("load_ratio", ch_o.get("store_load_ratio", 1.0)))
			var eff_scale: float = (1.0 - load_r) + load_r * cap_scale
			var sold: int = mini(stock, maxi(1, int(floor(float(raw_u_o) * eff_scale)))) if cap_scale < 1.0 else mini(stock, raw_u_o)
			var fee_r_o: float = float(ch_o.get("fee_rate", 0.0))
			var net_unit_p: int = int(round(float(int(op.get("sell_price", 1000))) * (1.0 - fee_r_o)))
			var is_saas_op: bool = String(op.get("business_model", "buyout")) == "saas"
			var rev := _sale_revenue(sold, net_unit_p, is_saas_op)
			var cogs_o: int = GameState.consume_stock_cost(op, false, sold)
			var cloud_o := _start_subscription(state, op, sold, rev) if is_saas_op else 0
			var eff_cost_o: int = cloud_o + cogs_o
			if not bool(op.get("acquired_from_rival", false)):
				original_units += sold
				if int(op.get("age_months", 0)) <= 24:
					recent_sales += rev
			month_cogs += cogs_o
			op["last_month_sold"] = sold
			op["last_month_gross_profit"] = rev - eff_cost_o
			if sold < stock:
				op["in_stock_demand"] = sold
			op["store_last_month_sold"] = sold
			op["market_share_pct"] = int(comp_o.get("share_pct", 40))
			op["top_rival"] = String(comp_o.get("top_rival_name", ""))
			op["total_sold"] = int(op.get("total_sold", 0)) + sold
			op["total_revenue"] = int(op.get("total_revenue", 0)) + rev
			op["total_gross_profit"] = int(op.get("total_gross_profit", 0)) + (rev - eff_cost_o)
			var roi_o: Dictionary = own_product_roi(op)
			if bool(roi_o["broken_even"]) and not bool(op.get("roi_break_even_notified", false)) and int(op.get("dev_cost", 0)) > 0:
				op["roi_break_even_notified"] = true
				state.add_reputation(1)
				events.append({
					"type": "own_roi_break_even",
					"room": "sales",
					"title": "自研回本 · %s" % String(op.get("name", "")),
					"text": "自研产品【%s】累计净毛利突破立项投入（%s），正式实现盈利回本，口碑声望 %s！" % [String(op.get("name", "")), ThemeFactory.fmt_compact_money(int(roi_o["dev_cost"])), GameState.fmt_rep_delta(state.rep_last_delta)],
				})
			if bool(roi_o["blockbuster"]) and not bool(op.get("blockbuster_notified", false)) and int(op.get("dev_cost", 0)) > 0:
				op["blockbuster_notified"] = true
				state.add_reputation(2)
				state.add_chronicle("研发回报", "自研产品【%s】累计回报达到立项投入的 3 倍。" % String(op.get("name", "")), false)
				events.append({
					"type": "own_blockbuster",
					"room": "sales",
					"title": "研发回报达标 · %s" % String(op.get("name", "")),
					"text": "【%s】累计回报已达研发投入 %.1f 倍，行业声望 %s！" % [String(op.get("name", "")), float(roi_o["roi_mult"]), GameState.fmt_rep_delta(state.rep_last_delta)],
				})
			# A4 开门红：仅针对玩家首款正式自研上市满 1 月且售罄率 >=90% 或市占 >=50%（防止旧档或首款失败后误播）
			if age_m == 1 and state.total_own_products_launched <= 1 and not bool(op.get("acquired_from_rival", false)) and not state.story_flags.has("first_launch_opening_boom"):
				var sell_through_o: float = float(sold) / float(maxi(1, stock))
				var share_ratio_o: float = float(int(comp_o.get("share_pct", 0))) / 100.0
				if sell_through_o >= 0.90 or share_ratio_o >= 0.50:
					state.story_flags["first_launch_opening_boom"] = true
					state.add_reputation(2)
					state.add_chronicle("首销开门红", "首款自研新品【%s】上市首月即引爆市场（售罄率 %d%% · 市占 %d%%）！" % [
						String(op.get("name", "")), int(round(sell_through_o * 100.0)), int(round(share_ratio_o * 100.0))
					])
					events.append({
						"type": "opening_boom",
						"room": "store",
						"title": "首销开门红 · %s" % String(op.get("name", "")),
						"product_name": String(op.get("name", "")),
						"sell_through_pct": int(round(sell_through_o * 100.0)),
						"share_pct": int(round(share_ratio_o * 100.0)),
						"text": "首款自研【%s】上市首月即卖爆（首月售出 %d 套 · 售罄率 %d%% · 赛道市占 %d%%），中关村渠道争相追单，行业声望 %s！" % [
							String(op.get("name", "")), sold, int(round(sell_through_o * 100.0)), int(round(share_ratio_o * 100.0)), GameState.fmt_rep_delta(state.rep_last_delta)
						],
					})
			month_rev += rev
			if String(op.get("kind", "software")) == "hardware":
				own_hw_rev_total += rev
			else:
				own_sw_rev_total += rev
			month_units += sold
			if _category_effect_active(state.standard_wars, "loser_until", state.turn_index, int(op.get("category_id", 0))):
				std_loss_royalty_fee += int(round(float(rev) * 0.02))
			var ck: String = str(int(op.get("category_id", 0)))
			if state.category_markets.has(ck) and not bool(op.get("acquired_from_rival", false)):
				var crec: Dictionary = state.category_markets[ck]
				crec["prev_units"] = maxi(int(crec.get("prev_units", 0)), int(op["total_sold"]))
				crec["prev_best_q"] = maxi(int(crec.get("prev_best_q", 0)), int(op.get("weighted_score", 0)))
		else:
			op["last_month_sold"] = 0
			op["last_month_gross_profit"] = 0
			op["store_last_month_sold"] = 0
		# 签约月为第 1 月，满 12 个月才计续费。旧存档按已记录月龄继续。
		if String(op.get("business_model", "buyout")) == "saas":
			var cohorts_s: Array = op.get("saas_cohorts", []) as Array
			var paying: float = float(op.get("saas_paying_subs", 0.0))
			var kept_coh: Array = []
			for coh_v in cohorts_s:
				var coh: Dictionary = coh_v as Dictionary
				var ca := state.turn_index - int(coh.signed_turn) if coh.has("signed_turn") else int(coh.get("age", 0)) + 1
				coh["age"] = ca
				if ca >= 12:
					paying += float(coh.get("subs", 0.0))
				else:
					kept_coh.append(coh)
			op["saas_cohorts"] = kept_coh
			# 保留分销与政企大单沉淀的真实付费订户池，仅按月自然流失率 h_churn 收敛（防止零售单月断货或衰退期直接削顶抹掉存量订户）
			paying = minf(500000.0, paying)
			var h_churn: float = 0.055 if state.rd_tech_platforms.has("saas_engine") else 0.070
			if bool(state.story_flags.get("v38_copilot_saas", false)):
				h_churn -= 0.01
			if int(op.get("bug_risk", 0)) > 12:
				h_churn = 0.20
			if (state.turn_index - int(op.get("last_patch_turn", state.turn_index))) > 18:
				h_churn = minf(0.35, h_churn + 0.04)
			h_churn = clampf(h_churn, 0.04, 0.35)
			paying *= (1.0 - h_churn)
			op["saas_paying_subs"] = paying
			var mrr_ref_p: int = maxi(100, mini(int(op.get("sell_price", 1000)), int(op.get("base_price", op.get("sell_price", 1000)))))
			var net_mrr: int = int(round(paying * 0.050 * float(mrr_ref_p)))
			op["saas_mrr_last"] = net_mrr
			if net_mrr > 0:
				state.cash += net_mrr
				state.record_ledger("other_operating_rev", net_mrr)
				op["total_revenue"] = int(op.get("total_revenue", 0)) + net_mrr
				op["total_gross_profit"] = int(op.get("total_gross_profit", 0)) + net_mrr
				op["last_month_gross_profit"] = int(op.get("last_month_gross_profit", 0)) + net_mrr
		if (age_m >= max_life and int(op.get("stock", 0)) <= 0) or age_m >= max_life + 12:
			var salv_own: int = OperationsSim.salvage_own_product_stock(state, op)
			# salvage_own_product_stock 已入账 cash/total_revenue/sales_revenue，此处仅累计供月度摘要展示，绝不重复加进 month_rev
			own_salvage_total += salv_own
			OperationsSim._purge_orders_for_own_product(state, int(op.get("id", -1)))
			var salv_txt: String = "（剩余库存按 5 折折价回收 ¥%d）" % salv_own if salv_own > 0 else ""
			events.append({
				"type": "own_product_retired",
				"room": "sales",
				"title": "自研老品功成退市",
				"text": "自研产品【%s】历经 %d 个月市场洗礼已随技术换代正式停产退市%s，建议在研发中心推出迭代新品！" % [String(op.get("name", "")), age_m, salv_txt],
			})
		else:
			kept_own.append(op)
	state.own_products = kept_own

	# 锁定真实零售口径，不混入下游分销、手动交单和退市回收。
	var retail := {"volume": month_units, "original": original_units, "margin": month_rev - month_cogs}

	# 2.5 下游自研分销代理商批量提货结算（不挤占自有门店吞吐上限，直接计入自研销量与毛利）
	var dist_res: Dictionary = _settle_distributors_monthly(state, data, rng, events, season_mult)
	# 特卖末月的门店与下游共用促销价，全部结算后恢复原价。
	for plan in own_plans:
		if plan.end_flash:
			finish_flash_sale(plan.op)
	var dist_rev: int = int(dist_res.get("revenue", 0))
	var dist_u: int = int(dist_res.get("units", 0))
	month_rev += dist_rev
	own_sw_rev_total += int(dist_res.get("sw_revenue", dist_rev))
	own_hw_rev_total += int(dist_res.get("hw_revenue", 0))
	month_cogs += int(dist_res.get("cogs", 0))
	month_units += dist_u

	# 先将本月门店销售与渠道分销回款入账，再处理代理自动续约与到期清退（避免当月有回款却误判现金不足断约）
	if month_rev > 0:
		state.cash += month_rev
		state.total_revenue += month_rev
		state.record_ledger("sales_revenue", month_rev)
		state.record_ledger("sales_cogs", month_cogs)
	# 分销回款有独立事件。门店飘字和销售通知只展示零售部分。
	var store_rev := month_rev - dist_rev
	if store_rev > 0:
		var ov_tip: String = "（客流溢出 %d%%，可扩建卖场或升级展厅）" % state.last_store_overflow_pct if state.last_store_overflow_pct > 0 else ""
		events.append({
			"type": "store_sales",
			"room": "sales",
			"title": "门店月度回款",
			"amount": store_rev,
			"units": retail.volume,
			"overflow_pct": state.last_store_overflow_pct,
			"text": "本月门店共售出 %d 台/套，入账 ¥%d！%s" % [retail.volume, store_rev, ov_tip],
		})
	if std_loss_royalty_fee > 0:
		state.cash -= std_loss_royalty_fee
		state.record_ledger("operating_expense", std_loss_royalty_fee)
		events.append({
			"type": "standard_royalty_paid",
			"room": "boss",
			"title": "行业标准授权费缴纳",
			"amount": std_loss_royalty_fee,
			"text": "因行业标准战失利，本月按受罚赛道营收 2%% 向标准持标阵营缴纳授权费 %s。" % ThemeFactory.fmt_compact_money(std_loss_royalty_fee),
		})
	month_rev += own_salvage_total

	var final_agencies: Array = []
	var reserve := _auto_ops_safe_reserve(state, data) if not renew_managed.is_empty() else 0
	for ag_rec in kept_agencies:
		var ag: Dictionary = ag_rec["ag"]
		var is_retired_era: bool = bool(ag_rec["retired"])
		var left: int = int(ag.get("months_left", 0))
		var ag_key: String = "ag:%d" % int(ag.get("pid", -1))
		if not is_retired_era and not bool(ag.get("no_renew", false)) and state.auto_renew_active() and renew_managed.has(ag_key) and left <= 1:
			var pid := int(ag.pid)
			var fee := agency_renew_fee(data.catalog_by_pid.get(pid, {}), ag, state)
			var r_auto := {}
			if _agency_sale_window(state, data, ag) > left + 1 and state.cash - fee >= reserve:
				r_auto = renew_agency(state, data, pid)
			elif left == 1:
				var reason := "即将停产，建议清仓" if _agency_sale_window(state, data, ag) <= left + 1 else "预留运营资金后不足以支付续约费 ¥%d" % fee
				events.append({"type": "agency_warning", "room": "sales", "title": "暂缓自动续约", "text": "「%s」剩 1 个月。%s，可在货架手动处理。" % [ag.name, reason]})
			if bool(r_auto.get("ok", false)):
				left = int(ag.get("months_left", 12))
				events.append({
					"type": "agency_renewed",
					"room": "sales",
					"title": "代理自动续约",
					"cost": int(r_auto.get("fee", 0)),
					"text": String(r_auto.get("msg", "")),
				})
		if left <= 0:
			var rem_stk: int = maxi(0, int(ag.get("stock", 0)))
			var salvage_cash: int = 0
			if rem_stk > 0:
				salvage_cash = rem_stk * agency_salvage_unit(ag)
				var salv_cogs: int = GameState.consume_stock_cost(ag, true, rem_stk)
				state.cash += salvage_cash
				state.total_revenue += salvage_cash
				state.record_ledger("sales_revenue", salvage_cash)
				state.record_ledger("sales_cogs", salv_cogs)
				month_rev += salvage_cash
				month_cogs += salv_cogs
			var salv_note: String = "（余货 %d 台按 6.5 折折价回收 ¥%d）" % [rem_stk, salvage_cash] if salvage_cash > 0 else ""
			events.append({
				"type": "agency_retired" if is_retired_era else "agency_expired",
				"room": "sales",
				"title": "时代淘汰下架" if is_retired_era else "代理合同到期",
				"text": ("【%s】已随技术换代正式停产淘汰，现已从货架下架。%s" % [String(ag.get("name", "")), salv_note]) if is_retired_era else ("【%s】代理期满，已自动终止合作。%s" % [String(ag.get("name", "")), salv_note]),
			})
		else:
			if left == 2 and (is_retired_era or not bool(ag.get("no_renew", false))):
				events.append({
					"type": "agency_warning",
					"room": "sales",
					"title": "停产清仓预警" if is_retired_era else "代理即将到期",
					"text": "【%s】已停产淘汰，剩余 2 个月清仓（可一键 65%% 折价清仓）。" % String(ag.get("name", "")) if is_retired_era else "【%s】仅剩 2 个月代理期，请及时续约。" % String(ag.get("name", "")),
				})
			final_agencies.append(ag)
	state.agencies = final_agencies

	# 3. 订单到期先转 7 折迟交并保留 2 个月；迟交仍不履约才最终失效。
	# 关联产品已下架的僵尸订单直接清理，不误报为经营损失。
	var active_orders: Array = []
	var late_cnt: int = 0
	var late_discount_loss: int = 0
	var late_recoverable_rev: int = 0
	var expired_cnt: int = 0
	var expired_rev: int = 0
	for od in state.pending_orders:
		var exp_in: int = int(od.get("expires_in", 1)) - 1
		var prod_alive: bool = not _find_product_by_key(state, String(od.get("product_key", ""))).is_empty()
		if not prod_alive:
			continue
		if exp_in > 0:
			od["expires_in"] = exp_in
			active_orders.append(od)
		elif not bool(od.get("late", false)):
			var old_unit_price: int = maxi(1, int(od.get("unit_price", 1)))
			var late_unit_price: int = maxi(1, int(round(float(old_unit_price) * 0.70)))
			od["original_unit_price"] = int(od.get("original_unit_price", old_unit_price))
			od["unit_price"] = late_unit_price
			od["late"] = true
			od["late_since_turn"] = state.turn_index
			od["expires_in"] = 2
			active_orders.append(od)
			late_cnt += 1
			# 折让与可回款金额按实际到账口径（自研品扣销售渠道让利），与卖场订单页展示一致
			late_discount_loss += order_payout(state, od, old_unit_price) - order_payout(state, od, late_unit_price)
			late_recoverable_rev += order_payout(state, od, late_unit_price)
		else:
			expired_cnt += 1
			expired_rev += order_payout(state, od)
	state.pending_orders = active_orders
	if late_cnt > 0:
		var late_tip: String = "（可开启「供销托管」自动交付，或在卖场订单页一键交付）" if not state.auto_orders_active() else "（托管会按剩余期限优先处理；超出管理容量或触及现金安全垫的订单仍需手动安排）"
		events.append({
			"type": "orders_late",
			"room": "sales",
			"title": "订单转为迟交 · 7 折保留 2 个月",
			"count": late_cnt,
			"discount_loss": late_discount_loss,
			"recoverable_revenue": late_recoverable_rev,
			"text": "本月有 %d 笔订单未按期交付，已转为 7 折迟交并保留 2 个月，折让约 %s；现在履约仍可回款 %s。%s" % [late_cnt, ThemeFactory.fmt_compact_money(late_discount_loss), ThemeFactory.fmt_compact_money(late_recoverable_rev), late_tip],
		})
	if expired_cnt > 0:
		var tip_od: String = "（可开启「供销托管」自动交付，或在卖场订单页一键交付）" if not state.auto_orders_active() else "（部分订单因库存/现金安全垫或管理部托管上限未能自动交付，可增招管理部员工或手动补齐）"
		events.append({
			"type": "orders_expired",
			"room": "sales",
			"title": "迟交订单最终失效",
			"count": expired_cnt,
			"lost_revenue": expired_rev,
			"text": "本月有 %d 笔迟交订单仍未交付，已最终失效，错失回款约 %s。%s" % [expired_cnt, ThemeFactory.fmt_compact_money(expired_rev), tip_od],
		})

	_spawn_monthly_orders(state, rng, events, data)
	return {
		"retail": retail,
		"saturated_categories": saturated_categories,
		"recent_product_sales": recent_sales + int(dist_res.get("recent_sales", 0)),
		"revenue": month_rev,
		"store_retail_rev": store_rev,
		"agency_rev": agency_rev_total,
		"own_sw_rev": own_sw_rev_total,
		"own_hw_rev": own_hw_rev_total,
		"own_rev": own_sw_rev_total + own_hw_rev_total,
		"cogs": month_cogs,
		"units": month_units,
		"dist_rev": dist_rev,
		"dist_units": dist_u,
		"overflow_pct": state.last_store_overflow_pct,
		"sales_mult": snappedf(sales_mult, 0.01),
		"district_mult": snappedf(district_traffic_mult, 0.01),
		"biz_bonus": snappedf(biz_bonus, 0.02),
		"fac_sales_bonus": snappedf(fac_sales_bonus, 0.02),
	}


static func _pick_weighted_order_item(pool: Array, rng: RandomNumberGenerator) -> Dictionary:
	var w_sum: float = 0.0
	for it in pool:
		w_sum += maxf(0.1, float((it as Dictionary).get("weight", 1.0)))
	var roll: float = rng.randf_range(0.0, w_sum)
	var acc: float = 0.0
	for it2 in pool:
		acc += maxf(0.1, float((it2 as Dictionary).get("weight", 1.0)))
		if roll <= acc:
			return it2 as Dictionary
	return pool[pool.size() - 1] as Dictionary


static func _spawn_monthly_orders(state: GameState, rng: RandomNumberGenerator, events: Array, data: DataLoader = null) -> void:
	var pool: Array = []
	var ord_ag_sref: int = agency_attention_capacity(state)
	var ord_ag_idx: int = 0
	for ag in state.agencies:
		if bool(ag.get("retired", false)):
			continue
		var fair_ag: int = mini(int(ag["sell_price"]), int(round(float(int(ag.get("retail_price", ag["sell_price"]))) * 1.25)))
		var ag_t_lv: int = int(agency_tier_info(ag).get("tier", 1))
		var ord_shelf_m: float = agency_effective_shelf_mult(state, ord_ag_idx, -1, ord_ag_sref)
		var ag_w: float = (1.0 + float(ag_t_lv - 1) * 0.45 + (1.0 if bool(ag.get("exclusive", false)) else 0.0)) * ord_shelf_m
		ord_ag_idx += 1
		var ag_cs: int = clampi(int(ag.get("quality", 55)) + (16 if bool(ag.get("exclusive", false)) else 8), 40, 95)
		pool.append({"key": "ag:%d" % int(ag["pid"]), "name": String(ag["name"]), "price": fair_ag, "weight": ag_w, "comp_score": ag_cs})
	for op in state.own_products:
		if bool(op.get("obsolete", false)):
			continue
		var base_op := market_reference_price(op)
		# 机构招标单价受市场公允价上限约束（最高 1.35× base_price），叠加加密狗/联保认证政企溢价
		var fair_op: int = mini(int(op["sell_price"]), int(round(float(base_op) * 1.35)))
		var prot_t_bonus: float = float(OperationsSim.product_piracy_and_defect_drag(state, op).get("tender_bonus", 0.0))
		var ci_op: Dictionary = OperationsSim.own_product_competitiveness(state, data, op)
		pool.append({
			"key": "own:%d" % int(op["id"]),
			"name": String(op["name"]),
			"price": int(round(float(fair_op) * (1.0 + prot_t_bonus))),
			"weight": float(ci_op.get("order_weight", 1.2)),
			"comp_score": int(ci_op.get("index", 65)),
		})
	if pool.is_empty():
		return

	var clients: Array = ["海淀高校采购办", "中关村企服中心", "京西机电研究所", "华北金融信息部", "北京设计院", "京郊石化信息处"]
	var tender_client: String = "重点部委集中招标"
	if state.year >= 2020:
		clients = ["北京智算中心采购部", "亦庄自动驾驶实验室", "华北云底座集采中心", "海淀信创政务专班", "京津冀数字电网研究院", "中关村科学城创新联盟"]
		tender_client = "国家级智算与信创集采招标"
	elif state.year >= 2010:
		clients = ["中关村软件园云服务部", "华北互联网数据中心", "京城智慧政务信息办", "首都移动终端渠道联盟", "金融科技灾备中心", "全国高校数字化校园办"]
		tender_client = "全国智慧城市与云平台集采招标"
	elif state.year >= 1998:
		clients = ["首都电信宽带工程部", "国有商业银行科技部", "海淀软件外包产业园", "全国门户网站机房采购部", "北京地铁信息化指挥部", "中关村科技园区管委"]
		tender_client = "国家金字工程重点集采招标"
	# 普通大宗单（最多保持 4 单，按产品竞争力与独家总代权重智能派单）
	var mkt_ord_scale: float = EstateSim.era_market_scale(state.year)
	if state.pending_orders.size() < 4:
		var item: Dictionary = _pick_weighted_order_item(pool, rng)
		var qty: int = _clean_batch_qty(float(14 + (state.turn_index % 3) * 8) * mkt_ord_scale, 6)
		var price: int = int(round(float(item["price"]) * rng.randf_range(0.96, 1.05)))
		var od: Dictionary = {
			"id": state.next_order_id,
			"kind": "order",
			"client_name": String(clients[rng.randi_range(0, clients.size() - 1)]),
			"product_key": String(item["key"]),
			"product_name": String(item["name"]),
			"qty": qty,
			"unit_price": price,
			"comp_score": int(item.get("comp_score", 65)),
			"expires_in": 2,
		}
		state.next_order_id += 1
		state.pending_orders.append(od)

	# 大客户招标单（基础每隔 2 月必刷 + 中央商办大道 & 战略管理部提升额外刷新率，总部三阶与商办红利期提升大单成交价）
	var dist_o: Dictionary = EstateSim.district_bonus_summary(state, data)
	var mgmt_o: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var tier_o: Dictionary = EstateSim.office_tier_bonuses(state)
	var strat_o: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var extra_tender_prob: float = clampf(float(dist_o.get("office_tender_bonus", 0.0)) + float(mgmt_o.get("tender_bonus", 0.0)) + float(strat_o.get("tender_prob_bonus", 0.0)), 0.0, 0.65)
	var spawn_tender: bool = (state.turn_index % 2 == 1) or (rng.randf() < extra_tender_prob)
	if spawn_tender and state.pending_orders.size() < 4:
		var item2: Dictionary = _pick_weighted_order_item(pool, rng)
		var is_own_t: bool = String(item2["key"]).begins_with("own:")
		var xc_qty_m: float = float(strat_o.get("tender_qty_mult", 1.0)) if is_own_t else 1.0
		var xc_price_b: float = float(strat_o.get("tender_price_bonus", 0.0)) if is_own_t else 0.0
		var qty2: int = _clean_batch_qty(float(45 + (state.turn_index % 4) * 20) * mkt_ord_scale * xc_qty_m, 18)
		var tender_price_mult: float = 1.0 + float(dist_o.get("office_tender_price_bonus", 0.0)) + float(tier_o.get("tender_price_bonus", 0.0)) + float(state.founder_talent().get("tender_price_bonus", 0.0)) + xc_price_b
		var price2: int = int(round(float(item2["price"]) * rng.randf_range(1.04, 1.12) * tender_price_mult))
		var tender: Dictionary = {
			"id": state.next_order_id,
			"kind": "tender",
			"client_name": tender_client,
			"product_key": String(item2["key"]),
			"product_name": String(item2["name"]),
			"qty": qty2,
			"unit_price": price2,
			"comp_score": int(item2.get("comp_score", 68)),
			"expires_in": 2,
		}
		state.next_order_id += 1
		state.pending_orders.append(tender)
		events.append({
			"type": "tender_arrived",
			"room": "mgmt",
			"title": "大客户招标邀请",
			"text": "收到【%s】×%d 台重点招标（单价 ¥%d，可在卖场选择直接交付或加价 +12%% 冲标）！" % [String(tender["product_name"]), qty2, price2],
		})
