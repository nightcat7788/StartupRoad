# P1-A0 状态现状快照

- 工程：`godot_v2`
- 引擎：Godot 4.3
- 快照日期：2026-12-13
- 目标：为 P1-A1「先切换读路径」建立可复核基线
- 本轮：只读盘点，未修改游戏源码

## 1. 基线验证

| 项目 | 当前结果 |
|---|---|
| `main.gd` | 5069 行 |
| GDScript 总数 | 87 个 |
| P1 控制器 | 4 个，已存在 |
| 工程结构 | 上一轮 0 错误 / 0 警告 |
| 全量测试 | 上一轮 2175 passed / 0 failed |

## 2. 字段映射总表

| 状态主题 | Main 字段 | 控制器权威字段 | 当前关系 | A0 结论 |
|---|---|---|---|---|
| 通知队列 | `_notice_queue` | `NoticeFlowController.queue` | **双状态，Main 仍是主写入/主读取** | 未完成唯一化 |
| 自动存档路径 | `_autosave_path_override` | `SaveFlowController.autosave_path_override` | Main 向控制器复制 | **双状态** |
| 自动存档备份路径 | `_autosave_backup_override` | `SaveFlowController.autosave_backup_override` | Main 向控制器复制 | **双状态** |
| 最近自动存档回合 | `_last_autosave_turn` | `SaveFlowController.last_autosave_turn` | Main 回读控制器并继续使用 | **双状态** |
| 开局主角 | `selected_protagonist` | `StartFlowController.protagonist_id` | Main 保留镜像，选择入口同步 | **双状态** |
| 初始总部 | `selected_starter_landmark` | `StartFlowController.starter_landmark_id` | Main 保留镜像，选择入口同步 | **双状态** |
| 开局剧本 | `selected_scenario` | `StartFlowController.scenario_id` | Main 保留镜像，选择入口同步 | **双状态** |
| 硬核模式 | `selected_hardcore` | `StartFlowController.hardcore_mode` | Main 保留镜像，切换入口同步 | **双状态** |
| 无尽模式 | `selected_endless` | `StartFlowController.endless_mode` | Main 保留镜像，切换入口同步 | **双状态** |
| 主视图 | `active_view` | `HudFlowController.active_view` | 切换入口同步，但 Main 直接读取较多 | **Main 仍是主要读取方** |
| 观景模式 | `_diorama_mode` | `HudFlowController.diorama_mode` | 设置入口同步，但 Main 直接读取较多 | **Main 仍是主要读取方** |

## 3. 控制器当前能力

### 3.1 SaveFlowController

文件：`core/save_flow_controller.gd`

已有能力：

- `bind()`
- `reset()`
- `find_first_save_path()`
- `perform_autosave()`
- `save_slot()`
- `load_slot()`
- `save_fail_reason()`

当前缺口：

- Main 仍持有路径 override 字段；
- Main 仍维护 `_last_autosave_turn` 镜像；
- 是否允许写入 `can_write` 仍由 Main 决定；
- 尚无控制器独立测试。

### 3.2 StartFlowController

文件：`core/start_flow_controller.gd`

已有能力：

- `reset()`
- `set_step()`
- `select_protagonist()`
- `select_starter_landmark()`
- `select_scenario()`
- `toggle_hardcore()`
- `toggle_endless()`

当前缺口：

- Main 仍保留全部 `selected_*` 镜像；
- UI 刷新和业务计算仍直接读取 Main 字段；
- 控制器没有校验主角、剧本、地标 ID 是否属于 DataLoader 有效集合；
- 尚无控制器独立测试。

### 3.3 NoticeFlowController

文件：`core/notice_flow_controller.gd`

已有能力：

- `clear()`
- `append_notice()`
- `remove_panel()`
- `pop_front()`
- `is_empty()`
- `size()`

当前缺口：

- Main 仍在 3 处直接 `append()`；
- Main 仍在多个位置直接 `clear()`、`filter()`、`pop_front()`；
- `_drain_notice_queue()` 当前同时操作 Main 队列和控制器队列；
- 两个队列可能发生漂移；
- 尚无控制器独立测试。

