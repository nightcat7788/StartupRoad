class_name NoticeFlowController
extends RefCounted

# 月结通知队列：负责通知入队、按面板去重、商报优先级分级与顺序消费。
# 弹窗具体展示仍由 Main/GamePanels 负责。

const HIGH_PRIORITY_GAZETTE_EVENTS: Dictionary = {
	"research_completed": "product_launch",
	"own_blockbuster": "product_launch",
	"lawsuit_alert": "crisis",
	"spy_hit": "crisis",
	"spy_blocked": "crisis",
	"staff_left": "crisis",
	"piracy_alert": "crisis",
	"own_product_retired": "crisis",
	"agency_expired": "crisis",
	"agency_retired": "crisis",
	"rent_reindex": "crisis",
	"rival_price_war": "crisis",
	"bankrupt": "crisis",
	"rd_hurdle": "crisis",
	"orders_expired": "crisis",
	"era_event": "era_event",
	"npc_event": "npc_event",
	"milestone_reached": "milestone",
	"era_quest_ready": "milestone",
	"era_quest_done": "milestone",
	"era_complete": "milestone",
	"annual_award": "milestone",
	"feature_unlocked": "milestone",
	"grade_promoted": "milestone",
	"endless_milestone": "milestone",
	"protagonist_goal": "milestone",
	"highlight_decision": "milestone",
	"building_completed": "milestone",
	"staff_retired": "milestone",
	"ma_integrated": "ipo_ma",
	"ipo_guidance_settled": "ipo_ma",
	"stock_ipo": "ipo_ma",
	"rival_founded": "rival_major",
}

var queue: Array = []


func clear() -> void:
	queue.clear()


func append_notice(panel: String, payload: Dictionary, sfx: String = "") -> void:
	queue.append({"panel": panel, "payload": payload, "sfx": sfx})


func remove_panel(panel: String) -> void:
	queue = queue.filter(func(item: Variant) -> bool:
		return String((item as Dictionary).get("panel", "")) != panel
	)


func pop_front() -> Dictionary:
	if queue.is_empty():
		return {}
	return queue.pop_front() as Dictionary


func is_empty() -> bool:
	return queue.is_empty()


func size() -> int:
	return queue.size()


static func classify_important_event(ev: Dictionary) -> Dictionary:
	var et: String = String(ev.get("type", ""))
	var item: Dictionary = {
		"type": et,
		"title": String(ev.get("title", "重要通知")),
		"text": String(ev.get("text", "")),
		"severity": "",
		"category_tag": "",
		"action_label": "",
		"action_panel": "",
		"action_arg": -1,
	}
	match et:
		"lawsuit_alert":
			item["severity"] = "danger"
			item["category_tag"] = "法务警报"
			item["action_label"] = "前往商战法务 →"
			item["action_panel"] = "rivalry"
		"spy_hit":
			item["severity"] = "danger"
			item["category_tag"] = "商业窃密"
			item["action_label"] = "开启法务防线 →"
			item["action_panel"] = "rivalry"
		"staff_left":
			item["severity"] = "danger"
			item["category_tag"] = "人才流失"
			item["action_label"] = "前往人才补员 →"
			item["action_panel"] = "talent"
			item["action_arg"] = 1
		"rd_hurdle":
			item["severity"] = "danger"
			item["category_tag"] = "研发预警"
			item["action_label"] = "前往研发除虫 →"
			item["action_panel"] = "research"
			item["action_arg"] = 0
		"piracy_alert":
			item["severity"] = "danger"
			item["category_tag"] = "盗版分流"
			item["action_label"] = "前往加密维权 →"
			item["action_panel"] = "research"
			item["action_arg"] = 1
		"own_product_retired":
			item["severity"] = "danger"
			item["category_tag"] = "产品退市"
			item["action_label"] = "前往研发换代 →"
			item["action_panel"] = "research"
			item["action_arg"] = 0
		"agency_expired", "agency_retired":
			item["severity"] = "danger"
			item["category_tag"] = "代理变动"
			item["action_label"] = "前往卖场补签 →"
			item["action_panel"] = "market"
			item["action_arg"] = 2
		"rent_reindex":
			item["severity"] = "danger"
			item["category_tag"] = "租金重估"
			item["action_label"] = "查看地产总览 →"
			item["action_panel"] = "estate"
		"annual_award":
			item["severity"] = "gold"
			item["category_tag"] = "峰会大奖"
			item["action_label"] = "查看荣誉陈列 →"
			item["action_panel"] = "report"
		"milestone_reached":
			item["severity"] = "gold"
			item["category_tag"] = "创业里程碑"
			item["action_label"] = "查看总裁驾驶舱 →"
			item["action_panel"] = "report"
		"era_quest_ready":
			item["severity"] = "gold"
			item["category_tag"] = "时代主线达成"
			item["action_label"] = "领取阶段称号奖励 →"
			item["action_panel"] = "report"
			item["action_arg"] = 1
		"feature_unlocked":
			item["severity"] = "gold"
			item["category_tag"] = "新系统解锁"
			var feat_k: String = String(ev.get("feature", ""))
			match feat_k:
				"research":
					item["action_label"] = "进入研发中心 →"
					item["action_panel"] = "research"
					item["action_arg"] = 0
				"factory":
					item["action_label"] = "进入生产工厂 →"
					item["action_panel"] = "factory"
				"rivalry", "espionage_law":
					item["action_label"] = "进入商战法务 →"
					item["action_panel"] = "rivalry"
				"stock_market", "ipo":
					item["action_label"] = "进入科创股市 →"
					item["action_panel"] = "stocks"
				_:
					item["action_label"] = "查看总裁驾驶舱 →"
					item["action_panel"] = "report"
		"spy_blocked":
			item["severity"] = "gold"
			item["category_tag"] = "拦截窃密"
			item["action_label"] = "查看商战法务 →"
			item["action_panel"] = "rivalry"
		"staff_retired":
			item["severity"] = "gold"
			item["category_tag"] = "功勋荣退"
			item["action_label"] = "查看核心团队 →"
			item["action_panel"] = "talent"
			item["action_arg"] = 0
		"landmark_opened":
			item["severity"] = "info"
			item["category_tag"] = "新地标竣工"
			item["action_label"] = "前往地图查看 →"
			item["action_panel"] = "__map__"
		"district_hotspot":
			item["severity"] = "info"
			item["category_tag"] = "商圈红利"
			item["action_label"] = "查看地产布局 →"
			item["action_panel"] = "estate"
		"category_unlocked":
			item["severity"] = "info"
			item["category_tag"] = "新研发赛道"
			item["action_label"] = "前往研发立项 →"
			item["action_panel"] = "research"
			item["action_arg"] = 0
		"stock_ipo":
			item["severity"] = "info"
			item["category_tag"] = "新股上市"
			item["action_label"] = "前往科创股市 →"
			item["action_panel"] = "stocks"
		_:
			return {}
	return item


