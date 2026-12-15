class_name NoticeFlowController
extends RefCounted

# 月结通知队列：负责通知入队、按面板去重与顺序消费。
# 弹窗具体展示仍由 Main/GamePanels 负责。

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
