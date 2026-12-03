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
	{"name": "奔腾兼容机机箱主板集成", "cat": 15, "units": 240, "fee": 150},
	{"name": "高速通讯 Modem 调制器代工", "cat": 12, "units": 180, "fee": 140},
]

const OEM_TEMPLATES_MODERN: Array = [
	{"name": "17寸液晶显示模组精密装配", "cat": 7, "units": 260, "fee": 185},
	{"name": "国产智能手机主板 SMT 贴片", "cat": 18, "units": 320, "fee": 210},
	{"name": "NVMe 固态硬盘封装测试线", "cat": 8, "units": 280, "fee": 175},
	{"name": "AI 算力加速卡散热与板卡代工", "cat": 20, "units": 240, "fee": 320},
]


static func available_capacity(state: GameState) -> int:
	return maxi(0, EstateSim.total_factory_capacity(state) - state.factory_used_this_month)


static func spawn_monthly_oem_contracts(state: GameState, _data: DataLoader, rng: RandomNumberGenerator) -> void:
	state.oem_contracts.clear()
	var pool: Array = OEM_TEMPLATES_80S if state.year < 1993 else (OEM_TEMPLATES_90S if state.year < 2005 else OEM_TEMPLATES_MODERN)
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
		var units: int = int(round(float(int(tmpl["units"])) * rng.randf_range(0.85, 1.25) / 10.0)) * 10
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
			"rep_gain": 2 if units >= 220 else 1,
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
		var rep_g: int = int(c.get("rep_gain", 1))
		state.factory_used_this_month += units
		state.cash += profit
		state.total_revenue += profit
		state.total_oem_profit += profit
		state.reputation = mini(100, state.reputation + rep_g)
		state.oem_contracts.remove_at(i)
		return {
			"ok": true,
			"msg": "工厂圆满完成 %s【%s】×%d 代工，净赚加工费 ¥%d，声望 +%d！" % [String(c["client_name"]), String(c["item_name"]), units, profit, rep_g],
			"profit": profit,
		}
	return {"ok": false, "msg": "该代工委托已被其他厂商接走。"}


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
