class_name StartFlowController
extends RefCounted

# 开局流程状态控制器：保存向导步骤和开局选择，不依赖 UI 节点。
# Main 负责把状态投影到卡片、按钮和地图预览。

var wizard_step: int = 1
var protagonist_id: String = "speculator"
# 仅向导需要区分自动推荐与手选。手选后切换身世也保留天赋。
var talent_override: String = ""
var starter_landmark_id: int = 1
var scenario_id: String = "1984"
var npc_difficulty: String = "standard"
var hardcore_mode: bool = false
var endless_mode: bool = false
var challenge_mode: String = ""


func reset() -> void:
	wizard_step = 1
	protagonist_id = "speculator"
	talent_override = ""
	starter_landmark_id = 1
	scenario_id = "1984"
	npc_difficulty = "standard"
	hardcore_mode = false
	endless_mode = false
	challenge_mode = ""


func set_step(step_num: int) -> int:
	wizard_step = clampi(step_num, 0, 2)
	return wizard_step


func select_protagonist(pid: String) -> String:
	protagonist_id = pid.strip_edges() if not pid.strip_edges().is_empty() else "speculator"
	return protagonist_id


func selected_talent_id() -> String:
	return protagonist_id if talent_override.is_empty() else talent_override


func select_starter_landmark(lid: int) -> int:
	starter_landmark_id = lid
	return starter_landmark_id


func select_scenario(scen_id: String) -> String:
	scenario_id = scen_id.strip_edges() if not scen_id.strip_edges().is_empty() else "1984"
	return scenario_id


func select_difficulty(did: String) -> String:
	npc_difficulty = did if did in ["easy", "standard", "challenge", "hardcore"] else "standard"
	hardcore_mode = false
	return npc_difficulty


func toggle_endless() -> bool:
	endless_mode = not endless_mode
	return endless_mode


func cycle_challenge_mode() -> String:
	match challenge_mode:
		"":
			challenge_mode = "pure_rd"
		"pure_rd":
			challenge_mode = "no_loan"
		_:
			challenge_mode = ""
	return challenge_mode
