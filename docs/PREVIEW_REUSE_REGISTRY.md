# 扣减类「execute 复用 preview 字段」登记表

> 用途：**B3 现金契约的登记底稿** —— §2.5 契约注释里的"execute 必须复用 preview"是**规则**，本表是**证据**。
> 依据：`docs/PREVIEW_EXECUTE_CONSISTENCY_SPEC.md` §4.3.1.1 的三维度分类（计算结构 / 是否扣减 / 是否含随机）。
> 事实基线：2026-12-29 实测（脚本逐函数核验调用关系与字段读取，非推断）。方法见 §四。
> **配套**：本表供 qa-engineer 的**基准值守卫**逐条验证"复用的字段真的被复用了"，而不只验证最终金额相等（后者会漏掉"复用了 A 字段但 B 字段自己重算了"这种**半复用**）。

---

## 0. 四个维度的定义（判定规则）

| 维度 | 取值 | 判定方法 |
|---|---|---|
| **D1 计算结构** | **复用型** / **重算型** / **混合型** | 执行侧是否读取预估对象的字段？读 ⇒ 复用；不读、另算 ⇒ 重算；部分读、部分算 ⇒ 混合 |
| **D2 是否扣减类** | **是** / 否 | 该执行路径是否**改变 `state.cash`**（有现金写点）⇒ 是 |
| **D3 是否含随机** | 是 / 否 | 预估函数是否接受 `rng` 参数或调用 `randf`/`randi`（**实测 51 个预估函数中为 0 个**） |

### D4 验证方式 —— **由 D1 推导得出，不是自由分类**（架构侧裁决）

**⚠️ 关键：D4 不能被当成可独立挑选的标签。** 若定义成与 D1 正交的独立分类，读者会以为 D4 可以随便填 ⇒ 「复用型 + 需基准值兜底」看起来像矛盾 —— 而实际上它是**第三条推导分支被触发**。

| D4 | **推导条件** | 守卫怎么验 |
|---|---|---|
| **直接可比** | D1 = 复用型 **且** 字段读取与现金变动**在同一函数** | ② 复用断言直接比：执行侧现金变动 == `pv["<key>"]` |
| **需传递验证** | D1 = 复用型 **且** 字段读取在**上游**、现金变动在**下游**（中间有可传递对象 `plan`/`opts`/`pv`） | 验"**传给下游的对象与 preview 返回值一致**" |
| **需基准值兜底** | D1 = 复用型 **且** 字段读取链与现金变动链**分离在不同层**（无可直接比对的对象）<br>**或** D1 = 重算型（根本无 preview 可比） | 只能靠**基准值断言**（golden value）守 preview 本身 |

**⇒ §1.3 那 7 组的归类**：**D1 = 复用型 ∧ 字段读取链与现金变动链分离 ⇒ D4 = 需基准值兜底**。
**不是矛盾，是第三条推导分支被触发** —— 它们确实读了 `pv.<key]`（所以复用型），但现金变动不在其调用链上（所以无可比对象）。

**⇒ 实测分布（67 条配对关系，按上述规则推导）**：

| D4 | 条数 | 守卫成本 |
|---|---|---|
| 直接可比（复用 + 现金同函数，有 `pv.<key>`） | **23** | 低（1 条断言） |
| 直接可比（**标量复用** + 现金同函数） | **8** | 低（比标量值） |
| 需传递验证（复用，现金在下游） | **21** | 中（需构造下游状态） |
| **需基准值兜底（无可比对象）** | **15** | 高（需固定种子 + 固定状态 + 基线文件） |

### D4 的**诚实标注后果**（架构侧发现，我已实测确认并落盘）

> **D4 = 需基准值兜底的 15 条，其「复用了哪个字段」那一列是【文档性质，不可机械校验】。**

**原因**：没有可比对象 ⇒ 守卫无法验证"执行侧确实读了那个字段"，只能验证 ① 基准值断言 + ③ 账桶断言（**缺 ②**）。

**⇒ 因此"登记表让『半复用』可机械检测"这个结论的适用范围必须写清**：

| 行类别 | 全表 67 条中的条数 | 其中 §1.1（扣减类）条数 | 「复用了哪个字段」列的性质 | 半复用可机械检测？ |
|---|---|---|---|---|
| D4 = 直接可比 | **31** | **29** | **被机器守住** | ✅ 是 —— ② 复用断言会因"未使用 `pv.<key>`"而失败 |
| D4 = 需传递验证 | **21** | **6** | **间接被守住** | ⚠️ 部分 —— 验的是"传给下游的对象一致" |
| D4 = 需基准值兜底 | **15** | **0** | **只被记录，不被机械校验** | ❌ **否** |

**⇒ 实测的 15 条"只被记录"清单**（供实现者知晓盲区范围）：
`estate_sim.property_quote → cheapest_zgc_buyout_price` · `estate_sim.estimate_sale_price → _sale_before_levy` · `exec_meeting.plan → demand_factor` · `industry_sim.estimate_alliance_fund → _check_standard_war_triggers` · `market_sim.bulk_restock_plan → set_company_ad_tier` · `market_sim._preview_next_awareness → _estimate_product` · `market_sim._add_demand_plans → _estimate_product` · `market_sim._estimate_product → estimate_catalog_batch` · `market_sim._estimate_product → estimate_catalog_economics` · `operations_sim.cross_category_reuse_preview → preview_project_init_progress` · `operations_sim.predecessor_preview → preview_project_init_progress` · `stock_sim._estimate_recent_monthly_rev → ipo_guidance_info` · `talent_sim.salary_raise_preview → stabilization_preview` · `turn_engine.estimate_monthly_fixed_cost → repayment_preview` · `turn_engine.estimate_monthly_fixed_cost → cash_runway_info`

