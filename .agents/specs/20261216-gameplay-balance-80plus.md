# 需求验收契约：玩法与数值 80+ 冲刺（Phase A · v3.3）

## 1. 目标与验收标尺
- 将《创业之路》（Godot 4.3 `gl_compatibility` + GDScript）的 **玩法与数值从 `71/100` 推至 `>= 82/100`**（经 Claude Opus 5.5 High 只读复审 `PASS`），整包冲击 `80–82+/100`。
- 修复当前 `grade_distribution_probe.gd` 红灯并接入标准门禁，全部既有 7 套测试 + 4 支平衡探针（`grade_distribution_probe`、`dominance_probe`、`route_divergence_probe`、`midgame_density_probe`）100% 全绿。
- 严格遵守 `PITFALLS.md`：`score/single-source-probe`、`score/threshold-headroom`、`save/backwards-compat`（保持 `SAVE_VERSION = 3`，旧档追踪字段静默初始化）、UI 行数预算（不动 `estate_panel` / `report_panel` / `finance_stocks_view` / `game_panels`）。

## 2. 共享数据契约（跨切片唯一真源）
- **`GameState` 新增字段（均序列化/反序列化，不升 `SAVE_VERSION`）**：
  - `doctrine: String = ""`（`"industrial"` / `"capital"` / `"tech"`；`from_dict` 缺失时从 `route_industrial_steady`/`route_capital_ipo` 推断，否则 `""`）
  - `standard_wars: Array = []`（进行中/已结算标准战字典：`{id, name, cats, start_turn, end_turn, status, mode, fund, p_score, r_score, share, winner, loser_until}`）
  - `standards_held: Array = []`（已持标字典：`{id, name, cats, until_turn, royalty_rate}`）
  - `cliff_decisions: Dictionary = {}`（`str(old_cat_id) -> {choice, successor_id, old_best_q, trigger_turn, resolved}`）
  - `cliff_success_count: int = 0`
  - `cliff_buyout_discounts: Dictionary = {}`（`str(rival_id) -> until_turn`）
  - `winter_distressed_rivals: Dictionary = {}`（`str(rival_id) -> until_turn`）
  - `winter_credit_penalty_year: int = 0`
  - `liquidity_crisis: Dictionary = {}`（空或 `{stage, deficit, target_cash, turn}`）
  - `bridge_loan_freeze_until: int = 0`
  - `overtaken_rivals: Array = []`、`nw_ladder_rank: int = -1`（`from_dict` 默认 `-1` 静默基线；`create_new_game` 设 `0`）
- **统一事件动作分发**：新增决策事件均带 `neutral_idx: int`（默认 `0`，供 bot 中立选择不污染评级分布）；`ProgressionSim.apply_era_choice` 检测到选项含 `"action"` 字符串时统一转发 `IndustrySim.apply_choice_action(state, data, ch)`（其中 `liquidity_*` 动作委托 `EstateSim`）。
- **流派加成单一出口**：`ProgressionSim.era_and_strategy_bonuses(state)` 返回含 `store_cap_mult`、`hw_cost_mult`、`oem_profit_mult`、`agency_slot_bonus`、`ipo_raise_mult`、`ipo_dilution_add`、`ma_cost_mult`、`credit_mult`、`stock_cap_mult`、`rd_quality_add`、`patent_royalty_mult`、`std_war_mult`、`trait_th_delta`、`sales_vol_mult`、`capital_mandatory_div` 的字典（出身亲和加成部分 ×1.5，代价不变：`speculator→industrial`、`tsinghua/researcher→tech`、`comeback/heir→capital`）。

## 3. 五大交付模块
1. **A1 中期规则转折（`industry_sim.gd` / `categories.json` / `rivalry_industry_view.gd` / `rivalry_panel.gd`）**
   - **行业标准之战**（1997.03 / 2003.06 / 2012.03 / 2019.09）：3 选 1 开战（观望 `neutral_idx=0` / 联盟基金 / 授权换盟友），12 月积分结算；胜方持标 96 月抽友商 4% 标准授权费 + `comp_factor +0.06` + 声望 +6 + eco +2；败方需求 -10%（24 月）+ 缴 2% 授权费（36 月）。
   - **技术断崖抉择**（5 次：11→0、8→13、12→17、10→18[peak276/sunset324]、13→19[peak312/sunset372]）：3 选 1（收割+10%价格容忍 `neutral_idx=0` / 付 0.5×成本押注继任赛道并跨品类继承 `prev_best_q=旧最高-8`+研发+20% / 6 月内继任头部友商并购 85 折）；24 月内上市 ≥75 分继任品计转型成功。
   - **资本寒冬洗牌**（2001/2008/2015/2022 年 3 月）：弱势友商 6 月内 6 折待售；我方现金不足 6 月固定支出时当年银行授信 -30%；弹窗 0=观望(`neutral_idx=0`) / 1=逆周期抄底。
   - `rivalry_panel.gd` 新增「标准与洗牌」页签挂载 `RivalryIndustryView`（0 裸 Hex，<=300 行）。
