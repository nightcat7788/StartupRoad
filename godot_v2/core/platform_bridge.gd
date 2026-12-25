class_name PlatformBridge
extends RefCounted

# 零外部依赖的平台（Steamworks / GodotSteam）薄抽象层（v2.8 B方案正式实装）：
# 当未接入 GodotSteam 单例时，所有方法安全降级为无副作用空操作，支持独立发行与 Steam 双轨构建。

const STEAM_ACHIEVEMENT_MAP: Dictionary = {
	"ach_first_million": "STEAM_ACH_FIRST_MILLION",
	"ach_first_own_prod": "STEAM_ACH_FIRST_OWN_PROD",
	"ach_v3_master": "STEAM_ACH_V3_MASTER",
	"ach_first_hq_owned": "STEAM_ACH_FIRST_HQ_OWNED",
	"ach_real_estate_tycoon": "STEAM_ACH_REAL_ESTATE_TYCOON",
	"ach_ipo_bell": "STEAM_ACH_IPO_BELL",
	"ach_stock_guru": "STEAM_ACH_STOCK_GURU",
	"ach_first_ma": "STEAM_ACH_FIRST_MA",
	"ach_lawsuit_champ": "STEAM_ACH_LAWSUIT_CHAMP",
	"ach_five_partners": "STEAM_ACH_FIVE_PARTNERS",
	"ach_full_43_years": "STEAM_ACH_FULL_43_YEARS",
	"ach_grade_sss": "STEAM_ACH_GRADE_SSS",
	"ach_all_five_protags": "STEAM_ACH_ALL_FIVE_PROTAGS",
	"ach_hardware_factory": "STEAM_ACH_HARDWARE_FACTORY",
	"ach_billion_empire": "STEAM_ACH_BILLION_EMPIRE",
	"ach_legend_collector": "STEAM_ACH_LEGEND_COLLECTOR",
	"ach_ocean_freight_10": "STEAM_ACH_OCEAN_FREIGHT_10",
	"ach_global_network_4": "STEAM_ACH_GLOBAL_NETWORK_4",
	"ach_twin_cities": "STEAM_ACH_TWIN_CITIES",
	"ach_bubble_hunter": "STEAM_ACH_BUBBLE_HUNTER",
	"ach_black_friday_boom": "STEAM_ACH_BLACK_FRIDAY_BOOM",
	"ach_short_squeeze_win": "STEAM_ACH_SHORT_SQUEEZE_WIN",
	"ach_lone_summit": "STEAM_ACH_LONE_SUMMIT",
	"ach_service_master": "STEAM_ACH_SERVICE_MASTER",
	"ach_global_odm_king": "STEAM_ACH_GLOBAL_ODM_KING",
	"ach_board_strategist": "STEAM_ACH_BOARD_STRATEGIST",
}

static var _initialized: bool = false
static var _steam_ready: bool = false
static var last_rich_presence: String = ""


static func is_steam_active() -> bool:
	return Engine.has_singleton("Steam")


static func mapped_steam_achievement_id(ach_id: String) -> String:
	return String(STEAM_ACHIEVEMENT_MAP.get(ach_id, ach_id))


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
	last_rich_presence = status_text
	if status_text.is_empty() or not _steam_ready or not is_steam_active():
		return
	var steam: Object = Engine.get_singleton("Steam")
	if steam != null and steam.has_method("setRichPresence"):
		steam.call("setRichPresence", "status", status_text)
		steam.call("setRichPresence", "steam_display", "#StatusFull")


static func format_game_rich_presence(state: GameState, data: DataLoader = null) -> String:
	if state == null:
		return "在主菜单筹备创业"
	var nw: int = state.net_worth(data) if data != null else state.cash
	var mode_s: String = " [硬核]" if state.hardcore_mode else (" [无尽]" if state.endless_mode else "")
	return "%s · 经营「%s」 · 净资产 %s%s" % [state.date_string(), state.company_name, ThemeFactory.fmt_compact_money(nw), mode_s]


static func update_game_rich_presence(state: GameState, data: DataLoader = null) -> void:
	set_rich_presence(format_game_rich_presence(state, data))


static func is_cloud_enabled() -> bool:
	if not _steam_ready or not is_steam_active():
		return false
	var steam: Object = Engine.get_singleton("Steam")
	if steam != null and steam.has_method("isCloudEnabledForAccount") and steam.has_method("isCloudEnabledForApp"):
		return bool(steam.call("isCloudEnabledForAccount")) and bool(steam.call("isCloudEnabledForApp"))
	return false


static func cloud_sync_status_summary() -> Dictionary:
	var active: bool = is_steam_active() and _steam_ready
	var cloud_on: bool = is_cloud_enabled()
	if active and cloud_on:
		return {"ok": true, "mode": "steam_cloud", "label": "● Steamworks 云存档已就绪 · 本地与云端自动同步"}
	if active:
		return {"ok": true, "mode": "steam_local", "label": "● Steamworks 已连接 · 云存档已在客户端关闭（使用本地双备份）"}
	return {"ok": true, "mode": "standalone", "label": "● 独立单机模式 · 本地原子双备份防丢档已启用"}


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
	var api_name: String = mapped_steam_achievement_id(ach_id)
	if steam.has_method("setAchievement"):
		steam.call("setAchievement", api_name)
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
				steam.call("setAchievement", mapped_steam_achievement_id(String(ach_id)))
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
