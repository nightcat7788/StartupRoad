# P1-A1 统一读控制器审计

- 工程：`godot_v2`
- 审计日期：2026-12-13
- 范围：`scenes/main.gd` 与 4 个 FlowController
- 本轮：只读审计，未修改游戏源码
- 前置：P1-A0 已完成

## 结论

当前 A1 尚未完成。4 组状态的控制器已经存在，但 `Main` 仍保留大量业务读取；其中通知队列还存在明显的双队列并行维护，属于最高风险项。

### 风险排序

| 优先级 | 状态组 | 当前结论 |
|---|---|---|
| P1 | 通知队列 | **未统一**：Main 直接 append/filter/clear/is_empty/pop_front，控制器只部分参与 |
| P1 | 开局状态 | **未统一**：选择写入部分走控制器，但预览、UI、正式开局全部仍读 Main 镜像 |
| P1 | HUD / 视图 | **未统一**：Main 直接读取 `active_view` 与 `_diorama_mode`，控制器只接管写入入口 |
| P1 | 存档状态 | **未统一**：Main 仍是 override 配置和最近存档回合的实际来源/读取方 |

## 1. 通知队列：最高风险

### Main 仍直接读写

当前直接操作包括：

- `Main._notice_queue.clear()`：多个重置、终局和推进分支
- `Main._notice_queue.append(...)`：重要通知和月报入队
- `Main._notice_queue.filter(...)`：移除月报或指定面板通知
- `Main._notice_queue.is_empty()`：判断是否可弹窗
- `Main._notice_queue.pop_front()`：消费队首
- `Main._notice_queue.size()`：传给弹窗剩余数量

### 控制器实际参与范围

`NoticeFlowController` 当前只在以下位置被动参与：

- `_reset_session_ui_state()` 调用 `clear()`
- `_drain_notice_queue()` 的清理分支调用 `clear()`
- `_drain_notice_queue()` 消费时调用 `pop_front()`

入队、过滤、空判断、长度判断仍然使用 Main 队列。

### 结论

这是实际的双队列：

```text
Main._notice_queue        ← 真实队列
NoticeFlowController.queue ← 部分同步队列
```

可能导致：

- Main 队列有通知但 Controller 队列为空；
- Controller 消费一次后，Main 又继续消费另一份队列；
- `size()` 传给面板的剩余数量与 Controller 实际数量不一致。

### A1 首要改动

将以下操作全部改成控制器 API：

```gdscript
_notice_flow.append_notice(panel, payload, sfx)
_notice_flow.remove_panel(panel)
_notice_flow.clear()
_notice_flow.is_empty()
_notice_flow.size()
_notice_flow.pop_front()
```

A1 阶段保留 `_notice_queue` 作为测试兼容镜像，但不再作为业务状态源。

## 2. 开局状态：读路径尚未统一

### 已经统一的部分

以下选择写入已经部分经过控制器：

```gdscript
_start_flow.select_protagonist(pid)
_start_flow.select_starter_landmark(lid)
_start_flow.select_scenario(scen_id)
_start_flow.toggle_hardcore()
_start_flow.toggle_endless()
```

### 仍直接读取 Main 镜像的位置

#### `selected_protagonist`

- `_ensure_step2_3d_backdrop()`：创建预览游戏
- `_current_preview_start_cash()`：计算预览现金
- `_refresh_start_wizard_styles()`：刷新角色信息
- `_on_start_new_game()`：正式创建游戏

#### `selected_starter_landmark`

- `_refresh_step2_map_pins()`：选中地图针
- `_ensure_step2_3d_backdrop()`：创建预览游戏和选中地标
- `_select_starter_office()`：同步地图选中
- 面板关闭回调：恢复地图选中
- `_on_start_new_game()`：正式创建游戏

#### `selected_scenario`

- `_ensure_step2_3d_backdrop()`：创建预览游戏
- `_select_scenario()` 后的预览和样式刷新
- `_refresh_start_wizard_styles()`：剧本卡、日期、资金和倍率
- `_show_start_screen()`：开局回到默认状态时的显示
- `_on_start_new_game()`：正式创建游戏

#### `selected_hardcore` / `selected_endless`

- `_ensure_step2_3d_backdrop()`：预览游戏
- `_current_preview_start_cash()`：硬核资金折扣
- `_refresh_start_wizard_styles()`：按钮状态和现金预览
- `_on_start_new_game()`：正式创建游戏

### 结论

当前结构是：

```text
选择动作：部分走 StartFlowController
业务读取：仍读 Main.selected_*
```

如果未来 Controller 状态与 Main 镜像不同，预览、UI 和正式开局可能出现不一致。

### A1 建议读法

增加 Main 内部只读访问器，先不直接改测试字段：

```gdscript
func _start_protagonist_id() -> String:
    return _start_flow.protagonist_id if _start_flow != null else selected_protagonist
```

