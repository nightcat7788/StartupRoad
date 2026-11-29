extends RefCounted

static func eras() -> Array[Dictionary]:
	return [
		{"from": 1984, "name": "个人电脑萌芽", "demand": 1.0, "desc": "装机、维修和培训是主要机会，团队能力决定口碑。"},
		{"from": 1992, "name": "创业潮与软件起步", "demand": 1.08, "desc": "商业软件与技术服务需求扩大，研发投入更容易获得回报。"},
		{"from": 1998, "name": "互联网浪潮", "demand": 1.18, "desc": "市场关注快速增长，广告和软件产品获得更高需求。"},
		{"from": 2005, "name": "宽带与数字娱乐", "demand": 1.12, "desc": "电脑游戏与硬件并行发展，产品组合变得重要。"},
		{"from": 2013, "name": "移动互联网", "demand": 1.2, "desc": "用户规模扩大，持续研发和广告能放大增长。"},
		{"from": 2018, "name": "云服务与远程协作", "demand": 1.15, "desc": "企业软件需求稳定，团队能力影响长期竞争力。"},
		{"from": 2024, "name": "人工智能应用潮", "demand": 1.25, "desc": "新技术带来新增需求，也要求公司持续投入研发。"}
	]

static func era_for_year(year: int) -> Dictionary:
	var result: Dictionary = eras()[0]
	for era in eras():
		if year >= era.from:
			result = era
	return result

static func goal_defs() -> Dictionary:
	return {
		"revenue": {"name": "营业收入目标", "target": 100000, "reward": 18000, "desc": "本年新增收入达到 ¥100,000。", "unit": "¥"},
		"orders": {"name": "客户交付目标", "target": 8, "reward": 15000, "desc": "本年完成 8 笔客户订单。", "unit": " 笔"},
		"products": {"name": "产品创新目标", "target": 1, "reward": 12000, "desc": "本年发布 1 款自研产品。", "unit": " 款"}
	}

static func events() -> Dictionary:
	return {
		"street_1985": {"year": 1985, "month": 3, "title": "电子一条街升温", "desc": "中关村客流增加，代理商与培训机构都在争夺客户。你准备如何投入？", "choices": [
			{"id": "expand", "name": "扩充门店与服务", "detail": "支出 ¥8,000，知名度 +8，6 个月需求 ×1.20。", "effects": {"cash": -8000, "awareness": 8, "rep": 2, "factor": 1.2, "months": 6}},
			{"id": "steady", "name": "打磨团队能力", "detail": "能力 +2、士气 +3，3 个月需求 ×1.10。", "effects": {"ability": 2, "morale": 3, "factor": 1.1, "months": 3}}
		]},
		"startup_1992": {"year": 1992, "month": 5, "title": "创业潮加速", "desc": "新的公司与人才不断涌现，扩张团队和保持稳健都有理由。", "choices": [
			{"id": "hire", "name": "抢先扩充团队", "detail": "支出 ¥12,000，员工 +2、能力 +5，6 个月需求 ×1.15。", "effects": {"cash": -12000, "staff": 2, "ability": 5, "factor": 1.15, "months": 6}},
			{"id": "focus", "name": "保持精干团队", "detail": "士气 +5、声望 +2，4 个月需求 ×1.05。", "effects": {"morale": 5, "rep": 2, "factor": 1.05, "months": 4}}
		]},
		"internet_1998": {"year": 1998, "month": 7, "title": "互联网浪潮", "desc": "网络服务成为新的市场热点，是否投入新的产品方向？", "choices": [
			{"id": "invest", "name": "投入网络产品", "detail": "支出 ¥20,000，知名度 +12，8 个月需求 ×1.25。", "effects": {"cash": -20000, "awareness": 12, "factor": 1.25, "months": 8}},
			{"id": "research", "name": "先积累技术", "detail": "能力 +3、声望 +1。", "effects": {"ability": 3, "rep": 1}}
		]},
		"crisis_2008": {"year": 2008, "month": 9, "title": "全球金融危机", "desc": "客户预算收紧，订单需求承压。公司需要在现金与士气之间取舍。", "choices": [
			{"id": "cut", "name": "压缩支出", "detail": "士气 -8，8 个月需求 ×0.75。", "effects": {"morale": -8, "factor": 0.75, "months": 8}},
			{"id": "support", "name": "保住团队与客户", "detail": "支出 ¥15,000，士气 +5，8 个月需求 ×0.85。", "effects": {"cash": -15000, "morale": 5, "factor": 0.85, "months": 8}}
		]},
		"mobile_2013": {"year": 2013, "month": 4, "title": "移动互联网提速", "desc": "移动终端快速普及，既有产品线面临新的用户习惯。", "choices": [
			{"id": "adapt", "name": "投入移动化改造", "detail": "支出 ¥30,000，能力 +6，8 个月需求 ×1.20。", "effects": {"cash": -30000, "ability": 6, "factor": 1.2, "months": 8}},
			{"id": "wait", "name": "维持现有客户", "detail": "声望 +1，4 个月需求 ×0.90。", "effects": {"rep": 1, "factor": 0.9, "months": 4}}
		]},
		"remote_2020": {"year": 2020, "month": 2, "title": "远程办公需求", "desc": "企业开始快速采用远程协作工具，软件服务迎来短期窗口。", "choices": [
			{"id": "develop", "name": "推出远程协作方案", "detail": "支出 ¥20,000，知名度 +8，8 个月需求 ×1.30。", "effects": {"cash": -20000, "awareness": 8, "factor": 1.3, "months": 8}},
			{"id": "hold", "name": "保持现有节奏", "detail": "士气 +2，4 个月需求 ×0.85。", "effects": {"morale": 2, "factor": 0.85, "months": 4}}
		]},
		"ai_2024": {"year": 2024, "month": 6, "title": "人工智能应用潮", "desc": "客户开始询问智能化功能，产品升级需要新的研发预算。", "choices": [
			{"id": "invest", "name": "设立智能化专项", "detail": "支出 ¥50,000，能力 +8，12 个月需求 ×1.30。", "effects": {"cash": -50000, "ability": 8, "factor": 1.3, "months": 12}},
			{"id": "cautious", "name": "跟踪技术趋势", "detail": "能力 +2，4 个月需求 ×1.05。", "effects": {"ability": 2, "factor": 1.05, "months": 4}}
		]}
	}


