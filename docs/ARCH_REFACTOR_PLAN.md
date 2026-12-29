# ZGC V2 架构诊断与重构方案（Godot 4.3 + GDScript）

> 作者：系统架构师（梁承宇）· 日期：2025-03 · 基线 commit：见 `git rev-parse --short HEAD`
> 所有结论均来自对 `C:/YQwork/zgcv2/godot_v2` 的实测，证据给到 `文件:行号`。
> 实测工具：Godot 4.3 stable (`C:/YQwork/zgcv2/.tools/godot/Godot_v4.3-stable_win64_console.exe`)

---

## 0. 结论摘要

1. **前置假设需更正一条**：交付说明称「core 内循环依赖 0 对」，该结论来自**文件级依赖图**（core 内 `preload` 仅 1 处、`extends` 39 处全部指向 `RefCounted`/`Node`），而 `class_name` 成员访问边被漏统计。按成员访问图实测：**59 对直接二环（排除 `NON_DEPENDENCY_CLASSES` 口径；不排除为 60 对），1 个覆盖 28 个模块的巨型强连通分量**。今天不致命（Godot 4 惰性解析，`--import` 基线零错误），但它决定了拆分顺序的硬约束。详见 P1。

2. **落地形态裁决（回应「era_ops_mult 薄代理是否可接受」）**：**接受，但必须配「冻结转发体」守卫**。理由见 §2.6。

3. **「CashService」落地形态裁决**：契约按 `CashService` 命名，但**物理落点是 `GameState` 的实例方法**，不是独立类。独立类会立即制造 `game_state ↔ cash_service` 二环，正好违反本次要立的 R2 规则；且现有两个范式 `add_reputation`(`game_state.gd:541`)、`record_ledger`(`game_state.gd:419`) 本来就是 `GameState` 实例方法。详见 §3.1。

4. **拆分可行性关键**：GDScript `class_name` 全局注册 ⇒ **搬迁函数体不改变任何调用点**。`MarketSim` 外部调用点实测 **676 处**（tests 486 / ui 141 / scenes 14 / core 35），`EstateSim` 外部调用点实测 **1032 处**（tests 415 / ui 230 / scenes 50 / core 337）。全部可零改动。

5. **不搬迁现有文件**：目录**只增不改**。理由见 §2.3。

---

## 1. 架构诊断（按严重度排序）

### P1 — 循环依赖不是 0，是一个 29~32 模块巨型 SCC（严重度：最高，但非立即致命）

**测量口径问题**：core 内 `preload` 仅 1 处（`core/v38_strategy_sim.gd:4`），39 处 `extends` 全部指向 `RefCounted`/`Node` ⇒ 文件级依赖图天然无环。`class_name` 成员访问边（`EstateSim.foo()`）不在其中。

> **口径归因（2025-03 复核，主理人与架构师独立复核一致）**
>
> 初版检测脚本报出假性「0 环」的根因：**用文件名作图节点 key**（如 `estate_sim`），而 GDScript 的 `class_name` 是 `EstateSim`（大小写不同）⇒ 39 个文件全部因「文件名 ≠ class_name」被 `continue` 跳过 ⇒ 节点集为空。**改成以 `class_name` 为节点后立即检出真值。**
>
> core 实测：39 个 `.gd` 文件，**38 个有 `class_name`，且 38 个全部与文件名不同**（仅大小写/下划线风格差异）；**1 个无 `class_name` = `operating_review.gd`**（⇒ 这正是它必须被 `preload` 的原因）。
>
> **口径对照与基线取值（主理人复核后定案）**
>
> | 口径 | 二环对数 | SCC 数 | 最大 SCC | 节点数 |
> |---|---|---|---|---|
> | **全部节点**（`DataLoader` 等基础设施类也参与） | **60** | 1 | **29** | 38 |
> | **排除 `NON_DEPENDENCY_CLASSES = {DataLoader, ThemeFactory, ArtSheets}`** | **59** | 1 | **28** | 37 |
> | 全部节点 + 类型注解边 | 60 | 1 | 32 | 38 |
>
> **差异 = 恰好一对**：`data_loader ↔ estate_sim`（排除 `DataLoader` 即消失）。
> **类型注解边不新增任何二环**，只把最大 SCC 从 29 扩到 32（额外纳入 `agency_career`、`media_review_ext`、`platform_bridge`）。
>
> **基线取值 = 59（排除 `NON_DEPENDENCY_CLASSES` 口径），与已落地的 `tools/check_core_architecture.py` 保持一致。**
> 主理人取排除口径的理由：`DataLoader` / `ThemeFactory` / `ArtSheets` 是基础设施而非行为模块，不应参与「行为模块之间是否成环」的判断。
>
> ⚠️ **但排除 `DataLoader` 有一个代价，必须在守卫里显式补偿**：
> `core/data_loader.gd:87 → EstateSim.category_anchor_price` 是**真实的 R2（L1 不得指向 L2）违规**，却因为 `DataLoader` 被排除出图而**逃过了环检测**。
> ⇒ **建议：`DataLoader` 排除出 SCC/环计算，但必须保留在 R2 层级方向校验的节点集内**（两个检查用不同的节点集）。否则这条最干净的反向依赖将长期无人看守。
>
> 口径真值表与边界条件见《守卫算法口径规格》附件（交付 qa-engineer）。

**实测（成员访问图）**：**60 对直接二环；1 个 SCC；最大 SCC = 29 模块**。

**最干净的证据（数据层反向依赖行为层）**：
```
core/data_loader.gd:87   var anchor: float = EstateSim.category_anchor_price(cat, rel_yr)
core/estate_sim.gd:46    _landmark_data_cache = DataLoader.load_all("res://data")
```
`DataLoader`（本应是最底层的数据访问器）反向调用 `EstateSim`（业务逻辑）。

**第二证据（市场 ↔ 研发，31 处）**：
`core/market_sim.gd` → `OperationsSim.*`（行 549, 926, 1188, 1256, 1745, 1749, 1750, 1833, 1853, 1886, 1938, 1995, 2214, 2218, 2806, 2872, 3332, 3462, 3503, 3858, 3927, 3928, 3930, 3931, 3956, 3970, 3979, 3992, 4283, 4286, 4512, 4513）
← → `core/operations_sim.gd:746, 1681, 1962, 2836, 3212, 3265, 3266` → `MarketSim.*`

**market_sim → OperationsSim 共 33 处调用点（32 个不同行号），涉及 17 个不同成员。按 market 的 7 个域分布：结算域 18（54%）、补货域 7、订单域 3、定价域 2、分销域 1、广告域 1、代理域 1。解环方案见 §4.5。**

**第三证据（模型层 ↔ 编排层）**：
`core/game_state.gd:620, 828, 1329` → `TurnEngine.scenario_end_year`
← → `core/turn_engine.gd` → `GameState`（22 处类型标注）
`core/market_sim.gd` → `TurnEngine.*` ← → `core/turn_engine.gd:572` → `MarketSim.settle_monthly_market`

**为何今天不炸**：Godot 4 对 `class_name` 全局注册采用**惰性解析**，成员调用在运行时才绑定。实测 `--headless --import` 基线**零错误零警告**。⇒ 这是**潜伏风险**，不是当前故障。

**真实危害（三条）**：
- (a) 任何拆分若误用 `preload`，潜伏环立刻变**硬解析环**，`--import` 期直接失败，且沿 extends 链级联。
- (b) **已存在一条 preload 介导环**：`core/operating_review.gd` 是 core 内**唯一没有 `class_name` 的文件** ⇒ 只能被 `preload`（`core/v38_strategy_sim.gd:4`）。而 `core/operating_review.gd:145` → `MarketSim.stockout_hints` → `core/market_sim.gd:2791` → `V38StrategySim` → 回指被 preload 的 `operating_review`。今天没爆仅因 market_sim 侧走 class_name。**一旦 `operating_review` 改为 preload(market_sim)，立即硬环。**
- (c) 「无环」这一结论本身会误导后续所有拆分决策：拆分者以为可以自由引入依赖，实际上任何 `preload` 都会踩雷。

**影响面**：market_sim↔operations_sim↔industry_sim↔progression_sim↔rivalry_sim 是 6 模块互绞的核心团，是所有拆分的必经之路。

---

### P2 — `GameState` 同时是「领域模型」与「行为服务」，依赖方向反转（严重度：高）

**规模**：`core/game_state.gd` 有 **241 个 `var` + 1 个 `static var`** = 242 个字段声明。`to_dict()` 246 行 + `from_dict()` 422 行 = **668 行序列化代码集中在同一文件**，且 `from_dict` 是**静态工厂**（`game_state.gd:1191`），读档路径同时承担校验 / 版本迁移 / 状态组装三职。

**关键问题不是字段多，而是它反向依赖行为层**：
| 行号 | 反向依赖 | 性质 |
|---|---|---|
| `game_state.gd:324` | `EstateSim.FOUNDER_TALENTS` | 模型 → 业务常量 |
| `game_state.gd:381` | `EstateSim.protagonist_perk_info` | 模型 → 业务函数 |
| `game_state.gd:485` | `EstateSim.site_market_value` | 模型 → 估值业务 |
| `game_state.gd:486` | `IndustrySim.wonders_book_value` | 模型 → 业务函数 |
| `game_state.gd:530` | `OperationsSim.primary_project` | 模型 → 研发业务 |
| `game_state.gd:535` | `EstateSim.era_ops_mult` | 模型 → 业务曲线 |
| `game_state.gd:620, 828, 1329` | `TurnEngine.scenario_end_year` | 模型 → **编排层** |
| `game_state.gd:1602` | `TradeContracts.restore` | 模型 → 业务 |
| `game_state.gd:1604` | `GlobalTradeSim.ensure_nodes` | 模型 → 业务 |

**后果**：`GameState` 永远无法下沉为纯模型（L1），因为 L1 → L2/L3 是禁止方向。而 `turn_engine → market_sim` 是月末结算的固有结构（`turn_engine.gd:572` 调用 `MarketSim.settle_monthly_market`），所以 **`game_state ↔ turn_engine` 这一对环在现有架构下无法通过「移动文件」消除，只能通过「把 `scenario_end_year` 之类的事实常量下沉到 kernel」来打断**。这决定了 Batch 8 必须最后做。

---

### P3 — 巨型文件 + 巨型函数：病灶是「函数归属不可判读」，不是文件行数（严重度：高）

| 文件 | 函数数 | 行数 | 最长函数 |
|---|---|---|---|
| `core/market_sim.gd` | 145 | 4589 | `settle_monthly_market()` **617 行**（`:3862`） |
| `core/operations_sim.gd` | 101 | 3288 | `_finalize_product()` 276 行（`:2330`） |
| `core/estate_sim.gd` | 120 | 2622 | — |
| `core/npc_event_sim.gd` | 38 | 2832 | `apply_npc_choice()` 579 行（`:1450`） |
| `core/turn_engine.gd` | 25 | 1531 | `advance_month()` **534 行**（`:552`） |

**为什么「按前缀切」会失败**：`market_sim.gd` 145 个函数里 **33 个无前缀**（`_dispatch_team` … `_spawn_monthly_orders`），前缀规则会整块漏掉这 33 个；`estate_sim.gd` 120 个里有 **14 个无前缀**。

**真正的病灶**：`market_sim.gd` 同时管 7 个互不相干的业务：零售结算、代理生命周期、订单履约、分销商网络、定价与需求建模、广告档位与投放、订阅计费。**一个函数同时横跨多域**才是拆分难点，例如：
- `settle_monthly_market()`（3862–4479，617 行）一个函数内同时做零售结算 + 品类市场推进 + 广告结算 + 订阅计费 + 渠道分账 + 竞品对标 + 订单生成。
- `_market_demand_context()`（2718–2832，114 行）聚合 10+ 个域的输入（代理注意力、分销抽成、广告加成、品类生命周期、竞品价格战…）。
- `_estimate_product()`（2937–3094，157 行）混合定价、需求、生命周期、成本四类计算。

⇒ **拆分边界必须先按「数据流归属」判定，不能按函数名判定。**

---

### P4 — 现金裸写 186 处 / 21 模块，且收口 API 必须表达 3 种非平凡语义（严重度：高）

**精确实测**（排除 `==` `!=` `>=` `<=`）：
```
188 处写点 = 118 × `state.cash -=`  +  68 × `state.cash +=`  +  2 × `=`
```
其中 2 处纯赋值是**初始化**而非变更：`core/game_state.gd:1213`（读档赋值）、`core/turn_engine.gd:112`（开局赋值）。
⇒ **实际「变更」写点 = 186**。

**模块分布（21 个模块，不止 13）**：
`global_trade_sim` 26 · `npc_event_sim` 25 · `rivalry_sim` 18 · `market_sim` 18 · `estate_sim` 16 · `operations_sim` 12 · `turn_engine` 11 · `industry_sim` 11 · `stock_sim` 9 · `capital_short_sim` 8 · `talent_sim` 6 · `progression_sim` 6 · `domestic_sim_ext` 4 · `v38_strategy_sim` 3 · `factory_sim` 3 · `exec_brief_sim` 3 · `trade_contracts` 2 · `silicon_valley_sim` 2 · `business_stories` 2 · `quest_sim` 1 · `exec_meeting` 1 · `game_state` 1（读档）

**但账桶纪律本身是健康的**：`record_ledger` 共 **214 次调用**，**真实桶名 20 个**（`operating_expense` 81 / `non_operating` 24 / `investing_out` 23 / `other_operating_rev` 21 / `financing_in` 13 / `financing_out` 10 / `sales_cogs` 9 / `sales_revenue` 8 / `investing_in` 8 / `inventory_purchase` 7 / `property_tax` 2 / 其余 8 桶各 1）。

**真实风险不在「漏账」，在收口 API 的表达能力**。3 种非平凡语义（已逐条核对上下文）：

| 语义 | 证据 | 收口要求 |
|---|---|---|
| **S1 聚合扣款**（账桶在别处逐项记） | `turn_engine.gd:647` `state.cash -= fixed_cost` | 需要「改现金但不记账」的显式表达 |
| **S2 刻意不记账**（注释明说再记会双扣） | `rivalry_sim.gd:386` 法务防火墙费 | 需要「不记账 + 机器可校验的理由」 |
| **S3 成对回滚**（先入账，失败完整回滚） | `progression_sim.gd:530` / `:537` 过桥债 | 需要 reserve / commit / rollback 事务 |

另有 4 处「账桶在相邻块统一记」：`global_trade_sim.gd:960` / `:1207`、`factory_sim.gd:283`、`operations_sim.gd:2766`、`turn_engine.gd:256`。

**结论**：收口 API 若只是 `apply_cash(delta, bucket)` 加减包装，**这 9 处会被强行塞进错误的形态**，从而引入真实的双扣/漏账 bug。这是本次重构中**唯一可能改变玩家可见数值**的环节，必须设计三形态 API。

---

### P5 — 守卫只覆盖 UI / 继承 / 数据，core 分层与写入纪律零守卫（严重度：中）

`tools/` 现有 8 个脚本，无一覆盖 core 架构：

| 脚本 | 覆盖 |
|---|---|
| `check_ui_tokens.py` | 仅 `ui/` |
| `check_inheritance_inversion.py` | 仅 `extends` 链 |
| `validate_data.py` | 仅 `data/*.json` |
| `validate_release_presets.py` | 仅导出配置 |
| `update_source_manifest.py` / `compose_era_bgm.py` / `sign_macos_release.py` / `build_android_local.ps1` | 与架构无关 |

**后果**：本文档列出的全部问题**不会被现有 CI 捕获**；且拆分过程本身会持续引入新的同类问题（新增环、新增裸写、转发体被偷偷加了逻辑、重构时顺手改了数值）。**没有守卫就没有「分批可验收」这个承诺的兑现机制。**

---

## 2. 目标架构

### 2.1 分层与依赖方向

| 层 | 名称 | 内容 | 允许依赖 |
|---|---|---|---|
| **L0** | kernel | 纯函数：时代曲线、价格数学、账桶注册表 | **无任何 core 依赖** |
| **L1** | model | `GameState`（领域数据 + 纯计算） | L0 |
| **L2** | domain | 各业务域行为模块 | L0 + L1 + 同层（受棘轮约束） |
| **L3** | orchestration | 月结编排 `MonthPhases` | L0 + L1 + L2 |
| **L4** | adapter | `ui/` `scenes/` `tests/` | 全部 |

**依赖方向规则（可机器检查）**：

| 编号 | 规则 | 存量违规数 | 处置 |
|---|---|---|---|
| **R1** | L0 不得有任何 core 出边 | 0 | 立即守死 |
| **R2** | L1 不得指向 L2/L3 | `game_state.gd` **11 处** | 棘轮递减，Batch 8 清零（**2025-03 复核更正：11 个调用点 = 9 个不同调用 + 3 处 `scenario_end_year` 重复**） |
| **R3** | L2 不得指向 L3 | `market_sim` 等多处 | 棘轮递减 |
| **R4** | L2 → L2 跨域新增禁止 | 59 对二环 | 棘轮递减（**必须同时监控新增边集，见 §2.7 备注**） |
| **R5** | core 内 `preload` 新增禁止 | 1 处 | Batch 2 清零 |
| **R6** | `class_name` 全局唯一且登记 manifest | — | 立即守死 |
| **R7** | core 内 `extends` 只允许 `RefCounted`/`Node` | 0 | 立即守死 |

**为什么用「棘轮（ratchet）」而不是二值门禁**：存量 66 环 / 188 裸写**无法一批清零**。二值门禁会让 Batch 0 就全红，无法建立基线。棘轮做法：守卫记录基线快照，只在**新增违规**时失败，并在每批验收时要求计数下降。**这让「每批独立可验收」从口号变成可执行的门禁。**

---

### 2.2 目标目录结构（只增不改）

```
godot_v2/core/
  _arch/                              ← NEW 架构元数据（守卫的唯一真相源）
    arch_manifest.json                ←   模块 → 层 / class_name / 允许依赖边
    cash_exceptions.json              ←   「刻意不记账」白名单（含理由）
    baseline_graph.json               ←   基线快照：60 二环 / 29 模块 SCC / 188 裸写（含 edge_rule 元数据）
  kernel/                             ← NEW L0（叶子，零出边）
    era_curve.gd                      ←   class_name EraCurve        时代曲线 + 宏观周期 + 品类锚价
    ledger_buckets.gd                 ←   class_name LedgerBuckets   19 桶注册表与校验
    price_math.gd                     ←   class_name PriceMath       价格/需求纯数学
  domain/                             ← NEW L2（巨型文件拆分产物）
    market/
      market_distribution.gd          ←   class_name MarketDistribution
      market_ads.gd                   ←   class_name MarketAds
      market_pricing.gd               ←   class_name MarketPricing
      market_restock.gd               ←   class_name MarketRestock
      market_orders.gd                ←   class_name MarketOrders
      market_agency.gd                ←   class_name MarketAgency
      market_settlement.gd            ←   class_name MarketSettlement
    estate/
      estate_valuation.gd             ←   class_name EstateValuation
      estate_acquisition.gd           ←   class_name EstateAcquisition
      estate_tenants.gd               ←   class_name EstateTenants
      estate_construction.gd          ←   class_name EstateConstruction
      estate_facility.gd              ←   class_name EstateFacility
      estate_finance.gd               ←   class_name EstateFinance
      estate_capacity.gd              ←   class_name EstateCapacity
      estate_sites.gd                 ←   class_name EstateSites
  orchestration/                      ← NEW L3
    month_context.gd                  ←   class_name MonthContext    月结阶段间数据传递
    month_phases.gd                   ←   class_name MonthPhases     月结阶段表
  model/                              ← NEW L1（Batch 8 才建，先只放新代码）
    cash_txn.gd                       ←   class_name CashTxn        现金事务令牌表
  # 现有 core/*.gd 全部保持原位 —— 不做目录搬迁
```

**为什么不做目录搬迁**：
1. `class_name` 全局注册 ⇒ 目录搬迁**本身零调用点改动**，收益仅是「看起来整齐」；
2. 但 `res://core/xxx.gd` 路径引用会断（core 内 `preload` 1 处，`ui/`/`scenes/`/`tests/` 另有 `load()` 需全量核查）；
3. 144 文件一次 diff 与「分批可验收」直接冲突——一旦回归，无法二分定位到哪一批；
4. 目录只增不改 ⇒ **每一批的 diff 都局限在「新文件 + 少量转发」**，review 成本与回滚成本都最低。

**层次归属靠 manifest 声明，不靠目录位置**。`arch_manifest.json` 是唯一的层级真相源，守卫按它判定每条边的合法性。

---

### 2.3 `market_sim.gd` 拆分切分方案（145 函数 → 7 域）

> 下列函数归类已用脚本逐函数核验，**145/145 全部落位，0 个未归类**。

