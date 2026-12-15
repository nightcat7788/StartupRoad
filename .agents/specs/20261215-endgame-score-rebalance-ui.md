# 需求验收契约：终局评分区分度重构与局内六维冲榜联动

- 日期：2026-12-15
- 引擎：Godot 4.3 (`gl_compatibility`) + GDScript（非 TypeScript）
- 满分口径：保持 `SCORE_MAX = 104`（净资产绝对+排名 34 / 里程碑 26 / 自研实业与精品 18 / IPO 8 / 声望 8 / 生态 10）

## 1. 核心数值与区分度目标（`core/progression_sim.gd`）

1. **净资产绝对分（上限 20）**：拉长中高净资产对数爬坡，避免 1 亿即顶满，使 10 亿–25 亿+ 区间在后期持续保留正边际。
2. **全村排名分（上限 14）**：改为头部陡峭梯度——**仅第 1 名可得满分 14 分**，第 2–5 名明显阶梯递减，消除第 2 名四舍五入仍拿 14 分的饱和现象。
3. **自研实业与精品（上限 18）**：移除生硬的 `own_era_cap` 年代硬顶；拉大普通自研与精品（历史 `weighted_score >= 80`，含已退市）的权重差，使单纯铺量难以顶满，而持续产出高分精品在后 20 年仍有明显提分空间。
4. **同步重标定评级阈值（`GRADE_SSS / SS / S / A / B`）**：基于 `tests/grade_distribution_probe.gd`（修正探针内 `eco` 公式漂移后）12 局 43 年长跑实测：
   - 门槛严格单调：`0 < GRADE_B < GRADE_A < GRADE_S < GRADE_SS < GRADE_SSS <= 104`；
   - 三档 bot 清晰分层无交叉：`basic` 稳落 `S`（不误触 `SS`）、`partial` 稳落 `SS`、`full` 稳落 `SSS`（不触顶饱和 104）；
   - 2010 → 2026 后 16 年仍保持显著得分增长（不再 2010 年后仅涨 2 分）。
5. **元数据暴露**：`evaluate_final_score` 补充 `next_grade`、`next_grade_threshold`、`points_to_next_grade`（满级 SSS 或破产时返回空/0），供 UI 与提示统一消费，绝不重复硬编码阈值。

## 2. 局内 UI 联动与晋升提示（复用优先）

1. **共享六维评分行渲染**：将 `settings_saves_panel.gd` 现有的六维评分行样式（图标徽章 + 标题/副标题 + 暖金进度条 + 分值/百分比）抽至共用辅助方法（如 `UiWidgets`），供终局殿堂与总裁驾驶舱共同复用，杜绝双份实现与视觉分叉。
2. **总裁驾驶舱「六维冲榜诊断卡」（`ui/panels/report_panel.gd`）**：
   - 复用现有 `UiWidgets` 卡片与凹槽样式，不新增顶栏或底栏入口；
   - 顶部展示当前评级、总分、`距下一评级（如 SS/SSS）还差 N 分`（SSS 满级显示殿堂封顶态）；
   - 展示六维实时进度明细，并自动挑出最易提分的 1–2 项短板提供直达按钮（复用 `on_open_panel` / `on_tab` 跳转 `research` / `finance` / `rivalry` / `office` / 里程碑页签）。
3. **首次晋升 A / S / SS / SSS 轻提示（`core/turn_engine.gd` + `core/game_state.gd` + `scenes/main.gd`）**：
   - 月度推进后若非破产且当前评级首次跨入 `A`、`S`、`SS` 或 `SSS`，发出一条既有样式的轻提示/编年史记录；
   - `GameState` 持久化已提示最高等级 `highest_grade_rank`（`0..5`），同局只提示向上跨越，不因波动重复弹窗。

## 3. 兼容与异常四态边界

- **旧存档兼容**：加载不含 `highest_grade_rank` 的旧存档时，按当前局评估评级静默初始化，不误炸旧档晋升提示；预估分实时按新公式重算。
- **历史荣耀榜**：`ProfileStore` 已保存的历史荣耀榜记录保持原分原级，不回溯篡改。
- **破产态**：延续 `BANKRUPT_SCORE_RATIO = 0.5`（D 级）；诊断卡隐藏「距下一评级」与短板冲榜按钮，明确显示「破产折算前 N 分」说明；不触发晋升提示。
- **无尽模式（2027+）**：按正常终局口径展示六维进度与下一评级/封顶态，无异常截断。
- **长文本与响应式**：保持 `check_ui_tokens.py` 0 违规、`render_probe.gd` 0 布局越界、`deep_ui_e2e.gd` 全绿。

## 4. 验收门禁

1. `tests/grade_distribution_probe.gd` 实测三档分层清晰（basic=S / partial=SS / full=SSS）且探针内分项求和与 `ev["score"]` 精确一致；
2. Godot headless 测试全绿（`run_tests.gd`、`deep_qa_suite.gd`、`deep_ui_e2e.gd`、`stage2_anim_test.gd`、`stage3_sim_test.gd`、`ui_smoke_test.gd`）；
3. `python tools/check_ui_tokens.py` 与 `python tools/update_source_manifest.py --check` 通过；
4. 独立异构 `reviewer` 按 Godot 4 规范只读审查打分 ≥ 90 分，并更新 `.agents/wiki/PITFALLS.md`。