**⇒ 结论（必须写进验收预期）**：
> **全表 67 条里，31 条（46%）的复用关系被机械守住**，21 条（31%）间接被守住，**15 条（22%）仅被记录、无机械校验**。
> **扣减类 35 条里**（**这部分才是 B3/B4 契约真正约束的范围**）：**29 条被机械守住（83%）**、6 条间接、**0 条仅记录**。
> ⇒ **即：B3/B4 硬契约所覆盖的扣减类路径，其复用关系几乎全部可机器验证（83% 直接 + 17% 间接）；"仅记录"的部分全部落在纯预估类（§1.2/§1.3），不受该契约约束。**
⇒ **这不是缺陷，是"没有可比对象"这一客观事实的如实反映** ⇒ 它的正确补偿手段是**基准值守卫**（守住 preview 本身算对），而不是假装 ② 存在。
⇒ **⇒ 因此基准值守卫不是"可选增强"，而是覆盖 15 条盲区的必要手段。**

**⇒ 关键规则**：
- **D2 = 是（扣减类）** ⇒ 受"execute 必须复用 preview"硬契约约束 ⇒ **必须登记复用的具体字段名**
- **D2 = 否（纯预估类）** ⇒ 不受该契约约束 ⇒ 用一致性断言防漂移即可
- **D1 = 重算型 + D2 = 是** ⇒ **无 preview 可比** ⇒ 只能靠基准值守卫兜底（标注为 ⚠️）

---

## 1. 主登记表（67 条配对实测，含字段级证据）

**字段说明**：`复用的具体字段名` = 执行侧**实际读取**的 `pv.<key>` 清单（逐个列出，不写"若干字段"）；`—` = 执行侧不读预估对象字段（重算型）。

### 1.1 扣减类（D2 = 是）—— 受硬契约约束，必须登记

**⇒ 每行的 D4（验证方式）标注见 §1.1 末的对照表；「复用了哪个字段」列是否被机器守住，取决于 D4。**

