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
