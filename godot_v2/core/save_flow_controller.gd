class_name SaveFlowController
extends RefCounted

# 存档流程控制器：只处理路径选择、自动存档、槽位读写与失败原因。
# UI 反馈仍由 Main 负责，避免控制器依赖场景树和面板节点。

var state: GameState = null
var autosave_path_override: String = ""
var autosave_backup_override: String = ""
var last_autosave_turn: int = -1


func bind(next_state: GameState) -> void:
	state = next_state


func reset() -> void:
	state = null
	last_autosave_turn = -1


func _primary_autosave_path() -> String:
	return autosave_path_override if not autosave_path_override.is_empty() else GameState.AUTOSAVE_PATH


func _backup_autosave_path() -> String:
	return autosave_backup_override if not autosave_backup_override.is_empty() else GameState.AUTOSAVE_BACKUP_PATH


func find_first_save_path() -> String:
	var best_path: String = ""
	var best_unix: int = -1
	var candidates: Array[String] = [
		_primary_autosave_path(),
		_backup_autosave_path(),
		"user://zgc_v2_slot1.json",
		"user://zgc_v2_slot2.json",
		"user://zgc_v2_slot3.json",
	]
	for path in candidates:
		var meta: Dictionary = GameState.slot_meta(path)
		if not bool(meta.get("exists", false)):
			continue
		var saved_unix: int = int(meta.get("saved_unix", 0))
		if best_path.is_empty() or saved_unix > best_unix:
			best_path = path
			best_unix = saved_unix
	return best_path


func perform_autosave(can_write: bool, rotate_backup: bool = true) -> bool:
	if not can_write or state == null or state.bankrupt:
		return false
	var primary_path: String = _primary_autosave_path()
	var backup_path: String = _backup_autosave_path()
	var ok: bool = state.save_autosave(primary_path, backup_path, rotate_backup)
	if ok:
		last_autosave_turn = state.turn_index
	return ok


func save_slot(slot: int) -> bool:
	if state == null or state.bankrupt or slot < 0 or slot > 3:
		return false
	if slot == 0:
		return perform_autosave(true, true)
	var path: String = "user://zgc_v2_slot%d.json" % slot
	return state.save_to_file(path)


func load_slot(slot: int) -> GameState:
	var path: String = _primary_autosave_path() if slot == 0 else (_backup_autosave_path() if slot == -1 else ("user://zgc_v2_slot%d.json" % slot))
	return GameState.load_from_file(path)


func save_fail_reason() -> String:
	if state == null:
		return "当前没有进行中的对局。"
	if state.bankrupt:
		return "公司已破产，无法存盘。"
	return "存档写入失败，请检查磁盘空间与存档目录权限。"
