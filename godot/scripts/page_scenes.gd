extends Control

signal action_requested(action: String, payload: String)

const Iso = preload("res://scripts/isometric_visuals.gd")
const DESIGN_SIZE := Vector2(1200, 260)
const INK := Color("#17283a")
const NAVY := Color("#142436")
const PAPER := Color("#f4ead7")
const AMBER := Color("#e2a33d")
const GREEN := Color("#237d63")
const BLUE := Color("#4c82a8")
const STEEL := Color("#536778")
const FLOOR := Color("#d3dcd7")

var page_id := "projects"
var projection_mode := "isometric_2_5d"
var game_state: Dictionary = {}
var elapsed := 0.0
var hover_id := ""
var hotspots: Array[Dictionary] = []
var artwork: Dictionary = {}
var view_scale := 1.0
var view_offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for id in ["software", "hardware", "game", "agency"]:
		artwork[id] = load("res://assets/products/cards/" + id + ".png")
	_rebuild_hotspots()
	mouse_exited.connect(func() -> void:
		hover_id = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()
	)

func sync_state(next_state: Dictionary) -> void:
	game_state = next_state.duplicate(true)
	_rebuild_hotspots()
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _rebuild_hotspots() -> void:
	hotspots.clear()
	match page_id:
		"projects":
			_add_hotspot("repair", "电子设备维修网点 · 点击承接", Rect2(45, 102, 340, 140), "project", "repair")
			_add_hotspot("assembly", "微机装机与培训 · 点击承接", Rect2(430, 102, 340, 140), "project", "assembly")
			_add_hotspot("network", "园区网络改造 · 点击承接", Rect2(815, 102, 340, 140), "project", "network")
		"research":
			_add_hotspot("software", "办公软件 · 点击立项", Rect2(45, 100, 340, 145), "research", "software")
			_add_hotspot("hardware", "兼容个人电脑 · 点击立项", Rect2(430, 100, 340, 145), "research", "hardware")
			_add_hotspot("game", "原创电脑游戏 · 点击立项", Rect2(815, 100, 340, 145), "research", "game")
		"market":
			var agency: Dictionary = game_state.get("agency", {})
			_add_hotspot("agency", "代理仓 · 采购补货" if bool(agency.get("signed", false)) else "代理仓 · 签订代理合同", Rect2(45, 102, 330, 140), "restock" if bool(agency.get("signed", false)) else "sign_agency", "")
			for order in game_state.get("orders", []):
				if String(order.get("status", "")) == "open":
					_add_hotspot("delivery", "订单货车 · 交付 " + String(order.get("product_name", "产品")), Rect2(430, 102, 340, 140), "deliver", String(order.get("id", "")))
					break
			_add_hotspot("advertise", "市场广告屏 · 投放广告", Rect2(825, 102, 330, 140), "advertise", "")
		"talent":
			_add_hotspot("engineering", "研发工位 · 招聘工程师", Rect2(45, 105, 250, 137), "hire", "")
			_add_hotspot("production", "生产工位 · 招聘专员", Rect2(335, 105, 250, 137), "hire_role", "production")
			_add_hotspot("sales", "销售工位 · 招聘专员", Rect2(625, 105, 250, 137), "hire_role", "sales")
			_add_hotspot("training", "培训黑板 · 组织团队培训", Rect2(915, 100, 240, 142), "train", "")
		"estate":
			_add_hotspot("office", "公司办公室 · 升级容量", Rect2(45, 100, 340, 145), "upgrade_office", "")
			_add_hotspot("shop", "中关村商铺 · 点击购买", Rect2(430, 100, 340, 145), "buy_property", "shop")
			_add_hotspot("office_floor", "写字楼楼层 · 点击购买", Rect2(815, 100, 340, 145), "buy_property", "office_floor")
		"finance":
			var loan: Dictionary = game_state.get("loan", {})
			if loan.is_empty():
				_add_hotspot("small_loan", "周转贷款 · 申请 ¥50,000", Rect2(45, 105, 340, 137), "borrow_loan", "small")
				_add_hotspot("growth_loan", "成长贷款 · 申请 ¥150,000", Rect2(430, 105, 340, 137), "borrow_loan", "growth")
			else:
				_add_hotspot("repay", "当前贷款 · 提前结清", Rect2(45, 105, 340, 137), "repay_loan", "")
			for receivable in game_state.get("receivables", []):
				if String(receivable.get("status", "")) == "pending":
					_add_hotspot("receivable", "应收账款 · 折价回款", Rect2(815, 105, 340, 137), "collect_receivable", String(receivable.get("id", "")))
					break
		"report":
			_add_hotspot("save", "档案柜 · 保存游戏", Rect2(800, 105, 110, 137), "save", "")
			_add_hotspot("load", "档案柜 · 读取存档", Rect2(925, 105, 110, 137), "load", "")
			_add_hotspot("new", "新公司 · 重新开始", Rect2(1050, 105, 110, 137), "new", "")

