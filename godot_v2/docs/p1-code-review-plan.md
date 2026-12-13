# P1 代码整改计划

## 目标
在不破坏当前 2175 项自动化断言的前提下，降低主脚本耦合并提升工程自检可信度。

## 步骤

### P1-1：修复工程自检警告（本轮完成）
- 修复检查器对 GDScript 三引号多行字符串的误判。
- 修复 `main.gd` 中实际跨行字符串，改为显式 `\\n`。
- 验收：工程自检 0 错误 / 0 警告；检查器自身 `--selftest` 通过；全量测试通过。

### P1-2：抽离存档流程
- 新增存档协调器，迁移槽位、自动存档、读档和存档元数据逻辑。
- 暂不改变 `GameState` 存档格式与业务语义。
- 验收：存档 round-trip、旧档迁移、自动存档、三槽位 UI 全部通过。

### P1-3：抽离开局流程
- 迁移标题页、开局向导、剧本/主角/总部选择。
- 保持 `Main` 对外信号和现有测试查找路径兼容。
- 验收：开局向导 E2E、剧本初始化、总部选择测试通过。

### P1-4：抽离事件与通知流程
- 迁移月结事件、报纸、时代事件、里程碑和庆祝动画。
- 不改变事件顺序和弹窗优先级。
- 验收：月推进、事件弹窗、报纸、终局流程测试通过。

### P1-5：拆分 HUD 与面板路由
- 迁移顶栏刷新、现金/负债/声望显示、视图切换和面板打开关闭。
- 最后处理，避免同时改变 UI 层级和业务流程。
- 验收：UI 冒烟、深度 UI E2E、布局与触控测试通过。

## 本轮状态
- P1-1：完成
- P1-2：完成（新增 `core/save_flow_controller.gd`）
- P1-3：完成（新增 `core/start_flow_controller.gd`）
- P1-4：完成（新增 `core/notice_flow_controller.gd`）
- P1-5：完成（新增 `core/hud_flow_controller.gd`）

## 本轮验证
- 检查器自检：通过
- 工程自检：0 错误 / 0 警告
- 全量测试：2175 passed / 0 failed
- Shader：3 个外部 + 7 个内联通过
- 资源导入元数据：124 个资源全部配对

## 说明
本轮采用“控制器先抽职责、Main 保留兼容入口”的渐进式拆分：
- `Main` 仍保留现有私有方法名，兼容当前 E2E 测试与 UI 节点查找；
- 存档、开局状态、通知队列、HUD/视图状态已具备独立控制器边界；
- 未引入 Autoload，未改变存档格式、节点根结构或玩法数值；
- 事件展示和面板路由仍由 Main/GamePanels 负责，避免一次重构造成行为变化。

# 下一阶段 P1：三项可执行计划

> 目标：不改变玩法、存档格式和既有 UI 测试契约，把“控制器骨架已存在”推进到“状态只有一个来源、现金路径可静态审计、控制器可独立回归”。
>
> 基线：Godot 4.3、Windows、`2175 passed / 0 failed`、工程自检 `0 错误 / 0 警告`。
>
> 执行规则：每个子步骤完成后先跑针对性检查，再跑全量测试；出现回归立即回退当前子步骤，不跨步骤叠加修改。

## P1-A：控制器成为唯一状态源

### A0｜建立现状快照

**状态：已完成（2026-12-13）**

报告：`docs/p1-a0-state-snapshot.md`

**改动：** 不改代码，只记录重复字段和调用点。

**重点字段：**

- `Main._notice_queue` ↔ `NoticeFlowController.queue`
- `Main._autosave_path_override` / `_autosave_backup_override` / `_last_autosave_turn` ↔ `SaveFlowController`
- `Main.selected_protagonist` / `selected_starter_landmark` / `selected_scenario` / `selected_hardcore` / `selected_endless` ↔ `StartFlowController`
- `Main.active_view` / `_diorama_mode` ↔ `HudFlowController`

**验收：** 输出字段映射表；不允许出现未登记的双写字段。

### A1｜先切换“读路径”

**审计状态：已完成（2026-12-13）**

报告：`docs/p1-a1-read-audit.md`

结论：当前仍有 12 个未统一读/写点，最高风险是通知队列双队列并行维护。具体编号为 A1-N1~N4、A1-S1~S3、A1-H1~H3、A1-SV1~SV2。

按控制器分组，把 Main 中的读取改为控制器读取，但暂时保留 Main 字段作为兼容镜像：

- 显示开局选择时读 `_start_flow`；
- 判断当前视图时读 `_hud_flow.active_view`；
- 判断观景模式时读 `_hud_flow.diorama_mode`；
- 自动存档状态读 `_save_flow.last_autosave_turn`；
- 通知数量、队列状态读 `_notice_flow`。

**验收：** 全量测试仍为 2175 项通过；静态搜索确认新增逻辑不再读取旧字段作为业务判断。

### A2｜切换“写路径”

把所有修改入口集中到控制器：

- `set_view()` / `set_diorama()`
- `set_step()` / `select_*()` / `toggle_*()`
- `bind()` / `reset()` / `perform_autosave()`
- `append_notice()` / `remove_panel()` / `pop_front()`

Main 只调用控制器方法，不直接写控制器内部字段。

**验收：** 控制器字段的写入点仅限控制器自身和初始化绑定；新增控制器单测通过。

### A3｜删除 Main 重复状态

