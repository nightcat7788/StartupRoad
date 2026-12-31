class_name AgencyCareer
extends RefCounted

# 单品的授权可以到期，企业与多家厂商的经营履历跨代保留。
const LEVELS := [
	{"title":"独立经销商", "units":0, "vendors":0, "gross":0},
	{"title":"城市经销商", "units":1000, "vendors":1, "gross":300000},
	{"title":"区域渠道商", "units":12000, "vendors":3, "gross":6000000},
	{"title":"全国总代理", "units":100000, "vendors":6, "gross":80000000},
]


static func _record(state: GameState) -> Dictionary:
	var saved: Variant = state.empire.get("agency")
	return saved if saved is Dictionary else {}


static func tier(state: GameState) -> int:
	if state == null:
		return 0
	var rec := _record(state)
	var vendors: Dictionary = rec.get("vendors", {})
	for i in range(LEVELS.size() - 1, 0, -1):
		var target: Dictionary = LEVELS[i]
		if int(rec.get("sold", 0)) >= target.units and vendors.size() >= target.vendors and int(rec.get("gross", 0)) >= target.gross:
			return i
	return 0


static func record_sale(state: GameState, product: Dictionary, qty: int, revenue: int, cogs: int) -> void:
	state.record_ledger("agency_cogs", cogs)
	if qty <= 0 or revenue <= cogs or cogs < 0:
		return
	var vendor := String(product.get("vendor", "")).strip_edges()
	if vendor.is_empty():
		return
	var previous := tier(state)
	var rec := _record(state)
	rec["sold"] = int(rec.get("sold", 0)) + qty
	rec["gross"] = int(rec.get("gross", 0)) + revenue - cogs
	var vendors: Dictionary = rec.get("vendors", {})
	vendors[vendor] = true
	rec["vendors"] = vendors
	state.empire["agency"] = rec
	var current := tier(state)
	if current > previous:
		state.add_chronicle("渠道晋级", "晋升%s，后续补货多返 %d%%，续约费再省 %d%%。" % [LEVELS[current].title, current, current * 5], false)


static func summary(state: GameState) -> String:
	var level := tier(state)
	var rec := _record(state)
	var count := int(rec.get("sold", 0))
	var gross := int(rec.get("gross", 0))
	var vendors: Dictionary = rec.get("vendors", {})
	var text := "%s · 盈利出货 %d 台 · %d 家原厂 · 毛利 %s" % [LEVELS[level].title, count, vendors.size(), ThemeFactory.fmt_compact_money(gross, true)]
	if level > 0:
		text += "。补货多返 %d%%，续约费再省 %d%%，独家签约费减 %d%%" % [level, level * 5, level * 10]
	if level + 1 < LEVELS.size():
		var next: Dictionary = LEVELS[level + 1]
		var goals := PackedStringArray()
		if count < next.units: goals.append("%d 台" % (next.units - count))
		if vendors.size() < next.vendors: goals.append("%d 家原厂" % (next.vendors - vendors.size()))
		if gross < next.gross: goals.append("毛利 %s" % ThemeFactory.fmt_compact_money(next.gross - gross, true))
		text += "。距%s还差%s" % [next.title, "、".join(goals)]
	return text