func _add_hotspot(id: String, label: String, rect: Rect2, action: String, payload: String) -> void:
	hotspots.append({"id": id, "label": label, "rect": rect, "action": action, "payload": payload})

func _draw() -> void:
	view_scale = minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	view_offset = (size - DESIGN_SIZE * view_scale) * 0.5
	draw_set_transform(view_offset, 0.0, Vector2.ONE * view_scale)
	_draw_background()
	match page_id:
		"projects": _draw_projects()
		"research": _draw_research()
		"market": _draw_market()
		"talent": _draw_talent()
		"estate": _draw_estate()
		"finance": _draw_finance()
		"report": _draw_report()
		"start": _draw_start()
	_draw_hover()

func _draw_background() -> void:
	draw_rect(Rect2(0, 0, 1200, 260), NAVY)
	var floor := Iso.diamond(Vector2(600, 185), 1160, 160)
	draw_colored_polygon(floor, FLOOR)
	for index in range(1, 10):
		var t := float(index) / 10.0
		draw_line(floor[3].lerp(floor[0], t), floor[2].lerp(floor[1], t), Color("#adbbb5"), 1.0, true)
		draw_line(floor[0].lerp(floor[1], t), floor[3].lerp(floor[2], t), Color("#adbbb5"), 1.0, true)
	draw_polyline(PackedVector2Array([floor[0], floor[1], floor[2], floor[3], floor[0]]), INK, 2.0, true)
	var titles := {
		"projects": ["商业项目 · 2.5D 合同中心", "等距立体场景 · 点击维修、装机或网络改造承接合同"],
		"research": ["自研产品 · 2.5D 研发实验室", "等距立体研发台 · 软件、硬件与游戏同步展示"],
		"market": ["市场订单 · 2.5D 代理发货中心", "立体仓储、车辆与广告屏 · 点击设施直接经营"],
		"talent": ["人才团队 · 2.5D 部门办公室", "点击立体工位招聘，点击培训黑板提升团队"],
		"estate": ["地产投资 · 2.5D 中关村街区", "立体建筑与层窗 · 升级办公室或购买街区资产"],
		"finance": ["财务融资 · 2.5D 银行资金中心", "点击银行、资金台或应收账板办理业务"],
		"report": ["经营报表 · 2.5D 企业数据中心", "实时趋势与立体档案柜 · 点击柜子管理游戏"],
		"start": ["中关村启示录 2 · 2.5D", "从一间立体科技工坊开始，建立你的产品与商业网络"]
	}
	var copy: Array = titles.get(page_id, titles["projects"])
	_label(copy[0], Vector2(28, 37), 25, PAPER)
	_label(copy[1], Vector2(30, 67), 14, Color("#b8cbd2"))
	draw_circle(Vector2(1140, 39), 18 + sin(elapsed * 2.0), AMBER)
	draw_circle(Vector2(1140, 39), 8, PAPER)

func _draw_projects() -> void:
	var current: Dictionary = game_state.get("project", {})
	_contract_site(Vector2(210, 208), "维修网点", BLUE, "repair", current)
	_contract_site(Vector2(600, 208), "微机装机", GREEN, "assembly", current)
	_contract_site(Vector2(990, 208), "园区网络", AMBER, "network", current)

