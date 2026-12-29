# GameState B8 数据规格：字段归属 · 存档兼容契约 · 双向读档测试设计

> **文档状态**：规格稿（可直接交付实现者）
> **适用批次**：B8（GameState 瘦身第一阶段）
> **基线代码**：`godot_v2/core/game_state.gd`（1750 行 / 241 个 `var` + 1 个 `static var`）
> **测量基准**：Godot 4.3-stable，`core/` + `ui/` + `scenes/` 全量 105 个 `.gd` 文件扫描
> **硬约束**：① 本轮禁止修改 `core/game_state.gd`；② `to_dict()` 键集零变更；③ 规格基于实测

---

## 0. 本轮实测基线（所有结论的数据来源）

| 指标 | 实测值 | 测量方法 |
|---|---|---|
| `var` 字段数 | **241** | 正则 `^var\s+(\w+)\s*:\s*(\w+)`，逐行匹配 `game_state.gd` |
| `static var` | 1（`last_load_error`，不存档） | 同上 |
| `to_dict()` 键数 | **241**（含 `save_version`，不含 `rep_last_delta`） | 括号深度配平后提取字面量键 |
| `from_dict()` 行数 | 422（`:1191`–`:1610`） | 函数体区间 |
| 外部**写**站点 | **978** 处 | `state.X =` / `state.X[k] =` / `state.X.append()` / `state.set("X")` / `state.get("X")` helper |
| 外部**读**站点 | **5666** 处 | 任意 `state.X` / `st.X` 引用 |
| 访问点合计 | **6644** 处，分布在 **82** 个文件 | 同上 |
| `state.X` / `st.X` 属性访问总数 | 7325 处 | 正则 `(?<![A-Za-z0-9_.])(?:state\|st)\.\w+` |
| 动态访问（`state.get/set`）字段 | **13** 个 | `state.get("X")` / `_get_dict(state, &"X")` |
| 基线生成器 | `tools/gen_field_baseline.py`（可复现，`--check` 模式供 CI 断言基线与代码一致） | 见 §12.2 |
| 可下沉候选 / 留顶层 | **58** / **183**（多读方 95 / 多写方 75 / 动态 13） | 见 §2.1 裁决列 |
| `SAVE_VERSION` / `MIN_SAVE_VERSION` | 4 / 3 | `game_state.gd:4-5` |

**写站点检测的关键修正**：初版只匹配 `state.X =`，漏掉了 `state.dict[key] = v`（下标赋值）与 `state.arr.append(v)`（集合变更）。补齐这两类后，零外部写入方字段从 57 个降到 27 个 —— 若按初版数据裁决下沉，会把 30 个实际被外部模块写入的字段误判为「安全」。

---

## 1. 实体与关系（概念模型）

### 1.1 实体清单

本工程无数据库，「实体」= GameState 内的**领域状态簇**。241 字段归为 16 组（15 个既定业务组 + 1 个待定组）：

| 组 | 实体语义 | 字段数 | 写入方模块数 | 读取方模块数 | 访问点数 | 可下沉 | 动态访问 | v4 新增 |
|---|---|---|---|---|---|---|---|---|
| 时间轴 | 回合/年月/随机种子 | 4 | 1 | 65 | 1335 | 0 | 0 | 0 |
| 主体标识 | 公司/主角/剧本/策略 | 17 | 7 | 40 | 359 | 1 | 1 | 5 |
| 财务 | 现金/债务/月账/税/估值 | 66 | 24 | 70 | 1693 | 23 | 3 | 28 |
| 声望评级 | 声望/加成/办公/成就 | 15 | 12 | 30 | 405 | 2 | 0 | 4 |
| 地产 | 自有楼宇/硅谷/招标 | 13 | 6 | 29 | 229 | 4 | 0 | 11 |
| 人才 | 员工/高管/导师/挖角 | 18 | 9 | 33 | 358 | 5 | 5 | 4 |
| 代理 | 代理商/分销/托管 | 16 | 6 | 33 | 245 | 3 | 0 | 4 |
| 研发 | 项目/产品/专利/工艺 | 15 | 8 | 53 | 444 | 2 | 0 | 8 |
| 订单 | 订单/全球贸易/ODM | 16 | 8 | 23 | 240 | 3 | 0 | 13 |
| 竞争 | 对手/并购/诉讼/间谍 | 18 | 8 | 30 | 365 | 3 | 2 | 4 |
| 事件 | NPC/时代/里程碑/消息 | 17 | 9 | 20 | 316 | 6 | 0 | 1 |
| 租约 | 租户要约/租约声望 | 2 | 3 | 4 | 34 | 0 | 0 | 1 |
| 代工 | 代工/外协/产能池 | 6 | 6 | 11 | 84 | 0 | 0 | 0 |
| 历史 | 月报/编年史 | 3 | 3 | 26 | 106 | 0 | 0 | 0 |
| 计数器 | ID 序列/名人堂标志 | 8 | 7 | 7 | 49 | 5 | 0 | 0 |
| 待定 | 跨域共享，归属待裁 | 7 | 19 | 25 | 382 | 1 | 2 | 2 |
| **合计** | | **241** | — | — | **6644** | **58** | **13** | **85** |

### 1.2 关系说明

| 关系 | 基数 | 说明 |
|---|---|---|
| 组 → 字段 | 1:N | 每字段唯一归属一组，无交叉（已程序化校验） |
| 模块 → 字段（写） | M:N | 实测：29 个字段被 ≥2 个业务域写入 → 跨域共享，不可内聚 |
| 模块 → 字段（读） | M:N | 实测：`cash` 被 19 个业务域读取；`year` 被 65 个文件读取 |
| 字段 ↔ 存档键 | 1:1 | 240 个字段入档（`rep_last_delta` 明确不入档，`:45-47` 注释说明） |
| 组 → 子状态对象 | 0..1 | 仅「单写 + 单读 + 无动态访问」组可下沉，实测 57 字段满足 |

### 1.3 ER 图（Mermaid）

```mermaid
erDiagram
    GAME_STATE {
        int year
        int month
        int turn_index
        string rng_seed
        string company_name
        int cash
        int reputation
        array owned_sites
        array staff
        array agencies
        array active_projects
        array own_products
        array pending_orders
        array rivals
        dictionary month_ledger
        array history
        ...
    }
    GAME_STATE ||--|| TIMELINE : "4 字段"
    GAME_STATE ||--|| IDENTITY : "17 字段"
    GAME_STATE ||--|| FINANCE : "66 字段"
    GAME_STATE ||--|| PRESTIGE : "15 字段"
    GAME_STATE ||--|| ESTATE : "13 字段"
    GAME_STATE ||--|| TALENT : "18 字段"
    GAME_STATE ||--|| AGENCY : "16 字段"
    GAME_STATE ||--|| RD : "15 字段"
    GAME_STATE ||--|| ORDER : "16 字段"
    GAME_STATE ||--|| COMPETITION : "18 字段"
    GAME_STATE ||--|| EVENT : "17 字段"
    GAME_STATE ||--|| LEASE : "2 字段"
    GAME_STATE ||--|| OEM : "6 字段"
    GAME_STATE ||--|| HISTORY : "3 字段"
    GAME_STATE ||--|| COUNTER : "8 字段"
    GAME_STATE ||--|| TBD : "7 字段"
    GAME_STATE ||--o| SAVE_PAYLOAD : "to_dict 241 键"
    SAVE_PAYLOAD ||--|| SAVE_FILE : "JSON"
```

---

## 2. 逻辑模型

### 2.1 字段归属规格（逐字段，实测）

> **列含义**
> - **写入方**：实际改写该字段的模块（含 `game_state.gd` 内部方法，如 `add_reputation()` 写 `rep_progress`）
> - **读取方**：实际读取该字段的模块
> - **访问点**：`W` = 外部写站点数，`R` = 外部读站点数
> - **入存档**：`Y` = 在 `to_dict()` 键集中；`N(不入档)` = 明确不入档
> - **字段来源**：`v4新增` = v3.8.0 存档中不存在；`v3即有` = v3 档已存在
> - **动态访问**：该字段被 `state.get()/set()` 按名访问（影响下沉裁决，见 §3.3）
> - **迁移后归属**：最终裁决

（完整 241 行字段表见 §9 附录）

#### 组 时间轴（4 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `year` | 15 | int | `1984` | turn_engine | capital_short_sim, domestic_sim_ext, empire_sim 等 55 个 | 3W/634R | Y | v3即有 | — | 留顶层(多读方) |
| `month` | 16 | int | `1` | turn_engine | capital_short_sim, domestic_sim_ext, empire_sim 等 28 个 | 4W/154R | Y | v3即有 | — | 留顶层(多读方) |
| `turn_index` | 17 | int | `0` | turn_engine | business_stories, capital_short_sim, domestic_sim_ext 等 49 个 | 3W/514R | Y | v3即有 | — | 留顶层(多读方) |
| `rng_seed` | 18 | int | `19840101` | turn_engine | business_stories, estate_sim, industry_sim 等 14 个 | 1W/22R | Y | v3即有 | — | 留顶层(多读方) |

#### 组 主体标识（17 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `company_name` | 20 | String | `"华德科技公司"` | turn_engine | capital_short_sim, domestic_sim_ext, endgame_chronicle 等 22 个 | 1W/103R | Y | v3即有 | — | 留顶层(多读方) |
| `protagonist_id` | 21 | String | `"speculator"` | turn_engine | endgame_chronicle, profile_store, progression_sim 等 5 个 | 1W/11R | Y | v3即有 | — | 留顶层(多读方) |
| `protagonist_title` | 22 | String | `"南下商海实业客"` | turn_engine | profile_store, progression_sim, scenes/main 等 5 个 | 1W/7R | Y | v3即有 | — | 留顶层(多读方) |
| `founder_name` | 28 | String | `""` | game_state(内部) | profile_store, scenes/main, turn_engine 等 6 个 | 0W/6R | Y | v4新增 | — | 留顶层(多读方) |
| `founder_talent_id` | 29 | String | `""` | game_state(内部) | profile_store | 0W/1R | Y | v4新增 | — | 可下沉候选 |
| `service_equipment` | 32 | int | `0` | turn_engine | rivalry_sim, turn_engine | 2W/9R | Y | v3即有 | — | 留顶层(多读方) |
| `company_ad_tier` | 177 | int | `0` | market_sim | market_sim, operations_sim | 3W/22R | Y | v3即有 | — | 留顶层(多读方) |
| `company_ad_slogan` | 178 | String | `""` | market_sim, scenes/main | market_sim, scenes/main | 2W/7R | Y | v3即有 | — | 留顶层(多写方) |
| `scenario_id` | 193 | String | `"1984"` | turn_engine | npc_event_sim, profile_store, progression_sim 等 4 个 | 1W/7R | Y | v3即有 | — | 留顶层(多读方) |
| `start_year` | 194 | int | `1984` | turn_engine | business_stories, endgame_chronicle, global_trade_sim 等 16 个 | 1W/61R | Y | v3即有 | — | 留顶层(多读方) |
| `hardcore_mode` | 195 | bool | `false` | turn_engine | platform_bridge, profile_store, progression_sim 等 7 个 | 1W/10R | Y | v3即有 | — | 留顶层(多读方) |
| `endless_mode` | 196 | bool | `false` | turn_engine, ui/settings_saves_panel | business_stories, exec_meeting, market_sim 等 10 个 | 2W/18R | Y | v3即有 | — | 留顶层(多写方) |
| `guide_paused` | 200 | bool | `false` | scenes/main, ui/trade_contract_view | scenes/main, ui/game_panels, ui/trade_contract_view | 2W/9R | Y | v4新增 | — | 留顶层(多写方) |
| `challenge_mode` | 211 | String | `""` | turn_engine | estate_sim, guide_steps, market_sim 等 16 个 | 1W/30R | Y | v3即有 | — | 留顶层(多读方) |
| `doctrine` | 218 | String | `""` | progression_sim | operations_sim, progression_sim, stock_sim | 1W/8R | Y | v3即有 | 动态get/set | 留顶层(动态访问) |
| `npc_difficulty` | 245 | String | `"standard"` | turn_engine | capital_short_sim, domestic_sim_ext, endgame_chronicle 等 9 个 | 1W/20R | Y | v4新增 | — | 留顶层(多读方) |
| `active_city` | 272 | String | `"zgc"` | scenes/main | scenes/city_3d_maquette, scenes/main, silicon_valley_sim 等 4 个 | 1W/9R | Y | v4新增 | — | 留顶层(多读方) |

#### 组 财务（66 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `cash` | 31 | int | `100000` | business_stories, capital_short_sim, domestic_sim_ext 等 22 个 | business_stories, capital_short_sim, domestic_sim_ext 等 57 个 | 187W/541R | Y | v3即有 | — | 留顶层(多写方) |
| `debt` | 34 | int | `0` | estate_sim, game_state(内部), turn_engine | capital_short_sim, estate_sim, exec_brief_sim 等 12 个 | 3W/60R | Y | v3即有 | — | 留顶层(多写方) |
| `debt_monthly_rate` | 35 | float | `0.0` | estate_sim, game_state(内部), turn_engine | estate_sim, npc_event_sim, stock_sim 等 5 个 | 3W/11R | Y | v3即有 | — | 留顶层(多写方) |
| `last_debt_rep_year` | 96 | int | `0` | game_state(内部) | — | 0W/0R | Y | v3即有 | — | 可下沉候选 |
| `debt_cycle_peak` | 97 | int | `0` | game_state(内部), turn_engine | turn_engine | 1W/1R | Y | v3即有 | — | 留顶层(多写方) |
| `serviced_principal` | 98 | int | `0` | game_state(内部), turn_engine | turn_engine | 1W/1R | Y | v4新增 | — | 留顶层(多写方) |
| `stocks` | 105 | Array | `[]` | capital_short_sim, stock_sim | capital_short_sim, estate_sim, scenes/main 等 7 个 | 3W/24R | Y | v3即有 | — | 留顶层(多写方) |
| `stock_realized_profit` | 106 | int | `0` | estate_sim, stock_sim | estate_sim, guide_steps, profile_store 等 7 个 | 3W/17R | Y | v3即有 | — | 留顶层(多写方) |
| `ipo_completed` | 107 | bool | `false` | capital_short_sim, stock_sim | capital_short_sim, guide_steps, npc_event_sim 等 12 个 | 2W/57R | Y | v3即有 | — | 留顶层(多写方) |
| `ipo_valuation` | 108 | int | `0` | capital_short_sim, stock_sim | capital_short_sim, scenes/main, stock_sim 等 4 个 | 3W/11R | Y | v3即有 | — | 留顶层(多写方) |
| `ipo_year` | 109 | int | `0` | capital_short_sim, stock_sim | capital_short_sim, progression_sim, scenes/main 等 4 个 | 2W/7R | Y | v3即有 | — | 留顶层(多写方) |
| `ipo_month` | 110 | int | `0` | capital_short_sim, stock_sim | capital_short_sim, scenes/main, stock_sim | 2W/3R | Y | v3即有 | — | 留顶层(多写方) |
| `total_revenue` | 128 | int | `0` | factory_sim, global_trade_sim, industry_sim 等 9 个 | capital_short_sim, factory_sim, global_trade_sim 等 14 个 | 23W/35R | Y | v3即有 | — | 留顶层(多写方) |
| `total_patent_income` | 129 | int | `0` | industry_sim, npc_event_sim, operations_sim | industry_sim, npc_event_sim, operations_sim 等 4 个 | 4W/6R | Y | v3即有 | — | 留顶层(多写方) |
| `peak_net_worth` | 132 | int | `100000` | progression_sim, turn_engine | profile_store, progression_sim, turn_engine | 2W/5R | Y | v3即有 | — | 留顶层(多写方) |
| `bankrupt` | 133 | bool | `false` | turn_engine | business_stories, endgame_chronicle, exec_brief_sim 等 17 个 | 2W/55R | Y | v3即有 | — | 留顶层(多读方) |
| `completed_43_years` | 134 | bool | `false` | turn_engine, ui/settings_saves_panel | business_stories, exec_brief_sim, exec_meeting 等 11 个 | 2W/24R | Y | v3即有 | — | 留顶层(多写方) |
| `final_month_settled` | 135 | bool | `false` | turn_engine, ui/settings_saves_panel | trade_contracts, turn_engine, ui/settings_saves_panel | 3W/4R | Y | v4新增 | — | 留顶层(多写方) |
| `last_store_overflow_pct` | 147 | int | `0` | market_sim | guide_steps, market_sim, npc_event_sim 等 11 个 | 2W/34R | Y | v3即有 | — | 留顶层(多读方) |
| `last_store_load` | 150 | int | `0` | market_sim | market_sim | 1W/6R | Y | v3即有 | — | 可下沉候选 |
| `last_store_cap` | 151 | int | `0` | market_sim | market_sim | 1W/10R | Y | v3即有 | — | 可下沉候选 |
| `last_turn_breakdown` | 172 | Dictionary | `{}` | turn_engine | capital_short_sim, industry_sim, market_sim 等 8 个 | 31W/46R | Y | v3即有 | — | 留顶层(多读方) |
| `month_cash_open` | 180 | int | `100000` | game_state(内部) | turn_engine | 0W/1R | Y | v3即有 | — | 可下沉候选 |
| `month_ledger` | 181 | Dictionary | `{}` | game_state(内部) | capital_short_sim, turn_engine | 0W/13R | Y | v3即有 | — | 留顶层(多读方) |
| `holding_high_annual_rate` | 188 | float | `0.014` | — | estate_sim | 0W/1R | Y | v3即有 | — | 可下沉候选 |
| `last_buyback_turn` | 201 | int | `-99` | stock_sim | stock_sim | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `last_dividend_year` | 202 | int | `0` | stock_sim | stock_sim | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `ipo_guidance` | 205 | Dictionary | `{}` | stock_sim | stock_sim | 1W/4R | Y | v3即有 | — | 可下沉候选 |
| `last_offering_turn` | 206 | int | `-99` | stock_sim | stock_sim | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `ipo_offering_count` | 207 | int | `0` | stock_sim | stock_sim | 1W/5R | Y | v3即有 | — | 可下沉候选 |
| `ipo_external_equity_pct` | 208 | float | `0.0` | capital_short_sim, stock_sim | capital_short_sim, stock_sim, ui/trade_capital_view | 9W/32R | Y | v3即有 | — | 留顶层(多写方) |
| `highest_grade_rank` | 214 | int | `-1` | progression_sim, turn_engine | progression_sim, turn_engine | 3W/5R | Y | v3即有 | — | 留顶层(多写方) |
| `liquidity_crisis` | 226 | Dictionary | `{}` | estate_sim, industry_sim, turn_engine | estate_sim, industry_sim, turn_engine | 0W/0R | Y | v3即有 | 动态get+set | 留顶层(动态访问) |
| `bridge_loan_freeze_until` | 227 | int | `0` | estate_sim, turn_engine | estate_sim, stock_sim, turn_engine 等 5 个 | 1W/5R | Y | v3即有 | 动态get/set | 留顶层(动态访问) |
| `nw_ladder_rank` | 230 | int | `-1` | turn_engine | scenes/main, turn_engine | 0W/0R | Y | v3即有 | 动态get/set | 留顶层(动态访问) |
| `ecosystem_level` | 232 | int | `0` | industry_sim | industry_sim, progression_sim, turn_engine | 3W/29R | Y | v3即有 | — | 留顶层(多读方) |
| `ecosystem_devs` | 233 | int | `0` | industry_sim | industry_sim, turn_engine | 10W/39R | Y | v3即有 | — | 留顶层(多读方) |
| `ecosystem_revenue_total` | 234 | int | `0` | industry_sim | industry_sim | 1W/5R | Y | v3即有 | — | 可下沉候选 |
| `overseas_markets` | 235 | Array | `[]` | global_trade_sim, industry_sim | global_trade_sim, industry_sim, progression_sim 等 4 个 | 3W/23R | Y | v3即有 | — | 留顶层(多写方) |
| `overseas_revenue_total` | 236 | int | `0` | global_trade_sim, industry_sim | global_trade_sim, industry_sim, ui/rivalry_industry_view | 3W/8R | Y | v3即有 | — | 留顶层(多写方) |
| `startup_rescue_loan_used` | 246 | bool | `false` | turn_engine | turn_engine | 1W/2R | Y | v4新增 | — | 可下沉候选 |
| `tax_year_profit` | 247 | int | `0` | turn_engine | turn_engine | 2W/8R | Y | v4新增 | — | 可下沉候选 |
| `tax_loss_buckets` | 248 | Array | `[]` | turn_engine | turn_engine | 1W/2R | Y | v4新增 | — | 可下沉候选 |
| `ad_low_roi_months` | 249 | int | `0` | market_sim | market_sim | 4W/5R | Y | v4新增 | — | 可下沉候选 |
| `last_income_tax_info` | 250 | Dictionary | `{}` | turn_engine | turn_engine | 1W/1R | Y | v4新增 | — | 可下沉候选 |
| `trade_jpkr_quake_until` | 262 | int | `0` | global_trade_sim | factory_sim, global_trade_sim | 1W/2R | Y | v4新增 | — | 留顶层(多读方) |
| `trade_jpkr_alt_until` | 263 | int | `0` | global_trade_sim | global_trade_sim, operations_sim | 1W/3R | Y | v4新增 | — | 留顶层(多读方) |
| `trade_last_month_net` | 264 | int | `0` | global_trade_sim | capital_short_sim, global_trade_sim | 2W/3R | Y | v4新增 | — | 留顶层(多读方) |
| `trade_last_month_gross` | 265 | int | `0` | global_trade_sim | global_trade_sim, ui/global_trade_panel | 2W/3R | Y | v4新增 | — | 留顶层(多读方) |
| `q4_overseas_best_ratio` | 266 | float | `0.0` | global_trade_sim | endgame_chronicle, global_trade_sim, profile_store | 1W/5R | Y | v4新增 | — | 留顶层(多读方) |
| `offshore_structure` | 284 | bool | `false` | capital_short_sim | capital_short_sim, ui/trade_capital_view | 2W/7R | Y | v4新增 | — | 留顶层(多读方) |
| `offshore_setup_until` | 285 | int | `0` | capital_short_sim | capital_short_sim, ui/trade_capital_view | 3W/7R | Y | v4新增 | — | 留顶层(多读方) |
| `strategic_vc` | 286 | Dictionary | `{}` | capital_short_sim | capital_short_sim, global_trade_sim, npc_event_sim 等 7 个 | 3W/21R | Y | v4新增 | — | 留顶层(多读方) |
| `vc_rounds_done` | 287 | int | `0` | capital_short_sim | capital_short_sim, operations_sim | 1W/2R | Y | v4新增 | — | 留顶层(多读方) |
| `last_vc_round_turn` | 288 | int | `-99` | capital_short_sim | capital_short_sim | 1W/1R | Y | v4新增 | — | 可下沉候选 |
| `last_vc_round_rev12` | 289 | int | `0` | capital_short_sim | capital_short_sim | 1W/2R | Y | v4新增 | — | 可下沉候选 |
| `listing_venue` | 290 | String | `""` | capital_short_sim, stock_sim | capital_short_sim, domestic_sim_ext, endgame_chronicle 等 7 个 | 4W/35R | Y | v4新增 | — | 留顶层(多写方) |
| `hk_secondary_listed` | 291 | bool | `false` | capital_short_sim | capital_short_sim | 1W/1R | Y | v4新增 | — | 可下沉候选 |
| `inst_trust` | 292 | int | `60` | capital_short_sim, endgame_chronicle, industry_sim 等 4 个 | capital_short_sim, endgame_chronicle, industry_sim 等 7 个 | 12W/34R | Y | v4新增 | — | 留顶层(多写方) |
| `last_clean_audit_turn` | 293 | int | `-99` | capital_short_sim, industry_sim | capital_short_sim, industry_sim | 2W/3R | Y | v4新增 | — | 留顶层(多写方) |
| `short_war` | 294 | Dictionary | `{}` | capital_short_sim | capital_short_sim, endgame_chronicle, profile_store 等 8 个 | 1W/20R | Y | v4新增 | — | 留顶层(多读方) |
| `short_wars_won` | 295 | int | `0` | capital_short_sim | capital_short_sim, endgame_chronicle, profile_store | 1W/5R | Y | v4新增 | — | 留顶层(多读方) |
| `short_wars_total` | 296 | int | `0` | capital_short_sim | capital_short_sim | 1W/2R | Y | v4新增 | — | 可下沉候选 |
| `last_short_war_end_turn` | 297 | int | `-99` | capital_short_sim | capital_short_sim | 2W/3R | Y | v4新增 | — | 可下沉候选 |
| `insider_blackout_until` | 298 | int | `0` | capital_short_sim | capital_short_sim | 2W/3R | Y | v4新增 | — | 可下沉候选 |
| `buyback_reissue_lock_until` | 299 | int | `0` | capital_short_sim | capital_short_sim | 3W/4R | Y | v4新增 | — | 可下沉候选 |

