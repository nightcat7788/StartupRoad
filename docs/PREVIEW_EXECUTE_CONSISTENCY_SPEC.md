# preview↔execute 一致性断言套件 —— 规格书

> 归属：M0 第 ⑤ 项验收判据的实现依据
> 上游：`docs/PRODUCT_REQUIREMENTS_REFACTOR.md`（产品侧需求定义 §5.1 A8）、`docs/ARCH_REFACTOR_PLAN.md`（架构方案 §4.3 B7）
> 事实基线：2026-12-29 实测。方法见 §6。

---

## 0. 术语与判定口径

| 术语 | 定义 |
|---|---|
| **预估函数（estimation fn）** | 名字匹配 `preview\|quote\|estimate\|plan`（不区分大小写）的 `func`。实测 **51 个**，分布于 16 个 core 模块 |
| **配对（paired）** | 该预估函数被同模块某个"执行路径"函数调用 —— 即执行时**复用**预估结果，而非重算。实测 **40 个有配对，11 个无配对** |
| **执行路径（execute path）** | 名字含 `execute\|apply\|settle\|commit\|confirm\|submit\|start\|sign\|buy\|acquire\|open\|raise\|distribute\|bid\|fulfill\|repurpose\|mortgage\|resolve` 的函数 |
| **一致性断言** | 断言"同一状态下，预估函数输出的关键字段 == 执行路径实际产生的结果（或其直接后果）" |

**关键区分（这是本规格的立论点）**：
- 「该预估函数在测试里被调用过」 ≠ 「该预估函数有一致性断言」
- 实测：51 个预估函数中 **37 个在测试里有引用**，但其中**多数只是单侧数值断言**（"预估返回 X > 0"），**并未校验 X 是否等于执行结果**
- team-lead 实测：并购/资本域覆盖良好（`acquisition_balance_test` 9 条），**市场结算域几乎裸奔** —— 我复核确认这一判断成立

---

## 1. 清单：51 个预估函数按域分组

### 1.1 域分组与覆盖现状

| 域 | 模块 | 预估函数数 | **配对数** | **测试引用数** | **一致断言数（实测）** | 覆盖评价 |
|---|---|---|---|---|---|---|
| **D1 市场结算** | `market_sim` | 12 | 9 | 6 | **≈2** | 🔴 **最严重裸奔区**。玩家可见数值最密集（渠道费/补货/订单/加价），12 个预估中 `tender_bid_preview`/`order_fulfill_preview` 仅被单侧断言 |
| **D2 物业与资产** | `estate_sim` | 6 | 5 | 4 | **1**（`emergency_liquidation`） | 🔴 高危。`property_quote`/`estimate_sale_price`/`mortgage_quote` 直接对应买卖与贷款金额 |
| **D3 资本与融资** | `capital_short_sim` | 4 | 4 | 0 | **0** | 🔴 全裸。`na_ipo_preview` 是 IPO 募资额与摊薄比例的来源 |
| **D4 股权与证券** | `stock_sim` | 5 | 5 | 3 | **0** | 🔴 全裸。回购/增发/分红金额 |
| **D5 人才与薪酬** | `talent_sim` | 4 | 3 | 3 | **0** | 🟠 高危。挖角报价 = 玩家看到的挖角成本 |
| **D6 研发与运营** | `operations_sim` | 6 | 6 | 3 | **0** | 🟠 高危。项目成本与进度 = 玩家看到的研发投入 |
| **D7 并购与诉讼** | `rivalry_sim` | 2 | 2 | 2 | **9**（`acquisition_balance_test`） | 🟢 **覆盖良好**（唯一） |
| **D8 月结与税** | `turn_engine` | 2 | 1 | 2 | **1** | 🟡 中。`repayment_preview` 已覆盖 |
| **D9 贸易与航线** | `global_trade_sim` | 1 | 1 | 1 | 0 | 🟡 中 |
| **D10 招标与国产化** | `domestic_sim_ext` / `v38_strategy_sim` / `trade_contracts` | 3 | 3 | 2 | 0 | 🟡 中 |
| **D11 硅谷与蓝图** | `silicon_valley_sim` | 2 | 2 | 0 | **0** | 🟠 中高 |
| **D12 产业与联盟** | `industry_sim` / `empire_sim` / `exec_meeting` | 3 | 3 | 3 | 0 | 🟡 中 |

> **合计：51 个预估函数 / 40 个有配对 / 约 13 条一致断言 → 覆盖率约 25%，而玩家可见数值最密集的 D1/D2/D3/D4 四个域合计 27 个预估函数只有约 3 条一致断言。**

### 1.2 逐函数清单（40 个有配对 —— 必须覆盖）

标注：`[已覆盖]` = 已有真一致断言；`[单侧]` = 测试有引用但只做单侧数值断言；`[裸]` = 测试零引用。