func _contract_site(base: Vector2, title: String, color: Color, id: String, current: Dictionary) -> void:
	Iso.box(self, base, 245, 68, 12, color.darkened(0.15))
	if id == "repair":
		Iso.box(self, base + Vector2(0, -16), 82, 48, 48, color)
		draw_line(base + Vector2(-25, -78), base + Vector2(24, -48), PAPER, 7.0, true)
		draw_circle(base + Vector2(27, -47), 9, AMBER, false, 4.0, true)
	elif id == "assembly":
		Iso.computer(self, base + Vector2(0, -15), AMBER)
	else:
		Iso.box(self, base + Vector2(0, -12), 110, 42, 20, INK)
		for offset in [Vector2(-37, -48), Vector2(34, -43), Vector2(0, -70)]:
			draw_circle(base + offset, 8, PAPER)
		draw_line(base + Vector2(-37, -48), base + Vector2(34, -43), AMBER, 3.0)
		draw_line(base + Vector2(-37, -48), base + Vector2(0, -70), AMBER, 3.0)
		draw_line(base + Vector2(34, -43), base + Vector2(0, -70), AMBER, 3.0)
	var active := String(current.get("id", "")) == id
	_tag(title, base + Vector2(-72, 37), 144)
	if active:
		_label("剩余 %d 月" % int(current.get("months_left", 0)), base + Vector2(-35, 59), 13, GREEN)

func _draw_research() -> void:
	var research: Dictionary = game_state.get("research", {})
	_lab_station(Vector2(210, 211), "software", "办公软件", research)
	_lab_station(Vector2(600, 211), "hardware", "个人电脑", research)
	_lab_station(Vector2(990, 211), "game", "电脑游戏", research)

func _lab_station(base: Vector2, id: String, title: String, research: Dictionary) -> void:
	Iso.box(self, base, 245, 74, 42, Color("#718b91"))
	Iso.computer(self, base + Vector2(-45, -48), GREEN)
	if artwork.has(id):
		draw_texture_rect(artwork[id], Rect2(base + Vector2(25, -116), Vector2(76, 66)), false)
		var scan_x := base.x + 28 + fmod(elapsed * 32.0, 68.0)
		draw_line(Vector2(scan_x, base.y - 112), Vector2(scan_x, base.y - 53), Color("#e7efb7"), 2.0)
	var active := String(research.get("type", "")) == id
	var progress := int(research.get("progress", 0)) if active else 0
	_tag(title, base + Vector2(-68, 38), 136)
	_label("研发 %d%%" % progress if active else "点击立项", base + Vector2(-38, 59), 13, GREEN if active else INK)
	if active:
		draw_rect(Rect2(base + Vector2(-70, 65), Vector2(140, 5)), INK)
		draw_rect(Rect2(base + Vector2(-70, 65), Vector2(140.0 * progress / 100.0, 5)), GREEN)

func _draw_market() -> void:
	Iso.box(self, Vector2(205, 205), 230, 70, 70, Color("#755c43"))
	var agency: Dictionary = game_state.get("agency", {})
	if bool(agency.get("signed", false)):
		for index in range(4):
			Iso.package(self, Vector2(145 + index * 40, 139), AMBER)
	if artwork.has("agency"):
		draw_texture_rect(artwork["agency"], Rect2(240, 99, 76, 66), false)
	_tag("代理仓 · 库存 %d" % int(agency.get("inventory", 0)) if bool(agency.get("signed", false)) else "代理仓 · 点击签约", Vector2(115, 236), 190)
	Iso.truck(self, Vector2(590 + sin(elapsed * 1.4) * 8.0, 202), GREEN)
	_tag("订单货车", Vector2(535, 239), 120)
	Iso.box(self, Vector2(995, 202), 180, 34, 85, INK)
	_label("品牌广告", Vector2(946, 150), 22, AMBER)
	_label("市场曝光", Vector2(954, 176), 14, PAPER)
	_tag("点击投放广告", Vector2(924, 237), 150)

func _draw_talent() -> void:
	_workstation(Vector2(170, 213), "研发", BLUE, 0)
	_workstation(Vector2(460, 213), "生产", GREEN, 1)
	_workstation(Vector2(750, 213), "销售", AMBER, 2)
	Iso.box(self, Vector2(1035, 195), 180, 30, 78, INK)
	_label("团队培训", Vector2(986, 148), 21, PAPER)
	_label("能力＋4 · 士气＋5", Vector2(970, 175), 13, AMBER)
	_tag("在岗 %d 人" % int(game_state.get("staff", 0)), Vector2(975, 234), 125)

func _workstation(base: Vector2, title: String, color: Color, index: int) -> void:
	Iso.box(self, base, 200, 62, 35, Color("#8d6745"))
	Iso.computer(self, base + Vector2(32, -42), color)
	Iso.person(self, base + Vector2(-52 + sin(elapsed + index) * 3, 8), color, elapsed * 5.0 + index)
	_tag(title + " · 点击招聘", base + Vector2(-72, 40), 150)