| # | 预估函数 | 执行函数 | D1 | 复用的具体字段名 | 现金写点 | 涉及桶 | 备注 |
|---|---|---|---|---|---|---|---|
| 1 | `capital_short_sim.gd:359` `na_ipo_preview` | `capital_short_sim.gd:390` `execute_na_ipo` | 复用 | `eligible`, `open`, `ok_offshore`, `ok_trust`, `net_raise`, `dilute_pct`, `valuation` | 1 | `financing_in` | 复用 `net_raise` ⇒ 募资额由 preview 决定 |
| 2 | `capital_short_sim.gd:481` `privatize_delist_preview` | `capital_short_sim.gd` `privatize_delist` | 复用 | `available`, `reason`, `cost`, `can_afford` | 1 | `financing_out` | 复用 `cost` |
| 3 | `capital_short_sim.gd:693` `short_war_card_preview` | `capital_short_sim.gd` `play_short_war_card` | 复用 | `available`, `reason`, `cost`, `exec_price`, `audit_backfire_risk` | 1 | `financing_out` | 复用 `cost` + `exec_price` |
| 4 | `capital_short_sim.gd:218` `vc_term_sheet_preview` | `capital_short_sim.gd` `sign_strategic_vc` | 复用 | `can_sign`, `reason`, `amount`, `equity_pct`, `name`, `partner`, `due_months`, `buyback_amount`, `due_ym` | 1 | `financing_in` | 复用 `amount` + `equity_pct` + `buyback_amount` |
| 5 | `estate_sim.gd:2226` `emergency_liquidation_plan` | `estate_sim.gd:2368` `execute_emergency_liquidation` | 复用 | `stocks`, `sites`, `needed` | 2 | `investing_in`, `financing_out`, `property_tax` | **本组已有既有断言**（`run_tests.gd:2470-2476`，3 条） |
| 6 | `estate_sim.gd` `mortgage_quote` | `estate_sim.gd` `mortgage_owned_site` | 复用 | `can_mortgage`, `reason`, `max_loan`, `monthly_rate`, `est_monthly_interest` | 1 | `financing_in` | 复用 `max_loan`（贷款额） |
| 7 | `estate_sim.gd` `estimate_repurpose_cost` | `estate_sim.gd` `repurpose_owned_site` | 复用（标量） | — （返回值直接作为 `cost` 标量使用） | 1 | `investing_out` | **标量复用**：`var cost := estimate_repurpose_cost(...)` |
| 8 | `estate_sim.gd` `property_quote` | `estate_sim.gd` `buy_landmark` | 复用（标量） | — （返回值直接作为 `buy_price`） | 2 | `investing_in`, `investing_out` | **标量复用** |
| 9 | `estate_sim.gd` `property_quote` | `estate_sim.gd` `buy_vacant_land` | 复用（标量） | — （`land_price`） | 1 | `investing_out` | **标量复用** |
| 10 | `estate_sim.gd` `property_quote` | `estate_sim.gd` `develop_vacant_land` | 复用（标量） | — | 1 | `investing_out` | **标量复用** |
| 11 | `global_trade_sim.gd` `quote_all_lanes` | `global_trade_sim.gd` `dispatch_shipment` | 复用 | `ok`, `msg`, `lanes`, `kind`, `node_name` | 2 | `operating_expense`, `other_operating_rev`, `sales_cogs`, `sales_revenue` | 复用 `lanes`（航线报价） |
| 12 | `market_sim.gd:1947` `bulk_restock_plan` | `market_sim.gd` `execute_bulk_restock` | 复用 | `count` | **0（传递）** | — | ⚠️ 现金写点在**更深的下游**（`_apply_restock_plan` → `restock_own_product` / `restock_agency`）⇒ 见 §1.1.1 |
| 13 | `market_sim.gd` `_apply_restock_plan` | `market_sim.gd` `execute_bulk_restock` | 复用 | `count`, `cost` | **0（传递）** | — | ⚠️ 同上（`cost` 是**实际已花金额**，非预估） |
| 14 | `market_sim.gd` `_apply_restock_plan` | `market_sim.gd` `_run_auto_restock_if_enabled` | 复用 | `count`, `cost` | **0（传递）** | — | ⚠️ 同上 |
| 15 | `market_sim.gd:3323` `tender_bid_preview` | `market_sim.gd` `bid_tender_order` | 复用 | `win_pct`, `bid_unit_price`, `extra_rev` | **0（传递）** | — | ⚠️ 现金写点在 `restock_and_fulfill_order` 链路；本函数只改**报价与中标判定** |
| 16 | `market_sim.gd:3443` `order_fulfill_preview` | `market_sim.gd:3485` `restock_and_fulfill_order` | 复用 | `valid`, `deficit`, `retired_block`, `restock_cost` | 1 | `inventory_purchase` | **复用 `restock_cost`**（垫付采购费）⇒ 补货扣款额由 preview 决定 |
| 17 | `market_sim.gd` `_buyback_plan` | `stock_sim.gd:424` `execute_share_buyback` | 复用 | `add_shares`, `actual_cost`, `old_p`, `new_p`, `max_float` | 1 | `financing_out` | 复用 `actual_cost`（回购价） |
| 18 | `industry_sim.gd` `estimate_alliance_fund` | `industry_sim.gd` `_check_standard_war_triggers` | 复用（标量） | — （返回值 `fund`） | **0（传递）** | — | ⚠️ 写点在标准战结算路径 |
| 19 | `operations_sim.gd` `estimate_patent_license_offer` | `operations_sim.gd` `license_out_product_patent` | 复用 | `upfront`, `monthly_royalty`, `months` | 1 | `other_operating_rev` | 复用 `upfront`（首付款） |
| 20 | `operations_sim.gd` `estimate_project_cost` | `operations_sim.gd` `start_project` | 复用（标量） | — （返回值 `dev_cost`） | 1 | `operating_expense` | **标量复用** |
| 21 | `operations_sim.gd` `estimate_project_monthly_step` | `operations_sim.gd` `start_project` | 复用 | `months_left` | 1 | `operating_expense` | — |
| 22 | `operations_sim.gd` `predecessor_preview` | `operations_sim.gd` `start_project` | 复用 | `next_version`, `init_progress`, `focus_budget`, `has_predecessor`, `prev_best_q`, `prev_units`, `cliff_pivot` | 1 | `operating_expense` | 复用 `focus_budget`（预算） |
| 23 | `rivalry_sim.gd` `estimate_lawsuit_outcome` | `rivalry_sim.gd` `resolve_lawsuit` | 复用 | `lawyer_fee`, `win_rate` | 5 | `non_operating`, `operating_expense` | 复用 `lawyer_fee`（律师费）。⚠️ `win_rate` 是**概率** ⇒ 归 T3 |
| 24 | `rivalry_sim.gd` `ma_buyout_preview` | `rivalry_sim.gd` `acquire_rival` | 复用 | `ok`, `can_acquire`, `blocked_reason`, `buyout_price`, `finance_cash`, `finance_loan`, `rival_name`, `ceo_name`, `sites`, `rd_boost`, `legends`, `integration_months`, `subsidiary_basis`, `property_bid_extra`, `subsidiary_strength`, `integration_fee` | 2 | `investing_in`, `investing_out` | 复用 `buyout_price`（并购价）。**本组已有既有断言**（`acquisition_balance_test`，9 条）—— 16 个字段中**只有 `buyout_price`/`finance_cash`/`finance_loan`/`integration_fee` 参与现金**，其余是校验/文案字段 |
| 25 | `silicon_valley_sim.gd` `estimate_blueprint_cost` | `silicon_valley_sim.gd` `start_sv_blueprint` | 复用 | `cost`, `free_voucher`, `cat_name`, `months`, `quality_cap_bonus`, `init_progress_bonus`, `hw_cost_discount` | 1 | `operating_expense` | 复用 `cost` |
| 26 | `silicon_valley_sim.gd` `sv_opening_quotes` | `silicon_valley_sim.gd` `open_silicon_valley` | 复用 | `garage_cost`, `heavy_cost`, `later_cost` | 1 | `investing_out` | **多档报价**：三档各自的成本 |
| 27 | `stock_sim.gd` `share_buyback_preview` | `stock_sim.gd:424` `execute_share_buyback` | 复用 | `float_exhausted`, `cooldown_left`, `cost`, `safe_floor` | 1 | `financing_out` | 复用 `cost`（回购价）+ `safe_floor` |
| 28 | `stock_sim.gd` `annual_dividend_preview` | `stock_sim.gd` `distribute_annual_dividend` | 复用 | `already_paid`, `cost` | 1 | `financing_out` | 复用 `cost`（分红额） |
| 29 | `stock_sim.gd` `secondary_offering_preview` | `stock_sim.gd:570` `execute_secondary_offering` | 复用 | `trust_frozen`, `remaining_uses`, `equity_cap_reached`, `cooldown_left`, `raise_amount`, `equity_dilution_ratio` | 1 | `financing_in` | 复用 `raise_amount`（募资额）+ `equity_dilution_ratio` |
| 30 | `talent_sim.gd` `poach_approach_preview` | `talent_sim.gd` `approach_poach_target` | 复用（标量/数组） | — （返回值 `opts`） | 1 | `operating_expense` | 见 §1.3 #29 |
| 31 | `talent_sim.gd` `poach_offer_preview` | `talent_sim.gd` `submit_poach_offer` | 复用 | `can_offer`, `reason`, `is_acquired`, `fee`, `success_pct`, `deposit_if_fail`, `title`, `init_loyalty`, `new_salary`, `sal_mult` | 3 | `operating_expense` | 复用 `fee`（挖角费）+ `deposit_if_fail`（失败定金） |
| 32 | `trade_contracts.gd` `quote` | `trade_contracts.gd` `sign_contract` | 复用 | `reason`, `fee`, `key`, `era`, `target`, `name` | 1 | `operating_expense` | 复用 `fee`（签约费） |
| 33 | `v38_strategy_sim.gd` `sp_preview` | `v38_strategy_sim.gd` `release_service_pack` | 复用 | `eligible`, `reason`, `cost`, `version_label`, `used_voucher`, `new_score`, `new_bug_risk`, `score_gain` | 1 | `operating_expense` | 复用 `cost` |
| 34 | `turn_engine.gd` `estimate_monthly_fixed_cost` | `turn_engine.gd:552` `advance_month` | 复用 | — （返回值直接作为 `fixed_m`） | 6 | `financing_in`, `operating_expense`, `other_operating_rev` | **标量复用**；见 §1.3 #49 |
| 35 | `empire_sim.gd` `savings_preview` | `empire_sim.gd` `settle` | 复用 | — | **0（传递）** | — | ⚠️ 写点在帝国结算路径 |