| # | 模块 | 预估函数 | 配对执行路径 | 现状 | 该补什么断言 |
|---|---|---|---|---|---|
| 1 | `market_sim` | `tender_bid_preview` | `bid_tender_order` | [单侧] | 预估 `bid_total` == 下单后实际扣款额；预估 `gross_rev` == 结算入账 |
| 2 | `market_sim` | `order_fulfill_preview` | `fulfill_all_ready_orders` / `restock_and_fulfill_order` | [单侧] | 预估 `gross_rev` == 订单结算实收；预估渠道费 == `month_ledger` 对应桶增量 |
| 3 | `market_sim` | `distributor_quote` | `distributor_offers` | [单侧] | 预估报价 == 签约实际条款（费率/抽成/单价） |
| 4 | `market_sim` | `bulk_restock_plan` | `execute_bulk_restock` | [单侧] | 预估总成本 == 实际现金减少；预估各品类数量 == 入库数量 |
| 5 | `market_sim` | `_apply_restock_plan` | `execute_bulk_restock` | [裸] | 内部计划函数：与 4 合并断言 |
| 6 | `market_sim` | `_preview_next_awareness` | `_estimate_product` | [裸] | 内部预估：awareness 增量 == 结算后实际 awareness |
| 7 | `market_sim` | `_add_demand_plans` | `settle_monthly_market` | [裸] | 需求加成 == 实际销量 |
| 8 | `market_sim` | `_estimate_product` | `estimate_catalog_batch` / `estimate_catalog_economics` | [裸] | 单品预估 == 批量汇总（**层级一致性**，防"单品对、批量错"） |
| 9 | `market_sim` | `estimate_catalog_batch` | — | [裸] | 批量汇总 == 各单品之和 |
| 10 | `market_sim` | `estimate_catalog_economics` | — | [裸] | 同上，聚合层 |
| 11 | `market_sim` | `estimate_ad_roi` | `settle_company_ad_monthly` | [单侧] | 预估 ROI == 实际销量/知名度增量 |
| 12 | `market_sim` | `preview_overflow_after_channel` | `_settle_distributors_monthly` | [单侧] | 预估溢出量 == 实际溢出量 |
| 13 | `estate_sim` | `emergency_liquidation_plan` | `execute_emergency_liquidation` | **[已覆盖]** `run_tests.gd:2470-2476`（3 条：proceeds / after_cash / 处置清单） | ✅ 已达标，作为**范式样板** |
| 14 | `estate_sim` | `property_quote` | `buy_landmark` / `develop_vacant_land` | [单侧] | 预估总价 == 实际扣款；含税费项一致 |
| 15 | `estate_sim` | `estimate_sale_price` | `_sale_before_levy` | [单侧] | 预估售价 == 成交价；增值税单列正确 |
| 16 | `estate_sim` | `mortgage_quote` | `mortgage_owned_site` | [单侧] | 预估贷款额/利率 == 实际放款 |
| 17 | `estate_sim` | `estimate_repurpose_cost` | `repurpose_owned_site` | [裸] | 预估改造成本 == 实际扣款 |
| 18 | `estate_sim` | `estimated_full_rental_income` | `settle_monthly_tenants` | [单侧] | 预估月租 == 实际租金入账 |
| 19 | `capital_short_sim` | `na_ipo_preview` | `execute_na_ipo` | [裸] | 预估 `net_raise` == 实际到账；`dilute_pct` == 实际外部股比变化 |
| 20 | `capital_short_sim` | `vc_term_sheet_preview` | `sign_strategic_vc` | [裸] | 预估投资额/条件 == 签约实际 |
| 21 | `capital_short_sim` | `privatize_delist_preview` | `privatize_delist` | [裸] | 预估回售价 == 实际回款 |
| 22 | `capital_short_sim` | `short_war_card_preview` | `play_short_war_card` | [裸] | 预估战卡收益/代价 == 实际 |
| 23 | `stock_sim` | `share_buyback_preview` | `execute_share_buyback` | [单侧] | 预估 `cost` == 实际扣款；`add_shares` == 实际股数 |
| 24 | `stock_sim` | `secondary_offering_preview` | `execute_secondary_offering` | [单侧] | 预估募资额 == 实际；摊薄 == 实际 |
| 25 | `stock_sim` | `annual_dividend_preview` | `distribute_annual_dividend` | [裸] | 预估分红总额 == 实际派发 |
| 26 | `stock_sim` | `_buyback_plan` | `share_buyback_preview` / `execute_share_buyback` | [裸] | 内部计划：与 23 合并 |
| 27 | `stock_sim` | `_estimate_recent_monthly_rev` | `ipo_guidance_info` | [裸] | 预估营收 == 实际近月营收 |
| 28 | `talent_sim` | `poach_offer_preview` | `submit_poach_offer` | [单侧] | 预估报价 == 实际支出（现金+声望） |
| 29 | `talent_sim` | `poach_approach_preview` | `approach_poach_target` | [裸] | 预估成功率 == 实际结果 |
| 30 | `talent_sim` | `salary_raise_preview` | `raise_salary` | [单侧] | 预估加薪后月薪 == 实际（注意：必须走 `TalentSim.effective_monthly_salary` 单一入口，见 PITFALLS `[exec/single-salary-entry]`） |
| 31 | `talent_sim` | `stabilization_preview` | `raise_salary` | [单侧] | 预估维稳成本 == 实际 |
| 32 | `operations_sim` | `estimate_project_cost` | `start_project` | [单侧] | 预估总成本 == 实际扣款；分期 == 实际 |
| 33 | `operations_sim` | `predecessor_preview` | `start_project` / `project_launch_forecast` | [单侧] | 预估前置条件/继承度 == 实际生效 |
| 34 | `operations_sim` | `cross_category_reuse_preview` | `start_project` | [单侧] | 预估复用抵扣 == 实际 |
| 35 | `operations_sim` | `estimate_project_monthly_step` | `start_project` | [裸] | 预估月进度 == 实际月进度 |
| 36 | `operations_sim` | `estimate_patent_license_offer` | `license_out_product_patent` | [单侧] | 预估授权费 == 实际 |
| 37 | `operations_sim` | `preview_project_init_progress` | `start_project` | [单侧] | 预估初始进度 == 实际 |
| 38 | `rivalry_sim` | `ma_buyout_preview` | `acquire_rival` | **[已覆盖]** `acquisition_balance_test` 9 条 | ✅ 已达标 |
| 39 | `rivalry_sim` | `estimate_lawsuit_outcome` | `resolve_lawsuit` | [单侧] | 预估胜率/赔偿 == 实际 |
| 40 | `turn_engine` | `repayment_preview` | — | [单侧] `acquisition_balance_test:194` | 预估月供 == 实际扣款 |

### 1.3 无配对的 11 个 —— 判定为「纯展示型预估」，**不纳入一致性断言，但纳入另一条守卫**

这些函数**没有对应的 execute 路径**（执行侧是重算而非复用），强行写一致性断言会得到**恒真断言**（详见 §2.4）。

| # | 模块 | 预估函数 | 无配对原因 | 正确处置 |
|---|---|---|---|---|
| 41 | `market_sim` | `estimate_catalog_batch` | 聚合展示 | 见 §1.2 #9（与单品做**层级**一致） |
| 42 | `market_sim` | `estimate_catalog_economics` | 聚合展示 | 见 §1.2 #10 |
| 43 | `estate_sim` | `property_quote`（二次调用） | 已被 #14 覆盖 | 避免重复计数 |
| 44 | `silicon_valley_sim` | `sv_opening_quotes` | `open_silicon_valley` 是**多选报价**，玩家选哪档取决于 UI 选择 | 改为「报价列表每一档都可签约且金额 == 签约扣款」的**参数化**断言 |
| 45 | `silicon_valley_sim` | `estimate_blueprint_cost` | `start_sv_blueprint` | 补一致性断言（升级为 §1.2 类目） |
| 46 | `industry_sim` | `estimate_alliance_fund` | `_check_standard_war_triggers` | 补一致性断言 |
| 47 | `empire_sim` | `savings_preview` | `settle` | 补一致性断言 |
| 48 | `exec_meeting` | `plan` | `settle`（会议决议） | 补一致性断言 |
| 49 | `turn_engine` | `estimate_monthly_fixed_cost` | `advance_month` | 补一致性断言（预估固定成本 == 实际 `last_turn_breakdown["fixed_cost"]`） |
| 50 | `trade_contracts` | `quote` | `sign_contract` | 补一致性断言 |
| 51 | `global_trade_sim` | `quote_all_lanes` | `dispatch_shipment` | 补一致性断言 |

> **裁决**：11 个"无配对"中，**7 个（#45–#51）实际存在对应执行路径**，只是执行侧**重算而非复用** —— 这正是"商圈折扣断裂"事故的结构（两侧各自算一遍，漂移无人发现）。这 7 个**必须**补一致性断言。剩余 4 个（#41–#44）是真正的聚合/多选展示型。

---

## 2. 断言设计原则（如何写才不脆）

### 2.1 三档容差判定标准 —— 核心裁决

| 档 | **适用场景** | 判定标准 | 写法 |
|---|---|---|---|
| **T1 逐值相等**<br>容差 = **0** | ① **整数金额**（现金、贷款额、募资额、成本、租金、分红）<br>② **玩家被承诺的数字**（UI 上写明的报价、抽成率、摊薄比例）<br>③ **整数计数**（股数、库存量、级数）<br>④ **账桶增量**（`month_ledger` 各桶） | 值是整数且由同一表达式派生 ⇒ 纯搬移后必然逐位相同 | `_assert(preview.cost == after_cash_delta, "...")` |
| **T2 浮点容差**<br>容差 = **1e-9**（相对） | 仅当：值是 `float` 且**经过多次浮点运算**（如 ROI、有效税率、复合增长系数） | 值必须**真的是 float**（`typeof(x) == TYPE_FLOAT`）且**不经过 `round()`/`int()`** | `_assert(abs(a - b) <= 1e-9 * max(1.0, abs(b)), "...")` |
| **T3 不做数值断言**<br>改断言**不变量** | ① 预估与实算**故意不等**（预估含风险折价、实算含随机项）<br>② 值是**概率/期望**（`estimate_lawsuit_outcome`、胜率）<br>③ 值是**布尔/枚举**（`can_acquire`、`eligible`、`available`） | 存在**随机源**或**明确的语义不等** | 断言**结构不变量**：`_assert(pv.can_acquire == actual_ok, "...")`；概率则断言**区间**：`_assert(0.0 <= pv.win_rate <= 1.0)` |