| 域 | 新文件 | `class_name` | 函数数 | 函数（`market_sim.gd` 行号） |
|---|---|---|---|---|
| 结算 | `core/domain/market/market_settlement.gd` | `MarketSettlement` | **29** | `settle_monthly_market`(3862,617行)、`init_category_markets`(1164)、`step_category_markets`(1176)、`category_market_info`(1244)、`legacy_category_demand_mult`(1227)、`sales_power_breakdown`(2832)、`_find_rival_by_id`(2342)、`_find_rival_product`(2349)、`rival_product_agency_pid`(2338)、`rival_product_terms`(2356)、`sign_rival_product_agency`(2407)、`acquire_rival_product`(2468)、`_find_product_by_key`(3537)、`available_catalog`(2290)、`next_upcoming_product`(2318)、`is_catalog_retired`(1718)、`sync_product_lifecycle_flags`(1728)、`catalog_trend_tag`(2679)、`catalog_realworld_brief`(1126)、`seasonal_demand_info`(1033)、`_preview_next_awareness`(2704)、`_shelf_attention`(3802)、`_category_effect_active`(3832)、`_has_cliff_harvest_bonus`(3844)、`set_own_product_channel`(103)、`preview_overflow_after_channel`(76)、`store_capacity_utilization`(1662)、`retail_hold_qty`(2129)、`set_agency_price`(2662) |
| 代理 | `core/domain/market/market_agency.gd` | `MarketAgency` | **26** | `sign_agency`(2568)、`effective_sign_fee`(291)、`renew_agency`(3254)、`renew_all_expiring_agencies`(3156)、`liquidate_all_retired_agencies`(3178)、`clearance_liquidate_agency`(3210)、`agency_renew_fee`(3245)、`upgrade_agency_exclusive`(315)、`start_agency_flash_sale`(341)、`agency_exclusive_cost`(307)、`_affordable_agency_qty`(1767)、`_agency_sale_window`(1802)、`agency_rebate`(2629)、`agency_restock_cost`(2633)、`agency_salvage_unit`(3206)、`agency_tier_info`(1023)、`agency_leap_info`(1044)、`execute_agency_leap`(1071)、`agency_category_expertise`(1103)、`agency_expected_monthly_units`(2848)、`agency_attention_summary`(3094)、`agency_attention_capacity`(3777)、`agency_shelf_attention_mult`(3796)、`agency_portfolio_rank_mult`(3809)、`agency_effective_shelf_mult`(3817)、`agency_restock_closed`(1785) + 15 个 `agency_*` |
| 广告 | `core/domain/market/market_ads.gd` | `MarketAds` | **25** | `ad_tier_label`(1268)、`ad_tier_cost`(1286)、`set_product_ad_tier`(1295)、`company_ad_cost`(1317)、`company_ad_info`(1326)、`company_ad_capacity_warning`(1334)、`store_overflow_gain_hint`(1344)、`set_company_ad_tier`(1373)、`settle_company_ad_monthly`(1399)、`active_ad_summary`(1438)、`clear_all_ads`(1533)、`total_monthly_ad_spend`(1610)、`ecosystem_synergy_info`(1554)、`start_own_flash_sale`(1573)、`finish_flash_sale`(1599)、`launch_event_cost`(769)、`launch_event_risk_info`(777)、`set_own_product_launch_stance`(794)、`run_product_launch_event`(828)、`expo_campaign_cost`(957)、`run_expo_campaign`(962)、`_step_product_awareness`(134)、`awareness_multiplier`(129)、`company_ad_roi_info`(1669)、`estimate_ad_roi`(1684) |
| 分销 | `core/domain/market/market_distribution.gd` | `MarketDistribution` | **18** | `distributor_policy_info`(365)、`set_distributor_policy`(370)、`distributor_tier_info`(381)、`distributor_sign_cost`(390)、`available_distributors`(399)、`recruit_distributor`(446)、`terminate_distributor`(488)、`distributor_quote`(513)、`distributor_offers`(539)、`_select_distributor_offer`(559)、`_distributor_pull`(578)、`_settle_distributors_monthly`(589)、`vendor_loyalty_info`(265)、`_record_vendor_sales`(282)、`set_channel_priority`(497)、`distribution_logistics_rate`(505)、`_dispatch_team`(50)、`sales_channel_info`(60) |
| 定价 | `core/domain/market/market_pricing.gd` | `MarketPricing` | **16** | `price_demand_factor`(147)、`best_price_ratio`(164)、`market_reference_price`(178)、`category_reach_ratio`(186)、`pricing_advice`(195)、`generation_demand_factor`(529)、`category_cannibalization_mult`(3773)、`_market_demand_context`(2718)、`_estimate_product`(2937)、`estimate_catalog_batch`(2920)、`estimate_catalog_economics`(2933)、`_insert_by_demand`(2892)、`_add_demand_plans`(2899)、`_clean_batch_qty`(255)、`product_last_month_net`(1619)、`own_product_roi`(1639) |
| 订单 | `core/domain/market/market_orders.gd` | `MarketOrders` | **16** | `fulfill_order`(3278)、`fulfill_all_ready_orders`(2020)、`tender_bid_preview`(3323)、`bid_tender_order`(3360)、`order_net_unit_price`(3406)、`_sale_revenue`(3416)、`_cloud_cost`(3420)、`_start_subscription`(3424)、`order_payout`(3434)、`order_fulfill_preview`(3443)、`restock_and_fulfill_order`(3485)、`_order_needs`(1811)、`_run_auto_orders_if_enabled`(2140)、`_pick_weighted_order_item`(4479)、`_spawn_monthly_orders`(4492)、`monthly_decision_alerts`(3564) |
| 补货 | `core/domain/market/market_restock.gd` | `MarketRestock` | **15** | `restock_batch_profile`(706)、`_restock_need`(1756)、`_monthly_demand`(1795)、`bulk_restock_plan`(1825)、`_apply_restock_plan`(1932)、`execute_bulk_restock`(1947)、`stockout_hints`(1961)、`_run_auto_restock_if_enabled`(2108)、`auto_restock_exceptions`(2203)、`optimize_all_prices`(1983)、`_run_auto_fair_pricing_if_enabled`(3551)、`auto_ops_coverage`(2056)、`_auto_ops_safe_reserve`(2040)、`toggle_managed_priority`(2045)、`restock_agency`(2642) |

**落地形态（关键）**：`market_sim.gd` **保留为 facade**，每个函数退化为一行转发：
```gdscript
# core/market_sim.gd（facade）
static func recruit_distributor(state: GameState, data: DataLoader, dist_id: String) -> Dictionary:
	return MarketDistribution.recruit_distributor(state, data, dist_id)
```
**调用点 0 改动**（实测外部调用点 676 处：tests 486 / ui 141 / scenes 14 / core 35）。

**为什么保留 facade 而不是删转发**：676 个调用点里 486 个在测试里——**改测试调用点等于削弱回归网本身**。facade 是稳定 API 面，测试不动、UI 不动、只换内部实现。这正是「每批独立可验收」的物质基础。

**facade 的规模控制**：145 个一行转发 ≈ 290 行（含空行/注释）。`market_sim.gd` 从 4589 行降到约 350 行，且每个转发都明确指向新归属。

---

### 2.4 `estate_sim.gd` 拆分切分方案（120 函数 → 8 域 + kernel）

> 同样经脚本核验，**120/120 全部落位，0 未归类**。

| 域 | 新文件 | `class_name` | 函数数 | 函数（`estate_sim.gd` 行号） |
|---|---|---|---|---|
| 站点 | `core/domain/estate/estate_sites.gd` | `EstateSites` | **20**（原 21，`_lerp_year_curve`(71) 于 B1 迁往 `EraCurve`） | `resolve_data`(42)、`_data_or_default`(50)、`protagonist_perk_info`(306)、`is_site_inactive`(310)、`sites_by_role`(336)、`_is_domestic_hq`(349)、`is_protected_hq`(353)、`_rd_slot_block_msg`(357)、`is_zone_hotspot`(520)、`landmark_district_info`(525)、`_infer_site_zone_type`(543)、`district_bonus_summary`(560)、`allowed_roles_for_landmark`(778)、`is_landmark_open`(1303)、`get_site_by_landmark`(1307)、`store_turnover_rent_adjustment`(1824)、`active_site_count`(1877)、`active_city_count`(1887)、`factory_procurement_share`(2545)、`hardware_cost_multiplier`(2550) |
| 估值 | `core/domain/estate/estate_valuation.gd` | `EstateValuation` | **18**（原 20，`category_anchor_price`(155)、`macro_cycle_info`(168) 于 B1 先迁往 `EraCurve`） | `effective_upgrade_base_cap`(54)、`effective_buy_price`(195)、`property_bid_pct`(215)、`property_competition`(225)、`property_quote`(250)、`property_bid_hint`(258)、`category_anchor_price`(155)、`macro_cycle_info`(168)、`current_buy_price`(803)、`current_rent`(811)、`is_vacant_plot`(821)、`current_build_cost`(825)、`site_market_value`(833)、`estimated_full_rental_income`(913)、`cheapest_zgc_buyout_price`(1855)、`estimate_sale_price`(1934)、`_sale_before_levy`(1988)、`sale_levy`(1997)、`site_sale_price`(2002)、`current_upgrade_cost`(1719) |
| 融资/抵押 | `core/domain/estate/estate_finance.gd` | `EstateFinance` | **14** | `mortgage_monthly_rate`(2007)、`site_mortgage_debt`(2013)、`total_mortgage_debt`(2022)、`sync_mortgages_to_total_debt`(2031)、`_reduce_debt_for_mortgage`(2063)、`mortgage_quote`(2079)、`mortgage_owned_site`(2119)、`redeem_site_mortgage`(2143)、`emergency_liquidation_plan`(2226)、`execute_emergency_liquidation`(2368)、`available_bridge_loan_cap`(2480)、`execute_bridge_loan`(2495)、`monthly_holding_cost`(844)、`_round_estate_money`(795) |
| 租户 | `core/domain/estate/estate_tenants.gd` | `EstateTenants` | **14** | `settle_monthly_tenants`(1168)、`available_npc_tenants`(982)、`lease_out_to_npc`(1030)、`fill_available_npc_tenants`(1089)、`evict_npc_tenant`(1126)、`_remove_tenant_offer`(1141)、`accept_tenant_offer`(1148)、`decline_tenant_offer`(1160)、`npc_tenant_monthly_rent`(897)、`site_monthly_rental_breakdown`(932)、`total_owned_rental_income`(952)、`_tenant_limit`(964)、`_tenant_counts`(971)、`owned_site_monthly_rental_income`(887) |
| 设施/办公 | `core/domain/estate/estate_facility.gd` | `EstateFacility` | **13** | `facility_max_level`(662)、`facility_level`(668)、`facility_upgrade_cost`(672)、`upgrade_office_facility`(686)、`facility_bonuses`(714)、`office_tier_bonuses`(626)、`_bonuses_for_office_tier`(630)、`refresh_office_tier`(2614)、`office_tier_requirements`(2569)、`_target_office_tier`(2591)、`_office_after_disposal`(2600)、`assign_site_manager`(733)、`get_site_manager`(765) |
| 时代曲线（**不在 estate 域内**） | `core/kernel/era_curve.gd` | `EraCurve` | **16** | 13 个 `era_*`（88,92,96,100,104,108,112,116,120,135,139,143,791）+ `category_anchor_price`(155) + `macro_cycle_info`(168) + `_lerp_year_curve`(71)——**全部纯函数，已逐个验证零 `state` 依赖、零跨类引用**；连同 **13 个常量**一并迁出（见 §3.5） |
| 容量/槽位 | `core/domain/estate/estate_capacity.gd` | `EstateCapacity` | **12** | `max_tenant_slots`(321)、`max_rd_projects`(377)、`max_agency_slots`(437)、`effective_slot_gain`(441)、`agency_slot_breakdown`(397)、`total_staff_capacity`(1902)、`total_store_capacity`(1909)、`total_rd_bonus`(1921)、`total_factory_capacity`(2526)、`site_factory_capacity`(2539)、`total_monthly_rent`(1811)、`hq_store_capacity_for_level`(61) |
| 收购/租约 | `core/domain/estate/estate_acquisition.gd` | `EstateAcquisition` | **11** | `lease_landmark`(1314)、`buy_landmark`(1379)、`buy_vacant_land`(1495)、`develop_vacant_land`(1544)、`rush_constructing_site`(1635)、`terminate_lease`(1777)、`repurpose_owned_site`(1944)、`sell_owned_site`(2174)、`reindex_leased_rents`(271)、`upgrade_site`(1729)、`estimate_repurpose_cost`(1930) |
| 施工 | `core/domain/estate/estate_construction.gd` | `EstateConstruction` | **2** | `settle_monthly_construction`(1663)、`construction_months_for`(314) |

**注意**：`estate_sim.gd:155 category_anchor_price` 与 `:168 macro_cycle_info` 也是纯函数，建议一并下沉到 `EraCurve`（L0），使 `core/data_loader.gd:87 → EstateSim.category_anchor_price` 这条**最干净的二环**被从根上打断——`data_loader → EraCurve` 是合法的 L1→L0 边。

---

### 2.5 现金写入收口的具体形态

#### 2.5.1 契约命名与物理落点的裁决

**裁决：契约叫 `CashService`，但物理落点是 `GameState` 的实例方法，不新建 `cash_service.gd` 类。**

三条理由：
1. **不自造二环**：若 `CashService.apply(state: GameState, ...)` 带类型标注，则 `GameState → CashService`（内部调用 `state.apply_cash`）与 `CashService → GameState`（类型标注）构成新的 `game_state ↔ cash_service` 二环——**正好违反本次要立的 R2**，且这类二环在 28 模块 SCC 的背景下毫无意义。
2. **与现有范式一致**：`add_reputation`(`game_state.gd:541`) 与 `record_ledger`(`game_state.gd:419`) **本来就是 `GameState` 实例方法**。新写入口放同一处 ⇒ 调用方心智模型统一：「状态的变更一律经由 state 上的方法」。
3. **零新增模块边**：`GameState → LedgerBuckets`(L1→L0) 是合法边；`domain → GameState`(L2→L1) 已存在。**本次现金收口不增加任何一条 core 依赖边。**

#### 2.5.2 `GameState` 新增字段（2 个）

```gdscript
var cash_txn: Dictionary = {}   # 现金事务令牌表：{token: {kind, amount, bucket, reason, delta}}
var cash_txn_seq: int = 0       # 令牌自增序号
```
- 放 `GameState` 而非 `static var`：事务状态是**每局游戏**的，不是进程级的。用 `static var` 会跨存档/跨局泄漏（Godot 4 的 `static var` 是脚本级全局，进程生命周期）。
- **不入存档**：`to_dict`(`game_state.gd:884`) 不写 `cash_txn`；`from_dict`(`game_state.gd:1191`) 不读。事务是瞬态的。
- 月结边界由 `reset_month_ledger()`(`game_state.gd:414`) 一并清空。

#### 2.5.3 接口契约（实现者照此写）

```gdscript
# ── 核心写入口 ────────────────────────────────────────────────
# 现金唯一写入口。delta > 0 入账，delta < 0 出账。返回变更后的现金余额。
# bucket: LedgerBuckets 中的合法桶名；"" 表示本笔不记账（必须在 opts.reason 中给出理由，
#         且理由需登记在 core/_arch/cash_exceptions.json 白名单内，否则守卫失败）。
# opts:
#   "reason": String = ""            审计理由（bucket == "" 时必填）
#   "defer":  bool = false           true = 现金立即变动、账桶延迟到 commit_deferred_cash
#   "allow_negative": bool = true    false = 结果现金 < 0 则拒绝本次变更
#   —— delta-only 契约现状（防未来维护者破坏）：
#      当前全部 188 处现金写点均为【增量语义】：68 × `+=` / 118 × `-=`，
#      【绝对赋值 `=` 仅存在于 set_cash_initial 的 2 个初始化点】
#      （game_state.gd:1213 读档、turn_engine.gd:112 开局）。
#      ⇒ 本 API 不需要处理「覆盖 vs 增量」的歧义；
#      ⇒ 若将来有人引入覆盖式写入（如 `state.cash = some_value`），
#         那是【契约破坏】，必须走 set_cash_initial 或新增显式入口，禁止直接赋值。
#                                     【裁决 Q2：本轮保持 true，不启用硬约束】
#                                     任何启用点必须登记进 core/_arch/cash_exceptions.json
#                                     白名单 + 理由，否则守卫无从审计，也堵不住
#                                     「有人顺手开了」
func apply_cash(delta: int, bucket: String = "", opts: Dictionary = {}) -> int

# ── 预留型事务（S3 成对回滚）────────────────────────────────────
# 先扣现金并返回令牌；失败时 rollback_cash_reserve 原路退回且不记账；
# 成功时 commit_cash_reserve 确认记账。amount 恒为正，语义 = 预留支出额度。
# 返回 0 表示预留失败（金额非法）。令牌在月末自动失效。
func reserve_cash(amount: int, bucket: String, opts: Dictionary = {}) -> int
func commit_cash_reserve(token: int) -> bool
func rollback_cash_reserve(token: int) -> bool

# ── 延迟记账型（S1/S2）─────────────────────────────────────────
# 现金立即变动，账桶稍后由调用方决定。返回 pending_id（>0）。
# commit_deferred_cash 把这笔金额记入指定桶；discard_deferred_cash 放弃记账（现金不回滚）。
func defer_cash(delta: int, opts: Dictionary = {}) -> int
func commit_deferred_cash(pending_id: int, bucket: String) -> bool
func discard_deferred_cash(pending_id: int) -> bool

# ── 初始化专用（不是「变更」）───────────────────────────────────
# 仅用于读档与开局赋值（core/game_state.gd:1213、core/turn_engine.gd:112）。
# 独立于 apply_cash，避免把「置值」误记进账桶。
func set_cash_initial(value: int) -> void
```

#### 2.5.4 9 个特殊写点的逐条映射（这是本方案最容易出错的地方）

| 证据 | 现状 | 收口后 | 语义要点 |
|---|---|---|---|
| `turn_engine.gd:647` | `state.cash -= fixed_cost` | `state.apply_cash(-fixed_cost, "", {"reason": "monthly_fixed_cost_aggregate"})` | **S1 聚合扣款**：账桶在别处逐项记。理由须入白名单 |
| `turn_engine.gd:656` | `state.cash -= (sm_var_cost + ga_cost)` + `:657 record_ledger("operating_expense", ...)` | `state.apply_cash(-(sm_var_cost + ga_cost), "operating_expense")` | 现金与账桶相邻 ⇒ **可合并为一次调用**（Batch 4 只做 1:1，Batch 6 做合并） |
| `rivalry_sim.gd:386` | `state.cash -= shield_cost`（注释：刻意不记账） | `state.apply_cash(-shield_cost, "", {"reason": "rivalry_shield_fee_no_ledger"})` | **S2 刻意不记账**：理由入白名单，守卫可校验「忘记账」与「刻意不记账」的区别 |
| `progression_sim.gd:530` | `state.cash += bridge_debt` | `var tok := state.reserve_cash(bridge_debt, "", {"reason": "era_bridge_loan_advance"})` | **S3 预留**：先预留额度 |
| `progression_sim.gd:537` | `state.cash -= bridge_debt`（回滚） | `state.rollback_cash_reserve(tok)` | **S3 回滚**：原路退回、不记账 |
| `progression_sim.gd:539` | `state.cash += c_delta` | `state.apply_cash(c_delta, "", {"reason": "era_choice_cost_settle"})` | 与预留分离 |
| `progression_sim.gd:541` | `state.record_ledger("financing_in", bridge_debt)` | `state.commit_cash_reserve(tok)`（内部记 `financing_in`） | 预留提交时记账 |
| `global_trade_sim.gd:960` | `state.cash += cash_in`（桶在邻块统一记） | `state.apply_cash(cash_in, "", {"reason": "trade_export_settlement"})` | S1 |
| `global_trade_sim.gd:1207` | `state.cash += total_cash_in`（桶在邻块） | `state.apply_cash(total_cash_in, "", {"reason": "trade_overseas_settlement"})` | S1 |
| `factory_sim.gd:283` | `state.cash -= total_c`（`:288` 记 `inventory_purchase`） | `state.apply_cash(-total_c, "inventory_purchase")` | 现金与桶中间无 cash 读 ⇒ 可合并 |
| `operations_sim.gd:2766` | 生产成本（桶在其后） | `state.apply_cash(-cost, "<对应桶>")` | 同上 |
| `turn_engine.gd:256` | `state.cash -= pay`（`:260` 记 `financing_out`） | `state.apply_cash(-pay, "financing_out")` | 中间无 cash 读 ⇒ 可合并 |

**迁移期兼容策略**：
- Batch 4 做**纯 1:1 机械替换**（`state.cash -= X` → `state.apply_cash(-X, "<桶>", {...})`），**不合并、不改顺序、不改数值**；
- Batch 6 在全部迁移完成后，再做「现金 + 相邻账桶」的**合并收拢**（9 个特殊点中 5 个可合并），此时由测试验证等价；
- **回滚兼容**：`apply_cash` 内部仍调用既有 `record_ledger`(`game_state.gd:419`)，账桶结构与 `new_month_ledger()`(`game_state.gd:384`) 的 20 个桶**一字不改** ⇒ 报表、股价、年度汇算全部不受影响。

#### 2.5.5 「不记账」白名单（守卫可校验）

`core/_arch/cash_exceptions.json`：
```json
{
  "monthly_fixed_cost_aggregate":  "turn_engine.gd:647 固定支出聚合扣款；账桶在 payroll/rent/ad_spend 等处逐项记",
  "rivalry_shield_fee_no_ledger":  "rivalry_sim.gd:386 法务防火墙费；已并入 fixed_cost，再记会双扣",
  "era_bridge_loan_advance":       "progression_sim.gd:530 过桥债预留；由 commit_cash_reserve 记 financing_in",
  "era_choice_cost_settle":        "progression_sim.gd:539 时代抉择实际成本；与预留分离",
  "trade_export_settlement":       "global_trade_sim.gd:960 出口回款；账桶在邻块统一记",
  "trade_overseas_settlement":     "global_trade_sim.gd:1207 海外回款；账桶在邻块统一记"
}
```
守卫规则：`apply_cash` 的 `bucket == ""` 时，`opts.reason` 必须在此白名单内 ⇒ **「忘记记账」与「刻意不记账」从此可机器区分**。

---

### 2.5.5 账桶的已知盲区：**净额只在 preview 里算，从不进账本**（2025-03 产品侧发现，架构侧复核）

**实测确认**（`market_sim.gd:3443-3484` `order_fulfill_preview`）：
```gdscript
"net_gain":    gross_rev - restock_cost - cloud_cost,     # :3480  ← 玩家在 UI 上看到「这笔生意赚多少」
"true_profit": gross_rev - total_cogs - cloud_cost,       # :3481
```
消费方：`ui/panels/market/market_orders_view.gd:267,313,331,343,371`（**玩家可见**）。

**执行侧只记毛额**：
- `fulfill_order`(`:3278`) 记 `own_sw_order_rev`/`own_hw_order_rev`/`agency_order_rev`、`sales_revenue`、`sales_cogs` —— **不记 `net_gain`**；
- `restock_and_fulfill_order`(`:3485`) 记 `inventory_purchase`（补货成本）；
- `_start_subscription`(`:3424`) 记 `operating_expense`（云成本）。

