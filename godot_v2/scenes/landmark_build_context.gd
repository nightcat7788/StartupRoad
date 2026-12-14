class_name LandmarkBuildContext
extends RefCounted

# 各地标建筑函数共享的只读输入与顶部高度输出。
# 将原本集中在 _build_landmark_architecture 的局部状态显式化，
# 便于按建筑类型拆分，同时避免在 helper 之间传递十几个位置参数。
var root_n: Node3D = null
var center: Vector3 = Vector3.ZERO
var lid: int = 0
var zt: String = "mixed"
var floors: int = 12
var is_owned: bool = false
var role: String = ""
var is_hq: bool = false
var h_main: float = 20.0
var sign_name: String = ""
var era_y: int = 1984
var glass_era: bool = false
var map_era: int = 0 # 0=1984砖瓦朝晖 / 1=2000千禧银玻 / 2=2020智算未来青金城
var is_custom_dev: bool = false
var rival_name: String = ""
var lot_i: int = 0
var site_level: int = 1
var dimmed: bool = false
var top_h: float = 20.0
