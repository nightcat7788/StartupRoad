# StartupRoad v2.8.0 Design System UI 设计库草稿初审

> 初审日期：2026-12-12  
> 工程：`godot_v2`  运行环境：Godot 4.3-stable / GL Compatibility  
> 输入稿：`C:\Users\FLY\Downloads\StartupRoad_v2.8.0_DesignSystem_UI_Artworks.zip`

## S1｜结论摘要

1. **设计稿资产包可作为 V2.8 UI 的视觉基准候选**：压缩包内含 31 张完整高分辨率原稿、2 张缩略总览板、目录映射说明和透明 PNG 切片素材；目录映射已明确到 `ThemeFactory`、`UiWidgets`、主界面及各经营面板。
2. **现有工程已经完成大部分设计系统落地**：`godot_v2/DESIGN.md`、`ui/theme_factory.gd`、`ui/ui_widgets.gd` 与多个模块化面板均已使用 V2.8 语义令牌和组件体系。
3. **本轮工程自检通过**：Godot 4.3 headless editor 启动成功；`tests/deep_ui_e2e.gd` 输出 `steps=21/21`、`passed=404`、`failed=0`。
4. **当前不建议直接改根场景或 Autoload**：草稿与现有工程已经形成稳定的节点/面板边界，应先完成设计冻结和逐图对照，再进入局部视觉差异修正。

## S2｜适用口径声明

### 需求收敛表

| 已明确 | 按假设补的 | 待确认 |
|---|---|---|
| 用户提供的是 StartupRoad v2.8.0 UI 设计库草稿；目标工程是当前工作区 `godot_v2`。 | **【假设 H1】**：本轮目标是完成设计库初审与工程对接判断，而不是立刻重做全部界面。 | Q1：是否将该压缩包正式冻结为 V2.8 的唯一视觉基准？ |
| 设计库包含 31 张 16:9 母版图、透明立绘/办公楼/图标切片和目录映射。 | **【假设 H2】**：当前 Godot 版本按工程配置使用 Godot 4.3，不迁移引擎版本。 | Q2：下一轮优先做哪一组逐图像素/布局对照：主菜单、3D沙盘，还是经营面板？ |
| 目录映射已指向 `ui/theme_factory.gd`、`ui/ui_widgets.gd`、`scenes/main.gd` 与各面板脚本。 | **【假设 H3】**：本轮不修改存档格式、根节点结构和 Autoload 划分。 | Q3：透明 PNG 切片是否要正式复制进 `godot_v2/assets/art` 并替换现有同名素材？ |

### 设计基线

- 工程配置：Godot 4.3、1366×820 逻辑视口，窗口覆盖尺寸 1920×1080，`canvas_items` 拉伸。
- 设计基线：暖沙亚麻、古铜、深炭绿、鼠尾草绿、远山蓝、朱砂红；8pt 间距阶梯；字号下限 12px；PC 与触屏单列适配。
- 地图技术基线：采用现有实时 3D 沙盘，不采用静态 2.5D 背景；设计稿中的沙盘/等距模型感属于视觉风格，不是技术实现约束。
- 资产包目录说明明确写出 31 张原稿均为 `2720×1530`，并给出设计图到 GDScript 模块的代码映射。

## S3｜依据与推导

| 结论 | 依据 | 状态 |
|---|---|---|
| 资产包结构完整 | 压缩包清单显示 60 个文件，总解压体积约 90.3 MB；包含总览、规范、主标题、3D沙盘、经营面板、事件弹窗、历史稿、透明切片。 | 已核验 |
| 设计稿与代码模块可追溯 | `README_设计图目录与代码映射清单.md` 将图稿逐项映射到 `ThemeFactory`、`UiWidgets`、`main.gd`、`city_3d_maquette.gd` 和经营面板。 | 已核验 |
| 视觉规范已进入代码 | `DESIGN.md` 定义色彩、字号、圆角、布局、动效、反模式；`theme_factory.gd` 定义同名/对应语义颜色、字号、间距及触屏适配函数。 | 已核验 |
| UI 回归状态良好 | Godot headless editor 启动成功；深度 UI E2E 测试 21/21 steps，404 passed，0 failed。 | 已核验 |
| 资产尚未等于最终工程资源 | 本轮只核验压缩包目录与代码映射，未将压缩包整体复制入项目，也未逐张对照截图中的像素/裁切/锚点。 | 待核验 |