2. **A2 战略流派与 104 分替代路径（`game_state.gd` / `progression_sim.gd`）**
   - `hl_1993_corp` 扩为三选一（实业制造 / 资本运作 / 技术标准，设 `neutral_idx=0`）；
   - 保持 `SCORE_MAX=104` 六维结构：实业未上市且 `founder_equity=100%`、净资产 ≥ `2e8 * econ/82` 替代 IPO 8 分；`eco` 10 分纳入 `standards_held*2 + cliff_success_count*1`（封顶 10）；称号按流派优先并提高自研/全能门槛。
3. **A3 经济数值收口（`operations_sim` / `market_sim` / `stock_sim` / `npc_event_sim` / `estate_sim` / `turn_engine` / `rival_ai_sim`）**
   - **M2 标尺抬升**：`L(ver)=floor((budget-10)*0.75)`（V2..V5 标尺和 11/13/14/16，最大余数法）；特质门槛 `max(th, w_eff+2)`（技术流派 V3+ 减 1）；`focus_grade_label` S+ 改为零缺口+至少 1 特质。
   - **M8 紧急变卖救命**：`cash < bk_cash_bar` 且有股票/地产时触发 3 选 1 危险弹窗（`neutral_idx=0` 紧急变卖清仓股票-3%+物业8折止血 / 1.6%月息12月过桥贷 / 硬扛1月后0.65强卖再判破产）；`EstateSim.emergency_liquidation_plan` 预览与执行共用。
   - **M7 闲置地费**：`land_only` 闲置 >36 月加收 2%/年闲置费，不动 `CURVE_LAND`。
   - **M10 NPC 金额折算**：`NpcEventSim.scaled_event_cash(state, base, tier)` 按近 3 月均毛利 4%/12%/30%（上限 35% 现金）替换 14 处收支。
   - **M11 代理收口**：同品类按需求降序蚕食 `1/(1+0.65*(k-1))`；代理货架注意力 `S_ref=4+门店+展厅+大总部/实业加成`，超额单调衰减 `(S_ref+0.15*(S-S_ref))/S`；1993–1995 两年平滑过渡至尾席排位权重 `agency_portfolio_rank_mult`（前 2 席 100%，第 3 席起按 `S_ref` 单调递增并同步显示于签约预估 `estimate_catalog_economics`）。
   - **股市浪潮收口**：浪潮系数降为 `0.004/0.005/0.004/0.005`，与宏观正漂移取 `max` 不叠加，退潮后 6 月每月 `-1.2%`，浪潮品类单票上限 ×0.25。
4. **A4 爽感钩子（`market_sim` / `turn_engine` / `rival_ai_sim` / `main.gd` / `report_curtain_view.gd`）**
   - 首款自研上市满 1 月售罄率 ≥90% 或市占 ≥50% 触发「开门红」中档庆典；首次反超曾连霸 12 月第 1 的友商或登顶触发「登顶中关村」重档演出；净资产 1千万/1亿/10亿/50亿/100亿阶梯提示（10亿/100亿全屏庆典）；月报幕显示标准战份额与断崖倒计时。
5. **A0 + 4 支平衡门禁探针（Wave 2 落地）**
   - 校准 `ProgressionSim.GRADE_*` 使 `grade_distribution_probe.gd` 全绿；新增 `dominance_probe.gd`（代理 ≤+15%、股票 ≤+20%、囤地有地产不破产）、`route_divergence_probe.gd`（净资产 max/min ≥1.35、称号 3/3 不同、至少 1 条未上市 ≥S）、`midgame_density_probe.gd`；更新 `run_tests.gd` 三流派分化 bot。