**精确表述（比「账桶只记毛额」更准确）**：
> **三个成本分量（毛收入 / 销售成本 / 补货成本 / 云成本）其实都进了账桶**，
> 但 **① 云成本混在 `operating_expense` 里（该桶另有 81 处日常费用）⇒ 月度层面不可分离；
> ② 更关键的是【没有任何字段把这笔交易的几笔现金事件关联起来】⇒ 逐笔交易的净额在账本里没有对应物。**
>
> **月度层面有桥**：`turn_engine.gd:726` 与 `:957-958` 的 `gross_profit = sales_revenue - sales_cogs` 是**月度**推导，可机器校验。
> **逐笔层面无桥** —— `net_gain` / `true_profit` 只存在于 preview 对象与 UI。

**⇒ 架构裁决（不扩大 B3 范围）**：
1. **不修改账桶结构**。加「逐笔关联」维度 = 账本结构变更 = 与口径-3（`new_month_ledger()` 保持 17 键、**存档结构不变**）冲突。**本轮不改。**
#### 2.5.7 「验证方式」维度的推导规则（D4）—— **不是自由分类，是可推导的函数**

> 2025-03 产品侧在 67 条配对登记表中引入 D4（验证方式）维度时提出的问题：**D4 与 D1（计算结构：复用型/重算型/混合型）是否会矛盾？**
> 结论：**D4 不是与 D1 正交的独立分类，而是由两个事实推导出来的结果。** 把它定义成自由变量会掩盖恰恰让登记表可机械校验的那个结构。

**推导规则（D4 = f(D1, 字段读取链与现金变动链的相对位置)）**：

| D4 | 推导条件 | 守卫怎么验 | 成本 |
|---|---|---|---|
| **直接可比** | D1 = 复用型 **且** 字段读取与现金变动**在同一函数** | ② 复用断言：执行侧现金变动 == `pv["<key>"]` | 低（1 条断言） |
| **需传递验证** | D1 = 复用型 **且** 字段读取在**上游**、现金变动在**下游**（中间有可传递对象 `plan`/`opts`/`pv`） | 验「传给下游的对象与 preview 返回值一致」 | 中（需构造下游状态） |
| **需基准值兜底** | D1 = 复用型 **且** 字段读取链与现金变动链**分离在不同层**（无直接可比对象）<br>**或** D1 = 重算型（根本无 preview 可比） | 只能靠 ① 基准值断言守 preview 本身 + ③ 账桶断言 | 高（固定种子 + 固定状态 + 基线文件） |

**⇒ 产品侧 §1.3 那 7 组的正确归类**：**D1 = 复用型 ∧ 字段读取链与现金变动链分离 ⇒ D4 = 需基准值兜底**。
**这不是矛盾，是第三条推导分支被触发** —— 它们确实读了 `pv.<key]`（所以是复用型），但现金变动不在其调用链上（所以没有可直接比对的对象）。

**⚠️ 一个必须诚实标注的后果**：
**D4 = 需基准值兜底的行（§1.3 的 7 组 + 重算型各条），其登记表里「复用了哪个字段」那一列是【文档性质，不可机械校验】** ——
因为没有可比对象，守卫无法验证「执行侧确实读了那个字段」，只能验证「preview 本身算对了」与「账桶没丢这笔」。
⇒ **登记表应显式标注每行的 D4**，让读者知道**哪些行的复用关系是被机器守住的、哪些只是被记录的**。
（§1.1 中 D4 = 直接可比的行才是「复用关系被机器守住」的部分。）

2. **缺口在正确的层被关闭**：执行侧本就**复用** `pv`（复用型，见 §2.5 契约注释）⇒ `pv` 里带着 `gross_rev`/`restock_cost`/`cloud_cost` 的减法组合 ⇒ **测试层断言**「净现金变动 == 预览的减法组合」即可捕获「预览减法链断裂」型缺陷，**不需要任何契约或账本改动**。
3. **B3 收口不会加重这个缺口**：`apply_cash` 只是把同一批现金事件改走统一入口，**进桶的金额与桶名完全不变** ⇒ 月度账本逐桶合计不变 ⇒ 不引入新的不一致。
4. **未来演进项**（§7 已列）：`apply_cash` 升级为「带审计流水的现金账本」（每笔变更可回放、可按交易关联）时，才引入 txn 维度。**属 P2 级演进，不属本轮。**

#### 2.5.4a 就地合并（B6）的规则与规模（2025-03 全工程实测修正）

> **修正记录**：初版此节给的「5 处可合并点」是**抽样**，不是全量。独立全量扫描（规则：`state.cash ±= X` 之后 **1–2 行内**存在 `record_ledger(<含 X 的表达式>, …)`）得 **161 处 / 20 模块**（产品侧独立扫描得 159 处，差异 ±2 为正则边界情形，量级一致）。**「5 处」作废。**

**分布（架构侧独立扫描，161 处）**：
`global_trade_sim` 24 · `npc_event_sim` 24 · `market_sim` 16 · `rivalry_sim` 16 · `estate_sim` 14 · `operations_sim` 11 · `stock_sim` 9 · `capital_short_sim` 8 · `industry_sim` 8 · `turn_engine` 7 · `talent_sim` 6 · `domestic_sim_ext` 4 · `exec_brief_sim` 3 · `business_stories` 2 · `progression_sim` 2 · `silicon_valley_sim` 2 · `v38_strategy_sim` 2 · `factory_sim` 1 · `quest_sim` 1 · `trade_contracts` 1

**合并规则（三条同时满足才可合并）**：
1. `state.cash ±= X` 与 `record_ledger(<桶>, …)` **相邻（1–2 行内）**；
2. **中间无 `state.cash` 读**（否则合并会改变读到的中间值）；
3. **金额变量相同**（`record_ledger` 的第二个实参与 `X` 是同一变量或同一表达式）。

**⇒ 合并后的形态**：`state.apply_cash(±X, "<桶>")`。

**⚠️ 三条必须注意的边界**：

**① 条件桶名必须原样保留，拆成两次调用是错的**（架构侧裁决，与直觉相反）
实测有 2 处桶名是条件表达式：
```gdscript
market_sim.gd:3306        record_ledger("own_hw_order_rev" if ... else "own_sw_order_rev", rev)
capital_short_sim.gd:775  record_ledger("financing_out" if card_id == "buyback" else "operating_expense", cost)
```
**原代码在运行时只进【一个】桶**（条件求值选其一）⇒ 合并为**一次**调用、原样保留条件表达式，语义**完全等价**：
```gdscript
state.apply_cash(-cost, "financing_out" if card_id == "buyback" else "operating_expense")
```
**⇒ 拆成 `if/else` 两次调用虽然语义也等价，但会改变 diff 形态（表达式 → 分支），且让「桶名表达式逐字比对」的机械校验失效。**
**⚠️ 但这要求 `apply_cash` 的 `bucket` 参数接受运行时表达式**（契约 §3.1 已是 `String` 类型，天然满足）⇒ **守卫不得要求 `bucket` 是字面量**。

**② 平行桶天然被规则排除（已全量验证）**
全工程共 **5 对**平行桶（同金额写入 ≥2 个桶），架构侧逐一验证**无一落入合并候选**：

| 平行桶对 | 为何不落入 |
|---|---|
| `global_trade_sim.gd:968/969`（`sales_revenue`+`sales_cogs`，变量 `cr`） | **纯账桶操作，附近无 cash 写点** ✓ |
| `global_trade_sim.gd:1211/1212`（`sales_revenue`+`sales_cogs`，变量 `month_cogs_reimb`） | 同上 ✓ |
| `market_sim.gd:3303/3309`（`own_*_order_rev`+`sales_revenue`，变量 `rev`） | `:3303` 附近**无 cash 写点**（cash 写在 `:3307`，在其**之后**）✓ |
| `operations_sim.gd:2280/2281`（`inventory_purchase`+`pilot_stock_transfer`，变量 `init_val_n`） | **纯账桶操作，无 cash 写点** ✓ |
| `rivalry_sim.gd:341/344`（`other_operating_rev`+`ma_operating_income`，变量 `income`） | cash 写的是**复合表达式** `income - cost - integration` ≠ `income` ⇒ 规则 3 不满足 ✓ |

⇒ **「相邻 + 同金额变量 + 同桶」三条规则天然排除了全部平行桶点**，实现者**无需额外判断平行桶**。
**（修正记录：初版我称平行桶「全工程只有 1 处」，实为 5 对 —— 产品侧 ±4 行窗口只捞到 1 对。风险结论不变，但登记事实以本表为准。）**

**③ B4（迁移）与 B6（合并）必须分成两个阶段**
- **B4 = 纯 1:1 迁移**：行数**基本不变**（只替换单行），⇒ **可逐行 diff 验证**「原行 → 新行」等价；
- **B6 = 就地合并**：两行变一行，**行数减少** ⇒ **无法逐行 diff 验证**，须靠「语义等价论证 + 测试兜底」。
⇒ **合并混入 B4 会使 B4 的逐行可验证性失效** ⇒ **B6 必须在 B4 全部完成之后**，且**按模块逐模块一个 commit**（合并改变行数，回滚粒度需比 B4 更细）。

> **给 B3 实现者的提示**：`_start_subscription`(`market_sim.gd:3424-3434`) 里 `state.cash -= cost` 与 `state.record_ledger("operating_expense", cost)` 是**相邻两行、中间无 cash 读、同一金额变量、同一桶** ⇒ 四条规则全满足 ⇒ B6 可合并为一次 `apply_cash(-cost, "operating_expense")`（语义等价）。

#### 2.5.6 **平行桶契约事实**（2025-03 产品侧发现，架构侧逐行复核确认）—— ⚠️ B4 收口时**严禁去重**

`core/market_sim.gd:3302-3311`（`fulfill_order` 核心）：
```gdscript
if is_ag_od:
    state.record_ledger("agency_order_rev", rev)                                    # :3304
else:
    state.record_ledger("own_hw_order_rev" if ... else "own_sw_order_rev", rev)      # :3306
state.cash += rev                        # :3308
state.total_revenue += rev              # :3309
state.record_ledger("sales_revenue", rev)   # :3310  ← 同一笔 rev 第二次进桶
state.record_ledger("sales_cogs", od_cogs)  # :3311
```

**同一个 `rev` 同时进两个桶 —— 这不是重复计账，是两套不同用途的口径**：

| 桶 | 消费端 | 用途 |
|---|---|---|
| `sales_revenue` − `sales_cogs` | `turn_engine.gd:726` → `last_turn_breakdown["gross_profit"]`（另 `:957-958`） | **损益推导** —— 算毛利 → 驱动股价（`stock_sim` 的 `op_profit`）、年度所得税汇算 |
| `own_sw_order_rev` / `own_hw_order_rev` | `turn_engine.gd:575-576`：`own_sw_rev := int(mkt.get("own_sw_rev",0)) + int(state.month_ledger.get("own_sw_order_rev",0))` | **订单来源拆分**（软件 vs 硬件，与 `mkt` 里的直营收入合并） |
| `agency_order_rev` | `turn_engine.gd:1023`：`"agency_rev": int(mkt.get("agency_rev",0)) + int(state.month_ledger.get("agency_order_rev",0))` | **代理渠道收入拆分** |

**⇒ 三条硬约束**：
1. **严禁去重**。若有人看到「同一笔钱记了两个桶」而去「修正」，会**同时破坏损益链路与来源拆分链路**两条 —— 前者影响股价与年度汇算，后者影响月报营收结构，**两者都是玩家可见**。
2. **`apply_cash` 每次调用只负责一个桶**。一笔现金事件对应多个桶时，**必须多次调用**（如 `apply_cash(rev, "own_sw_order_rev")` + `apply_cash(rev, "sales_revenue")`），**不得因为「是同一笔钱」而合并成一次调用并只记一个桶**。
3. **「月度账本逐桶合计不变」这个承诺成立的前提**就是平行桶存在 —— 每个桶的合计确实不变，但**桶数多于现金事件数**是正常的。

**⚠️ 合并时的例外**：若某处「现金 + 账桶相邻」的两行属于**平行桶对**（同一笔钱进两个桶），**不可合并为一次 `apply_cash`** —— 一次调用只进一个桶。合并仅适用于「同一个桶」的相邻两行（例：`market_sim.gd:3427` 的 `operating_expense`，那是**单一桶**，可合并）。
**（全工程共 5 对平行桶，已逐一验证【无一落入合并候选】⇒ 实现者无需额外判断，详见 §2.5.4a 表格）**

### 2.6 对「`era_ops_mult` 薄代理」的裁决

**裁决：接受你的方案（保留 `EstateSim.era_ops_mult` 作为薄代理转发到 `EraCurve`），但必须附带两条强制条件，否则它会退化为永久性间接层。**

**为什么这个方案在本案是架构正确的（而非妥协）**：
1. `era_*` 是全工程**唯一**「高扇出 + 零耦合」的组合——13 个函数全部只吃 `year`，已逐个验证零 `state` 依赖（脚本核验 `state_ref=False`）。零耦合意味着**切出它不可能引入新环**，是全工程风险最低的切口。
2. 转发层复制的是**签名**不是**实现**。实现只有一份（在 `EraCurve`），所以不存在「两份逻辑漂移」这种真正的风险。
3. `class_name` 全局注册 ⇒ 转发是零成本的静态调用，无运行时开销。
4. 109 处调用点若一次性改动，会把 Batch 1 从「纯增量」变成「大爆炸」，与「分批可验收」直接冲突。

**强制条件 1 — 冻结转发体守卫**：新增 `tools/check_facade_purity.py`，规则：
- 每个转发函数的函数体**恰好 1 行**，且形如 `return <Target>.<same_name>(<params>)`；
- 禁止在转发体内出现：分支、算术、字面量、字典访问、`state` 引用；
- 转发函数名与目标函数名必须一致；
- 校验转发签名与目标签名**逐参数一致**（参数名、默认值、类型注解）。

**强制条件 2 — 棘轮退役计数**：`arch_manifest.json` 记录每批的「剩余转发数」，守卫要求**该数单调不增**。这把「临时兼容层」变成了**有到期日的债务**，而不是永久架构。

**补充建议（比薄代理更进一步）**：把 13 个 `era_*` + `macro_cycle_info`(`:168`) + `category_anchor_price`(`:155`) 一并放进 `EraCurve`，并**同时下沉 `data_loader.gd:87` 的调用点到 `EraCurve`** —— 这样 `data_loader ↔ estate_sim` 这条最干净的二环在 Batch 1 就被打断。这是「一刀换一刀」的干净切口：改动量 15 个函数 + 2 个调用点，却消掉一条二环。

---

### 2.7 守卫工具设计（全部为 Python，对齐现有 `tools/` 生态）

| 脚本 | 检查内容 | 基线值 | 通过条件 |
|---|---|---|---|
| `tools/check_core_architecture.py`<br>（**已落地，仅接入本地 runner**） | 按 `class_name` 建成员访问图（`edge_rule=member`），算 SCC；校验 R1/R2/R3/R6/R7；含裸写/声望直写/账桶直写/体量检查；棘轮基线 `core/_arch/baseline_graph.json`（含 `edge_rule` / `node_rule` 元数据） | **59 二环 / 1 SCC / 最大 SCC 28 模块**（排除 `NON_DEPENDENCY_CLASSES`） | **无新增违规**；计数不增；已修复项提示「可收紧基线」 |
| `tools/check_write_discipline.py` | 扫描 `core/` `ui/` 全部 `(state\|st)\.cash` 写操作；校验 `apply_cash` 的 bucket 已注册、reason 在白名单 | 188 写点 | 裸写数 **单调不增**；新增裸写 = 失败 |
| `tools/check_facade_purity.py` | 转发体必须单行 `return Target.fn(...)`；签名逐参数一致 | 0（Batch 1 起增长） | 转发数**单调不增**；任何转发体加逻辑 = 失败 |
| `tools/check_numeric_drift.py` | **P0 优先级**。按文件对比数字字面量集合（基线快照 vs 当前），**不是全文哈希**（否则任何格式化都误报）；允许的差异仅两类：**新增文件**、**被删除文件** | 逐文件字面量集合 | 迁移批次内**任何字面量增删 = 失败** |
| `tools/check_preload_policy.py` | core 内 `preload` 计数；`class_name` 唯一性；`extends` 白名单 | 1 preload | preload 数 **单调不增**；`extends` 仅 `RefCounted`/`Node` |

> ⚠️ **棘轮必须同时监控「二环数」与「边集新增」两个量**（实测发现的设计缺陷）：
> 一个新模块**单向**引用既有模块时，**二环数不变但新增了一条跨域依赖** —— 只棘轮二环数的守卫会完全漏掉它。
> 这是 R4（L2→L2 跨域新增禁止）的唯一机器化落实点。详见《守卫算法口径规格》附件 §4.1。

> 📎 **口径规格附件**：`docs/GUARD_ALGORITHM_SPEC.md`（329 行）—— 含节点/边/剥离规则的逐条定义、**59 对二环完整清单**、**38 个 `class_name` ≠ 文件名 的对照表**、**8 组已实测验证的自检向量 T1–T8**、8 条已知陷阱（TR1–TR8）。**qa-engineer 按此实现，不必重写检测逻辑。**

**`check_numeric_drift.py` 是「禁止改玩家可见数值」的机器化落实**。它是本次重构唯一能防住「顺手把 0.06 改成 0.08」的护栏，且成本极低（一个数字字面量的正则集合比对）。

> ⚠️ **接线状态纠正（2025-03 产品侧 mutation 实测后）**：`check_core_architecture.py` 已落地且功能有效（把 `turn_engine.gd:647` 改成 `state.cash = fixed_cost` 能正确报红、定位到行、exit 1），**但它只在 `godot_v2/run_all_tests.ps1:156-165` 被调用（本地 runner）**。
> **`.github/workflows/ci.yml` 与 `.githooks/pre-commit` 都没有它** ⇒ **不在 CI 的守卫，对「防止代理回退」的作用接近于零**。
> ⇒ **必须补齐两处接线（列入 M0，不属 B0–B9）**：
> ```yaml
> # .github/workflows/ci.yml —— 在 check_inheritance_inversion 之后插入
> - name: Guard core architecture (layering / cycles / write discipline)
>   run: python3 tools/check_core_architecture.py godot_v2
> ```
> ```sh
> # .githooks/pre-commit —— 在 check_inheritance_inversion 之后插入
> python tools/check_core_architecture.py godot_v2
> ```

**棘轮基线存放在 `core/_arch/baseline_graph.json`**，由 Batch 0 的脚本一次性生成并提交，之后只允许下降。

**基线快照必须记录口径元数据**（防止未来口径漂移导致棘轮误报）：
```json
{
  "edge_rule": "member",
  "edge_rule_desc": "A->B 成立当且仅当 A 源码中存在形如 'B.' 的成员访问；不含类型注解边",
  "scope": "core/*.gd",
  "strip_comments": true,
  "strip_string_literals": false,
  "node_key": "class_name",
  "generated_at_utc": "<B0 生成时填>",
  "counts": { "files": 39, "with_class_name": 38, "without_class_name": ["operating_review"],
              "two_cycle_pairs": 60, "scc_count": 1, "max_scc_size": 29 },
  "two_cycle_pairs": [ ["business_stories","turn_engine"], ... ],
  "max_scc": ["business_stories", ..., "v38_strategy_sim"]
}
```
> **`edge_rule` 是必填字段，且必须与守卫实现中的口径常量严格一致**——守卫启动时应断言 `baseline.edge_rule == GUARD_EDGE_RULE`，不一致直接报错退出（而非静默重算基线）。口径真值表与边界条件见《守卫算法口径规格》附件。

---

## 3. 接口契约（可照此实现）

### 3.1 现金变更（见 §2.5.3 完整签名）

```gdscript
func apply_cash(delta: int, bucket: String = "", opts: Dictionary = {}) -> int
func reserve_cash(amount: int, bucket: String, opts: Dictionary = {}) -> int
func commit_cash_reserve(token: int) -> bool
func rollback_cash_reserve(token: int) -> bool
func defer_cash(delta: int, opts: Dictionary = {}) -> int
func commit_deferred_cash(pending_id: int, bucket: String) -> bool
func discard_deferred_cash(pending_id: int) -> bool
func set_cash_initial(value: int) -> void
```

### 3.2 账桶记账

```gdscript
# core/game_state.gd（既有，保持不变，仅新增校验）
func record_ledger(bucket: String, amount: int) -> void   # :419，既有唯一账桶写入口

# core/kernel/ledger_buckets.gd（NEW）
class_name LedgerBuckets
extends RefCounted

const BUCKETS: Array[String] = [
	"sales_revenue", "own_sw_order_rev", "own_hw_order_rev", "agency_order_rev",
	"agency_cogs", "sales_cogs", "other_operating_rev", "operating_expense",
	"income_tax", "property_tax", "non_operating", "inventory_purchase",
	"pilot_stock_transfer", "investing_in", "investing_out",
	"financing_in", "financing_out",
	"ma_operating_income", "ma_operating_cost", "ma_integration_cost",
]
static func is_valid(bucket: String) -> bool
static func all() -> Array[String]
static func version() -> int
static func declared_count() -> int   # 恒返回 17（new_month_ledger() 的键数），用于 A7 验收断言
```

> ⚠️ **守卫提取桶名必须用「调用点参数求值」，禁止用字面量 grep**（2025-03 产品侧实测结论）。
> **任何「数字面量 / 数出现次数」的口径都会漏掉条件表达式里的分支名** —— `market_sim.gd:3306` 的
> `"own_hw_order_rev" if ... else "own_sw_order_rev"` 就是这类漏法的实例（字面量口径得 19，正确是 20）。
> **正确做法**：解析 `record_ledger(` 的**第一个实参表达式**，求出其所有可能取值（字面量 + 条件表达式两侧）。

**⚠️ `new_month_ledger()` 的返回值【保持 17 键不变】，不得补入 3 个 `ma_*`。**
理由：其返回值会被序列化进存档（`game_state.gd:1009` 的 `"month_ledger": month_ledger.duplicate(true)`），
补键 = 存档字典结构变更，与「禁止改玩家可见数值」边界模糊。
`ma_*` 3 个桶由 `record_ledger` 动态追加，读档合并（`game_state.gd:1406-1411`）已验证保留 ⇒ **不是 bug**。
本类只做**校验层**的拼写与白名单，**不改 `new_month_ledger()`**。
> **注**：`new_month_ledger()`(`game_state.gd:384`) 显式声明 17 个桶，而 `ma_operating_income` / `ma_operating_cost` / `ma_integration_cost` 3 个桶由 `record_ledger` 动态追加（`rivalry_sim.gd:344-346`）。读档合并逻辑（`game_state.gd:1406-1411`）保留额外键，故 3 个 `ma_*` 桶跨存读档不丢（已核验，无 bug）。`LedgerBuckets.BUCKETS` 把 **20 个**（17+3）全量列出，让守卫能校验「桶名拼写错误」。