### 2.2 T3 的"随机源"判定规则 —— 如何客观判定某个预估是否含随机

**不要靠人判断**。用以下**可机械执行**的三步法：

```
Step 1  取预估函数体，检查它是否读取了任何随机源：
        - 传入参数含 `rng: RandomNumberGenerator`
        - 函数体内出现 `randi` / `randf` / `randf_range` / `rnd`
        - 函数体调用了另一个含随机源的函数（递归展开，深度 ≤ 3）
Step 2  检查调用链上是否跨越了 RandomNumberGenerator 的创建点：
        - `turn_engine.gd:555`  `rng.seed = state.rng_seed + state.turn_index * 7919 + 17`
        - 若预估函数在**月结 rng 作用域之外**被调用 ⇒ 无随机 ⇒ 可用 T1
Step 3  检查预估结果是否带 "range/bucket" 语义：
        - 键名含 `min`/`max`/`range`/`low`/`high`/`estimate`/`approx`/`expected`
        - 或函数名含 `estimate`/`forecast`/`expected`
        ⇒ 命中则强制 T3（结构不变量），即使它当前恰好无随机
```

**实测要点**：本工程绝大多数预估是**确定性纯函数**（吃 state + 参数，返回字典），因此 **T1 是主力档**。已确认带随机/概率语义的仅 `estimate_lawsuit_outcome`（诉讼胜率）→ 归 T3。

### 2.2.1 ⚠️ 本工程的 RNG 拓扑（实测，影响 B7 顺序断言的覆盖范围）

**实测结论：core 内共有 11 个 `RandomNumberGenerator.new()` 经济随机点**（不含 `audio_synth.gd` 的 3 个纯音频 RNG）。**全部**由 `state.rng_seed` + 固定公式确定性播种：

| # | 位置 | 种子公式 | 归属流 |
|---|---|---|---|
| 1 | `turn_engine.gd:555` | `state.rng_seed + state.turn_index * 7919 + 17` | 月结主 RNG |
| 2 | `turn_engine.gd:182` | `seed_val + 909` | 开局初始化 |
| 3 | `market_sim.gd:920` | `state.rng_seed + state.turn_index * 1997 + prod_id * 37` | 订单生成 |
| 4 | `market_sim.gd:992` | 同上（另一分支） | 订单生成 |
| 5 | `market_sim.gd:3380-3382` | `state.rng_seed + state.turn_index * 131 + order_id * 37` | **加价冲标掷点（⚠️ 条件播种，见下）** |
| 6 | `industry_sim.gd:399` | `state.rng_seed + state.turn_index * 6131 + 29` | 标准战 |
| 7 | `operations_sim.gd:1886` | `state.rng_seed + state.turn_index * 3571 + proj_id * 97` | 项目结算 |
| 8 | `v38_strategy_sim.gd:523` | `state.rng_seed + state.turn_index * 313 + 77` | 战略选择 |
| 9 | `npc_event_sim.gd:748` | `state.rng_seed + state.turn_index * 7919 + state.next_generic_talent_id * 131 + refresh_seq * 4999` | 人才刷新 |
| 10 | `rival_ai_sim.gd:258` | `state.rng_seed + 198401` | 开局友商 |
| 11 | `stock_sim.gd:12` | `state.rng_seed + 4242` | 股市初始化 |

**⚠️ 第 5 条是条件播种，不是独立流**（`market_sim.gd:3380`）：
```gdscript
var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
if rng == null:
    r.seed = state.rng_seed + state.turn_index * 131 + order_id * 37
```
⇒ 只有在**传入 `rng == null`** 时才新建并播种；否则**直接复用传入流**（不播种）。
⇒ **实现规格要求**：该处的消费应**归属到传入 `rng` 所属的流**，**不得单列为第 12 条流**。若按"11 个创建点"机械展开，会凭空造出一条不存在的流。

**⇒ 关于 `audio_synth.gd` 的 3 处（确认排除）**：
- `:62` `_sfx_rng` → `:259` 调 `randomize()` ⇒ **非确定性**，但**仅影响音效变化，不进游戏状态**
- `:930` → `rng.seed = int(norm_kind.hash()) ^ 1597463007`；`:1228` → `String(era_key).hash()` ⇒ **hash 派生**，非经济
- **全 core 无 `randomize()`**（唯一一处在 `audio_synth`）⇒ **11 条经济流全部确定性成立**

**这一拓扑对守卫设计有直接后果（很重要）**：

| 保护对象 | 守护机制 | 理由 |
|---|---|---|
| **12 条种子公式里的常数**（7919 / 17 / 1997 / 37 / 6131 / 29 / 3571 / 97 / 313 / 77 / 131 / 4999 / 4242 / 198401 / 909 …） | ✅ **`check_numeric_drift.py` 已能覆盖** —— 它们是**数字字面量** | 改种子常数 = 改字面量 = 漂移守卫直接报红。**这一层不需要额外的顺序断言** |
| **每条流内部的消费顺序**（同一流内 `rng.randf()` 调用次序） | ⚠️ **需要独立顺序断言** | 集合比对对顺序不敏感：同一流内两次 `randf()` 互换，**字面量集合完全不变** ⇒ 漂移守卫全绿，但随机结果已变 |
| **流之间的归属**（某次消费从哪条流取数） | ⚠️ **需要独立顺序断言** | 把 `rng` 从 A 流换成 B 流，数值可能变但字面量不变 |

**⇒ 修正我先前给架构师的口径**：我曾说"`turn_engine.gd:555` 是唯一 rng 创建点，顺序断言只需覆盖 `advance_month` 作用域"—— **这是错的**。实测是 **11 个创建点**（其中 1 个是条件播种的兜底分支 ⇒ **实际独立流为 10 条 + 1 个兜底**）。

**⇒ 修正后的 B7 顺序断言规格**：
1. **不需要**全工程扫描所有 `randf()` 调用点 —— 只需**按流分组**断言每条流的**消费序列**（按调用点顺序记录的**序号列表**）；
2. 每条流的断言形态：固定种子 + 固定状态 ⇒ 记录该流的**消费序列指纹**（如 `["randf@1350","randf@1368",...]`），重构后逐项比对；
3. **建议实现方式**：在每条流的**随机消费点**旁插入一个**计数器自增**（`rng_consume_counter[stream_id] += 1`）+ 一个**记录消费序号的数组**，然后断言数组内容不变。这样**消费顺序变化 = 数组内容变化 = 断言变红**，而消费点增删也会被捕获。
4. **指纹标识格式（三段式，且 `#N` 必须锚定在行内）**：
   ```
   "randf_range@market_sim.gd:1204#2"
                 ^文件        ^行号 ^该行内第几次出现
   ```
   **⚠️ `#N` 必须是"该行内第 N 个 rng 消费调用"，不能是"该文件内累计第 N 个"**。
   理由：`market_sim.gd` 有 13 个消费点，若序号跨行累加，**任何一行增删调用都会导致其后所有行的指纹全部偏移** ⇒ 噪音极大、无法定位。
   锚定在行内 ⇒ 单行增删只影响该行指纹。
   （`market_sim.gd:1204` 一行内有 2 个 `rng.randf_range` 调用 —— `drift = ... if is_legacy_hw else ...` ⇒ 这就是必须带 `#N` 的原因；只记 `文件:行号` 无法区分次序。）
