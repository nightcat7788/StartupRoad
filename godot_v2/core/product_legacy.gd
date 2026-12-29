class_name ProductLegacy
extends RefCounted

## 每个品类只留一份退市合计和一款代表作。在售产品直接读账，避免月结与退市重复累计。
static func _original(op: Dictionary) -> bool:
	return int(op.get("category_id", -1)) >= 0 and not op.has("pid") and not bool(op.get("acquired_from_rival", false))


static func sales_goal(op: Dictionary, legendary: bool) -> int:
	# 以首发当年的市场规模定门槛，老产品不会因跨年而失去进度。
	var scale := EstateSim.era_market_scale(int(op.get("launch_year", 2026)))
	return roundi((6500.0 if legendary else 3500.0) * scale)


static func tier(op: Dictionary) -> int:
	if not _original(op) or int(op.get("total_sold", 0)) <= 0 or int(op.get("total_revenue", 0)) <= 0:
		return 0
	var earned := clampi(int(op.get("legacy_tier", 0)), 0, 2)
	var cost := int(op.get("dev_cost", 0))
	if cost <= 0 or not op.has("total_gross_profit"):
		return earned
	# 系列荣誉要求真实销量，单靠专利回报或评分不能解锁。
	var gross := int(op.total_gross_profit)
	if gross >= 12 * cost and int(op.total_sold) >= sales_goal(op, true) and int(op.get("weighted_score", 0)) >= 80:
		return 2
	if gross >= 3 * cost and int(op.total_sold) >= sales_goal(op, false):
		return maxi(1, earned)
	return earned


static func progress_text(op: Dictionary) -> String:
	var rank := tier(op)
	if rank == 2:
		return "传奇产品 · 本系列后作上市知名度 +4"
	if rank == 1 and int(op.get("weighted_score", 0)) < 80:
		return "系列爆款 · 下一代争取 80 分，冲击传奇"
	var next_legend := rank == 1
	var gross := int(op.get("total_gross_profit", 0))
	var cost := int(op.get("dev_cost", 0))
	var remaining := maxi(0, sales_goal(op, next_legend) - int(op.get("total_sold", 0)))
	var label := "系列爆款 · 冲击传奇" if next_legend else "冲击系列爆款"
	if cost <= 0 or not op.has("total_gross_profit"):
		return "旧档缺少研发投入或毛利记录，保留历史销量"
	var required := 12 if next_legend else 3
	return "%s · 还需 %d 套 · 毛利为投入 %.1f 倍，目标 %d 倍" % [label, remaining, float(gross) / cost, required]


static func _recognize(state: GameState, op: Dictionary) -> void:
	var rank := tier(op)
	if rank <= int(op.get("legacy_tier", 0)):
		return
	op["legacy_tier"] = rank
	if rank == 2:
		state.add_chronicle("传奇产品", "《%s》累计售出 %d 套，系列新品上市知名度 +4。" % [op.get("name", ""), int(op.total_sold)], false)


static func settle(state: GameState) -> void:
	for op in state.own_products:
		_recognize(state, op)


static func _archive(state: GameState) -> Dictionary:
	var saved: Variant = state.empire.get("products")
	return saved if saved is Dictionary else {}


static func _add(families: Dictionary, op: Dictionary) -> void:
	var key := str(int(op.category_id))
	var line: Dictionary = families.get(key, {}).duplicate()
	var rank := tier(op)
	var sold := int(op.get("total_sold", 0))
	var revenue := int(op.get("total_revenue", 0))
	line["count"] = int(line.get("count", 0)) + 1
	line["sold"] = int(line.get("sold", 0)) + sold
	line["hits"] = int(line.get("hits", 0)) + int(rank >= 1)
	line["legends"] = int(line.get("legends", 0)) + int(rank == 2)
	var best: Dictionary = line.get("best", {})
	if sold > 0 and revenue > 0 and (rank > int(best.get("rank", -1)) or (rank == int(best.get("rank", -1)) and revenue > int(best.get("revenue", 0)))):
		line["best"] = {"name": String(op.get("name", "自研产品")), "rank": rank, "sold": sold, "revenue": revenue,
			"year": int(op.get("launch_year", 0)), "title": ["代表作", "爆款", "传奇"][rank]}
	families[key] = line


static func archive(state: GameState, op: Dictionary) -> void:
	if not _original(op) or bool(op.get("legacy_archived", false)):
		return
	_recognize(state, op)
	var families := _archive(state)
	_add(families, op)
	state.empire["products"] = families
	op["legacy_archived"] = true


static func awareness_bonus(state: GameState, category: int) -> int:
	var saved: Dictionary = _archive(state).get(str(category), {})
	var rank := int(saved.get("best", {}).get("rank", 0))
	for op in state.own_products:
		if int(op.get("category_id", -1)) == category:
			rank = maxi(rank, tier(op))
	return 2 * clampi(rank, 0, 2)


static func summary(state: GameState) -> Dictionary:
	var families := _archive(state).duplicate()
	for op in state.own_products:
		if _original(op) and not bool(op.get("legacy_archived", false)):
			_add(families, op)
	var hits := 0
	var legends := 0
	var stars: Array = []
	for line in families.values():
		hits += int(line.hits)
		legends += int(line.legends)
		if line.has("best"):
			stars.append(line.best.duplicate())
	stars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.rank) > int(b.rank) if int(a.rank) != int(b.rank) else int(a.revenue) > int(b.revenue)
	)
	var best: Dictionary = stars.front() if not stars.is_empty() else {}
	return {"name": best.get("name", ""), "title": best.get("title", ""), "sold": int(best.get("sold", 0)),
		"revenue": int(best.get("revenue", 0)), "hits": hits, "legends": legends, "series": families.size(),
		"families": families, "stars": stars,
		"text": "" if best.is_empty() else "%s《%s》累计售出 %d 套" % [best.title, best.name, int(best.sold)]}