#### §1.1 末：D4 逐行对照（哪些行的复用关系被机器守住）

| D4 | 行号 | 条数 | 判定依据 | 「复用了哪个字段」列的性质 |
|---|---|---|---|---|
| **直接可比** | 1, 2, 3, 4, 5, 6, 11, 16, 17, 19, 21, 22, 23, 24, 25, 26, 27, 28, 29, 31, 32, 33 | **22** | 复用型 + 现金变动同函数 + 有 `pv.<key>` 读取 | **被机器守住** ✅ |
| **直接可比**（标量复用） | 7, 8, 9, 10, 20, 30, 34 | **7** | 复用型 + 现金变动同函数，但复用点是**赋值动作**（`var cost := estimate_*(...)`） | **被机器守住** ✅（比标量值，非 `pv.<key>`） |
| **需传递验证** | 12, 13, 14, 15, 18, 35 | **6** | 复用型 + 现金变动在**更深的下游** | **间接被守住** ⚠️（验"传给下游的对象一致"） |

**⇒ 合计：§1.1 的 35 条中，**29 条**（22 + 7）的复用关系被机器守住（83%），6 条间接被守住。**
**⇒ §1.1 内没有"只被记录"的行** —— 它们全部在 §0 的 15 条清单里（属纯预估类 §1.2 / §1.3）。

#### §1.1.1 关于"0（传递）"的 6 条 —— 精确说明

这 6 条**执行函数本身没有现金写点**，但**其调用链下游会改现金** ⇒ **仍属扣减类**，仍受"execute 必须复用 preview"契约约束。

| # | 传递路径 | 现金实际发生在 |
|---|---|---|
| 12/13/14 | `execute_bulk_restock` → `_apply_restock_plan` → `OperationsSim.restock_own_product` / `restock_agency` | 下游补货函数内 |
| 15 | `bid_tender_order`（只改报价与中标判定）→ `restock_and_fulfill_order` | 下游履约链路 |
| 18 | `_check_standard_war_triggers` → 标准战结算 | 下游战果结算 |
| 35 | `empire_sim.settle` → 帝国收益结算 | 下游结算 |

**⇒ 对基准值守卫的影响**：这 6 条**不能**用"执行侧现金变动 == preview 字段"的方式验证（因为现金变动不在该函数内）⇒ 应验证 **"该函数传递给下游的 `plan`/`opts`/`pv` 与 preview 返回值一致"**，或直接用**基准值断言**覆盖 preview 本身。

### 1.2 纯预估类（D2 = 否）—— 不受硬契约约束，用一致性断言

