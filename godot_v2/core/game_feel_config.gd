class_name GameFeelConfig
extends RefCounted

# 集中化商业游戏手感与视听反馈调优常量（参照 OpenGame game-feel-craft & game-design-system）
const CASH_ROLL_DURATION: float = 0.28
const MODAL_POP_DURATION: float = 0.16
const MODAL_START_SCALE: float = 0.98
const BUTTON_HOVER_SCALE: float = 1.0
const BUTTON_PRESS_SCALE: float = 0.97

const BGM_BASE_DB: float = -20.0
const BGM_DUCK_OFFSET_DB: float = 5.5
const BGM_DUCK_HOLD_SEC: float = 0.55
const BGM_DUCK_RESTORE_SEC: float = 0.45
const SFX_BASE_DB: float = -10.0
const SFX_PITCH_JITTER: float = 0.04

const MILESTONE_BANNER_DURATION: float = 2.4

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

# 昼夜循环周期（3D 沙盘自动模式）
const DAY_CYCLE_SEC: float = 60.0

# v3.8.0 微交互反馈节奏
const SP_FLASH_DURATION: float = 0.24
const MANDATE_PULSE_DURATION: float = 0.18
