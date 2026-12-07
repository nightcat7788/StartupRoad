class_name FactorySim
extends RefCounted

# 中关村生产工厂核心模拟：自有硬件低成本量产排产 + 承接中关村外部硬件代工（OEM）订单赚钱

const OEM_TEMPLATES_80S: Array = [
	{"name": "双排汉卡电路板焊接代工", "cat": 11, "units": 140, "fee": 95},
	{"name": "360K/720K 软驱外壳与组装", "cat": 8, "units": 160, "fee": 88},
	{"name": "针式打印机机械走纸组件", "cat": 7, "units": 120, "fee": 125},
	{"name": "8088/286 兼容机主板贴片", "cat": 15, "units": 180, "fee": 115},
]

const OEM_TEMPLATES_90S: Array = [
	{"name": "SVGA 加速显卡板卡代工", "cat": 9, "units": 200, "fee": 135},
	{"name": "4X/8X 光驱整机装配线", "cat": 13, "units": 220, "fee": 120},
	{"name": "586 兼容机机箱主板集成", "cat": 15, "units": 240, "fee": 150},
	{"name": "高速通讯 Modem 调制器代工", "cat": 12, "units": 180, "fee": 140},
]

const OEM_TEMPLATES_00S: Array = [
	{"name": "17寸液晶显示模组精密装配", "cat": 7, "units": 240, "fee": 280},
	{"name": "DVD/刻录光驱高速主轴装配", "cat": 13, "units": 260, "fee": 240},
	{"name": "企业级宽带路由与网卡主板贴片", "cat": 10, "units": 220, "fee": 310},
	{"name": "轻薄笔记本主板精密 SMT 产线", "cat": 15, "units": 200, "fee": 360},
]

const OEM_TEMPLATES_10S: Array = [
	{"name": "国产智能手机主板 SMT 精密贴片", "cat": 18, "units": 300, "fee": 460},
	{"name": "高速 SATA/NVMe 固态硬盘封测线", "cat": 13, "units": 280, "fee": 420},
	{"name": "数据中心云服务器机箱背板集成", "cat": 15, "units": 240, "fee": 540},
	{"name": "智能穿戴与无线蓝牙模组组装", "cat": 7, "units": 320, "fee": 380},
]

const OEM_TEMPLATES_20S: Array = [
	{"name": "国产旗舰手机整机精密总装线", "cat": 18, "units": 320, "fee": 680},
	{"name": "AI 算力加速卡液冷散热与板卡代工", "cat": 20, "units": 240, "fee": 980},
	{"name": "自主架构国产服务器主板测试线", "cat": 16, "units": 260, "fee": 820},
	{"name": "企业级 PCIe 5.0 固态存储封装线", "cat": 13, "units": 280, "fee": 720},
]


static func available_capacity(state: GameState) -> int:
	return maxi(0, EstateSim.total_factory_capacity(state) - state.factory_used_this_month)


static func spawn_monthly_oem_contracts(state: GameState, _data: DataLoader, rng: RandomNumberGenerator) -> void:
	state.oem_contracts.clear()
	var pool: Array = OEM_TEMPLATES_80S
	if state.year >= 2018:
		pool = OEM_TEMPLATES_20S
	elif state.year >= 2009:
		pool = OEM_TEMPLATES_10S
	elif state.year >= 2000:
		pool = OEM_TEMPLATES_00S
	elif state.year >= 1993:
		pool = OEM_TEMPLATES_90S
	var used_idx: Dictionary = {}
	var target_n: int = mini(3, pool.size())
	var attempts: int = 0
	while state.oem_contracts.size() < target_n and attempts < 16:
		attempts += 1
		var pi: int = rng.randi_range(0, pool.size() - 1)
		if used_idx.has(pi):
			continue
		used_idx[pi] = true
		var tmpl: Dictionary = pool[pi]
		var client: String = "海淀机电研究所"
		var act_rvs: Array = RivalAiSim.active_rivals(state)
		if not act_rvs.is_empty():
			client = String(act_rvs[rng.randi_range(0, act_rvs.size() - 1)]["name"])
		var cap_scale: float = EstateSim.era_capacity_scale(state.year)
		var units: int = int(round(float(int(tmpl["units"])) * cap_scale * rng.randf_range(0.85, 1.25) / 10.0)) * 10
		var gross_fee: int = int(round(float(int(tmpl["fee"])) * rng.randf_range(0.92, 1.16)))
		var gross_total: int = units * gross_fee
		var mat_cost: int = int(round(float(gross_total) * 0.55))
		var profit: int = maxi(2000, gross_total - mat_cost)
		state.oem_contracts.append({
			"id": state.next_oem_id,
			"client_name": client,
			"item_name": String(tmpl["name"]),
			"category_id": int(tmpl["cat"]),
			"units": units,
			"fee_per_unit": gross_fee,
			"gross_total": gross_total,
			"material_cost": mat_cost,
			"total_profit": profit,
			"rep_gain": 1,
		})
		state.next_oem_id += 1