5. **成本可控**：11 条流（10 条独立流 + 1 个兜底分支），平均每流 2–6 个消费点 ⇒ 指纹总量约 **40–70 项**，比"全工程扫描 `randf()`"小一个量级。
6. **⚠️ 基线文件必须带口径元数据**（与 `baseline_graph.json` 的 `edge_rule` 规矩一致）：
   ```json
   {
     "rng_scan_rule": "<如何定位 rng 消费点>",
     "stream_rule":   "<如何划分流>",
     "rng_streams":   { "<stream_id>": ["randf_range@market_sim.gd:1204#2"] }
   }
   ```
   守卫启动时须断言 `baseline.rng_scan_rule == GUARD_RNG_SCAN_RULE` 且 `baseline.stream_rule == GUARD_STREAM_RULE`，**不一致直接报错退出（而非静默重算基线）**。
   理由：口径变了而基线没记录 ⇒ 守卫会静默重算基线并放行 ⇒ 这是在 `check_core_architecture.py` 的 `edge_rule` 上已经防过一次的同类坑。

**⇒ 对本套件（preview↔execute）的影响**：由于 11 条流的种子全是 `state.rng_seed` + 固定公式，**预估函数几乎不可能含随机**（它们不吃 rng 参数）。实测 51 个预估函数中，**无一接受 `rng` 参数** ⇒ §2.2 的 T3 判定在实践中只会命中 `estimate_lawsuit_outcome`（概率语义，非随机流）。

### 2.3 断言的"三明治"结构 —— 每个配对断言必须同时锁三件事

**这是防止"写了恒真断言"的核心设计。** 单一 `_assert(pv.cost == delta)` 有两种失效方式：
- 恒真（两边都取不到有效值 → `null == null`）
- 假绿（断言写错字段名 → 永远不触发）

因此每个配对断言**必须三件套**：

```gdscript
# ① 有效性：断言字段真实存在且非 null（防空值恒真）
_assert(pv.has("cost") and int(pv.get("cost", -1)) >= 0,
        "[PX-12] share_buyback_preview.cost must be a real amount")

# ② 非平凡性：断言预估值落在合理区间（防"永远是 0"的退化实现）
_assert(int(pv.get("cost", 0)) > 0,
        "[PX-12] share_buyback_preview.cost must be > 0, got %d" % int(pv.get("cost", -1)))

# ③ 一致性：断言预估 == 实际（核心）
_assert(int(pv.get("cost", -1)) == actual_delta,
        "[PX-12] preview cost %d != actual cash delta %d" % [...])
```

**断言编号规范**：`[PX-<域>-<序号>]`，例 `[PX-MKT-07]`。便于：
- 失败时直接定位域
- **mutation 自检**时能精确声明"改坏哪一条 → 哪一条必须变红"

### 2.4 无配对函数的正确处置 —— 为什么不能硬凑一致性断言

对 `sv_opening_quotes` 这类**多选报价**，若写"预估 == 实算"会得到：
```
_assert(pv["quotes"][0]["price"] == after_cash_delta)  # 恒真或恒假，取决于玩家选了哪档
```
因为**玩家选哪档**是 UI 输入，不是预估函数能决定的。正确做法是**参数化断言**：对报价列表的**每一档**分别构造状态并断言该档金额 —— 即"报价里列出来的每一档都必须真的能兑现"。

**这是比"preview == execute"更强的契约**，且能捕获"报价列表里有一档是骗人的"这类真实缺陷。

### 2.5 层级一致性（D1 的 #8/#9/#10）

`market_sim` 有三层：`estimate_catalog_economics`（总）→ `estimate_catalog_batch`（批量）→ `_estimate_product`（单品）。
**必须断言"总 == 各部分之和"**，否则会出现"单品对、批量错"而单侧断言全部通过。这是 D1 域的核心断言。

---

## 3. 落点：放哪里

### 3.1 裁决：**新增独立套件 `tests/preview_execute_consistency_test.gd`**

| 候选 | 评价 |
|---|---|
| **独立新套件** ✅ | ① **CI 时长可控**：独立套件可被 `run_all_tests.ps1` 与 `ci.yml` 各自单独计时，不拖长现有 20 套中任何一套 ② **失败定位清晰**：域编号 `[PX-MKT-07]` 一眼看出是市场域 ③ **不污染既有套件的断言基线**：现有 20 套的 `passed=` 计数是 M0 断言预算的基数，混入会打乱 ④ **可独立 mutation 自检** ⑤ 语义内聚：这 51 个预估函数横跨 16 个模块，没有一个现有套件是它们的自然归属 |
| 并入 `deep_qa_suite` | ❌ 该套件已 1102 断言，再加 ~200 条会淹没原有失败定位；且 `deep_qa_suite` 超时已放宽到 150s |
| 并入 `p1_regression` | ❌ 该套件会写/删真实存档槽 3（`SLOT3_PATH`），耦合风险高；且它超时仅 45s |
| 按域拆成 4 个套件 | ❌ 过度设计。CI 套件数已从 9 → 20，再加 4 个到 24 套，边际收益低于运维成本 |

### 3.2 命名与规模

- 文件：`tests/preview_execute_consistency_test.gd`
- 套件名（`run_all_tests.ps1` 的 `$suites` Name 字段）：`preview_execute_consistency`
- 输出格式（沿用现有约定，见 `tests/` 内多个套件）：
  ```
  print("PREVIEW_EXECUTE_RESULTS: passed=%d failed=%d" % [_passed, _failed])
  print("[SUITE_COMPLETE]")
  quit(0 if _failed == 0 else 1)
  ```
- **预估规模：约 47 条断言**（40 个配对函数中 13 个已达标 → 新增 27 个配对 × 3 条三明治 = 81，加 7 个重算型配对 × 2-3 条 = 约 20，加层级一致性 6 条）→ **约 105–110 条**
  ⇒ 对 CI 时长影响可忽略（对比 `mobile_panels_test` 单套 9449 条）
- **超时建议**：`[Math]::Max($TimeoutSec, 90)`（远低于 `mobile_panels_test` 的 120s）

### 3.3 接入点（两处，必须都加）

```
godot_v2/run_all_tests.ps1        → $suites 数组新增一条
.github/workflows/ci.yml          → for suite 列表新增一条（与本地 runner 保持集合相等 —— 这是 M0 的 A1 判据）
```

### 3.4 断言预算归位（重要）

新增套件后，总断言数从 16837 增至约 **16945**。
**`perf-baseline.json` 的 `min_automated_assertions` 必须同步上调**，否则 CI 会因"总数超过下限"而误判（当前下限 16000，余量 837，新套件后仍 ≥16000，**暂时不冲突**，但余量会被吃掉）。

> ⚠️ 建议：**先加套件并跑通，再把下限一次性调到实测值**（约 16945），留 ~5% 余量。顺序颠倒会导致"下限高于实际"→ CI 立即红。

---

## 4. 验收：如何证明断言"有效"而非"恒真"

### 4.1 验收判据（可自动判定）