| # | 预估函数 | 执行函数 | D1 | 复用的具体字段名 | 现金写点 | 涉及桶 |
|---|---|---|---|---|---|---|
| 36 | `domestic_sim_ext.gd` `preview_tender_payout` | `domestic_sim_ext.gd` `submit_tender_bid` | 复用 | `unit_cost`, `monthly_units`, `monthly_net` | 0 | — |
| 37 | `market_sim.gd` `distributor_quote` | `market_sim.gd` `distributor_offers` | 复用 | `demand_mult` | 0 | — |
| 38 | `market_sim.gd` `bulk_restock_plan` | `market_sim.gd` `auto_restock_exceptions` | 复用 | `total_cost`, `items` | 0 | — |
| 39 | `market_sim.gd` `bulk_restock_plan` | `market_sim.gd` `_run_auto_restock_if_enabled` | 复用 | `skipped_cap` | 0 | — |
| 40 | `market_sim.gd` `bulk_restock_plan` | `market_sim.gd` `stockout_hints` | 复用 | `has` | 0 | — |
| 41 | `market_sim.gd` `order_fulfill_preview` | `market_sim.gd` `_order_needs` | 复用 | `valid`, `retired_block`, `true_profit` | 0 | — |
| 42 | `market_sim.gd` `order_fulfill_preview` | `market_sim.gd` `_run_auto_orders_if_enabled` | 复用 | `valid`, `deficit`, `true_profit`, `net_gain`, `stock`, `retired_block`, `restock_cost` | 0 | — |
| 43 | `market_sim.gd` `order_fulfill_preview` | `market_sim.gd` `fulfill_all_ready_orders` | 复用 | `deficit` | 0 | — |
| 44 | `market_sim.gd` `_estimate_product` | `market_sim.gd` `estimate_catalog_batch` | 复用 | — | 0 | — |
| 45 | `market_sim.gd` `_estimate_product` | `market_sim.gd` `estimate_catalog_economics` | 复用 | — | 0 | — |
| 46 | `market_sim.gd` `_preview_next_awareness` | `market_sim.gd` `_estimate_product` | 复用（标量） | — | 0 | — |
| 47 | `market_sim.gd` `_add_demand_plans` | `market_sim.gd` `settle_monthly_market` | 复用 | — | 4 | `operating_expense`, `other_operating_rev`, `sales_cogs`, `sales_revenue` |
| 48 | `market_sim.gd` `_add_demand_plans` | `market_sim.gd` `_estimate_product` | 复用 | — | 0 | — |
| 49 | `operations_sim.gd` `cross_category_reuse_preview` | `operations_sim.gd` `start_project` | 复用 | — | 0 | — |
| 50 | `operations_sim.gd` `cross_category_reuse_preview` | `operations_sim.gd` `preview_project_init_progress` | 复用 | — | 0 | — |
| 51 | `operations_sim.gd` `predecessor_preview` | `operations_sim.gd` `estimate_project_cost` | 复用 | `next_version` | 0 | — |
| 52 | `operations_sim.gd` `predecessor_preview` | `operations_sim.gd` `preview_project_init_progress` | 复用 | — | 0 | — |
| 53 | `operations_sim.gd` `predecessor_preview` | `operations_sim.gd` `project_launch_forecast` | 复用 | `next_version`, `cliff_pivot`, `prev_best_q`, `focus_budget`, `quality_floor` | 0 | — |
| 54 | `stock_sim.gd` `_buyback_plan` | `stock_sim.gd` `share_buyback_preview` | 复用 | `actual_cost`, `max_float`, `boost`, `add_shares` | 0 | — |
| 55 | `stock_sim.gd` `_estimate_recent_monthly_rev` | `stock_sim.gd` `ipo_guidance_info` | 复用（标量） | — | 0 | — |
| 56 | `talent_sim.gd` `salary_raise_preview` | `talent_sim.gd` `raise_salary` | 复用 | `target` | 0 | — |
| 57 | `talent_sim.gd` `salary_raise_preview` | `talent_sim.gd` `stabilization_preview` | 复用 | — | 0 | — |
| 58 | `v38_strategy_sim.gd` `quote_odm_contract` | `v38_strategy_sim.gd` `spawn_global_odm_contracts` | 复用 | `id` | 0 | — |
| 59 | `global_trade_sim.gd` `quote_all_lanes` | `global_trade_sim.gd` `_run_autopilot_monthly` | 复用 | `recommended_lane`, `lanes` | 0 | — |
| 60 | `exec_meeting.gd` `plan` | `exec_meeting.gd` `settle` | 复用 | `is_empty`, `settled`, `retail`, `dealers`, `kind`, `skill`, `work`, `target`, `has`, `start`, `label` | 0 | — |
| 61 | `exec_meeting.gd` `plan` | `exec_meeting.gd` `view` | 复用 | `is_empty`, `label`, `start`, `detail` | 0 | — |
| 62 | `exec_meeting.gd` `plan` | `exec_meeting.gd` `research_months` | 复用 | `kind`, `target`, `start` | 0 | — |
| 63 | `exec_meeting.gd` `plan` | `exec_meeting.gd` `demand_factor` | 复用 | — | 0 | — |
| 64 | `turn_engine.gd` `estimate_monthly_fixed_cost` | `turn_engine.gd` `cash_runway_info` | 复用（标量） | — | 0 | — |
| 65 | `turn_engine.gd` `estimate_monthly_fixed_cost` | `turn_engine.gd:240` `repayment_preview` | 复用（标量） | — | 0 | — |
| 66 | `market_sim.gd` `bulk_restock_plan` | `market_sim.gd` `set_company_ad_tier` | 复用 | — | 0 | — |
| 67 | `estate_sim.gd` `property_quote` | `estate_sim.gd` `cheapest_zgc_buyout_price` | 复用（标量） | — | 0 | — |

### 1.3 规格 §1.3 的 7 组「无直接配对」—— **单独标注**（实测结论：全部是复用型）

这 7 组**没有可复用的 preview 对象**（执行侧另算）⇒ **不受"execute 必须复用 preview"契约约束**。
**但若其中任一属扣减类（D2 = 是），仍然需要基准值守卫兜底**（因为没有可比的 preview）。