同理增加：

```text
_start_landmark_id()
_start_scenario_id()
_start_hardcore_enabled()
_start_endless_enabled()
```

先将业务读取全部改成访问器；A3 再删除 Main 镜像。

## 3. HUD / 视图状态：写统一、读未统一

### 已经统一的部分

视图切换写入已经经过：

```gdscript
_hud_flow.set_view(v)
_hud_flow.set_diorama(on)
```

### 仍直接读取 Main 的位置

#### `active_view`

- 快捷键 H：判断当前是否城市
- Tab：城市 / 办公室切换
- 时代卡显示条件
- 地图浮层显示条件
- 隐藏 UI 按钮显示条件
- HUD 当前页签样式

#### `_diorama_mode`

- 移动端返回处理
- Escape 退出观景模式
- H 键切换观景模式
- 地图浮层显隐
- 指挥条显隐
- 面板遮罩状态
- 打开面板前退出观景模式
- 进入游戏和回到菜单时重置

### 结论

当前结构是：

```text
写入：HudFlowController
读取：Main.active_view / Main._diorama_mode
```

控制器还不是唯一状态源。

### A1 建议读法

增加统一访问器：

```gdscript
func _current_view() -> String:
    return _hud_flow.active_view if _hud_flow != null else active_view

func _is_diorama_mode() -> bool:
    return _hud_flow.diorama_mode if _hud_flow != null else _diorama_mode
```

所有业务判断先改用访问器；A3 再处理兼容字段。

## 4. 存档状态：配置和回合标记未统一

### `_autosave_path_override`

Main 仍决定是否使用临时路径，并把值复制给 Controller：

```gdscript
_save_flow.autosave_path_override = _autosave_path_override
```

### `_autosave_backup_override`

同样由 Main 持有并复制给 Controller。

### `_last_autosave_turn`

当前写入/读取链：

```text
SaveFlowController.perform_autosave()
→ Controller.last_autosave_turn
→ Main._last_autosave_turn 镜像
→ _maybe_autosave() 读取 Main 镜像
```

### 结论

路径 override 属于“测试注入配置”，可以暂时由 Main 持有；但最近自动存档回合属于运行状态，不应同时在 Main 和 Controller 中维护。

### A1 建议

- `_last_autosave_turn` 的业务判断改读 `_save_flow.last_autosave_turn`；
- `_last_autosave_turn` 暂时保留为测试兼容镜像；
- override 路径先不删除，后续迁移到统一测试配置对象；
- `_perform_autosave()` 和 `_on_save_slot()` 使用同一套 Controller 配置绑定方法，避免重复复制。

## 5. 测试兼容约束

当前 E2E 测试直接读取 Main 字段：

```text
selected_starter_landmark
active_view
_diorama_mode
_notice_queue
```

因此 A1 不应立即删除这些字段。

正确顺序：

```text
A1：业务读路径改控制器 / 访问器，Main 字段保留镜像
A2：业务写路径全部改控制器
A2 回归测试
A3：评估是否更新测试契约并删除镜像
```

## 6. A1 未统一项清单

| 编号 | 未统一项 | 处理建议 | 级别 |
|---|---|---|---|
| A1-N1 | 通知 append 仍写 Main 队列 | 改 `append_notice()` | P1 |
| A1-N2 | 通知 filter 仍写 Main 队列 | 改 `remove_panel()` | P1 |
| A1-N3 | 通知 size/is_empty 仍读 Main 队列 | 改 Controller API | P1 |
| A1-N4 | 通知 pop 仍以 Main 队列为主 | Controller 成为真实队列 | P1 |
| A1-S1 | 预览创建仍读 selected_* | 改 StartFlow 访问器 | P1 |
| A1-S2 | 开局 UI 刷新仍读 selected_* | 改 StartFlow 访问器 | P1 |
| A1-S3 | 正式开局仍读 selected_* | 改 StartFlow 访问器 | P1 |
| A1-H1 | 快捷键仍读 active_view | 改 HudFlow 访问器 | P1 |
| A1-H2 | 地图/HUD 显隐仍读 active_view | 改 HudFlow 访问器 | P1 |
| A1-H3 | 多处逻辑仍读 _diorama_mode | 改 HudFlow 访问器 | P1 |
| A1-SV1 | 自动存档判断仍读 Main 回合标记 | 改读 SaveFlowController | P1 |
| A1-SV2 | override 复制逻辑重复 | 封装 Controller 配置绑定 | P2 |

## 7. 建议下一步

先做 **A1-N1 到 A1-N4 通知队列统一**，原因：

1. 风险最高；
2. 控制器 API 已经具备；
3. 不影响开局和 HUD；
4. 回归范围最容易控制；
5. 完成后可以直接进入控制器单测。

本轮审计未修改源码。