| # | 判据 | 判定方式 |
|---|---|---|
| **V1** | 40 个配对预估函数**全部**有一致性断言 | 脚本比对：预估函数清单 × 断言编号覆盖表，**零缺失** |
| **V2** | 每个一致性断言是**三明治结构**（有效性 + 非平凡性 + 一致性） | 静态检查：新套件中每个 `[PX-*]` 断言块必须同时含 3 条 `_assert` |
| **V3** | **恒真断言数为 0** | **变异测试（mutation self-check）** —— 见 §4.2 |
| **V4** | 7 个"重算型"配对（执行侧重算而非复用）已覆盖 | 清单点名核对 |
| **V5** | 层级一致性（D1 三层）已断言 | 清单点名核对 |
| **V6** | 新套件独立可跑、独立可红 | `godot --headless -s res://tests/preview_execute_consistency_test.gd` 单独执行 exit 0；人为破坏后 exit 1 |
| **V7** | 断言总数变化已反映到预算下限 | `perf-baseline.json` 下限 ≥ 新实测总数 |

### 4.2 变异自检（mutation self-check）—— **这是 V3 的执行方式，也是本规格最重要的一条**

**做法**：在**不提交**的前提下，对每个域各挑 1 个预估函数，故意改坏它的返回值，验证对应断言变红。

**必须包含的 5 个代表性变异**（覆盖不同失效模式）：

| # | 变异内容 | 期望结果 | 验证的失效模式 |
|---|---|---|---|
| **M1** | `market_sim.order_fulfill_preview` 的 `gross_rev` 改为 `+1` | `[PX-MKT-02]` 一致性断言红 | 金额口径漂移 |
| **M2** | `estate_sim.mortgage_quote` 的贷款额改为 `*2` | `[PX-EST-04]` 红 | 金额口径漂移（不同域） |
| **M3** | `stock_sim.share_buyback_preview` 的 `cost` 改为 `cost + 1000` | `[PX-STK-01]` 红 | 金额口径漂移（另一个域） |
| **M4** | `capital_short_sim.na_ipo_preview` 的 `net_raise` 改为 `net_raise * 0.9` | `[PX-CAP-01]` 红 | 预估侧被改坏（**注意**：此处 execute 侧复用 preview，所以两者一起变，一致性断言**不会红** —— 这是"复用型"配对的固有盲区，见 §4.3） |
| **M5** | `operations_sim.estimate_project_cost` 的成本改为 `+5000` | `[PX-OPS-01]` 红 | 预估侧被改坏（重算型 → 会红） |

**M4 是一个重要发现**：对**复用型**配对（执行路径直接调用预估函数取结果），改坏预估会**同时**改坏实算 ⇒ 一致性断言**恒绿**。

> ⇒ 这类配对的一致性断言只能锁住"**预估被谁复用**"这个结构事实，**锁不住数值本身**。
> **对复用型配对，必须额外断言"预估函数返回的数值 == 玩家在 UI 上看到的数值"**（UI 侧读的是同一个 preview ⇒ 也恒绿）。
> **结论**：复用型配对的一致性断言价值在于**捕获"执行侧绕过预估、自行重算"**（即"商圈折扣断裂"事故的真正形态 —— 两侧各自算一遍）。而捕获"预估值本身算错"需要**基准值断言**（golden value），属于另一类，见 §4.4。

### 4.3 对复用型/重算型的分类 —— 决定断言形态

| 类型 | 定义 | 一致性断言能捕获 | 捕获不了 | 断言形态 |
|---|---|---|---|---|
| **复用型**<br>（execute 复用 preview） | `execute_na_ipo` 内部调 `na_ipo_preview` 取 `net_raise` | ✅ 执行侧绕过预估、自行重算（**商圈折扣事故的真正形态**）<br>✅ 预估被改坏时**若执行侧有独立校验** | ❌ 预估本身算错（两侧同时错） | 一致性断言 + **锁定"执行侧确实复用了预估"**（如断言执行返回值中该字段 == preview 字段） |
| **重算型**<br>（execute 独立重算） | `estimate_project_cost` 与 `start_project` 各算一遍 | ✅ 两侧漂移（**最危险，一致性断言价值最大**）<br>✅ 预估本身算错 | — | 一致性断言（**主力价值所在**） |

**实测分布**：40 个配对中，**重算型是主流**（`operations_sim` 全部、`estate_sim` 大部分、`talent_sim` 全部都是两侧各自算）⇒ **一致性断言在本工程价值很高**，因为重算型正是漂移温床。

#### 4.3.1.1 第三个维度：**是否涉及玩家可见的现金/数值扣减**（架构侧实测补充，已复核）

架构侧按现金相关路径实测了 6 组配对，结论：**凡涉及现金扣减的，全部是复用型**。我独立复核确认：

| 预估 | 执行 | 复用？ | 执行内现金写点 |
|---|---|---|---|
| `emergency_liquidation_plan` | `execute_emergency_liquidation` | ✔ 复用（`var plan := emergency_liquidation_plan(...)`，逐项按 `plan` 扣款） | 2 |
| `mortgage_quote` | `mortgage_owned_site` | ✔ 复用 | 1 |
| `available_bridge_loan_cap` | `execute_bridge_loan` | ✔ 复用 | 1 |
| `tender_bid_preview` | `bid_tender_order` | ✔ 复用（`var pv := tender_bid_preview(...)` → `pv["bid_unit_price"]`） | 0 |
| `order_fulfill_preview` | `restock_and_fulfill_order` | ✔ 复用（`var rcost: int = int(pv["restock_cost"])`） | 1 |
| `property_quote` | `buy_landmark` | ✔ 复用 | 2 |

**⇒ 这不与"重算型是主流"冲突，而是补上了第三个维度**：

| 维度 | 取值 | 对断言的影响 |
|---|---|---|
| **D1 计算结构** | 复用型 / 重算型 | 决定断言能抓什么（§4.3） |
| **D2 是否涉及现金扣减** | 是 / 否 | **决定"能否改成复用型"** |
| **D3 是否含随机** | 是 / 否（51 个预估中 0 个含 rng 参数） | 决定容差档位（§2.1） |

**⇒ 组合后的产品侧裁决（三条）**：

1. **纯预估类**（项目成本评估、售价预测 —— `operations_sim` / `talent_sim` / `estate_sim` 大部分）⇒ 用**一致性断言**防漂移。它们**不改现金**，所以断言失败不涉及"改玩法"。
2. **扣减类**（一切产生现金流的路径）⇒ **必须用复用型结构**，即 execute 复用 preview 取值后再扣款。
   **理由（这是关键）**：在"禁止改玩家可见数值"这条硬约束下，**扣减类路径不能靠"改成复用"来修一致性** —— 因为"改成复用"如果 preview 本身算错了，扣款金额就变了，**改复用结构 = 改数值**。
   ⇒ 所以扣减类的正确解法是 **B3/B4 收口时就把"复用"作为硬约束写进契约**（execute 必须复用 preview 的哪个字段，逐条登记），**而不是事后靠一致性断言去发现**。
3. **架构侧"不需要新增『预估型写入口』概念"的结论成立** —— 因为现金相关路径**已经**是复用型结构，`apply_cash` 落在这些路径上**天然不会产生"execute 绕过预估、自行重算"的漂移**。收口只改变"扣款从哪一行代码发起"，**不改变扣款金额** ⇒ 不违反"禁止改玩家可见数值"。
   ⇒ **这条直接支撑 B4 的可行性**：现金收口是**纯结构变更**、不是数值变更。
