# 《创业之路》v2.6｜深度代码质量审查

> **【归档状态 · 2026-12-08】** 本文为 v2.6 基线（HEAD `8b01a60`）的历史审查归档，**不代表当前工程状态**。
> 当前 HEAD 已推进至 `13110ed`，全量断言 **1587** 项全绿（`90+607+298+149+93+350`）。
> 本文 P1/P2 结论中，「统一月账大量现金路径未归类」「性能缺少正式基线与门禁」「rival 抢楼无 balance 证据」
> 三项已在下列提交中解决，请勿按本文结论评估现状：
> - `94b6272` 配额混算修复（共享外协池 + 按厂分账两层限制）
> - `9292c62` `operating_expense` / `non_operating` 账桶补齐（core 现金变动 89/89 闭环）
> - `13110ed` `run_render_probe.ps1` 性能门禁接线 + rival 抢楼 43 年 long-run 平衡探针
>
> 归档位置：`docs/reviews/`。下文原样保留，未按后续修复改写。

> 审查日期：2026-12-08  
> 审查基线：HEAD `8b01a60`，Godot 4.3 + GDScript，Windows，`godot_v2/`   
> 审查原则：本轮只审查与记录，不修改游戏源码；结论以当前代码、测试输出和可复核搜索结果为依据。

## 0. 结论先行

当前工程**可以继续开发和试玩，但还不适合作为“财务口径已封闭、性能已有门禁”的发布基线**。

- **功能回归：通过。** `run_all_tests.ps1` 实跑 8 套检查全部通过；6 套计数测试合计 `1446` 项断言通过，UI 冒烟与 2 个着色器编译也通过。
- **P0：暂无。** 未发现会阻断当前启动、月结主链或全量自动化测试的已证实 P0 缺陷。
- **P1：两项。** 统一月账仍有大量现金路径未归类；随机状态字段没有参与随机恢复，存档“可读”不等于“可复现”。
- **P2：三项。** 存档月账桶迁移不完整；城市/办公室性能缺少正式基线与阈值；尚无 CI 和模块覆盖矩阵。
- **非阻断但需修正文档：** 运行输出 UI 中文仍有编码乱码；当前 `README`/旧计划中的历史断言数字需以当前 1446 为准核对。

建议下一阶段仍按：

1. 先把现金流分类闭环；
2. 再补存档迁移与确定性恢复测试；
3. 再建立性能基线与 CI 门禁；
4. 最后才评估首发铺货、IPO 双重计入和评级数值是否需要调整。

---

## 1. 可复核测试证据

### 1.1 全量测试结果