### 3.3 月末结算入口

```gdscript
# core/turn_engine.gd（既有入口，签名不变）
static func advance_month(state: GameState, data: DataLoader) -> Array   # :552

# core/orchestration/month_context.gd（NEW）—— 阶段间数据传递
class_name MonthContext
extends RefCounted
var rng: RandomNumberGenerator = null
var events: Array = []
var mkt: Dictionary = {}          # 结算域产出（原 advance_month 内的 mkt 局部量）
var acc: Dictionary = {}          # 各阶段产出的聚合量：payroll / rent / ad_spend / ...
var phase_log: Array = []         # 每阶段的 (phase_name, elapsed_usec)，用于性能与顺序审计

# core/orchestration/month_phases.gd（NEW）—— 阶段表
class_name MonthPhases
extends RefCounted

# 阶段签名统一为：
static func run_xxx(state: GameState, data: DataLoader, ctx: MonthContext) -> void

static func run_all(state: GameState, data: DataLoader) -> Array:
	var ctx := MonthContext.new()
	ctx.rng = RandomNumberGenerator.new()
	ctx.rng.seed = state.rng_seed + state.turn_index * 7919 + 17   # 与现 advance_month:555-556 逐字一致
	for phase in PHASES:            # 有序数组，顺序 == 现状调用序，逐字保持
		phase.run(state, data, ctx)
	return ctx.events
```

**铁律**：`PHASES` 的顺序**必须与现有 `advance_month` 的调用顺序逐字一致**。任何重排都会改变 `rng` 消费序列 ⇒ 改变玩家可见数值。Batch 7 的实现方式是**提取**（把内联代码搬到阶段函数里），**不是重排**。

### 3.4 模块间数据传递

**现状问题**：`turn_engine.gd:575-576` 从 `state.month_ledger` 里「读回」刚由结算域写入的量：
```gdscript
var own_sw_rev := int(mkt.get("own_sw_rev", 0)) + int(state.month_ledger.get("own_sw_order_rev", 0))
```
⇒ 阶段间通信靠「写进 state 再读回」，这是 `GameState` 膨胀的直接成因。

**目标形态**：
- **阶段内**：`ctx` 传递中间量（`ctx.mkt`、`ctx.acc`）。
- **阶段间需要落账时**：显式 `ctx.acc["own_sw_order_rev"] = ...`，结算域不再直接写 `state.month_ledger`。
- **月结收尾**：由 `MonthPhases.run_all` 末尾**统一**把 `ctx.acc` 刷入 `state.month_ledger`（逐桶 `record_ledger`），并统一构造 `state.last_turn_breakdown`。
- `state.last_turn_breakdown` 目前被 9 处读取（`capital_short_sim.gd:211/549/740/844`、`industry_sim.gd:338`、`market_sim.gd:1352/1677`、`stock_sim.gd:406`）—— **该字段的键集必须一字不改**，因此 `MonthPhases` 收尾时按现有键集原样构造。

### 3.5 纯函数模块契约（kernel）—— `EraCurve`

> **重要修正（2025-03 复核）**：原契约只列了 15 个 `static func`，**遗漏了 13 个依赖常量与第 16 个函数**。
> 若常量留在 `estate_sim.gd` 而函数迁到 `era_curve.gd`，`EraCurve` 就会反向引用 `EstateSim.xxx` ⇒ **立刻新建一条 L0→L2 出边 ⇒ 违反 R1**。

```gdscript
# core/kernel/era_curve.gd
class_name EraCurve
extends RefCounted

# ── 曲线常量（13 个，全部从 estate_sim.gd 移出，不得在原地留副本）──────────
const MACRO_YEARS: Array = [1984, 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2026]
const CURVE_ECONOMY: Array = [1.0, 2.3, 5.5, 11.0, 20.0, 35.0, 52.0, 68.0, 82.0]
const CURVE_WAGE: Array = [1.0, 2.2, 5.5, 10.5, 17.0, 28.0, 44.0, 58.0, 68.0]
const CURVE_OPS_CPI: Array = [1.0, 1.8, 3.2, 4.0, 5.2, 7.5, 10.5, 13.5, 16.0]
const CURVE_LAND: Array = [1.0, 2.0, 4.4, 8.2, 14.5, 25.0, 36.0, 43.0, 48.0]
const CURVE_CONSTRUCTION: Array = [1.0, 1.9, 3.5, 5.2, 7.5, 11.0, 14.5, 17.0, 18.5]
const CURVE_PROPERTY: Array = [1.0, 1.8, 3.8, 6.6, 9.0, 13.5, 18.0, 23.5, 28.5]
const CURVE_RENT: Array = [1.0, 1.7, 3.5, 5.8, 10.0, 15.0, 20.0, 23.5, 26.0]
const CURVE_NPC_RENT_YIELD: Array = [0.0028, 0.0028, 0.0027, 0.0025, 0.0023, 0.0021, 0.00195, 0.00185, 0.00185]
const CURVE_MARKET_SCALE: Array = [0.45, 0.72, 1.25, 2.00, 3.00, 4.20, 5.60, 7.00, 8.50]
const CURVE_RD_COST: Array = [1.0, 1.9, 3.8, 6.2, 9.5, 14.5, 20.5, 25.5, 29.0]
const CAPACITY_YEARS: Array = [1984, 1995, 2000, 2005, 2010, 2016, 2026]
const CURVE_CAPACITY: Array = [1.0, 1.45, 2.10, 3.00, 4.10, 5.10, 6.00]

# ── 函数（16 个）────────────────────────────────────────────────
# 全部为 static 纯函数，只吃 year / (cat) 等纯值参数，零 state 引用、零跨类引用。
static func lerp_year_curve(year: int, values: Array) -> float      # 原 _lerp_year_curve
static func economy_mult(year: int) -> float
static func wage_mult(year: int) -> float
static func ops_mult(year: int) -> float
static func land_mult(year: int) -> float
static func construction_mult(year: int) -> float
static func rent_mult(year: int) -> float
static func npc_rent_yield_monthly(year: int) -> float
static func market_scale(year: int) -> float
static func capacity_scale(year: int) -> float
static func factory_capacity_scale(year: int) -> float
static func rd_cost_mult(year: int) -> float
static func product_price_mult(year: int, unlock_month: int, kind: String) -> float
static func property_multiplier(year: int) -> float
static func category_anchor_price(cat: Dictionary, year: int) -> float
static func macro_cycle_info(year: int, _month: int = 6) -> Dictionary
```

#### 3.5.1 常量迁移的实测依据（全部零外部引用 ⇒ 无需留别名）

| 常量 | 被哪个待迁函数使用 | `EstateSim.CURVE_XXX` **外部引用数** | 决策 |
|---|---|---|---|
| `MACRO_YEARS` | `lerp_year_curve`（唯一使用者） | **0** | **迁移**（回答主理人提问：**是，属 EraCurve**） |
| `CURVE_ECONOMY` | `economy_mult` | **0** | 迁移 |
| `CURVE_WAGE` | `wage_mult` | **0** | 迁移 |
| `CURVE_OPS_CPI` | `ops_mult` | **0** | 迁移 |
| `CURVE_LAND` | `land_mult` | **0**（`estate_sim.gd:881` 的命中是**注释**「不动 CURVE_LAND」） | 迁移 |
| `CURVE_CONSTRUCTION` | `construction_mult` | **0** | 迁移 |
| `CURVE_PROPERTY` | `property_multiplier` | **0** | 迁移 |
| `CURVE_RENT` | `rent_mult` | **0** | 迁移 |
| `CURVE_NPC_RENT_YIELD` | `npc_rent_yield_monthly` | **0** | 迁移 |
| `CURVE_MARKET_SCALE` | `market_scale` | **0** | 迁移 |
| `CURVE_RD_COST` | `rd_cost_mult` | **0** | 迁移 |
| `CAPACITY_YEARS` | `capacity_scale` | **0** | 迁移 |
| `CURVE_CAPACITY` | `capacity_scale` | **0** | 迁移 |
| `ROLE_LABELS` | **无**（不被 16 个函数引用） | — | **留在 `estate_sim.gd`** |

**裁决：全部「移出」，不留 `EstateSim.CURVE_XXX` 只读别名。**
- **外部引用数实测为 0** ⇒ 迁移**零成本**（无任何调用点要改）；
- 主理人担心的「`EstateSim` 持有数据、`EraCurve` 持有实现 = 两份真相源」**不会发生**——因为 `EstateSim` 侧**不留任何副本**；
- **必须删除** `estate_sim.gd:23-39` 的原 const 定义（保留即两份真相源，未来改曲线必漂移）。

#### 3.5.2 第 16 个函数：`_lerp_year_curve`（原契约遗漏，必迁）

- 被 **10 个** `era_*` 函数调用（`estate_sim.gd:89, 93, 97, 101, 105, 109, 113, 117, 140, 792`）；
- 它使用 `MACRO_YEARS`；
- 它在 `estate_sim` 之外的引用数 = **0**；
- **若不迁**：`EraCurve` 需调 `EstateSim._lerp_year_curve` ⇒ **L0→L2 出边 ⇒ 违反 R1** ⇒ 必须迁。
- 迁入后重命名为 `lerp_year_curve`（去掉前导下划线；下划线前缀在 GDScript 惯例中表示「模块私有」，跨模块后语义不成立）。**转发体 `EstateSim._lerp_year_curve` 保留原名与原签名**，以免破坏 `estate_sim` 内部 10 处调用。

#### 3.5.3 `category_anchor_price` 的纯度核验（回答主理人提问）

```gdscript
static func category_anchor_price(cat: Dictionary, year: int) -> float:
	var base_p: float = float(int(cat.get("base_unit_price", 800)))
	var um: int = int(cat.get("unlock_month", 0))
	var kind: String = String(cat.get("kind", "software"))
	var cpi_m: float = era_product_price_mult(year, um, kind)
	...
```
- **读取的 `cat` 键恰好 3 个**：`base_unit_price`（默认 800）、`unlock_month`（默认 0）、`kind`（默认 `"software"`）；
- `cat` 是**品类字典**（非 ID），来源为 `data/categories.json` 静态配置 ⇒ **纯值**；
- **零 `state` 引用**、**零跨类引用**（只调同模块的 `era_product_price_mult`）⇒ **L0 成立**；
- 外部调用方 3 处：`core/data_loader.gd:87`（`rel_yr`）、`core/operations_sim.gd:2006` 与 `:2462`（`state.year`）。

#### 3.5.4 `macro_cycle_info` 的纯度核验

- 纯硬编码年份分桶表（`winter` / `adjust` / `boom` / `steady`），**不引用任何常量**，**零跨类引用**，**零 `state` 引用** ⇒ L0 安全；
- 外部调用方 **17 处**（`market_sim` 5、`rivalry_sim` 4、`rival_ai_sim` 2、`estate_sim` 2、`tests` 3、`scenes` 2）—— 但**全部是函数调用**，`EstateSim.macro_cycle_info` 作为一行转发保留 ⇒ **这 17 处零改动**。

#### 3.5.5 B1 的完整改动清单（精确到调用点）

| 类别 | 数量 | 说明 |
|---|---|---|
| 新增文件 | 1 | `core/kernel/era_curve.gd` |
| 迁出函数 | **16** | 13 `era_*` + `category_anchor_price` + `macro_cycle_info` + `_lerp_year_curve` |
| 迁出常量 | **13** | 12 + `MACRO_YEARS`（`ROLE_LABELS` 留下） |
| 新增转发 | **16** | `EstateSim.*` 一行转发（`_lerp_year_curve` 保留原名） |
| **删除原定义** | **13 + 16** | `estate_sim.gd` 的 13 个 const 与 16 个函数体（转发体取代） |
| **调用点改动** | **2** | `core/data_loader.gd:87` → `EraCurve.category_anchor_price`（断 `data_loader ↔ estate_sim`）；`core/game_state.gd:535` → `EraCurve.era_ops_mult`（断 `game_state ↔ estate_sim`） |
| 其余全部调用点 | **0** | 全部经 `EstateSim.*` 转发保持不变（含 `macro_cycle_info` 的 17 处、109 处 `era_ops_mult`） |

## 4. 迁移路径

### 4.0 如何避免「拆到一半全崩」——八条机制

| # | 机制 | 具体做法 |
|---|---|---|
| **M1** | **纯增量原则** | 每批 diff 只含「新增文件 + 新增转发 + 函数体搬移」，**零调用点修改**。⇒ 可用 `git diff` 逐函数比对 body 是否逐字一致 |
| **M2** | **字面量漂移守卫** | `check_numeric_drift.py` 对比基线的数字字面量集合 ⇒ 重构时顺手改数值会当场失败 |
| **M3** | **转发体纯净度守卫** | `check_facade_purity.py` ⇒ 转发体被偷偷加逻辑当场失败 |
| **M4** | **单点回滚** | 每批一个 commit，message 带批次号；`git revert <sha>` 即回滚点。批次顺序线性，无并行分支 |
| **M5** | **批次内双绿** | 每批开工前跑一次全量 20 套建立绿基线；收工再跑一次必须同样绿。**基线不绿则不许开工** |
| **M6** | **棘轮计数下降** | 每批验收标准含「裸写数 -N」「二环数 -N」等**可数指标**，不靠「感觉变好了」 |
| **M7** | **边级棘轮** | 棘轮同时监控**二环数**与**新增边集**。B4e / B5-0 / B5a~B5g 是**有意新增依赖**的批次，必须在同一 commit 内更新基线 `edges`（**纯新增**，删除既有边需走显式收紧流程） |
| **M10** | **迁移与合并必须分阶段**（主理人批准，跨批次不变量） | **B4 只做 1:1 替换**（行数不变 ⇒ **可逐行 diff 验证「扣款金额未变」**）；**B6 才做相邻合并**（行数减少 ⇒ 无法逐行 diff）。**理由（产品侧 35/35 扣减类 = 复用型证据支撑）**：B4 的核心承诺是「**收口不改变扣款金额**」，而**逐行 diff 正是这条承诺的唯一便宜证明方式**（复用型 ⇒ 两边读同一个 `pv.<key>` ⇒ diff 里若出现金额变化即为错）。合并提前会让 diff 从「逐行替换」变成「行数减少」⇒ **证明方式失效**，只能退化为「跑测试没红」这种弱证据。⇒ **这不是效率偏好，是「B4 核心承诺可被证明」的前提条件。** |
| **M9** | **mutation 自检的还原纪律**（2025-03 事故后新增） | 注入 mutation 前必须做**文件级备份**（`cp` 到工程外目录，如 `/tmp/`）；还原用 `cp` 回原位。**禁止 `git checkout --` / `git restore`** —— 工作区存在大量未提交改动时，二者会**静默丢弃**这些改动，且 `git diff` 看似"干净"（因为回到 HEAD），**极难察觉**。自检后必须 `git diff --stat` **确认改动量与注入前一致**。⚠️ 事故实例：`turn_engine.gd` 有 258 行未提交改动，被 `git checkout --` 全部丢弃（1530 行 → 1345 行），靠 `/tmp` 备份 `cp` 回原位才恢复（diff 恢复为 258 insertions + 73 deletions = 331 行）。**每批开工前先建干净基线 commit**，这样即使误用 git 命令也有 commit 可回退 |
| **M8** | **CI 必须真的跑全部 20 套** | ⚠️ **实测：`.github/workflows/ci.yml` 只跑 9 套**（`run_tests` / `deep_qa_suite` / `ui_smoke_test` / `deep_ui_e2e` / `audio_suite` / `stage2_anim_test` / `stage3_sim_test` / `p1_regression` / `compile_shaders`），**11 套未覆盖**（`office_layout_test` / `mobile_panels_test` / `acquisition_balance_test` / `rival_economy_test` / `notice_budget_test` / `v37_systems_test` / `v38_iteration_test` / `v400_empire_test` / `v400_map_test` / `v400_product_test` / `grade_distribution_probe`）。且 CI 的断言预算 `perf-baseline.json: min_automated_assertions = 2225`，而本地 20 套合计 **16837** ⇒ **CI 实际只强制约 13% 的回归网**。⇒ **「20 套 16837 断言全程全绿」这个承诺目前只在本地 runner 成立**；若某套在 CI 未覆盖的回归中损坏，合并不会被拦下。**必须把 20 套全部接入 `ci.yml`（列入 M0）**，否则所有批次的「全绿」验收在 CI 侧是空的 |

**批次内顺序（降低「半崩」概率）**：
```
1) 先建新文件（函数体逐字复制，暂不接线）  → import 应仍绿（新文件无 class_name 冲突）
2) 转发体写入（facade 指向新文件）           → import 绿 + 全量测试绿
3) 删旧函数体（facade 取代）                → import 绿 + 全量测试绿
```
**每一步都是独立的绿灯点**，任何一步红了立即 `git revert` 即可，不存在「改了一半无法回退」的中间态。

#### 4.0.1 静态依赖分析的**三类固有陷阱**（2025-03 两次实战踩坑归纳）

> 这三类错误**形态相同、后果相同**：工具/分析「看起来对」，实际漏检或误报，而**外部证据（测试全绿）完全无法暴露它们**。
> 凡是用正则/启发式做依赖分析，**必须用 mutation 自检验证它真的会报**。

| # | 陷阱 | 表现 | 本次实例 | 正确做法 |
|---|---|---|---|---|
| **T-A** | **正则只匹配「限定调用」，漏掉 GDScript 的同类非限定调用** | 同 class 内部调用**不写前缀**（`product_max_life(...)` 而非 `OperationsSim.product_max_life(...)`）。用 `Class\.method` 匹配 ⇒ 内部依赖全部漏检 ⇒ 搬出模块后产生 `新模块 → 旧模块` 的**新环** | B4e 抽取集被低估：**17 → 26**（多出 9 个级联函数）；若按 17 执行，**解环失败** | 依赖闭包必须用**传递闭包不动点迭代**求解；分析「某函数可独立搬出」时，必须同时检查**限定**与**非限定**两种调用 |
| **T-B** | **行号数 ≠ 调用点数** | 同一行可有多个调用（`market_sim.gd:1853` 含 `product_max_life` + `product_obsolete_age`）⇒ 按行号统计会**漏 2 处** | B5-0 规模被低估：**31 → 33**（31 是去重行号数） | 判定口径**统一为「调用点出现次数」**；行号仅用于定位，不用于计数 |
| **T-C** | **`class_name` 的声明位置不是固定的** | GDScript 允许 `extends` 在 `class_name` 之前。守卫用 `^class_name`（**无 `re.M`**）⇒ 只匹配字符串开头 ⇒ 探针文件（`extends RefCounted` + `class_name MutationProbe`）的依赖边**完全没被收集**，守卫却报「通过」 | `check_core_architecture.py` 的 `CLASS_NAME_RE` 漏检探针文件 | 必须用 `^\s*class_name` + `re.M`（**与位置无关**）。⚠️ 当前 core + ui 共 87 个声明**恰好全在第 1 行**，所以旧写法「今天能工作」—— **这正是最危险的形态：潜伏到有人写 `extends` 在前才爆发** |

**配套纪律（三条，适用于本方案全部守卫）**：
1. **守卫必须做 mutation 自检**：注入一条已知违规 → 守卫必须报红 → 还原。**「守卫返回绿」不等于「守卫有效」。**
2. **自检的还原必须用 `cp`（M9）**，且还原后 `git diff --stat` 必须与注入前一致。
3. **依赖闭包用不动点迭代求解**，不靠一次性扫描下结论。

---

### 4.1 批次总表

| 批次 | 内容 | 产出文件数 | 迁移函数数 | 改动调用点数 | 回滚点 |
|---|---|---|---|---|---|
| **B0** | 架构基线 + 5 个守卫 | 5 py + 3 json | 0 | 0 | `git revert B0` |
| **B1** | kernel 切出 `EraCurve` | 1 gd + 1 manifest | 15 | **2**（`data_loader.gd:87`、`game_state.gd:535`） | `revert B1` |
| **B2** | 消除 core 内唯一 preload | 1 gd（改 `operating_review.gd`） | 0 | 0（删 1 行 preload） | `revert B2` |
| **B3** | 现金契约落地（`apply_cash` 等 8 方法 + `LedgerBuckets` + 白名单） | 2 gd + 1 json | 0 | **0** | `revert B3` |
| **B4a** | 现金迁移：turn_engine 11 + rivalry_sim 18 + factory_sim 3 + exec_meeting 1 | 0 | 0 | **33** | `revert B4a` |
| **B4b** | 现金迁移：market_sim 18 + operations_sim 12 + industry_sim 11 + **estate_sim 16** + exec_brief_sim 3 | 0 | 0 | **60** | `revert B4b` |
| **B4c** | 现金迁移：global_trade_sim 26 + npc_event_sim 25 + talent_sim 6 + progression_sim 6 | 0 | 0 | **63** | `revert B4c` |
| **B4d** | 现金迁移：stock_sim 9 + capital_short_sim 8 + domestic_sim_ext 4 + v38_strategy_sim 3 + trade_contracts 2 + silicon_valley_sim 2 + business_stories 2 + quest_sim 1（**`ui/` 已实测 0 处裸写，取消**） | 0 | 0 | **31** | `revert B4d` |
| **B4e** | **定向抽取以解 market↔operations 环**（传递闭包，见 §4.5.3）：抽 `ProductLifecycle`(4, L0) + `ProductCatalog`(**22**, L2) + `EcosystemSynergy`(1, L2) | 3 gd | **27** | **0**（源模块保留一行转发）；另含 **15 处非限定兄弟调用限定化** | `revert B4e` |
| **B5-0** | **market 侧 33 处 `OperationsSim.*` 重定向** → `ProductCatalog.*` / `ProductLifecycle.*`（逐条清单见 §4.1.1） | 0 | 0 | **33**（全部在 `market_sim.gd` 内部，外部零改动） | `revert B5-0` |
| **B5a** | market 拆分：分销域 | 1 | 18 | **0** | `revert B5a` |
| **B5b** | market 拆分：广告域 | 1 | 25 | **0** | `revert B5b` |
| **B5c** | market 拆分：定价域 | 1 | 16 | **0** | `revert B5c` |
| **B5d** | market 拆分：补货域 | 1 | 15 | **0** | `revert B5d` |
| **B5e** | market 拆分：订单域 | 1 | 16 | **0** | `revert B5e` |
| **B5f** | market 拆分：代理域 | 1 | 26 | **0** | `revert B5f` |
| **B5g** | market 拆分：结算域（含 617 行 `settle_monthly_market`） | 1 | 29 | **0** | `revert B5g` |
| **B6a**–**B6h** | estate 拆分：估值 20 / 收购 11 / 租户 14 / 施工 2 / 设施 13 / 融资 14 / 容量 12 / 站点 21 | 8 | 107 | **0** | 各自 revert |
| **B7** | 月结流水线化：`MonthContext` + `MonthPhases`，`advance_month` 534 行 → 阶段表 | 2 | 12 阶段 | **12**（`settle_monthly_*` 调用点） | `revert B7` |
| **B8** | `GameState` 瘦身：241 字段 → 子状态对象；`to_dict`/`from_dict` 668 行 → 分片；清零 R2 的 **11 处**反向依赖 | 1 + N | 241 字段 | 26 处（`game_state.gd` **11 处** + 序列化） | `revert B8` |
| **B6（合并）** | **就地合并 161 处**（§2.5.4a）—— 按模块逐模块一个 commit；**必须在 B4 全部完成之后** | 0 | **161 处**（两行→一行） | **0**（但行数减少，diff 不可逐行验证） | `revert B6-<模块>` |
| **B9** | 守卫转硬门禁 + 兼容层清理（删除 facade 转发或正式承认其为 API 面） | 0 | 转发体 | 676（可选） | `revert B9` |

