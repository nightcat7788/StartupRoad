extends RefCounted

static func lifecycle(age_months: int) -> Dictionary:
	if age_months < 4:
		return {"phase": "首发增长", "factor": 1.25, "desc": "新品关注提升订单需求。"}
	if age_months < 24:
		return {"phase": "成长销售", "factor": 1.0, "desc": "产品处于稳定成长阶段。"}
	if age_months < 36:
		return {"phase": "成熟稳定", "factor": 0.9, "desc": "需求开始回落，可考虑版本更新。"}
	return {"phase": "衰退清库", "factor": max(0.25, 0.9 - (age_months - 36) * 0.025), "desc": "产品老化，更新或退市比维持库存更重要。"}

static func rivals() -> Array[Dictionary]:
	return [
		{"id": "xinghe", "name": "星河电子", "asset": 800000, "tech": 68, "awareness": 38, "share": 12.0, "monthly_revenue": 0, "cooldown": 0, "focus": "兼容电脑与渠道"},
		{"id": "yuandong", "name": "远东电脑", "asset": 650000, "tech": 60, "awareness": 30, "share": 10.0, "monthly_revenue": 0, "cooldown": 0, "focus": "硬件装机与价格竞争"},
		{"id": "beichen", "name": "北辰软件", "asset": 520000, "tech": 64, "awareness": 26, "share": 8.0, "monthly_revenue": 0, "cooldown": 0, "focus": "办公软件与企业服务"}
	]

static func offices() -> Array[Dictionary]:
	return [
		{"id": "startup", "name": "初创办公室", "capacity": 4, "rent": 3000, "upgrade_cost": 0, "desc": "适合 2—4 人团队，固定成本低。"},
		{"id": "growth", "name": "成长办公室", "capacity": 8, "rent": 6500, "upgrade_cost": 60000, "desc": "容纳 8 人，适合产品与代理并行。"},
		{"id": "business", "name": "商务办公室", "capacity": 12, "rent": 14000, "upgrade_cost": 150000, "desc": "容纳 12 人，提升公司形象。"},
		{"id": "hq", "name": "企业总部", "capacity": 20, "rent": 28000, "upgrade_cost": 360000, "desc": "容纳 20 人，支撑长期扩张。"}
	]

static func property_defs() -> Dictionary:
	return {
		"shop": {"name": "中关村商铺", "price": 180000, "rent": 6500, "desc": "租金稳定，适合第一笔地产投资。"},
		"office_floor": {"name": "写字楼楼层", "price": 320000, "rent": 10500, "desc": "投入较高，租约与估值更稳定。"},
		"workshop": {"name": "研发厂房", "price": 450000, "rent": 13500, "desc": "大额长期资产，适合成熟公司。"}
	}

static func achievements() -> Dictionary:
	return {
		"first_project": {"name": "第一笔合同", "desc": "完成 1 个商业项目", "metric": "projects", "target": 1, "reward": 3000},
		"first_product": {"name": "产品发布", "desc": "发布 1 款自研产品", "metric": "products", "target": 1, "reward": 5000},
		"orders_10": {"name": "客户信赖", "desc": "完成 10 笔客户订单", "metric": "orders", "target": 10, "reward": 5000},
		"revenue_1m": {"name": "百万营收", "desc": "累计收入达到 ¥1,000,000", "metric": "revenue", "target": 1000000, "reward": 10000},
		"staff_6": {"name": "团队成形", "desc": "员工达到 6 人", "metric": "staff", "target": 6, "reward": 6000},
		"property_owner": {"name": "资产配置", "desc": "持有 1 处地产", "metric": "properties", "target": 1, "reward": 6000},
		"debt_free": {"name": "稳健财务", "desc": "经营满一年且收入 ¥100,000，无未还贷款", "metric": "debt_free", "target": 1, "reward": 8000},
		"rival_response": {"name": "竞争回应", "desc": "完成 1 次定向竞争应对", "metric": "competition", "target": 1, "reward": 4000},
		"ten_years": {"name": "十年创业", "desc": "持续经营 120 个月", "metric": "months", "target": 120, "reward": 15000},
		"ai_era": {"name": "跨越时代", "desc": "经营到 2024 年", "metric": "year", "target": 2024, "reward": 30000}
	}