static func classify_monthly_gazette_priority(state: GameState, events: Array) -> Dictionary:
	# 纯函数：判断本月商报应打断弹出模态（高优重大事件/开局首月/亏损与现金警报）
	# 或降级为右下角非打断浮条栈（常规平稳运营/提货/补货/托管）。
	var out: Dictionary = {
		"interrupt": false,
		"priority": "routine",
		"reason": "routine",
		"dist_amount": 0,
		"dist_count": 0,
		"auto_ops_count": 0,
		"routine_tag": "",
		"action_panel": "newspaper",
		"action_arg": -1,
	}
	if state == null:
		return out

	var hit_reason: String = ""
	var dist_amt: int = 0
	var dist_cnt: int = 0
	var auto_cnt: int = 0
	var routine_tag: String = ""

	for raw_ev in events:
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev as Dictionary
		var et: String = String(ev.get("type", ""))
		if hit_reason.is_empty() and HIGH_PRIORITY_GAZETTE_EVENTS.has(et):
			hit_reason = String(HIGH_PRIORITY_GAZETTE_EVENTS[et])
		if et == "distributor_sales":
			dist_amt += maxi(0, int(ev.get("amount", 0)))
			dist_cnt += 1
		elif et == "distributor_tier_up" or et == "agency_tier_up":
			if routine_tag.is_empty():
				routine_tag = "渠道升级"
		elif et in ["auto_restock", "auto_orders", "auto_pricing", "auto_raise"]:
			auto_cnt += 1
		elif et in ["agency_renewed", "tenant_renewed"]:
			if routine_tag.is_empty():
				routine_tag = "自动续约"

	out["dist_amount"] = dist_amt
	out["dist_count"] = dist_cnt
	out["auto_ops_count"] = auto_cnt
	if dist_amt > 0:
		out["routine_tag"] = "分销提货"
	elif not routine_tag.is_empty():
		out["routine_tag"] = routine_tag
	elif auto_cnt > 0:
		out["routine_tag"] = "托管执行"

	if state.bankrupt or state.completed_43_years:
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = "ending"
		return out
	if not state.pending_era_event.is_empty():
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = "era_event"
		return out
	if not state.pending_npc_event.is_empty():
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = "npc_event"
		return out
	if state.turn_index <= 1 or state.history.size() <= 1:
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = "first_month"
		return out
	if not hit_reason.is_empty():
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = hit_reason
		return out

	var sum: Dictionary = state.last_month_summary
	var net_cash: int = int(sum.get("month_cash_delta", sum.get("net_delta", 0)))
	var op_net: int = int(sum.get("net_delta", net_cash))
	var fixed_c: int = int(sum.get("fixed_cost", 0))
	if state.cash < 0 or (fixed_c > 0 and state.cash < fixed_c * 2):
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = "cash_alert"
		return out
	if op_net < 0:
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = "loss_alert"
		return out

	return out