**总计**：新增文件 **21 gd + 5 py + 3 json**；搬移函数 **145 + 120 + 12 = 277 个**；**现金收口 188 处**（B4a **33** + B4b **60** + B4c **63** + B4d **31** = **187** 处复合赋值；另 1 处 `game_state.gd:1213` 读档赋值走 `set_cash_initial`）。`ui/` 实测 0 处现金裸写，故 B4d 无 ui 部分。

> **B4 分批的修正（2025-03，产品侧核对后）**：上一版 B4a–d 的计数有两处错误 ——
> ① **`estate_sim` 的 16 处被漏掉**（不在任何子批里），已补入 B4b；
> ② **`exec_brief_sim` 3 处被重复计入** B4b 与 B4d，现只保留在 B4b。
> 修正后 **33 + 60 + 63 + 31 = 187**，与「188 处 = 187 复合赋值 + 1 读档赋值」精确对齐。

#### 4.1.1 B5-0 逐条改动清单（market_sim.gd 内 33 处调用点 / 32 个行号）

> **B5-0 是 B5 期间唯一允许改动调用点的批次**（其余 B5 子批保持「纯搬移 + 调用点 0 改动」）。
> 全部改动**只在 `core/market_sim.gd` 内部**，外部（ui / scenes / tests / 其他 core 模块）**零改动**。
> 替换形态统一为：`OperationsSim.<成员>` → `<新模块>.<成员>`（**仅改前缀，函数名与实参一律不动**）。

| # | 行号 | 所属市场域 | 所在函数 | 原调用 | 新调用 |
|---|---|---|---|---|---|
| 1 | 549 | 分销 | `distributor_offers` | `OperationsSim.own_product_competitiveness` | `ProductCatalog.own_product_competitiveness` |
| 2 | 926 | 广告 | `run_product_launch_event` | `OperationsSim.product_piracy_and_defect_drag` | `ProductCatalog.product_piracy_and_defect_drag` |
| 3 | 1188 | 结算 | `step_category_markets` | `OperationsSim.category_lifecycle` | `ProductCatalog.category_lifecycle` |
| 4 | 1256 | 结算 | `category_market_info` | `OperationsSim.category_lifecycle` | `ProductCatalog.category_lifecycle` |
| 5 | 1745 | 结算 | `sync_product_lifecycle_flags` | `OperationsSim.product_max_life` | `ProductLifecycle.product_max_life` |
| 6 | 1749 | 结算 | `sync_product_lifecycle_flags` | `OperationsSim.is_own_product_sunset` | `ProductCatalog.is_own_product_sunset` |
| 7 | 1750 | 结算 | `sync_product_lifecycle_flags` | `OperationsSim.product_obsolete_age` | `ProductLifecycle.product_obsolete_age` |
| 8 | 1833 | 补货 | `bulk_restock_plan` | `OperationsSim.outsource_limits` | `ProductCatalog.outsource_limits` |
| 9 | **1853** | 补货 | `bulk_restock_plan` | `OperationsSim.product_max_life` | `ProductLifecycle.product_max_life` |
| 10 | **1853**（同行第 2 处） | 补货 | `bulk_restock_plan` | `OperationsSim.product_obsolete_age` | `ProductLifecycle.product_obsolete_age` |
| 11 | 1886 | 补货 | `bulk_restock_plan` | `OperationsSim.restock_unit_cost` | `ProductCatalog.restock_unit_cost` |
| 12 | 1938 | 补货 | `_apply_restock_plan` | `OperationsSim.restock_own_product` | `ProductCatalog.restock_own_product` |
| 13 | 1995 | 定价 | `optimize_all_prices` | `OperationsSim.own_product_competitiveness` | `ProductCatalog.own_product_competitiveness` |
| 14 | 2214 | 补货 | `auto_restock_exceptions` | `OperationsSim.rd_open_categories` | `ProductCatalog.rd_open_categories` |
| 15 | 2218 | 补货 | `auto_restock_exceptions` | `OperationsSim.estimate_project_cost` | `ProductCatalog.estimate_project_cost` |
| 16 | 2806 | 定价 | `_market_demand_context` | `OperationsSim.active_product_suites` | `ProductCatalog.active_product_suites` |
| 17 | 2872 | 代理 | `agency_expected_monthly_units` | `OperationsSim.tech_platform_bonuses` | `ProductCatalog.tech_platform_bonuses` |
| 18 | 3332 | 订单 | `tender_bid_preview` | `OperationsSim.own_product_competitiveness` | `ProductCatalog.own_product_competitiveness` |
| 19 | 3462 | 订单 | `order_fulfill_preview` | `OperationsSim.restock_unit_cost` | `ProductCatalog.restock_unit_cost` |
| 20 | 3503 | 订单 | `restock_and_fulfill_order` | `OperationsSim.outsource_limits` | `ProductCatalog.outsource_limits` |
| 21 | 3858 | 结算 | `_has_cliff_harvest_bonus` | `OperationsSim.category_lifecycle` | `ProductCatalog.category_lifecycle` |
| 22 | 3927 | 结算 | `settle_monthly_market` | `OperationsSim.product_base_life` | `ProductLifecycle.product_base_life` |
| 23 | 3928 | 结算 | `settle_monthly_market` | `OperationsSim.product_max_life` | `ProductLifecycle.product_max_life` |
| 24 | 3930 | 结算 | `settle_monthly_market` | `OperationsSim.is_own_product_sunset` | `ProductCatalog.is_own_product_sunset` |
| 25 | 3931 | 结算 | `settle_monthly_market` | `OperationsSim.product_obsolete_age` | `ProductLifecycle.product_obsolete_age` |
| 26 | 3956 | 结算 | `settle_monthly_market` | `OperationsSim.product_piracy_and_defect_drag` | `ProductCatalog.product_piracy_and_defect_drag` |
| 27 | 3970 | 结算 | `settle_monthly_market` | `OperationsSim.category_era_gen` | `ProductLifecycle.category_era_gen` |
| 28 | 3979 | 结算 | `settle_monthly_market` | `OperationsSim.own_product_competitiveness` | `ProductCatalog.own_product_competitiveness` |
| 29 | 3992 | 结算 | `settle_monthly_market` | `OperationsSim.tech_platform_bonuses` | `ProductCatalog.tech_platform_bonuses` |
| 30 | 4283 | 结算 | `settle_monthly_market` | `OperationsSim.salvage_own_product_stock` | `ProductCatalog.salvage_own_product_stock` |
| 31 | 4286 | 结算 | `settle_monthly_market` | `OperationsSim._purge_orders_for_own_product` | `ProductCatalog._purge_orders_for_own_product` |
| 32 | 4512 | 结算 | `_spawn_monthly_orders` | `OperationsSim.product_piracy_and_defect_drag` | `ProductCatalog.product_piracy_and_defect_drag` |
| 33 | 4513 | 结算 | `_spawn_monthly_orders` | `OperationsSim.own_product_competitiveness` | `ProductCatalog.own_product_competitiveness` |

**汇总**：目标模块 `ProductCatalog` **25 处** / `ProductLifecycle` **8 处**；涉及 **17 个** `OperationsSim` 成员；行号 **32 个**（第 1853 行含 2 处）。

#### 4.1.2 反向 7 处重定向清单（`operations_sim.gd` 内）

| # | 行号 | 所在函数 | 原调用 | 新调用 | 说明 |
|---|---|---|---|---|---|
| 1 | 746 | `preview_project_init_progress` | `MarketSim.agency_category_expertise` | `MarketAgency.agency_category_expertise` | 留在 `OperationsSim` |
| 2 | 1681 | `start_project` | `MarketSim.agency_category_expertise` | `MarketAgency.agency_category_expertise` | 留在 `OperationsSim` |
| 3 | 1962 | `project_launch_forecast` | `MarketSim.agency_category_expertise` | `MarketAgency.agency_category_expertise` | 留在 `OperationsSim` |
| 4 | 2836 | `set_own_product_price` | `MarketSim.finish_flash_sale` | `MarketAds.finish_flash_sale` | 留在 `OperationsSim` |
| 5 | 3212 | `own_product_competitiveness` | `MarketSim.ecosystem_synergy_info` | `EcosystemSynergy.ecosystem_synergy_info` | **该函数本身在 B4e 搬入 `ProductCatalog`** |
| 6 | 3265 | `own_product_competitiveness` | `MarketSim.SALES_CHANNELS` | `MarketDistribution.SALES_CHANNELS` | 同上 |
| 7 | 3266 | `own_product_competitiveness` | `MarketSim.best_price_ratio` | `PriceMath.best_price_ratio` | 同上 |

> **注意时序**：第 5–7 处所在函数 `own_product_competitiveness` 在 **B4e** 就随闭包搬入 `ProductCatalog` ⇒ 它的这 3 处调用在 **B4e 批内**即可改掉（不属 B5-0）。
> ⇒ **B5-0 实际只需改第 1–4 处**；其余 3 处由 B4e 顺带完成。**两批的调用点计数：B4e = 4 + 15（非限定兄弟调用限定化）+ 3 = 22 处；B5-0 = 4 处。**
> （仍以「`operations_sim.gd` 内 `MarketSim.` 出现次数 7 → 0」与「`market_sim.gd` 内 `OperationsSim.` 出现次数 33 → 0」作为最终判定口径。）

### 4.2 批次依赖顺序（必须严格遵守）

```
B0 ──► B1 ──► B2 ──► B3 ──► B4a ──► B4b ──► B4c ──► B4d ──► B4e
                                     │
                                     ▼
                    B5-0 → B5a → B5b → B5c → B5d → B5e → B5f → B5g
                                     │
                                     ▼
                    B6a → B6b → B6c → B6d → B6e → B6f → B6g → B6h
                                     │
                                     ▼
                              B7 ──► B8 ──► B9
```

**硬性顺序约束**：
- **B2 必须早于 B5**：消除 `operating_review` 的 preload 债，否则拆 market_sim 时一旦误用 preload 立刻触发 `--import` 解析失败。
- **B3 必须早于 B4**：先有契约，才谈收口。B3 不改任何调用点，可独立验收。
- **B5g（结算域）必须最后**：`settle_monthly_market` 引用了 ads / distribution / pricing / restock 四个域，必须等它们都切完。
- **B6g（estate 融资域）必须晚于 B4**：该域涉及过桥债（`progression_sim.gd:530`）与清算（`estate_sim.gd:2368`），需要 `apply_cash` 事务能力先就位。
- **B7 必须晚于 B5/B6**：月结阶段表要引用新域模块。
- **B8 必须最后**：GameState 瘦身依赖所有域的调用形态已稳定。

### 4.3 各批次验收标准（可数，不含「感觉」）

> **A1（通用前置，适用于每一批）—— CI 侧验证，机器可判**
>
> **「CI 实际跑的套件集合」必须严格等于「本地 runner 的套件集合」。**
>
> 这是 M8 落地后的核心防线：否则「20 套 16837 断言全绿」会退化成**新一轮「全绿幻觉」** —— 本地跑 20 套全绿，但 CI 只跑 9 套，合并门禁是空的。
>
> **机器可判形式（严格区分「门禁」与「报告」两级）**：
>
> | 级别 | 检查项 | 判定 | 当前实测 |
> |---|---|---|---|
> | **门禁**（参与 exit code） | ① `CI_SET == LOCAL_SET`（集合相等，非包含）<br>② `min_automated_assertions >= 本地实测断言数 × 0.9`<br>③ **CI 与本地 runner 的「探针已知失败基线」必须一致** —— **同一份 JSON 文件、两处读它**（`core/_arch/known_probe_failures.json`），不得各写一份 | 任一不满足 ⇒ **exit != 0** | ① 20 == 20，双向差集为空 ✓<br>② 16000 ≥ 15153 ✓<br>③ 已落地（`tools/check_probe_ratchet.py`，本地 runner 与 CI 共用同一脚本实现；3 支强制探针，其中 2 支当前红但已显式登记为「已知经济债务」）✓ |
> | **报告**（**不参与 exit code**） | ④ 各套件断言数与占比表（输出到 CI 日志 / step summary） | **仅输出，不阻断** | `mobile_panels_test` 单独 9477 条 = 总数 16837 的 **56%** |
>
> **⚠️ 报告项为何绝不能升为门禁**：CI 的 `mobile_panels_test` 有平台 flaky 风险（§7 已记）。若把「各套件占比」写成门禁，flaky 一次就会误判为「回归网退化」并阻断合并 —— **用一个不稳定的度量做门禁，会制造比它要防的问题更多的误报**。占比表的价值在于**让人看见结构失衡**（当前 56% 集中于单一套件），而不是把它变成自动阻断条件。
>
> ```
> CI_SET   ← 从 .github/workflows/ci.yml 提取 res://tests/*.gd
> LOCAL_SET ← 从 godot_v2/run_all_tests.ps1 提取 res://tests/*.gd
> 门禁：assert CI_SET == LOCAL_SET
> 门禁：assert CI_SET == LOCAL_SET
> 门禁：assert min_automated_assertions >= 本地实测断言数 × 0.9
> 门禁：assert CI 与本地 runner 读同一份 known_probe_failures.json（不得各写一份）
> 报告：print 各套件断言数与占比（不参与 exit code）
> 报告：print 各套件断言数与占比（不参与 exit code）
> ```
> **当前实测状态（2025-03）：CI_SET 与 LOCAL_SET 已完全一致（各 20 套，差集双向为空）✓，`min_automated_assertions` = 16000（本地实测 16837，余量约 5%）✓**
> **⇒ A1 已满足；本条转为常驻回归守卫，防止后续有人在两处漏改。**

| 批次 | 验收标准 |
|---|---|
| B0 | 5 个新守卫在**未改一行玩法代码**时全绿（基线自洽）；20 套 16837 断言全绿；`--import` 零错误；**三份基线（`baseline_graph.json` + `baseline_values.json` + 字面量基线）同 commit 冻结，且 `baseline_values.json` 的 4 个口径字段（`rng_scan_rule` / `stream_rule` / `field_access_rule` / `adjacency_rule`）在生成时即写死**；**⚠️ 同一个 commit 必须同时更新 `SOURCE_MANIFEST.json`** —— 否则 `update_source_manifest.py --check` 会因基线 commit 本身变红 |
| B1 | `EstateSim.era_ops_mult` 等 13 个转发可用，**109 处调用点零改动**；`EraCurve` 零出边（R1）；`data_loader ↔ estate_sim` 二环消除（66 → 65）；断言全绿 |
| B2 | core 内 `preload` 计数 1 → **0**；`operating_review` 获得 `class_name`；断言全绿 |
| B3 | 8 个新方法就位；新增针对 `reserve/commit/rollback` 与 `defer/commit/discard` 的测试断言（**断言数只增不减**）；`apply_cash` 在 `bucket=""` 且 `reason` 未登记时**抛错**（防御式）；断言全绿 |
| B4a–d | 每子批：裸写计数下降对应数量（**33 / 60 / 63 / 31**）；`check_write_discipline.py` 绿；**账桶 20 桶的月度合计与基线逐桶相等**（由新增对比测试保证）；**A7：`new_month_ledger()` 返回的桶数恒为 17**（防止「顺手把 ma_* 补进返回值」造成存档结构静默变更）；断言全绿 |
| B4e | 新增 3 个 `class_name` 唯一；`ProductLifecycle` 零 core 出边（L0，4 个纯函数零 `state` 引用）；**27 个被抽函数体逐字不变**（`git diff` 逐函数比对 + `check_numeric_drift.py` 绿）；**15 处非限定兄弟调用限定化**（§4.5.4 逐条清单）；`OperationsSim` 保留 26 个一行转发；**`operations_sim.gd` 内 `OperationsSim.` 引用归零**；`ProductCatalog` 对 `OperationsSim` 的引用 = **0**（无环验证）；断言全绿 |
| B5-0 | **§4.1.1 清单 33 处逐条改完**（`market_sim.gd` 内 `OperationsSim.` 出现次数 33 → **0**）；`operations_sim.gd` 内 `MarketSim.` 出现次数 7 → **0**（其中 3 处随 B4e 完成，4 处本批完成）；**二环对数 59 → 58**（market↔operations 这一对消除）；外部调用点 0 改动；断言全绿 |
| B5a–g | 每子批：新文件 `class_name` 唯一；转发体纯净度绿；`market_sim.gd` 行数按批次递减（4589 → 约 350）；**调用点 0 改动**；断言全绿 |
| B6a–h | 同上（`estate_sim.gd` 2622 → 约 250） |
| B7 | `advance_month` ≤ 60 行；**三条独立断言（均不依赖 `check_numeric_drift.py`）**：<br>① **阶段顺序断言** —— `MonthPhases.PHASES` 与旧 `advance_month` 调用序**逐项一致**；<br>② **RNG 流指纹断言** —— **11 条经济随机流**的**消费序列指纹**逐项一致（实现规格见 §4.3.1）；<br>③ **种子断言** —— 11 条流的种子公式与基线**逐字一致**（双保险：字面量守卫已覆盖，此处再显式断言一次）。<br>**理由**：字面量集合守卫抓不到「集合不变、序变了」，**只有显式的顺序/流指纹断言能抓**；**`last_turn_breakdown` 键集与基线逐字完全一致——不允许新增/改名/删除任何键**（裁决 Q2）；断言全绿 |

#### 4.3.1 RNG 流指纹断言的实现规格（B7 ②）

> **设计来源**：产品侧 `PREVIEW_EXECUTE_CONSISTENCY_SPEC.md` §2.2.1（2025-03）。架构侧已独立复核并修正其流数。

**先分清三层，各归各的守卫**：

| 层 | 被改的东西 | 字面量变了吗 | 谁抓 | 需要独立断言吗 |
|---|---|---|---|---|
| **种子常数层** | 11 条种子公式里的常数（7919 / 17 / 1997 / 37 / 4099 / 6131 / 29 / 3571 / 97 / 313 / 77 / 131 / 4999 / 4242 / 198401 / 909 …） | ✅ **变了** | ✅ **`check_numeric_drift.py` 已覆盖** | ❌ 不需要（双保险除外） |
| **消费顺序层** | 同一条流内部两次 `randf()` 互换 | ❌ 没变（集合同、序不同） | ❌ 字面量守卫抓不到 | ✅ **需要** |
| **流归属层** | 某次消费从 A 流换成 B 流 | ❌ 没变 | ❌ 字面量守卫抓不到 | ✅ **需要** |

**经济随机流拓扑（实测，11 条 —— 产品侧记为 12，其第 5 行与第 12 行是同一 site `market_sim.gd:3380`）**：

| # | 位置 | 种子公式 |
|---|---|---|
| 1 | `turn_engine.gd:555`（`advance_month` 主流） | `state.rng_seed + state.turn_index * 7919 + 17` |
| 2 | `turn_engine.gd:182`（开局） | `seed_val + 909` |
| 3 | `market_sim.gd:920` | `state.rng_seed + state.turn_index * 1997 + prod_id * 37` |
| 4 | `market_sim.gd:992` | `state.rng_seed + state.turn_index * 4099` |
| 5 | `market_sim.gd:3380`（**仅当传入 `rng == null` 时才新建并播种**，`market_sim.gd:3382`） | `state.rng_seed + state.turn_index * 131 + order_id * 37` |
| 6 | `industry_sim.gd:399` | `state.rng_seed + state.turn_index * 6131 + 29` |
| 7 | `operations_sim.gd:1886` | `state.rng_seed + state.turn_index * 3571 + proj_id * 97` |
| 8 | `v38_strategy_sim.gd:523` | `state.rng_seed + state.turn_index * 313 + 77` |
| 9 | `npc_event_sim.gd:748` | `state.rng_seed + state.turn_index * 7919 + state.next_generic_talent_id * 131 + refresh_seq * 4999` |
| 10 | `rival_ai_sim.gd:258` | `state.rng_seed + 198401` |
| 11 | `stock_sim.gd:12` | `state.rng_seed + 4242` |

> ✅ **11 条全部由 `state.rng_seed` 派生 ⇒ 确定性**；全 core **无 `randomize()`**（唯一的 `randomize()` 在 `audio_synth.gd:259`，仅影响音效变化，不进游戏状态）。
> `audio_synth` 的另 2 处种子为 `hash()` 派生（`:931`、`:1232`），同样非经济 ⇒ **不纳入本断言**。