static func business_events() -> Array[Dictionary]:
	return [
		{
			"id": "supplier_shortage", "title": "核心配件断供",
			"desc": "供应商临时通知核心配件缺货。采购部门找到高价现货，研发部门也可以评估兼容替代方案。",
			"choices": [
				{"id": "spot", "name": "高价锁定现货", "detail": "支出 ¥6,000，声望 +1，硬件应急采购 ×1.15 持续 3 月，需求 ×1.05。", "effects": {"cash": -6000, "rep": 1, "supply_contract": {"type": "hardware", "months": 3, "factor": 1.15, "cooldown": 3}, "factor": 1.05, "months": 3}},
				{"id": "substitute", "name": "验证兼容替代", "detail": "能力 +2、士气 -2，所有在售产品品质 +2，3 个月需求 ×0.90。", "effects": {"ability": 2, "morale": -2, "product_quality": 2, "factor": 0.9, "months": 3}}
			]
		},
		{
			"id": "enterprise_bulk", "title": "企业集中采购窗口",
			"desc": "一家连锁企业准备集中采购微机与培训服务，但要求快速响应和更灵活的交付安排。",
			"choices": [
				{"id": "dedicated", "name": "成立专项服务组", "detail": "支出 ¥5,000，知名度 +5、品牌 +2、所有客户信任 +4，4 个月需求 ×1.15。", "effects": {"cash": -5000, "awareness": 5, "brand": 2, "customer_trust": 4, "factor": 1.15, "months": 4}},
				{"id": "standard", "name": "按标准合同承接", "detail": "声望 +1、士气 +1、所有客户信任 +1，2 个月需求 ×1.05。", "effects": {"rep": 1, "morale": 1, "customer_trust": 1, "factor": 1.05, "months": 2}}
			]
		},
		{
			"id": "engineer_retention", "title": "核心工程师离职风险",
			"desc": "核心工程师收到竞争对手的高薪邀请。留下他能保持研发连续性，但团队也期待更公平的激励。",
			"choices": [
				{"id": "retain", "name": "提供专项激励", "detail": "支出 ¥7,000，能力 +2、士气 +6。", "effects": {"cash": -7000, "ability": 2, "morale": 6}},
				{"id": "handover", "name": "安排交接与招聘", "detail": "能力 -3、士气 -2，声望 +1。", "effects": {"ability": -3, "morale": -2, "rep": 1}}
			]
		},
		{
			"id": "customer_data", "title": "客户数据意外丢失",
			"desc": "一次维护操作导致客户数据丢失。立即赔偿并复盘可以控制影响，拖延处理则会损伤长期口碑。",
			"choices": [
				{"id": "compensate", "name": "赔偿并全面复盘", "detail": "支出 ¥8,000，声望 +2、品牌 +3、能力 +1、所有客户信任 +5。", "effects": {"cash": -8000, "rep": 2, "brand": 3, "ability": 1, "customer_trust": 5}},
				{"id": "minimize", "name": "尽量降低披露影响", "detail": "声望 -4、品牌 -5、所有客户信任 -12，3 个月需求 ×0.85。", "effects": {"rep": -4, "brand": -5, "customer_trust": -12, "factor": 0.85, "months": 3}}
			]
		},
		{
			"id": "quality_crisis", "title": "售后投诉集中爆发",
			"desc": "多个客户反馈产品稳定性问题。全面召回能消除现有召回状态，远程补丁则成本较低但无法替代正式召回。",
			"choices": [
				{"id": "recall", "name": "执行全面召回", "detail": "所有产品品质 +2；待召回产品另按现有规则结算，所有客户信任 +4。", "effects": {"recall_all": true, "product_quality": 2, "customer_trust": 4}},
				{"id": "patch", "name": "远程补丁与公关", "detail": "支出 ¥3,000，所有产品品质 +1、客户信任 -3，3 个月需求 ×0.90；保留召回状态。", "effects": {"cash": -3000, "product_quality": 1, "customer_trust": -3, "factor": 0.9, "months": 3}}
			]
		}
	]