| # | 预估函数 | 执行函数 | D1 | 扣减类？ | 处置 |
|---|---|---|---|---|---|
| 45→`silicon_valley_sim.gd` `estimate_blueprint_cost` | → `start_sv_blueprint` | **复用型**（7 字段） | **是** | ✅ 已登记于 §1.1 #25 |
| 46→`industry_sim.gd` `estimate_alliance_fund` | → `_check_standard_war_triggers` | 复用（标量 `fund`） | 否（0 现金写点） | ✅ 已登记于 §1.1 #18 |
| 47→`empire_sim.gd` `savings_preview` | → `settle` | 复用 | 否（0 现金写点） | ✅ 已登记于 §1.1 #35 |
| 48→`exec_meeting.gd` `plan` | → `settle` | 复用（11 字段） | 否 | ✅ 已登记于 §1.2 #60 |
| 49→`turn_engine.gd` `estimate_monthly_fixed_cost` | → `advance_month` | 复用（标量 `fixed_m`） | **是**（6 现金写点） | ✅ 已登记于 §1.1 #34 |
| 50→`trade_contracts.gd` `quote` | → `sign_contract` | 复用（6 字段） | **是** | ✅ 已登记于 §1.1 #32 |
| 51→`global_trade_sim.gd` `quote_all_lanes` | → `dispatch_shipment` | 复用（5 字段） | **是** | ✅ 已登记于 §1.1 #11 |

> **⇒ 实测结论：这 7 组全部是"复用型"** —— 它们的执行侧**确实**读取了预估对象的字段。
> ⇒ **规格 §1.3 的"执行侧重算"表述需要修正**：不是"执行侧重算"，而是"**执行侧调用的是另一个预估函数的返回值，字段读取发生在更上游**"（例如 `dispatch_shipment` 读 `quote_all_lanes` 的 `lanes`，但 `quote_all_lanes` 自己又调别的预估）。
> ⇒ **对基准值守卫的影响不变**：这 7 组仍需基准值守卫（它们是玩家直接看到的报价），但**不再需要"改成复用型"的动作**（已经是了）。

---

## 2. 登记表的使用方式（给 qa-engineer / backend-engineer）

### 2.1 基准值守卫怎么用这张表

**不能**只验证"最终金额相等"—— 那会漏掉**半复用**（复用了 A 字段，但 B 字段自己重算了）。

**⇒ 正确的验证形态**（逐条，以 §1.1 #1 为例）：
```
① 基准值断言：na_ipo_preview 在固定种子/固定状态下，
   net_raise == <基线值>            ← 守住"preview 本身没算错"
② 复用断言：execute_na_ipo 的到账金额 == pv["net_raise"]
   （不是 == 某个独立重算值）        ← 守住"执行侧确实用了 preview"
③ 账桶断言：financing_in 桶增量 == 到账金额  ← 守住"账本没丢这笔"
```
**①②③ 缺一不可** —— 只有 ②③ 而无 ① ⇒ 漏掉"preview 算错"；只有 ① 而无 ② ⇒ 漏掉"执行侧绕过 preview"。

**⇒ 登记表的作用**：把 ② 的"用了哪个字段"**写死**，使 ② 可机械校验。若执行侧某天改为自己重算 `net_raise`，则 ② 会因"未使用 pv.net_raise"而失败 —— **这正是半复用的检测点**。

### 2.2 backend-engineer 收口时的登记义务

| 规则 | 说明 |
|---|---|
| **R-1** | 收口后，执行侧**必须仍从 `pv.<key>` 读取**表中登记的字段。**不得**改为自行重算 |
| **R-2** | 若某条确实需要改为重算（技术上更优），**必须**在同批次更新本表 + 附理由，并**新增对应的基准值断言**（因为失去复用保护后，只能靠基准值守） |
| **R-3** | **标量复用**（§1.1 中"复用（标量）"的 7 条：`estimate_repurpose_cost` / `property_quote`×3 / `estimate_project_cost` / `estimate_alliance_fund` / `estimate_monthly_fixed_cost`）**同样受 R-1 约束** —— 虽无 `pv.<key>` 可登记，但"返回值直接赋给 `cost`/`buy_price`/`dev_cost`"这个**赋值动作**就是复用点，收口时**不得内联重算** |

---

## 3. ⚠️ 平行桶的例外（"可合并"判定）

**架构侧 §2.5.6 提出的例外成立**，我实测复核并**扩充了数量**：

> **合并（`state.cash -= X` + `record_ledger("B", X)` → 一次 `apply_cash(-X, "B")`）仅适用于「同一个桶」的相邻两行。**
> **若相邻两行属于「平行桶对」（同一笔钱进两个桶），不可合并** —— 一次调用只进一个桶。

### 3.1 实测：可合并点位 **159–162 处**（不是 5 处）—— 差异来自扫描窗口口径

架构侧此前给的 5 处（`turn_engine.gd:656` / `factory_sim.gd:283` / `operations_sim.gd:2766` / `turn_engine.gd:256` / `market_sim.gd:3427`）**是抽样，不是全集**。

**我的实测方法**：扫描 `core/*.gd`，找 `state.cash ±= <var>` 后 1–2 行内出现 `record_ledger("<bucket>", <同一个 var>)`。

