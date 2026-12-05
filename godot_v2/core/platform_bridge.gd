class_name PlatformBridge
extends RefCounted

# 零外部依赖的平台（Steamworks 等）薄抽象层：
# 当未接入 GodotSteam 单例时，所有方法安全降级为无副作用空操作。


static func is_steam_active() -> bool:
	return Engine.has_singleton("Steam")


static func unlock_achievement(ach_id: String) -> bool:
	if ach_id.is_empty() or not is_steam_active():
		return false
	var steam: Object = Engine.get_singleton("Steam")
	if steam == null:
		return false
	if steam.has_method("setAchievement"):
		steam.call("setAchievement", ach_id)
	if steam.has_method("storeStats"):
		steam.call("storeStats")
	return true


static func sync_all_achievements(unlocked_map: Dictionary) -> void:
	if unlocked_map.is_empty() or not is_steam_active():
		return
	var steam: Object = Engine.get_singleton("Steam")
	if steam == null:
		return
	var synced_any: bool = false
	for ach_id in unlocked_map.keys():
		var val: Variant = unlocked_map[ach_id]
		if (val is bool and val) or (val is String and not String(val).is_empty()):
			if steam.has_method("setAchievement"):
				steam.call("setAchievement", String(ach_id))
				synced_any = true
	if synced_any and steam.has_method("storeStats"):
		steam.call("storeStats")


static func get_save_dir() -> String:
	return "user://"


static func is_steam_overlay_active() -> bool:
	if not is_steam_active():
		return false
	var steam: Object = Engine.get_singleton("Steam")
	if steam != null and steam.has_method("isOverlayNeedsPresent"):
		return bool(steam.call("isOverlayNeedsPresent"))
	return false