static func difficulty_defs() -> Dictionary:
	return {
		"story": {"name": "轻松创业", "desc": "初始现金 ¥1,200,000，需求 ×1.10，工资与租金 ×0.90，生涯评分 ×0.85。", "cash": 1200000, "demand_factor": 1.1, "cost_factor": 0.9, "score_factor": 0.85},
		"standard": {"name": "标准经营", "desc": "初始现金 ¥1,000,000，标准需求、成本与生涯评分。", "cash": 1000000, "demand_factor": 1.0, "cost_factor": 1.0, "score_factor": 1.0},
		"hard": {"name": "硬核竞争", "desc": "初始现金 ¥800,000，需求 ×0.90，工资与租金 ×1.15，生涯评分 ×1.25。", "cash": 800000, "demand_factor": 0.9, "cost_factor": 1.15, "score_factor": 1.25}
	}

static func strategy_defs() -> Dictionary:
	return {
		"balanced": {"name": "稳健起步", "desc": "能力 62、士气 78、知名度 12，无额外修正。", "unlock_level": 0, "ability": 62, "morale": 78, "awareness": 12, "brand": 0, "research_bonus": 0, "sales_factor": 1.0, "credit_factor": 1.0},
		"technical": {"name": "技术驱动", "desc": "能力 70、士气 75、知名度 8；每月研发额外 +5 进度。", "unlock_level": 0, "ability": 70, "morale": 75, "awareness": 8, "brand": 0, "research_bonus": 5, "sales_factor": 1.0, "credit_factor": 1.0},
		"merchant": {"name": "市场先行", "desc": "能力 56、士气 80、知名度 22、品牌 5；自研与代理需求 ×1.12。", "unlock_level": 0, "ability": 56, "morale": 80, "awareness": 22, "brand": 5, "research_bonus": 0, "sales_factor": 1.12, "credit_factor": 1.0},
		"capital": {"name": "资本运作", "desc": "生涯 Lv.1 解锁：授信额度 ×1.25、订单需求 ×1.05；能力 58、知名度 16。", "unlock_level": 1, "ability": 58, "morale": 76, "awareness": 16, "brand": 2, "research_bonus": 0, "sales_factor": 1.05, "credit_factor": 1.25},
		"incubator": {"name": "技术孵化", "desc": "生涯 Lv.2 解锁：每月研发额外 +8 进度；能力 68、士气 78、品牌 2。", "unlock_level": 2, "ability": 68, "morale": 78, "awareness": 10, "brand": 2, "research_bonus": 8, "sales_factor": 1.0, "credit_factor": 1.0},
		"franchise": {"name": "连锁经营", "desc": "生涯 Lv.3 解锁：订单需求 ×1.20；能力 60、士气 82、知名度 25、品牌 10。", "unlock_level": 3, "ability": 60, "morale": 82, "awareness": 25, "brand": 10, "research_bonus": 0, "sales_factor": 1.2, "credit_factor": 1.0}
	}


static func legacy_levels() -> Array[Dictionary]:
	return [
		{"level": 0, "threshold": 0, "name": "创业新面孔", "bonusDesc": "暂无额外新局奖励", "cashBonus": 0, "abilityBonus": 0, "moraleBonus": 0, "brandBonus": 0, "awarenessBonus": 0},
		{"level": 1, "threshold": 500, "name": "供应链人脉", "bonusDesc": "新局初始现金 +¥20,000", "cashBonus": 20000, "abilityBonus": 0, "moraleBonus": 0, "brandBonus": 0, "awarenessBonus": 0},
		{"level": 2, "threshold": 1500, "name": "创业导师网络", "bonusDesc": "新局现金 +¥20,000、能力 +3、士气 +3", "cashBonus": 20000, "abilityBonus": 3, "moraleBonus": 3, "brandBonus": 0, "awarenessBonus": 0},
		{"level": 3, "threshold": 3000, "name": "中关村品牌传承", "bonusDesc": "新局现金 +¥30,000、能力 +5、士气 +5、品牌 +5、知名度 +5", "cashBonus": 30000, "abilityBonus": 5, "moraleBonus": 5, "brandBonus": 5, "awarenessBonus": 5}
	]