func _draw_estate() -> void:
	Iso.building(self, Vector2(210, 215), 205, 86, 84, BLUE, 3)
	Iso.building(self, Vector2(600, 220), 205, 86, 54, GREEN, 2)
	Iso.building(self, Vector2(990, 211), 205, 86, 108, AMBER, 4)
	_tag("公司办公室 · 升级", Vector2(123, 244), 176)
	_tag("中关村商铺 · 购买", Vector2(513, 244), 176)
	_tag("写字楼楼层 · 购买", Vector2(903, 244), 176)

func _draw_finance() -> void:
	Iso.building(self, Vector2(210, 216), 200, 84, 78, AMBER, 2)
	_tag("周转贷款 · ¥50,000", Vector2(115, 242), 190)
	for index in range(4):
		Iso.box(self, Vector2(600, 213 - index * 17), 100, 65, 14, AMBER)
	_tag("成长贷款 · ¥150,000", Vector2(505, 242), 190)
	Iso.box(self, Vector2(990, 195), 160, 35, 84, Color("#d8e4df"))
	for y in [140, 158, 176]:
		draw_line(Vector2(945, y), Vector2(1035, y + 8), STEEL, 3.0)
	_tag("应收账款 · 回款", Vector2(910, 242), 165)
	_label("可用现金 ¥%d" % int(game_state.get("cash", 0)), Vector2(484, 93), 14, INK)

func _draw_report() -> void:
	Iso.box(self, Vector2(390, 210), 610, 46, 105, Color("#d8e4df"))
	_label("实时经营趋势", Vector2(142, 125), 19, INK)
	var history: Array = game_state.get("metrics_history", [])
	var points := PackedVector2Array()
	var count := mini(history.size(), 12)
	for index in range(count):
		var row: Dictionary = history[history.size() - count + index]
		var cash := maxf(0.0, float(row.get("cash", 0)))
		points.append(Vector2(150 + index * 42, 190 - minf(52.0, cash / 20000.0)))
	if points.size() >= 2:
		draw_polyline(points, GREEN, 4.0, true)
	for point in points:
		draw_circle(point, 4, AMBER)
	draw_line(Vector2(146, 193), Vector2(654, 193), STEEL, 2.0)
	for index in range(3):
		var base := Vector2(845 + index * 125, 215)
		Iso.box(self, base, 90, 52, 90, [AMBER, BLUE, GREEN][index])
		draw_rect(Rect2(base + Vector2(-21, -76), Vector2(42, 9)), INK)
		_tag(["保存", "读取", "新游戏"][index], base + Vector2(-38, 34), 76)

func _draw_start() -> void:
	for index in range(9):
		var base := Vector2(105 + index * 125, 222 - (index % 2) * 16)
		Iso.building(self, base, 90, 54, 42 + (index % 4) * 18, [BLUE, GREEN, STEEL][index % 3], 2 + index % 3)
	Iso.box(self, Vector2(1050, 130), 80, 60, 18, AMBER)
	_label("1984", Vector2(1024, 110), 22, INK)

func _tag(text: String, pos: Vector2, width: float) -> void:
	draw_rect(Rect2(pos - Vector2(6, 20), Vector2(width, 27)), NAVY)
	_label(text, pos, 14, PAPER)

func _draw_hover() -> void:
	for hotspot in hotspots:
		var rect: Rect2 = hotspot.rect
		if String(hotspot.id) == hover_id:
			draw_rect(rect, Color(0.84, 0.62, 0.24, 0.10))
			draw_rect(rect, AMBER, false, 3.0)
			_label(String(hotspot.label), rect.position + Vector2(8, -7), 16, AMBER)
			return

func _label(text: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)

func _hotspot_at(point: Vector2) -> Dictionary:
	for hotspot in hotspots:
		if Rect2(hotspot.rect).has_point(point):
			return hotspot
	return {}

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var point: Vector2 = (event.position - view_offset) / maxf(0.01, view_scale)
		var hovered := _hotspot_at(point)
		hover_id = String(hovered.get("id", ""))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hovered.is_empty() else Control.CURSOR_ARROW
		tooltip_text = String(hovered.get("label", ""))
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var point: Vector2 = (event.position - view_offset) / maxf(0.01, view_scale)
		var selected := _hotspot_at(point)
		if not selected.is_empty():
			action_requested.emit(String(selected.action), String(selected.payload))
			get_viewport().set_input_as_handled()