确认 A1/A2 稳定后，删除 Main 中的重复字段，保留必要的 UI 临时变量。不得删除 E2E 直接读取的兼容字段，除非同步修改测试契约。

**回滚点：** A3 单独提交；若 UI E2E 失败，只回退 A3，不回退 A1/A2。

**完成标准：**

- 每个业务状态只有一个权威来源；
- `Main` 不直接维护通知队列；
- 视图和开局状态不再双写；
- 全量测试 `2175 passed / 0 failed`。

## P1-B：现金路径静态门禁

### B0｜生成现金路径清单

扫描 `godot_v2/core/*.gd` 中所有：

```gdscript
state.cash += ...
state.cash -= ...
```

为每条记录：文件、行号、函数、业务含义、当前 `record_ledger()`、目标桶、是否允许例外。

**产物：** `docs/cash-path-matrix.csv`。

### B1｜补齐唯一归属

优先处理最容易污染经营利润的路径：

1. 工资、租金、广告、利息；
2. 代理签约费、续约费、库存采购；
3. 物业购买、建设、押金、出售；
4. 股票买入、卖出、股息；
5. 研发、人才、法务、NPC 事件。

第一阶段不新增财务桶也可以，先保证每条路径进入现有桶；新增桶必须另立存档迁移方案。

### B2｜实现统一现金入口

新增统一方法，建议放在 `GameState`：

```gdscript
func apply_cash_delta(amount: int, bucket: String, reason: String) -> bool:
    # 校验 bucket、更新 cash、写入 month_ledger、记录来源
```

迁移顺序：先迁移 1 个模块验证，再迁移其余模块。禁止一次性全局替换。

**验收：**

- 现金变动和对应月账桶金额相等；
- 非法 bucket 被拒绝或明确记录；
- 失败交易不改变现金；
- `other_cash_net` 只剩白名单路径。

### B3｜加入静态检查器规则

扩展工程检查器：

- 发现直接 `state.cash +=/-=` 时报告位置；
- 若附近没有统一入口或显式例外标记，则报错；
- 输出现金路径数量、已覆盖数量、例外数量。

**完成标准：** 新增现金路径会让检查器失败，不能靠测试遗漏掩盖。

## P1-C：控制器独立单测

### C0｜新增四个测试文件

```text
tests/save_flow_controller_test.gd
tests/start_flow_controller_test.gd
tests/notice_flow_controller_test.gd
tests/hud_flow_controller_test.gd
```

测试只依赖控制器，不实例化完整 Main，不创建真实 UI。

### C1｜SaveFlowController 测试矩阵

- 无状态时保存失败；
- 破产状态禁止自动存档；
- 自动存档成功后更新 `last_autosave_turn`；
- 写入失败时不更新回合标记；
- 最近存档按 `saved_unix` 选择；
- 槽位 0、-1、1/2/3 路径映射正确。

### C2｜StartFlowController 测试矩阵

- 步骤输入限制在 0—2；
- 空主角回退 `speculator`；
- 空剧本回退 `1984`；
- 总部 ID 原样保存；
- 硬核和无尽模式切换一次只翻转一次；
- `reset()` 恢复完整默认值。

### C3｜NoticeFlowController 测试矩阵

- FIFO 顺序；
- 空队列 `pop_front()` 返回空字典；
- 按 panel 删除；
- 清空后 size 为 0；
- payload 和 sfx 原样保留。

### C4｜HudFlowController 测试矩阵

- 非 `office` 输入回退 `city`；
- 观景模式状态正确切换；
- 触控模式始终隐藏广告卡；
- `1120×740` 为显示边界；
- 小于任一边界时隐藏广告卡；
- `reset()` 恢复城市普通模式。

### C5｜接入统一测试入口

把四个测试加入 `run_all_tests.ps1`，并为每个测试增加：

- 退出码检查；
- `[SUITE_COMPLETE]` 哨兵；
- `SCRIPT ERROR` / `Parse Error` / 泄漏检查；
- 独立 passed/failed 统计。

**完成标准：** 原有 2175 项断言全部通过，并新增控制器断言；断言预算同步增加，不得降低原预算。

## 推荐执行顺序

```text
P1-A0 → P1-A1 → P1-C（先测控制器）
       ↓
     P1-A2 → P1-A3
       ↓
     P1-B0 → P1-B1 → P1-B2 → P1-B3
```

理由：先把状态边界和独立测试建立起来，再改现金路径；现金路径改动最大，最后接入静态门禁，便于定位回归。

## 每步固定验收命令

```bash
python "C:/Users/FLY/.workbuddy/plugins/marketplaces/experts/plugins/godot-game-suite/skills/godot-game-suite/scripts/check_godot_project.py" \
  "C:/Users/FLY/Downloads/StartupRoad/godot_v2" \
  --spec "C:/Users/FLY/Downloads/StartupRoad/godot_v2/project-spec.json"
```

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Users\FLY\Downloads\StartupRoad\godot_v2\run_all_tests.ps1"
```

## 三项最终验收标准

| 项目 | 完成定义 |
|---|---|
| 唯一状态源 | Main 不再双写业务状态，控制器字段有唯一读写边界 |
| 现金静态门禁 | 每条现金路径有唯一桶或明确例外；新增未登记路径会失败 |
| 控制器单测 | 四个控制器可独立运行测试，接入总测试入口，原有断言无回归 |