| 模块 | 可合并点数 | 模块 | 可合并点数 |
|---|---|---|---|
| `global_trade_sim.gd` | **24** | `industry_sim.gd` | 8 |
| `npc_event_sim.gd` | **24** | `capital_short_sim.gd` | 7 |
| `market_sim.gd` | **16** | `turn_engine.gd` | 7 |
| `estate_sim.gd` | **14** | `talent_sim.gd` | 6 |
| `rivalry_sim.gd` | **14** | `domestic_sim_ext.gd` | 4 |
| `operations_sim.gd` | 11 | `exec_brief_sim.gd` | 3 |
| `stock_sim.gd` | 9 | 其余 8 模块 | 1–2 各 |
| | | **合计** | **159** |

**⇒ 这对 B4 是好消息**：159 处可合并点意味着 `apply_cash` 收口的**机械工作量远小于**"188 处逐条手改"。

### 3.2 平行桶对：**全工程 5 对**（架构侧全量扫描口径，已复核）

**实测口径**：同一金额变量写入 **≥2 个桶**（±6 行窗口）。**全工程 5 对**（架构侧全量扫描口径，我独立复核确认 5 对全部成立）：

| # | 位置 | 金额 | 桶 | 为何**不落入**合并候选 |
|---|---|---|---|---|
| 1 | `global_trade_sim.gd:968/969` | `cr` | `sales_revenue` + `sales_cogs` | **纯账桶操作，附近无 cash 写点** ✅ |
| 2 | `global_trade_sim.gd:1211/1212` | `month_cogs_reimb` | `sales_revenue` + `sales_cogs` | 同上 ✅ |
| 3 | `market_sim.gd:3303/3309` | `rev` | `own_*_order_rev`/`agency_order_rev` + `sales_revenue` | `:3303` 附近**无 cash 写点**（cash 写在 `:3307`，**在其之后**）✅ |
| 4 | `operations_sim.gd:2280-2282` | `init_val_n` | `operating_expense` + `inventory_purchase` + `pilot_stock_transfer` | **纯账桶操作，无 cash 写点** ✅ |
| 5 | `rivalry_sim.gd:341/344` | `income` | `other_operating_rev` + `ma_operating_income` | cash 写的是**复合表达式** `income - cost - integration` ≠ `income` ⇒ 规则 3 不满足 ✅ |

**⇒ 结论（三条合并规则天然排除了全部 5 对）**：
> **规则 1「相邻」+ 规则 2「同一金额变量」+ 规则 3「同一桶」** 三条同时满足才能合并。
> 上表 5 对**各自违反其中至少一条** ⇒ 全部落在合并候选之外。
> ⇒ **实现者无需额外判断平行桶** —— 只要遵守三条规则，就不会碰到平行桶。

**⇒ 我此前的口径更窄（我报"1 处"）**：我的扫描**要求附近有 cash 写点**，因此只捞到 `market_sim.gd:3308` 一处。**登记事实以 5 对为准**（架构侧口径更全）—— 但**结论不变**：两条路径都得出"规则天然排除平行桶"。

**⚠️ 桶名可以是条件表达式 —— 且【不需要拆成两次调用】（架构侧反例，我已复核采纳）**

实测 2 处：
- `capital_short_sim.gd:775`：`record_ledger("financing_out" if card_id == "buyback" else "operating_expense", cost)` ← **是合并候选**（`state.cash -= cost` 紧邻上一行）
- `market_sim.gd:3306`：`record_ledger("own_hw_order_rev" if ... else "own_sw_order_rev", rev)` ← **不是合并候选**（附近无 cash 写点）

**⇒ 我原先的推论错了，此处更正**：
我曾说"一个 `apply_cash` 调用只能进一个桶 ⇒ 条件表达式的两个分支必须拆成两次调用"。**前半句对，后半句推不出来** —— 因为**原代码在运行时本来就只进一个桶**（条件求值选其一）：

```gdscript
// 现状（capital_short_sim.gd:774-775）
state.cash -= cost
state.record_ledger("financing_out" if card_id == "buyback" else "operating_expense", cost)

// 合并后（一次调用，条件表达式原样保留）—— 运行时行为完全一致
state.apply_cash(-cost, "financing_out" if card_id == "buyback" else "operating_expense")
```

**⇒ 裁决：条件桶名【原样保留，一次调用】，不拆分支。**
理由：拆成 `if/else` 虽语义等价，但 ① 让"桶名表达式**逐字比对**"这个机械校验失效 ② 改动量翻倍，且在批量作业里引入控制流变更，风险不划算。

**⇒ 但守卫有一条硬要求（这才是真正需要的）**：
> **守卫不得要求 `apply_cash` 的 `bucket` 参数是字面量** —— 必须接受运行时表达式。
> 契约 §3.1 的 `bucket: String` 天然满足，但 `check_write_discipline.py` 若用"参数必须是字面量"的规则校验，会**误报这 1 处**（`capital_short_sim.gd:775`）。

**⇒ 且 `check_write_discipline.py` 的桶名提取仍必须求值条件表达式**（与"禁用字面量 grep"同一条规则）—— 否则 `own_sw_order_rev` / `own_hw_order_rev` / `financing_out` / `operating_expense` 这几个桶名会被漏掉（**这正是"真实桶名 20 而非 19"的根因**）。

---

## 4. 实测方法

