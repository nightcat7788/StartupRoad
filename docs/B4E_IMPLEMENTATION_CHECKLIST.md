# B4e 实施附件 —— market↔operations 解环（定向抽取）

> **交付对象**：backend-engineer　|　**前置条件**：B3（现金契约）+ B4a 已交付且全绿；CI 20 套全绿（泄漏已由 F1 修复）
> **主文档**：`docs/ARCH_REFACTOR_PLAN.md` §4.5（设计推导）· §4.1.1/§4.1.2（逐条清单）· §4.3（验收标准）
> **本附件 = 可直接开工的清单**。推导在主文档，这里只放「照着做」的步骤。

---

## 0. 一句话目标

把 `59` 对二环中的 `market_sim ↔ operations_sim` 那一对解开 —— 方式是把 market 需要的 **27 个函数**搬进 **3 个新模块**，**不是**拆 `operations_sim` 的 101 个函数。

**为什么不全量拆 `operations_sim`**：它的 101 个函数里只有 27 个与 market 有耦合，其余 74 个（研发流程推进、专利结算、代工结算、产品线管理）与 market **零调用关系** —— 搬它们对解环贡献为零，却要动 `_finalize_product()`（276 行）等高风险函数。**代价大、收益为零 ⇒ 否决。**

---

## 1. 三份新文件（27 个函数）

> 函数体**逐字搬运**，不改一行逻辑、不改任何字面量。搬运后原模块保留**一行转发**（facade）⇒ 外部调用点零改动。

### A. `ProductLifecycle`（L0）— 4 个纯函数

| 函数 | 原行号 | span | state 引用 | 外部依赖 |
|---|---|---|---|---|
| `category_era_gen` | 922 | 40 | 无 | 无 |
| `product_base_life` | 1190 | 14 | 无 | 无 |
| `product_max_life` | 1204 | 4 | 无 | 无 |
| `product_obsolete_age` | 1208 | 4 | 无 | 无 |

> 4 个全部**零 `state` 引用、零外部依赖** ⇒ 可安全置于 L0（kernel 层，零出边）。

### B. `ProductCatalog`（L2）— 22 个函数

| 函数 | 原行号 | span | state 读 | state 写 |
|---|---|---|---|---|
| `tech_platform_bonuses` | 451 | 86 | 是 | 否 |
| `active_product_suites` | 646 | 50 | 是 | 否 |
| `estimate_project_cost` | 1096 | 23 | 是 | 否 |
| `available_categories` | 1128 | 11 | 是 | 否 |
| `category_lifecycle` | 1139 | 21 | 是 | 否 |
| `is_own_product_sunset` | 1160 | 12 | 是 | 否 |
| `rd_open_categories` | 1172 | 8 | 是 | 否 |
| `_iteration_complexity` | 1212 | 5 | 否 | 否 |
| `_foundation_iteration_relief` | 1217 | 10 | 是 | 否 |
| `iteration_quality_floor` | 1227 | 6 | 否 | 否 |
| `focus_budget_for_version` | 1348 | 4 | 否 | 否 |
| `_find_active_cliff_pivot` | 1474 | 28 | 是 | 否 |
| `active_project_for_category` | 1502 | 7 | 是 | 否 |
| `predecessor_preview` | 1513 | 77 | 是 | 否 |
| `_purge_orders_for_own_product` | 2072 | 9 | 是 | **是** |
| `restock_unit_cost` | 2606 | 38 | 是 | 否 |
| `outsource_limits` | 2720 | 17 | 是 | 否 |
| `restock_own_product` | 2737 | 52 | 是 | **是** |
| `salvage_own_product_stock` | 2789 | 16 | 是 | **是** |
| `protection_tier_info` | 3052 | 25 | 是 | 否 |
| `product_piracy_and_defect_drag` | 3104 | 56 | 是 | 否 |
| `own_product_competitiveness` | 3160 | 129 | 是 | 否 |

> **3 个写 `state` 的函数**（`_purge_orders_for_own_product` / `restock_own_product` / `salvage_own_product_stock`）⇒ T3 高风险层，搬出时需核对**引用语义**（GDScript Dictionary/Array 是引用语义，必要时在边界 `duplicate(true)`）。

