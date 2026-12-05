class_name CityMapLayer
extends Control

# 城市地图的绘制分层节点。kind 决定它属于静态层（只在缓存键变化时重绘）还是动态层（每帧重绘）。
# 本文件在 Task 1 只提供骨架与计数器；具体绘制代码由 Task 2-4 逐步搬迁进来。

const KIND_GROUND: int = 0
const KIND_BUILDINGS: int = 1
const KIND_AGENTS: int = 2
const KIND_TOP: int = 3

var kind: int = KIND_GROUND
var owner_view: Control = null
var static_draw_count: int = 0
var dynamic_draw_count: int = 0
var draw_call_count: int = 0
var draw_usec: int = 0


func _init(p_kind: int = KIND_GROUND, p_owner: Control = null) -> void:
	kind = p_kind
	owner_view = p_owner
	# 分层节点绝不能吃掉父节点的拖拽与点击
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_static_layer() -> bool:
	return kind == KIND_GROUND or kind == KIND_BUILDINGS


func _draw() -> void:
	var t0: int = Time.get_ticks_usec()
	if is_static_layer():
		static_draw_count += 1
	else:
		dynamic_draw_count += 1
	_draw_body()
	draw_usec += Time.get_ticks_usec() - t0


func _draw_body() -> void:
	# Task 2-4 把具体绘制搬进这里；每调用一次 draw_* 基元就 draw_call_count += 1
	pass