### 已识别设计资产分层

1. **规范层**：色彩、无白边图标、核心组件、PC 地标抽屉与 Android 单列适配。
2. **入口层**：主菜单、四十年时代长卷、创业启航三幕。
3. **世界层**：3D 云海多岛沙盘、总部办公室内景。
4. **经营层**：卖场、研发、生产、金融、人才、并购、地产、商报、驾驶舱。
5. **事件层**：上市庆典、月度快报、时代号外、外交会谈、终局结算、存档设置。
6. **历史层**：早期合版、地图演进与已弃用风格探索稿，不能与定稿层混用。
7. **资源层**：5 位主角立绘、4 栋初创楼、17 枚 V2.8 图标。

## S4｜判断或计算链条

### 1. 资产规模

- 完整原稿：`31 × 2720 × 1530`，每张像素数为 `4,161,600`。
- 若按 RGB 24-bit 估算，单张未压缩图像约 `11.9 MiB`，31 张约 `369 MiB`；实际 JPEG 压缩包体积显著更小，因此运行时不应把 31 张母版图全部作为 UI 贴图常驻。
- 工程落地建议：母版图只用于设计对照；运行时只保留切片、背景图和必要装饰，避免把审稿素材直接当生产资源。

### 2. 视口与缩放

- 设计母版宽高比：`2720 / 1530 ≈ 1.778`。
- 工程逻辑视口宽高比：`1366 / 820 ≈ 1.666`。
- 结论：母版为 16:9，而当前逻辑视口不是 16:9；若用整张母版直接铺满，会出现上下/左右裁切或留边。应优先使用锚点布局、九宫格/切片、可伸缩背景和独立内容层，不能照搬整张截图坐标。

### 3. 回归证据

```text
Godot Engine v4.3.stable.official
=== ZGC V2 Deep GUI End-to-End Interactive Suite ===
DEEP_UI_E2E_SENTINEL: steps=21/21
DEEP_UI_E2E_RESULTS: passed=404 failed=0
[SUITE_COMPLETE]
```

这证明当前主要交互路径和已有 V2.8 UI 断言没有回归；不等于逐像素视觉验收通过。

## S5｜实操动作

### 本轮已执行

1. 读取 UI 设计库压缩包清单与 `README_设计图目录与代码映射清单.md`。
2. 核验工程设计文档、Godot 配置、`ThemeFactory` 令牌和现有 UI 测试。
3. 执行 Godot 4.3 headless editor 自检。
4. 执行 `tests/deep_ui_e2e.gd` 深度 UI 端到端测试。
5. 生成本初审报告；未改动现有工程代码、场景结构和资源。

### 下一轮推荐执行顺序

| 优先级 | 动作 | 验收证据 |
|---|---|---|
| P0 | 先确认 Q1，冻结设计基准图与历史废案边界 | 设计冻结清单，状态 `frozen` |
| P1 | 对照图 #31 主界面、图 #24/#25 启航三幕做视觉差异表 | 每张图记录锚点、层级、尺寸、裁切、字号、颜色、差异项 |
| P1 | 对照规范图 #03 和 #09 检查语义令牌、PC抽屉、Android单列 | 令牌检查 + 1366×820 / 触屏单列截图 |
| P2 | 再处理 13 个经营面板的局部布局差异 | 每个面板一项回归测试或视觉检查点 |
| P2 | 只把需要运行时的透明切片纳入生产资源目录 | 资源清单、尺寸校验、引用路径校验 |

### 可直接运行的验证命令