### 3.4 HudFlowController

文件：`core/hud_flow_controller.gd`

已有能力：

- `reset()`
- `set_view()`
- `set_diorama()`
- `should_show_map_ad_card()`

当前缺口：

- Main 仍直接读取 `active_view` 约 8 处；
- Main 仍直接读取 `_diorama_mode` 多处；
- HUD 刷新逻辑仍集中在 `_sync_all_views()`；
- 尚无控制器独立测试。

## 4. Main 关键读写点

### 通知队列

Main 直接操作位置：

- `_open_ui_panel()`：过滤月报通知
- `_reset_session_ui_state()`：清空
- `_on_advance_month()`：清空、读取 size、推进通知
- `_on_advance_quarter()`：清空、读取 size、推进通知
- `_enqueue_turn_notices()`：追加
- `_enqueue_monthly_gazette()`：过滤并追加
- `_drain_notice_queue()`：读取、pop、清空

**结论：通知队列是当前最危险的双状态点。**

### 开局状态

Main 直接读取位置集中在：

- `_ensure_step2_3d_backdrop()`
- `_refresh_step2_map_pins()`
- `_current_preview_start_cash()`
- `_refresh_start_wizard_styles()`
- `_on_start_new_game()`

选择写入已经部分经过 `_start_flow`，但 Main 镜像仍是实际业务读取来源。

### HUD / 视图状态

Main 直接读取位置集中在：

- `_unhandled_key_input()`
- `_sync_map_overlay_visibility()`
- `_sync_era_card_visibility()`
- `_sync_panel_overlay_state()`
- `_set_diorama_mode()`
- `_switch_main_view()`
- `_sync_all_views()`

### 存档状态

Main 与 `SaveFlowController` 的同步位置：

- `_perform_autosave()`：Main override 复制到控制器
- `_on_save_slot()`：Main override 复制到控制器
- `_reset_session_ui_state()`：Main 与控制器分别重置

## 5. 风险排序

| 优先级 | 风险 | 证据 | 影响 |
|---|---|---|---|
| P0 | 无已证实阻断问题 | 全量测试上一轮通过 | 当前可继续开发 |
| P1 | 通知队列双写 | Main 仍直接 append/filter/pop，控制器另有 queue | 通知丢失、重复或队列长度错位 |
| P1 | 开局状态双读 | Main 仍直接读取 selected_* | UI 显示与控制器状态可能不一致 |
| P1 | HUD 状态双读 | Main 直接读取 active_view / diorama | 视图切换和 UI 显示可能漂移 |
| P1 | 存档标记双写 | Main 和 SaveFlowController 都持有 last turn | 自动存档判断可能使用过期镜像 |
| P2 | 控制器缺独立测试 | 当前只有总流程测试 | 局部重构难以快速定位 |
| P2 | 控制器输入校验不足 | StartFlowController 只做字符串/范围回退 | 非法 ID 可能延迟到业务层才暴露 |

## 6. A1 建议切换顺序

严格按以下顺序改读路径，不先删字段：

1. **先处理 NoticeFlowController**：让 `_enqueue_*` 只调用 `append_notice()`，`_drain_notice_queue()` 只从控制器 pop。
2. **再处理 HudFlowController**：把视图判断统一改读 `_hud_flow.active_view` / `_hud_flow.diorama_mode`。
3. **再处理 StartFlowController**：`_refresh_start_wizard_styles()`、预览地图和 `_on_start_new_game()` 改读控制器。
4. **最后处理 SaveFlowController**：统一读取 `last_autosave_turn`，并封装写入策略。
5. 运行控制器单测后，才进入 A2 写路径切换和 A3 删除 Main 镜像。

## 7. A0 验收结论

- [x] 已列出 11 个目标状态字段
- [x] 已建立 Main ↔ Controller 映射
- [x] 已标出当前双写/双读关系
- [x] 已列出关键读写函数
- [x] 已确定 P1 风险顺序
- [x] 已给出 A1 具体切换顺序
- [ ] 尚未执行 A1 代码修改
- [ ] 尚未删除 Main 重复状态
- [ ] 尚未新增控制器单测