执行命令：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\YQwork\zgcv2\godot_v2\run_all_tests.ps1"
```

结果：

```text
run_tests:       passed=84  failed=0
deep_qa_suite:   passed=536 failed=0
ui_smoke_test:   PASS
deep_ui_e2e:     passed=310 failed=0
audio_suite:     passed=149 failed=0
stage2_anim_test: passed=45 failed=0
stage3_sim_test: passed=322 failed=0
compile_shaders: 2
ALL 8 GODOT V2 TEST SUITES VERIFIED CLEANLY.
```

计数：

```text
84 + 536 + 310 + 149 + 45 + 322 = 1446
```

测试入口本身具有以下门禁：退出码、`[SUITE_COMPLETE]` 哨兵、`SCRIPT ERROR`、`Parse Error`、`ObjectDB instances leaked`。因此本次结果不是“脚本启动后随即退出”的假绿。

### 1.2 测试证据的边界

通过只能证明已有用例通过，不能证明：

- 所有现金流都进入正确月账桶；
- `total_profit` 是严格会计利润；
- 任意损坏存档都能按业务期望降级；
- 3D 城市在目标机器上达到稳定帧时间；
- 未来改动会在合并前自动被 CI 阻断。

---

## 2. P1｜现金流分类未闭环

### 2.1 证据

对 `godot_v2/core/*.gd` 的所有 `state.cash +=` / `state.cash -=` 路径进行结构化盘点，共发现 **82 处直接现金修改**（以当前工作区脚本逐行重算；此前 79 处为初始盘点值）。当前已显式调用 `record_ledger()` 的主要路径包括：

- 销售收入与销货成本；
- 代理/自研库存采购的部分路径；
- 银行贷款、IPO 募资、部分桥接贷款；
- 自有物业余层租金；
- OEM 利润与部分专利授权/版税收入；
- 偿还债务。

未显式归类或归类不足的路径包括：

| 模块 | 现金路径 | 当前风险 | 建议桶/处理 |
|---|---|---|---|
| `estate_sim.gd` | 押金、购楼、拍地、建楼、设施升级、扩建、退租押金、出售物业 | 资产交易被混入 `other_cash_net`，押金与资产购置无法区分 | `deposit_in`、`deposit_refund`、`asset_purchase`、`capex`、`asset_sale`、`facility_capex` |
| `stock_sim.gd` | 买入、卖出、年度分红 | 投资现金流与经营现金流混在 `other_cash_net`；分红未进入月账 | `investment_in`、`investment_out`、`dividend_in`，并单列已实现盈亏 |
| `operations_sim.gd` | 技术平台、立项、追加预算、QA、取消退款、包装/维护/防护 | 研发支出未形成可读投入总额，退款也无对应桶 | `rd_spend`、`rd_refund`、`product_maintenance` |
| `talent_sim.gd` | 招聘、挖角、押金/签约、竞业与股权激励 | 人力投资与一般运营支出不可区分 | `talent_spend`、`equity_incentive` |
| `npc_event_sim.gd` | 聚餐、任务、培训、促销、授权，以及事件奖励/交易 | 事件造成的现金冲击难以解释和回放 | `event_spend`、`event_reward`、必要时 `financing_in` |
| `rivalry_sim.gd` | 茶话会、情报、法务费、赔偿、和解、胜诉回款、并购 | 商战/法务/并购影响被压缩在其他现金 | `legal_spend`、`legal_recovery`、`ma_purchase` |
| `turn_engine.gd` | 工资、租金、广告、利息、法务防火墙 | `fixed_cost` 只在公式中整体扣除，月账无法逐项核对；且 `settle_monthly_rivalry()` 在固定支出后另扣防火墙/逾期赔偿，`fixed_cost` 与事件现金变化存在口径边界 | `payroll`、`rent`、`advertising`、`interest`、`legal_defense`，并单列 `lawsuit_penalty` |
| `progression_sim.gd` | 时代奖励、里程碑奖励、年度奖项 | 奖励来源不透明，经营收入与事件奖励混淆 | `event_reward`、`milestone_reward`、`award_reward` |

### 2.2 当前月账的结构性问题

`GameState.new_month_ledger()` 目前只有 6 个桶：

```gdscript
sales_revenue
sales_cogs
other_operating_rev
inventory_purchase
financing_in
financing_out
```

`TurnEngine.advance_month()` 通过：

```gdscript
other_cash_net = month_cash_delta - (
    sales_rev + other_op_rev - fixed_cost - inv_buy + fin_net
)
```

吸收所有未分类差额。这个做法能让月报“总数对得上”，但不能让玩家或测试回答“钱具体去哪了”。它还会掩盖以下两类错误：

1. 某条新现金路径漏记时，测试只要没有针对该桶断言，就会被 `other_cash_net` 吞掉；
2. 某条路径重复记账时，总现金仍可能变化正确，但分项解释不正确。

### 2.3 不应直接把所有现金流都算经营利润

建议把月账拆成三层，而不是把所有新桶直接相加到 `total_profit`：

- **经营结果：** 销售收入、销售成本、其他经营收入、工资、租金、广告、利息、法务、研发等；
- **投资/资产：** 股票买卖、物业买卖、设施和并购、库存采购与库存成本变化；
- **融资：** 借款、IPO 募资、还本、股权/融资相关现金。

现有 `total_profit += state.cash - cash_before` 仍表示“推进过程内现金变化的累计值”，不应重新命名为严格会计利润。建议保持兼容，新增明确字段或仅改报表标签，不要在没有迁移策略时直接重算旧存档。

### 2.4 P1 验收标准

- 每个现金修改点都有唯一归属桶；
- 月账等式满足：
  `cash_end = cash_open + operating_net + investing_net + financing_net + other_net`；
- `other_net` 只允许为明确的遗留/不可归类事件，并在测试中有上限或白名单；
- 手动交易、自动补货、月结自动销售的同一结果在收入、库存、现金和分类桶上完全一致；
- 借款、IPO、股票交易、物业交易不改变销售毛利；
- 资产购置不被误报为经营费用，销售库存成本只在售出时进入 COGS。

---

## 3. P1｜`rng_state` 未参与随机恢复

### 3.1 证据

`GameState` 有：

```gdscript
var rng_seed: int = 19840101
var rng_state: int = 0
```

并且 `to_dict()` / `from_dict()` 会保存和读取 `rng_state`。但是 `TurnEngine.advance_month()` 每次重新创建随机源并使用：

```gdscript
rng.seed = state.rng_seed + state.turn_index * 7919 + 17
```

其他模块也按回合/项目/产品 ID 派生种子。当前没有搜索到 `rng_state` 在推进逻辑中的读取或写回。结论是：

- 目前游戏使用的是**由 `rng_seed + turn_index` 派生的确定性回合随机**；
- `rng_state` 是保存层的“死字段”，不会影响恢复后的随机序列；
- 如果目标只是“同一回合、同一状态可复现”，现有派生种子足够；
- 如果目标是“保存任意时点的 RNG 游标并继续原序列”，当前实现不满足。

### 3.2 风险

用户在一个月中执行多个随机动作后保存，再读取存档，无法依赖 `rng_state` 恢复到同一个随机游标。未来若把随机调用改为共享 RNG，旧字段又会造成“看起来已支持恢复”的误导。

### 3.3 P1 验收标准

二选一并写入设计契约：

**方案 A：回合派生随机（推荐，改动小）**

- 删除或重命名 `rng_state`，明确保存 `rng_seed`、`turn_index` 和动作序列所需的确定性上下文；
- 测试“同种子 + 同操作序列 = 同结果”；
- 测试存档点前后继续推进与未保存分支一致。

**方案 B：真正的 RNG 游标恢复**

- 统一随机源管理；
- 每次随机操作后写回状态；
- 保存/加载后从该游标继续；
- 测试保存前后随机事件、报价、候选池、股价序列一致。

不能同时保留“声明可恢复的 `rng_state`”和“实际完全不读取它”的模糊状态。

---

## 4. P2｜月账迁移只做整字典回退，不补齐缺失桶

当前读取逻辑：

```gdscript
var ml_raw: Variant = d.get("month_ledger", {})
st.month_ledger = (
    (ml_raw as Dictionary).duplicate(true)
    if (ml_raw is Dictionary and not (ml_raw as Dictionary).is_empty())
    else new_month_ledger()
)
```

如果旧存档带有非空 `month_ledger`，但只包含 `sales_revenue`，则 `sales_cogs`、`inventory_purchase` 等新桶不会被补回字典。当前月结读取时使用 `.get(key, 0)`，短期不会崩溃，但会带来：

- 旧存档 UI 无法区分“真实为零”和“字段不存在”；
- 新增桶后迁移语义依赖调用方默认值；
- `record_ledger()` 会在后续写入时动态生成缺失键，造成存档形状不稳定。

建议加载时以 `new_month_ledger()` 为模板逐键合并旧值，并对值做整数化/范围校验。对 `month_cash_open` 也应校验是否为合理标量，异常时回退到 `cash`。

### P2 验收标准

- 缺失桶自动补齐为 0；
- 非字典月账回退到全量默认桶；
- 字典值为字符串、数组、负数极端值时有明确策略；
- 旧 v2.5、v2.6.0 和当前存档均能通过 round-trip；
- 迁移后 `to_dict()` 的月账键集合稳定。

---

## 5. P2｜城市与办公室没有正式性能基线

### 5.1 已有基础

当前代码已具备可利用的观测点：

- `city_map_layer.gd`：`static_draw_count`、`dynamic_draw_count`、`draw_call_count`、`draw_usec`、`static_redraw_requests`；
- `city_map_view.gd` / `office_interior_view.gd`：父层/静态层绘制耗时与重绘统计；
- `city_3d_maquette.gd`：MultiMesh、动态阴影、接触暗影、树木、水体、车流和夜景等渲染结构。

### 5.2 当前缺口

工作区没有发现：

- `perf-baseline.json` 或等价基线文件；
- 固定机器、GPU、驱动、分辨率和构建配置记录；
- 至少三次采样取中位数的脚本；
- 平均帧时间、长帧占比、内存峰值、加载耗时的统一报告；
- 超阈值自动失败门禁。

`project.godot` 正式视口为 `1366×820`，而历史渲染探针存在 `1366×768` 记录，当前两者不能直接作为同一性能基线。

### 5.3 建议的最小基线

固定以下场景和条件：

1. 城市地图：1984、2026 两个时代快照；默认视角和最大缩放各一组；
2. 总部内景：员工稀疏、员工满载、动画和浮层开启各一组；
3. 3D 城市样板：低/中/高质量档各一组；
4. 分辨率固定为 `1366×820`，渲染器固定 `gl_compatibility`；
5. 每组预热后至少采样 3 次，取中位数。

首版只纳入五项指标：

- 平均帧时间；
- P95 或长帧占比；
- 内存峰值；
- 场景加载耗时；
- 崩溃/脚本错误。

经验起始门槛（需用同机三次采样验证后固化）：平均帧时间恶化超过 5% 失败，长帧占比上升超过 1 个百分点失败，内存峰值上升超过 10% 警告，崩溃或脚本错误零容忍。

---

## 6. P2｜没有 CI 与模块覆盖矩阵

当前工作区未发现 GitHub Actions workflow、性能基线文件；使用测试工程离线检查脚本核对后，结果为：Godot 工程识别通过、定位到 `tests/` 和 10 个测试文件，但因项目采用自定义 `_assert()`/`[SUITE_COMPLETE]` 约定，近似统计为 `CASE_COUNT=0`、`ASSERT_COUNT=0`；性能基线与流水线均为 WARN。该脚本结果不能覆盖真实执行证据，真实执行仍以 `run_all_tests.ps1` 为准。

已有 PowerShell 统一测试入口，已经适合作为 CI 的核心步骤，但仍缺：

- 固定 Godot 4.3 runner 或明确的 Windows runner 环境；
- 测试报告归档；
- Release 导出步骤；
- 存档迁移演练步骤；
- 性能探针步骤；
- 测试失败即阻断的流水线配置。

### 覆盖缺口优先级

| 优先级 | 模块 | 当前证据 | 补测重点 |
|---|---|---|---|
| P1 | `estate_sim.gd` | 有功能测试，但现金分类路径未形成桶断言 | 押金、买楼、拍地、建楼、卖楼、资产快照 |
| P1 | `stock_sim.gd` | 有 IPO/贷款测试，交易与分红账未闭环 | 买卖、手续费、分红、净值与现金三方对账 |
| P1 | `operations_sim.gd` | 有研发行为测试，支出分类未闭环 | 立项、追加、QA、取消退款、发布库存成本 |
| P1 | `rivalry_sim.gd` | 有商战行为测试，赔偿/回款分类缺失 | 胜诉、和解、败诉、法务防火墙、并购 |
| P2 | `talent_sim.gd` | 招聘与成长有覆盖 | 招募/挖角/竞业/股权现金路径和迁移 |
| P2 | `npc_event_sim.gd` | NPC 事件有大量行为覆盖 | 选项现金流逐项归类，奖励/贷款不混淆 |
| P2 | `city_3d_maquette.gd` | 有编译/场景相关检查 | 固定场景帧时间、实例、内存、资源释放 |
| P2 | UI 报表层 | 有 UI E2E | 现金流各桶显示、编码和长数字布局 |

---

## 7. 非阻断问题

### 7.1 测试日志编码

UI 冒烟测试功能通过，但终端出现类似：

```text
Date=1984骞?2鏈?Cash=97800
```

这属于日志编码链路问题，不是当前测试失败。建议统一 Godot 输出、PowerShell 采集和归档文件为 UTF-8，并把日期输出拆成 ASCII 断言字段或在机器可读报告中使用 ISO 日期。

### 7.2 断言文档同步

当前实测计数为 `1446`。旧的改进计划内容仍保留过往 `1433` 等历史基线，不能直接当作当前 HEAD 的事实。建议后续将“历史基线”和“当前 HEAD”分成独立表格，避免把旧证据带入新版本。

---

## 8. 推荐执行顺序

### 阶段 1：账务闭环（P1）

- 先建立现金路径登记表；
- 给所有现金点补唯一桶；
- 将 `fixed_cost` 拆成可读子项；
- 保留 `other_cash_net` 作为临时兜底，但加入白名单和断言；
- 补手动/自动/推进内一致性测试。

**这一阶段不改经济倍率，不修改 `total_profit` 的历史语义。**

### 阶段 2：存档确定性（P1/P2）

- 决定采用回合派生随机还是 RNG 游标；
- 补齐月账桶迁移；
- 增加字段集合、字段类型和 round-trip 检查；
- 增加“存档后继续推进”和“未存档分支”配对测试。

### 阶段 3：性能与流水线（P2）

- 固定 `1366×820 + gl_compatibility`；
- 新增城市/总部/3D 样板性能报告；
- 连续三次采样取中位数；
- 把现有 `run_all_tests.ps1` 接入 CI；
- 失败即阻断，归档日志与性能报告。

### 阶段 4：数值改动

只有前 3 阶段完成后，才进入：

- 首发铺货收费或披露方案；
- IPO 双重计入拆分；
- 终局评级区分度；
- 自动化托管成本与例外提示。

原因是：如果现金流和资产口径没有闭环，直接调数值无法判断玩家“变强”究竟来自设计还是记账遗漏。

---

## 9. 审查状态

| 项目 | 状态 |
|---|---|
| 当前 HEAD 与工作区状态 | 已确认：`8b01a60`；三份未跟踪评审文档 |
| 8 套自动化测试 | 已通过 |
| 现金修改路径盘点 | 已完成；82 处直接修改（当前脚本逐行重算） |
| `to_dict` / `from_dict` 字段盘点 | 已完成；88 个序列化键，`save_version` 为元字段 |
| `rng_state` 实际参与恢复 | 未通过；当前为死字段 |
| 性能正式基线 | 未建立 |
| CI/CD 门禁 | 未建立 |
| 游戏源码修改 | 本轮未修改 |

## 10. 本轮补充核查（2026-12-08）

### 10.1 现金路径计数更正

重新按当前 `godot_v2/core/*.gd` 逐行统计 `state.cash +=` / `state.cash -=`，得到 **82 处**，不是初始盘点记录的 79 处。差异来自盘点口径/工作区脚本细节变化，当前报告以后者为准。重要的是：数量变化不改变“现金分类未闭环”的结论；工程仍应以“每个现金修改点唯一归属桶”的静态检查作为最终门禁。

### 10.2 新增的具体账务边界

- `estate_sim.gd` 的租赁押金、买楼/拍地/建楼、设施扩建、退租退款和出售物业均直接改变现金，但当前没有独立资产/押金桶。
- `stock_sim.gd` 买入、卖出、分红未进入投资现金流桶；IPO 募资已进入 `financing_in`，但创始人持股市值属于净资产快照而非现金流。
- `progression_sim.gd` 的时代事件现金变化存在“现金奖励 + 过桥债务”的组合；当前只有部分过桥债务记入 `financing_in`，普通奖励尚未单列。
- `rivalry_sim.gd` 的法务防火墙和逾期败诉赔付在固定运营支出之后发生，不能简单把整个 `fixed_cost` 当作已完整覆盖。
- `market_sim.gd` 签约费和首批进货合并扣现金，但当前只把首批商品成本记入 `inventory_purchase`，签约费仍会落入兜底差额。

### 10.3 当前实际验证状态

- 静态数据校验：通过，6 个文件、0 个错误、0 个商标命中；数据包含 5 个主角、20 个品类、146 个代理商品、22 个地标、40 家友商、75 名人才、31 只股票、36 个时代事件和 16 个里程碑。
- `run_tests.gd` 单独复跑：`passed=84 failed=0`，3 条 43 年路线均完成且未破产，里程碑显示 `13/16`。
- 测试工程离线检查：Godot 工程与 `tests/` 目录识别通过，但自定义测试约定被通用关键字统计漏识别；`CASE_COUNT=0`、`ASSERT_COUNT=0` 是检查器限制，不是真实测试为零。

**审查落款：Godot 4.3 / GDScript / Windows · 2026-12-08**

---

## 11. 现金路径正式映射矩阵（第二阶段）

> 口径：以当前工作区 `godot_v2/core/*.gd` 中 82 处 `state.cash +=` / `state.cash -=` 为准。本节只记录审查结果和建议归属，不修改游戏源码。
>
> “当前桶”表示该现金点附近已经显式调用的 `record_ledger()`；“部分”表示同一笔现金变化由多个业务成分组成，但当前只记录了其中一部分。

### 11.1 桶与月报字段建议

| 桶 | 业务层 | 月报展示字段 | 是否进入经营利润 |
|---|---|---|---|
| `sales_revenue` | 产品销售/订单/清仓收入 | 销售收入 | 是 |
| `sales_cogs` | 已售库存成本 | 销售成本 | 是，作为减项 |
| `other_operating_rev` | OEM、专利、物业余层租金、渠道预付款 | 其他经营收入 | 是 |
| `inventory_purchase` | 代理/自研库存现金采购 | 库存采购 | 否，库存售出时转 COGS |
| `payroll` / `rent` / `advertising` / `interest` | 月结固定运营支出 | 工资/租金/广告/利息 | 是 |
| `rd_spend` / `rd_refund` | 研发立项、追加、QA、退款 | 研发投入/研发退款 | 建议是 |
| `talent_spend` / `equity_incentive` | 招聘、挖角、人力激励 | 人才投入/股权激励 | 视历史口径，建议单列 |
| `event_spend` / `event_reward` / `milestone_reward` / `award_reward` | NPC、时代、里程碑、年度奖项 | 事件支出/事件奖励 | 单列，避免伪装成主业收入 |
| `legal_spend` / `legal_defense` / `legal_recovery` / `lawsuit_penalty` | 商战、律师费、防火墙、赔偿与回款 | 法务支出/回款/赔偿 | 是，但不得并入销售毛利 |
| `asset_purchase` / `capex` / `facility_capex` / `asset_sale` | 物业、土地、建设、扩建、设施与出售 | 资产购置/资本开支/资产出售 | 否，属于投资/资产现金流 |
| `deposit_in` / `deposit_refund` | 可退租赁押金 | 押金支付/押金退回 | 否 |
| `investment_in` / `investment_out` / `dividend_in` | 股票买入、卖出、分红 | 投资流入/投资流出/股息 | 否；已实现盈亏另列 |
| `ma_purchase` | 友商并购现金对价 | 并购支出 | 否，属于投资 |
| `financing_in` / `financing_out` | 借款、IPO 募资、还本 | 融资流入/融资流出 | 否 |

### 11.2 逐路径映射

| 文件:行 | 函数 | 现金路径/业务 | 当前桶 | 建议唯一桶 | 风险 |
|---|---|---|---|---|---|
| `estate_sim.gd:428` | `upgrade_office_facility` | 部门设施升级 | — | `facility_capex` | 资产/能力投入被兜底 |
| `estate_sim.gd:624` | `lease_landmark` | 入驻可退押金 | — | `deposit_in` | 押金被当作未知支出 |
| `estate_sim.gd:670` | `buy_landmark` | 买楼产权 | — | `asset_purchase` | 资产购置混入现金差额 |
| `estate_sim.gd:683` | `buy_landmark` | 买断时退还原租赁押金 | — | `deposit_refund` | 购楼与押金退回未拆分 |
| `estate_sim.gd:742` | `buy_vacant_land` | 拍地 | — | `asset_purchase` | 土地购置不可见 |
| `estate_sim.gd:784` | `develop_vacant_land` | 拍地/建楼一次性付款 | — | `asset_purchase` + `capex` | 一行包含两个业务成分，需拆账但不必拆扣款 |
| `estate_sim.gd:852` | `upgrade_site` | 据点扩建装修 | — | `capex` | 长期能力投入被归入未知 |
| `estate_sim.gd:887` | `terminate_lease` | 退租退押金 | — | `deposit_refund` | 退款来源不透明 |
| `estate_sim.gd:942` | `repurpose_owned_site` | 自有物业业态改造 | — | `capex` | 资本开支未展示 |
| `estate_sim.gd:979` | `sell_owned_site` | 出售自有物业 | — | `asset_sale` | 资产变现被当成经营现金 |
| `factory_sim.gd:111` | `accept_oem_contract` | OEM 代工利润 | `other_operating_rev` | `other_operating_rev` | 已闭环 |
| `market_sim.gd:162` | `run_product_launch_event` | 发布会支出 | — | `advertising` 或 `event_spend` | 当前无法区分营销与事件 |
| `market_sim.gd:222` | `run_expo_campaign` | 展销会支出 | — | `advertising` | 广告/展会支出漏记 |
| `market_sim.gd:880` | `sign_rival_product_agency` | 友商代理签约费 + 首批库存 | 部分 `inventory_purchase` | `agency_fee` + `inventory_purchase` | 签约费落入 `other_cash_net` |
| `market_sim.gd:931` | `acquire_rival_product` | 买断友商产品版权 | — | `ip_acquisition` 或 `ma_purchase` | 产品收购未进投资流出 |
| `market_sim.gd:1034` | `sign_agency` | 普通代理签约费 + 首批库存 | 部分 `inventory_purchase` | `agency_fee` + `inventory_purchase` | 与友商代理相同的拆分缺口 |
| `market_sim.gd:1077` | `restock_agency` | 代理补货 | `inventory_purchase` | `inventory_purchase` | 已闭环 |
| `market_sim.gd:1131` | `clearance_liquidate_agency` | 清仓回款 | `sales_revenue` + `sales_cogs` | 同左 | 已闭环；需保留成本消耗一致性 |
| `market_sim.gd:1176` | `renew_agency` | 代理续约费 | — | `agency_fee` | 续约费被兜底 |
| `market_sim.gd:1201` | `fulfill_order` | 订单回款 | `sales_revenue` + `sales_cogs` | 同左 | 已闭环 |
| `market_sim.gd:1276` | `restock_and_fulfill_order` | 订单前自动补货 | `inventory_purchase` | `inventory_purchase` | 已闭环；须与手动补货同口径 |
| `market_sim.gd:1570` | `settle_monthly_market` | 月结销售 | `sales_revenue` + `sales_cogs` | 同左 | 已闭环 |
| `market_sim.gd:1606` | `settle_monthly_market` | 退市库存清仓 | `sales_revenue` + `sales_cogs` | 同左 | 已闭环；注意与 1570 的分支关系 |
| `npc_event_sim.gd:459` | `interact_with_staff` | 员工红包/聚餐 | — | `event_spend` | NPC 支出不可追溯 |
| `npc_event_sim.gd:477/485/522` | `interact_with_staff` | 部门专项攻坚补贴 | — | `event_spend` | 三个部门分支同一业务桶 |
| `npc_event_sim.gd:545` | `team_building_all` | 全员团建 | — | `event_spend` | 现金变化无月报归属 |
| `npc_event_sim.gd:586` | `interact_with_rival` | 联合渠道促销 | — | `advertising` 或 `event_spend` | 建议固定为 `advertising`，避免同类营销分散 |
| `npc_event_sim.gd:600` | `interact_with_rival` | 友商专利授权费 | — | `rd_spend` 或 `ip_license_spend` | 研发投入与购买授权需区分 |
| `npc_event_sim.gd:729` | `hire_generic_candidate` | 入职首月签约费 | — | `talent_spend` | 与月度工资需分开 |
| `npc_event_sim.gd:770` | `train_staff` | 员工培训 | — | `talent_spend` | 人才投入未显示 |
| `npc_event_sim.gd:1240` | `apply_npc_choice` | NPC 选项通用成本 | — | `event_spend` | 当前行覆盖多个 action，建议按 action 映射 |
| `npc_event_sim.gd:1309` | `apply_npc_choice` | 政府扶持资金 | — | `event_reward` | 奖励未进入任何桶 |
| `npc_event_sim.gd:1319` | `apply_npc_choice` | 预研资助金 | — | `event_reward` | 与研发退款/经营收入需区分 |
| `npc_event_sim.gd:1325` | `apply_npc_choice` | 银行科技成长贷 | `financing_in` | `financing_in` | 已闭环 |
| `npc_event_sim.gd:1350` | `apply_npc_choice` | 渠道大买家预付款 | `other_operating_rev` | `other_operating_rev` | 已闭环；预付款是否形成履约负债另属设计问题 |
| `npc_event_sim.gd:1366` | `apply_npc_choice` | 科创基金可转债注资 | `financing_in` | `financing_in` | 已闭环 |
| `npc_event_sim.gd:1475` | `apply_npc_choice` | 产品代理授权首付款 | — | `other_operating_rev` | 同类专利首付已有已分类路径，应统一 |
| `npc_event_sim.gd:1503` | `apply_npc_choice` | 产品版权出售 | — | `asset_sale` 或 `ip_sale` | 版权出售不是普通销售收入 |
| `operations_sim.gd:187` | `unlock_tech_platform` | 技术平台解锁 | — | `rd_spend` | 研发投入漏记 |
| `operations_sim.gd:611` | `start_project` | 研发立项 | — | `rd_spend` | 影响长期经济但不进月报 |
| `operations_sim.gd:711` | `inject_project_funding` | 追加研发预算 | — | `rd_spend` | 同上 |
| `operations_sim.gd:740` | `run_project_qa` | 项目 QA | — | `rd_spend` | 同上 |
| `operations_sim.gd:964` | `cancel_project` | 研发取消退款 | — | `rd_refund` | 退款被当作未知现金流 |
| `operations_sim.gd:1393` | `restock_own_product` | 自研产品备货 | `inventory_purchase` | `inventory_purchase` | 已闭环 |
| `operations_sim.gd:1486` | `license_out_product_patent` | 专利授权首付 | `other_operating_rev` | `other_operating_rev` | 已闭环 |
| `operations_sim.gd:1534` | `settle_monthly_patent_royalties` | 专利月度版税 | `other_operating_rev` | `other_operating_rev` | 已闭环 |
| `operations_sim.gd:1563` | `upgrade_product_packaging` | 产品包装升级 | — | `product_maintenance` | 产品投入未展示 |
| `operations_sim.gd:1598` | `release_maintenance_patch` | 维护补丁 | — | `product_maintenance` | 同上 |
| `operations_sim.gd:1650` | `upgrade_product_protection` | 产品保护升级 | — | `product_maintenance` 或 `legal_spend` | 需按设计定义归属 |
| `progression_sim.gd:150/158` | `apply_era_choice` | 时代抉择现金奖励 | 仅桥接部分 `financing_in` | `event_reward` | 现金奖励与应急债务混在一行 |
| `progression_sim.gd:150` | `apply_era_choice` | 时代抉择应急过桥贷 | `financing_in` | `financing_in` | 已闭环；需与奖励拆开 |
| `progression_sim.gd:258` | `check_milestones` | 里程碑奖金 | — | `milestone_reward` | 奖励来源不可见 |
| `progression_sim.gd:331` | `evaluate_annual_awards` | 年度奖项奖金 | — | `award_reward` | 年度经营奖励被兜底 |
| `rivalry_sim.gd:61` | `befriend_rival` | 友商公关茶话会 | — | `event_spend` 或 `legal_spend` | 商务关系支出未分类 |
| `rivalry_sim.gd:88` | `run_spy_operation` | 市场情报行动 | — | `legal_spend` 或 `event_spend` | 商战行动支出未分类 |
| `rivalry_sim.gd:110` | `run_spy_operation` | 技术逆向情报 | — | `legal_spend` | 与研发效果不能混为研发成本 |
| `rivalry_sim.gd:140` | `run_spy_operation` | 猎头渗透 | — | `talent_spend` 或 `legal_spend` | 与正式挖角成本需统一 |
| `rivalry_sim.gd:179` | `resolve_lawsuit` | 原告和解回款 | — | `legal_recovery` | 法务回款误入未知 |
| `rivalry_sim.gd:185` | `resolve_lawsuit` | 被告和解赔付 | — | `lawsuit_penalty` | 赔付未从经营/法务拆出 |
| `rivalry_sim.gd:194` | `resolve_lawsuit` | 金牌律师费 | — | `legal_spend` | 法务支出未分类 |
| `rivalry_sim.gd:199` | `resolve_lawsuit` | 原告胜诉回款 | — | `legal_recovery` | 同上 |
| `rivalry_sim.gd:209` | `resolve_lawsuit` | 被告败诉赔偿 | — | `lawsuit_penalty` | 同上 |
| `rivalry_sim.gd:220` | `settle_monthly_rivalry` | 法务防火墙月费 | — | `legal_defense` | 固定支出之后另扣，当前报表边界不清 |
| `rivalry_sim.gd:229` | `settle_monthly_rivalry` | 逾期未应诉自动赔偿 | — | `lawsuit_penalty` | `fixed_cost` 不包含该项 |
| `rivalry_sim.gd:266` | `settle_monthly_rivalry` | 拦截间谍后的赔偿 | — | `legal_recovery` | 事件回款未分类 |
| `rivalry_sim.gd:406` | `acquire_rival` | 友商并购现金对价 | — | `ma_purchase` | 并购现金与并购贷款需分开 |
| `stock_sim.gd:112` | `buy_stock` | 股票买入含手续费 | — | `investment_out` | 不应影响销售毛利 |
| `stock_sim.gd:145` | `sell_stock` | 股票卖出净回款 | — | `investment_in` | 已实现盈亏另有字段但现金未分桶 |
| `stock_sim.gd:186` | `take_bank_loan` | 银行贷款到账 | `financing_in` | `financing_in` | 已闭环 |
| `stock_sim.gd:226` | `execute_ipo` | IPO 募资到账 | `financing_in` | `financing_in` | 现金流已分类；创始股是净资产快照问题 |
| `stock_sim.gd:351` | `settle_monthly_stocks` | 年度股息 | — | `dividend_in` | 不应伪装为经营收入 |
| `talent_sim.gd:145` | `grant_equity_incentive` | 股权激励现金成本 | — | `equity_incentive` | 与工资/招聘成本混淆 |
| `talent_sim.gd:411` | `approach_poach_target` | 定向挖角公关费 | — | `talent_spend` | 人才获取成本漏记 |
| `talent_sim.gd:592` | `submit_poach_offer` | 挖角押金 | — | `talent_spend` | 押金是否可退需另测 |
| `talent_sim.gd:615` | `submit_poach_offer` | 挖角签约费 | — | `talent_spend` | 同上 |
| `talent_sim.gd:622` | `submit_poach_offer` | 竞业和解费 | — | `legal_spend` 或 `talent_spend` | 需固定唯一口径 |
| `talent_sim.gd:826` | `hire_talent` | 传奇人才签约费 | — | `talent_spend` | 与普通招聘首月费不一致 |
| `turn_engine.gd:80` | `repay_debt` | 偿还本金 | `financing_out` | `financing_out` | 已闭环 |
| `turn_engine.gd:115` | `advance_month` | 自有物业余层租金 | `other_operating_rev` | `other_operating_rev` | 已闭环 |
| `turn_engine.gd:143` | `advance_month` | 工资 + 租金 + 广告 + 利息总扣款 | — | 拆为 `payroll` + `rent` + `advertising` + `interest` | 当前固定支出被压成一笔，且后续另扣法务防火墙 |

### 11.3 矩阵结论

- **已闭环或基本闭环：** 销售收入、销售 COGS、库存采购主体路径、OEM、专利/版税、物业余层租金、贷款、IPO、还本，共约 20 个现金点/分支。
- **部分闭环：** 两处代理签约把首批库存记入 `inventory_purchase`，但签约费没有独立桶；时代事件把过桥贷记为融资，但普通现金奖励没有独立桶。
- **明确未闭环：** 房地产与押金 10 处、股票买卖与股息 3 处、研发/产品投入 7 处、人才 6 处、NPC/事件 8 处、法务/商战/并购 13 处、固定支出 1 个聚合扣款点。
- **最高优先级不是新增 UI，而是先让每个现金点具备唯一归属。** 只有这样，`other_cash_net` 才能从“吸收所有遗漏”降级为受白名单约束的临时兼容项。
- `record_ledger()` 当前只在 `month_ledger.is_empty()` 时初始化；这不会阻止写入新桶，但会让旧的非空部分字典保持缺键形状。该问题仍属于存档迁移 P2，不应与现金路径分类混为一项。

### 11.4 下一步验收顺序

1. 先拆 `turn_engine.gd:143` 的固定支出归属，验证工资、租金、广告、利息四项之和与实际扣款一致。
2. 再补代理签约费、续约费、房地产押金/资产交易、股票投资/股息四组最容易污染经营利润的路径。
3. 再补研发、人才、NPC、法务和并购路径；每个路径至少有一条“现金变化 = 对应桶变化”的断言。
4. 对 `other_cash_net` 增加白名单与上限断言；新增现金修改点若没有登记，应在静态检查阶段失败。
5. 完成以上账务闭环后，再重新评估 IPO 双重计入、首发铺货收费和终局评级，不在当前口径未封闭时直接改数值。

---

## 13. 性能基线与测试门禁复核（第二阶段）

### 13.1 已有能力

- `run_all_tests.ps1` 已有显式 8 套测试列表、退出码检查、`[SUITE_COMPLETE]` 检查、脚本错误检查和 ObjectDB 泄漏检查；未发现 `continue-on-error` 类放行开关。
- `render_probe.gd` 已有固定探针流程，能够输出城市地面/建筑静态绘制计数、GDScript 绘制耗时、父层耗时、动态层统计、静态重绘请求次数和最终分辨率。
- `city_map_layer.gd`、`city_map_view.gd`、`office_interior_view.gd` 已埋入绘制耗时与重绘计数器；`stage2_anim_test.gd` 与 `deep_ui_e2e.gd` 已对静态层“不应无故重绘”做行为断言。
- `project.godot` 将正式视口固定为 `1366×820`、渲染器为 `gl_compatibility`；因此正式基线不应继续沿用历史 `1366×768` 记录。

### 13.2 当前仍缺少的发布级证据

工作区没有发现 `perf-baseline.json` 或等价版本绑定的性能快照，也没有发现 GitHub Actions/其他流水线配置。现有 `render_probe.gd` 是“采集探针”，还不是“性能回归门禁”，因为：

1. 没有固定机器信息（CPU/GPU/驱动/内存/电源模式）；
2. 没有固定采样次数、预热规则和中位数聚合；
3. 没有平均帧时间、P95 长帧占比、内存峰值和加载耗时统一报告；
4. `draw_call_count` 是 GDScript 绘制函数计数，不等同于 GPU 实际 draw call，不能直接拿来当 GPU 指标；
5. 没有与基线比较的百分比差异和超阈值失败逻辑。

### 13.3 建议的最小可执行基线

第一版只固定五类指标：

- 平均帧时间；
- P95 帧时间或长帧占比；
- 进程内存峰值；
- 场景加载到可操作耗时；
- 崩溃/脚本错误。

场景矩阵：

| 场景 | 快照 | 必要状态 |
|---|---|---|
| 城市地图 | 1984、2026 | 默认视角 + 最大缩放 |
| 总部内景 | 稀疏员工、满载员工 | 动画/浮层开启 |
| 3D 城市样板 | 低/中/高质量 | 白天 + 夜景各一组 |

每组先预热，再采集至少 3 次并取中位数；基线文件必须写明 `HEAD`、Godot 4.3、Windows、`1366×820`、`gl_compatibility` 和机器信息。建议经验阈值仍仅作为待验证起点：平均帧时间恶化 >5% 失败，长帧占比上升 >1 个百分点失败，内存峰值上升 >10% 警告，崩溃或脚本错误零容忍。

### 13.4 流水线门禁结论

当前最小门禁顺序应为：

1. 工程/脚本编译检查；
2. 8 套自动化测试；
3. UI 冒烟与布局探针；
4. Release 导出与启动检查；
5. 性能探针和基线比较；
6. 归档 stdout、测试汇总和性能报告。

任一步骤非零退出或缺少完成哨兵都应阻断。性能任务必须在标注机器的 Windows runner 上执行，不能把不同机器的单次结果直接比较。当前阶段结论是：**测试入口已接近可接入 CI，但性能基线、报告归档、Release 步骤和实际流水线配置仍未建立，因此尚不能宣称已有自动性能门禁。**

## 14. 存档与随机恢复契约复核（第二阶段）

### 14.1 存档字段与迁移结论

当前 `GameState.to_dict()` / `from_dict()` 的核心结论：

- 序列化字段整体对齐；`save_version` 是元字段，不需要回写到 `GameState` 实例。
- 容器字段多数使用 `_dup_arr()` / `_dup_dict()` 做类型兜底；数组、字典类型错误时会回退为空容器。
- `office_facilities` 已做逐项默认值与等级夹取，属于目前较完整的迁移示例。
- 未来版本 `save_version > 2` 会 `push_error()` 并返回 `null`，这是正确的拒载策略；测试中该错误日志是“预期失败”，不应删除版本守卫。
- 原子写入、临时文件、备份轮换和 `slot_meta()` 基础路径已存在，当前没有发现会绕过版本检查的加载路径。

仍存在的唯一结构性缺口是 `month_ledger`：

```gdscript
var ml_raw: Variant = d.get("month_ledger", {})
st.month_ledger = (ml_raw as Dictionary).duplicate(true) if (ml_raw is Dictionary and not (ml_raw as Dictionary).is_empty()) else new_month_ledger()
```

这段逻辑在“字段完全缺失/空字典”时能回退，但在“非空且缺少部分桶”时不补齐。下一阶段应以 `new_month_ledger()` 为模板逐项合并，并对每个值执行明确的整数化策略；不能让 UI 的 `.get(key, 0)` 继续承担迁移职责。

### 14.2 `rng_state` 复核结论

当前搜索结果只有以下事实：

- `rng_seed` 被 `TurnEngine.advance_month()`、市场、研发等模块用于按回合/产品/项目派生种子。
- `rng_state` 只在 `GameState.to_dict()` / `from_dict()` 中读写，未被任何随机源读取、更新或写回。
- `RandomNumberGenerator` 的多个实例在不同模块中按派生公式重新创建；没有共享的“随机游标”对象。

因此，当前实现应正式定义为：

> **回合派生确定性随机，而不是可保存的 RNG 游标恢复。**

建议采用方案 A（改动小且符合现状）：保留 `rng_seed + turn_index + 上下文 ID` 作为确定性契约，删除或重命名 `rng_state`，并将存档测试目标改为“同种子 + 同操作序列 = 同结果”。如果产品确实需要任意时点继续同一 RNG 序列，则必须另立方案 B，统一随机源并为每次随机调用更新游标；不能仅靠当前字段宣称已支持。

### 14.3 当前已有测试与缺口

已有测试已覆盖：

- 旧 v2 字典缺失新字段时安全加载；
- 容器字段为 `null` / 错误类型时回退；
- `to_dict()` / `from_dict()` 基础 round-trip；
- 未来 `save_version=99` 拒绝；
- 删除 `month_cash_open`、`month_ledger`、`stock_cost` 的旧档迁移；
- 存档后重新写入并再次加载。

尚未形成独立断言的项目：

1. 非空但缺失部分 `month_ledger` 桶时，加载后键集合稳定；
2. 字符串、数组、`null` 等错误 ledger 值的策略；
3. 保存点后的推进结果与未保存分支逐字段一致；
4. `rng_state` 改变时是否影响任何结果（按当前实现应明确“不影响”）；
5. 事件、候选池、市场价格、诉讼结果的确定性回放矩阵。

### 14.4 存档阶段验收标准

- `month_ledger` 缺任意单桶或多桶时自动补齐为 0；
- 非字典月账回退完整模板；非法值不导致脚本错误；
- round-trip 后月账键集合与值类型稳定；
- 同 seed、同初始快照、同操作序列，保存/加载分支与连续运行分支结果一致；
- 文档和 UI 不再暗示 `rng_state` 支持任意时点 RNG 游标恢复。