#### 组 声望评级（15 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `reputation` | 36 | int | `14` | game_state(内部), turn_engine | capital_short_sim, domestic_sim_ext, empire_sim 等 23 个 | 1W/69R | Y | v3即有 | — | 留顶层(多写方) |
| `rep_progress` | 44 | float | `0.0` | game_state(内部) | — | 0W/0R | Y | v3即有 | — | 可下沉候选 |
| `rep_last_delta` | 47 | float | `0.0` | game_state(内部) | business_stories, estate_sim, factory_sim 等 14 个 | 0W/130R | **N(不入档)** | v3即有 | — | 留顶层(多读方) |
| `rd_bonus` | 48 | float | `0.0` | capital_short_sim, game_state(内部), talent_sim 等 4 个 | capital_short_sim, estate_sim, talent_sim 等 4 个 | 3W/4R | Y | v3即有 | — | 留顶层(多写方) |
| `sales_bonus` | 49 | float | `0.0` | industry_sim, npc_event_sim, progression_sim 等 6 个 | industry_sim, market_sim, npc_event_sim 等 7 个 | 7W/11R | Y | v3即有 | — | 留顶层(多写方) |
| `temp_sales_boost` | 51 | float | `0.0` | industry_sim, market_sim, npc_event_sim 等 6 个 | industry_sim, market_sim, npc_event_sim 等 6 个 | 24W/25R | Y | v3即有 | — | 留顶层(多写方) |
| `temp_sales_months` | 52 | int | `0` | industry_sim, market_sim, npc_event_sim 等 6 个 | industry_sim, market_sim, npc_event_sim 等 6 个 | 24W/27R | Y | v3即有 | — | 留顶层(多写方) |
| `temp_sales_penalty` | 56 | float | `0.0` | domestic_sim_ext, industry_sim, npc_event_sim 等 6 个 | domestic_sim_ext, industry_sim, market_sim 等 7 个 | 7W/9R | Y | v3即有 | — | 留顶层(多写方) |
| `temp_sales_penalty_months` | 57 | int | `0` | domestic_sim_ext, industry_sim, npc_event_sim 等 6 个 | domestic_sim_ext, industry_sim, npc_event_sim 等 6 个 | 7W/9R | Y | v3即有 | — | 留顶层(多写方) |
| `office_tier` | 58 | int | `1` | estate_sim | estate_sim, market_sim, npc_event_sim 等 8 个 | 2W/19R | Y | v3即有 | — | 留顶层(多读方) |
| `office_facilities` | 142 | Dictionary | `{"lab": 0, "sale…` | estate_sim, turn_engine | estate_sim, quest_sim, scenes/office_interior_view 等 4 个 | 2W/10R | Y | v3即有 | — | 留顶层(多写方) |
| `ach_cache_score` | 300 | int | `0` | progression_sim | profile_store, progression_sim | 1W/2R | Y | v4新增 | — | 留顶层(多读方) |
| `ach_cache_grade` | 301 | String | `"C"` | progression_sim | profile_store, progression_sim | 1W/2R | Y | v4新增 | — | 留顶层(多读方) |
| `ach_cache_pillars` | 302 | int | `0` | progression_sim | profile_store, progression_sim | 1W/3R | Y | v4新增 | — | 留顶层(多读方) |
| `ach_hint_flags` | 303 | Dictionary | `{}` | profile_store | profile_store | 2W/3R | Y | v4新增 | — | 可下沉候选 |

#### 组 地产（13 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `owned_sites` | 68 | Array | `[]` | estate_sim, rivalry_sim, silicon_valley_sim 等 4 个 | domestic_sim_ext, empire_sim, estate_sim 等 22 个 | 10W/111R | Y | v3即有 | — | 留顶层(多写方) |
| `ever_owned_landmarks` | 190 | Dictionary | `{}` | game_state(内部) | profile_store | 0W/2R | Y | v3即有 | — | 可下沉候选 |
| `sv_opened` | 273 | bool | `false` | silicon_valley_sim | capital_short_sim, domestic_sim_ext, endgame_chronicle 等 14 个 | 1W/40R | Y | v4新增 | — | 留顶层(多读方) |
| `sv_open_mode` | 274 | String | `""` | silicon_valley_sim | silicon_valley_sim, ui/trade_capital_view | 2W/4R | Y | v4新增 | — | 留顶层(多读方) |
| `sv_free_rent_until` | 275 | int | `0` | silicon_valley_sim | silicon_valley_sim | 1W/1R | Y | v4新增 | — | 可下沉候选 |
| `sv_blueprints` | 276 | Array | `[]` | silicon_valley_sim | silicon_valley_sim, ui/research_wizard_view, ui/trade_capital_view 等 4 个 | 2W/16R | Y | v4新增 | — | 留顶层(多读方) |
| `sv_blueprints_done` | 277 | int | `0` | silicon_valley_sim | endgame_chronicle, profile_store, silicon_valley_sim | 1W/3R | Y | v4新增 | — | 留顶层(多读方) |
| `domestic_tender_offer` | 278 | Dictionary | `{}` | domestic_sim_ext | domestic_sim_ext, ui/v37_domestic_widgets | 2W/5R | Y | v4新增 | — | 留顶层(多读方) |
| `domestic_tender_active` | 279 | Dictionary | `{}` | domestic_sim_ext | domestic_sim_ext, ui/v37_domestic_widgets | 3W/8R | Y | v4新增 | — | 留顶层(多读方) |
| `sv_relay_launches` | 280 | int | `0` | silicon_valley_sim | endgame_chronicle, profile_store, silicon_valley_sim 等 4 个 | 1W/7R | Y | v4新增 | — | 留顶层(多读方) |
| `sv_bubble_deals` | 281 | int | `0` | silicon_valley_sim | profile_store, silicon_valley_sim | 1W/3R | Y | v4新增 | — | 留顶层(多读方) |
| `sv_bubble_dealt_ids` | 282 | Dictionary | `{}` | silicon_valley_sim | silicon_valley_sim | 1W/2R | Y | v4新增 | — | 可下沉候选 |
| `tender_wins_count` | 283 | int | `0` | domestic_sim_ext | domestic_sim_ext | 1W/1R | Y | v4新增 | — | 可下沉候选 |

#### 组 人才（18 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `next_generic_talent_id` | 65 | int | `10001` | npc_event_sim | npc_event_sim | 1W/3R | Y | v3即有 | — | 可下沉候选 |
| `staff` | 69 | Array | `[]` | npc_event_sim, rivalry_sim, talent_sim 等 4 个 | business_stories, capital_short_sim, domestic_sim_ext 等 31 个 | 9W/197R | Y | v3即有 | — | 留顶层(多写方) |
| `hired_talent_ids` | 70 | Dictionary | `{}` | rivalry_sim, talent_sim | rivalry_sim, talent_sim, ui/landmark_drawer_panel | 4W/14R | Y | v3即有 | — | 留顶层(多写方) |
| `poach_discount_ids` | 115 | Dictionary | `{}` | rivalry_sim, talent_sim | rivalry_sim, talent_sim | 5W/10R | Y | v3即有 | — | 留顶层(多写方) |
| `poach_talks` | 116 | Dictionary | `{}` | rivalry_sim, talent_sim | rivalry_sim, talent_sim | 10W/18R | Y | v3即有 | — | 留顶层(多写方) |
| `auto_staffing_enabled` | 162 | bool | `true` | game_state(内部) | ui/talent_panel | 0W/2R | Y | v3即有 | — | 可下沉候选 |
| `staff_backfill` | 163 | Dictionary | `{}` | game_state(内部) | talent_sim | 0W/8R | Y | v3即有 | — | 可下沉候选 |
| `last_staffing_turn` | 164 | int | `-1` | talent_sim | talent_sim | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `executives` | 216 | Dictionary | `{"cto": -1, "coo…` | talent_sim | capital_short_sim, global_trade_sim, market_sim 等 8 个 | 5W/22R | Y | v3即有 | — | 留顶层(多读方) |
| `cliff_decisions` | 221 | Dictionary | `{}` | industry_sim | industry_sim, market_sim, operations_sim | 0W/0R | Y | v3即有 | 动态get+set | 留顶层(动态访问) |
| `cliff_success_count` | 222 | int | `0` | industry_sim | industry_sim, progression_sim | 0W/2R | Y | v3即有 | 动态get/set(helper) | 留顶层(动态访问) |
| `cliff_buyout_discounts` | 223 | Dictionary | `{}` | industry_sim | industry_sim, rivalry_sim | 0W/0R | Y | v3即有 | 动态get+set | 留顶层(动态访问) |
| `winter_distressed_rivals` | 224 | Dictionary | `{}` | industry_sim | industry_sim, rivalry_sim | 0W/0R | Y | v3即有 | 动态get+set | 留顶层(动态访问) |
| `winter_credit_penalty_year` | 225 | int | `0` | industry_sim | industry_sim, stock_sim | 0W/0R | Y | v3即有 | 动态get+set | 留顶层(动态访问) |
| `exec_brief_acted` | 239 | Dictionary | `{}` | exec_brief_sim | exec_brief_sim | 2W/3R | Y | v4新增 | — | 可下沉候选 |
| `executive_office` | 240 | Dictionary | `{}` | business_stories, exec_brief_sim, exec_meeting | business_stories, exec_brief_sim, exec_meeting 等 4 个 | 7W/15R | Y | v4新增 | — | 留顶层(多写方) |
| `retired_legacy` | 242 | Array | `[]` | talent_sim | npc_event_sim, talent_sim | 2W/4R | Y | v4新增 | — | 留顶层(多读方) |
| `mentor_links` | 243 | Dictionary | `{}` | talent_sim | talent_sim, ui/interaction_panel | 4W/8R | Y | v4新增 | — | 留顶层(多读方) |

#### 组 代理（16 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `agencies` | 71 | Array | `[]` | market_sim | business_stories, empire_sim, exec_brief_sim 等 24 个 | 5W/105R | Y | v3即有 | — | 留顶层(多读方) |
| `auto_renew_agencies` | 154 | bool | `false` | game_state(内部), ui/market_shelf_view | ui/market_shelf_view | 1W/2R | Y | v3即有 | — | 留顶层(多写方) |
| `auto_restock_enabled` | 155 | bool | `false` | game_state(内部) | ui/market_shelf_console | 0W/1R | Y | v3即有 | — | 可下沉候选 |
| `auto_ops_mode` | 157 | int | `0` | game_state(内部) | global_trade_sim, market_sim, progression_sim 等 7 个 | 0W/9R | Y | v3即有 | — | 留顶层(多读方) |
| `protect_retail` | 158 | bool | `true` | ui/market_shelf_view | market_sim, ui/market_orders_view, ui/market_shelf_view 等 4 个 | 1W/7R | Y | v4新增 | — | 留顶层(多读方) |
| `auto_fair_pricing` | 160 | bool | `false` | game_state(内部), scenes/main, ui/market_shelf_view | scenes/main, ui/market_shelf_view | 2W/4R | Y | v3即有 | — | 留顶层(多写方) |
| `last_auto_ops_report` | 166 | Dictionary | `{}` | turn_engine | scenes/main, turn_engine | 1W/2R | Y | v3即有 | — | 留顶层(多读方) |
| `pending_decisions` | 167 | Array | `[]` | game_state(内部), turn_engine | turn_engine | 1W/5R | Y | v3即有 | — | 留顶层(多写方) |
| `last_decision_receipts` | 168 | Array | `[]` | turn_engine | scenes/main, turn_engine, ui/report_panel | 2W/7R | Y | v3即有 | — | 留顶层(多读方) |
| `quiet_visitors` | 169 | bool | `false` | ui/talent_panel | npc_event_sim, ui/talent_panel | 1W/5R | Y | v3即有 | — | 留顶层(多读方) |
| `distributors` | 183 | Array | `[]` | market_sim | business_stories, empire_sim, exec_meeting 等 13 个 | 2W/43R | Y | v3即有 | — | 留顶层(多读方) |
| `channel_race` | 184 | Dictionary | `{}` | market_sim | market_sim, rival_ai_sim, ui/market_distributors_view 等 4 个 | 1W/12R | Y | v4新增 | — | 留顶层(多读方) |
| `distributor_policy` | 185 | int | `0` | market_sim | market_sim, ui/market_distributors_view, ui/market_panel | 1W/9R | Y | v3即有 | — | 留顶层(多读方) |
| `vendor_sales_history` | 186 | Dictionary | `{}` | market_sim | market_sim | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `agency_leaps_done` | 269 | Dictionary | `{}` | market_sim | market_sim, operations_sim | 2W/8R | Y | v4新增 | — | 留顶层(多读方) |
| `vendor_block_until` | 270 | Dictionary | `{}` | market_sim | market_sim | 1W/2R | Y | v4新增 | — | 可下沉候选 |

#### 组 研发（15 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `active_projects` | 72 | Array | `[]` | operations_sim | business_stories, estate_sim, exec_brief_sim 等 27 个 | 4W/104R | Y | v3即有 | — | 留顶层(多读方) |
| `own_products` | 73 | Array | `[]` | market_sim, npc_event_sim, operations_sim 等 4 个 | business_stories, capital_short_sim, domestic_sim_ext 等 40 个 | 7W/170R | Y | v3即有 | — | 留顶层(多写方) |
| `off_shelf_log` | 75 | Array | `[]` | game_state(内部) | ui/market_shelf_console, ui/market_shelf_view | 0W/4R | Y | v3即有 | — | 留顶层(多读方) |
| `total_own_products_launched` | 130 | int | `0` | operations_sim, turn_engine | market_sim, operations_sim, scenes/main 等 5 个 | 2W/6R | Y | v3即有 | — | 留顶层(多写方) |
| `total_premium_products` | 131 | int | `0` | game_state(内部), operations_sim | operations_sim, progression_sim, quest_sim | 1W/8R | Y | v3即有 | — | 留顶层(多写方) |
| `rd_tech_platforms` | 170 | Array | `[]` | operations_sim | domestic_sim_ext, endgame_chronicle, factory_sim 等 13 个 | 2W/46R | Y | v3即有 | — | 留顶层(多读方) |
| `active_patent_royalties` | 174 | Array | `[]` | npc_event_sim, operations_sim, rivalry_sim | npc_event_sim, operations_sim, progression_sim 等 5 个 | 5W/16R | Y | v3即有 | — | 留顶层(多写方) |
| `active_tech_projects` | 267 | Array | `[]` | operations_sim | operations_sim, ui/research_tech_tree_view, v38_strategy_sim | 2W/11R | Y | v4新增 | — | 留顶层(多读方) |
| `factory_yield_level` | 268 | int | `0` | factory_sim | factory_sim, scenes/maquette_buildings, ui/v38_strategy_widgets 等 4 个 | 1W/14R | Y | v4新增 | — | 留顶层(多读方) |
| `grey_market_rd_boost` | 271 | Dictionary | `{}` | — | market_sim | 0W/1R | Y | v4新增 | — | 可下沉候选 |
| `strategic_mandate` | 307 | String | `"balanced"` | v38_strategy_sim | capital_short_sim, operations_sim, scenes/office_interior_view 等 6 个 | 1W/17R | Y | v4新增 | — | 留顶层(多读方) |
| `mandate_locked_quarter` | 308 | int | `-1` | v38_strategy_sim | v38_strategy_sim | 1W/2R | Y | v4新增 | — | 可下沉候选 |
| `mandate_non_default_quarters` | 309 | int | `0` | v38_strategy_sim | profile_store, v38_strategy_sim | 1W/5R | Y | v4新增 | — | 留顶层(多读方) |
| `profitable_streak_months` | 310 | int | `0` | v38_strategy_sim | profile_store, v38_strategy_sim | 2W/7R | Y | v4新增 | — | 留顶层(多读方) |
| `sp_releases_count` | 311 | int | `0` | v38_strategy_sim | profile_store, v38_strategy_sim | 1W/3R | Y | v4新增 | — | 留顶层(多读方) |

#### 组 订单（16 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `pending_orders` | 76 | Array | `[]` | market_sim, npc_event_sim, operations_sim | market_sim, npc_event_sim, operations_sim 等 7 个 | 15W/47R | Y | v3即有 | — | 留顶层(多写方) |
| `category_markets` | 80 | Dictionary | `{}` | market_sim, operations_sim, progression_sim | industry_sim, market_sim, operations_sim 等 4 个 | 5W/21R | Y | v3即有 | — | 留顶层(多写方) |
| `category_max_version` | 100 | Dictionary | `{}` | operations_sim | market_sim, operations_sim, profile_store | 1W/8R | Y | v3即有 | — | 留顶层(多读方) |
| `global_trade_nodes` | 252 | Dictionary | `{}` | global_trade_sim | domestic_sim_ext, global_trade_sim, industry_sim 等 4 个 | 2W/10R | Y | v4新增 | — | 留顶层(多读方) |
| `trade_export_license` | 253 | String | `""` | global_trade_sim, industry_sim | domestic_sim_ext, global_trade_sim, industry_sim | 6W/10R | Y | v4新增 | — | 留顶层(多写方) |
| `trade_batches` | 254 | Array | `[]` | global_trade_sim | capital_short_sim, global_trade_sim, industry_sim 等 5 个 | 2W/12R | Y | v4新增 | — | 留顶层(多读方) |
| `trade_incidents` | 255 | Array | `[]` | global_trade_sim | global_trade_sim, scenes/main, ui/global_trade_panel 等 4 个 | 4W/15R | Y | v4新增 | — | 留顶层(多读方) |
| `trade_incident_cooldowns` | 256 | Dictionary | `{}` | global_trade_sim | global_trade_sim | 1W/3R | Y | v4新增 | — | 可下沉候选 |
| `trade_sourcing_buffs` | 257 | Dictionary | `{}` | domestic_sim_ext, global_trade_sim, industry_sim | domestic_sim_ext, global_trade_sim, industry_sim | 3W/9R | Y | v4新增 | — | 留顶层(多写方) |
| `trade_autopilot_tier` | 258 | int | `0` | global_trade_sim | capital_short_sim, global_trade_sim, notice_flow_controller 等 4 个 | 1W/11R | Y | v4新增 | — | 留顶层(多读方) |
| `trade_settled_batches` | 259 | int | `0` | global_trade_sim, v38_strategy_sim | endgame_chronicle, global_trade_sim, profile_store 等 4 个 | 2W/8R | Y | v4新增 | — | 留顶层(多写方) |
| `trade_next_batch_id` | 260 | int | `1` | global_trade_sim | global_trade_sim | 1W/2R | Y | v4新增 | — | 可下沉候选 |
| `trade_pending_refunds` | 261 | Array | `[]` | global_trade_sim | global_trade_sim | 2W/3R | Y | v4新增 | — | 可下沉候选 |
| `global_odm_offers` | 312 | Array | `[]` | v38_strategy_sim | ui/finance_panel, ui/v38_strategy_widgets, v38_strategy_sim | 4W/12R | Y | v4新增 | — | 留顶层(多读方) |
| `global_odm_active` | 313 | Array | `[]` | v38_strategy_sim | factory_sim, industry_sim, ui/v38_strategy_widgets 等 4 个 | 2W/13R | Y | v4新增 | — | 留顶层(多读方) |
| `odm_contracts_completed` | 314 | int | `0` | v38_strategy_sim | profile_store, ui/v38_strategy_widgets, v38_strategy_sim | 1W/4R | Y | v4新增 | — | 留顶层(多读方) |

#### 组 竞争（18 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `rivals` | 77 | Array | `[]` | rival_ai_sim, turn_engine | estate_sim, industry_sim, market_sim 等 13 个 | 2W/33R | Y | v3即有 | — | 留顶层(多写方) |
| `rival_products` | 78 | Array | `[]` | market_sim, npc_event_sim, rival_ai_sim 等 4 个 | industry_sim, market_sim, npc_event_sim 等 11 个 | 8W/44R | Y | v3即有 | — | 留顶层(多写方) |
| `rival_sites` | 79 | Dictionary | `{}` | estate_sim, rival_ai_sim, rivalry_sim | estate_sim, rival_ai_sim, rivalry_sim 等 5 个 | 6W/27R | Y | v3即有 | — | 留顶层(多写方) |
| `spy_last_turn_by_op` | 99 | Dictionary | `{}` | rivalry_sim | rivalry_sim | 3W/4R | Y | v3即有 | — | 可下沉候选 |
| `legal_shield_active` | 112 | bool | `false` | rivalry_sim | global_trade_sim, rivalry_sim, talent_sim 等 6 个 | 1W/16R | Y | v3即有 | — | 留顶层(多读方) |
| `intel_reports` | 113 | Array | `[]` | rivalry_sim | rivalry_sim, ui/rivalry_panel | 3W/12R | Y | v3即有 | — | 留顶层(多读方) |
| `active_lawsuits` | 114 | Array | `[]` | rivalry_sim | market_sim, rivalry_sim, scenes/main 等 4 个 | 6W/25R | Y | v3即有 | — | 留顶层(多读方) |
| `spy_ops_done` | 117 | int | `0` | rivalry_sim | progression_sim, rivalry_sim, ui/rivalry_panel | 3W/6R | Y | v3即有 | — | 留顶层(多读方) |
| `lawsuits_won` | 118 | int | `0` | rivalry_sim | profile_store, progression_sim, rivalry_sim 等 4 个 | 3W/7R | Y | v3即有 | — | 留顶层(多读方) |
| `acquired_rival_ids` | 143 | Dictionary | `{}` | rivalry_sim | empire_sim, rival_ai_sim, rivalry_sim 等 8 个 | 1W/35R | Y | v3即有 | — | 留顶层(多读方) |
| `nemesis_ids` | 144 | Array | `[]` | rival_ai_sim | rival_ai_sim | 1W/7R | Y | v4新增 | — | 可下沉候选 |
| `defeated_nemesis_ids` | 145 | Dictionary | `{}` | rival_ai_sim, rivalry_sim | rival_ai_sim, rivalry_sim, ui/rivalry_panel | 3W/8R | Y | v4新增 | — | 留顶层(多写方) |
| `ma_deals_done` | 146 | int | `0` | rivalry_sim | guide_steps, npc_event_sim, profile_store 等 9 个 | 1W/27R | Y | v3即有 | 动态get/set | 留顶层(动态访问) |
| `ma_integration` | 209 | Dictionary | `{}` | rivalry_sim | rivalry_sim | 5W/11R | Y | v3即有 | — | 可下沉候选 |
| `rival_price_war` | 210 | Dictionary | `{}` | rivalry_sim | market_sim, rival_ai_sim, rivalry_sim 等 5 个 | 6W/22R | Y | v3即有 | — | 留顶层(多读方) |
| `overtaken_rivals` | 228 | Array | `[]` | turn_engine | turn_engine | 0W/0R | Y | v3即有 | 动态get/set | 留顶层(动态访问) |
| `wonders_built` | 238 | Array | `[]` | industry_sim | industry_sim, npc_event_sim, progression_sim 等 5 个 | 1W/18R | Y | v4新增 | — | 留顶层(多读方) |
| `wind_rumors` | 305 | Array | `[]` | endgame_chronicle | endgame_chronicle, ui/v37_domestic_widgets | 2W/8R | Y | v4新增 | — | 留顶层(多读方) |

#### 组 事件（17 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `generic_candidates` | 81 | Array | `[]` | npc_event_sim | npc_event_sim, talent_sim, turn_engine 等 4 个 | 3W/13R | Y | v3即有 | — | 留顶层(多读方) |
| `pending_npc_event` | 82 | Dictionary | `{}` | npc_event_sim | notice_flow_controller, npc_event_sim, scenes/main 等 5 个 | 32W/62R | Y | v3即有 | — | 留顶层(多读方) |
| `npc_events_resolved` | 83 | int | `0` | npc_event_sim | npc_event_sim | 6W/6R | Y | v3即有 | — | 可下沉候选 |
| `newspapers` | 84 | Array | `[]` | rival_ai_sim, rivalry_sim | rival_ai_sim, rivalry_sim, scenes/main 等 6 个 | 4W/21R | Y | v3即有 | — | 留顶层(多写方) |
| `newspaper_unread` | 85 | bool | `false` | rival_ai_sim, rivalry_sim, ui/game_panels | rival_ai_sim, rivalry_sim, scenes/main 等 4 个 | 5W/7R | Y | v3即有 | — | 留顶层(多写方) |
| `inbox_messages` | 86 | Array | `[]` | game_state(内部) | scenes/main, ui/inbox_panel, ui/v2_panels | 0W/3R | Y | v3即有 | — | 留顶层(多读方) |
| `next_inbox_id` | 87 | int | `1` | game_state(内部) | — | 0W/0R | Y | v3即有 | — | 可下沉候选 |
| `pending_era_event` | 120 | Dictionary | `{}` | industry_sim, progression_sim, turn_engine | industry_sim, notice_flow_controller, npc_event_sim 等 8 个 | 8W/34R | Y | v3即有 | — | 留顶层(多写方) |
| `deferred_era_ids` | 121 | Array | `[]` | progression_sim | progression_sim | 3W/6R | Y | v4新增 | — | 可下沉候选 |
| `triggered_event_ids` | 122 | Dictionary | `{}` | industry_sim, progression_sim, turn_engine | industry_sim, progression_sim, turn_engine | 6W/15R | Y | v3即有 | — | 留顶层(多写方) |
| `unlocked_features` | 123 | Dictionary | `{}` | progression_sim | progression_sim | 2W/5R | Y | v3即有 | — | 可下沉候选 |
| `achieved_milestones` | 124 | Dictionary | `{}` | progression_sim | profile_store, progression_sim, turn_engine 等 5 个 | 1W/13R | Y | v3即有 | — | 留顶层(多读方) |
| `completed_era_quests` | 125 | Dictionary | `{}` | progression_sim, quest_sim | guide_steps, progression_sim, quest_sim | 3W/18R | Y | v3即有 | — | 留顶层(多写方) |
| `annual_awards` | 126 | Array | `[]` | progression_sim | progression_sim, quest_sim, ui/report_panel | 1W/14R | Y | v3即有 | — | 留顶层(多读方) |
| `chronicle` | 175 | Array | `[]` | game_state(内部) | ui/report_panel, ui/settings_saves_panel | 0W/8R | Y | v3即有 | — | 留顶层(多读方) |
| `era_quest_progress` | 198 | Dictionary | `{}` | quest_sim | quest_sim | 2W/5R | Y | v3即有 | — | 可下沉候选 |
| `protag_goal_done` | 212 | bool | `false` | progression_sim | progression_sim | 1W/9R | Y | v3即有 | — | 可下沉候选 |

#### 组 租约（2 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `pending_tenant_offers` | 88 | Array | `[]` | estate_sim, rivalry_sim | estate_sim, rivalry_sim, ui/landmark_drawer_panel | 4W/16R | Y | v4新增 | — | 留顶层(多写方) |
| `leased_rep_awarded` | 139 | Dictionary | `{}` | estate_sim, turn_engine | estate_sim, turn_engine | 5W/9R | Y | v3即有 | — | 留顶层(多写方) |