4. **但复用型有个已知盲区**（§4.3）：复用型**抓不到"preview 本身算错"** ⇒ 扣减类路径还需要 §4.4 的**基准值守卫**。**这条与第 2 点叠加后更重要**：既然扣减类不能改结构，就必须靠基准值守卫守住"preview 本身算错"这一层。

**⇒ 综合结论（写进本规格 §2.5 与架构侧 B3 契约）**：

| 路径类别 | 结构约束 | 防漂移手段 |
|---|---|---|
| 扣减类（现金/数值） | **execute 必须复用 preview**（逐条登记复用哪个字段） | 契约约束 + **基准值守卫**（§4.4） |
| 纯预估类 | 不约束 | **一致性断言**（本套件主体） |

**⇒ 关于架构侧提出的"基线固化可共用同一份基线文件"**：赞同。基准值守卫（§4.4）与 B7 的 RNG 流指纹**共用同一份基线文件**是合理的 —— 两者都是"固定种子/固定状态 ⇒ 固定输出 ⇒ 逐项比对"的同一机制。建议基线文件结构统一为：
```json
{
  "golden_values": { "<func>": { "<key>": <value> } },
  "rng_streams":   { "<stream_id>": ["randf@1350", "randf@1368"] }
}
```

#### 4.3.1 已核验的标杆案例：`order_fulfill_preview` → `restock_and_fulfill_order` / `fulfill_order`（**混合型**）

这是"商圈折扣断裂"的事故原型，也是本规格断言形态的样板。**实测逐行核验**（以下为代码事实，非推断）：

| 字段 | `order_fulfill_preview`（`:3443`） | 执行侧 | 关系 |
|---|---|---|---|
| `gross_rev` | `_sale_revenue(qty, net_unit, is_saas)` | `fulfill_order`：`var rev := _sale_revenue(qty, net_u_od, is_saas_od)` | ✅ **共用 helper** |
| 单价 | `order_net_unit_price(target, is_ag_pv, unit_price, od)` | `order_net_unit_price(target, is_ag_od, unit_price, od)` | ✅ **共用 helper** |
| `cloud_cost` | `_cloud_cost(gross_rev)` | `_start_subscription` 内部 `var cost := _cloud_cost(rev)` | ✅ **共用 helper**（**我先前误判为"不同源"，已更正**） |
| `restock_cost` | preview 自行计算 | `restock_and_fulfill_order`：`var rcost: int = int(pv["restock_cost"])` | ✅ **复用 pv** |
| **`net_gain`** | `gross_rev - restock_cost - cloud_cost` | **执行侧从不计算** | ❌ **纯 preview 独有** |
| **`true_profit`** | `gross_rev - total_cogs - cloud_cost` | **执行侧从不计算** | ❌ **纯 preview 独有** |
| `total_cogs` | `existing_cogs + restock_cost` | **执行侧从不计算** | ❌ **纯 preview 独有** |

**⇒ 关键发现（修正了我先前的判断）**：

1. **这个配对的三个"共用"字段（`gross_rev` / `cloud_cost` / 单价）全部共用 helper** ⇒ 断言它们"预估 == 实际"会**恒绿**（写出来也是白写）。
2. **真正的风险不在共用字段，而在 preview 独有的三个复合字段**：`net_gain` / `true_profit` / `total_cogs` —— 它们是**玩家在 UI 上看到的"这笔生意赚多少"**，而执行侧**从不算它们**。执行侧只记 `record_ledger("own_sw_order_rev", rev)` 这样的**毛收入**，**从不算净利**。
   ⇒ **后果**：账桶体系里**没有"净利"桶**。玩家看到的净利（preview 的 `net_gain`）与账本记录的毛收入之间，**没有任何机器可校验的桥**。这正是"商圈折扣断裂"能长期潜伏的结构 —— 断裂发生在 preview 内部的减法链上（`gross_rev - restock_cost - cloud_cost`），而执行侧完全不知情。
3. **净现金变动是唯一能跨越这道桥的量**：`state.cash` 的净变化 = 毛收入 − 补货成本 − 云成本 − 其它成本。

**⇒ 由此得出的断言形态（这是本规格最重要的一条设计规则）**：

> **断言必须锁在"执行侧真实发生过的量"上 —— 账桶增量 / 净现金变动 / 最终 state 字段。**
> **禁止**断言两侧共用 helper 的中间量（`gross_rev` / 单价 / `cloud_cost`）⇒ 恒真，白写。
> **禁止**断言执行侧根本不计算的 preview 独有字段（`net_gain` / `true_profit` / `total_cogs`）⇒ 无法比较，会写成恒真或恒假。
> **正确做法**：把 preview 独有的复合值**在断言里重新组合**，与**执行侧可观测的量**对比：
> ```gdscript
> # [PX-MKT-02] 订单预估 ↔ 实收一致性
> var pv := MarketSim.order_fulfill_preview(st, od)
> var cash_before := st.cash
> var res := MarketSim.fulfill_order(st, int(od["id"]))
> # ① 有效性
> _assert(bool(pv.get("valid", false)), "[PX-MKT-02] preview.valid must be true")
> # ② 非平凡性（净利必须为正，否则说明预估退化了）
> _assert(int(pv.get("true_profit", 0)) > 0, "[PX-MKT-02] preview.true_profit must be > 0")
> # ③ 一致性：账桶毛收入 == 预估毛收入（两侧共用 helper，但账桶是执行侧真实行为，仍值得锁）
> _assert(int(st.month_ledger.get("own_sw_order_rev", 0)) - bucket_before
>         == int(pv.get("gross_rev", -1)),
>         "[PX-MKT-02] ledger gross != preview.gross_rev")
> # ④ 一致性：净现金变动 == 预估的 (毛收入 - 补货成本 - 云成本)  ← 这条才是真正有价值的
> _assert((st.cash - cash_before)
>         == int(pv.get("gross_rev", 0)) - int(pv.get("restock_cost", 0)) - int(pv.get("cloud_cost", 0)),
>         "[PX-MKT-02] net cash delta != preview net_gain composition")
> ```

**推广规则（写进实现规范）**：

| 断言目标 | 是否有效 | 理由 |
|---|---|---|
| 账桶增量 | ✅ **有效** | 执行侧真实行为，且**跨函数**（preview 值 vs 账桶值） |
| 净现金变动 | ✅ **最有效** | 唯一跨越"毛收入 ↔ 净利"缺口的可观测量 |
| 最终 state 字段 | ✅ **有效** | 同上 |
| 两侧共用 helper 的中间量 | ❌ **恒真，白写** | 共用 helper ⇒ 改任一侧另一侧跟着变 |
| preview 独有复合字段（`net_gain` 等） | ❌ **无法比较** | 执行侧从不算 ⇒ 只能与自身比 = 恒真 |

**⚠️ 这条规则使本配对的断言形态从"3 条"变为"4 条"**，且第 ④ 条是**唯一**能捕获"商圈折扣断裂"型缺陷的断言 —— 因为断裂发生在 preview 内部的减法链上，只有"净现金变动 == 预览的减法组合"能把它暴露出来。

**⇒ 由此得到一条工程级发现（已与架构侧交叉复核并**修正表述**）**：