**实现规格（成本比「全工程扫 `randf()`」低一个量级）**：
1. **按流分组**，共 11 条（流的边界由**种子公式**决定 —— 有限且可枚举）；
2. 在每条流的**随机消费点**旁记录「消费序号 + 消费点标识」：
   ```gdscript
   # 伪代码（在每个 randf/randi/randi_range 调用点旁）
   rng_seq[stream_id].append("randf_range@<file>:<line>#<该行内第几次出现>")
   ```
   **⚠️ 标识必须是「文件 + 行号 + 该行内出现序号」三段**，只记函数名或只记行号都不够：
   - **只记函数名**：同一流有多个 `rng.randf_range` 调用点（实测 `market_sim.gd` 内 **13 个** `rng.*` 消费点，其中 **11 个是 `randf_range`**）⇒ 无法区分次序；
   - **只记「文件:行号」**：`market_sim.gd:1204` **一行内有 2 个调用**（`rng.randf_range(...) if is_legacy_hw else rng.randf_range(...)`）⇒ 同一标识出现两次仍无法区分。
   ⇒ **三段式是唯一能无歧义还原消费序列的格式**（产品侧建议「文件+行号」+ 架构侧实测补充「出现序号」）。

   **⚠️ `#N` 必须锚定在【行内】，不得跨行累加**（产品侧建议，架构侧采纳）：
   - 若 `#N` 是「该**文件**内第 N 个消费点」，则**任何一行的增删调用会让其后所有行的 `#N` 整体偏移** ⇒ **整份指纹全部失配**（噪音淹没真实信号）；
   - 若 `#N` 是「该**行**内第 N 个 `rng.*` 调用」，则**单行增删只影响该行的指纹**，其余行不受影响 ⇒ 失配范围 = 真实变更范围。
   ⇒ 语义：`"randf_range@market_sim.gd:1204#2"` = `market_sim.gd` 第 1204 行内第 2 个 `rng.*` 消费调用。
3. **断言**：固定种子 + 固定状态下，`rng_seq[stream_id]` 的**内容数组**与基线**逐项一致**：
   - 消费顺序变 ⇒ 数组顺序变 ⇒ 红
   - 消费点增删 ⇒ 数组长度/内容变 ⇒ 红
   - 流归属变 ⇒ 数组归属的 key 变 ⇒ 红
4. **指纹总量估计 40–70 项**（11 条流，平均每流 2–6 个消费点）。

**基线文件的口径元数据（与 `baseline_graph.json` 的 `edge_rule` 同纪律）**：
RNG 指纹的「消费点标识」依赖**扫描口径**（怎么找 `rng.*` 调用点、怎么界定「一条流」）。若将来口径变了而基线没记录，守卫会**静默重算基线并放行** —— 这正是 `check_core_architecture.py` 的 `edge_rule` 已经防过一次的坑。
⇒ `core/_arch/baseline_values.json` **必须包含**：
```json
{
  "rng_scan_rule": "描述：如何枚举 rng.* 消费点、是否剥离注释与字符串、#N 如何锚定",
  "stream_rule":   "描述：如何界定一条流（按种子公式）、条件播种点（market_sim.gd:3380）如何归属",
  "golden_values": { "<func>": { "<key>": <value> } },
  "rng_streams":   { "<stream_id>": ["randf_range@market_sim.gd:1204#2", "..."] }
}
```
守卫启动时断言 `baseline.rng_scan_rule == GUARD_RNG_SCAN_RULE` 且 `baseline.stream_rule == GUARD_STREAM_RULE`，**不一致直接报错退出，不得静默重算基线**。

**为什么必须覆盖全部 11 条，而不是只覆盖 `advance_month` 作用域**：
第 3–11 条流直接决定**订单生成、履约掷点、标准战、项目结算、战略选择、人才刷新、开局友商、股市初始化、订单兜底**的结果。
若只守 `advance_month` 的主流，其余 10 条流的消费顺序变化会**完全逃过检测** ⇒ **这是一个真实的防护缺口**。
| **A18** | **RNG 流拓扑守恒（基线 11 条）** —— core 内经济随机创建点数、种子公式、每条的流归属，**与 §4.3.1 基线逐项一致**；新增/删除/改写任一条流 ⇒ 失败。（产品侧 `PREVIEW_EXECUTE_CONSISTENCY_SPEC.md` 已列 A18） | **门禁**（参与 exit code） |
| B8 | `GameState` 字段数下降且 `to_dict`/`from_dict` 往返测试全绿（**新读旧档 + 旧读新档双向**）；**`MIN_SAVE_VERSION` 保持 3，`SAVE_VERSION=3` 的旧档必须仍可读**（裁决 Q1，新增 `from_dict` 迁移分支）；R2 违规 9 → 0；断言全绿 |
| B9 | 守卫接入 `godot_v2/run_all_tests.ps1`，**非零即阻断合并**；**facade 转发体数量单调不增 + 全部通过纯净度校验**（裁决 Q5：正式登记为 API 面，**不要求清零**）；转发体在 `arch_manifest.json` 中登记为「正式 API 面」 |


### 4.4 风险函数分层（回应「哪些零风险 / 哪些需先加接口 / 哪些必须留到最后」）

| 层级 | 定义 | 函数 | 处置 |
|---|---|---|---|
| **T0 零风险** | 纯函数，零 `state` 读写 | `era_*` 13 个 + `macro_cycle_info`(168) + `category_anchor_price`(155) + `price_demand_factor`(147) + `best_price_ratio`(164) + `market_reference_price`(178) + `category_reach_ratio`(186) + `_clean_batch_qty`(255) + `seasonal_demand_info`(1033) + `_lerp_year_curve`(71) + `effective_upgrade_base_cap`(54) | **直接切出**，B1 完成 |
| **T1 低风险** | 只读 `state`，不改任何集合字段；迁出后读取顺序与 RNG 消费顺序不变 | market 定价域 16 个；estate 估值域 20 个；站点域 21 个 | 直接切出（B5c / B6b / B6h） |
| **T2 中风险** | 读写 `state` 的业务字段但不写 `cash`；需确认数组/Dictionary 的别名语义（`_dup_dict` / `duplicate(true)`） | 代理 26 / 分销 18 / 广告 25 / 补货 15 / 订单 16 / 租户 14 / 设施 13 / 容量 12 / 收购 11 / 施工 2 | 直接切出，但**每批必做别名语义核查**（GDScript 的 Dictionary/Array 是引用语义，跨文件传递时更易触发共享可变状态） |
| **T2b 收口但不拆** | 只做**现金写点收口**，**函数体不拆**。典型：`npc_event_sim.gd` 的 **25 处复合赋值**归在 **B4c**（该文件 38 函数 / 2832 行 / `apply_npc_choice()` 579 行） | B4c 收口这 25 处 ⇒ 走 `apply_cash`；**`npc_event_sim` 的结构拆分不在本轮范围**（§8 Q7）。**实现者注意：不要把「25 处收口」误读成「要拆这个文件」** |
| **T3 高风险** | 写 `cash` / 写 `state` 集合字段 / 参与月结顺序 | 结算域 29（含 617 行 `settle_monthly_market`）、estate 融资 14、`advance_month`(534 行)、`to_dict`/`from_dict`(668 行)、`ProductCatalog` 的 3 个读写函数（`restock_own_product` / `salvage_own_product_stock` / `_purge_orders_for_own_product`） | **必须留到最后**；且需先有接口契约（B3 现金契约、B7 月结契约）。`ProductCatalog` 的 3 个读写函数在 B4e 中抽取时需特别核对别名语义 |

---

### 4.4.1 B8 代理方案：代理税的**绝对成本**、每帧路径实测与 L0 派生判据（2025-03 架构侧复核 data-engineer 方案）

> **背景**：B8 用 Godot 4.3 的 `Object._get`/`_set` 代理，把 241 字段下沉到子状态对象，**6644 个访问点零改动**（机制已由架构侧独立实测验证，见交付物）。

#### ① 架构侧更正自己此前的框架：「12× 必须分层」是错的表述

架构侧此前反复以「代理有 ~12× 开销，必须分层」作为论据。**这个框架不准确** —— data-engineer 的绝对成本换算更正确：

| 口径 | 实测 |
|---|---|
| 单次被代理访问的额外成本 | **+448 ns**（38.7 ns → 486.2 ns） |
| 倍率 | **不稳定**（同一实现架构侧测 12.6×、产品侧测 6.2×、DE 测 12.6×）⇒ **倍率随基准分母漂移，一律不作判据** |

⇒ **性能从来不是分层的约束**。分层的真实理由是**架构性的**：
1. **让「哪些字段是热的」成为显式契约**（写进 manifest，可被 TC-D12② 断言），而不是隐性的性能担忧；
2. **让「字段位置」与「存档格式」解耦**（口径-3 要求的存档键集零变更）。

#### ② 每帧路径实测：state 访问 = **0 处** ⇒ 每帧代理税恒为 0

**实测**（`scenes/main.gd` 222 处 state 访问的函数分布）：

| 函数 | 访问数 | 触发方式 |
|---|---|---|
| `_sync_all_views` | 43 | 面板同步（事件） |
| `_on_advance_quarter` / `_on_advance_month` | 17 / 16 | 回合推进 |
| `_refresh_dock_labels` / `_refresh_autopilot_ui` / `_refresh_guide_card` / `_refresh_map_filter_bar` | 15 / 13 / 11 / 5 | UI 刷新（事件） |
| `_layout_safe_area` / `_check_major_celebrations` / 其余 | 6 / 12 / … | 布局/事件 |
| **`_process` / `_draw` / `_physics_process` / `_input` / `_unhandled_input`** | **0** | — |

⇒ **每帧回调里的 state 访问 = 0 处** ⇒ **每帧代理税恒为 0，与 L0 如何划分无关** ⇒「让热路径开销可证明为 0」这个目标**已经达成**。

**各路径静态访问点分布（实测）**：`core/` 6093 · `ui/` 826（43 文件）· `scenes/` 407（7 文件）· `tests/` 2263。
⇒ `ui/` + `scenes/` 合计 **1233 处**，但**全部是事件触发**（面板打开 / 回合推进 / UI 刷新）⇒ 每次约 **0.55 ms**（1233 × 448 ns），**不是每帧**。

#### ③ L0 派生判据（采纳 data-engineer 的强化，并补一条）

DE 的判据：**标量型字段 且（全局访问数 ≥ 60 或 在 `advance_month` 体内被访问 ≥ 2 次）∪ 热路径容器** ⇒ **L0 = 21 个字段**（频次驱动）。
⇒ **2025-03 修正为 28**（**21 频次驱动 + 7 风险例外**）—— 风险例外来自「**meta 兜底路径**」：产品侧实测 `state.*_meta(` 有 **11 处**，且 **11/11 全部落在 6 个 meta 兜底助手内**（`industry_sim.gd:275-294` 的 `_get_int`/`_set_int` 等），**助手外 0 处** ⇒ 这 11 处涉及的字段若走代理即落入 meta 旁路 ⇒ **必须留 L0**。L0 = 28 ⇒ 顶层 241 → **44** ≤ 80 ✅。
⇒ **⇒ 由此新增 G6″（meta 旁路守卫）**，见 ⑥ 表。

**架构侧补充一条判据**（比 profiler 更可复现，且直接对应唯一的真实暴露面）：
> **UI 事件路径访问的字段必须 ⊆ L0**（或被确认低频）。
> 因为 **UI 是唯一可能付代理税的地方**（`core/` 内部访问发生在回合推进时，频率极低）。

⇒ **DG-6（⚠️ 经实测修正为 DG-6a / DG-6b 两条）**：
> **架构侧原提案「UI 访问字段 ⊆ L0」按字面执行会架空 A12a** —— 实测 `ui/`+`scenes/` 访问的**已知字段 120 个**，其中 **106 个不在 L0**（Top 6：`staff`197 · `own_products`170 · `owned_sites`111 · `agencies`105 · `active_projects`104 · `pending_npc_event`62）。
> ⇒ 若强推「⊆ L0」，L0 会被撑到 ~120 个字段 ⇒ **直接违反 A12a（≤80）** —— **守卫与验收指标互相拆台**。
> ⇒ **修正为两条**：
> | # | 判定 | 目的 |
> |---|---|---|
> | **DG-6a** | UI 访问字段 ⊆ **L0 ∪ `UI_EXEMPT`**（豁免清单进基线 JSON） | 每个 UI 访问字段都有**明确归属**（走扁平快路 或 被显式承认） |
> | **DG-6b** | UI 事件路径代理税 ≤ **1.0 ms**（实测 0.552 ms，45% 余量） | 守住 UI 侧真实暴露面的开销上界 |
>
> **⇒ 教训（已写进 §4.0.1 的陷阱表）**：**提出约束时必须先验证它不会与既有验收指标冲突** ——「⊆ L0」这个【归属约束】被我写成了【成员约束】，语义不同 ⇒ 后果是 A12a 被架空。
>
> **⇒ 另有 DG-7（比 DG-6b 更直接）**：
> **DG-7 · 每帧回调 `state` 访问 == 0** —— `scenes/main.gd` 的 `_process`/`_draw`/`_physics_process`/`_input`/`_unhandled_input` 函数体内 `state.*` 访问数 **== 0**（实测当前 = 0）。
> **这是「每帧代理税恒为 0」的唯一保证** —— 零维护成本、零误报，且直接守住已被实测确认为真的前提。

#### ④ 对 Q9「L0 是否要用运行期 profiler 定稿」的答复

**答复：不需要跑 43 年通关 profiler。** 理由见 ②：每帧路径 state 访问为 0 ⇒ 每帧税恒为 0 ⇒ **L0 划分不影响每帧性能**，而回合路径的税（0.073 ms/月结）相对渲染探针（24,264 ms / 206 帧 ≈ 118 ms/帧）低三个数量级。
⇒ **静态派生（DE 的判据 + 本节的 UI 字段判据）已足够**，且**可复现、可断言**（比 profiler 更适合做长期契约）。

#### ⑤ 代理层的**三种失效模式**（DE 实测后修正 —— 原「半下沉比同名遮蔽更隐蔽」的表述不准确）

某个 L1 字段**既没进 L0、也没进代理登记表** ⇒ 落到 `_get`/`_set` 兜底分支。**DE 实测发现读写表现不对称**：

| 失效模式 | 读路径 | 写路径 |
|---|---|---|
| **同名遮蔽**（真实 var 优先，架构侧实测：写根本没进 `_sub`） | 读到**真值**，**完全不报错** ⇒ **隐蔽** | 写进真 var ⇒ 结果对，但**代理层被完全绕过** |
| **半下沉**（既不在 L0、也不在登记表） | `SCRIPT ERROR: Invalid access to property or key` ⇒ **响亮失败**（**不隐蔽**） | **静默成功**（写进去的值取不到）⇒ **唯一不响亮的失效模式** |

⇒ **修正后的守卫定位**：
- **同名遮蔽** ⇒ 由 **TC-D12②「顶层 var == L0 ∪ {16 个子对象引用}（不多不少）」** 抓住（多一个 = 遮蔽）✓ —— **这个写法比架构侧原先提议的 G6 更强**（G6 管访问点侧，TC-D12 管字段侧，两者互补）；
- **半下沉的读** ⇒ 运行时自己炸，测试当场可见 ⇒ **不需要专门守卫**；
- **半下沉的写**（`state.set("x", v)` / `state["x"] = v` 等**按名写**，**不经过 `_set` 的返回值检查**）⇒ **静默成功** ⇒ **必须专门守卫** ⇒ **G6′（动态按名写路径守卫）+ TC-D19，优先级高于 G6**。

⇒ **架构侧更正**：原表述「半下沉比同名遮蔽更隐蔽」与「两者都是静默失效」**均不准确** —— 准确表述是**读路径都响亮（或读到真值），只有按名写路径静默**。

#### ⑥ B8 守卫清单（架构侧汇总口径，共 **21 条**）

> 与 data-engineer 规格 §12.1 同步。**计数口径：按「条目」计**（DG-8a~f 各算一条），否则覆盖面会被低估。

| 类别 | # | 条目 | 守什么 |
|---|---|---|---|
| **diff 守卫** | DG-1 | 现金写点零触碰（B4 期间允许下降但不允许新形态；B4 之后恒定） | `state.cash` 写入上下文在 B8 diff 中为零 |
| | DG-2 | 批量互斥 | 批量改动不得跨批 |
| | DG-3 | 写入方不扩大 | 重构中不得新增写入点 |
| | DG-4 | 动态访问集合不变 | 13 个动态访问字段集合稳定 |
| | DG-5 | 桶名口径固化 | 桶名提取必须求值条件表达式（真实 20 个桶） |
| | DG-6a | UI 访问字段 ⊆ L0 ∪ `UI_EXEMPT` | 每个 UI 字段都有明确归属 |
| | DG-6b | UI 事件路径代理税 ≤ 1.0 ms | 守住 UI 侧暴露面上界（实测 0.552 ms） |
| | DG-7 | **每帧回调 `state` 访问 == 0** | **「每帧税恒为 0」的唯一保证**（前提守卫，优先级 > DG-6b） |
| **基线守卫** | G1 | 组归属不漂移 | 241 字段的 16 组分组稳定 |
| | G2 | 写入方不扩大（语义级集合） | 与 DG-3 互补：模块集合而非行号 |
| | G3 | 动态访问集合不变 | P1/P2 契约适用对象 |
| | G4 | 存档键集零变更 | `to_dict()` 键集 == 241，`in_save` 分布不变 |
| | G5 | 裁决不被绕过 | 下沉是「位置变更」而非「语义变更」 |
| | G6 | 代理键完备性 | core 内 `state.<name>` 访问点 ⊆ L0 ∪ L1_PROXY |
| | **G6′** | **动态按名写路径守卫** | `state.set("x",v)` / `state["x"]=v` 不经 `_set` 返回值检查 ⇒ **代理层唯一静默失败路径**（优先级 > G6） |
| | **G6″** | **meta 旁路守卫** | `state.*_meta(` 实测 **11 处**，**11/11 全在 6 个 meta 兜底助手内、助手外 0** ⇒ 走这些路径的字段若下沉即落入 meta 旁路 ⇒ **硬门禁**（这些字段必须留 L0） |
| **默认值守卫** | DG-8a | 单一默认值来源 `GameState.DEFAULTS` | 三路默认值同源 |
| | DG-8b | 迁移分支不得出现字面量默认值 | — |
| | DG-8c | 新增字段只改 `DEFAULTS` 一处 | — |
| | DG-8d | 两路径默认值逐键相等（兜底断言） | — |
| | **DG-8e** | **`var` 默认值取自 `DEFAULTS`** | 覆盖第三路（全新开局）；**标量可直接引用，集合必须 `.duplicate()`** |
| | **DG-8f** | **集合字段不得直接引用 `DEFAULTS`** | GDScript 4.3 的 const 嵌套集合**只读** ⇒ 直接引用会让字段永久只读 ⇒ 写操作运行时崩溃 |

#### 4.4.2 B8 默认值的三源统一（DG-8 的完整形态）与两个「非对称」口径的区分

##### ① 「非对称」有两个口径，**不可混读**（data-engineer 纠正后确认）

| 口径 | 含义 | 数量 | 夹具依赖 |
|---|---|---|---|
| **A. 字段级静态不匹配** | `var` 默认值 ≠ `from_dict` 默认值的**字段个数** | **11 → 10**（`ipo_month` 已修） | **无**（纯静态比对） |
| **B. 往返值差异** | 在**规范夹具**下，`from_dict(to_dict(st))` 与 `st` **值不同**的字段数 | **7 → 6**（同一夹具） | **有**（换夹具数字会变） |

⇒ **A ⊇ B**（静态不匹配是潜在来源，往返差异是实际观测到的子集）。**两个数字都不是错的，但必须声明口径** —— data-engineer 先前报的「7 → 3」是**拿两个不同夹具比**（7 用中局状态夹具、3 用空状态夹具），不可比，**已更正为同一夹具下的 7 → 6**。
⇒ **规范夹具已固定**（cash/debt/reputation/year/month + owned_sites + staff + history + month_ledger），并加注：**对比任何非对称数字时必须声明所用夹具**。

##### ② ⚠️ DG-8 还差一条：**第三个默认值来源**

DG-8a/b/c/d 统一的是 **`from_dict` 与 `_migrate_v4_to_v5`** 两路。但**第三路仍在**：
| 路径 | 默认值来源 | 状态 |
|---|---|---|
| ① 全新开局 `new()` | `var x: T = <字面量>` | **DG-8 未覆盖** |
| ② 读普通存档 `from_dict` | `d.get(key, <默认值>)` | DG-8a/b 已覆盖 |
| ③ 读旧档迁移 `_migrate_v4_to_v5` | 迁移分支内取值 | DG-8a/b 已覆盖 |

⇒ **若 ① 与 ② 仍各用字面量，则「全新开局」与「读一份缺该键的存档」仍会分叉** —— **这是与 DG-8 同源、但 DG-8 未覆盖的第三处**。

**⇒ 补 DG-8e**：
> **DG-8e · `var` 默认值也必须来自 `DEFAULTS`**
> `var x: T = DEFAULTS["x"]`，使 **① / ② / ③ 三路共用同一个默认值来源**。

**⇒ 标量场景已实测可行**（Godot 4.3 stable，最小工程验证）：
```gdscript
const DEFAULTS := {"cash": 100000, "ipo_month": 1}
var cash: int = DEFAULTS["cash"]          # ← 全新开局走 DEFAULTS
static func from_dict(d: Dictionary) -> DefProbe:
    s.cash = int(d.get("cash", DEFAULTS["cash"]))   # ← 读档走 DEFAULTS
```
实测输出：`new() cash=100000` / `from_dict({}) cash=100000` / **`fresh vs empty-dict 一致? true`** ✓

##### ②-A ⚠️ **⚠️ 集合场景不可直接引用 —— 架构侧原提案的一处实测遗漏**