#### 组 代工（6 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `next_oem_id` | 66 | int | `1` | factory_sim, v38_strategy_sim | factory_sim, v38_strategy_sim | 2W/4R | Y | v3即有 | — | 留顶层(多写方) |
| `oem_contracts` | 89 | Array | `[]` | factory_sim | factory_sim, scenes/main, ui/finance_panel | 3W/14R | Y | v3即有 | — | 留顶层(多读方) |
| `factory_used_this_month` | 90 | int | `0` | domestic_sim_ext, factory_sim, market_sim 等 6 个 | domestic_sim_ext, factory_sim, market_sim 等 7 个 | 6W/12R | Y | v3即有 | — | 留顶层(多写方) |
| `outsource_used_this_month` | 91 | int | `0` | domestic_sim_ext, factory_sim, market_sim 等 5 个 | domestic_sim_ext, factory_sim, market_sim 等 6 个 | 5W/10R | Y | v3即有 | — | 留顶层(多写方) |
| `outsource_used_by_foundry` | 94 | Dictionary | `{}` | domestic_sim_ext, factory_sim, market_sim 等 5 个 | domestic_sim_ext, factory_sim, market_sim 等 5 个 | 5W/6R | Y | v3即有 | — | 留顶层(多写方) |
| `total_oem_profit` | 95 | int | `0` | factory_sim, v38_strategy_sim | factory_sim, profile_store, progression_sim 等 6 个 | 2W/15R | Y | v3即有 | — | 留顶层(多写方) |

#### 组 历史（3 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `history` | 101 | Array | `[]` | turn_engine | empire_sim, guide_steps, industry_sim 等 16 个 | 2W/60R | Y | v3即有 | — | 留顶层(多读方) |
| `last_month_summary` | 102 | Dictionary | `{}` | turn_engine | exec_meeting, market_sim, notice_flow_controller 等 17 个 | 1W/35R | Y | v3即有 | — | 留顶层(多读方) |
| `last_expo_turn` | 176 | int | `-99` | market_sim, quest_sim | market_sim, quest_sim, scenes/maquette_buildings 等 4 个 | 2W/6R | Y | v3即有 | — | 留顶层(多写方) |

#### 组 计数器（8 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `next_project_id` | 60 | int | `1` | operations_sim | operations_sim | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `next_product_id` | 61 | int | `1` | market_sim, operations_sim, turn_engine | market_sim, operations_sim, turn_engine | 3W/6R | Y | v3即有 | — | 留顶层(多写方) |
| `next_order_id` | 62 | int | `1` | market_sim, npc_event_sim | market_sim, npc_event_sim | 6W/12R | Y | v3即有 | — | 留顶层(多写方) |
| `next_lawsuit_id` | 63 | int | `1` | rivalry_sim | rivalry_sim | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `next_rival_prod_id` | 64 | int | `1` | npc_event_sim, rival_ai_sim | npc_event_sim, rival_ai_sim | 2W/5R | Y | v3即有 | — | 留顶层(多写方) |
| `hof_recorded` | 136 | bool | `false` | scenes/main | scenes/main | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `hof_terminal_recorded` | 138 | bool | `false` | scenes/main | scenes/main | 1W/2R | Y | v3即有 | — | 可下沉候选 |
| `hof_43y_recorded` | 197 | bool | `false` | turn_engine | turn_engine | 1W/2R | Y | v3即有 | — | 可下沉候选 |

#### 组 待定（7 字段）

| 字段名 | 行号 | 类型 | 默认值 | 写入方 | 读取方 | 访问点 | 入存档 | 字段来源 | 动态访问 | 迁移后归属 |
|---|---|---|---|---|---|---|---|---|---|---|
| `empire` | 33 | Dictionary | `{}` | agency_career, empire_sim, product_legacy | agency_career, empire_sim, product_legacy 等 4 个 | 5W/13R | Y | v3即有 | — | 留顶层(多写方) |
| `mission_used_turns` | 171 | Dictionary | `{}` | npc_event_sim, rivalry_sim | npc_event_sim, rivalry_sim, scenes/main 等 4 个 | 7W/16R | Y | v3即有 | — | 留顶层(多写方) |
| `contract_book` | 199 | Dictionary | `{}` | trade_contracts | scenes/main, trade_contracts, ui/trade_contract_view | 3W/10R | Y | v4新增 | — | 留顶层(多读方) |
| `story_flags` | 204 | Dictionary | `{}` | capital_short_sim, domestic_sim_ext, endgame_chronicle 等 14 个 | capital_short_sim, domestic_sim_ext, endgame_chronicle 等 16 个 | 108W/203R | Y | v3即有 | — | 留顶层(多写方) |
| `standard_wars` | 219 | Array | `[]` | industry_sim | domestic_sim_ext, industry_sim, market_sim | 0W/5R | Y | v3即有 | 动态get/set(helper) | 留顶层(动态访问) |
| `standards_held` | 220 | Array | `[]` | industry_sim | industry_sim, market_sim, progression_sim | 0W/8R | Y | v3即有 | 动态get/set(helper) | 留顶层(动态访问) |
| `notice_budget_month` | 304 | Dictionary | `{}` | notice_flow_controller | notice_flow_controller | 1W/3R | Y | v4新增 | — | 可下沉候选 |

---

## 3. 子状态对象设计

### 3.1 判据（三条，全部可机器判定）

| 判据 | 阈值 | 数据源 |
|---|---|---|
| **C1 单一写入方** | 有效写入模块数 ≤ 1（计入 `state.set()` / `_set_dict(state,&"X")` 动态写入） | §0 写站点统计 |
| **C2 单一读取方** | 有效读取模块数 ≤ 1 | §0 读站点统计 |
| **C3 无动态按名访问** | 该字段未被 `state.get("X")` / `state.set("X")` / `_get_dict(state,&"X")` 访问 | 动态访问清单 |

**附加否决项 C4**：字段若参与月结顺序（`turn_engine` 在 `advance_month` 内按固定次序读写），即使满足 C1-C3 也必须留在顶层 —— 因为下沉会改变求值时机。

### 3.2 逐组裁决

| 组 | 裁决 | 理由（实测） |
|---|---|---|
| 时间轴 | **留顶层** | 4 字段全被 14–65 个模块读；`year` 单字段 634 个读点。抽成对象后 `state.time.year` 形式无法避免改全部读点。 |
| 主体标识 | **留顶层** | 17 字段跨 7 写方/40 读方；`empire` 被 3 个模块写。 |
| 财务 | **留顶层（主体）** | 66 字段、24 写方、1694 访问点，是月结主战场。`cash` 被 18 域写、19 域读。 |
| 声望评级 | **留顶层** | `rd_bonus`/`sales_bonus`/`temp_sales_*` 6 域共写；`rep_last_delta` 130 个读点且**不入档**，下沉会引入「半持久」对象。 |
| 地产 | **留顶层** | `owned_sites` 被 4 域写、12 域读。 |
| 人才 | **留顶层** | `staff` 被 4 域写、16 域读；`executives` 被 8 模块读。 |
| 代理 | **留顶层** | `agencies` 105 读点、24 读方。 |
| 研发 | **留顶层** | `own_products` 4 域写、17 域读；`active_projects` 27 读方。 |
| 订单 | **留顶层** | `pending_orders`/`category_markets` 多域共写。 |
| 竞争 | **留顶层** | `rivals`/`rival_products`/`rival_sites` 多域共写。 |
| 事件 | **留顶层** | `story_flags` 13 域写、15 域读 —— 典型的「跨域旗标袋」，不具备内聚前提。 |
| 租约 | **留顶层** | 仅 2 字段，抽对象收益低于成本。 |
| 代工 | **留顶层** | 6 字段全部多域共写（产能池语义要求共享）。 |
| 历史 | **留顶层** | 3 字段，26 读方（几乎全是 UI 只读），抽对象无收益。 |
| 计数器 | **部分可下沉** | 5/8 满足 C1-C3（见 §3.4）。 |
| 待定 | **留顶层** | 7 字段本就是「归属待裁」，下沉无依据。 |

**结论：16 组中 0 组适合整体做成独立子状态对象。**

### 3.3 关键技术障碍（实测否决「直接改调用点」方案）

**障碍 1：GDScript 无属性代理 —— 但可以用 `_get`/`_set` 补上。**
初版结论「GDScript 无属性代理，故不可下沉」**已被实测推翻**。Godot 4.3 的 `Object._get(property)` / `Object._set(property, value)` 虚函数可在**属性不存在于宿主类**时代为响应，且**静态类型访问也会走这条路**。实测（`proxy_crux.gd`）：

```
R1_static_read=[{ "id": 1 }]        # 静态读 state.owned_sites → 命中 _get
R2_static_write sub.cash=500        # 静态写 → 命中 _set
R3_dynamic_set_then_get=777         # state.set("cash", 777) → 命中 _set
R4_dynamic_get_owned_sites=[{ "id": 1 }]
C1_compound_assign cash=100         # state.cash += 100 正常
C2_method_call size=1                # state.owned_sites.append(...) 正常
C3_subscript sub={ "sales_revenue": 500 }   # state.month_ledger["k"]=v 正常
C4_iteration n=1                    # for x in state.owned_sites 正常
C5_typed_local=100                  # var v: int = state.cash 正常
```

对照实验（`noproxy.gd`）：**没有** `_get` 的类，静态访问未声明属性会**运行时报错**：
```
SCRIPT ERROR: Invalid access to property or key 'never_declared' on a base object of type 'RefCounted (NoProxy)'.
```

⇒ **只要在 `GameState` 上实现 `_get`/`_set`，6644 个调用点可以一个不改。**

**障碍 2（已消解）：`_get_dict/_set_dict` 的 meta 回退分叉。**
初版担心的「字段下沉后真值在子对象、影子在 meta」在**代理方案下不会发生** —— 因为 `state.get(prop)` 会命中 `_get` 并返回真实值，`_get_dict` 的 `raw is Dictionary` 分支直接命中，**不会走到 `set_meta` 回退**。实测（`proxy_crux2.gd`）：

```
M1_dict_helper sub={ "x": 1 }   # _set_dict(state, &"cliff_decisions", d) 写入子对象
M2_meta_leaked=false            # meta 未被污染
M4_set_on_proxied sub=[{ "id": 9 }]   # state.set("owned_sites", ...) 也命中 _set
```

**障碍 3（仍然成立但已缓解）：性能 —— 且开销只作用于「被代理的字段」。**

`_get`/`_set` 是虚函数分派。实测（Godot 4.3 headless，同一进程内 best-of-7，N=500,000）：

| # | 场景 | 耗时 | 相对 | 每访问绝对成本 |
|---|---|---|---|---|
| **P1** | 扁平 `var`，**无** `_get`/`_set`（基线） | 19,330 µs | 1.00× | **38.7 ns** |
| **P2** | 扁平 `var`，**类上有** `_get`/`_set`（但字段未被代理） | 20,388 µs | **1.05×** | 40.8 ns |
| **P3** | 字段**被代理**（走 `_get`/`_set`） | 243,118 µs | **12.6×** | **486.2 ns** |

**⇒ 关键结论（比「多少倍」更重要）**：

1. **「类上定义了 `_get`/`_set`」本身几乎零成本**（P2 = 1.05×，在噪声范围内）。开销**不是**「给 GameState 加了代理」带来的，而是**「某个具体字段被下沉」**带来的。
2. **代价是每被代理访问 +448 ns**（486.2 − 38.7）。
3. 因此**判据不是「字段访问频次高不高」，而是「这个字段的访问是否落在热路径上」** —— 一个总访问量很大但都在冷路径的字段，下沉代价可接受；反之一个月结循环里访问 10 次的字段，下沉代价就不可接受。

**⚠️ 集合字段 vs 标量字段（对架构师「集合几乎不付代理税」说法的精确化）**

架构师提出「12× 只作用于属性访问，不作用于集合操作」。**实测确认，但要区分两类集合访问**：

| 操作 | 代理后倍率 | 原因 |
|---|---|---|
| `state.arr.append(x)` | **1.58×** | `_get` 只在**取一次引用**时发生；后续 `.append()` 作用在**真对象**上，不走代理 |
| `state.arr.size()` / `state.dict[k]` | **6.3×** | 每次访问都要 `_get` 取一次引用 |
| `state.scalar`（标量直读） | **12.6×** | 每次访问都要 `_get` 取值 |

⇒ **精确表述**：**集合的「写操作」几乎不付代理税（1.58×）；集合的「读操作」付 6.3×；标量读付 12.6×。**
⇒ **对 L0 的影响**：
- **容器字段**（`staff`/`own_products`/`owned_sites`/`agencies` 等）**不必进 L0** —— 它们的写操作便宜、读操作 6.3× 但绝对成本仍低于标量。
- **L0 只需覆盖热标量**（`cash`/`year`/`turn_index`/`reputation`/`debt` …）+ **热路径容器**（`last_turn_breakdown`/`month_ledger`/`history`/`pending_era_event`，这 4 个在 `advance_month` 内被读 31/12/3/3 次）。

**换算到真实预算**（避免用倍率做决策）：

| 口径 | 访问点数 | 若全部代理的额外开销 |
|---|---|---|
| `advance_month` 函数体内（`turn_engine.gd:552-1086`，月结主战场） | 162 处（146 处非 L0） | **≈ 0.065 ms / 月结** |
| 全 `core/` 模块静态访问点 | 5,690 处 | **≈ 2.5 ms / 全量执行** |

⇒ 即使**全部 241 字段都代理化**，月结主战场也只多 **0.065 ms**。

**⚠️ 对比口径的修正**（产品侧指出，我采纳）：**不要拿它与渲染探针耗时比** —— `perf-baseline.json` 的 `wall_ms: 24264` 是**含 3D 场景渲染的整帧耗时**，而代理开销是**纯脚本属性访问**，两者不可比。

**⇒ 正确的判据形式**：

> **代理开销的绝对量 = 每次被代理访问 +448 ns。**
> 以 `advance_month` 体内 162 处计 = **+0.065 ms/月结**；全 `core/` 5,690 处 = **+2.5 ms/全量执行**。
> **是否可接受取决于月结本身耗时** —— 只要月结本身 > 6.5 ms，代理开销就 < 1%。
> ⇒ **建议在 B8 实施前实测一次 `advance_month` 的基线耗时并填入下表**（该值依赖机器，规格不预设）。

| 指标 | 值 | 说明 |
|---|---|---|
| 每被代理访问的额外成本 | **+448 ns** | 绝对量，与基准分母无关 |
| `advance_month` 体内 162 处 | **+0.065 ms/月结** | 相对月结总耗时 |
| 全 `core/` 5,690 处 | **+2.5 ms/全量执行** | 一次性全量遍历 |
| **月结本身实测基线** | **待填**（建议实施前测） | 代理开销占比 = 0.065 / 基线 |
| 每帧路径 | **0 处被代理访问** | 每帧回调实测 0 处 `state` 访问 ⇒ **每帧税恒为 0**（DG-7 守卫） |

**⇒ 因此 L0 分层的依据应是「热路径」而非「频次」，且 L0 名单可以显著缩小。** 见 §3.5。

> **口径说明**：倍率数字随基准分母不同而不同（同一实现可测出 6.2× ～ 12.6×），**故本规格一律以绝对成本（ns/访问）为准**，倍率仅作辅助参考。

---

### 3.4 分层裁决：热字段留扁平，冷字段下沉 + 代理

结合 A12（顶层字段 241 → ≤ 80）与上述性能实测，裁决如下：

| 层 | 判据 | 处理 | 字段数 |
|---|---|---|---|
| **L0 扁平层**（`GameState` 顶层 `var`） | 读站点 ≥ 100（实测最高频） | **保持 `var` 声明不变**，零代理开销 | 见 §3.5 表 |
| **L1 代理层**（`GameState` 顶层 `_get`/`_set` 转发） | 其余字段 | 字段搬到子状态对象，`GameState` 实现 `_get`/`_set` 转发；**6644 个调用点零改动** | 241 − L0 |
| **L2 子状态对象** | 按 16 组切成 ≤ 16 个对象 | 持有字段 + 组内私有方法 | — |
| **L3 序列化层** | 键契约 + 分片编解码 | 展平回原有扁平键结构，存档格式零变更 | — |

**为什么必须分层而不是全量代理**：全量代理会把 `cash`（实测 186 处写、539 处读）、`year`（642 处读）、`turn_index`（520 处读）这些**月结热路径**上的每次访问都加上 **+448 ns**。`advance_month` 实测 **534 行**（`turn_engine.gd:552-1086`），是全工程最密集的属性访问区。

**但注意 §3.3 的实测结论**：即使全量代理，月结主战场也只多 **0.065 ms**。**所以分层的理由不是「性能不可接受」，而是「让热路径零改动以消除不确定性」** —— 保留 L0 扁平层后，热路径的开销是**可证明为 0**（P2 实测 1.05×），而不是「实测约 0.065 ms hopefully 不影响体感」。

**为什么代理层仍然必要**：A12 要求顶层字段降到 ≤ 80，而 `state.cash` / `state.owned_sites` 这类调用点有 6644 处 —— 若不做代理，必须把 6644 处全部改写成 `state.finance.cash`，那是远超 B8 一批容量的改动，且**必然与 B5/B6/B7 的 diff 互相污染**（架构师与产品侧均已指出这一点）。代理层把「字段位置变更」与「调用点变更」彻底解耦。

---

### 3.5 逐组裁决（结合 A12 ≤ 80）

| 组 | 裁决 | 层级 | 理由（实测） |
|---|---|---|---|
| 时间轴 | **L0 扁平** | 顶层 `var` | 4 字段全被 14–65 个模块读；`year` 单字段 634 个读点，`turn_index` 514 个。`year`/`month`/`turn_index` 是月结最热路径 |
| 主体标识 | **L1 代理** | 子对象 | 17 字段跨 7 写方/40 读方；但读点密度低（359 点/17 字段 ≈ 21），代理开销可接受 |
| 财务 | **混合** | `cash`/`debt`/`debt_monthly_rate`/`month_ledger`/`month_cash_open` 留 L0；其余 61 字段 L1 | 这 5 个字段是月结热路径（`cash` 186 写/539 读）；组内其余字段读点密度低 |
| 声望评级 | **混合** | `reputation`/`rd_bonus`/`sales_bonus`/`temp_sales_*` 留 L0；其余 L1 | `reputation` 21 模块共读；`temp_sales_*` 被 6 域共写但读点密度中等 |
| 地产 | **L1 代理** | 子对象 | 13 字段 231 点，密度低；`owned_sites` 虽多域共写但代理不改变其写入语义 |
| 人才 | **L1 代理** | 子对象 | 18 字段 358 点 |
| 代理 | **L1 代理** | 子对象 | 16 字段 245 点 |
| 研发 | **L1 代理** | 子对象 | 15 字段 444 点；`active_projects` 104 读点但集中在 `operations_sim` |
| 订单 | **L1 代理** | 子对象 | 16 字段 241 点 |
| 竞争 | **L1 代理** | 子对象 | 18 字段 367 点 |
| 事件 | **L1 代理** | 子对象 | 17 字段 316 点；`story_flags` 13 域共写 —— 代理不改变共写语义 |
| 租约 | **L1 代理** | 子对象 | 2 字段 34 点 |
| 代工 | **L1 代理** | 子对象 | 6 字段 85 点 |
| 历史 | **L1 代理** | 子对象 | 3 字段 107 点 |
| 计数器 | **L0 扁平** | 顶层 `var` | 8 个 `next_*_id` 读点极少（49 点/8 字段 ≈ 6），但它们是**纯整数序列**，留在顶层最简单且零风险（架构师 R5 建议一致） |
| 待定 | **L1 代理** | 子对象 | 7 字段 382 点 |

**L0 判据（比「访问频次」更强、更可操作）**：

> **L0 = 位于「月结 / 渲染」热路径上的字段。**
> 只要一个字段**不在**任何热路径上，它下沉的性能代价就是可接受的（§3.3 实测：全部代理也只多 0.065 ms/月结）—— 与它的**总访问频次无关**。

反之，一个总访问量不高、但**恰好落在 `advance_month` 内层循环**里的字段（如 `last_turn_breakdown`（全局仅 77 次，但 `advance_month` 内 **31 次**）、`month_ledger`（全局 13 次，内 **12 次**）），必须留在 L0。

**⇒ 清单已由基线数据派生（见下方表格），不是估计值。**

#### L0 扁平层清单（**由基线数据派生** = 频次驱动 21 + E1〔代码计算〕+ E2 = **31**，非估计值）

**派生规则**（可复现，数据源 = `GAMESTATE_B8_FIELD_BASELINE.json`）：

> **L0 = 标量型字段** 且 （**全局访问数 ≥ 60** 或 **在 `advance_month` 体内被访问 ≥ 2 次**）
> **∪** 热路径容器字段（**在 `advance_month` 体内被访问 ≥ 2 次**）

实测派生的 **L0 = 21 个字段**（含 4 个热路径容器）：

| L0 字段 | 类型 | 全局访问 | `advance_month` 内 | 入 L0 的理由 |
|---|---|---|---|---|
| `cash` | int | **728** | **22** | 全工程最热 + 月结 22 次 |
| `year` | int | **637** | 4 | 全局第二热 |
| `turn_index` | int | **517** | 5 | 全局第三热 |
| `month` | int | 158 | 2 | 时间轴 |
| `rep_last_delta` | float | 130 | 1 | 130 个读点（多模块拼文案） |
| `company_name` | String | 104 | 0 | 全局高频 |
| `reputation` | int | 70 | 3 | 声望门槛判定 |
| `debt` | int | 63 | 2 | 月结利息 |
| `start_year` | int | 62 | 3 | 终局判定 |
| `bankrupt` | bool | 57 | **6** | 终局短路 |
| `temp_sales_months` | int | 51 | 3 | 销量惩罚计时 |
| `completed_43_years` | bool | 26 | 3 | 终局判定 |
| `temp_sales_penalty_months` | int | 16 | 3 | 销量惩罚计时 |
| `service_equipment` | int | 11 | 3 | 月结折旧 |
| `hardcore_mode` | bool | 11 | 2 | 难度分支 |
| `startup_rescue_loan_used` | bool | 3 | 2 | 月结分支 |
| `serviced_principal` | int | 2 | 2 | 债务周期 |
| **`last_turn_breakdown`** | Dictionary | 77 | **31** | 热路径容器（`advance_month` 内 31 次） |
| **`month_ledger`** | Dictionary | 13 | **12** | 热路径容器（月账） |
| **`history`** | Array | 62 | 3 | 热路径容器（月报追加） |
| **`pending_era_event`** | Dictionary | 42 | 3 | 热路径容器（时代事件） |

> ⚠️ **注意 `last_turn_breakdown` 与 `month_ledger` 的形态**：它们的**全局访问数不高**（77 / 13）但**在 `advance_month` 体内占 31 / 12 次** —— 这正是「L0 判据应是『是否在热路径上』而非『总频次』」的直接实证。若按总频次 Top-N 派生，这两个字段会被漏掉。

**顶层字段数核算**：`GameState` 顶层保留 **L0 的 21 个 `var`** + **16 个子对象引用（每个 1 个 `var`）** = **37 个顶层 `var`** ≤ 80 ✅（A12 达标，比原估的 ~46 更宽松）。

**⇒ L0 清单必须写进 manifest 当契约**（不能是「大约 30 个」这种估计值），实施后由 TC-D12② 断言「顶层 var 集合 **== L0 ∪ {16 个子对象引用}**（不多不少）」。

**影响面量化**：

| 方案 | 触及访问点 | 触及文件 | 存档键集变化 | 顶层字段数 | 性能影响 |
|---|---|---|---|---|---|
| **A. 直接改调用点**（`state.finance.cash`） | **6644** | **82** | 0 | ~46 | 0 |
| **B. 全部代理** | **0** | 0 | 0 | ~17 | 标量读 **12.6×**（+448 ns/次）；集合写 1.58×、集合读 6.3×。**换算：月结主战场仅多 0.065 ms** —— 代价可接受，但热路径开销从「可证明为 0」变成「实测约 0.065 ms」 |
| **C. 分层代理（L0 扁平 + L1 代理）← **裁决** | **0** | 0 | 0 | **37**（21 + 16） | **热路径 0**（L0 字段实测 1.05×，即无开销）；冷路径按 §3.3 分级承担 |
| D. 完全不拆（维持 241） | 0 | 0 | 0 | 241 | 0（**A12 不达标**） |

---

### 3.6 代理层的实现契约（可直接照做）

```gdscript
# core/game_state.gd（B8 实施时新增，非本轮）
# L1 代理层：把 L1 字段转发到子状态对象。
# 关键：_get/_set 只认「已登记的键」，未登记键返回 null / false（不静默吞掉真错误）。

const L1_PROXY: Dictionary = {
    # "字段名": "子对象属性名"
    "founder_name": "founder_name",
    "empire": "empire",
    ...
}

func _get(property: StringName) -> Variant:
    if L1_PROXY.has(property):
        var target: Object = _proxy_target(property)
        if target != null:
            return target.get(L1_PROXY[property])
    return null   # 未登记键 → null（与「属性不存在」语义一致，不静默给错值）

func _set(property: StringName, value: Variant) -> bool:
    if L1_PROXY.has(property):
        var target: Object = _proxy_target(property)
        if target != null:
            target.set(L1_PROXY[property], value)
            return true
    return false    # 返回 false ⇒ Godot 报「属性不存在」，不静默丢弃
```

**三条硬性要求**：

| # | 要求 | 理由（实测） |
|---|---|---|
| **P1** | `_set` 对未登记键**必须返回 `false`**，不得静默 `return true` | 若返回 `true` 却没写入，`state.set("X", v)` 会静默丢数据（实测：Godot 对**不存在**属性的 `Object.set()` 是静默 no-op） |
| **P2** | `_get` 对未登记键返回 `null`，**不得**回退到「某个默认子对象」 | 否则拼错字段名会拿到错误数据而非报错 |
| **P3** | L1 字段的**所有**写入必须经 `_set` 或直接改子对象；**禁止**在 `GameState` 上再声明同名 `var` | 同名 `var` 会**遮蔽** `_get`/`_set` ⇒ **代理层 100% 失效**。架构侧实测：同时声明 `var cash: int = 100` 且把 `"cash"` 放进代理键集 ⇒ `p.cash` 读到 **100**（真实 var）而非代理值（500），`p.cash = 999` 也**写不进子对象**。**这是功能失效，不是「数字虚降」的美观问题**，且失效表现是**静默读到旧值** ⇒ 测试可能照样绿 |

**P3 的验证方法**：B8 实施后跑一次「顶层 `var` 名单」快照断言 —— 顶层 `var` 集合 **== L0 ∪ {16 个子对象引用}**（不多不少），且与 L1_PROXY 的键集**无交集**（TC-D12②③）。