> **精确表述（架构侧实测修正后采纳）**：三个成本分量**其实都进了账桶** ——
> 毛收入 → `own_sw_order_rev`/`own_hw_order_rev`/`agency_order_rev` + `sales_revenue`；销售成本 → `sales_cogs`；补货成本 → `inventory_purchase`；云成本 → `operating_expense`（`market_sim.gd:3427`）。
> ⇒ **所以问题不是"账本缺字段"，而是"账本缺【逐笔关联维度】"** —— 月度层面有桥（`turn_engine.gd:726` 的 `gross_profit = sales_revenue - sales_cogs` 是**月度**推导，可机器校验），**逐笔层面无桥**（`net_gain`/`true_profit` 只存在于 preview 对象 `market_sim.gd:3480/3481` 与 UI）。
> ⇒ 且云成本混在 `operating_expense` 里（该桶另有 81 处日常费用）⇒ **月度层面也不可分离**。

**⇒ 修正后的结论与落点（重要，与初版不同）**：
- **初版表述**："账桶只记毛额，不记净利" ⇒ 落点是**数据模型缺字段** ⇒ 会推向"加净额桶"
- **修正表述**："账本缺逐笔关联维度" ⇒ 落点是**粒度问题** ⇒ **加桶是错的方向**（加桶 = 账本结构变更 = 与口径-3「`new_month_ledger()` 保持 17 键、存档结构不变」直接冲突）
- **⇒ 架构裁决：B3 不改账本结构。** 缺口在**正确的层**关闭 —— 执行侧本就复用 `pv`，`pv` 里带着 `gross_rev`/`restock_cost`/`cloud_cost` 的减法组合 ⇒ **上面那条第 ④ 条断言（在测试层用 preview 对象）就是关闭方式**，零契约改动、零账本改动。
- **⇒ B3 收口不会加重缺口**：`apply_cash` 只把同一批现金事件改走统一入口，**进桶的金额与桶名完全不变** ⇒ 月度账本逐桶合计不变 ⇒ 不引入新的不一致。
- **⇒ 未来演进项**（不属本轮）：`apply_cash` 升级为"带审计流水的现金账本"（每笔变更可回放、**可按交易关联**）时才引入 txn 维度 ⇒ P2 级。

**⚠️ 一条实现约束（已同步架构侧）**：B3/B4 收口时**不要试图"顺手修正"净额盲区** —— 新增净额桶 = 新增记账语义 = 改变 `month_ledger` 结构 = **触碰存档格式**（`game_state.gd:1009` 序列化）⇒ 违反非目标 N-10。

**⚠️ 附：实测确认的"平行桶"事实（非缺陷，登记以防误改）**：
核验 `market_sim.gd:3304-3311` 时可见，**同一个 `rev` 同时记入两个桶**：
```gdscript
state.record_ledger("own_hw_order_rev" if ... else "own_sw_order_rev", rev)   # :3306
state.cash += rev
state.total_revenue += rev
state.record_ledger("sales_revenue", rev)                                    # :3310
state.record_ledger("sales_cogs", od_cogs)                                   # :3311
```
⇒ **这不是重复计账，是两套不同用途的口径**（实测消费端确认）：

| 桶 | 消费端 | 用途 |
|---|---|---|
| `sales_revenue` − `sales_cogs` | `turn_engine.gd:726` → `last_turn_breakdown["gross_profit"]` | **损益推导**（算毛利、驱动股价与年度分红） |
| `own_sw_order_rev` / `own_hw_order_rev` | `turn_engine.gd:575-576`：`own_sw_rev := int(mkt.get("own_sw_rev",0)) + int(state.month_ledger.get("own_sw_order_rev",0))` | **订单来源拆分**（软件 vs 硬件，与 `mkt` 直营收入合并） |
| `agency_order_rev` | `turn_engine.gd:1023` → `"agency_rev"` | **代理渠道收入拆分** |

⇒ **收口时切勿"去重"** —— 那会同时破坏损益链路与来源拆分链路两条。
⇒ 同时这也修正了"月度账本逐桶合计不变"这句承诺的**前提**：它成立的前提正是"平行桶并存、各记各的"。

**⇒ 产品侧验收项相应调整**：
> **A19（修正后）**：断言"账桶语义契约"被显式登记 —— 具体登记两条事实：
> ① 月度层面 `gross_profit = sales_revenue - sales_cogs` 可机器校验；
> ② **逐笔层面无关联维度**，`net_gain`/`true_profit` 仅存在于 preview 与 UI ⇒ 其守护手段是"净现金变动"断言 + 基准值守卫，**不是**新增账桶。
> ⇒ 落点：`core/_arch/ledger_buckets.json`（**零产品代码改动、零存档影响**），与 `baseline_graph.json` 同目录。

### 4.4 补充：复用型配对需要"基准值守卫"

对复用型配对，一致性断言抓不到"预估值算错"。需补一条**基准值断言（golden value）**：
- 对关键预估函数，断言其在**固定种子固定状态**下的返回值 == 记录在案的基准值
- 基准值随代码变更**人工审核更新**（这是"禁止改玩家可见数值"的最后一道防线）
- **适用范围**：仅玩家直接看到的**报价/承诺金额**（`na_ipo_preview.net_raise`、`share_buyback_preview.cost`、`mortgage_quote` 贷款额、`estimate_project_cost`）—— 不宜全铺，否则维护成本过高

**这是本规格对"禁止改玩家可见数值"硬约束的产品侧兜底**：`check_numeric_drift.py`（字面量守卫）+ 一致性断言（跨函数守卫）+ 基准值断言（语义守卫）三层叠加。

### 4.5 变异自检的执行方式与留痕

- 变异**只在本地临时进行**，不提交；每轮变异后必须 `git checkout` 还原并复跑确认全绿
- **必须留痕**：把 5 个变异的"变异点 → 期望变红的断言编号 → 实测是否变红"记录进 M0 的交付报告
- 若某变异**未能让对应断言变红** ⇒ 说明该断言是**恒真或覆盖不足** ⇒ **必须重写该断言**，否则不允许进入 M0 验收

### 4.6 ⚠️ 变异自检的前置条件：断言数本身是**环境相关**的（实测发现）

**这一条会直接影响 M0 的"断言数只增不减"棘轮，必须先解决，否则棘轮从第一天起就是坏的。**

**实测**：同一个 `mobile_panels_test`，在**两种环境下**给出**不同的断言数**：

| 运行环境 | `passed=` |
|---|---|
| 复用当前 APPDATA（我的 shell 默认环境） | **9477** |
| 隔离 APPDATA（`run_all_tests.ps1` 的做法） | **9449** |
| 差异 | **28 条** |

连跑 3 次同一环境 → 恒定 9477（**不是随机抖动，是环境差异**）。

**根因（已定位）**：`mobile_panels_test` 的 `_inspect()` 会遍历面板内**实际渲染出的按钮**逐个断言（`shell.find_children("*", "BaseButton", ...)`）。而 `saves` 面板会按 `user://` 里**实际存在的存档槽数量**渲染不同数量的存档卡片 ⇒ 断言条数随存档状态变化。

**⇒ 两个数值的准确含义（已双向核验）**：

| 环境 | `mobile_panels_test` | 20 套总计 |
|---|---|---|
| **隔离 APPDATA**（`run_all_tests.ps1` / CI 的做法） | **9449** | **16837** ← 这就是已记录的基线 |
| 复用已有 APPDATA（我的 shell 默认环境） | **9477** | 16865 |

⇒ **关键结论：已记录的 16837 基线本身就是"隔离环境"的值，即当前观测到的最小值。** 这对 M0 是**好消息**：CI 跑在干净容器里（等价隔离），断言数稳定落在 16837。