**GDScript 4.3 中，`const` 字典的嵌套集合是【只读】的**（实测）：
```gdscript
const DEFAULTS := {"items": [], "meta": {"k": 1}}
var items_direct: Array = DEFAULTS["items"]
# => ERROR: Array is in read-only state.          （a.items_direct.append("X") 直接报错）
# => SCRIPT ERROR: Invalid assignment on read-only value (on base: 'Dictionary').  （a.meta["k"]=99 报错）
var items_copy: Array = DEFAULTS["items"].duplicate()
# => 可写 ✓ 跨实例隔离 ✓（a/b 两实例互不影响）
```
⇒ **若把 DG-8e 无差别套到全部 241 个字段，98 个集合字段会全部变成只读** ⇒ `state.owned_sites.append(...)` 之类调用**立即失败**。
⇒ **失败模式随写法而异，但【两种都是响亮失败】，故规范不应断言具体形态**：
| 观测 | 形态 | 结果 |
|---|---|---|
| 架构侧实测 | `var a: Array = DEFAULTS["items"]`（const 在前） | **编译通过**，运行时报 `ERROR: Array is in read-only state.` |
| DE 实测 | 另一形态 | **编译期** `Parse Error: Identifier "..." not declared in the current scope.` |
⇒ **两种形态都被编译器/运行时当场拦下，绝不会静默污染数据** ⇒ 结论一致：**禁止直接引用**（DG-8f 拦截）。

⇒ **DG-8e 的正确形态（按类型分治）**：

| 字段类型 | 数量 | 允许写法 |
|---|---|---|
| **标量**（int/float/bool/String） | **143** | `var x: T = DEFAULTS["x"]` ✓（实测三路一致） |
| **集合**（Array/Dictionary），默认空 | **95** | **保持 `= []` / `= {}` 字面量** —— 本就正确，**不需要 DEFAULTS 条目** |
| **集合**，默认非空 | **3**（`office_facilities`、`executives`、及 `empire` 实为空） | `var x: T = DEFAULTS["k"].duplicate()`；**含嵌套集合时用 `.duplicate(true)`**（深拷贝），否则副本内部仍共享只读子字典 |

⇒ **实际需要改动的只有 42 个非平凡标量字段 + 3 个非空集合字段**，而非 241 个。**这大幅降低了 DG-8e 的改动面。**

⇒ **配套守卫**：
> **DG-8f · 集合字段不得直接引用 `DEFAULTS`**
> 扫描 `var x: Array|Dictionary = DEFAULTS["k"]`（**无 `.duplicate()`**）⇒ 违规。
> 理由：GDScript 4.3 的 const 嵌套集合是只读的，直接引用会让该字段**永久只读**，后续任何写操作运行时崩溃。

##### ③ 这如何回答 Q15（6 处「有意的规范化」如何处置）

**⇒ 先分类**：10 处静态不匹配应拆成两类 ——
- **偶然型**（无特殊处理，只是两处各写了一份字面量）⇒ **由 DG-8e 结构上消除**（不再需要逐个修）；
- **有意型**（from_dict 刻意偏离 var 默认，如创始人回填、`debt_cycle_peak = maxi(debt, …)`、账桶固定打底 + 动态桶保留、`history` 补日期）⇒ **进契约白名单**。

**⇒ 白名单每条必须写【后置不变量】，而不是「有意」二字**：
> 例：`founder_name` ⇒ **「键缺失时，迁移后 `founder_name` 必等于 `protagonist_id` 对应的默认创始人姓名」**；
> 例：`debt_cycle_peak` ⇒ **「键缺失时，迁移后 `debt_cycle_peak >= st.debt`」**。
> ⇒ 有了后置不变量，白名单**可被断言**（而非只能被信任）；否则白名单会退化为「笼统放行」。

##### ④ DG-1 形态三元组（已采纳 data-engineer 的细化）

**形态 = (左侧表达式形态, 所在模块, 后续账桶名)**。
**桶名为何必需**：§2.5.6 的平行桶约定意味着**同一个 `state.cash` 写点可能对应不同的 `record_ledger` 桶**（`market_sim.gd:3306` → `own_sw_order_rev` vs `:3310` → `sales_revenue`）⇒ 不含桶名的二元组无法区分这两种形态。

### 4.5 market ↔ operations 环的解环设计（回答「operations_sim 是否必须与 B5 同批」）

**结论：`operations_sim`（101 函数）不需要全量拆分，但必须引入一次「定向抽取」（**27 个函数**）并与 B5 在同一批次窗口内完成。**

> ⚠️ **本节已按 2025-03 的二次实测修订。** 初版（基于「17 个成员零内部回指」）的结论**不完整** —— 那次分析只检查了 `OperationsSim.`-**限定**调用，**漏掉了同类的非限定兄弟调用**（`product_max_life(...)` 而非 `OperationsSim.product_max_life(...)`）。补算后：**必须同搬的是 26 个，不是 17 个**；多出的 9 个会形成新的 `ProductCatalog ↔ OperationsSim` 环。详见 §4.5.3。

#### 4.5.1 环的两条边

| 边 | 数量 | 内容 |
|---|---|---|
| **market → operations** | **33 处调用点 / 32 个不同行号 / 17 个不同成员** | market 需要 operations 的产品生命周期 / 研发成本 / 代工限额 / 补货成本 / 技术平台加成 / 产品套装 |
| **operations → market** | **7 处调用点 / 5 个不同能力** | `agency_category_expertise`(×3)、`finish_flash_sale`、`ecosystem_synergy_info`、`SALES_CHANNELS`、`best_price_ratio` |

**33 处按 market 的 7 个域分布**：结算域 **18**（54%）、补货域 **7**、订单域 3、定价域 2、分销域 1、广告域 1、代理域 1。
> 修正记录：初版报告的「31 处 / 结算域 15 处」有误 —— 31 是**去重后的行号数**（第 1853 行含 2 个调用），且结算域行号实为 18 个。**B5-0 的正确数字是 33 处调用点、32 个行号。**

#### 4.5.2 operations 需要的 5 个能力，全部「零外部依赖」⇒ 归属明确

| 能力 | market_sim 位置 | 外部依赖 | 读 state | 外部调用方 | **新归属** |
|---|---|---|---|---|---|
| `ecosystem_synergy_info` | `:1554` | **无** | 是 | 仅 `operations_sim:3212` | **独立 `EcosystemSynergy`（L2）** ← 必须独立，见 §4.5.5 |
| `agency_category_expertise` | `:1103` | **无** | 是 | 仅 `operations_sim` ×3 | `MarketAgency`（代理域） |
| `finish_flash_sale` | `:1599` | **无** | 否 | 仅 `operations_sim:2836` | `MarketAds`（广告域） |
| `best_price_ratio` | `:164` | **无** | 否 | 仅 `market_sim:195` | `PriceMath`（L0 纯函数） |
| `SALES_CHANNELS`（const `:23`） | `:23` | **无** | — | 仅 `operations_sim:3265` | `MarketDistribution`（渠道常量） |

#### 4.5.3 ⚠️ 抽取集必须取**传递闭包**（26 个，不是 17 个）

**原理**：`operations_sim` 内部的同类函数调用是**非限定**的（`product_max_life(...)`），搬出后必须限定化。
若被搬走的函数调用了**留在 `OperationsSim` 的**兄弟函数，就会产生 `ProductCatalog → OperationsSim` 边；而 `OperationsSim` 侧同时有指向 `ProductCatalog` 的转发 ⇒ **新环**。

**不动点迭代结果（4 轮收敛）**：

| 轮次 | 新加入的函数 | 被谁需要 |
|---|---|---|
| 1 | `predecessor_preview` | `estimate_project_cost` |
| 1 | `protection_tier_info` | `product_piracy_and_defect_drag` |
| 1 | `available_categories` | `rd_open_categories` |
| 1 | `active_project_for_category` | `own_product_competitiveness` |
| 2 | `_foundation_iteration_relief` · `focus_budget_for_version` · `iteration_quality_floor` · `_find_active_cliff_pivot` | `predecessor_preview` |
| 3 | `_iteration_complexity` | `iteration_quality_floor` |

**⇒ 抽取集 = 17 个种子 + 9 个级联 = 26 个**，分入两个新模块：

| 新模块 | 层 | 成员数 | 成员 |
|---|---|---|---|
| `core/kernel/product_lifecycle.gd`<br>`class_name ProductLifecycle` | **L0** | **4** | `product_base_life`(1190)、`product_max_life`(1204)、`product_obsolete_age`(1208)、`category_era_gen`(922) —— **4 个全纯函数，零 `state` 引用、零外部依赖** |
| `core/domain/product/product_catalog.gd`<br>`class_name ProductCatalog` | **L2** | **22** | `_find_active_cliff_pivot`、`_foundation_iteration_relief`、`_iteration_complexity`、`_purge_orders_for_own_product`、`active_product_suites`、`active_project_for_category`、`available_categories`、`category_lifecycle`、`estimate_project_cost`、`focus_budget_for_version`、`is_own_product_sunset`、`iteration_quality_floor`、`outsource_limits`、`own_product_competitiveness`、`predecessor_preview`、`product_piracy_and_defect_drag`、`protection_tier_info`、`rd_open_categories`、`restock_own_product`、`restock_unit_cost`、`salvage_own_product_stock`、`tech_platform_bonuses` |

**⇒ B4e 总搬移 = 4 + 22 + 1（`EcosystemSynergy`，自 market_sim 抽）= 27 个函数 / 3 个文件。**

**闭包收敛验证（实测）**：
- 搬走者 → 留下者的调用：**无** ⇒ 无环 ✓
- `ProductCatalog` 的外部依赖集合：`{DataLoader, DomesticSimExt, EstateSim, FactorySim, GameState, GlobalTradeSim, IndustrySim, MarketSim, ProgressionSim, RivalAiSim, SiliconValleySim, TalentSim}` —— **不含 `OperationsSim`** ✓
- `ProductCatalog` 对 `MarketSim` 的引用**只有 3 处，全在 `own_product_competitiveness` 内**：`ecosystem_synergy_info`(:3212) → `EcosystemSynergy`、`SALES_CHANNELS`(:3265) → `MarketDistribution`、`best_price_ratio`(:3266) → `PriceMath` ⇒ 随 `EcosystemSynergy` 一并抽出即解 ✓

#### 4.5.4 **20 处**「非限定兄弟调用」限定化清单（B4e 执行时必须逐条改）

> 这些是搬出后**必须加模块前缀**的调用点。同类调用在同模块内的可保持非限定。

| # | 被搬走的函数（原行号） | 非限定调用 | 限定化后 |
|---|---|---|---|
| 1 | `estimate_project_cost` (1096) | `predecessor_preview(...)` | `ProductCatalog.predecessor_preview(...)` |
| 2 | `is_own_product_sunset` (1160) | `category_lifecycle(...)` | `ProductCatalog.category_lifecycle(...)` |
| 3 | `rd_open_categories` (1172) | `available_categories(...)` | `ProductCatalog.available_categories(...)` |
| 4 | `rd_open_categories` (1172) | `category_lifecycle(...)` | `ProductCatalog.category_lifecycle(...)` |
| 5 | `product_max_life` (1204) | `product_base_life(...)` | `ProductLifecycle.product_base_life(...)` |
| 6 | `iteration_quality_floor` (1227) | `_iteration_complexity(...)` | `ProductCatalog._iteration_complexity(...)` |
| 7 | `predecessor_preview` (1513) | `_find_active_cliff_pivot(...)` | `ProductCatalog._find_active_cliff_pivot(...)` |
| 8 | `predecessor_preview` (1513) | `_foundation_iteration_relief(...)` | `ProductCatalog._foundation_iteration_relief(...)` |
| 9 | `predecessor_preview` (1513) | `focus_budget_for_version(...)` | `ProductCatalog.focus_budget_for_version(...)` |
| 10 | `predecessor_preview` (1513) | `iteration_quality_floor(...)` | `ProductCatalog.iteration_quality_floor(...)` |
| 11 | `restock_unit_cost` (2606) | `tech_platform_bonuses(...)` | `ProductCatalog.tech_platform_bonuses(...)` |
| 12 | `restock_own_product` (2737) | `outsource_limits(...)` | `ProductCatalog.outsource_limits(...)` |
| 13 | `restock_own_product` (2737) | `restock_unit_cost(...)` | `ProductCatalog.restock_unit_cost(...)` |
| 14 | `product_piracy_and_defect_drag` (3104) | `protection_tier_info(...)` | `ProductCatalog.protection_tier_info(...)` |
| 15 | `product_piracy_and_defect_drag` (3104) | `tech_platform_bonuses(...)` | `ProductCatalog.tech_platform_bonuses(...)` |
| 16 | `own_product_competitiveness` (3160) | `active_product_suites(...)` | `ProductCatalog.active_product_suites(...)` |
| 17 | `own_product_competitiveness` (3160) | `active_project_for_category(...)` | `ProductCatalog.active_project_for_category(...)` |
| 18 | `own_product_competitiveness` (3160) | `product_max_life(...)` | `ProductLifecycle.product_max_life(...)` |
| 19 | `own_product_competitiveness` (3160) | `product_obsolete_age(...)` | `ProductLifecycle.product_obsolete_age(...)` |
| 20 | `own_product_competitiveness` (3160) | `product_piracy_and_defect_drag(...)` | `ProductCatalog.product_piracy_and_defect_drag(...)` |

> **修正记录**：初版此表列 15 处 —— 那次只遍历了**原始 17 个种子函数**，漏掉了闭包第 2/3 轮新增函数（`iteration_quality_floor`、`predecessor_preview`）**内部的 5 处调用**。正确数字是 **20 处**。**这与 §4.0.1 的 T-A 陷阱同源：必须按闭包全集遍历，不能按种子集遍历。**

#### 4.5.5 为什么 `ecosystem_synergy_info` 必须独立成模块（不可留在 ads 域）

```
ProductCatalog.own_product_competitiveness  →  MarketAds.ecosystem_synergy_info   (operations_sim:3212)
MarketAds.run_product_launch_event          →  ProductCatalog.product_piracy_and_defect_drag   (market_sim:926)
```
⇒ **`ProductCatalog ↔ MarketAds` 二环**。它必须落在一个既不被 market 域依赖、也不依赖 market 域的中性位置。实测它**零外部依赖、只读 state**，正是独立 L2 模块的形态。

#### 4.5.6 解环后的依赖形态（无环验证）

```
market 域(7)  ──►  ProductCatalog (22)  ──►  {EstateSim, FactorySim, RivalAiSim, DomesticSimExt, ...}  ← 均不依赖 market 域
      │        ──►  ProductLifecycle (4, L0, 零出边)
      │        ──►  EcosystemSynergy (1, L2, 零出边)
      ▼
   (market_sim facade：不再有任何入边)

OperationsSim  ──►  ProductCatalog / ProductLifecycle   (26 个一行转发)
              ──►  MarketAgency / MarketAds / MarketPricing / MarketDistribution / EcosystemSynergy / PriceMath
```
- `market → OperationsSim` 边：**33 → 0** ✓
- `OperationsSim → market` 边：**7 → 0** ✓
- **二环对数 59 → 58**（消除 `market_sim ↔ operations_sim` 这一对）✓

#### 4.5.7 为什么不需要全量拆 `operations_sim`

`operations_sim` 101 个函数中，与 market 的耦合**只占 27 个（27%）**。其余 74 个（研发流程推进、专利结算、代工结算、产品线管理）**与 market 无任何调用关系**，拆分它们对解环零贡献、风险却最高（`_finalize_product()` 276 行、`settle_monthly_research`、专利结算）。
⇒ **全量拆分是错误解法：代价大且收益为零。**

> **对主理人问题的直接回答**：
> 「31 处 `market_sim → operations_sim` 是否意味着必须与 B5 同批才能解环？」
> → **是，必须同批**（严格说是「同一批次窗口」：B4e 抽取 + B5-0 重定向必须在 B5a~B5g 之前完成，否则环会继续存在）。
> → **但不需要全量拆分 operations_sim**，只需抽取 **27 个函数**（26 自 operations_sim + 1 自 market_sim），新增 **3 个文件**。
> → 若强行全量拆 operations_sim（101 函数），将引入 4 个高风险函数的搬迁风险，而**它们与解环毫无关系** —— 应当否决。

## 5. 技术选型与被否决的备选

| 领域 | 主选方案 | 备选（被否决） | 否决原因 | 适用前提 |
|---|---|---|---|---|
| **模块组织** | `class_name` 静态服务 + facade 转发层 | **ECS / 实体组件系统** | ① GDScript 无成熟 ECS 生态，自研成本远超收益；② 本作是**数据驱动数值玩法**，241 字段 + 复杂嵌套字典的状态模型与 ECS 的「组件可组合」心智模型冲突，强行迁移等于重写；③ 违反「禁止改玩家可见数值」——ECS 重排极易改变遍历顺序 ⇒ 改变 RNG 消费序列；④ 4.3 万行一次性转换不具备「分批可验收」性质 | 当且仅当玩法形态从「数值经营」变为「大量同构实体模拟」时 |
| **依赖注入** | 无容器；`class_name` 静态调用 + 显式 `state` 参数传递 | **引入服务容器 / ServiceLocator（`static var` 注册表）** | ① GDScript 的 `static var` 是**脚本级进程全局**，会跨存档、跨局、跨测试用例泄漏状态——在 `GameState` 已经需要显式 `reset_month_ledger()`(`:414`) 的前提下引入第二个全局源是灾难；② autoload 单例在 `--import` 阶段引入加载顺序风险，与 `check_inheritance_inversion.py` 存在的原因同类；③ 现有 676 处 `MarketSim.*` 调用点全部要改，与「分批可验收」冲突；④ 依赖注入解决的是「不知道依赖谁」，而本工程的真实问题是「依赖方向没规则」——用规则（manifest + 守卫）解决更直接 | 当模块数 > 60 且需要运行时替换实现（如热插拔）时 |
| **拆分粒度** | 按**职责域**切成 domain 模块 + facade 转发 | **按函数名前缀机械切分** | 实测反证：`market_sim.gd` 145 个函数里 **33 个无前缀**（`_dispatch_team`…`_spawn_monthly_orders`），`estate_sim.gd` 120 个里 **14 个无前缀**。前缀规则会整块漏掉 33+14 个函数，而这些恰恰是跨域耦合最重（`_market_demand_context`、`_estimate_product`、`_settle_distributors_monthly`） | 不采用 |
| **拆分粒度** | 按职责域 + facade | **一次性全量重写** | ① 直接违反「分批交付，每批独立可验收」；② 16837 断言无法定位回归归属；③ 违反「禁止改玩家可见数值」——重写必然引入不可控的数值漂移 | 不采用 |
| **拆分粒度** | 按职责域 + facade + 守卫 | **只加注释不改结构** | ① 注释不改变依赖方向，`game_state ↔ turn_engine` 与 `market ↔ operations` 的环原样保留；② 注释不阻止新增裸写（188 处会继续增长）；③ 注释不产生任何可验收的量化指标，「可维护性提升」不可度量 | 不采用 |
| **现金收口形态** | `GameState` 实例方法 `apply_cash` + `reserve/defer` 事务 | **独立 `CashService` 静态类（带 `state: GameState` 类型标注）** | ① 会立即制造 `game_state ↔ cash_service` 二环——**与本次要立的 R2 直接冲突**；② 与现有 `add_reputation`(`:541`)、`record_ledger`(`:419`) 的范式不一致（两者都是 `GameState` 实例方法）；③ 引入一条新的 core 依赖边，在 28 模块 SCC 的背景下毫无收益 | 只有当「现金」需要脱离 `GameState` 独立存在（如多存档并行）时 |
| **现金收口形态** | 三形态 API（instant / reserve / defer） | **简单加减包装 `apply_cash(delta, bucket)`** | 实测 9 处写点需要非平凡语义（`turn_engine.gd:647` 聚合扣款、`rivalry_sim.gd:386` 刻意不记账、`progression_sim.gd:530/537` 成对回滚、`global_trade_sim.gd:960/1207` 延迟记账）。简单包装会把这 9 处塞进错误形态 ⇒ **引入真实的双扣/漏账 bug**，直接违反「不改玩家可见数值」 | 不采用 |
| **守卫生效方式** | **棘轮（ratchet）**：基线快照 + 只罚新增 + 要求计数下降 | **二值硬门禁**（立即要求 0 环 / 0 裸写） | 存量 66 环 / 188 裸写无法一批清零；二值门禁会让 B0 就全红，**无法建立基线**，整个分批机制失去起点 | 当存量清零后（理想是 B8/B9 之后）可切换为二值 |
| **目录组织** | **只增不改**：新文件进 `core/kernel` `core/domain` `core/orchestration`，现有 `core/*.gd` 原地保留，层级由 `arch_manifest.json` 声明 | **全量搬迁到分层目录** | ① `res://` 路径引用断裂（core 内 preload 1 处 + ui/scenes/tests 另有 `load()` 需全量核查）；② 144 文件一次 diff 无法二分定位回归，与「分批可验收」冲突；③ `class_name` 全局注册使搬迁**不带来任何运行时收益**——搬迁是纯成本 | 当 `res://` 路径引用被完整盘点且有工具自动改写时 |
| **守卫实现** | Python 静态脚本（对齐现有 `tools/` 生态，stdlib-only） | **Godot 内 GDScript 运行时断言** | ① 运行时断言无法在 `--import` 静态解析期捕获问题——而 P1 的风险恰恰发生在 `--import` 期；② 跑测试前就已经失败；③ 现有 `check_inheritance_inversion.py` 已确立 Python 静态检查的技术路线 | 不采用 |
| **模型瘦身** | 最后做：字段分组为子状态对象 + 分片序列化 + 双向读档测试 | **中途做**（先把 `GameState` 拆干净再动别的） | ① `GameState` 有 241 字段，但其中 180+ 字段只在极少数模块被读写；② 先拆 `GameState` 会立刻与所有域的调用形态耦合，等于把 B5/B6/B7 的工作量全部前移且放大；③ `from_dict`(`:1191`, 422 行) 的静态工厂要同时处理 241 字段的校验与迁移，**中途重构它会让读档回归无法定位** | 可在 B8 之后考虑 |

---

## 6. 非功能性设计