### 3.6.1 拼写错误：GDScript 4 本来就没有编译期防线（⇒ 引出 G6）

架构侧实测三种形态，**全部是运行时错误**：

| 形态 | `state.unknown_prop` 的行为 |
|---|---|
| 声明了 `var` 的类 | `SCRIPT ERROR: Invalid access to property or key 'unknown_prop'`（运行时） |
| 代理类（有 `_get`） | 同上（运行时） |
| 无代理类 | 同上（运行时） |

⇒ **GDScript 4 对属性拼写错误本来就不给编译期报错**（声明了 `var` 也一样）⇒ **代理方案既不引入新的拼写风险，也不让任何拼写更安全**。

**但这意味着编译期这道防线从来就不存在** —— 6644 个访问点里任何一个拼写错误，都会以「运行时 null」的形式在玩家侧暴露。

⇒ **必须在守卫层补上（架构侧建议的 G6）**：

> **G6 · 代理键完备性**：core 内**所有** `state.<name>` 访问点解析出的 `<name>`，必须落在 **L0 顶层 `var` 集合 ∪ L1_PROXY 键集合**之内。

**⇒ G6 与 TC-D12 互补**：TC-D12 管**字段侧**（顶层 var 的构成与遮蔽），G6 管**访问点侧**（每个访问点的名字都有归属）。**G6 同时覆盖 P3 的遮蔽检测**（同名 var 与代理键重复 ⇒ 集合交集 ≠ ∅ ⇒ 失败）。

**⇒ 但 G6 的价值需要按「读/写路径」分开陈述**（产品侧复核修正了我此前的表述，我已独立复现）：

| 路径 | 代理未登记的键 | 结果 |
|---|---|---|
| **读** `state.<未登记键>` | `_get` 返回 `null` ⇒ GDScript 4 判定「属性不存在」 | 🔴 **抛运行时错误** `Invalid access to property or key 'X'` —— **响亮失败** |
| **写** `state.set("<未登记键>", v)` | `_set` 若实现为「往 store 里塞」则**创建新键** | ⚠️ **静默成功** —— 不报错、创建垃圾键、**真字段未被写** |

**⇒ 修正后的准确结论**：
1. **半下沉不隐蔽**（读路径自己会炸）⇒ G6 的价值是「把运行时错误**提前到 CI**」，而非「防止静默污染」；
2. **同名遮蔽才是隐蔽的那个**（真实 `var` 优先 ⇒ 静默读到真值、**完全不报错**）⇒ **TC-D12③ 必须保留**；
3. **★ 写路径是唯一「不响亮」的失败模式** ⇒ 见 §3.6.2 的 **G6′**。

### 3.6.2 ★ 读写不对称：写路径是唯一「不响亮」的失败模式（产品侧提出，我采纳并定为高优先级）

**危险组合**：若某个**动态按名写入点**的键名写错、或该字段漏登记 ⇒ `state.set()` **静默创建一个垃圾键**而真字段保持原值 ⇒ **游戏状态悄悄错，测试可能仍绿**（若该路径未被断言覆盖）。

**⇒ 本工程有 13 个动态按名访问字段**（`state.get/set("<name>")` 与 `_get_dict/_set_dict(state, &"<name>")` 两种形态）。实测这 13 个名字**当前全部是 `GameState` 的真实字段** ⇒ 现状正确；**但字段下沉后若漏登记，就会命中上述静默写失败。**

#### ★ 动态按名访问的**完整形态清单（8 种）** —— 产品侧补齐 F5/F6/F7/F8

产品侧复核发现我原规格的扫描**漏了一类形态**，并报出「12 vs 13」的差异。**我已用类型感知口径独立复现并对齐**：

| 形态 | 写法 | 字段数 | 备注 |
|---|---|---|---|
| **F1** | `state.get("<name>")` | — | 接收者必须是 **GameState**（`dict.get("id")` 是假阳性） |
| **F2** | `state.set("<name>", v)` | — | 同上 |
| **F3** | `_get_dict(state, &"<name>")` | — | `industry_sim` 的 meta 兜底助手 |
| **F4** | `_set_dict(state, &"<name>", v)` | — | 同上 |
| **F5** | `_get_arr(state, &"<name>")` | **2** | `standard_wars` · `standards_held` —— **产品侧补齐** |
| **F6** | `_set_arr(state, &"<name>", v)` | **2** | 同上 —— **产品侧补齐** |
| **F7** | `_get_int(state, &"<name>")` | **2** | `cliff_success_count` · `winter_credit_penalty_year` —— **我原口径漏了 `_int` 变体** |
| **F8** | `_set_int(state, &"<name>", v)` | **2** | 同上 |

**⇒ 「12 vs 13」的差异来源已定位**：产品侧的 F1–F6 口径 = 12（缺 F7/F8）；我的口径 = 13（**含** F7/F8 的 `cliff_success_count`）⇒ **两个数都对，是口径不同**。**完整口径（8 形态）= 13 个字段、89 个访问点**。

**⇒ F5/F6 比 F1–F4 更危险**：它们的兜底是 **`set_meta`** ⇒ 字段不存在时**静默创建 meta 键**而**真字段不被写** ⇒ **状态悄悄错，且 meta 键不在 `to_dict()` 里 ⇒ 存档里看不到 ⇒ 读档后行为完全改变**（比普通静默写失败后果更重）。

**⇒ meta 旁路的实测边界**（我独立复现，**数字与产品侧初版有出入，已双向对齐**）：

| 项 | 实测值 |
|---|---|
| meta 兜底助手数 | **6 个**（`_get_arr`/`_set_arr`/`_get_dict`/`_set_dict`/**`_get_int`**/**`_set_int`**）—— 全部在 `core/industry_sim.gd:227-294` 一段内 ⇒ **meta 兜底是「局部约定」而非「全局模式」** |
| `state.*_meta(` 调用点 | **11 处**（3 `has_meta` + 3 `get_meta` + 5 `set_meta`） |
| 其中落在 6 个助手内 | **11 处（100%）** |
| **助手外（= G6″ 违规）** | **0 处** ⇒ 守卫策略 = **硬门禁** |

**⇒ 差异说明**：产品侧初版报「13 处 / 5 个助手」，我初版报「8 处 / 4 个助手」—— **两边的 `set_meta` 计数（5）一致**，差异在 `has_meta`/`get_meta` 是否计入。**权威口径 = 11 处 / 6 个助手 / 0 违规**（已写入生成器 `meta_call_sites` 字段自动统计，**不靠人工对齐**）。

**⇒ G6″ · meta 旁路守卫**：core 内 `state.has_meta/get_meta/set_meta` 调用点**必须全部落在 6 个 meta 兜底助手内**，否则报出。

**⇒ G6″ 与 `_set` 实现互为闭环**（产品侧提出，我认同）：若 `_set` 用 `set_meta` 兜底 ⇒ G6″ **立即报红**（那个调用点不在 6 个助手内）⇒ **两条规则互为闭环，不靠人工遵守**。

**⇒ 已写入基线 `rules` 段的两条新口径**：
- **`dynamic_access_rule`** —— 8 种形态 + F5–F8 的「字面量在调用点求值」+ 实测 distinct = 13
- **`meta_bypass_rule`** —— `state.get_meta/set_meta` 只允许出现在 meta 兜底助手内，否则**报出**（新增旁路 = 绕过字段体系）

**⇒ 新增 G6′（优先级高于 G6）**：

> **G6′ · 动态按名访问完备性（写路径守卫）**
> core 内**所有** `state.get("<name>")` / `state.set("<name>", ...)` / `_get_dict(state, &"<name>")` / `_set_dict(state, &"<name>")` 的 `<name>`，
> 必须 **∈ (L0 ∪ L1_PROXY 键集) ∩ 真实字段集**。
> ⇒ 覆盖**写路径**（唯一不响亮的失败模式），与 G6（读路径，把运行时错误提前到 CI）**互补**。

**⇒ 为什么 G6′ 优先级高于 G6**：G6 覆盖的读路径**已经会自己炸**（不必等守卫）；G6′ 覆盖的写路径**不会炸**。

**⇒ 对实现的额外要求（让 G6′ 结构上成立）**：若 `_set` 实现为「无脑塞进一个 Dictionary」，未登记键会被静默创建 ⇒ **不要这样写**。应按 `L1_PROXY` 登记表**显式路由**到对应子对象，并对未登记键**返回 `false`**（契约 P1 已要求）。

**⇒ 对应测试用例**：**TC-D19**（§8.3 D 组）。

---

### 3.7 9 处反向依赖的落点决策（架构师 R2 违规清零）

架构方案要求 B8 把 `GameState` → 行为模块的反向依赖从 9 处降到 0。实测 `game_state.gd` 中的反向调用（`grep -nE "EstateSim\.|IndustrySim\.|OperationsSim\.|TurnEngine\.|TradeContracts\.|GlobalTradeSim\."`）：

| # | 位置 | 调用 | 是否在读档路径 | 落点决策 |
|---|---|---|---|---|
| 1 | `:324` | `EstateSim.FOUNDER_TALENTS.has(talent_id)` | 否 | **下沉到 kernel**：`FounderTalents` 常量表移到 `core/kernel/founder_talents.gd`，`GameState` 与 `EstateSim` 同引 |
| 2 | `:381` | `EstateSim.protagonist_perk_info(...)` | 否 | **移到调用方**：`founder_talent()` 保留为纯数据（返回 `founder_talent_id` 字符串），UI 侧改调 `EstateSim.protagonist_perk_info(state.founder_talent_id)` |
| 3 | `:485` | `EstateSim.site_market_value(lm, m_s, year, month)` | 否 | **下沉到 kernel**：`PriceMath.site_market_value(...)`（纯函数，无状态依赖） |
| 4 | `:486` | `IndustrySim.wonders_book_value(self)` | 否 | **移到调用方**：`asset_breakdown()` 改为返回「地产部分」，奇观估值由 UI/财报侧调 `IndustrySim.wonders_book_value(state)` 补入 |
| 5 | `:530` | `OperationsSim.primary_project(self)` | 否 | **移到调用方**：`add_rd_bonus()` 内的主项目查询改由调用方传入 |
| 6 | `:535` | `EstateSim.era_ops_mult(year)` | 否 | **下沉到 kernel**：`EraCurve.era_ops_mult(year)`（架构方案 §B1 已迁 `EraCurve`，此处跟随） |
| 7 | `:620` | `TurnEngine.scenario_end_year(self)` | 否 | **下沉到 kernel**：`ScenarioDefs.end_year_for(scenario_id: String)` —— **传纯值，不传 `self`**（否则构成 L0→L1 边，违反 R1「kernel 零 core 出边」） |
| 8 | `:828` | `TurnEngine.scenario_end_year(self)` | 否 | 同 #7，同一 kernel 函数 |
| 9 | `:1329` | `TurnEngine.scenario_end_year(st)` | **是（读档路径）** | 同 #7。**注意：`from_dict` 构造阶段 `st` 尚未完全就绪**，此处必须只依赖 `st.year`/`st.month`/`st.endless_mode`/`st.hof_terminal_recorded` 四个已赋值字段 |
| 10 | `:1602` | `TradeContracts.restore(st, _dup_dict(d, "contract_book"))` | **是（读档路径）** | **读档后置修复**（见 §4.8） |
| 11 | `:1604` | `GlobalTradeSim.ensure_nodes(st)` | **是（读档路径）** | **读档后置修复**（见 §4.8） |

> 实测共 **11 处调用点**（架构方案原记为「9 处」是笔误 —— 架构侧已复核确认 **11 处正确**，并已更正主文档）。

**`scenario_end_year` 是 ROI 最高的一个**：3 处调用（`:620`/`:828`/`:1329`）共用 1 个替代落点。

**落点命名与形态（架构侧已裁决）**：

```gdscript
# core/kernel/scenario_defs.gd
class_name ScenarioDefs
extends RefCounted

const SCENARIO_DEFS: Dictionary = { ... }   # 真身自 turn_engine.gd:5 迁入

static func end_year_for(scenario_id: String) -> int:
	var sdef: Dictionary = SCENARIO_DEFS.get(scenario_id, {}) as Dictionary
	return int(sdef.get("end_year", 2026))
```

**⚠️ 关键约束：参数必须是纯值 `scenario_id: String`，不得传 `state`** —— 传 `state` 会形成 kernel → L0 的出边，违反 R1「kernel 零 core 出边」（当前违规数为 0，不得因 B8 引入新违规）。

**外部影响面 = 7 处**（`SCENARIO_DEFS` 真身迁移）：`progression_sim.gd:419/651` + `scenes/main.gd:2360/2364/2377/2440/2648`。
**保持这 7 处零改动的做法**（架构侧已实测可行）：在 `turn_engine.gd` 加 **facade 常量转发** `const SCENARIO_DEFS := ScenarioDefs.SCENARIO_DEFS`。

**⚠️ 前置条件（架构侧实测发现的第 4 类静态分析陷阱 TR14）**：跨类 `const` 转发**必须在项目已 `--import` 之后**才可解析；未 import 时首次运行报 `Parse Error: Could not resolve external class member "TABLE"`。
⇒ **CI 安全**（`ci.yml` 已是「先 `--headless --path godot_v2 --import --quit` 再跑套件」的顺序），但**新克隆的开发者若直接 `godot -s res://tests/xxx.gd` 而不先 import 会踩到** ⇒ 建议在 README / 开发指引写明「首次拉取后先跑一次 `--import`」。

**`scenario_end_year` 不变量（产品侧要求）**：#7/#8/#9 三处都依赖同一个终局年份常量。**B8 前后该函数的返回值必须逐值相等**（它决定终局年份 = 玩家可见数值）。验收方式：见 §8.3 TC-D11。

---

## 4. 存档兼容契约

### 4.1 契约条款

| 条款 | 内容 |
|---|---|
| **C-KEY** | `to_dict()` 返回的 Dictionary 键集 **必须恰好等于 241 个既有键**（240 字段键 + `save_version`）。增一个键 = 破坏契约。 |
| **C-ORDER** | 键**顺序**保持与现状一致（`save_version` 在首位）。JSON 序列化按插入序输出，顺序变化虽不影响 `from_dict` 但会影响 diff 可读性与外部工具，故一并冻结。 |
| **C-VER** | `MIN_SAVE_VERSION = 3` **不变**。`SAVE_VERSION` 由 4 → **5**（主理人 Q2 裁决，本轮 commit 处理）：6 个新键（`service_equipment` / `empire` / `ipo_month` / `auto_staffing_enabled` / `staff_backfill` / `last_staffing_turn`）自 v4 之后加入，若版本号不变则「v4 档」与「更早的 v4 档」无法区分，后续再加键会彻底失控。**bump 只加版本号、不改任何键名与语义** ⇒ 老档仍可读。 |
| **C-BACK** | `from_dict()` 必须接受 `save_version ∈ {3, 4, 5}`；`sv < 3` 拒绝（保持现有错误文案）；`sv > 5` 拒绝。**bump 到 5 后必须新增 `sv == 4` 分支**（见 §4.3）。 |
| **C-UNKNOWN** | `from_dict()` 必须容忍未知键（未来版本字段）。实测当前已容忍（`state.get()` 语义）。 |
| **C-DEPTH** | 所有容器字段在写出与读入时均深拷贝（`duplicate(true)`），不得出现 `to_dict()` 返回值与 `state` 内部共享引用。 |

### 4.2 现有键清单（契约基线，241 键）

<details>
<summary>展开完整 241 键清单（按 <code>to_dict()</code> 出现顺序）</summary>

```
save_version, year, month, turn_index, rng_seed, company_name, protagonist_id, protagonist_title,
founder_name, founder_talent_id, cash, service_equipment, empire, debt, debt_monthly_rate,
reputation, rep_progress, rd_bonus, sales_bonus, temp_sales_boost, temp_sales_months,
temp_sales_penalty, temp_sales_penalty_months, office_tier, next_project_id, next_product_id,
next_order_id, next_lawsuit_id, next_rival_prod_id, next_generic_talent_id, next_oem_id,
owned_sites, staff, hired_talent_ids, agencies, active_projects, own_products, off_shelf_log,
pending_orders, rivals, rival_products, rival_sites, category_markets, generic_candidates,
pending_npc_event, npc_events_resolved, newspapers, newspaper_unread, inbox_messages,
next_inbox_id, pending_tenant_offers, oem_contracts, factory_used_this_month,
outsource_used_this_month, outsource_used_by_foundry, total_oem_profit, last_debt_rep_year,
debt_cycle_peak, serviced_principal, spy_last_turn_by_op, category_max_version, history,
last_month_summary, stocks, stock_realized_profit, ipo_completed, ipo_valuation, ipo_year,
ipo_month, legal_shield_active, intel_reports, active_lawsuits, poach_discount_ids, poach_talks,
spy_ops_done, lawsuits_won, pending_era_event, deferred_era_ids, triggered_event_ids,
unlocked_features, achieved_milestones, completed_era_quests, annual_awards, total_revenue,
total_patent_income, total_own_products_launched, total_premium_products, peak_net_worth,
bankrupt, completed_43_years, final_month_settled, hof_recorded, hof_terminal_recorded,
leased_rep_awarded, office_facilities, acquired_rival_ids, nemesis_ids, defeated_nemesis_ids,
ma_deals_done, last_store_overflow_pct, last_store_load, last_store_cap, auto_renew_agencies,
auto_restock_enabled, auto_ops_mode, protect_retail, auto_fair_pricing, auto_staffing_enabled,
staff_backfill, last_staffing_turn, last_auto_ops_report, pending_decisions,
last_decision_receipts, quiet_visitors, rd_tech_platforms, mission_used_turns,
last_turn_breakdown, active_patent_royalties, chronicle, last_expo_turn, company_ad_tier,
company_ad_slogan, month_cash_open, month_ledger, distributors, channel_race,
distributor_policy, vendor_sales_history, holding_high_annual_rate, ever_owned_landmarks,
scenario_id, start_year, hardcore_mode, endless_mode, hof_43y_recorded, era_quest_progress,
contract_book, guide_paused, last_buyback_turn, last_dividend_year, story_flags, ipo_guidance,
last_offering_turn, ipo_offering_count, ipo_external_equity_pct, ma_integration, rival_price_war,
challenge_mode, protag_goal_done, highest_grade_rank, executives, doctrine, standard_wars,
standards_held, cliff_decisions, cliff_success_count, cliff_buyout_discounts,
winter_distressed_rivals, winter_credit_penalty_year, liquidity_crisis,
bridge_loan_freeze_until, overtaken_rivals, nw_ladder_rank, ecosystem_level, ecosystem_devs,
ecosystem_revenue_total, overseas_markets, overseas_revenue_total, wonders_built,
exec_brief_acted, executive_office, retired_legacy, mentor_links, npc_difficulty,
startup_rescue_loan_used, tax_year_profit, tax_loss_buckets, ad_low_roi_months,
last_income_tax_info, global_trade_nodes, trade_export_license, trade_batches, trade_incidents,
trade_incident_cooldowns, trade_sourcing_buffs, trade_autopilot_tier, trade_settled_batches,
trade_next_batch_id, trade_pending_refunds, trade_jpkr_quake_until, trade_jpkr_alt_until,
trade_last_month_net, trade_last_month_gross, q4_overseas_best_ratio, active_tech_projects,
factory_yield_level, agency_leaps_done, vendor_block_until, grey_market_rd_boost, active_city,
sv_opened, sv_open_mode, sv_free_rent_until, sv_blueprints, sv_blueprints_done,
domestic_tender_offer, domestic_tender_active, sv_relay_launches, sv_bubble_deals,
sv_bubble_dealt_ids, tender_wins_count, offshore_structure, offshore_setup_until, strategic_vc,
vc_rounds_done, last_vc_round_turn, last_vc_round_rev12, listing_venue, hk_secondary_listed,
inst_trust, last_clean_audit_turn, short_war, short_wars_won, short_wars_total,
last_short_war_end_turn, insider_blackout_until, buyback_reissue_lock_until, ach_cache_score,
ach_cache_grade, ach_cache_pillars, ach_hint_flags, notice_budget_month, wind_rumors,
strategic_mandate, mandate_locked_quarter, mandate_non_default_quarters, profitable_streak_months,
sp_releases_count, global_odm_offers, global_odm_active, odm_contracts_completed
```

**注**：`rep_last_delta` **不在**键清单中（`game_state.gd:45-47` 明确注明「不入存档」）。
</details>

### 4.3 版本迁移分支设计

**v3 → v4 的真实差异不是「一个版本」，而是三个历史快照**：

| 快照 | `save_version` | 键数 | 玩家持有情况 |
|---|---|---|---|
| `v3.0.0` tag（`bc90dd85`，2026-12-14 发布） | 3 | **117** | ✅ v3.0.x 玩家手里有 |
| `cc3c87f^`（v3.8.0 开发中，v3 末代） | 3 | **150** | ✅ v3.x 后期玩家手里有 |
| `v3.8.0` tag（`879d7615`，2026-12-28 发布） | 4 | **235** | ✅ 当前公开版玩家手里有 |
| 工作区当前（含 6 个未发布新键） | 4 | **241** | ✅ 开发中玩家手里有（未发布） |
| **本轮发布后** | **5** | **241** | — |

**关键结论**：v3 的键集本身在 v3.x 内部就漂移过（117 → 150），所以 `from_dict()` 不能假设「v3 档有固定的 150 键」。**必须对所有缺失键走默认值路径**，不能只针对「v3 新增字段」写迁移分支。

**★ bump 到 `SAVE_VERSION = 5` 后的分支设计（主理人 Q2 裁决）**：

6 个新键在 v4 档里**不存在** ⇒ 读入时走 `d.get(key, default)` 兜底（功能上能读）。**但必须显式加 `sv == 4` 分支**，否则「v4 档」与「v5 档」的差异只体现在版本号上，字段初始化路径不显式 —— 后续再加键时无从判断该加在哪个分支。

```gdscript
# 从 from_dict 尾部抽出，四个分支互斥、顺序固定
if sv < 4:
    _migrate_v3_to_v4(st)      # 现有 3 条：ensure_nodes / trade_export_license / anti_smuggling_1998
elif sv == 4:
    _migrate_v4_to_v5(st)      # 新增：显式初始化 6 个新键（见下表）
```

**`_migrate_v4_to_v5(st)` 应显式初始化的 6 个字段**（用**静默默认值**，与主理人 PITFALLS `[save/backwards-compat]` 一致 —— 对旧档新增追踪字段**不得**使用非静默默认值）：

| 字段 | v4 档缺失时的值 | 依据 |
|---|---|---|
| `service_equipment` | `0` | 自营售后设备净值，无设备即 0 |
| `empire` | `{}` | 历史经营记录，空字典 |
| `ipo_month` | **`1`** | 与 `from_dict` 默认对齐（Q1 已修正 var 默认为 1） |
| `auto_staffing_enabled` | `true` | **与 `from_dict` 默认逐键相等**（架构侧裁决，见下方规则） |
| `staff_backfill` | `{}` | 自动补员目标，空 |
| `last_staffing_turn` | `-1` | 无补员记录 |

**⚠️ 迁移分支只允许「补默认值 / 补推导值 / 补白名单」，不允许「删除或改写玩家已有数据」**（契约 E3）。且必须**幂等**（重复读同一档结果一致）。

#### ★ 迁移默认值的统一规则（架构侧裁决）：**逐键等于 `from_dict` 的默认值**

> **迁移分支对某个缺失键给出的默认值，必须与 `from_dict` 对同一缺失键给出的默认值【逐键相等】。**

**理由**（这是往返一致性的根源，不是数值偏好问题）：同一份缺键的旧档，**走迁移路径**与**走普通路径**若得到不同值 ⇒ 状态分叉 ⇒ 「读旧档 → 存新档 → 再读」与「直接读旧档」结果不同 ⇒ **往返一致性被破坏**。

**⇒ 架构侧裁决：`auto_staffing_enabled` 的迁移默认值 = `true`**（与 `from_dict` 的 `d.get("auto_staffing_enabled", true)` 逐键相等）。

**⇒ 我先前的顾虑（曾提 Q14 建议用 `false`）不成立**，理由是事实核对：
- `auto_staffing_enabled` **在 v4 存档里是有的**（`game_state.gd:993` 已写入）⇒ 迁移分支只在**读 v3 档**（v3 无此键）时才需要兜底 ⇒ 那时面对的就是「键缺失」⇒ 应取 `from_dict` 的默认。
- 实测确认：`var auto_staffing_enabled: bool = true`（`:162`）与 `d.get("auto_staffing_enabled", true)`（`:1378`）**当前已经一致** ⇒ 它**不在**那 10 个非对称字段里。

**⇒ 这条规则顺带解释了 Q1 修复的本质**：`var ipo_month` 改成 `1` 是**在消除非对称**，而不是在选数值。方向正确。

#### ★ DG-8 · 迁移默认值表必须与 `from_dict` 默认值表**结构上**相等（不做事后断言）

**实现方式（架构侧建议，我采纳并强化）**：迁移分支**不得内联写默认值**，而应**复用 `from_dict` 用的同一个默认值来源**（一个共享的 `DEFAULTS` 常量/字典）。

⇒ 这样「两者相等」**不是靠人记住，而是结构上无法不等** ⇒ 比事后断言更彻底。

| # | 要求 |
|---|---|
| **DG-8a** | 存在**单一**默认值来源（如 `GameState.DEFAULTS`），`from_dict` 与 `_migrate_v4_to_v5` **都从它取值** |
| **DG-8b** | 迁移分支**不得**出现字面量默认值（`d.get(key, true)` 这类硬编码在迁移函数里即违规） |
| **DG-8c** | 新增字段时，**只改 `DEFAULTS` 一处**即可同时影响普通读档与迁移读档 |
| **DG-8d** | 断言：`from_dict` 与各迁移分支对**同一缺失键**的默认值**逐键相等**（由 DG-8a 的结构保证，断言仅作兜底） |
| **DG-8e** | **`var` 默认值也取自 `DEFAULTS`** —— 覆盖**第三路**默认值来源 |

#### ★ DG-8e：第三路默认值来源（「全新开局」路）

DG-8a/b/c/d 只统一了 `from_dict` 与迁移分支**两路**。但**第三路仍在**：