```bat
"C:\Users\FLY\Downloads\StartupRoad\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --path "C:\Users\FLY\Downloads\StartupRoad\godot_v2" --editor --quit

"C:\Users\FLY\Downloads\StartupRoad\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --path "C:\Users\FLY\Downloads\StartupRoad\godot_v2" --script "res://tests/deep_ui_e2e.gd"
```

预期：第二条命令输出 `steps=21/21`、`failed=0`，并以 `[SUITE_COMPLETE]` 结束。

### 可直接运行的 Godot 4.3 UI 令牌示例

```gdscript
extends Control

signal primary_action_pressed

const ThemeFactoryScript: Script = preload("res://ui/theme_factory.gd")

func _ready() -> void:
	var action_button: Button = Button.new()
	action_button.text = "确认经营方案"
	action_button.custom_minimum_size = Vector2(160.0, ThemeFactoryScript.eff_btn_height(34.0))
	action_button.add_theme_font_size_override("font_size", ThemeFactoryScript.eff_font_size(13))
	action_button.add_theme_color_override("font_color", ThemeFactoryScript.COL_BRAND_CREAM_TEXT)
	action_button.add_theme_color_override("font_hover_color", ThemeFactoryScript.COL_BRAND_CREAM_TEXT)
	action_button.add_theme_stylebox_override("normal", ThemeFactoryScript.make_button_box(ThemeFactoryScript.COL_PRIMARY, ThemeFactoryScript.COL_PRIMARY, 7, 1))
	action_button.pressed.connect(_on_primary_action_pressed)
	add_child(action_button)

func _on_primary_action_pressed() -> void:
	primary_action_pressed.emit()
```

> 说明：该片段依赖工程现有 `ThemeFactory.make_button_box` 签名；本轮仅作为组件接线样例，未写入工程文件，避免在设计未冻结前引入无必要改动。

## S6｜边界与待核实

| 事项 | 影响 | 提供方 | 闭合方式 | 不闭合后果 | 当前状态 |
|---|---|---|---|---|---|
| 设计库是否冻结为唯一视觉基准 | 决定后续是否允许改颜色、布局和组件规格 | 用户/项目负责人 | 确认 Q1 并形成冻结清单 | 逐图对照可能反复返工 | 待确认 |
| 16:9 母版与 1366×820 逻辑视口差异 | 影响背景裁切、抽屉宽度和信息密度 | 工程配置与 UI 设计 | 选择适配策略并截图验收 | 直接按母版坐标会溢出或留边 | 已识别，待视觉验收 |
| 压缩包切片是否替换现有资源 | 影响运行时美术引用和素材版本 | 用户/美术资源负责人 | 提供替换清单后逐项导入 | 可能出现同名资源版本混用 | 待确认 |
| 逐像素视觉一致性 | 深度 E2E 无法覆盖截图层面的像素差异 | 工程/美术 | 运行指定分辨率截图并逐图对照 | 不能宣称“视觉定稿” | 未执行 |
| 历史探索稿与定稿稿边界 | 防止废案样式重新进入运行时 | 设计库 README | 将 `06_前期迭代过程与备选探索留档` 标为只读参考 | 风格方向可能漂移 | 已识别 |

## 本轮产出

- `docs/reviews/UI-DESIGN-LIBRARY-V2.8-DRAFT-REVIEW-2026-12-12.md`
- Godot 4.3 headless editor 自检通过。
- V2.8 深度 UI E2E：404 passed / 0 failed。
- 未修改现有工程代码和场景。

## 未完成

- 未完成 31 张原稿的逐图视觉差异核对。
- 未完成透明 PNG 切片正式导入/替换。
- 未形成正式 `frozen` 设计冻结清单。

## 建议下一步

优先确认 Q1；确认后从图 #31 主界面与图 #24/#25 启航三幕开始，建立“设计稿 → 场景节点 → 脚本 → 测试断言”的追溯表，再进行局部视觉修正。

银橙AI出品，官网 https://yinchengai.cn/，反馈邮箱：yincheng@yinchengai.cn，微信公众号：银橙AI。