### C. 20 处非限定兄弟调用 → 限定化（漏一处就成环）

| # | 所在函数（行） | 非限定调用 | 限定化后 |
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

（合计 20 处）
> **第 5 步的 3 个 `MarketSim.*` 调用（`operations_sim.gd:3212` / `:3265` / `:3266`）随 `own_product_competitiveness` 一起搬入 `ProductCatalog`**，在本批内改掉（不属 B5-0）：
>
> | 原调用 | 改为 |
> |---|---|
> | `MarketSim.ecosystem_synergy_info(state)` | `EcosystemSynergy.ecosystem_synergy_info(state)` |
> | `MarketSim.SALES_CHANNELS[ch_idx]` | `MarketDistribution.SALES_CHANNELS[ch_idx]` |
> | `MarketSim.best_price_ratio(...)` | `PriceMath.best_price_ratio(...)` |
>
> ⇒ 本批后：`operations_sim.gd` 内 `MarketSim.` 出现次数 **7 → 4**（余 4 处 `:746`/`:1681`/`:1962`/`:2836` 属 B5-0）。

---

## 2. 20 处「非限定兄弟调用」限定化（**必做，漏一处就成环**）

> **本批最容易出错的地方。** GDScript 里同 class 内部调用**不写前缀**（`product_max_life(...)`）。
> 搬出模块后跨模块的兄弟调用**必须加模块前缀**，否则 `ProductCatalog` 反向引用 `OperationsSim` ⇒ **新环**。
>
> **遍历时必须按闭包全集（27 个），不能按原始种子集（17 个）** —— 后者会漏掉第 2/3 轮级联函数内部的 5 处（主文档 §4.0.1 的 T-A 陷阱）。


---

## 3. 源模块保留的一行转发（26 个）

`core/operations_sim.gd` 保留 26 个转发，形态统一：

```gdscript
static func product_max_life(prod: Dictionary, year: int) -> int:
	return ProductLifecycle.product_max_life(prod, year)
```

**转发规则**（与主文档 §2.7 的 `check_facade_purity.py` 一致）：
- 函数体**恰好 1 行**，形如 `return <Target>.<same_name>(<params>)`；
- **禁止**分支、算术、字面量、字典访问、`state` 引用；
- 转发函数名与目标函数名**必须一致**；
- 签名**逐参数一致**（参数名、默认值、类型注解）。

`core/market_sim.gd` 另保留 1 个转发：`ecosystem_synergy_info` ⇒ 其 **17 处外部调用零改动**。

---

## 4. `EcosystemSynergy` 的 1 个函数（自 market_sim 抽）

| 函数 | 原位置 | 外部依赖 | state |
|---|---|---|---|
| `ecosystem_synergy_info` | `core/market_sim.gd:1554` | **零** | 只读 |

**为什么必须独立、不能留在 ads 域**（否则成环）：
```
ProductCatalog.own_product_competitiveness  →  MarketAds.ecosystem_synergy_info        (operations_sim:3212)
MarketAds.run_product_launch_event          →  ProductCatalog.product_piracy_and_defect_drag   (market_sim:926)
```
⇒ `ProductCatalog ↔ MarketAds` 二环。它必须落在一个既不被 market 域依赖、也不依赖 market 域的中性位置。

---

## 5. 执行顺序（严格按此，每步都是独立绿灯点）

| 步 | 动作 | 完成后应满足 |
|---|---|---|
| **1** | 建 `core/kernel/product_lifecycle.gd`（4 个纯函数） | 新文件**零 core 出边**（R1 合规）；测试绿 |
| **2** | 建 `core/domain/ecosystem/ecosystem_synergy.gd`（1 个函数） | `market_sim.gd` 留转发；17 处外部调用零改动；测试绿 |
| **3** | 建 `core/domain/product/product_catalog.gd`（22 个函数） | **22 个函数体逐字一致**；§2 的 20 处限定化全部完成；测试绿 |
| **4** | `operations_sim.gd` 加 26 个一行转发 | 旧调用点**零改动**；测试绿 |
| **5** | 删 `operations_sim.gd` 的 26 个函数体 | 只剩转发体；测试绿 |
| **6** | 改 §4 的 3 处 `MarketSim.*` | `operations_sim.gd` 内 `MarketSim.` = **4**；测试绿 |
| **7** | 删 `market_sim.gd` 的 `ecosystem_synergy_info` 函数体（留转发） | 测试绿 |