| 路径 | 默认值来源 | DG-8 覆盖？ |
|---|---|---|
| ① **全新开局** `new()` | `var x: T = <字面量>` | ✗ **未覆盖**（DG-8e 补上） |
| ② 读普通存档 `from_dict` | `d.get(key, <默认值>)` | ✓ 8a/8b |
| ③ 读旧档迁移 `_migrate_v4_to_v5` | 迁移分支内取值 | ✓ 8a/8b |

**⇒ 若 ① 与 ② 仍各写一份字面量**，则「全新开局」与「读一份缺该键的存档」仍会分叉 —— **与 DG-8 同源，但 DG-8 没覆盖**。

**⇒ 架构侧已实测可行**（Godot 4.3 stable，最小工程），我亦独立复现：

```gdscript
const DEFAULTS := {"cash": 100000, "ipo_month": 1, "reputation": 14}
var cash: int = DEFAULTS["cash"]                                  # ① 全新开局
static func from_dict(d: Dictionary) -> DefProbe:
    s.cash = int(d.get("cash", DEFAULTS["cash"]))                  # ② 读普通档
```
```
new_cash=100000  new_ipo=1  new_rep=14
dict_cash=100000  dict_ipo=1  dict_rep=14
THREE_SOURCES_CONSISTENT=true
```
⇒ **GDScript 4.3 允许 `var` 初始化器引用同类 `const` 字典** ✓ ⇒ 三路可共用一个来源。

**⇒ DG-8e 的价值**：单一来源后，「`var` 默认 ≠ `from_dict` 默认」**不可能再发生** ⇒ §4.5 的静态不匹配清单**自动收缩**（见 Q15 分类）。

#### ★ DG-8e 的分治形态 + DG-8f（架构侧实测修正，我独立复现）

**⚠️ 我原写的「三路可共用一个来源」不完整** —— 架构侧实测发现更精确的边界，我已复现：

```gdscript
const DEFAULTS := {"items": [], "meta": {"k": 1}}
var items_direct: Array = DEFAULTS["items"]
# => ERROR: Array is in read-only state.
# => SCRIPT ERROR: Invalid assignment on read-only value (on base: 'Dictionary').
var items_copy: Array = DEFAULTS["items"].duplicate()   # ✓ 可写、跨实例隔离
```

**⇒ GDScript 4.3 的 `const` 字典的嵌套集合是【只读】的** ⇒ **集合字段绝不能直接引用 `DEFAULTS`**。

**⇒ 但失败模式是「响亮」的**（比静默数据损坏好）：我实测的直接引用是 **Parse Error**（`Identifier "items_direct" not declared in the current scope`）⇒ **脚本直接编译失败**，当场可见、不会静默污染数据。

**⇒ 实测类型分布（`GameState` 241 字段）**：

| 类型 | 数量 | 默认值情况 | DG-8e 处置 |
|---|---|---|---|
| **标量**（int/float/bool/String） | **143** | **41 个非平凡**（`cash=100000`/`year=1984`/`reputation=14`/`rng_seed=19840101`…），其余平凡 | ✅ `var x: T = DEFAULTS["x"]`（实测三路一致） |
| **集合**，默认空 | **96** | `= []` / `= {}` | **保持字面量** —— 本就正确，**不进 `DEFAULTS`** |
| **集合**，默认非空 | **2** | `office_facilities` · `executives` | ⚠️ `DEFAULTS["k"].duplicate()`；**含嵌套集合时用 `.duplicate(true)`**（深拷贝），否则副本内部仍共享只读子字典 |

**⇒ 实际需改动的只有 41 个非平凡标量 + 2 个非空集合**，**不是 241 个** ⇒ **DG-8e 的改动面远小于原设想**。

**⇒ DG-8e（修正形态）**：
- **标量字段**：`var x: T = DEFAULTS["x"]` ✓
- **集合字段**：**禁止** `var x = DEFAULTS["k"]`；要么保持 `= []`/`= {}` 字面量，要么 `DEFAULTS["k"].duplicate()`（嵌套时 `.duplicate(true)`）

**⇒ DG-8f · 集合字段不得直接引用 `DEFAULTS`**（新守卫）：
> 扫描 `var x: Array|Dictionary = DEFAULTS["k"]`（**无 `.duplicate()`**）⇒ 违规。
> **理由**：GDScript 4.3 的 const 嵌套集合只读，直接引用会让该字段**永久只读**，后续任何写操作立即失败（实测为 Parse Error）。

**⇒ 实测副本隔离性**（我验证）：
```
COPY_ISOLATED=true      # .duplicate() 后两实例互不影响
DEEP_ISOLATED=true      # .duplicate(true) 嵌套也隔离
CONST_NOT_POLLUTED=true # const 本身未被污染
```

**版本分支设计（`from_dict` 伪码）**：

```gdscript
static func from_dict(d: Dictionary) -> GameState:
    last_load_error = ""
    var sv := _safe_int(d.get("save_version", 1), 1, 1, 1000000)
    if sv < MIN_SAVE_VERSION:   # sv < 3
        last_load_error = "该存档为旧版 v%d 格式，v3.0 全新架构不再兼容 v2.x 旧档，请开启新局或覆盖该槽位。" % sv
        return null
    if sv > SAVE_VERSION:       # sv > 4
        last_load_error = "该存档来自更新版本（v%d），当前 v%d 无法读取。" % [sv, SAVE_VERSION]
        push_warning("GameState: save_version %d is newer than supported version %d" % [sv, SAVE_VERSION])
        return null
    if not d.has_all(["year", "month"]):
        last_load_error = "存档缺少游戏日期。"
        return null

    var st := GameState.new()
    # ---- 阶段 1：按组反序列化（241 键全覆盖，缺失键走默认值）----
    _deser_timeline(st, d)      # 4 键
    _deser_identity(st, d)      # 20 键
    _deser_finance(st, d)       # 67 键
    ...                        # 共 16 组
    # ---- 阶段 2：版本相关迁移（互斥分支，顺序固定）----
    if sv < 4:
        _migrate_v3_to_v4(st)
    elif sv == 4:
        _migrate_v4_to_v5(st)
    return st
```

**`_migrate_v3_to_v4(st)` 现有内容必须保留**（`game_state.gd:1603-1609`）：
```gdscript
if sv < 4:
    GlobalTradeSim.ensure_nodes(st)
    var ym_mig: int = st.year * 100 + st.month
    if st.year >= 1994 and st.trade_export_license.is_empty():
        st.trade_export_license = "self" if ym_mig >= 200407 else "proxy"
    if ym_mig >= 199807 and not st.story_flags.has("anti_smuggling_1998"):
        st.story_flags["anti_smuggling_1998"] = true
```
这三条是**唯一**的 v3→v4 语义迁移（实测：v3.0.0 档加载后 `trade_export_license` 正确变为 `"proxy"`，`global_trade_nodes` 补齐 6 个节点）。

### 4.4 缺失字段默认值策略（`MIN_SAVE_VERSION = 3` 前提下）

**裁决：统一用「`d.get(key, DEFAULT)` + 特殊迁移」双轨，禁止为 85 个 v4 新增字段逐个写迁移分支。**

理由（实测支撑）：
1. 85 个 v4 新增键**全部**已在 `from_dict()` 中有读取路径（程序化校验：`d.get` / `_dup_dict` / `_dup_arr` / `_dup_record_array` / `d.has` 五种形态，缺失 0 个）。
2. 缺失键的默认值**已经**与 `var` 声明默认值对齐 —— 实测 241 字段中只有 **11 个**存在 `var` 默认值 ≠ `from_dict` 默认值（见下表），其余 230 个完全一致。
3. 逐字段写迁移分支 = 85 段新代码 = 85 个可写错的点，且每加一个字段就要再改一次。

**逐类字段的处理方式**：

| 类别 | 字段数 | 处理方式 | 示例 |
|---|---|---|---|
| **A. 标量，var 默认 == from_dict 默认** | 约 60 | `d.get(key, VAR_DEFAULT)`，零特殊处理 | `sv_opened` → `d.get("sv_opened", false)` |
| **B. 容器（Array/Dictionary），默认空** | 约 24 | `_dup_arr(d, key)` / `_dup_dict(d, key)` / `_dup_record_array(d, key)` —— 注意深拷贝 | `sv_blueprints` → `_dup_record_array(d, "sv_blueprints")` |
| **C. var 默认 ≠ from_dict 默认**（**11 个，必须逐个核对**） | 11 | 保留现有 `from_dict` 逻辑不动 | 见 §4.5 表 |
| **D. 枚举/白名单字段** | 约 6 | 现有白名单过滤逻辑保留（如 `overseas_markets` 白名单 6 项、`wonders_built` 白名单 3 项、`challenge_mode` 白名单 3 项、`doctrine` 白名单 3 项） | — |
| **E. 依赖其他字段计算默认值的字段** | 约 5 | 保留现有 fallback 链（如 `total_patent_income` ← `own_products` 求和） | 见 §4.5 表 |
| **F. 有历史语义分支的字段** | 约 8 | 保留现有分支（如 `temp_sales_boost` 负值迁移、`auto_ops_mode` ← `auto_restock_enabled`、`npc_difficulty` ← `hardcore_mode`） | — |
| **G. `sv < 4` 专属迁移** | 3 | `_migrate_v3_to_v4()` 内处理 | `trade_export_license` / `global_trade_nodes` / `story_flags` |

### 4.5 10 个「var 默认 ≠ from_dict 默认」字段（**必须逐个核对，不可批量替换**）

> **数量已随 Q1 裁决更新**：原为 11 个，其中 `ipo_month`（var 默认 `0` vs from_dict 默认 `1`）已由主理人**立即修正为 var 默认 `1`**（`game_state.gd:110`，与 `from_dict` 对齐）⇒ 现存 **10** 个。
> **实测确认修正效果**：修正前往返非对称 **7 处**，修正后 **3 处**（`ipo_month` 已消解）。这是**现存缺陷的修复，不是 B8 引入的**。

| 字段 | `var` 声明默认 | `from_dict` 实际默认 | 差异性质 | 处理 |
|---|---|---|---|---|
| `debt_cycle_peak` | `0` | `st.debt` | 依赖 `debt` | 保留 `maxi(st.debt, d.get(...))` |
| `total_patent_income` | `0` | `pat_sum_fallback`（由 `own_products` 求和） | 依赖其他字段 | 保留 `maxi(fallback, d.get(...))` |
| `total_own_products_launched` | `0` | `st.own_products.size()` | 依赖其他字段 | 保留 |
| `total_premium_products` | `0` | `premium_fallback`（按 `weighted_score >= 80` 统计） | 依赖其他字段 | 保留 |
| `peak_net_worth` | `100000` | `st.cash` | 依赖其他字段 | 保留 |
| `final_month_settled` | `false` | `st.completed_43_years or legacy_resume` | 依赖其他字段 + legacy 推断 | 保留 |
| `month_cash_open` | `100000` | `st.cash` | 依赖其他字段 | 保留 |
| `executives` | `{"cto":-1,"coo":-1,"cfo":-1}` | `{}` → 再用 `staff` 重建校验 | 依赖其他字段 + 白名单 | 保留（`:1442-1457`） |
| `doctrine` | `""` | `null` → 走 `d.has("doctrine")` 三分支 | 特殊分支 | 保留（`:1458-1471`） |
| `npc_difficulty` | `"standard"` | `""` → 白名单回退 `hardcore`/`standard` | 白名单 | 保留（`:1515-1519`） |

### 4.6 「序列化层与字段布局解耦」的具体实现方式

**禁止做法**：把 241 字段拆进子对象后自动生成 `to_dict()/from_dict()` —— 那会让存档结构随字段布局漂移，直接违反 C-KEY。

**裁决做法：三层解耦 + 显式键清单。**

```
┌──────────────────────────────────────────────────────────────┐
│ 第 1 层：键契约层（core/save_contract.gd，纯数据）              │
│   SAVE_KEYS_V4: PackedStringArray = [241 个字面量键]            │
│   SAVE_KEYS_V3: PackedStringArray = [150 个字面量键]            │
│   GROUP_OF_KEY: Dictionary = { "year": "timeline", ... }        │
│   —— 键名与分组在此固化，永不随字段布局变化                    │
└──────────────────────────────────────────────────────────────┘
                              │ 引用（不复制）
┌──────────────────────────────────────────────────────────────┐
│ 第 2 层：序列化层（core/game_state_serialize.gd，静态函数）     │
│   static func to_dict(st) -> Dictionary:                       │
│       按 SAVE_KEYS_V4 顺序遍历，逐键从 st 取值                  │
│   static func from_dict(d) -> GameState:                      │
│       按组调用 _deser_<group>(st, d)                           │
│   —— 只认「键名 ↔ 取值方式」，不认「字段住在哪个对象」          │
└──────────────────────────────────────────────────────────────┘
                              │ 取值
┌──────────────────────────────────────────────────────────────┐
│ 第 3 层：字段布局层（core/game_state.gd，241 个 var）          │
│   —— 本轮完全不动；未来若字段下沉，                             │
│      只需改第 2 层该键的取值表达式，第 1 层零改动              │
└──────────────────────────────────────────────────────────────┘
```

**关键设计点**：

1. **键名是字符串字面量，不是字段名的反射**。序列化层写 `out["owned_sites"] = st.owned_sites.duplicate(true)`，而不是 `out[st.get_property_list()...]` 或任何「遍历对象属性自动生成」的写法。这样即使 `owned_sites` 搬到 `st.estate.owned_sites`，序列化层只需把 `st.owned_sites` 改成 `st.estate.owned_sites` —— **键名 `owned_sites` 与其在 JSON 中的位置完全不变**。

2. **`from_dict` 的分组只影响代码组织，不影响读取语义**。每个 `_deser_<group>(st, d)` 内部仍然用 `d.get("key", default)`，缺失键走默认值，与现在行为一致。

3. **禁止「自动生成」序列化代码**。若用工具/宏从字段列表生成 `to_dict`，一旦字段下沉，生成器会产出 `st.estate.owned_sites` → 键名不变；但如果生成器同时改了键名（如加前缀 `estate_owned_sites`），存档立刻损坏。**契约要求：键名是手写字面量，且由 `SAVE_KEYS_V4` 常量做双重校验**（§7 TC-01 断言 `to_dict().keys()` 与常量完全相等）。

4. **`rep_last_delta` 的特殊地位**：它入 `GameState` 但不入存档。`SAVE_KEYS_V4` 中**没有**它。序列化层遍历 `SAVE_KEYS_V4` 而非遍历字段列表，天然保证这类字段不会被误写入。

5. **子对象不得自行序列化（显式条款）**：
   > **子对象的键由 `GameState.to_dict()` 手写字面量枚举，不由子对象自己序列化。**
   >
   > 子状态对象**禁止**实现 `to_dict()` / `to_save_dict()` / `serialize()` 之类自有序列化入口，**禁止**被反射遍历。理由：一旦子对象自行决定键名/顺序/深拷贝语义，这三项都会漂移 → 直接破坏 N-10。子对象只提供**数据**与**组内私有方法**，序列化是 `GameState`（或序列化层）的唯一职责。

   **实测支撑**：当前 `to_dict()` 是**纯手写字面量枚举**（`"empire": empire.duplicate(true)` 这种形式），全 `core/` 的 `get_property_list` / `property_list` 命中 **0 处** ⇒ 字段下沉**天然不改键名**。这条必须在 B8 后保持（TC-D17① 守卫）。

6. **深拷贝语义必须保持**：`to_dict()` 现有大量 `.duplicate(true)`（如 `"empire": empire.duplicate(true)`）。字段下沉后若子对象里存的是 Dictionary/Array，**深拷贝不得退化为浅拷贝** —— 否则 `to_dict()` 的返回值会与 `state` 内部共享引用，调用方一改就污染运行态。TC-D17③ + TC-C05/C06 双向守卫。

### 4.7 已实测的存档行为基线（回归对照）

以下为**当前代码实测结果**，作为 B8 重构后的对照基准：

> ⚠️ **本表基线已随 Q1 裁决更新**，且**必须固定「规范夹具」**才能比较：
>
> **★ 两个「非对称」口径的关系（架构侧澄清，我已核对）**：
>
> | 口径 | 含义 | 数量 | 夹具依赖 |
> |---|---|---|---|
> | **A. 字段级静态不匹配** | `var` 默认 ≠ `from_dict` 默认 的**字段个数** | **11 → 10** | **无**（纯静态） |
> | **B. 往返值差异** | 规范夹具下 `from_dict(to_dict(st))` 与 `st` **值不同**的字段数 | **7 → 6** | **有** |
>
> ⇒ **A ⊇ B** —— 静态不匹配是**潜在来源**，往返差异是**实际观测到的子集**。某些静态不匹配在给定夹具下**不显现**（该字段在夹具里被后续逻辑覆盖，或压根不在夹具状态里）。
> ⇒ **所以「10 vs 6」不是矛盾，是超集与子集。**
>
> **规范夹具（canonical fixture）** —— 一份「真实中局」状态：
> ```
> cash=777777, debt=6789, reputation=55, year=1999, month=7
> owned_sites = [{landmark_id:1, mode:"owned", city:"zgc"}]
> staff       = [{id:1, name:"A", room:"lab"}]
> history     = [{turn:10, date:"1985-03"}]
> month_ledger= {sales_revenue:500, ma_operating_income:7}
> ```
>
> **实测（同一夹具，唯一变量 = `ipo_month` 默认值）**：
>
> | | 非对称处数 | 差异字段 |
> |---|---|---|
> | 修正前（var 默认 `0`） | **7** | `founder_name` · `founder_talent_id` · `debt_cycle_peak` · **`ipo_month`** · `leased_rep_awarded` · `month_ledger` · `ever_owned_landmarks` |
> | 修正后（var 默认 `1`） | **6** | 同上去掉 `ipo_month` |
>
> ⚠️ **注意**：非对称数量**依赖夹具** —— 空状态夹具只有 3 处（`founder_name`/`founder_talent_id`/`month_ledger`），加 `history` 会多出 `history` 一处。**⇒ 对比任何非对称数字时必须声明所用夹具**，否则数字不可比。**实施时应以重跑后的实测值为准**，不要沿用旧基线。

| 场景 | 实测结果 |
|---|---|
| v4 档 → `from_dict` → `to_dict()` | 键集**完全相等**（241 = 241） |
| v4 档 → `from_dict` → `to_dict()` 值差异 | **7 处**（见 §7 TC-03 的白名单） |
| v3.0.0 档（117 键，`save_version=3`） | 加载成功；`trade_export_license` 迁移为 `"proxy"`；`global_trade_nodes` 补齐 6 节点 |
| v3 末代档（150 键，`save_version=3`） | 加载成功 |
| v3.8.0 档（235 键，`save_version=4`） | 加载成功；6 个新增键取默认值 |
| 缺 `year`/`month` | 拒绝，`last_load_error = "存档缺少游戏日期。"` |
| `save_version = 2` | 拒绝，错误文案为 v2.x 不兼容提示 |
| `save_version = 5` | 拒绝，`push_warning` + `last_load_error` |
| 含未知键 | **接受**（`state.get` 语义，未知键被忽略） |
| `save_version = 4`（bump 前） | 加载成功；6 个新键取默认值 —— **bump 到 5 后须加 `sv == 4` 迁移分支**（§4.3） |

---

### 4.8 读档路径的「后置修复」步骤（产品侧硬要求）

`from_dict()` 构造阶段，子状态对象**尚未完全就绪**（子对象引用未注入、依赖字段未回填）。因此以下 3 处**不能**简单搬进子对象方法，必须作为**读档后的后置修复步骤**执行，且顺序固定：

| 顺序 | 步骤 | 现状位置 | 为什么不能前置 |
|---|---|---|---|
| **P1** | `TradeContracts.restore(st, _dup_dict(d, "contract_book"))` | `game_state.gd:1602` | 依赖 `contract_book` 已从档中读出并写入子对象；`restore` 内部会改写合约状态 |
| **P2** | `GlobalTradeSim.ensure_nodes(st)` | `game_state.gd:1604` | 依赖 `global_trade_nodes` 已就位；会按当前年份补齐节点 |
| **P3** | 终局判定 `scenario_end_year` 参与的 `legacy_resume` 推断 | `game_state.gd:1329` | 依赖 `year`/`month`/`endless_mode`/`hof_terminal_recorded` 四个字段已回填 |

**执行位置裁决**：这三步**留在 `from_dict()` 的尾部**（`GameState` 层），**不搬进子对象**。理由：
- `from_dict` 是**静态工厂**（`game_state.gd:1191`），返回 `GameState` 实例；子对象在工厂内部构造，若把后置修复放进子对象方法，等于让子对象反向调用工厂的组装逻辑，违反分层。
- 产品侧要求「读档路径的后置修复与主理人 PITFALLS `[save/backwards-compat]` 规则保持一致」—— 即：**对旧档新增追踪字段一律使用静默默认值，不得在读档路径上抛错或中断**。

**读档后置修复的守则**：

| 规则 | 内容 |
|---|---|
| **F1 静默** | 后置修复不得 `push_error`、不得中断读档。失败时降级为「字段取默认值」 |
| **F2 幂等** | 同一份档重复读档，后置修复的结果必须一致（不得累积） |
| **F3 无存档副作用** | 后置修复**不得**新增存档键。它只改内存状态，下次存盘时自然落盘 |
| **F4 顺序固定** | P1 → P2 → P3，不得调换（P3 依赖 P1/P2 之后的 `year`/`month` 终局推断） |

---

### 4.9 A17 硬约束：`new_month_ledger()` 桶声明保持 17 键

**产品侧 A17**：`new_month_ledger()` 的返回值**桶数恒为 17**。

**为什么这条在 B8 特别危险**：拆分 `GameState` 时，实现者极容易「顺手」把 3 个运行时动态桶补进 `new_month_ledger()` 的返回值 —— 那一改就**改变了存档字典结构**（`month_ledger` 会被序列化进存档，`game_state.gd:1009`），直接违反 N-10。

**实测桶清单（`new_month_ledger()`，`game_state.gd:384-411`，逐字面量解析）**：

```
sales_revenue, own_sw_order_rev, own_hw_order_rev, agency_order_rev, agency_cogs, sales_cogs,
other_operating_rev, operating_expense, income_tax, property_tax, non_operating,
inventory_purchase, pilot_stock_transfer, investing_in, investing_out, financing_in, financing_out
```
= **17 个静态桶**

**3 个运行时动态桶**（**不在** `new_month_ledger()` 返回值里，只在校验层登记）：

```
ma_operating_income, ma_operating_cost, ma_integration_cost
```

#### 桶名提取的三种口径（守卫必须写死，否则基线不可复现）

同一份代码，**三种提取口径得到三个不同的数** —— 这是实测确认的：

| 口径 | 提取方式 | 得到 | 漏 / 多 |
|---|---|---|---|
| **① 静态** | 只读 `new_month_ledger()` 的 `return {}` 键名 | **17** | 漏 3 个 `ma_*` |
| **② 纯字面量** | 只扫 `record_ledger("X", ...)`（桶名后**必须紧跟逗号**） | **18** | 漏 2 个 `own_*_order_rev` |
| **③ 条件操作数** | 三元表达式的两个分支桶名 | **4** | — |
| **★ 允许集合（union）** | **① ∪ ② ∪ ③** | **20** | ✅ 正确 |

**精确差集**（脚本级实测，已交叉验证）：

| 差集 | 内容 |
|---|---|
| `union − static` | `ma_integration_cost` / `ma_operating_cost` / `ma_operating_income`（3 个动态 `ma_*`） |
| `union − lit` | **`own_sw_order_rev` + `own_hw_order_rev`**（2 个） |
| `static − lit` | 同上 2 个 —— **两者都只在三元表达式里，纯字面量口径抓不到** |

**全工程只有 2 个条件桶站点**（`grep -rnE 'record_ledger\(\s*"[^"]*"\s+if'` 精确命中 2 行）：

| 站点 | 两个分支桶名 | 是否已在 union |
|---|---|---|
| `core/market_sim.gd:3306` | `own_hw_order_rev` / `own_sw_order_rev` | ✅ 均在 `static`（故条件展开**不改变** union=20） |
| `core/capital_short_sim.gd:775` | `financing_out` / `operating_expense` | ✅ 均在 `static` |

⚠️ **口径②的正则必须要求桶名后紧跟逗号**（`record_ledger\(\s*"([a-zA-Z0-9_]+)"\s*,`）。若写成 `record_ledger\(\s*"([a-zA-Z0-9_]+)"`（不要求逗号），会**把三元表达式的第一个分支也吞进去**，导致 `own_hw_order_rev` 被误判为「有纯字面量调用」—— 本轮实测中我曾踩过这个坑（初版口径得 19，正确值是 18）。**这是「提取类口径必须写死」的典型案例。**

#### 允许集合（20 个，完整清单）

```
agency_cogs, agency_order_rev, financing_in, financing_out, income_tax, inventory_purchase,
investing_in, investing_out, ma_integration_cost, ma_operating_cost, ma_operating_income,
non_operating, operating_expense, other_operating_rev, own_hw_order_rev, own_sw_order_rev,
pilot_stock_transfer, property_tax, sales_cogs, sales_revenue
```

**`group_admin_cost` 不在其中**（实测 `record_ledger("group_admin_cost")` = 0 处；它只属 `last_turn_breakdown`/`last_month_summary`，见 `turn_engine.gd:1045,1067`）。

**桶名核对必须用「调用点参数求值」，不能 grep 字面量** —— 实测证据：
- `own_sw_order_rev` **没有任何** `record_ledger("own_sw_order_rev")` 字面量调用。它只出现在三元表达式的 else 分支：
  `core/market_sim.gd:3306` → `state.record_ledger("own_hw_order_rev" if ... == "hardware" else "own_sw_order_rev", rev)`
  ⇒ **任何「数字面量 / 数出现次数」的口径都会漏掉它**（实测：`静态17 - 字面量调用桶 = {own_sw_order_rev}`）。
- 另一个三元桶：`core/capital_short_sim.gd:775` → `record_ledger("financing_out" if card_id == "buyback" else "operating_expense", cost)`（两端都是静态桶，不影响桶集合）。

**B8 实施要求**：