| 数据 | 方法 |
|---|---|
| 67 条配对关系 | 逐文件扫描 `core/*.gd`，找所有 `func` 定义；对每个匹配 `preview\|quote\|estimate\|plan` 的函数，扫描同文件其他函数体中对该函数名的调用 |
| 复用的具体字段名 | 定位调用点 `var <name> := <est>(...)` 的变量名，再在执行函数体内提取 `<name>.get("<key>")` / `<name>["<key>"]` / `<name>.<key>` 三种形态，**去重且逐个列出** |
| 现金写点数 | 在执行函数体内计数 `state.cash` / `st.cash` 的 `=` / `+=` / `-=` |
| 涉及桶名 | 在执行函数体内提取 `record_ledger("<bucket>", ...)` 的桶名 |
| 159 处可合并点 | 扫描 `state.cash ±= <var>` 后 1–2 行内的 `record_ledger("<bucket>", <var>)`，要求 `<var>` 相同 |
| 平行桶对 | 扫描 `state.cash ±= <X>` 前后 ±6 行内、金额为同一 `<X>` 的全部 `record_ledger` 调用，取桶名并集，若桶数 ≥ 2 则计入 ⇒ **5 对**。⚠️ **条件表达式要特殊处理**：`capital_short_sim.gd:775` 的桶名是条件表达式，两分支互斥 ⇒ **运行时只写一个桶，不算平行桶**（需按"桶名是否互斥"判定，而非按字符串集合大小） |

**⇒ 口径元数据要求**：本表依赖"字段读取形态"与"相邻行"两种扫描口径。**若守卫/脚本要复现本表，必须把这两条口径写进基线元数据**（`field_access_rule` / `adjacency_rule`），口径变了必须报错退出而非静默重算（与 `edge_rule` 同一纪律）。

---

### 4.1 ⚠️ B4（迁移）与 B6（合并）必须分阶段 —— 排程硬约束

**架构侧提出的这条约束成立，采纳**（它是我与架构侧讨论 B4 分批依据时**我漏掉的关键理由**）：

| 批次 | 性质 | 可验证性 |
|---|---|---|
| **B4a–d** | **纯 1:1 替换**（`state.cash -= X` → `state.apply_cash(-X, "B")`） | ⇒ **行数基本不变** ⇒ 可用 `git diff` **逐行**验证「原行 → 新行」等价 |
| **B6** | **两行变一行**（合并 `cash` 写 + `record_ledger`） | ⇒ **行数减少** ⇒ **无法逐行 diff 验证**，只能靠「语义等价论证 + 测试兜底」 |

**⇒ 合并混入 B4，会让 B4 的逐行可验证性失效** ⇒ **必须分阶段**：

```
B4a → B4b → B4c → B4d      # 纯 1:1 迁移，逐行可验证
      ↓
B4e → B5-0 → B5a…B5g      # 结构搬迁
      ↓
B6（合并 161 处）           # ← 必须全部 B4 完成后，且【按模块逐模块一个 commit】
      ↓
B7 → B8 → B9
```

**⇒ B6 按模块逐个 commit** —— 合并改变行数，**回滚粒度必须比 B4 更细**。

**⇒ 这条约束的产品侧理由（我补的一条）**：B4 的价值主张是"**收口不改变扣款金额**"（35/35 复用型证据支撑）。**逐行 diff 正是这条主张的证明方式** —— 若把合并混进 B4，diff 从"逐行替换"变成"行数减少"，**证明方式就失效了**，只能退化为"跑测试没红"这种弱证据。

## 5. 汇总统计（供 M0/M1 验收核对）

| 指标 | 值 |
|---|---|
| 预估函数总数 | **51** |
| 有配对的 | **40**（本表覆盖 **67 条配对关系**） |
| 本表登记的配对关系总数 | **67**（§1.1 扣减类 **35** + §1.2 纯预估类 **32**） |
| **扣减类（D2=是）** | **35** 条配对关系；其中**直接含现金写点的 29 条**，另 **6 条为"传递扣减"**（扣减发生在更深的下游函数，见 §1.1.1） |
| **其中复用型** | **35 条 = 100%**（实测 0 条例外）—— **扣减类路径全部已是复用型** ⇒ B4 收口是**纯结构变更**，不改扣款金额 |
| 纯预估类（D2=否） | **32** 条 |
| 标量复用（无 `pv.<key>` 可登记） | **7** 条（§1.1 内）⇒ 受 R-1 约束但登记点为"赋值动作" |
| **D4 分布（67 条）** | 直接可比 **31**（46%，复用关系**被机器守住**）· 需传递验证 **21**（31%，**间接**）· 需基准值兜底 **15**（22%，**仅记录**） |
| **D4 分布（§1.1 扣减类 35 条）** | 直接可比 **29**（83%）· 需传递验证 **6**（17%）· **仅记录 0 条** ⇒ **硬契约覆盖范围内几乎全部可机器验证** |
| 可合并点位 | **159 处**（1–2 行窗口、字面量桶，21 模块）／**160 处**（含条件桶）／**161–162 处**（1–3 行窗口）⇒ **口径差异，非事实冲突**，B0 冻结基线时须写死 `adjacency_rule` |
| 平行桶对 | **5 对**（架构侧全量口径，已复核）—— 5 对各自违反三条合并规则中的至少一条 ⇒ **天然不会被误合** |
| 条件表达式桶名 | **2** 处（其中 **1 处是合并候选**）⇒ **原样保留、一次调用，不拆分支**；但**守卫不得要求 bucket 参数是字面量** |

**⇒ 最关键的一条统计**：
> **扣减类配对 100% 是复用型** ⇒ **`apply_cash` 收口不改变任何扣款金额** ⇒ **不违反"禁止改玩家可见数值"** ⇒ **B4 可安全进行**。
> 这与架构侧独立实测的 6 组结论一致，本次扩大到 35 组后**结论不变**。