> **每一步做完都跑一次全量 20 套**（`godot_v2/run_all_tests.ps1`）。
> **任一步红了立即 `git revert` 本批 commit，不要继续往下做** —— 这正是主文档 M1「纯增量原则」的价值：每一步都能单独回退。

---

## 6. 验收标准（可数，全部机器可判）

| # | 检查项 | 通过条件 | 怎么测 |
|---|---|---|---|
| A1 | `core/kernel/product_lifecycle.gd` 的 core 出边数 | **0** | 守卫 R1 |
| A2 | `core/domain/product/product_catalog.gd` 对 `OperationsSim` 的引用 | **0** | 守卫（**解环核心判据**） |
| A3 | `core/domain/product/product_catalog.gd` 对 `MarketSim` 的引用 | **0**（3 处已改指新模块） | 守卫 |
| A4 | `core/operations_sim.gd` 内 `OperationsSim.` 出现次数 | **0** | grep |
| A5 | `core/operations_sim.gd` 内 `MarketSim.` 出现次数 | 7 → **4**（余 4 处属 B5-0） | grep |
| A6 | `core/market_sim.gd` 内 `OperationsSim.` 出现次数 | 33 → **33**（**本批不动**，属 B5-0） | grep |
| A7 | **二环对数** | 59 → **58** | 守卫基线 |
| A8 | 27 个被搬函数体 | **逐字一致** | `git diff` 逐函数比对 + `check_numeric_drift.py` 绿 |
| A9 | 26 + 1 个转发体 | 全部**单行**、签名逐参数一致 | `check_facade_purity.py` |
| A10 | 20 处限定化 | 全部完成 | §2 清单逐条核 |
| A11 | 全量测试 | **20 套 / 16837 断言全绿** | `run_all_tests.ps1` |
| A12 | CI | **20 套全绿 + `check_core_architecture.py` 绿** | CI |

> **⚠️ A6 与 A7 的说明**：本批**不**改 `market_sim.gd` 的 33 处 `OperationsSim.*` —— 那是 B5-0 的工作。
> **A2 / A3 才是本批的解环判据**（`ProductCatalog` 不再引用 `OperationsSim` / `MarketSim`）。
> 二环 59 → 58 的**实际消除发生在 B5-0**（`market_sim` 侧清零）之后；本批完成的是解环的**前半段**。
> **本批的独立价值**：把 `market → operations` 这条边**准备好清零**（A2/A4），并消除 `OperationsSim → market` 侧的一半（A5）。

---

## 7. 回滚点

- **本批 = 1 个 commit**，message 前缀 `refactor(b4e):`；
- 回滚：`git revert <sha>`；
- ⚠️ **开工前先建干净基线 commit**（主文档 M9）—— 当前工作区有 **83 个文件 / 4205 insertions / 750 deletions** 的未提交改动，**在此状态下禁止 `git checkout --` / `git restore`**（会静默丢弃未提交改动，主文档 M9 事故实例）。

---

## 8. 三个必须避开的坑（主文档 §4.0.1）

| # | 坑 | 在本批的具体表现 |
|---|---|---|
| **T-A** | 正则只匹配限定调用，漏掉同类非限定调用 | **§2 的 20 处**就是漏检实体 —— 漏一处就成环。分析必须遍历**闭包全集（27）**，不是原始种子集（17） |
| **T-B** | 行号数 ≠ 调用点数 | 核对时按**调用点出现次数**计数，不要按行号 |
| **T-C** | `class_name` 位置 | 新文件写 `class_name X` 在**第 1 行**、`extends Y` 在第 2 行（与现有 87 个文件一致）。**不要写成 `extends` 在前** |