| # | 要求 |
|---|---|
| **L1** | `new_month_ledger()` 的返回值**逐字不变**（17 键、键名、顺序） |
| **L2** | 3 个动态桶**只**登记在 `LedgerBuckets` 校验层的「允许集合」中，**不得**进入 `new_month_ledger()` 的返回字典 |
| **L3** | `record_ledger(bucket, amount)` 对**未知桶名**的行为不变（当前实现是直接写入字典，`:419-424`）—— 不要「顺手」加白名单校验，否则会改变行为 |
| **L4** | `from_dict` 的 ledger 合并逻辑（`:1406-1411`）保持「固定桶打底 + 按原键覆盖」语义，**不得**改为白名单式过滤 |

**「账桶只记毛额、不记净利」是已知且被接受的契约事实**（净利 `net_gain` 由 preview 侧计算，执行侧只记毛收入，两者之间**没有机器可校验的桥**）。**B8 不得「顺手修正」这一点** —— 那会新增记账语义 ⇒ 改变存档结构 ⇒ 触碰 N-10。该事实应按产品侧 A19 单独契约化（零产品代码改动），**不在 B8 做**。

---

### 4.10 A12 验收（主理人裁决：拆为 A12a / A12b）

| 指标 | 目标 | **归属** | 达成方式（§3.5 裁决） |
|---|---|---|---|
| **A12a** `GameState` 顶层 `var` 数 | 241 → **≤ 80**（实测可达 **37**） | **B8 承担** | L0 保留 21 个扁平字段 + 16 个子对象引用 |
| **A12b** `advance_month` 行数 | ≤ 150（现状 **534**） | **B7 承担，B8 不承担** | `advance_month` 是**编排层函数**，B8 是**状态布局层**重构；把编排拆分塞进 B8 会让两批 diff 纠缠（M4 单点回滚要避免的） |
| 旧档 `from_dict` 可读 | ✅ | B8 | §4.3 + §8.3 A 组 |
| `to_dict` 键集 | **零变更**（241） | B8 | §4.1 C-KEY |

**顶层字段数验收断言**（TC-D12）：
```
顶层 var 集合 == L0 清单 ∪ {16 个子对象引用名}   （不多不少 —— 半下沉会被这条抓住）
且 顶层 var 集合 ∩ L1_PROXY 键集 = ∅              （P3：同名 var 会遮蔽代理）
且 |顶层 var| ≤ 80
```

#### ★ L0 清单：完全静态可判，无需运行期 profiler（主理人 Q9 裁决）

**Q9 关闭** —— L0 清单**以静态派生为准，不跑 43 年通关 profiler**。依据（架构侧实测，我已独立复现）：

| 实测项 | 结果 |
|---|---|
| `scenes/main.gd` 的 `_process` / `_draw` / `_physics_process` / `_input` / `_unhandled_input` 内的 `state.*` 访问 | **0 处** |
| `ui/` + `scenes/` 的 `state.*` 访问点合计 | **1233 处**，全部**事件触发**（面板打开 / 回合推进 / UI 刷新） |
| UI 事件单次代理税 | 1233 × 448 ns ≈ **0.552 ms** |
| 对比渲染探针单帧 | 24264 ms / 206 帧 ≈ **117.8 ms/帧** ⇒ UI 事件税占单帧预算 **0.47%** |
| 回合路径（`advance_month` 体内 162 处） | ≈ **0.073 ms / 月结** |

**⇒ 三条结论**：
1. **每帧代理税恒为 0**（每帧回调里根本没有 `state` 访问）—— 与 L0 怎么划**无关**；
2. **回合路径与 UI 事件税均可忽略**（低于单帧预算三个数量级）；
3. ⇒ **L0 划分不影响任何可观测性能指标** ⇒ 运行期频次 profiling **不改变任何结论**。

**⇒ L0 清单 = §3.5 的 31 个字段**（频次驱动 21 + E1 meta 路径 8 + E2 写>读 2），由**静态派生规则**确定（规则与清单都写进 manifest，作契约 —— 基线 JSON 中 `l0_status: "final_static"` + `l0_flat_fields` + `l0_derivation` 三个字段）：

> **L0 = 标量型字段 且（全局访问数 ≥ 60 或 在 `advance_month` 体内被访问 ≥ 2 次）∪ 热路径容器（在 `advance_month` 体内被访问 ≥ 2 次）**

#### ★ L0 派生的两条**风险驱动**例外（产品侧提出，与频次驱动正交）

产品侧指出：频次驱动的规则会漏掉「**频次不高但风险高**」的字段。**两条例外**：

| 例外 | 字段 | 理由 |
|---|---|---|
| **E1 走 meta 兜底路径** | `standard_wars` · `standards_held` | 它们走 `_get_arr/_set_arr` 的 **meta 兜底**（`industry_sim.gd:227-292`）⇒ 一旦落到 L1 且代理实现不完整 ⇒ **静默走 `set_meta` ⇒ 真字段不被写** ⇒ **状态悄悄错，且 meta 键不在 `to_dict()` 里 ⇒ 存档里看不到 ⇒ 读档后行为完全改变** ⇒ **本次重构里后果最重的一类失败** |
| **E2 写次数 > 读次数** | `overtaken_rivals`（1 读 / 3 写）· `nw_ladder_rank`（1 读 / 2 写） | 落 L1 时**每次写都要 `_set`** ⇒ 代理税按**写次数**计；且写多意味着「写路径出错」的后果占比更高（`liquidity_crisis` 已由 E1 覆盖） |

**⇒ 这不是推翻频次驱动规则，而是补两条正交的风险维度。**

**⇒ L0 最终清单 = 21（频次驱动）+ **8**（E1：凡经 6 个 meta 兜底助手访问的字段，**代码计算**）+ **2**（E2：写>读，`overtaken_rivals`/`nw_ladder_rank`）= **31 个字段**。

| 新增到 L0 | 依据 | 现状 |
|---|---|---|
| `standard_wars` | E1（meta 兜底） | 频次 11+7，容器型 |
| `standards_held` | E1（meta 兜底） | 频次 7+5，容器型 |
| `overtaken_rivals` | E2（写 > 读） | 频次 1 读 / 3 写 |
| `nw_ladder_rank` | E2（写 > 读） | 频次 1 读 / 2 写 |
| `liquidity_crisis` | E2（读写都高） | 频次 7 读 / 6 写 |

⇒ **L0 = 31 个字段** ⇒ 顶层字段数 241 → **47**（31 + 16 子对象引用）≤ 80 ✅（A12a 仍达标）

**⇒ E1 的实现侧配套要求**：`_set` 对未登记键**返回 `false`**（契约 P1）且**不要用 `set_meta` 兜底** ⇒ 否则会把 F5/F6 的静默失败模式**复制到全部下沉字段上**。

**⇒ 正确性由两条守卫保障**（不靠 profiler）：
- **TC-D12②** 断言「顶层 var == L0 ∪ {16 个子对象引用}（不多不少）」⇒ 清单与实现必须一致；
- **DG-6（UI 路径守卫，§12.1）** 断言「`ui/` + `scenes/` 访问的字段名 ⊆ L0 ∪ 明确豁免清单」⇒ 覆盖 UI 侧唯一真实暴露面。

**⇒ 若未来真的需要运行期数据**（例如某个面板被改成每帧刷新），应由 **DG-6** 先报警（该字段不在 L0），再由实现者决定是否扩 L0 —— **而不是靠一次性的 profiler 报告**。

### 4.11 B8 的两个阶段必须分开验收（架构师要求）

| 阶段 | 内容 | 验收 | 前置依赖 |
|---|---|---|---|
| **阶段 1：规格产出**（本轮） | 本文档 + 测试设计 | 文档评审通过 | 无 |
| **阶段 2：实施** | 动 `core/game_state.gd` | **A12a** / A17 / N-10 + §8 全部 **54** 条用例 | **必须等 B7 完成**（`advance_month` 阶段化会改变部分字段的写入时机） |

> **架构方案明令：B8 之前 `game_state.gd` 一行都不动。** 本规格产出**不等于**可以动 `core/game_state.gd`。

---

## 5. 迁移与演进

### 5.1 版本演进表

| 版本 | 变更内容 | 兼容性 | 回滚方案 |
|---|---|---|---|
| **v3.0.0**（tag `bc90dd85`） | 初始 v3 架构，117 键 | 基线 | — |
| v3.x 中期 | 键集增至 150 键（`save_version` 仍为 3） | 向后兼容（同为 v3，缺失键走默认） | — |
| **v3.8.0**（tag `879d7615`） | `SAVE_VERSION` 3 → 4，新增 85 键 | v3 档经 `sv<4` 分支兼容 | `git revert` 该 commit；`SAVE_VERSION` 回 3 会导致 v4 档不可读，**不可回滚** |
| **工作区当前** | 追加 6 键（`service_equipment`/`empire`/`ipo_month`/`auto_staffing_enabled`/`staff_backfill`/`last_staffing_turn`），**`SAVE_VERSION` 未 bump** | v3.8.0 档缺 6 键 → 走默认（实测通过） | 去掉这 6 键即可，存档格式回到 v3.8.0 |
| **本轮发布** | `SAVE_VERSION` 4 → **5**（Q2 裁决；**只加版本号，不改任何键名与语义**）；`ipo_month` var 默认 `0` → `1`（Q1 裁决，修现存缺陷） | 老档（v3 / v4）仍可读 —— 需新增 `sv == 4` 迁移分支 | `SAVE_VERSION` 回 4 会让已发 v5 档不可读 ⇒ **不可回滚**（但 v5 档与 v4 档键集相同，回滚需额外兼容分支） |
| **B8（本轮）** | 仅新增 `core/save_contract.gd` + 序列化分片；`game_state.gd` 241 字段**零改动**；`to_dict()` 键集**零变更** | 完全向后兼容 | 删掉新增文件即回滚 |

### 5.2 演进纪律

| 规则 | 说明 |
|---|---|
| **E1 键名冻结** | 任何改动不得增删改 `SAVE_KEYS_V4` 中的键名。新增字段必须同时 bump `SAVE_VERSION` 并写 `sv == N` 迁移分支。 |
| **E2 默认值冻结** | 字段的 `var` 默认值与 `from_dict` 的默认值必须一致（除 §4.5 列出的 11 个有依赖关系的字段）。新增字段须在两处同步。 |
| **E3 向前兼容** | 迁移脚本只允许「补默认值 / 补推导值 / 补白名单」，不允许「删除或改写玩家已有数据」。 |
| **E4 幂等** | `from_dict(to_dict(st))` 必须幂等：重复读档不改变任何字段值（§7 TC-04 断言）。 |
| **E5 禁止反射式序列化** | 禁止 `for k in st.get_property_list()` 之类自动生成/自动遍历属性的序列化。 |

### 5.3 数据回填策略

| 场景 | 回填方式 | 幂等性 |
|---|---|---|
| v3 档 → v4（缺 85 键） | 不写盘回填，仅在内存补默认；下次玩家存档时自然落盘 v4 | 幂等（`d.get` 默认） |
| v3 档的 `trade_export_license` | `sv<4` 分支按年月推断（`:1606-1607`） | 幂等（条件写 `is_empty()`） |
| v3 档的 `global_trade_nodes` | `GlobalTradeSim.ensure_nodes(st)` | 幂等（该函数按需补全） |
| v3 档的 `story_flags["anti_smuggling_1998"]` | `sv<4` 分支按年月写入 | 幂等（`not has` 守卫） |
| v3 档的 `owned_sites[].last_progress_turn` | `from_dict` 内遍历补 `turn_index - 1`（`:1255-1257`） | 幂等（`not has` 守卫） |
| v3 档的 `own_products[].sp_patched/sp_count` | `from_dict` 内按 `sp_patched` 补 `sp_count=1`（`:1592-1600`） | 幂等 |

**回填黄金原则**：全部走「幂等守卫 + 缺失才写」，任何回填都不得依赖「玩家是否已经存过档」。

---

## 6. AI 场景存储

**结论：本工程当前无 AI/向量检索场景，本批次不涉及。**

依据：
- `core/` 下 43 个模块中无嵌入/向量/检索相关实现；`data/` 下为 JSON 配置数据（产品、事件、人才、地标等），无 embedding 产物。
- `intel_reports`（情报报告）、`active_patent_royalties`（专利版约）、`rd_tech_platforms`（研发平台）均为**游戏内结构化数据**，与 LLM RAG 无关。

**若未来引入 AI 场景**，建议的落位（不属于 B8，仅备查）：

| 需求 | 建议落位 | 与 GameState 的关系 |
|---|---|---|
| 文档切片 + 向量 | 独立向量库（sqlite-vec / Qdrant），**不进 `to_dict()`** | GameState 只存 `doc_ids: Array[String]` 引用 |
| 会话/消息 | 独立 `conversation` 表 | 若需随存档携带，只存 `conversation_id` |
| Embedding 版本 | `embedding_model` + `embedding_dim` + `embedding_version` 三元组，随向量库 schema migration 管理 | GameState 可存 `embedding_version: String` 供读档校验 |
| 元数据 | 向量库侧存 `source_module` / `source_turn` / `save_version` | 用于「存档回滚后向量失效」的判定 |

**硬约束**：任何 AI 相关数据**不得**进入 `to_dict()` 键集（C-KEY），否则会破坏 241 键契约并让老档无法读取。

---

## 7. 安全与合规

### 7.1 敏感字段与处理

本工程为**单机 Godot 游戏**，存档为本地 JSON 文件（`user://zgc_v2_slot*.json` / `user://zgc_v2_autosave.json`），无账号、无网络、无 PII。逐类评估：

| 字段类 | 示例 | 敏感性 | 处理 |
|---|---|---|---|
| 经济数值 | `cash`、`debt`、`peak_net_worth`、`stocks` | 低（游戏内虚拟货币） | 明文存储，无需加密 |
| 经营历史 | `history`、`chronicle`、`empire` | 低 | 明文 |
| 玩家输入 | `company_name`、`founder_name`、`company_ad_slogan` | **中**（自由文本） | 见 §7.2 |
| 枚举/ID | `protagonist_id`、`owned_sites[].id` | 无 | 明文 |
| 无 PII | — | — | **工程内不存在**手机号/身份证/邮箱/位置等字段（已 grep 确认：`core/`+`ui/`+`scenes/` 无此类字段名） |

### 7.2 自由文本字段的边界处理（现状已具备，B8 不得破坏）

| 字段 | 现状处理 | 位置 |
|---|---|---|
| `founder_name` | `resolve_founder_name()`：`strip_escapes()` + `strip_edges()` + `left(12)` | `:317-320` |
| `founder_talent_id` | `resolve_founder_talent()`：白名单校验，非法值回退身世 id | `:323-324` |
| `company_ad_slogan` | `String(d.get(...)).strip_edges().left(16)` | `:1404` |
| `company_name` | `String(d.get(...))`（仅去类型） | `:1209` |

**B8 要求**：分片重构时**逐字保留**这些裁剪逻辑。`founder_name` 的 12 字上限与 `company_ad_slogan` 的 16 字上限是防 UI 溢出的安全边界，不是 cosmetic。

### 7.3 存档写入的原子性与回滚保护

现状已实现（`game_state.gd:1613-1654`），B8 不得改动：
- `_write_bytes_atomic()`：先写 `.tmp` → `_atomic_replace_file()` → 失败时保留 `.old` 并回滚。
- `_atomic_replace_file()`：改名失败时立即 `rename(dst, old)` 恢复旧档，**绝不用 WRITE 截断原档**。
- `save_autosave()`：写主档前先把主档内容复制到备份槽（`AUTOSAVE_BACKUP_PATH`）。

### 7.4 保留与删除策略

| 项目 | 策略 |
|---|---|
| 槽位文件 | `zgc_v2_slot1/2/3.json` + `autosave.json` + `autosave_prev.json`，用户手动管理 |
| 自动存档轮转 | 每次自动存档前保留上一份为 `autosave_prev.json`（1 代备份） |
| 中断恢复 | `_read_slot()` 依次尝试 `.json` → `.old` → `.tmp`，优先恢复已提交的旧档 |
| 损坏处理 | JSON 解析失败 → `"存档文件已损坏，无法解析"`，不尝试修复 |
| 隐私 | 无 PII，无需脱敏/删除请求通道 |
| 加密 | **不做**。理由：单机离线游戏，加密只增加「玩家无法自救/无法客服排障」的成本，且密钥只能硬编码或随包分发，等于没有。 |

### 7.5 校验与守卫（建议纳入 §7 测试套件）

| 守卫 | 作用 |
|---|---|
| `SAVE_KEYS_V4` 一致性 | 断言 `to_dict().keys()` 与常量完全相等（防止字段下沉时误改键名） |
| 组完整性 | 断言 16 组的字段并集 == 241 字段全集，且组间无交集 |
| 未知键容忍 | 断言 `from_dict()` 接受含未知键的档 |
| 深度拷贝 | 断言 `to_dict()` 返回值与 `state` 内部容器**不共享引用**（改返回值不影响 `state`） |

---

## 8. 双向读档测试设计

### 8.1 夹具来源

**实测：工程内无任何历史档样本。**

| 查找路径 | 结果 |
|---|---|
| `find . -name "*save*.json"` | 0 命中 |
| `find . -name "slot*.json" / "autosave*.json"` | 0 命中 |
| `tests/` 下含 fixture/save/migration 的文件 | 0 命中 |
| `.gitignore` | **未**忽略存档 JSON（存档在 `user://`，本就���仓库外） |

⇒ **必须程序化构造 v3 档样本。**

### 8.2 v3 档的程序化构造方法

**方法 A（推荐，主路径）**：从当前 `to_dict()` 删键 + 改 `save_version`。

```gdscript
# 构造一个「v3.0.0 时代」的档：只保留 v3.0.0 tag 的 117 个键
const V3_LEGACY_KEYS := PackedStringArray([
    "save_version", "year", "month", "turn_index", "rng_seed", "company_name",
    "protagonist_id", "protagonist_title", "cash", "debt", "debt_monthly_rate",
    ... # 完整 117 键见附录 §9.2
])

static func make_v3_save(st: GameState, keys: PackedStringArray, version: int = 3) -> Dictionary:
    var full := st.to_dict()
    var out := {}
    for k in keys:
        if full.has(k):
            out[k] = full[k]
    out["save_version"] = version
    return out
```

**方法 B（覆盖「v3 键集漂移」场景）**：分别用 117 键（v3.0.0）与 150 键（v3 末代）两套 key list 各构造一份，验证两种 v3 档都能读。

**方法 C（覆盖真实历史档）**：用 `git show v3.0.0:godot_v2/core/game_state.gd` 的 `to_dict()` 逻辑生成 —— 但旧代码依赖已删除的 API，**不可行**，故采用方法 A/B。方法 A 的等价性论证：`v3.0.0` 的 117 键是当前 241 键的**子集**（实测 `v3.0.0 ∖ current = ∅`），因此「当前 `to_dict()` 投影到 v3 键集」产生的档与真实 v3 档在**结构上等价**（键名相同、类型相同，仅值由测试构造）。

**方法 D（最强）**：**端到端真档验证** —— 若开发者本地有真实 v3 存档（`user://zgc_v2_slot1.json`），用 `GameState.load_from_file()` 直接加载，作为手工验证项（不进自动化 CI，因存档不可入库）。

### 8.3 测试用例清单

> 建议文件：`tests/save_compat_test.gd`（新增，`extends SceneTree`，遵循工程现有 `_assert` 惯例）
> 建议接入：`tests/run_tests.gd` + `run_all_tests.ps1`

#### A 组：新读旧（v3 档 → 新 `from_dict`）

| 编号 | 断言内容 | 夹具 | 关键点 |
|---|---|---|---|
| **TC-A01** | v3.0.0 时代档（117 键，`save_version=3`）加载**成功**，`last_load_error == ""` | 方法 A + 117 键表 | — |
| **TC-A02** | v3 末代档（150 键，`save_version=3`）加载**成功** | 方法 B + 150 键表 | 覆盖 v3 键集漂移 |
| **TC-A03** | v3 档加载后**核心字段值逐项正确**：`cash`、`reputation`、`year`、`month`、`turn_index`、`rng_seed`、`company_name`、`debt`、`owned_sites` 长度与内容、`staff` 长度与内容、`history` 长度、`month_ledger` 各桶值 | 构造时写入**哨兵值**（非默认），断言读回后等于哨兵 | 用哨兵值避免「默认值恰好相同」导致假阳性 |
| **TC-A04** | v3 档中**不存在**的字段取到**声明默认值**（逐项断言 §4.4 的 A/B/C 类） | v3 档（缺 85 个 v4 新键） | 抽样 ≥ 20 个字段，覆盖 bool/int/float/String/Array/Dictionary 各类型 |
| **TC-A05** | v3 档 → `from_dict` → `to_dict()` 后**键集仍为 241**（不是 117） | 同 TC-A01 | 证明「读旧档后回写会升级为新格式」 |
| **TC-A06** | v3 档加载后 `trade_export_license` 按年月正确迁移（1994 前空 / 1994-2004-07 后 `"self"` / 之后 `"proxy"`） | 三个不同年月的 v3 档 | 覆盖 `:1606-1607` 的三个分支 |
| **TC-A07** | v3 档加载后 `global_trade_nodes` 被 `ensure_nodes` 补齐（非空） | v3 档 | 覆盖 `:1604` |
| **TC-A08** | v3 档（1998-07 之后）加载后 `story_flags["anti_smuggling_1998"] == true` | v3 档 | 覆盖 `:1608-1609` |
| **TC-A09** | v3 档含 `active_projects` 且有 `pace_q_weight > 0` 但无 `last_progress_turn` → 补齐为 `turn_index - 1` | v3 档 | 覆盖 `:1255-1257` |
| **TC-A10** | v3 档含 `own_products` 带 `sp_patched=true, sp_count=0` → 补齐 `sp_count=1, sp_life_bonus=0` | v3 档 | 覆盖 `:1592-1600` |

#### B 组：旧读新（新档 → 旧版 `from_dict`）

| 编号 | 断言内容 | 夹具 | 关键点 |
|---|---|---|---|
| **TC-B01** | v3.8.0 时代的 `from_dict`（`git show cc3c87f^:godot_v2/core/game_state.gd` 的实现）读取当前 241 键档 → **不崩溃、不报错** | v3 末代 `from_dict` 逻辑（见 §8.4 的移植方案） | 旧版只按名取自己认识的键，未知键天然忽略 |
| **TC-B02** | 旧版 `from_dict` 读取当前档后，**v3 已有的 150 个键**值全部正确 | 同上 | 断言「旧版仍能理解旧语义」 |
| **TC-B03** | 旧版 `from_dict` 读取当前档后，**85 个 v4 新键被安全忽略**（旧版 `state` 上这些字段取旧版默认值，不报错） | 同上 | 证明向前兼容 |
| **TC-B04** | 旧版 `from_dict` 读取当前档后 `to_dict()` 仍能产出**旧版自己的 150 键**（不含 85 个新键） | 同上 | 证明「旧版回写会丢新字段」这一预期行为被明确记录 |

#### C 组：往返一致（新档 → from_dict → to_dict → from_dict）

| 编号 | 断言内容 | 关键点 |
|---|---|---|
| **TC-C01** | `from_dict(to_dict(st))` 后，`to_dict()` 的**键集**与 `st.to_dict()` **完全相等**（241 = 241，顺序也相等） | 键集契约 |
| **TC-C02** | `from_dict(to_dict(st))` 后，**241 个键的值逐项相等**，例外白名单见 TC-C03 | 往返一致 |
| **TC-C03** | **已知 7 处往返非对称**（见下表）必须被断言为「已知差异」而非失败 | 防回归被误判为 bug |
| **TC-C04** | 二次往返 `from_dict(from_dict(to_dict(st)).to_dict())` 的结果与一次往返**完全相等**（幂等） | E4 幂等 |
| **TC-C05** | `to_dict()` 返回的容器字段与 `st` 内部容器**不共享引用**：修改 `d["owned_sites"]` 不影响 `st.owned_sites` | C-DEPTH |
| **TC-C06** | `to_dict()` 返回的容器字段**修改 `st` 内的值不影响已取出的 `d`** | C-DEPTH（反向） |
| **TC-C07** | **桶名双向相等**（不是排除式断言）：① 允许集合 `LedgerBuckets` == 实测 union == **20 个**；② union == 静态 17 ∪ 纯字面量 18 ∪ 条件操作数 4（**三口径并集**，见 §4.9）；③ 允许集合 ⊇ {`ma_integration_cost`, `ma_operating_cost`, `ma_operating_income`}；④ 允许集合 ∌ `group_admin_cost`；⑤ `new_month_ledger()` 返回值键集 == 17 且不含任何 `ma_*` | 见 §4.9 / §9.3 |

#### D 组：契约守卫

