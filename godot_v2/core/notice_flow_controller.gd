class_name NoticeFlowController
extends RefCounted

# 月结通知队列：负责通知入队、按面板去重、商报优先级分级与顺序消费。
# 弹窗具体展示仍由 Main/GamePanels 负责。

const HIGH_PRIORITY_GAZETTE_EVENTS: Dictionary = {
	"research_completed": "product_launch",
	"own_blockbuster": "product_launch",
	"lawsuit_alert": "crisis",
	"spy_hit": "crisis",
	"staff_left": "crisis",
	"piracy_alert": "crisis",
	"own_product_retired": "crisis",
	"rival_price_war": "crisis",
	"liquidity_forced_sale": "crisis",
	"crisis_grace": "crisis",
	"bankrupt": "crisis",
	"rd_hurdle": "crisis",
	"era_event": "era_event",
	"npc_event": "npc_event",
	"milestone_reached": "milestone",
	"rival_overtaken_top": "milestone",
	"era_quest_ready": "milestone",
	"era_quest_done": "milestone",
	"era_complete": "milestone",
	"annual_award": "milestone",
	"feature_unlocked": "milestone",
	"grade_promoted": "milestone",
	"endless_milestone": "milestone",
	"protagonist_goal": "milestone",
	"highlight_decision": "milestone",
	"ma_integrated": "ipo_ma",
	"ipo_guidance_settled": "ipo_ma",
	"stock_ipo": "ipo_ma",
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
		"liquidity_forced_sale":
			item["severity"] = "danger"
			item["category_tag"] = "强制变卖"
			item["action_label"] = "查看财务状况 →"
			item["action_panel"] = "finance"
		"crisis_grace":
			item["severity"] = "gold"
			item["category_tag"] = "应急纾困"
			item["action_label"] = "查看财务状况 →"
			item["action_panel"] = "finance"
		"rival_overtaken_top":
			item["severity"] = "gold"
			item["category_tag"] = "登顶超越"
			item["action_label"] = "查看商战排行 →"
			item["action_panel"] = "rivalry"
		"nw_ladder_up":
			item["severity"] = "gold"
			item["category_tag"] = "财富跃迁"
			item["action_label"] = "查看总裁驾驶舱 →"
			item["action_panel"] = "report"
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
			item["action_label"] = "前往证券股市 →"
			item["action_panel"] = "stocks"
		"domestic_tender_open":
			item["severity"] = "gold"
			item["category_tag"] = "政企集采"
			item["action_label"] = "前往卖场投标 →"
			item["action_panel"] = "market"
			item["action_arg"] = 1
		"expat_letter":
			item["severity"] = "info"
			item["category_tag"] = "硅谷来信"
			item["action_label"] = "查看核心团队 →"
			item["action_panel"] = "talent"
			item["action_arg"] = 0
		"short_rumor_t2", "short_rumor_t1", "short_second_strike", "short_war_defeat":
			item["severity"] = "danger"
			item["category_tag"] = "做空警报"
			item["action_label"] = "前往反做空防线 →"
			item["action_panel"] = "global_trade"
			item["action_arg"] = 3
		"offshore_ready", "vc_due_soon", "vc_due_resolved":
			item["severity"] = "gold"
			item["category_tag"] = "跨洋资本"
			item["action_label"] = "查看硅谷与资本 →"
			item["action_panel"] = "global_trade"
			item["action_arg"] = 3
		"wind_official":
			item["severity"] = "info"
			item["category_tag"] = "经贸风向"
			item["action_label"] = "翻阅商报 →"
			item["action_panel"] = "newspaper"
		"npc_grey_market_pressure":
			item["severity"] = "danger"
			item["category_tag"] = "渠道竞争"
			item["action_label"] = "查看卖场货架 →"
			item["action_panel"] = "market"
			item["action_arg"] = 0
		"building_synergy_event":
			item["severity"] = "gold"
			item["category_tag"] = "楼宇协同"
			item["action_label"] = "查看地产布局 →"
			item["action_panel"] = "estate"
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
		if hit_reason.is_empty() and (HIGH_PRIORITY_GAZETTE_EVENTS.has(et) or (et == "nw_ladder_up" and bool(ev.get("major", false)))):
			hit_reason = String(HIGH_PRIORITY_GAZETTE_EVENTS.get(et, "milestone"))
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
	var fixed_c: int = int(sum.get("fixed_cost", 0))
	# 仅在现金为负或跑道不足 1 个月固定支出时打断推进，不再因轻微单月亏损或常规到期频繁弹窗
	if state.cash < 0 or (fixed_c > 0 and state.cash < fixed_c):
		out["interrupt"] = true
		out["priority"] = "high"
		out["reason"] = "cash_alert"
		return out

	return out


const V37_T1_MONTH_CAP: int = 2
const V37_T4_MONTH_CAP: int = 1
const V37_T4_RUN_CAP: int = 13


static func apply_v37_notice_budget(state: GameState, events: Array) -> Dictionary:
	# v3.7 T0–T4 防弹窗硬预算：单月 v3.7 T1 <= 2（超出合并为「本月另有 N 条贸易动态」），
	# 单月 v3.7 T4 <= 1、整局 <= 13；在途突发(T2)/科技完工/成就/托管永不升 T4。
	var out: Dictionary = {"t1_list": [], "t2_list": [], "t4_list": [], "merged_t1_extra": 0}
	if state == null:
		return out
	var t1_raw: Array = []
	var t2_raw: Array = []
	var t4_raw: Array = []
	var auto_on: bool = state.trade_autopilot_tier >= 1
	for ev_v in events:
		if not (ev_v is Dictionary):
			continue
		var ev: Dictionary = ev_v as Dictionary
		var et: String = String(ev.get("type", ""))
		var tier: int = int(ev.get("tier", 0))
		if et in ["trade_notice", "tech_completed", "ach_hint_near"] or tier == 1:
			if auto_on and et == "trade_notice" and not String(ev.get("title", "")).contains("突发"):
				continue
			t1_raw.append(ev)
		elif et == "trade_incident" or tier == 2:
			t2_raw.append(ev)
		elif tier == 4:
			t4_raw.append(ev)
	if t1_raw.size() > V37_T1_MONTH_CAP:
		var keep_n: int = maxi(0, V37_T1_MONTH_CAP - 1)
		out["t1_list"] = t1_raw.slice(0, keep_n)
		out["merged_t1_extra"] = t1_raw.size() - keep_n
		(out["t1_list"] as Array).append({
			"type": "trade_notice_merged", "tier": 1, "room": "sales",
			"title": "贸易动态汇总",
			"text": "本月另有 %d 条贸易动态，可在全球贸易面板查看。" % int(out["merged_t1_extra"]),
		})
	else:
		out["t1_list"] = t1_raw
	out["t2_list"] = t2_raw
	var same_turn: bool = int(state.notice_budget_month.get("turn", -1)) == state.turn_index
	var run_t4: int = int(state.notice_budget_month.get("run_t4_total", 0))
	if not t4_raw.is_empty() and run_t4 < V37_T4_RUN_CAP:
		out["t4_list"] = [t4_raw[0]]
		if not same_turn:
			run_t4 += 1
	state.notice_budget_month = {
		"turn": state.turn_index,
		"t1_count": (out["t1_list"] as Array).size(),
		"t2_count": t2_raw.size(),
		"t4_count": (out["t4_list"] as Array).size(),
		"run_t4_total": run_t4,
	}
	return out