| 维度 | 目标 | 实现手段 | 验证方式 |
|---|---|---|---|
| **性能** | 重构**不改变**任何帧耗时/回合耗时；新增开销 < 1% | ① 纯搬移（转发是一次静态调用，Godot 4 惰性绑定有微小开销但可忽略）；② `MonthPhases` 的阶段表是静态数组，无反射无字典查表；③ 守卫是离线 Python，不进运行时 | `perf-baseline.json`（工程已有）对比；`grade_distribution_probe` 限时 180s 仍通过 |
| **可用性** | 20 套 16837 断言全程全绿；单批失败可秒级回滚 | ① 每批一个 commit，`git revert` 即回滚点；② 每批 diff 只含新增文件 + 转发，review 面小；③ 棘轮守卫在 CI 阻断合并 | 每批收工跑 `run_all_tests.ps1`（20 套）；`check_*` 五个脚本全绿 |
| **安全** | 不引入新的越权面；存档格式不破坏 | ① `apply_cash` 的 `bucket` 白名单校验 ⇒ 杜绝误记/拼写错误；② `reason` 白名单 ⇒ 「忘记记账」与「刻意不记账」可机器区分；③ `cash_txn` 不入存档 ⇒ 无残留事务被读档恢复；④ `SAVE_VERSION` 保持 4 不变（`game_state.gd:4`），字段语义零改动 | 新增针对非法 bucket / 未登记 reason 的负例断言；`MIN_SAVE_VERSION=3` 的旧档读取测试仍绿 |
| **成本** | 零新增运行时依赖；零新增外部服务 | ① 全部用 GDScript 原生 + Python stdlib；② 不引入 ECS/容器/ORM 等第三方；③ 守卫脚本 < 600 行 Python | `tools/` 目录 diff 审查；`requirements` 不变 |

---

## 7. 演进路径与风险

| 触发条件 | 演进动作 | 成本估计 |
|---|---|---|
| B1 完成（EraCurve 落地） | `EraCurve` 扩展为**全局时间/经济政策层**（时代曲线 + 宏观周期 + 品类锚价），后续新增经济曲线一律入此层，不再散落 | +5~10 函数/层 |
| 现金裸写数归零（B4d 完成） | `apply_cash` 升级为**带审计流水**的现金账本（每次变更留痕，可回放），支撑「月结为什么是这个数」的玩家问询 | +1 字段 +1 表 |
| B5g 完成（结算域独立） | `settle_monthly_market`（617 行）可按「零售 / 广告 / 订阅 / 分销 / 竞品」再切 5 个子模块；`MonthContext` 成为唯一阶段通信通道 | +5 文件，拆 617 行 |
| B7 完成（月结流水线） | 新增玩法只需往 `MonthPhases.PHASES` 插一个阶段，**不改 `advance_month`**；阶段可独立做性能剖析 | +1 阶段 ≈ +15 行 |
| R2 违规归零（B8 完成） | `GameState` 可安全拆为 16 个子状态对象（按 lead 给出的前缀分组：时间轴 / 主体 / 财务 / 声望 / 地产 / 人才 / 代理 / 研发 / 订单 / 竞争 / 事件 / 租约 / 代工 / 历史 / 计数器），`to_dict`/`from_dict` 分片 | 241 字段 → 16 文件 |
| 二环数 < 10 | 切换守卫为**二值硬门禁**（要求 0 新环 + 0 新裸写） | 0 |
| 二环数 = 0 | 解锁 **L2 → L2 跨域自由引用**（当前 R4 禁止），可以合并过度碎片化的域 | 0 |

### 主要风险与缓解

| 风险 | 等级 | 缓解 |
|---|---|---|
| **`preload` 误用触发 `--import` 硬解析失败** | 高 | B2 前置消除唯一 preload；`check_preload_policy.py` 棘轮；新文件一律 `class_name` 引用 |
| **转发体被偷偷加逻辑**（等价性被破坏） | 高 | `check_facade_purity.py` 单行 + 签名逐参数校验 |
| **重构时顺手改了数值** | 高 | `check_numeric_drift.py` 字面量集合比对（成本极低、覆盖极广） |
| **现金收口引入双扣/漏账** | 高 | 三形态 API + 9 个特殊写点逐条映射表 + 月度账桶逐桶相等断言 |
| **B8 读档不兼容**（字段分组后旧档读不出） | 高 | B8 最后做；双向读档测试（新读旧 + 旧读新）；`SAVE_VERSION` 不动 |
| **`MonthPhases` 重排改变 RNG 消费序列** | 中 | 阶段顺序与旧调用序逐项比对断言；`rng.seed` 公式逐字保持（`turn_engine.gd:555-556`） |
| **facade 层被误当作最终形态**（145 个转发永久留存） | 中 | 棘轮退役计数；B9 明确「转发体要么删除、要么正式登记为 API 面」 |
| **守卫脚本自身有 bug 导致误报** | 中 | 每个守卫配一组**正例 + 反例**自测；基线快照提交进 git 可 diff 审查 |
| **CI 只跑 9/20 套 ⇒ 回归网在 CI 侧是空的** | **高** | `ci.yml` 补齐 20 套 + `check_core_architecture.py`；断言预算由 2225 提升到接近 16837。**这是 M0 的第一条**，且**先于 B0–B9** —— 否则每批的「全绿」在 CI 上无意义 |
| **守卫不在 CI，只在本地 runner** | **高** | `ci.yml` + `.githooks/pre-commit` 双接线（§2.7 已给出精确 YAML/sh 片段）。**已落地 ✓**（2025-03） |
| ~~**`mobile_panels_test` 单独跑报 `ObjectDB instances leaked` ⇒ CI 判红**~~ | ~~高~~ **已解决** | ✅ **已修复（测试侧，F1）** —— 根因是 `tests/mobile_panels_test.gd` 的 teardown 时序：`game.queue_free()` 后只 `await process_frame`（1 帧），不足以让删除队列 flush；`_hud_routes()` 内部又实例化第二棵 `main.tscn` 并在 `:74` 覆盖 `panels` 成员，最后 `quit()` 同帧触发。修法：`:143` 的 `await process_frame` → `await _settle()`（复用该文件既有的「等 8 帧」抽象）。**产品代码无泄漏**（同一代码路径在其余 19 套中不产生泄漏）。实测：`EXIT=0`、`passed=9477 failed=0`、`[SUITE_COMPLETE]`、CI 判定正则**零匹配** ✓。**后续若再有套件报泄漏，先查该套件 teardown 的两个向量**：① **`queue_free()` 之后的等待帧数**（本次是 `await process_frame` 只等 1 帧，而同文件 `:143` 用 `_settle()` 等 8 帧）；② **`queue_free()` 之后是否又创建了新的场景树**（本次 `_hud_routes()` 在第一次 `queue_free()` 之后才实例化第二棵 `main.tscn`，并在 `:74` 覆盖 `panels` 成员） |
| **GDScript 引用语义跨文件传播**（Dictionary/Array 共享可变状态） | 中 | T2 风险层每批必做别名语义核查；必要时在域边界用 `duplicate(true)` |

---

## 8. 架构风险与待确认

### 已裁决（2025-03，主理人）

| # | 裁决 | 影响 | 落地位置 |
|---|---|---|---|
| **Q1** | ✅ **旧档必须继续可读**。理由：v3.8.0 已 open-source release，玩家手里有旧档 | B8 必须增加 `from_dict` 迁移分支，`MIN_SAVE_VERSION` 保持 **3**、`SAVE_VERSION` 保持 **4** | **B8 验收标准（硬性）** |
| **Q2** | ✅ **不允许新增**。理由：9 处消费方 + 存档兼容 | B7 收尾必须**逐字构造原键集** | **B7 验收标准（硬性）** |
| **Q3** | ✅ **`ui/` 下 0 处裸写**（实测：188 处全在 `core/`），**B4d 的 ui 部分取消** | B4 分批重算后为 **33 / 60 / 63 / 31 = 187** + 1 读档赋值 = **188** | **B4 批次定义** |
| **Q4** | ✅ **账桶成为稳定对外契约**。理由：`stock_sim` 拿它算 `op_prof`、`turn_engine.gd:507` 拿它做年度所得税汇算。**桶数为 20（不是 19）** —— 见 §3.2 的三来源并集 | `LedgerBuckets` 必须带**版本号机制**（`const VERSION: int = 1`）+ **20 个**桶名允许集合；**`new_month_ledger()` 返回值保持 17 键不变**（不补 `ma_*`，避免存档结构变更） | **§3.2 接口契约 + A7 验收项** |
| **Q5** | ✅ **正式登记为 API 面，不删除**。理由：486 个测试调用点改写等于削弱回归网本身 | B9 验收标准改为「**转发体数量单调不增 + 全部通过纯净度校验**」，**不要求清零**；转发体在 `arch_manifest.json` 中登记 | **B9 验收标准（硬性）** |

| **Q6a** | ✅ **rng 消费顺序算「玩家可见数值」，必须守恒**。理由：`turn_engine.gd:555` 的种子由回合索引决定，消费顺序一变 ⇒ 43 年整条随机流全变 | **不能靠 `check_numeric_drift.py`**（集合比对是集合盲区：集合不变、序变）⇒ **必须独立顺序断言** | **B7 验收标准**（已写入） |

### 已裁决（2025-03，产品侧口径）— 编号用 **口径-N** 以免与 §2.1 的规则 R1–R7、§8 的 Q 编号冲突

| # | 裁决 | 落地位置 |
|---|---|---|
| **口径-1** | ✅ **rng 消费顺序算「玩家可见数值」，必须守恒**。理由：`turn_engine.gd:555` 的种子由回合索引决定，消费顺序一变 ⇒ 43 年整条随机流全变 | **B7 独立顺序断言**（已写入）。⚠️ **不能靠 `check_numeric_drift.py`** —— 集合比对是集合盲区（集合不变、序变）。**这是必需项，不是可选项** |
| **口径-2** | ✅ **`allow_negative` 本轮保持 `true`，不启用「现金不足即拒绝」硬约束**。理由：① 现有代码在需要拒绝处已显式拦截（`factory_sim.gd:281` 手写现金不足 return、`capital_short_sim.gd:318` 的 `mini(maxi(0, state.cash), buyback_amt)`），写入口再兜一层是重复；② 118 处 `-=` 大量依赖「先扣后退」的**函数内时序**（`turn_engine.gd:536` 扣税、`:647` 扣固定成本），强制拒绝会**改变现有经济结果**，违反「禁止改玩家可见数值」；③ 全局不透支是**玩法改动**，应单独立项 | `apply_cash` 的 `allow_negative` 默认 `true`（§3.1）。**附带要求**：任何启用 `allow_negative=false` 的点必须登记 `core/_arch/cash_exceptions.json` 白名单 + 理由，否则守卫无从审计，也堵不住「有人顺手开了」 |
| **口径-3** | ✅ **账桶语义无问题；但 `ma_*` 只补在校验层，不动 `new_month_ledger()` 的返回值**。理由：该函数返回值会被序列化进存档（`game_state.gd:1009`），补键 = 存档字典结构变更，与「禁止改玩家可见数值」边界模糊；读档合并（`game_state.gd:1406-1411`）已验证保留动态桶，**不是 bug** | `LedgerBuckets.BUCKETS` 按 **20** 建（校验层）；`new_month_ledger()` **保持 17 键**。新增 **A7 验收项**：`new_month_ledger()` 返回桶数恒为 17 |

### 仍待确认（不阻塞 B0–B5）

| # | 待确认 | 影响 | 当前处理 |
|---|---|---|---|
| **Q6** | `state.last_turn_breakdown` 的**值**（非键集）是否允许在重构中出现浮点差异？ | B7 的月结数值比对断言的容差设定 | 默认**逐值相等**（无容差）。**注：口径-1 已裁决「rng 顺序必须守恒」，若 Q6 最终放宽容差，会与口径-1 形成口径缝隙 —— 建议两者一起定** |
| **Q7** | `npc_event_sim.gd` 是否独立立项做结构拆分？ | 是否在 B5 之后追加一个并列主线 | 本轮**只纳入 25 处现金写点**，不拆结构 |
| **Q8** | `operations_sim.gd` 剩余 83 个函数是否需要拆？ | 是否在 B8 之后追加专项 | 按 §4.5.6，**解环不需要**；是否拆由功能迭代需求决定 |

### 我主动标注的不确定项

- **【待确认】** `advance_month`(534 行) 内部的阶段划分，我按**现状调用序**给出了阶段建议，但未逐行核对 534 行内每一处局部变量的依赖关系；B7 开工前需完整通读该函数。
- **【待确认】** `estate_sim.gd` 的 `sites` 域 **20** 个函数里，`district_bonus_summary`(560)、`_infer_site_zone_type`(543) 等可能更适合归入「区域/地理」独立域（与地产无关），我按「留在 estate_sites」处理，若团队更倾向独立成 `core/domain/geo/` 也可，函数数不受影响。
- **【待确认】** `npc_event_sim.gd`（38 函数 / 2832 行，`apply_npc_choice` 579 行）我**未纳入本方案**——它的事件系统与本章的「现金收口 + 巨型文件拆分」是另一条主线，建议独立立项，但它的 25 处现金写点已纳入 B4c。
- **【待确认】** `operations_sim.gd`（101 函数 / 3288 行）我**未纳入拆分方案**，仅纳入现金收口（B4b）。理由：它是 `market_sim` 31 处依赖的对面（§P1 第二证据），拆分必须与 B5 同批规划；且它与研发/代工/产品线三个子域耦合，独立拆风险高于收益。建议 B5 完成后单独评估。

---

## 9. 变更记录（改了不删旧记录）

> **规则（2025-03 主理人裁决）**：
> - **判定归属只看一条**：**改完之后，玩家看到的东西会不会不一样？**
>   - **不会**（口径 / 措辞 / 基线数字 / 行号漂移 / 实测数据补充）⇒ **架构侧直接改**，同步主理人与该 owner，并在本表登记。
>   - **会**（玩家可见数值 / 经济语义 / 玩法契约 / 档位阈值）⇒ **必须先经产品侧 + 主理人确认**，架构侧不得单独改。
> - **无论谁改**，必须登记：原表述 → 新表述 + 触发原因 + 影响的实施者。
> - **旧记录不删** —— 「为什么曾经是错的」是可复用知识。

### 9.1 架构侧自更正登记（全部已落盘）

| # | 原表述 | 新表述 | 触发原因（实测） | 影响的实施者 | 判定 |
|---|---|---|---|---|---|
| 1 | 可合并点 **5 处** | **161 处**（20 模块） | 原数是**抽样**被当全量；独立全量扫描后修正 | backend（B6 合并） | 规格过时 |
| 2 | 非限定兄弟调用 **15 处** | **20 处** | 原分析**只遍历原始 17 个种子函数**，漏掉传递闭包第 2/3 轮函数的内部调用 | backend（B4e） | 规格过时 |
| 3 | B5-0 规模 **31 处** | **33 处**（32 行号） | **行号数 ≠ 调用点数**（`:1853` 一行含 2 个调用） | backend（B5-0） | 规格过时 |
| 4 | 平行桶 **1 处** | **5 对** | 原扫描窗口仅 ±4 行且要求附近有 cash 写点 | backend（B6） | 规格过时 |
| 5 | `GameState` 反向依赖 **9 处** | **11 处** | 笔误（实际列出 11 行却写成 9） | data-engineer（B8） | 规格过时 |
| 6 | 账桶 **19 个** | **真实桶名 20 个** | `own_sw_order_rev` 只经条件表达式写入（`market_sim.gd:3306`），**字面量口径漏掉** | 全员（守卫提取） | 规格过时 |
| 7 | 集合字段 **95 空 / 3 非空** | **96 空 / 2 非空** | `empire` 实为 `{}` | data-engineer（B8） | 规格过时 |
| 8 | L0 = **21** | L0 = **28**（21 频次 + **7 风险例外**） | meta 兜底路径（`state.*_meta(` 11 处，11/11 在 6 个助手内）涉及的字段必须留 L0 | data-engineer（B8） | 规格过时 |
| 9 | 「代理 **12×** ⇒ 必须分层」 | 绝对成本 **+448 ns/被代理访问**；**分层理由是架构性的**（显式契约 + 存档格式解耦） | 倍率随基准分母漂移（6.2×~12.6×）；**每帧回调 state 访问实测 = 0 ⇒ 每帧代理税恒为 0** | data-engineer（B8） | **架构侧框架错误** |
| 10 | 「**半下沉比同名遮蔽更隐蔽**」「两者都是静默失效」 | **读路径都响亮（或读到真值），只有按名写路径静默** | DE 实测读写不对称；架构侧未测写路径 | data-engineer（B8） | **架构侧判断错误** |
| 11 | DG-6「UI 访问字段 ⊆ L0」 | **DG-6a**（⊆ L0 ∪ `UI_EXEMPT`）+ **DG-6b**（税 ≤ 1.0 ms） | 实测 UI 访问 120 个已知字段、**106 个不在 L0** ⇒ 字面执行会**架空 A12a（≤80）** | data-engineer（B8） | **架构侧设计缺陷** |
| 12 | 代理税对**所有**访问一视同仁 | **集合写 1.58× / 集合读 6.3× / 标量读 12.6×** | 集合方法调用作用于**真对象**，不走代理 | data-engineer（B8） | 架构侧简化 |
| 13 | 非对称「**7 → 3**」 | **7 → 6**（**同一规范夹具**）；且「3」是拿**另一个夹具**比的 | 非对称数**依赖夹具**；已固定规范夹具 | data-engineer（B8） | **转述有误** |

### 9.2 后续登记模板（实施期沿用）

```
## [日期] 变更 #N
- 位置：<文件:章节 / 行号>
- 原表述：<原文>
- 新表述：<新文>
- 触发原因：<实测证据 / mutation 结果 / 口径核对>
- 判定：实现错了 / 规格过时（并说明依据）
- 影响的实施者：<谁需要改什么>
- 是否触及玩家可见行为：否 / 是（是则须产品侧 + 主理人确认）
```

### 9.3 「口径元数据变了但守卫仍报绿」—— **守门清单第 0 项**

> 本项由主理人补入：**做主守卫时只写了口径、没读它**（`class_name` 正则行首锚定 ⇒ 探针文件依赖边完全没被收集，守卫仍报「通过」）。
> ⇒ **每次改动任何守卫后，第一件事是确认它的口径自检仍然会报红**（`TR15`）。
> ⇒ 对应自动化自检：`grep -c "GUARD_EDGE_RULE" tools/check_*.py` ⇒ **凡有基线文件的守卫，此计数必须 > 0**。

### 9.4 实施期检查顺序（先机器，后人工）

> **守门人的价值不是「再问一遍」，而是「确保机器已经问过了」。** 只有机器没覆盖到的形态，才需要人来问。

1. **先跑全部守卫**（机器已问过的形态）：`check_core_architecture` · `check_numeric_drift` · `check_facade_purity` · `check_preload_policy` · `check_probe_ratchet` · `check_ci_suite_parity`
2. **再看人工清单**（机器未覆盖的形态）：§9.5 的 7 类
3. **顺序不可颠倒** —— 反过来做会把时间浪费在机器已经拦过的地方。

### 9.5 人工守门清单（机器未覆盖的 7 类）

| # | 形态 | 本次实例 | 责任方 | 机器能否覆盖 |
|---|---|---|---|---|
| 1 | 同一笔钱进两个桶被当成重复 | `own_sw_order_rev` + `sales_revenue` | B4 §2.5.6 | ✗ 需人工 |
| 2 | 预览减法链断裂 | 净额无桥（§2.5.5） | ①基准值断言 | 部分 |
| 3 | 同名 var 遮蔽代理 | 读到真值、不报错 | G6′ / TC-D12③ | ✓ |
| 4 | 按名写 / meta 旁路 | 唯一静默失效路径 | G6′ / G6″ | ✓ |
| 5 | 行号数 ≠ 调用点数 | 31 vs 33 | DG-1 形态三元组 | ✓ |
| 6 | 抽取用种子集而非闭包 | 15 vs 20 | §4.0.1 T-A | ✗ 需人工 |
| **7** | **口径元数据变了但守卫仍报绿** | 主守卫漏读口径 | **TR15 启动自检** | ✓（但须每次改守卫后复验） |

## 附：关键实测数据速查

| 项 | 实测值 |
|---|---|
| core 文件数 / 行数 | 37 文件（含新增 3）/ 约 4.3 万行（含 ui/tests） |
| `market_sim.gd` | 145 函数 / 4589 行 / 最长函数 617 行 |
| `estate_sim.gd` | 120 函数 / 2622 行 / 13 个 `era_*` 纯函数 |
| `operations_sim.gd` | 101 函数 / 3288 行 / 最长函数 276 行 |
| `GameState` | 241 `var` + 1 `static var`；`to_dict` 246 行 + `from_dict` 422 行 |
| 成员访问图二环 | 排除 `NON_DEPENDENCY_CLASSES` **59 对** / maxSCC **28**（**基线**）；不排除 60 对 / 29；加类型注解边 SCC 扩到 32 但二环数不变 |
| 文件级依赖 | core 内 `preload` **1 处**（`v38_strategy_sim.gd:4`）；`extends` 39 处全为 `RefCounted`/`Node` |
| core 文件构成 | **39 个 `.gd`**：38 个有 `class_name`（且 38 个全部与文件名不同，仅大小写/下划线风格差异）；**1 个无 `class_name` = `operating_review.gd`** |
| `EraCurve` 迁移集 | **16 个函数**（13 `era_*` + `category_anchor_price` + `macro_cycle_info` + `_lerp_year_curve`）+ **13 个常量**（12 + `MACRO_YEARS`）；`ROLE_LABELS` 留下；**全部常量外部引用数 = 0** ⇒ 迁移零成本、无需别名 |
| 无 `class_name` 的 core 文件 | **1 个**：`operating_review.gd` |
| 现金写点 | **188**（118 `-=` + 68 `+=` + 2 初始化赋值）= 186 变更 + 2 初始化 |
| 账桶 | `record_ledger` **214 次**；**真实桶名 20 个**（`new_month_ledger` 静态声明 17 + `ma_*` 3 动态追加 + `own_sw_order_rev` 由 `market_sim.gd:3306` 条件表达式写入） |
| `record_ledger` 违规 | 0（唯一「违规」是其自身实现 `:419`） |
| `add_reputation` 调用 | 168 处，0 违规 |
| `MarketSim` 外部调用点 | **676**（tests 486 / ui 141 / scenes 14 / core 35） |
| `EstateSim` 外部调用点 | **1032**（tests 415 / ui 230 / scenes 50 / core 337） |
| 测试 | 20 套 / 16837 断言；`run_all_tests.ps1` 含 20 个 suite |
| Godot | 4.3 stable，`C:/YQwork/zgcv2/.tools/godot/Godot_v4.3-stable_win64_console.exe` |
| `--import` 基线 | **零错误零警告**（当前 66 环为潜伏，非致命） |