| 编号 | 断言内容 |
|---|---|
| **TC-D01** | `to_dict().keys()` 与 `SAVE_KEYS_V4` 常量**完全相等**（顺序也相等） |
| **TC-D02** | 16 组字段并集 == 241 字段全集；组间无交集 |
| **TC-D03** | `SAVE_KEYS_V4` 中**不含** `rep_last_delta` |
| **TC-D04** | `from_dict()` 接受含未知键的档（返回非 null，无错误） |
| **TC-D05** | `save_version = 2` → 返回 null + 错误文案含「不兼容」 |
| **TC-D06** | `save_version = 5` → 返回 null + `last_load_error` 非空 |
| **TC-D07** | 缺 `year` 或 `month` → 返回 null + 错误文案「存档缺少游戏日期。」 |
| **TC-D08** | `save_version` 缺失 → 默认按 1 处理 → 因 `< MIN_SAVE_VERSION` 被拒（与现状一致） |
| **TC-D09** | `to_dict()` 的 `save_version` 值恒等于 `GameState.SAVE_VERSION`（4） |
| **TC-D10** | `to_dict()` → `JSON.stringify` → `JSON.parse_string` → `from_dict` 全链路等价于直连 `from_dict`（覆盖 JSON 序列化的类型退化，如 int→float） |
| **TC-D11** | **`scenario_end_year` 不变量**：B8 前后 `TurnEngine.scenario_end_year(st)` 对**同一组** `{scenario_id, start_year, endless_mode}` 组合返回值逐值相等（覆盖产品侧「终局年份 = 玩家可见数值」要求） |
| **TC-D12** | **A12 顶层字段数 + 遮蔽守卫**：① `GameState` 顶层 `var` 数 ≤ 80；② 顶层 `var` 集合 **== L0 清单 ∪ {16 个子对象引用名}**（**不多不少**）；③ 顶层 `var` 集合 ∩ `L1_PROXY` 键集 = ∅（P3 遮蔽检查）。**⚠️ 隐蔽性分级（实测）**：**同名遮蔽（③）才是隐蔽的那个** —— 真实 `var` 优先于 `_get`，读到 111 而非代理的 999，**完全不报错** ⇒ 必须靠本守卫挡；**半下沉（② 的「少一个」）读路径会自己炸**（`Invalid access to property or key`），CI 阶段即暴露 |
| **TC-D13** | **A17 桶数**：`GameState.new_month_ledger()` 返回字典的键数 **恒为 17**，且键名集合与 §4.9 的静态桶清单完全相等（**不含** 3 个 `ma_*` 动态桶） |
| **TC-D14** | **代理层语义**（仅在 B8 实施后启用）：① `state.cash += 100` 正确累加；② `state.owned_sites.append(x)` 正确追加；③ `state.month_ledger["k"] = v` 正确写入；④ `for x in state.owned_sites` 可迭代；⑤ `state.set("已登记键", v)` 生效；⑥ `state.set("未登记键", v)` 后 `state.get("未登记键")` 仍为 null（P1：不静默吞） |
| **TC-D19** | **动态按名访问完备性（G6′，写路径守卫 —— 唯一不响亮的失败模式）**：core 内全部 `state.get/set("<name>")` 与 `_get_dict/_set_dict(state, &"<name>")` 的 `<name>` **∈ (L0 ∪ L1_PROXY) ∩ 真实字段集**。**理由**：写路径对未知键**静默成功**（实测：`state.set("未登记键", v)` 无报错、真字段未被写、创建垃圾键） |
| **TC-D18** | **代理键完备性（G6）**：core 内所有 `state.<name>` 访问点的 `<name>` ∈ L0 ∪ L1_PROXY；且 **L0 ∩ L1_PROXY = ∅**（遮蔽检测）；且 `L0 ∪ L1_PROXY` 的并集大小 == 241（**不漏字段**） |
| **TC-D16** | **被代理字段的复合赋值正确**：对至少一个**被代理的 int 字段**，断言 `state.<field> += N` 结果正确（如 `500 → 600`）。**这是最危险的一种访问** —— 破坏它**不报错、只静默算错** |
| **TC-D17** | **序列化归属**：① `to_dict()` 的 241 个键**由 `to_dict()` 手写字面量枚举**，断言 `to_dict()` 源码中**不含** `get_property_list` / `property_list` / `get_script` 等反射调用（全 core 亦应为 0 处）；② 子对象**不实现** `to_dict()`/`to_save_dict()` 之类自有序列化入口（防止子对象自行决定键名/顺序/深拷贝语义）；③ 子对象字段的 `to_dict()` 值与旧版**逐值相等**（含嵌套 Dictionary/Array 的**深拷贝**语义） |
| **TC-D15** | **代理层与动态访问共存**：8 个走 `industry_sim._get_dict/_set_dict(state, &"X")` 的字段（`standard_wars`/`standards_held`/`cliff_decisions`/`cliff_success_count`/`cliff_buyout_discounts`/`winter_distressed_rivals`/`winter_credit_penalty_year`/`liquidity_crisis`）在代理方案下**不产生 meta 影子**（断言 `state.has_meta(&"X") == false`） |

#### E 组：边界与容错

| 编号 | 断言内容 |
|---|---|
| **TC-E01** | `month_ledger` 含 NaN / Infinity 桶值 → `_safe_float` 回退为 0，不崩溃 |
| **TC-E02** | `reputation = 999` → 钳制到 100 |
| **TC-E03** | `rd_bonus = 99.0` → 钳制到 `RD_BONUS_CAP` (0.75) |
| **TC-E04** | `temp_sales_boost = -0.5`（旧档把负惩罚存在正向槽）→ 迁移到 `temp_sales_penalty`，正向槽归 0（覆盖 `:1233-1238`） |
| **TC-E05** | `auto_ops_mode` 键缺失 → 按 `auto_restock_enabled` 推断（覆盖 `:1373-1376`） |
| **TC-E06** | `npc_difficulty` 非法值 → 回退 `hardcore`（若 `hardcore_mode`）否则 `standard` |
| **TC-E07** | `overseas_markets` 含非法 id → 被白名单过滤 |
| **TC-E08** | `wonders_built` 含非法 id → 被白名单过滤 |
| **TC-E09** | `mentor_links` 指向不存在的 staff id → 被清理 |
| **TC-E10** | `executives` 指向非 legendary staff → 被重置为 -1 |
| **TC-E11** | `owned_sites[].mortgage_debt` 与顶层 `debt` 不一致 → `debt_monthly_rate` 按 `rate_for_remaining_debt` 重算 |
| **TC-E12** | `history` 中缺 `turn`/`date` 的记录 → `_migrate_summary_date` 补齐 |
| **TC-E13** | `month_ledger` 含未知桶名（如 `zzz_custom`）→ 仍被写入并往返保留（`record_ledger` 不做白名单校验，L3） |
| **TC-E14** | `month_ledger` 含 3 个 `ma_*` 动态桶 → 往返后仍在，且 `new_month_ledger()` 仍只有 17 键（A17 交叉验证） |
| **TC-E15** | 读档路径后置修复：v3 档含 `contract_book` → `TradeContracts.restore` 生效；含缺 `global_trade_nodes` → `ensure_nodes` 补齐；F1 静默（不报错）、F2 幂等（连读两次结果一致）、F3 无存档副作用（后置修复后 `to_dict()` 键数仍为 241） |

### 8.4 「旧读新」的实现方案

TC-B01~B04 需要一个**旧版 `from_dict`**。工程内没有第二份实现，三个可选方案：

| 方案 | 做法 | 优点 | 缺点 |
|---|---|---|---|
| **B-1（推荐）** | 在测试文件内**内联**一份「v3 末代 `from_dict` 的最小复刻」：只实现「按名取值 + 缺键取默认 + 忽略未知键」的行为，**不含**任何迁移/钳制逻辑 | 零依赖，能验证「旧版不崩 + 旧语义正确」 | 不是逐字的旧实现，需人工对齐 |
| **B-2** | 把 `git show cc3c87f^:godot_v2/core/game_state.gd` 抽到一个 `tests/fixtures/legacy_game_state_v3.gd`（改 `class_name` 为 `LegacyGameStateV3`，去掉对已删 API 的依赖） | 逐字真实 | 旧文件依赖 `TurnEngine`/`EstateSim` 的旧 API，需裁剪；维护成本高 |
| **B-3** | 只测「旧版键集 ⊆ 新版键集」这一静态性质 + 手工验证 | 零成本 | 覆盖不到运行期行为 |

**裁决：B-1 为主用例（进 CI），B-2 作为可选增强（一次性验证脚本，不进 CI）。** B-1 的实现要点见 §8.5。

### 8.5 「旧读新」最小复刻的实现要点

```gdscript
# tests/save_compat_test.gd 内
# v3 末代 from_dict 的行为最小复刻：只按名取值，缺键取默认，未知键忽略。
static func legacy_from_dict_v3(d: Dictionary) -> Dictionary:
    var out := {}
    for k in LEGACY_V3_KEYS:            # 150 键常量
        if d.has(k):
            out[k] = d[k]                # 未知键根本不遍历 → 天然忽略
    return out
```

**断言要点**：
- 不抛异常、不返回 null
- `LEGACY_V3_KEYS` 的每个键，若当前档里有值，复刻结果里值相同
- 85 个 v4 新键**不出现在**复刻结果中（证明旧版确实忽略它们）
- 复刻结果再走一遍「旧版 `to_dict` 键集」→ 应为 150 键

### 8.6 测试用例总数

| 分组 | 用例数 | 覆盖的新约束 |
|---|---|---|
| A 组（新读旧） | 10 | N-10（旧档可读） |
| B 组（旧读新） | 4 | N-10（未知键容忍） |
| C 组（往返一致） | 7 | N-10（键集零变更）、A17 桶名双向相等（TC-C07） |
| D 组（契约守卫） | 19 | A12（TC-D12）、A17（TC-D13）、代理层（TC-D14/15/16/18）、`scenario_end_year` 不变量（TC-D11）、序列化归属与深拷贝（TC-D17）、**动态按名写路径完备性（TC-D19 / G6′）** |
| E 组（边界容错） | 15 | A17 交叉验证（TC-E14）、后置修复 F1-F4（TC-E15）、桶白名单不校验（TC-E13） |
| **合计** | **54** | |

---

## 9. 附录

### 9.1 已知 7 处往返非对称（TC-C03 白名单）

**实测结果**（`to_dict()` → `from_dict()` → `to_dict()` 的值差异）：

| 字段 | 第一次 `to_dict()` | 读档后第二次 `to_dict()` | 成因 | 是否为 bug |
|---|---|---|---|---|
| `debt_cycle_peak` | `0` | `6789`（= `debt`） | `from_dict` 用 `maxi(st.debt, d.get(...))` —— 债务峰值至少等于当前债务 | 否，语义正确 |
| `ever_owned_landmarks` | `{}` | `{"1": true}` | `from_dict` 遍历 `owned_sites` 调 `record_owned_landmark()` 重建 | 否，语义正确 |
| `founder_name` | `""` | `"陈立新"` | `configure_founder()` 用 `protagonist_id` 回填默认创始人名 | 否，语义正确 |
| `founder_talent_id` | `""` | `"speculator"` | 同上，`resolve_founder_talent()` 回退身世 | 否，语义正确 |
| `ipo_month` | `0` | `1` | `from_dict` 默认 `1`（v3 档回退设计），`var` 默认 `0` | **需复核**：未挂牌状态下 0 与 1 语义不同 |
| `leased_rep_awarded` | `{}` | `{"1": true}` | `from_dict` 从 `owned_sites` 回填 | 否，语义正确 |
| `month_ledger` | `{"sales_revenue":500, "ma_operating_income":7}` | 17 个固定桶 + 保留 `ma_operating_income` | `from_dict` 用 `new_month_ledger()` 打底后合并原键（`:1406-1411`） | 否，语义正确（动态桶已保留） |

**处置**：
- 前 5 项（非 `ipo_month`）在 TC-C02 中作为**白名单例外**，断言「差异等于预期值」。
- `ipo_month` 需产品裁决（§10 待确认项 Q1）。
- `month_ledger` 的固定桶补齐是**有意设计**，但必须断言**动态桶 `ma_*` 不丢**（TC-C07）。

### 9.2 v3.0.0 键清单（117 键，附于测试常量）

> 由 `git show v3.0.0:godot_v2/core/game_state.gd` 的 `to_dict()` 提取，括号深度配平后逐字面量解析。

```
save_version, year, month, turn_index, rng_seed, company_name, protagonist_id,
protagonist_title, cash, debt, debt_monthly_rate, reputation, rep_progress,
rd_bonus, sales_bonus, temp_sales_boost, temp_sales_months,
temp_sales_penalty, temp_sales_penalty_months, office_tier, next_project_id,
next_product_id, next_order_id, next_lawsuit_id, next_rival_prod_id,
next_generic_talent_id, next_oem_id, owned_sites, staff, hired_talent_ids,
agencies, active_projects, own_products, off_shelf_log, pending_orders,
rivals, rival_products, rival_sites, category_markets, generic_candidates,
pending_npc_event, npc_events_resolved, newspapers, newspaper_unread,
oem_contracts, factory_used_this_month, outsource_used_this_month,
outsource_used_by_foundry, total_oem_profit, last_debt_rep_year,
debt_cycle_peak, spy_last_turn_by_op, category_max_version, history,
last_month_summary, stocks, stock_realized_profit, ipo_completed,
ipo_valuation, ipo_year, legal_shield_active, intel_reports, active_lawsuits,
poach_discount_ids, poach_talks, spy_ops_done, lawsuits_won,
pending_era_event, triggered_event_ids, unlocked_features,
achieved_milestones, completed_era_quests, annual_awards, total_revenue,
total_patent_income, total_own_products_launched, total_premium_products,
peak_net_worth, bankrupt, completed_43_years, hof_recorded,
hof_terminal_recorded, leased_rep_awarded, office_facilities,
acquired_rival_ids, ma_deals_done, last_store_overflow_pct, last_store_load,
last_store_cap, auto_renew_agencies, auto_restock_enabled, auto_ops_mode,
auto_fair_pricing, quiet_visitors, rd_tech_platforms, mission_used_turns,
last_turn_breakdown, active_patent_royalties, chronicle, last_expo_turn,
company_ad_tier, company_ad_slogan, month_cash_open, month_ledger,
distributors, distributor_policy, vendor_sales_history,
holding_high_annual_rate, ever_owned_landmarks, scenario_id, start_year,
hardcore_mode, endless_mode, hof_43y_recorded, era_quest_progress,
last_buyback_turn, last_dividend_year
```

### 9.3 `month_ledger` 动态桶清单

`new_month_ledger()`（`:384-411`）定义 **17 个固定桶**（A17 硬约束：拆分时**必须保持 17 键不变**，详见 §4.9）：

```
sales_revenue, own_sw_order_rev, own_hw_order_rev, agency_order_rev, agency_cogs, sales_cogs,
other_operating_rev, operating_expense, income_tax, property_tax, non_operating,
inventory_purchase, pilot_stock_transfer, investing_in, investing_out, financing_in, financing_out
```

`record_ledger(bucket, amount)` 可写入**任意**桶名。实测存在的**非固定桶**：

| 动态桶 | 写入方 | 读取方 |
|---|---|---|
| `ma_operating_income` | `rivalry_sim`（`record_ledger`） | `operations_sim:2657`、`turn_engine:728` |
| `ma_operating_cost` | `rivalry_sim`（`record_ledger`） | `operating_review:74` |
| `ma_integration_cost` | `rivalry_sim`（`record_ledger`） | `operating_review:74` |

> ⚠️ **`group_admin_cost` 不是 `month_ledger` 的桶** —— 它只存在于 `last_turn_breakdown` / `last_month_summary`（`turn_engine.gd:1045,1067`），由 `turn_engine` 直接构造 summary 字典写入，**从不经过 `record_ledger()`**。它出现在 `operating_review.gd:74` 是因为该处读的是 summary 而非 ledger。**不要把它登记进 `LedgerBuckets` 允许集合。**

**合并逻辑**（`game_state.gd:1406-1411`）：
```gdscript
var ml_merged: Dictionary = new_month_ledger()   # 17 个固定桶打底（A17：恒 17 键）
var ml_raw: Variant = d.get("month_ledger", {})
if ml_raw is Dictionary:
    for k in (ml_raw as Dictionary).keys():
        ml_merged[String(k)] = _safe_int((ml_raw as Dictionary)[k], 0, -1e15, 1e15)
st.month_ledger = ml_merged
```
⇒ **动态桶被保留**（因为是「按原键覆盖」而非「按白名单过滤」），但**固定桶会被补齐**。这是 §9.1 中 `month_ledger` 往返差异的成因，**不是数据丢失**。

**风险**：若未来有人把合并逻辑改成「只保留固定桶」，动态桶会静默丢失。TC-C07 是这条的守卫。

### 9.4 深拷贝语义（`_dup_dict` / `_dup_record_array`）

| 辅助函数 | 位置 | 语义 | 陷阱 |
|---|---|---|---|
| `_dup_arr(d, key)` | `:1130-1132` | `d.get(key, [])` → `Array.duplicate(true)`（深拷贝）；非 Array 返回 `[]` | **不检查元素类型** |
| `_dup_dict(d, key)` | `:1135-1137` | `d.get(key, {})` → `Dictionary.duplicate(true)`（深拷贝）；非 Dictionary 返回 `{}` | — |
| `_dup_record_array(d, key)` | `:1140-1148` | 逐元素 `if item is Dictionary` → 只保留 Dictionary 元素并 `duplicate(true)`；**非 Dictionary 元素被丢弃** | 与 `_dup_arr` 不同！用它的地方隐含「元素必须是 Dictionary」 |

**B8 要求**：分片重构时，这三个辅助函数**逐字保留**，不得替换为统一的 `_dup` 工具函数 —— `_dup_record_array` 的「丢弃非 Dictionary 元素」是一个**隐式过滤器**（例如 `history` 里混入非 Dictionary 项会被静默清掉），改成 `_dup_arr` 会改变行为。

---

## 10. 待确认

| 编号 | 问题 | 影响 | 建议 | 需谁裁决 |
|---|---|---|---|---|
| **Q1** | ~~`ipo_month` 默认值 0 vs 1 语义不一致~~ | — | ✅ **已裁决并已修复**：主理人改为 `var ipo_month: int = 1`（`game_state.gd:110`），与 `from_dict` 对齐。**实测往返非对称由 7 处降为 3 处** | 已裁决（主理人已改） |
| **Q2** | ~~6 个新键是否 bump `SAVE_VERSION` 到 5~~ | — | ✅ **已裁决**：发布前 bump 到 5，`MIN_SAVE_VERSION` 保持 3。**只加版本号、不改键名与语义** ⇒ 老档仍可读。须新增 `sv == 4` 迁移分支（§4.3） | 已裁决（主理人本轮 commit） |
| **Q3** | 「租约」组只有 2 字段（`pending_tenant_offers`、`leased_rep_awarded`），是否与其他组合并？ | 低 | 保留独立组，因两者同属「租出/承租」语义边界 | 架构师 |
| **Q4** | 「待定」组 7 字段的最终归属 | 中 | `standard_wars`/`standards_held` 建议归「研发」（技术标准）或「竞争」（标准战）；`story_flags` 建议归「事件」但因 13 域共写需留在顶层；`empire` 建议归「历史」；`mission_used_turns` 建议归「事件」；`notice_budget_month` 建议归「事件/UI」；`contract_book` 建议归「订单」 | 架构师 + 主理人 |
| **Q5** | `rep_last_delta` 是唯一「在 `GameState` 但不入档」的字段（130 个读点）。是否应改为入档？ | 中（改则破坏 C-KEY） | 建议保持不入档（现状注释已说明是「仅供事后文案读取」）。若确需持久化，应先评估存档价值 | 产品 |
| **Q6** | 54 个新测试用例的落地节奏：是否全部进 CI？ | 中 | 建议 A/B/C/D 组全进 CI（54 个中 39 个），E 组中涉及文件系统写入的（TC-E*）进 CI，其余手工。CI 耗时需与 qa-engineer 对齐 | QA + 主理人 |
| **Q7** | 「旧读新」采用 B-1（最小复刻）还是 B-2（逐字抽取旧实现）？ | 低 | 建议 B-1 进 CI、B-2 做一次性验证脚本 | 架构师 |
| **Q8** | 存档文件是否需要加密？（当前结论：不加密） | 低 | 维持不加密。若未来加入云存档，需重新评估 | 产品 |
| **Q9** | ~~L0 清单需运行期 profiler 定稿~~ | — | ✅ **已裁决关闭**：实测每帧回调 `state` 访问 = **0 处**、回合税 0.073 ms、UI 事件税 0.552 ms（占单帧预算 0.47%）⇒ **L0 划分不影响任何可观测性能指标**，静态派生即可（§4.10）。**不需要跑 43 年通关 profiler** | 已裁决 |
| **Q10** | 代理层是否用「生成式 `_get`」（工具生成 211 个 case 分支）？ | 中 | 建议**手写 `match`**（可读性 + 可 diff），不生成。生成式代码在存档契约变更时风险高 | 架构师 |
| **Q11** | `L1_PROXY` 常量放 `GameState` 还是各子对象自注册？ | 低 | 建议集中放在 `GameState`（单一事实源，便于 TC-D12③ 断言） | 架构师 |
| **Q12** | ~~`advance_month` ≤ 150 行归属~~ | — | ✅ **已裁决**：属 **B7**，B8 不承担。A12 拆为 **A12a**（顶层字段 ≤80，B8）/ **A12b**（`advance_month` ≤150 行，B7）（§4.10） | 已裁决 |
| **Q13** | ~~v4→v5 迁移分支的 `auto_staffing_enabled` 默认值~~ | — | ✅ **已裁决**（架构侧）：**`true`** —— 迁移默认值必须**逐键等于 `from_dict` 的默认值**（否则状态分叉、往返一致性被破坏）。我先前提的 `false` **不成立**（该键在 v4 档里存在，迁移分支只在读 v3 档时兜底）。规则已写入 §4.3，并派生 **DG-8**（共享默认值来源，结构上无法不等） | 已裁决 |
| **Q14** | ~~DG-6a 的 `UI_EXEMPT` 豁免清单登记方式~~ | — | ✅ **已裁决**（架构侧）：**逐条登记，但不写自由文本理由** —— 用结构化三段 `panels` + `class`（枚举）；理由统一由 DG-6b 预算断言承担。**已由生成器自动产出 106 条**（§12.1） | 已裁决 |
| **Q15** | ~~剩余往返非对称的处置~~ | — | ✅ **已分类**（架构侧 + 我的逐项核对一致）：§4.5 的 **10 处静态不匹配**应拆成两类 —— **偶然型**（两处各写一份字面量，**由 DG-8e 结构上消除**，无需逐个裁决）；**有意型**（`from_dict` 刻意偏离 var 默认）**进契约白名单，且每条必须写【后置不变量】**（使白名单**可被断言**而非仅被信任）。白名单内容仍需产品侧确认语义 | 部分待产品确认 |

#### ★ Q15 的分类与白名单形式（架构侧裁决，我已核对一致）

**10 处静态不匹配应拆成两类**（不是 10 个都要人工裁决）：

| 类别 | 特征 | 处置 |
|---|---|---|
| **偶然型** | `from_dict` **没有特殊处理**，只是**两处各写了一份字面量** | **由 DG-8e 结构上消除** —— 单一来源后「var 默认 ≠ from_dict 默认」**不可能再发生** |
| **有意型** | `from_dict` **刻意偏离** var 默认（回填、`maxi`、固定桶打底…） | **进契约白名单** |

**⇒ 白名单每条必须写【后置不变量】，而不是「有意」二字**：

| 字段 | 后置不变量（可断言） |
|---|---|
| `founder_name` | 键缺失时，迁移后 `founder_name` **必等于** `protagonist_id` 对应的默认创始人姓名 |
| `founder_talent_id` | 键缺失时，迁移后 **必等于** `protagonist_id` 对应的默认天赋 id |
| `debt_cycle_peak` | 键缺失时，迁移后 **`debt_cycle_peak >= st.debt`** |
| `month_cash_open` | 键缺失时，迁移后 **必等于 `st.cash`** |
| `peak_net_worth` | 键缺失时，迁移后 **必等于 `st.cash`** |
| `total_patent_income` | 键缺失时，迁移后 **必 ≥ `own_products` 的专利收入之和** |
| `total_own_products_launched` | 键缺失时，迁移后 **必等于 `st.own_products.size()`** |
| `total_premium_products` | 键缺失时，迁移后 **必 ≥ `own_products` 中 `weighted_score >= 80` 的数量** |
| `final_month_settled` | 键缺失时，迁移后 **必等于 `st.completed_43_years or legacy_resume`** |
| `executives` / `doctrine` / `npc_difficulty` | **白名单校验型**：迁移后必满足各自的合法性约束（高管 id 必须是 legendary 员工 / doctrine ∈ 3 白名单 / difficulty ∈ 4 白名单） |

**理由**：**有后置不变量 ⇒ 白名单可被断言**；**只有「有意」二字 ⇒ 白名单退化为笼统放行** —— 那正是「失去价值」的状态。

**⇒ 裁决归属**：**语义归产品侧**（这些字段「应该是什么」是产品决策），**结构归架构侧**（白名单机制 + 后置不变量的断言形式）。

---

## 11. 交付摘要

| 指标 | 数值 |
|---|---|
| 241 字段的归属分布 | 16 组：财务 66 / 人才 18 / 竞争 18 / 主体标识 17 / 事件 17 / 代理 16 / 订单 16 / 研发 15 / 声望评级 15 / 地产 13 / 计数器 8 / 待定 7 / 代工 6 / 时间轴 4 / 历史 3 / 租约 2 |
| 适合下沉子对象的字段 | **58**（严格满足「单写 + 单读 + 无动态访问」） |
| 必须留顶层的字段 | **183**（多读方 95 / 多写方 75 / 动态访问 13） |
| **子状态对象方案裁决** | **采用分层代理**：L0 扁平层（约 30 热字段）保留顶层 `var`；L1 代理层（其余 ~211 字段）下沉到 ≤16 个子状态对象，`GameState` 实现 `_get`/`_set` 转发 ⇒ **6644 个调用点零改动**；存档格式零变更 |
| **A12 顶层字段数** | 241 → **~46**（L0 约 30 + 16 个子对象引用）≤ 80 ✅ |
| **代理层性能实测** | **开销只作用于「被代理的字段」**：类上定义 `_get`/`_set` 对普通 `var` 访问 **1.05×**（无影响）；被代理的**标量**访问 **12.6×**（38.7ns → 486.2ns/次）；被代理的**集合写**仅 **1.58×**（`_get` 只取一次引用，`.append()` 作用于真对象）；被代理的**集合读** **6.3×**。**换算到月结：全部 241 字段代理化也只多 0.065 ms/月结**（`advance_month` 体内 162 处访问） |
| **L0 清单** | **由基线数据派生 = 31 个字段**（频次驱动 21 + E1 meta 路径 8〔代码计算〕+ E2 写>读 2）。规则：标量型且（全局访问 ≥60 或 `advance_month` 体内 ≥2）∪ 热路径容器（体内 ≥2）**∪ {meta 兜底路径字段} ∪ {写 > 读字段}**。顶层字段数 241 → **47**（31 + 16 子对象引用）≤ 80 ✅ |
| 存档键集 | **241 键冻结**（240 字段键 + `save_version`；`rep_last_delta` 明确不入档） |
| 版本兼容 | v3（117 键 v3.0.0 / 150 键 v3 末代）+ v4（235 键 v3.8.0 / 241 键当前）**四代快照全部实测可读** |
| 缺失字段默认策略 | `d.get(key, DEFAULT)` 统一 + 11 个依赖字段逐个保留 + 3 项 `sv<4` 专属迁移；**85 个 v4 新键全部已有读取路径**（程序化校验 0 缺失） |
| **A17 桶契约** | `new_month_ledger()` **恒 17 键**；3 个 `ma_*` 动态桶**只登记在校验层**；`group_admin_cost` **不是** ledger 桶（属 `last_turn_breakdown`）；桶名核对必须用**调用点参数求值**（`own_sw_order_rev` 无字面量调用） |
| **反向依赖清零** | 实测 **11 处**（架构口径 9 处）→ 逐处给出落点决策：4 处下沉 kernel、4 处移到调用方、3 处读档后置修复 |
| 双向读档测试用例数 | **54**（新读旧 10 / 旧读新 4 / 往返一致 7 / 契约守卫 18 / 边界容错 15） |
| 风险清单条数 | **16**（见 §11.1） |
| **实施期守卫** | **8 条基线守卫**（G1–G6 + **G6′** + **G6″**，见 §12.2）+ **13 条 diff/结构守卫**（DG-1~DG-7 计 7 条 + **DG-8a~f 计 6 条**，见 §12.1）= **共 21 条** |
| **基线生成器** | `tools/gen_field_baseline.py` —— 可复现资产（非一次性快照），`--check` 模式供 CI 断言「基线与代码现状一致」 |
| 已实测发现的现存缺陷 | **2 项待办 + 1 项已修**：① 6 个新键未 bump `SAVE_VERSION`（Q2 裁决：发布前 bump 到 5，**主理人本轮 commit 处理**）；② `group_admin_cost` 常被误当作 `month_ledger` 桶（已写入规格守卫）；③ `ipo_month` 默认值不一致 —— **已修**（主理人改为 var 默认 `1`），**同一规范夹具**下往返非对称由 **7 处降为 6 处** |

