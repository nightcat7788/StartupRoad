extends Control
## 开场长卷氛围层：时代色调洗色 + 暖黑暗角 + 漂移暖色光尘 + 银杏落叶。
## 由 IntroScrollOverlay 以 preload 方式引用（不声明 class_name，避免依赖编辑器类缓存刷新）。
## 只用 1 个着色器矩形与 1 个 CPUParticles2D，不新增任何 Label 绘制。

const SHADER_PATH: String = "res://assets/shaders/intro_atmosphere.gdshader"
const LEAF_COUNT: int = 28
const LEAF_LIFETIME: float = 9.0
const DUST_DEFAULT: float = 0.55
const VIGNETTE_DEFAULT: float = 0.42

# 四个时代的洗色（Opt1 清朗晴空冷蓝递进，告别怀旧暖黄罩层）
const ERA_TINTS: Array = [
	Color(0.84, 0.91, 1.0, 0.08),
	Color(0.80, 0.90, 1.0, 0.08),
	Color(0.76, 0.88, 1.0, 0.09),
	Color(0.68, 0.86, 0.98, 0.10),
]
# 落叶强度：前两个时代有银杏，2014 年后淡出
const ERA_LEAF: Array = [1.0, 0.8, 0.35, 0.0]
# 每章最后 22% 的进度用于把色调平滑过渡到下一时代
const ERA_BLEND_START: float = 0.78

var _rect: TextureRect = null
var _mat: ShaderMaterial = null
var _leaves: CPUParticles2D = null
var _time: float = 0.0
var _era_count: int = 4


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_layer()
	_build_leaves()


func setup(era_count: int) -> void:
	_era_count = maxi(1, era_count)


func _process(delta: float) -> void:
	# 开场层隐藏期间（绝大多数时间）不必空转：全屏着色器 uniform 与 28 粒子都不需要更新
	if not is_visible_in_tree():
		return
	_time += delta
	if _mat != null:
		_mat.set_shader_parameter("time_sec", _time)


func _build_layer() -> void:
	var sh: Shader = load(SHADER_PATH) as Shader
	if sh == null:
		# 着色器缺失时静默降级：只保留落叶，画面不会被白块盖住
		return
	_rect = TextureRect.new()
	_rect.texture = _make_white_tex()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("vignette", VIGNETTE_DEFAULT)
	_mat.set_shader_parameter("dust_amount", DUST_DEFAULT)
	_rect.material = _mat
	add_child(_rect)


func _build_leaves() -> void:
	_leaves = CPUParticles2D.new()
	_leaves.amount = LEAF_COUNT
	_leaves.lifetime = LEAF_LIFETIME
	_leaves.preprocess = LEAF_LIFETIME
	_leaves.randomness = 0.7
	_leaves.texture = _make_leaf_tex()
	_leaves.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_leaves.emission_rect_extents = Vector2(700.0, 20.0)
	_leaves.direction = Vector2(-0.3, 0.95).normalized()
	_leaves.spread = 26.0
	_leaves.gravity = Vector2(-10.0, 24.0)
	_leaves.initial_velocity_min = 62.0
	_leaves.initial_velocity_max = 118.0
	_leaves.angular_velocity_min = -95.0
	_leaves.angular_velocity_max = 95.0
	_leaves.angle_min = 0.0
	_leaves.angle_max = 360.0
	_leaves.scale_amount_min = 0.7
	_leaves.scale_amount_max = 1.6
	_leaves.color_ramp = _make_leaf_ramp()
	_leaves.modulate.a = 0.0
	add_child(_leaves)


func layout_for(vp: Vector2) -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = vp
	if _rect != null:
		_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_rect.position = Vector2.ZERO
		_rect.size = vp
		if _mat != null:
			_mat.set_shader_parameter("aspect", vp.x / maxf(1.0, vp.y))
	if _leaves != null:
		_leaves.position = Vector2(vp.x * 0.5, -18.0)
		_leaves.emission_rect_extents = Vector2(vp.x * 0.62, 20.0)


func apply(progress: float) -> void:
	var n: int = _era_count
	var cf: float = clampf(progress, 0.0, 1.0) * float(n)
	var idx: int = clampi(int(floor(cf)), 0, n - 1)
	var frac: float = cf - floor(cf)
	var nxt: int = mini(idx + 1, n - 1)
	var mix_v: float = 0.0
	if idx < n - 1:
		mix_v = clampf((frac - ERA_BLEND_START) / (1.0 - ERA_BLEND_START), 0.0, 1.0)
	if _mat != null:
		_mat.set_shader_parameter("tint_now", ERA_TINTS[mini(idx, ERA_TINTS.size() - 1)])
		_mat.set_shader_parameter("tint_next", ERA_TINTS[mini(nxt, ERA_TINTS.size() - 1)])
		_mat.set_shader_parameter("era_mix", mix_v)
	if _leaves != null:
		var a_cur: float = float(ERA_LEAF[mini(idx, ERA_LEAF.size() - 1)])
		var a_nxt: float = float(ERA_LEAF[mini(nxt, ERA_LEAF.size() - 1)])
		_leaves.modulate.a = lerpf(a_cur, a_nxt, mix_v)


static func _make_white_tex() -> ImageTexture:
	var img: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(img)


static func _make_leaf_tex() -> ImageTexture:
	var sz: int = 16
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz) - 0.5
			var v: float = (float(y) + 0.5) / float(sz) - 0.5
			# 银杏叶：沿主轴收窄的椭圆
			var half_w: float = maxf(0.07, 0.24 * (1.0 - absf(u) * 1.1))
			var du: float = u / 0.44
			var dv: float = v / half_w
			var d: float = sqrt(du * du + dv * dv)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf((1.0 - d) * 2.6, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func _make_leaf_ramp() -> Gradient:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.14, 0.72, 1.0])
	g.colors = PackedColorArray([
		Color(0.93, 0.70, 0.22, 0.0),
		Color(0.95, 0.72, 0.24, 0.92),
		Color(0.90, 0.60, 0.20, 0.85),
		Color(0.85, 0.55, 0.18, 0.0),
	])
	return g