static func accept_oem_contract(state: GameState, contract_id: int) -> Dictionary:
	var total_cap: int = EstateSim.total_factory_capacity(state)
	if total_cap <= 0:
		return {"ok": false, "msg": "您尚未在中关村工业制造基地开设【生产工厂】，请先在【地图】租建工厂！"}
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	if int(lab_info.get("count", 0)) <= 0:
		return {"ok": false, "msg": "硬件 OEM 代工至少需要 1 名工程技术人员（研发室）把关品控与工艺，请先招募技术人员！"}
	for i in range(state.oem_contracts.size()):
		var c: Dictionary = state.oem_contracts[i]
		if int(c.get("id", -1)) != contract_id:
			continue
		var units: int = int(c.get("units", 100))
		var avail: int = available_capacity(state)
		if avail < units:
			return {"ok": false, "msg": "本月工厂空闲产能不足（需 %d / 仅剩 %d 台），请扩建工厂或下月再接！" % [units, avail]}
		var profit: int = int(c.get("total_profit", 0))
		# 每月通过 OEM 代工最多累积 +1 声望（首单生效），避免单月接 3 单高速刷满声望
		var rep_g: int = int(c.get("rep_gain", 1)) if state.factory_used_this_month == 0 else 0
		state.factory_used_this_month += units
		state.cash += profit
		state.total_revenue += profit
		state.total_oem_profit += profit
		state.record_ledger("other_operating_rev", profit)
		if rep_g > 0:
			state.reputation = mini(100, state.reputation + rep_g)
		state.oem_contracts.remove_at(i)
		var rep_txt: String = "，声望 +%d" % rep_g if rep_g > 0 else ""
		return {
			"ok": true,
			"msg": "工厂圆满完成 %s【%s】×%d 代工，净赚加工费 ¥%d%s！" % [String(c["client_name"]), String(c["item_name"]), units, profit, rep_txt],
			"profit": profit,
		}
	return {"ok": false, "msg": "该代工委托已被其他厂商接走。"}


static func accept_best_oem_fill(state: GameState) -> Dictionary:
	var total_cap: int = EstateSim.total_factory_capacity(state)
	if total_cap <= 0:
		return {"ok": false, "msg": "请先在【地图】租建【生产工厂】！"}
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	if int(lab_info.get("count", 0)) <= 0:
		return {"ok": false, "msg": "硬件 OEM 代工至少需要 1 名研发技术人员把关品控。"}
	var sorted_c: Array = state.oem_contracts.duplicate()
	sorted_c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: float = float(int(a.get("total_profit", 0))) / maxf(1.0, float(int(a.get("units", 100))))
		var rb: float = float(int(b.get("total_profit", 0))) / maxf(1.0, float(int(b.get("units", 100))))
		return ra > rb
	)
	var done_n: int = 0
	var total_p: int = 0
	for c in sorted_c:
		if available_capacity(state) >= int(c.get("units", 100)):
			var res: Dictionary = accept_oem_contract(state, int(c.get("id", -1)))
			if bool(res.get("ok", false)):
				done_n += 1
				total_p += int(res.get("profit", 0))
	if done_n <= 0:
		return {"ok": false, "msg": "本月工厂空闲产能（剩 %d 台）已不足以承接剩余 OEM 委托。" % available_capacity(state)}
	return {"ok": true, "msg": "一键排满产线：已承接 %d 笔高利 OEM 代工，合计净赚 ¥%d！" % [done_n, total_p], "profit": total_p}


static func produce_own_hardware(state: GameState, prod_id: int, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "排产数量必须大于 0。"}
	var total_cap: int = EstateSim.total_factory_capacity(state)
	var avail: int = available_capacity(state)
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		if String(p.get("kind", "software")) != "hardware":
			return {"ok": false, "msg": "【%s】属于软件产品，请在【卖场】直接压盘分发，无需占用硬件工厂产线。" % String(p.get("name", ""))}
		if total_cap > 0 and avail < qty:
			return {"ok": false, "msg": "本月自有工厂剩余产能不足（需 %d / 剩 %d 台），可调小批量或扩建工厂。" % [qty, avail]}
		return OperationsSim.restock_own_product(state, prod_id, qty)
	return {"ok": false, "msg": "未找到该自研产品。"}
