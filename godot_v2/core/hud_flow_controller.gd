class_name HudFlowController
extends RefCounted

# HUD/视图状态控制器：管理当前主视图、观景模式和窄屏广告卡判定。
# 具体 Control 节点布局仍由 Main 构建，以保持现有场景与 E2E 兼容。

var active_view: String = "city"
var diorama_mode: bool = false


func reset() -> void:
	active_view = "city"
	diorama_mode = false


func set_view(view_id: String) -> String:
	active_view = "office" if view_id == "office" else "city"
	return active_view


func set_diorama(enabled: bool) -> bool:
	diorama_mode = enabled
	return diorama_mode


func should_show_map_ad_card(viewport_size: Vector2, touch_mode: bool) -> bool:
	return (not touch_mode) and viewport_size.x >= 1120.0 and viewport_size.y >= 740.0
