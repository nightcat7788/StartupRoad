class_name PlatformBridge
extends RefCounted

# 零外部依赖的平台（Steamworks / GodotSteam）薄抽象层：
# 当未接入 GodotSteam 单例时，所有方法安全降级为无副作用空操作，支持独立发行与 Steam 双轨构建。

static var _initialized: bool = false
static var _steam_ready: bool = false


static func is_steam_active() -> bool:
	return Engine.has_singleton("Steam")


static func initialize_platform(app_id: int = 0) -> Dictionary:
	if _initialized:
		return {"ok": _steam_ready, "backend": get_platform_summary()}
	_initialized = true
	if not is_steam_active():
		_steam_ready = false
		return {"ok": false, "backend": "独立单机版"}
	var steam: Object = Engine.get_singleton("Steam")
	if steam == null:
		_steam_ready = false
		return {"ok": false, "backend": "独立单机版"}
	if app_id > 0:
		OS.set_environment("SteamAppId", str(app_id))
		OS.set_environment("SteamGameId", str(app_id))
	if steam.has_method("steamInitEx"):
		var res: Variant = steam.call("steamInitEx", false)
		_steam_ready = (res is Dictionary and int((res as Dictionary).get("status", -1)) == 0)
	elif steam.has_method("steamInit"):
		var res2: Variant = steam.call("steamInit", false)
		_steam_ready = bool(res2) if (res2 is bool) else true
	else:
		_steam_ready = true
	return {"ok": _steam_ready, "backend": get_platform_summary()}


static func run_callbacks() -> void:
	if not _steam_ready or not is_steam_active():
		return
	var steam: Object = Engine.get_singleton("Steam")
	if steam != null and steam.has_method("run_callbacks"):
		steam.call("run_callbacks")


static func set_rich_presence(status_text: String) -> void:
	if status_text.is_empty() or not _steam_ready or not is_steam_active():
		return
	var steam: Object = Engine.get_singleton("Steam")
	if steam != null and steam.has_method("setRichPresence"):
		steam.call("setRichPresence", "status", status_text)


static func is_cloud_enabled() -> bool:
	if not _steam_ready or not is_steam_active():
		return false
	var steam: Object = Engine.get_singleton("Steam")
	if steam != null and steam.has_method("isCloudEnabledForAccount") and steam.has_method("isCloudEnabledForApp"):
		return bool(steam.call("isCloudEnabledForAccount")) and bool(steam.call("isCloudEnabledForApp"))
	return false


static func get_platform_summary() -> String:
	if is_steam_active() and _steam_ready:
		return "Steamworks（云存档已就绪）" if is_cloud_enabled() else "Steamworks"
	return "独立单机版"


static func unlock_achievement(ach_id: String) -> bool:
	if ach_id.is_empty() or not _steam_ready or not is_steam_active():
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
	if unlocked_map.is_empty() or not _steam_ready or not is_steam_active():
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
	if not _steam_ready or not is_steam_active():
		return false
	var steam: Object = Engine.get_singleton("Steam")
	if steam != null and steam.has_method("isOverlayNeedsPresent"):
		return bool(steam.call("isOverlayNeedsPresent"))
	return false