**⇒ 对 M0 验收标准的直接影响**：

1. **断言数是环境相关量，但基线取的是最小值，因此棘轮方向是安全的** —— team-lead 设的 `min_automated_assertions = 16000` 相对 16837 有 **837 条余量**，而环境差异常数只有 **28 条** ⇒ **16000 不会被环境差异误触发**。这一点我最初判断偏保守，现予更正。
2. **但"断言总数"仍不应作为长期棘轮指标**，理由不变：
   - 它是**执行路径的函数**（多少个 UI 元素被渲染），属实现细节的投影；
   - 未来若 UI 增删一个按钮，断言数就变 ⇒ 用它做门禁会产生**与代码质量无关的假红**；
   - 真正的"悄悄删测试"应该用**套件集合**（确定性）+ **每套件 `failed=0` + 退出码** 来防。
3. **建议保留断言数作为趋势观测，但降级为非阻断项**：
   - 在 `perf-baseline.json` 新增 `per_suite_assertions` 字段，记录每套件基线；
   - 判定用 **"某套件断言数 < 其基线 × 90%"** 这种**相对阈值**，而非绝对相等 —— 这样单套件少 10% 就会红，但环境导致的 ±28 条波动不会误报；
   - 总数阈值 `min_automated_assertions` 保留，但按 **CI 环境实测总数**设定（当前 16837 已经是隔离值，可直接沿用；接入新套件后再一次性上调）。
4. **新接入的 4 支探针断言数尚未计入**，CI 首次实跑后总数会上升 —— **上调下限的动作要放在 CI 首次实跑之后**，顺序颠倒会立刻假红。

**⇒ 给 preview/execute 新套件的额外要求**：
> 新套件的断言数**必须环境无关** —— 即**不得**遍历"实际渲染出的元素个数"来产生断言条数。
> 这一点本规格已天然满足：新套件的断言全部绑定在**确定的预估函数返回值**上（每个预估函数固定 2–3 条），因此**新增约 105–110 条断言数是恒定的**，不会重蹈 `mobile_panels_test` 的覆辙。
> **这条要求应写入实现规范**：新套件若后续需要遍历 UI 元素，必须改用**固定长度**的清单（而非"当前渲染出的全部"）。

---

## 5. 与既有守卫的关系

| 机制 | 捕获什么 | 捕获不了什么 |
|---|---|---|
| `check_numeric_drift.py`（字面量守卫） | 数值**常量**被改（`0.06`→`0.08`） | ❌ 公式被改（`a*b` → `a*b*1.1`）、❌ 顺序变化、❌ 跨函数漂移 |
| `check_write_discipline.py`（写入纪律） | 现金绕过唯一入口 | ❌ 预估与实算口径不一致 |
| `check_core_architecture.py`（依赖架构） | 新增二环、裸写形态、体量 | ❌ 任何数值语义问题 |
| **preview↔execute 一致性断言**（本规格） | **跨函数口径漂移** | ❌ 预估与实算**同时**被改（→ 需 §4.4 基准值守卫） |
| **基准值断言**（§4.4） | 预估值本身算错 | ❌ 非确定性的预估（→ 归 T3 结构不变量） |

---

## 6. 实测方法与偏差

| 事实 | 方式 |
|---|---|
| 51 个预估函数 | 正则 `func` 名匹配 `preview\|quote\|estimate\|plan`，扫 `core/*.gd`（**不区分大小写**，故含 `_add_demand_plans`/`_estimate_product` 等内部函数） |
| 40 个有配对 | 逐函数扫描同模块其他函数体中对该函数名的调用，排除自身 |
| 37 个有测试引用 / 14 个零引用 | 扫 `tests/*.gd` 全量文本的函数名引用 |
| 约 13 条既有一致断言 | 逐条人工核对（`run_tests.gd:2470-2476` 3 条 + `acquisition_balance_test` 9 条 + `acquisition_balance_test:194` 1 条） |
| 4 支强制探针 | `PITFALLS.md` 的 `[sim/economic-pr-4-probes]` 条目明列 4 个名字；**4 个文件均存在**，且**均以 `quit(0 if _failed == 0 else 1)` 退出** ⇒ **强制（exit 非 0 即阻断）** |

### 偏差声明：team-lead 实测的 9 条断言数量，我复核后**上调为约 13 条**

team-lead 实测：`acquisition_balance_test` 9 条 + `run_tests.gd:2474` 附近"若干"。我逐条核对后确认：
- `run_tests.gd:2470-2476` 的 **emergency_liquidation 是 3 条独立断言**（`proceeds` 一致、`after_cash` 一致、处置清单一致），不是 1 条
- `acquisition_balance_test` 的并购/子公司/还款预估断言 9 条
- 另有 `acquisition_balance_test:194` 的 `repayment_preview` 1 条

⇒ 既有真一致断言约 **13 条**，覆盖 `ma_buyout_preview`（D7）与 `emergency_liquidation_plan`（D2）两个函数 + `repayment_preview` 一个函数。
**这个偏差不改变结论** —— 13/51 = 25% 覆盖率，且**玩家可见数值最密集的 D1/D2/D3/D4 四域合计 27 个预估函数只有约 4 条断言**，结论成立。

---

## 附：4 支强制探针的接线规格（回应 team-lead 的 Q5）

**这 4 支就是 `PITFALLS.md` 规则 `[sim/economic-pr-4-probes]` 明列的**，不是候选池：

| 探针 | 文件 | 退出行为 | 强制/手动 |
|---|---|---|---|
| `grade_distribution_probe` | `tests/grade_distribution_probe.gd` | `quit(0 if _failed == 0 else 1)` | **强制** |
| `dominance_probe` | `tests/dominance_probe.gd` | 同上 | **强制** |
| `route_divergence_probe` | `tests/route_divergence_probe.gd` | 同上 | **强制** |
| `midgame_density_probe` | `tests/midgame_density_probe.gd` | 同上 | **强制** |

**4 支全部是强制档（exit 非 0 即阻断）**，无需区分强制/手动 —— 这就是必须写死的那条线。

**其余候选文件不是这 4 支**（实测 `tests/` 下还有 `reputation_curve` / `numeric_audit` / `rival_site_balance` / `postlaunch_audit` / `dominance_probe` 等 39 个 `.gd`，但 PITFALLS 规则只点名上述 4 个）：
- `reputation_curve` / `numeric_audit` / `rival_site_balance` / `postlaunch_audit` 等 → **手动档**（仅输出报告，无 exit 阻断），**本次不强制**
- `render_probe` → 由 `run_render_probe.ps1` 独立执行，性能预算档，**本次不强制**
- `grade_distribution_probe` 现状：**已在本地 runner**（超时 180s），**未在 CI** ⇒ M0 必须补

**接线要求**：4 支全部加入 `run_all_tests.ps1` 的 `$suites`（`grade_distribution` 已在，其余 3 支补）**与** `ci.yml` 的 for 循环，且两处**集合必须相等**（A1 判据）。

> ⚠️ `grade_distribution_probe` 超时 180s，是 20 套里最长的。M0 建议：**CI 中给它单独一个 job**（`needs: []` 并行），不阻塞其余套件 job。这是 team-lead 提的选项 (a)/(b) 的实施细节 —— **(a) 全接 + 拆 job 并行**是本规格的推荐，理由：断言预算提升的 75% 来自新接入的 11 套，不接等于 M0 的核心承诺（"CI 跑的就是本地那 20 套"）落空；拆 job 则总时长不增加。