### 11.1 迁移风险清单

| 编号 | 风险 | 概率 | 影响 | 应对 |
|---|---|---|---|---|
| **R1** | **字段默认值不一致导致静默行为变化**：11 个字段 `var` 默认 ≠ `from_dict` 默认。分片重构时若「统一」成 `var` 默认，会改变旧档读入行为（如 `ipo_month` 0↔1、`peak_net_worth` 100000↔`st.cash`） | 高（重构中必然触碰） | 高（旧档行为静默改变，玩家无感但数值不同） | 在 `core/save_contract.gd` 中为这 11 个字段单独标注 `DEFAULT_SOURCE = "DERIVED"`，重构时按标注走原逻辑；TC-E* + TC-A03 双重覆盖 |
| **R2** | **代理层 `_set` 误返回 `true`**：若未登记键也 `return true`，`state.set("X", v)` 会静默丢数据（实测：Godot 对**不存在**属性的 `Object.set()` 本身是静默 no-op） | 中 | 高（静默数据丢失） | P1 硬性要求 `_set` 未登记键必须 `return false`；TC-D14⑥ 断言未登记键 `get` 仍为 null |
| **R3** | **同名 `var` 遮蔽代理**：若 L1 字段在 `GameState` 上仍留有同名 `var`，Godot 属性查找优先命中真实 `var`，代理静默失效 | 中 | 高（代理形同虚设，A12 数字虚降） | P3 硬性要求；TC-D12③ 断言顶层 `var` 集合 ∩ `L1_PROXY` 键集 = ∅ |
| **R4** | **代理层性能回退**：若把 `cash`/`year`/`turn_index` 也代理化，热路径标量读每次 +448 ns（12.6×）。**实测换算：全部字段代理化也只多 0.065 ms/月结** ⇒ 概率中、影响**低**（不是高） | 中 | 低 | §3.5 L0 清单（21 个字段，**由基线数据派生**）固定这批字段；TC-D12② 断言顶层 `var` **== L0 ∪ {16 个子对象引用}**（不多不少） |
| **R5** | **`month_ledger` 动态桶被静默丢弃**：3 个 `ma_*` 不在 17 静态桶内。若合并逻辑被改成白名单式过滤，这些桶消失 | 中 | 高（并购/集团财务数据丢失） | TC-C07 + TC-E14 断言 3 个动态桶往返后仍在；契约文件同时固化「17 静态 + 3 动态」两份清单 |
| **R6** | **A17 被误改**：拆分时顺手把 `ma_*` 补进 `new_month_ledger()` 返回值 → 存档字典结构变更 → 触碰 N-10 | 中 | 高（存档结构变更） | TC-D13 断言桶数恒 17 且不含 `ma_*`；L2 要求动态桶只登记在校验层 |
| **R7** | **桶名核对口径错误**：用 grep 字面量统计桶名会漏掉 `own_sw_order_rev`（它只在三元表达式里，`market_sim.gd:3306`）⇒ 误判为「该桶未使用」而删除 | 中 | 高（删掉在用的桶） | 契约要求桶名核对必须用**调用点参数求值**；TC-E13 断言未知桶仍可写入并保留 |
| **R8** | **`group_admin_cost` 被误登记为 ledger 桶**：它只属 `last_turn_breakdown`/`last_month_summary`（`turn_engine.gd:1045,1067`），从不经过 `record_ledger` | 中 | 中（校验层误放行/误拦截） | §9.3 已显式标注；L2 只允许 3 个 `ma_*` |
| **R9** | **键名被「自动生成」改写**：若用工具从字段列表生成序列化代码，字段下沉可能连带改键名（如 `estate_owned_sites`），直接毁档 | 低（有规范后） | 极高（存档全毁） | 键名必须是手写字面量；`SAVE_KEYS_V4` 常量做双重校验（TC-D01 顺序也比） |
| **R10** | **`to_dict()` 键顺序变化**：JSON 按插入序输出，顺序变了虽然 `from_dict` 不受影响，但会破坏存档 diff 的可读性与外部校验工具 | 中 | 低 | TC-D01 同时断言顺序相等 |
| **R11** | **v3 键集漂移被忽视**：v3.0.0 是 117 键、v3 末代是 150 键。只针对「150 键」写迁移会漏掉 117 键档 | 中 | 高（117 键档部分字段静默取默认） | TC-A01/A02 两套 key list 各一例；缺失键一律走 `d.get` 默认 |
| **R12** | **新增键未 bump `SAVE_VERSION`**：工作区当前已新增 6 键仍标 v4。玩家 v3.8.0 档（235 键）读入后这 6 个字段取默认值 —— 实测可读，但若未来某键的默认值随后又被改动，同一存档在不同版本下行为不同 | **已发生** | 中 | Q2 裁决：发布前 bump 到 5 并写 `sv == 4` 迁移分支；契约 E1 规定「加键必须 bump」 |
| **R13** | **`_dup_record_array` 丢弃非 Dictionary 元素**：与 `_dup_arr` 语义不同。重构时统一为 `_dup_arr` 会让 `history` 等数组中的异常元素被保留下来 | 中 | 中（脏数据进入状态） | 三个辅助函数逐字保留，写入规范；TC-C05/C06 断言深拷贝语义 |
| **R14** | **`from_dict` 的 `d.has()` 分支被改写**：`doctrine`（`:1458-1471`）、`auto_ops_mode`（`:1373-1376`）、`npc_difficulty`（`:1515-1519`）、`final_month_settled`（`:1329-1330`）依赖 `d.has()` 而非 `d.get()` 默认。改成 `d.get` 会改变「键缺失」与「键存在但值非法」的区分 | 中 | 中（旧档分支判断错误） | TC-A04/E05/E06 覆盖「键缺失」路径；契约要求：凡 `d.has()` 分支必须逐字保留 |
| **R15** | **读档后置修复顺序错误或非幂等**：3 处后置修复（`TradeContracts.restore` / `GlobalTradeSim.ensure_nodes` / `legacy_resume` 推断）若顺序颠倒或重复执行，会产生不一致状态 | 低 | 高（读档后状态错乱） | F1-F4 守则（静默/幂等/无存档副作用/顺序固定）；TC-E15 断言幂等与键数不变 |
| **R16** | **`_safe_int/_safe_float` 的钳制区间在重构中被放宽**：如 `reputation` 上限 100、`rd_bonus` 上限 `RD_BONUS_CAP`。放宽会让超限档静默改变数值 | 中 | 中 | TC-E02/E03 断言钳制生效；钳制区间写入契约常量 |

---

## 12. 与其他批次的依赖与顺序

| 批次 | 与 B8 的关系 | 结论 |
|---|---|---|
| **B7**（`advance_month` 阶段化） | **B8 的前置**。阶段化会改变部分字段的写入时机 | **B8 实施必须等 B7 完成**；本规格产出可先行 |
| **M1**（现金收口，188 处现金写点 → 唯一入口） | **M1 必须早于 B8** | **B8 放在 M1 之后**：若 B8 先拆字段，M1 收口时要在已拆散的状态对象之间追写入口，冲突面扩大、两批 diff 互相污染、无法独立 revert |
| **B1**（`EraCurve` 迁移） | 与 §3.7 的 #6（`EstateSim.era_ops_mult`）重叠 | B8 的 #6 跟随 B1 的落点，不重复实现 |
| **B5/B6/B7** | 与 B8 同属 GameState 改造 | B8 实施时这三批已合并，diff 干净 |

**前置动作（产品侧提醒）**：仓库当前有大量文件已修改未提交。B8 是要动 `game_state.gd`（1750 行）的大改，**开工前应先落一个干净基线提交**，否则无法区分「存档兼容破坏」与「既有噪声」。

### 12.1 B8 与 M1/B4 的可机械判定边界（比「排在 M1 之后」更强）

「B8 排在 M1 之后」是**排程约定**（靠人遵守）；下面这条是**可机械判定**的 **diff 守卫**：

| 守卫 | 判定 | 目的 |
|---|---|---|
| **DG-1 现金写点零触碰** | **判定口径按批次分两段**（主理人裁决，见下表）：**B4 期间**允许写点数下降但不允许出现基线外的新写点形态；**B4 之后**要求现金写点数恒定。B8 的 diff 中**不得出现**任何含 `state.cash` 写入上下文的行（`state.cash =` / `+=` / `-=`）。若出现 ⇒ 报警 | **M1/B4 的 188 处现金收口**散布在 21 个模块。若 B8 同时改了这些模块（字段下沉、调用点重定向），两批 diff 会纠缠，**无法独立 revert** |
| **DG-2 批量互斥** | B8 与 M1/B4 **不得在同一批内合入**；B8 的 PR 描述须声明「本批不含现金收口改动」 | 保证每批独立可验收、独立可 revert |
| **DG-3 字段归属不漂移** | B8 后重扫基线，断言每字段 `writers` 集合**未新增业务模块**（新增 `core/xxx_state.gd` 这类子对象属预期） | 抓「重构时顺手在某模块加了 `state.cash = ...`」这类**静默行为变化** —— 读 diff 看不出来 |
| **DG-4 动态访问集合不变** | `dynamic_access != ""` 的 **13 个字段**集合不变 | 这 13 个字段是 P1/P2 契约的适用对象 |
| **DG-5 桶名口径固化** | 重扫后按**三口径并集**（§4.9）算出的桶集合 == 20 | 提取口径若被改写，基线数字就变 —— 静默失配 |

**⇒ DG-1 + DG-2 合并起来，才是「B8 与 M1 顺序依赖」的机械形式**：不是「请按顺序来」，而是「B8 的 diff 里出现现金写点就报警」。

#### ★ DG-1 的判定口径按批次分两段（主理人裁决）

主理人指出：`--check` 会在「B4 合法地改写 188 处现金写点」时也红 —— 而 B4 **就是**要改写这些点。故 DG-1 的判定必须分期间：

| 期间 | DG-1 判定 | 依据 | 配套动作 |
|---|---|---|---|
| **B4 批次期间** | **允许**现金写点数**下降**；**不允许**出现「基线之外的新写点形态」 | B4 的目的正是把 188 处收口成唯一入口 ⇒ 写点数必然下降。形态守卫防的是「顺手改了别的」 | B4 批次**必须显式执行 `python tools/gen_field_baseline.py`** 覆盖基线文件，并在 review 中**核对基线 diff**（与架构方案 M2「字面量漂移守卫」同一纪律） |
| **B4 之后（含 B8）** | 现金写点数**恒定**；B8 的 diff 中**零** `state.cash` 写入上下文 | 收口完成后写点集合已稳定，任何变动都应是有意的 | B8 批次若需动现金写点 ⇒ 报错并升级为跨批次协调 |

**⇒ 「形态」的定义**（供实现者判定「基线外的新写点形态」）：写点的**三元组**

> **形态 = (左侧表达式形态, 所在模块, 后续账桶名)**

| 分量 | 取值示例 | 必要性 |
|---|---|---|
| 左侧表达式形态 | `state.cash` / `state.cash -= x` / `apply_cash(state, x)` | 区分「直接写字段」与「走收口函数」 |
| 所在模块 | `core/market_sim.gd` | 区分同一形态在不同模块的分布 |
| **后续账桶名** | `own_sw_order_rev` / `sales_revenue` | **必需**：§2.5.6 的平行桶约定意味着**同一个 `state.cash` 写点可能对应不同的 `record_ledger` 桶**（`market_sim.gd:3306` → `own_sw_order_rev` vs `:3310` → `sales_revenue`）⇒ **不含桶名的二元组无法区分这两种形态** |

基线 JSON 的 `fields["cash"].write_site_lines` 已记录**每个写点的精确行号**，形态基线可由它派生（配合该行后续的 `record_ledger` 调用）。

**⇒ 这条让 DG-1 从「一刀切」变成「按阶段收紧」**，既不阻塞 B4 的合法收口，也不给 B8 留出「顺手改现金」的口子。

#### ★ DG-6 · UI 路径字段必须 ⊆ L0（架构侧建议，我已实测并补充设计）

**依据**（架构侧实测，我独立复现）：`core/` 内部的 `state` 访问都发生在**回合推进时**（低频），而 **`ui/` + `scenes/` 是 UI 侧唯一的暴露面**。

| 实测项 | 值 |
|---|---|
| `ui/` + `scenes/` 访问的**已知字段**数 | **120** 个（另有个别非 GameState 字段） |
| 其中**不在 L0** 的 | **106** 个 |
| UI 事件单次代理税 | 1233 × 448 ns ≈ **0.552 ms**（占单帧预算 0.47%） |

**⇒ DG-6 的设计（与架构侧原提案的差异，说明如下）**：

架构侧原提案是「UI 路径字段 ⊆ L0」，**我实测发现按字面执行会把 L0 撑到 ~120 个字段**（106 个 UI 字段不在 L0），**反而架空了 A12a（≤80）**。

⇒ 故改为**带预算的形式**，两者都静态可判：

| # | 判定 | 目的 |
|---|---|---|
| **DG-6a** | `ui/` + `scenes/` 访问的字段集合 **⊆ L0 ∪ `UI_EXEMPT`** | 保证 UI 侧访问的每个字段都有**明确归属**（要么在 L0 走扁平快路，要么在豁免清单里被显式承认） |
| **DG-6b** | UI 事件路径的**代理税预算**：`(ui+scenes 访问点数) × 448 ns ≤ 1.0 ms` | 守住 UI 侧真实暴露面的开销上界（实测当前 0.552 ms ⇒ 有 45% 余量）。若某面板被改成每帧刷新，这条会先报警 |

**⇒ `UI_EXEMPT` 的形态（架构侧裁决：逐条登记，但不写自由文本理由）**

106 个豁免字段的**理由是同一个**（UI 事件路径访问，代理税合计 ≤ DG-6b 预算）⇒ 逐条写这段话 = 写 106 遍同一句话 = **纯维护负担、零信息增量**。真正有价值的是「**谁在豁免**」这个集合**可 diff**（将来 UI 改了访问模式，能看出豁免清单的变化）。

⇒ 故用**结构化三段**，**不写自由文本**：

```json
"ui_exempt": {
  "staff":        {"panels": ["talent_panel", "main"], "class": "event_read"},
  "own_products": {"panels": ["market_shelf_cards", "main"], "class": "event_read"},
  ...
}
```

| 字段 | 含义 |
|---|---|
| `panels` | **谁在读**（让「哪个面板为什么豁免」可追溯） |
| `class` | 枚举：`event_read` / `per_turn` / `rare` —— **替代自由文本**。当前全部为 `event_read`（`ui/` + `scenes/` 的访问均为事件触发，非每帧） |

**⇒ 理由统一由 DG-6b 的预算断言承担**（不必逐条重复）。

**⇒ `UI_EXEMPT` 由生成器自动产出**（与 `l0_flat_fields` 同为**可复现资产**而非手工清单）—— 手工清单必然会漏，而漏掉的会被 DG-6a 抓住，但那时是「红」而不是「有据可查」。
**实测：106 条**（`ui/`+`scenes/` 访问 120 个已知字段，其中 106 个不在 L0）。

**⇒ DG-6b 的额外价值**：它把「每帧回调里不许有 `state` 访问」这条**隐含约束**变成了显式预算 —— 实测每帧回调 `state` 访问 = **0 处**，若将来有人往 `_process` 里加了 `state.cash`，DG-6b 仍可能通过，但**新增一条 DG-7「每帧回调 `state` 访问 == 0」**即可机械拦住。

**⇒ 我把「每帧回调 state 访问 == 0」列为 DG-7**（比 DG-6b 更直接、更好验证）：

| # | 判定 | 依据 |
|---|---|---|
| **DG-7** | `scenes/main.gd` 的 `_process` / `_draw` / `_physics_process` / `_input` / `_unhandled_input` 函数体内的 `state.*` 访问数 **== 0** | 实测当前 = **0 处**。这是「每帧代理税恒为 0」的唯一保证 —— 比任何预算断言都更精确，且**完全静态可判** |

### 12.2 实施期守卫清单与「提取类口径」固化

| 守卫 | 断言 | 目的 |
|---|---|---|
| **G1 组归属不漂移** | `fields[X].group` 与 `groups[Y]` 双向一致 | 防止重构中字段被误挪组 |
| **G2 写入方不意外扩大** | 重扫后某字段 `writers` 若**新增业务模块** ⇒ 人工确认 | 抓静默行为变化 |
| **G3 动态访问集合不变** | 13 个动态访问字段集合不变 | 代理层登记表需同步 |
| **G4 存档键集零变更** | `to_dict()` 键集 == 241，`in_save` 分布 == 240/1 | N-10 机械守卫 |
| **G5 裁决不被绕过** | `sink_candidate`（58）下沉后 `writers`/`readers` **未变** | 验证下沉是「位置变更」而非「语义变更」 |
| **G6 代理键完备性（读路径）** | core 内**所有** `state.<name>` 访问点解析出的 `<name>` ∈ **L0 顶层 `var` ∪ L1_PROXY 键集** | 把「读路径的运行时错误」提前到 CI。**注意**：读路径**本来就会自己炸**，故 G6 的价值是「提前」而非「防止静默」 |
| **G6′ 动态按名访问完备性（写路径）** | 全部 `state.get/set("<name>")` 与 `_get_dict/_set_dict(state, &"<name>")` 的 `<name>` ∈ **(L0 ∪ L1_PROXY) ∩ 真实字段集** | **★ 优先级最高**：写路径对未知键**静默成功**（不报错、真字段未被写）⇒ 唯一「不响亮」的失败模式 |
| **G6″ meta 旁路** | core 内 `state.has_meta/get_meta/set_meta` 调用点必须全部落在 6 个 meta 兜底助手内 | meta 键**不在 `to_dict()` 里** ⇒ 走 meta 兜底意味着该状态【存档里看不到】⇒ 读档后行为完全改变。**实测 11 处 / 0 违规 ⇒ 硬门禁** |
| **DG-8 迁移默认值结构相等** | 迁移分支**不得内联字面量默认值**；须与 `from_dict` 共用同一 `DEFAULTS` 来源 | 防止「同一缺键旧档，走迁移路径 vs 走普通路径得到不同值」⇒ 状态分叉 ⇒ 往返一致性破坏（§4.3） |
| **DG-8e 标量默认值单一来源** | 标量字段的 `var` 默认值须取自 `DEFAULTS`（`var x: T = DEFAULTS["x"]`） | 覆盖「全新开局」第三路来源（§4.3） |
| **DG-8f 集合字段不得直接引用 `DEFAULTS`** | 扫描 `var x: Array\|Dictionary = DEFAULTS["k"]`（**无 `.duplicate()`**）⇒ 违规 | GDScript 4.3 的 const 嵌套集合**只读** ⇒ 直接引用使该字段永久只读，后续写操作立即失败（实测为 Parse Error） |
| **G6″ meta 旁路** | core 内 `state.has_meta/get_meta/set_meta` 调用点必须全部落在 6 个 meta 兜底助手内 | meta 键**不在 `to_dict()` 里** ⇒ 走 meta 兜底意味着该状态【存档里看不到】⇒ 读档后行为完全改变 |

#### 守卫自检清单（架构侧 TR15 纪律，纳入本规格）

架构侧要求把「守卫自检」也纳入规格，防止以后新增守卫时再犯「有基线文件但守卫里没写口径」的缺口（qa-engineer 曾犯过）：

```bash
# 凡有基线文件的守卫，此计数必须 > 0（守卫源码里必须显式写出提取口径）
grep -c "GUARD_EDGE_RULE" tools/check_*.py
```

**⇒ 对本规格的对应要求**：任何消费 `GAMESTATE_B8_FIELD_BASELINE.json` 的守卫，其源码里**必须**出现基线 `rules` 段对应口径的显式引用（`field_access_rule` / `bucket_extract_rule` / `l0_derivation_rule` / `dynamic_access_rule` / `group_rule`）。

#### ★ 已知提取陷阱（本项目实测踩过的坑，写下来防止下一个人重踩）

**这三个 bug 的共同特征：都不报错，只静默改结论**（TR15 那一族 —— 口径被换掉 ⇒ 测量结果变 ⇒ 结论变 ⇒ 但没人知道）：

| # | 陷阱 | 后果 | 现在的防护 |
|---|---|---|---|
| **T1** | Windows 路径分隔符：`os.path.join("core","game_state.gd")` 产出 `core\game_state.gd`，与扫描出的 `core/game_state.gd` **不等** | `rel == GAME_STATE` 恒 False ⇒ **`to_dict`/`from_dict` 体内的写入没被排除** ⇒ 大量本应留顶层的字段被判成「多写方」 | 生成器里 `GAME_STATE` 硬编码为正斜杠字符串 + 注释说明成因 |
| **T2** | 类内**读取**被误计为类内**写入** | `writers_of()` 给几乎每个字段都加上 `core/game_state.gd` ⇒ **可下沉候选从 58 被压到 11** | 生成器把 `w_int_sites`（写）与 `r_int_sites`（读）**分开维护** + 注释说明成因 |
| **T3** | 账桶「纯字面量」正则**未要求桶名后紧跟逗号** | 把三元表达式的第一个分支也吞进去 ⇒ `own_hw_order_rev` 被误判为「有纯字面量调用」⇒ 纯字面量口径得 19（正确值 **18**） | `RE_LEDGER_LITERAL` 要求 `\s*,` + docstring 写明成因 |

**⇒ 这三条已全部写进 `tools/gen_field_baseline.py` 的注释与 docstring**，并由 §12.2 的 `rules` 段固化为契约字段。

#### ★ 守卫策略由基线违规数决定（通用规则，产品侧 V11）

> **= 0 ⇒ 硬门禁**（零容忍）；**> 0 ⇒ 棘轮**（只罚新增）。

**⇒ 这是通用规则**，以后新增守卫不必再逐次讨论策略。**⇒ 守卫启动时自算基线违规数**，与基线声明的策略比对：
- 实际基线违规数 = 0，但声明为「棘轮」⇒ **拒绝启动**（策略选错这一人为失误不得静默通过）
- 实际基线违规数 > 0，但声明为「硬门禁」⇒ **拒绝启动**

**⇒ 基线已携带策略期望**：`guard_strategy` 字段（当前 `meta_bypass_expected_strategy = "hard"`，因实测 G6″ 违规数 = 0）。

**⇒ 提取类口径必须写死（基线可复现的前提）**：

本轮实测：**同一份代码，三种桶名提取口径 ⇒ 17 / 18 / 20 三个不同的数**。口径不写进基线元数据，守卫实现一改提取方式，基线数字就变 —— 这正是 `edge_rule` 纪律要防的**静默失配**。

⇒ 基线文件的**提取类口径字段**为 **6 条**，集中放在一个 `rules` 段；另加一个 `guard_strategy` 段承载守卫策略期望。守卫启动时逐一断言：

> **⚠️ 口径归属（产品侧澄清）**：`rng_scan_rule` / `stream_rule` 属**架构侧**的 `core/_arch/baseline_graph.json`（B7 基线），**不在**本字段基线的 `rules` 段内 ⇒ 守卫**不要**从字段基线取它们。两套基线各自对齐，不要合并成一个。

| 口径字段 | 本轮取值 |
|---|---|
| `rng_scan_rule` | （既有） |
| `stream_rule` | （既有） |
| `field_access_rule` | 写 = `state.X =` / `state.X[k] =` / `state.X.append()` 等；读 = 任意 `state.X` 引用；**下标赋值与集合变更必须计入写**（漏掉会让「零外部写入方」字段数虚高 30 个 → 误判可下沉） |
| `adjacency_rule` | （既有） |
| **`bucket_extract_rule`**（新增） | **静态 17 ∪ 纯字面量 18 ∪ 条件操作数 4 = 20**；纯字面量正则**必须要求桶名后紧跟逗号**（否则三元表达式的第一个分支会被吞进去，`own_hw_order_rev` 被误判为有纯字面量调用 —— 本轮我踩过此坑：初版口径得 19，正确值 18）；条件表达式按「两个分支桶名都计入」求值 |

---

*本文档全部数据来自对 `godot_v2/` 仓库的实测扫描与 Godot 4.3 headless 运行验证 —— 代理层 7 项访问模式、逐访问绝对成本（标量 12.6× / 集合写 1.58× / 集合读 6.3× / 普通 var 1.05×）、meta 回退、同名遮蔽优先级、账桶三口径算术，均为实测非推断。*

*字段基线由 `tools/gen_field_baseline.py` 生成（**可复现资产**，非一次性快照）：`python tools/gen_field_baseline.py --check` 可在 CI 中断言「基线与代码现状一致」。提取口径写死在脚本 docstring 与基线 JSON 的 `rules` 段。*
