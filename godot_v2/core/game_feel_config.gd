class_name GameFeelConfig
extends RefCounted

# 集中化商业游戏手感与视听反馈调优常量（参照 OpenGame game-feel-craft & game-design-system）
const CASH_ROLL_DURATION: float = 0.36
const MODAL_POP_DURATION: float = 0.16
const MODAL_START_SCALE: float = 0.965
const BUTTON_HOVER_SCALE: float = 1.03
const BUTTON_PRESS_SCALE: float = 0.97

const BGM_BASE_DB: float = -20.0
const BGM_DUCK_DB: float = -25.5
const BGM_DUCK_HOLD_SEC: float = 0.55
const BGM_DUCK_RESTORE_SEC: float = 0.45
const SFX_BASE_DB: float = -10.0
const SFX_PITCH_JITTER: float = 0.04

const MILESTONE_BANNER_DURATION: float = 2.8
const MAP_HOVER_LIFT_PX: float = 3.0
const MAP_BURST_SMALL: int = 8
const MAP_BURST_MEDIUM: int = 14
const MAP_BURST_HEAVY: int = 22

# 批次 3：人物动效（总部内景）
const CHAR_FLIP_DURATION: float = 0.18
const CHAR_FLIP_MIN_ABS: float = 0.08
const CHAR_SELECT_BREATH_PERIOD: float = 1.6
const CHAR_SELECT_RING_ALPHA_MIN: float = 0.22
const CHAR_SELECT_RING_ALPHA_MAX: float = 0.68
const CHAR_SELECT_RING_SCALE_MIN: float = 0.92
const CHAR_SELECT_RING_SCALE_MAX: float = 1.12
const CHAR_WALK_BOB_SPEED_SCALE: float = 0.95
const CHAR_WALK_BOB_MAX_PX: float = 3.2
const CHAR_WALK_BOB_FREQ_BASE: float = 4.0
const CHAR_WALK_BOB_FREQ_SPEED: float = 0.55

# 批次 3：车辆动效（城市地图 agents 层）
const VEH_TURN_SLOWDOWN: float = 0.55
const VEH_ACCEL_RATE: float = 1.45
const VEH_DECEL_RATE: float = 2.20
const VEH_MAX_ANGULAR_SPEED: float = 6.2
const VEH_BRAKE_DECEL_THRESHOLD: float = 0.35
const VEH_CORNER_INSET: float = 0.28

# 批次 3：昼夜光影（城市地图 sky 层 + top 层）
const DAY_CYCLE_SEC: float = 60.0
const LAMP_GLOW_ALPHA_MAX: float = 0.42
const LAMP_GLOW_RADIUS_OUTER: float = 20.0
const LAMP_GLOW_RADIUS_INNER: float = 8.5
