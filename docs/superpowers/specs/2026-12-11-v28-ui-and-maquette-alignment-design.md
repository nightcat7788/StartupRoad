# Design Spec: 《创业之路》Design System V2.8 全界面与 3D 沙盘视觉对齐

- **Date:** 2026-12-11
- **Status:** Approved by User (Full 24-Sheet V2.8 Coverage — Approach B + Native Execution)
- **Reference Source:** `reference/StartupRoad_v2.8.0_DesignSystem_UI/` (identical 60-file mirror of `C:\Users\FLY\Downloads\StartupRoad_v2.8.0_DesignSystem_UI/`)
- **Target Project:** `godot_v2/` (Godot 4.3, `gl_compatibility` / OpenGL 3.3)

---

## 1. Intent & Why

An earlier V2.8 foundation pass already landed the core color tokens (`ThemeFactory`), composite widgets (`UiWidgets`), automated UI guard (`tools/check_ui_tokens.py`), and all 26 extracted transparent PNG slices (`07_提取切片透明PNG素材包/` → `godot_v2/assets/art/portraits/protag_half_*.png`, `assets/art/buildings/starter_office_*.png`, `assets/ui/icon_*.png`, verified 100% SHA256-identical). Several panels—Landmark Drawer, 《中关村商报》, Production Factory, Rivalry & Law, Diplomacy, Orders/Distributors, Era Event modal, and Startup Wizard Step 1—are already 85%–95% aligned with the V2.8 design mockups.

However, side-by-side comparison (`artifacts/comparison_01..04.jpg`) reveals clear visual and structural gaps across the highest-frequency gameplay screens and the 3D maquette atmosphere:
1. **总部内景 (`office_interior_view.gd`, ref `#14`)** suffers from a dim/half-faded overlay state in transition captures, lacks the crisp 3-department facility upgrade card layout, and has occasional speech-bubble clipping near the HQ card.
2. **主界面 2D HUD (`main.gd`, `city_map_view.gd`, ref `#31`)** uses fragmented top pills and a split bottom dock rather than `#31`'s cohesive antique-brass riveted cockpit, centered milestone ribbon, and clean warm-parchment right-side Brand Promo floating card.
3. **3D 城市沙盘 (`scenes/maquette/*`, ref `#31`)** currently uses cool-blue daytime ambient lighting (`#B8C8D8`), cold grey island cliffs (`#47494C`), and thinner under-island cloud contrast compared to `#31`'s warm sunlit architectural diorama floating over a soft ivory cloud sea.
4. **四大核心经营大屏 (`research_setup_view.gd`, `finance_panel.gd`, `report_panel.gd`, `settings_saves_panel.gd`, ref `#04/#05/#11/#15`)** diverge structurally from V2.8 layouts (squeezed R&D radar without 4-portrait team strip; stock/IPO panel missing left warm-grid chart + right IPO capitalization split; President Cockpit missing 4-era visual timeline strip; Ending Hall of Fame missing the 6-dimension 104-point progress-bar breakdown).
5. **中度差距面板 (`market_sourcing_view.gd`, `market_shelf_view.gd`, `talent_panel.gd`, `interaction_panel.gd`, ref `#01/#02/#06/#21`)** have redundant stacked header strips compressing card breathing room, plus minor label clipping (e.g., diplomacy portrait caption `"技公司·段总（董"`).

This pass closes these gaps systematically across both 2D UI and 3D maquette visual polish while preserving 100% of gameplay functionality, automated test contracts, and rendering performance budgets.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
1. Bring all high-gap and medium-gap 2D screens (`#14`, `#31`, `#04`, `#05`, `#11`, `#15`, `#01`, `#02`, `#06`, `#21`) into clear structural and visual alignment with V2.8 design mockups.
2. Refine the 3D city maquette lighting, daytime atmosphere, cloud-sea softness, and island cliff/plinth warmth toward `#31` while maintaining crisp night/dusk transitions and strict OpenGL 3.3 performance compliance.
3. Keep 100% of existing gameplay features, shortcuts, secondary actions, and automated test hooks intact—when a mockup omits a playable control, fold or relocate it cleanly (secondary strip, sub-tab, or tooltip) instead of removing it.
4. Pass every automated gate (`validate_data.py`, `check_ui_tokens.py`, all 8 suites in `run_all_tests.ps1`, and 23-screen `run_render_probe.ps1`) and regenerate `artifacts/comparison_01..04.jpg` for visual sign-off.

### Non-Goals
- Re-importing the 26 already-identical PNG assets (only verify existing code paths reference them cleanly).
- Rebalancing simulation math, economy curves, or AI logic (the only `core/` addition is exposing a read-only `"breakdown"` array in `ProgressionSim.evaluate_final_score()` using its already-computed 6 dimension scores).
- Rebuilding screens already 85%–95% aligned (`landmark_drawer_panel.gd`, `newspaper_panel.gd`, `finance_panel.gd` Factory tab, `rivalry_panel.gd`, `market_orders_view.gd`, `event_dialog_panel.gd`, wizard step 1/2) beyond targeted bugfixes.
- Replacing procedural 3D meshes with external `.glb` assets.

### Anti-Goals (Failure Conditions)
- Deleting playable controls or information required by players or `deep_ui_e2e.gd` merely to imitate static mockup minimalism.
- Violating `godot_v2/perf-baseline.json` budgets (`max_3d_multimesh_batches <= 80`, `max_labels_draws_in_probe <= 32`, `max_office_static_redraws <= 4`, `max_layout_violations == 0`).
- Violating `tools/check_ui_tokens.py` (zero raw `Color("#...")` literals in `ui/panels/*`, `ui/game_panels.gd`, `ui/v2_panels.gd`; no font sizes `< 11px`; every file under `ui/panels/` `<= 1000` lines; entrypoint budgets: `city_3d_maquette.gd <= 450`, `market_panel.gd <= 250`, `game_panels.gd <= 1050`, `v2_panels.gd <= 250`, `research_panel.gd <= 700`).
- Breaking `1366×820` PC viewport containment or Android touch-mode (`ThemeFactory.touch_mode_active`) single-column responsiveness.

---

## 3. Hard Technical Constraints

1. **Token & Modularity Guard (`tools/check_ui_tokens.py`):**
   - Every new color in `ui/panels/` must be a named `ThemeFactory` constant (add tokens to `ThemeFactory` if needed; never write `Color("#...")` in panels).
   - Current line counts near budget: `market_shelf_view.gd` (916/1000), `finance_panel.gd` (824/1000), `game_panels.gd` (1039/1050). Extract focused helper views (e.g., `ui/panels/finance_stocks_view.gd` or `ui/panels/ending_hall_view.gd`) whenever edits risk exceeding 920 lines in a panel file.
2. **Performance & Layout Gate (`godot_v2/perf-baseline.json` & `tests/render_probe.gd`):**
   - `OfficeStaticLayer` static background redraws must stay `<= 4` during `render_probe.gd`.
   - 3D maquette visual polish must tune existing shaders, lights, environment, and materials without adding new `MultiMeshInstance3D` batches beyond the 80-batch ceiling (currently 48 blocks / well under 80).
   - `render_probe.gd` inspects `_main.get("_btn_city")` (climbs 3 parents → top HUD bar) and `_main.get("_btn_talent")` (climbs 3 parents → bottom dock bar), plus `_guide_card`, `_guide_wrap`, `_toast_panel`, `_panels`. Preserve these fields and a valid 3-level container chain (or keep `_get_top_hud_bar()` / `_get_bottom_dock_bar()` returning the exact top/bottom HUD containers with `0` layout violations at `1366×820`).
3. **E2E Test Contracts (`tests/deep_ui_e2e.gd`, `tests/ui_smoke_test.gd`):**
   - Preserve exact button label substrings matched by `_find_button_by_substr` / `_find_label_by_substr` (e.g., `"招入研发"`, `"推进下月"` / `"下一月"`, `"返回中关村继续经营"`, etc.) and verify all 8 suites in `run_all_tests.ps1` pass with `>= 1877` assertions and `0` ObjectDB leaks.

---

## 4. Approaches Considered & Selection

| Approach | Scope | Tradeoffs | Decision |
| :--- | :--- | :--- | :---: |
| **A: 2D UI Only** | Office interior, Main HUD, 4 high-gap panels, medium-gap polish. Leaves 3D maquette untouched. | Lowest perf regression risk, faster turnaround, but main screen still shows cool-lit 3D scene beneath warm brass V2.8 HUD. | Rejected |
| **B: Full 2D UI + 3D Maquette Visual Polish** | Everything in A **plus** warm sunlit lighting, soft ivory cloud-sea shader, and sandstone cliff/material tuning in `scenes/maquette/`. | Highest holistic fidelity to `#31` and full V2.8 suite; slightly higher testing overhead mitigated by isolating 3D polish in its own phase gated by `perf-baseline.json` and `render_probe.gd`. | **Selected by User** |
| **C: Minimal 3-Screen Patch** | Only Office Interior, R&D Workshop, and Ending Hall of Fame. | Fastest, but leaves Main HUD, Finance, Cockpit, and Market visibly inconsistent. | Rejected |

**Why Approach B works cleanly here:** Separating 2D UI and 3D maquette polish into independent, test-gated phases lets each layer be verified incrementally against `run_all_tests.ps1` and `run_render_probe.ps1`, eliminating compounding risk.

---

## 5. Architecture & Module Design (6 Phases)

### Phase 1: 总部内景重塑 (`scenes/office_interior_view.gd`, ref `#14`)
- **Root-Cause Fix for Dark/Faded Capture (`04_office_interior.png`):**
  - Audit view-switch and `set_overlay_dimmed(false)` behavior between `main.gd` and `office_interior_view.gd`: ensure entering the office view immediately restores `_hq_badge.modulate.a = 1.0` and clears modal scrim cleanly instead of lingering half-dimmed; soften top/bottom edge vignette strips in `OfficeStaticLayer._draw_static_body()` (reduce dark alpha from `0.42–0.46` to subtle `0.22–0.26` warm charcoal framing) so tier-1/2/3 backdrops stay bright and legible.
  - Keep all static backdrop drawing inside `OfficeStaticLayer` so `office_static_draws <= 4` holds.
- **三部门设施升级浮卡 (`_hq_badge`):**
  - Restyle to match `#14`: dark charcoal-pine brass-trimmed header (`{HQ_NAME} · Lv.{tier} · 工位 {used}/{cap}` + compact `← 3D沙盘` button), warm parchment body listing the 3 core departments as crisp horizontal rows:
    1. `研发实验室 Lv.X (+XX%研发速度)` + antique-brass `升级` button
    2. `销售旗舰展厅 Lv.X (+X代理柜位)` + antique-brass `升级` button
    3. `行政管理部 Lv.X (托管上限X款)` + antique-brass `升级` button
  - **[Builder-Check Call — Direct In-Place Upgrade + Row Navigation]:** Emit a new `facility_upgrade_requested(dept: String)` signal from `office_interior_view.gd` wired in `main.gd` to `EstateSim.upgrade_office_facility(state, dept)` (with affordability check, cost shown in button/tooltip, toast feedback, SFX, and full HUD/office refresh; displays `已满级` disabled at max level). Clicking the department title/row body still emits `zone_clicked` (`"lab"` / `"sales"` / `"mgmt"`) to open the full management panel.
  - Preserve live operational status badges (`研发进度%` / `展厅缺货` / `工位·月薪·均忠诚`) and HQ expansion progress bar + `扩建` action in a compact recessed footer strip inside `_hq_badge` so zero operational telemetry is lost.
  - Anchor intelligently: default top-left below HUD (`offset_top = 68`) when `_guide_visible` is false, shifting cleanly to top-right when the onboarding guide card is active so zero overlap occurs in `04_office_interior.png` and `14_office_tier3_penthouse.png`.
- **员工状态气泡与互动浮卡 (`_draw` & `_rebuild_staff_popover`):**
  - Render staff ambient status bubbles in `#14`'s crisp warm-ivory rounded callout style (`COL_SURFACE_RAISED`, `COL_INK_OUTLINE` hairline border, subtle shadow, small pointer tail) and clamp bubble screen rects against viewport edges and `_hq_badge`'s rect so no bubble text clips behind cards.
  - Upgrade `_staff_popover` to `#14`'s clean card: bold header (`{name} · {dept} (Lv.{lv})`), crisp 2-column stat summary (`研发/销售/管理能力`, `状态`, `薪资`, `忠诚度`, `当前任务`), and two clear action buttons: Deep Sage `一对一谈心 / 委派攻坚` and Antique Brass `调整所属部门` (keeping existing interaction callbacks intact).

### Phase 2: 主界面 2D HUD 规整 (`scenes/main.gd`, `scenes/city_map_view.gd`, ref `#31`)
- **Unified Antique-Brass Riveted HUD Frame (Reusable Helper in `ThemeFactory` / `UiWidgets`):**
  - Add a reusable `ThemeFactory.make_brass_hud_panel()` style helper (deep charcoal-pine `COL_HUD_BG` fill, `COL_BRASS_FRAME` 2px border, optional corner brass rivet ornament drawn via lightweight `StyleBoxFlat` + minimal `_draw` hook on HUD frame containers).
- **Top Bar & Bottom Dock Hub Split (`main.gd::_build_top_hud`, `_build_bottom_dock_and_turn_pod`):**
  - **[Builder-Check Call — Preserve 5-Top / 6-Bottom Split for `1366px` Late-Game Fit]:** Keep the 5 primary venue buttons (`地图 / 公司 / 卖场·代理 / 研发中心 / 工厂`) inside the top-right pod (`sw_pill`) and the 6 management panel buttons (`地标房产 / 人才招聘 / 银行信贷 / 商战外交 / 中关村商报 / 总裁看板`) inside the bottom dock (`dock_center`), harmonized into `#31`'s cohesive brass-framed silhouette with crisp vertical brass hairline dividers (`|`). This preserves all late-game unlocked entries within `1366px` with zero horizontal overflow (`23_city_map_2022_future.png`) and keeps `_btn_city` and `_btn_talent`'s exact 3-level parent chains intact for `render_probe.gd::_get_top_hud_bar()` and `_get_bottom_dock_bar()`.
  - Add a compact bottom-left news/milestone ticker pill (`上月...`, auto-hidden when viewport width `< 1260px` or late-game dock requires horizontal room) beside the bottom dock and prominent framed Antique-Brass `下一月` (keep `"下一月"` substring for E2E compatibility, styled with `#31`'s prominent brass frame & arrow) + compact `+3月` companion button.
  - Keep the top-center milestone/goal ribbon styled as an antique-brass beveled banner when active (mutually exclusive / vertically stacked cleanly with `_guide_card` and `_toast_panel` so 0 collisions happen).
- **Map Filter Bar & Right-Side 「全城品牌广宣投放」 Card (`main.gd::_map_filter_bar`, `_map_district_bar`, `_map_ad_popover`, `city_map_view.gd`):**
  - **[Builder-Check Call — Restyle Existing Ownership Filters + Island Jump Bar]:** Keep the existing 4 ownership filters (`all` / `vacant` / `own` / `rival` — `全部街区 / 待拍空地 / 我方据点 / 友商版图`) and island-jump bar (`主岛 / 群岛 / 五道口 / 上地 / 永丰`) in `main.gd` rather than replacing them with role filters; restyle them into `#31`'s warm-parchment pill track (`COL_SURFACE` + `COL_BRASS_FRAME` hairline, active Deep Sage fill). This preserves rival/owned map visibility and `deep_ui_e2e.gd`'s `set_map_filter("own")` contract with zero regressions.
  - **[Builder-Check Call — Compact Open-by-Default Brand Promo Card with Collapse Toggle]:** Upgrade `_map_ad_popover` into a compact (`~248px` wide) `#31`-styled floating card positioned on the right edge (`dark pine header + 收起 toggle`, warm parchment body with clickable tier rows: `未投放 / 街景灯箱 / 电子城巨幕 / 夜航发光飞艇` with active gold highlight + checkmark, bottom capacity badge `门店吞吐充足·无溢出` or overflow alert). Open by default on the city map (with a compact `"广宣"` pill when collapsed by the user), automatically hidden whenever `landmark_drawer_panel` opens or when the viewport is narrow/touch mode. Fold the existing custom-slogan `LineEdit`, `"设标语"`, `"定位广告区"`, and `"单品广宣（去卖场）"` controls into a compact collapsible `"标语与定位 ▾"` expander inside the card footer so zero functionality is lost and the card never collides with the bottom turn pod at `1366×820`.

### Phase 3: 3D 城市沙盘云海与暖阳材质精修 (`scenes/maquette/maquette_terrain.gd`, `maquette_materials.gd`, `maquette_core.gd`, ref `#31`)
- **Warm Sunlit Daylight Atmosphere (`maquette_terrain.gd`):**
  - Tune daytime `Environment` & `DirectionalLight3D` parameters in `_setup_environment_and_camera()` and `apply_atmosphere()`:
    - Shift daytime ambient from cool blue `#B8C8D8` to warm sandstone-mist `#D6D4C8` (energy `0.40–0.44`), warm golden sunlight `#FFECD2` (energy `1.05`), soft cool-sky fill `#C2D4E2` (energy `0.20`), and daytime `tonemap_exposure` `0.82` (keeping `tonemap_white = 6.0` to prevent highlight blowout).
    - Preserve dusk (`u_dusk`) golden-amber and night (`u_night`) moonlight + warm window glow ratios so `02b_city_map_night.png` remains dramatic and balanced.
- **Painterly Volumetric Cloud Sea (`_sky_shader` in `maquette_terrain.gd`):**
  - Refine daytime cloud-sea colors inside the existing 8-step raymarch (keeping `AT_CUBEMAP_PASS` bypass and exact loop count = 8 for zero GPU overhead):
    - Brighten sunlit cloud tops to warm ivory (`vec3(0.99, 0.98, 0.95)`) and soften cloud shadows to airy slate-mist (`vec3(0.68, 0.74, 0.80)`) with gentle horizon haze blending (`day_hor = vec3(0.84, 0.88, 0.89)`), removing the harsh dark-blue abyss drop-off under daytime islands so the 4 islands float naturally over `#31`'s soft sea of clouds.
- **Island Cliff, Foliage & Architectural Warmth (`maquette_terrain.gd`, `maquette_materials.gd`):**
  - Warm up island cliff rock and bevel plinth materials from cold concrete grey (`#47494C`, `#54524E`) to warm architectural sandstone/earth (`#7B6E60`, `#695E52`, plinth rim `#4E4A44`) so island undersides read like `#31`'s handcrafted diorama model.
  - Gently enrich canal turquoise-sage water reflectance, brick warmth, and tree foliage vibrancy in `_init_materials()` without increasing draw calls or MultiMesh batches.
  - Ensure airship banner & warm hull highlight read clearly when brand airship promo is active.

### Phase 4: 四大高差距经营大屏结构重构 (ref `#04`, `#05`, `#11`, `#15`)

#### 4A. 研发与智造中心立项工坊 (`ui/panels/research_setup_view.gd`, ref `#04`)
- Restructure setup workspace into `#04`'s balanced 2-column split (collapsing to 1 column when `ThemeFactory.responsive_grid_columns(vp_w, 2) == 1`):
  - **Left Column (`赛道选择与规格打磨`):** Dark charcoal-pine header bar (`UiWidgets.make_dark_pine_header_bar`), scrollable/wrapping category pill selector, prominent `#214768` Blueprint Radar chart (`>= 185px` tall with clear crisp blueprint grid & dimension labels — upgrading visual presentation while preserving the exact gameplay weighting sliders beneath it), product name input, and preset route/quality badges.
  - **Right Column (`研发团队与立项测算`):** Dark charcoal-pine header bar, **4-slot lab team portrait strip** displaying up to 4 lab staff with square portraits (`ThemeFactory.get_staff_portrait_tex`), role/tech badges, and active-lead gold border (clicking switches lead or opens hire shortcut if empty), followed by a crisp 3-column recessed metric bay (`预计成品品质` / `总研发预算` / `建议公允售价`), compact budget-tier & R&D-route selectors, and a prominent full-width Deep Sage CTA button (`立项启动研发` / budget tag) + secondary `换主程/代工` controls.
  - Keep active in-progress project pods clean and readable in a compact strip above/below without squeezing the radar chart.

#### 4B. 金融与资本中心 (`ui/panels/finance_panel.gd` + optional helper `ui/panels/finance_stocks_view.gd`, ref `#05`)
- Extract `render_stocks` + `StockSparkChart` into a dedicated helper (`ui/panels/finance_stocks_view.gd`) if needed so `finance_panel.gd` stays well under the 1000-line guard (and `finance_panel.gd` keeps its exact public `render_stocks` / `render_factory` entrypoints delegating cleanly).
- **Top KPI Row:** 4 crisp `UiWidgets.make_kpi_tile` cards (`公司可用现金` / `持仓总市值` / `持仓浮动盈亏` / `银行最高可贷额度`) with left semantic spine bars.
- **2-Column Main Body:**
  - **Left Column (`中关村证券交易所 · 实时行情与交易`):** Filter pills (`全部 / 硬件 / 软件 / 芯片通信 / 已持仓`), clean warm-parchment stock list rows (replacing heavy dark-bar rows; active selected stock highlighted with warm gold tint), followed by a upgraded **`StockSparkChart`** rendered on `#FAF7F0` warm-white gridded drafting paper with subtle horizontal/vertical gridlines, Y-axis price ticks, red-up/green-down line + translucent area wash, and clean trade action buttons (`买入` / `卖出半仓` / `清仓`).
  - **Right Column (`本公司市值管理 · IPO`):** Dedicated brass-accented parchment card showing live company IPO state (if listed: `当前股价 / 总市值 / 市场信心评级`, plus big Deep Sage/Brass buttons for `发起股份回购` and `派发年度股东分红`; if pre-IPO: clear IPO progress checklist + `申请敲钟上市` CTA). Place the existing compact **双轨现金流与银行授信** summary strip cleanly inside the credit tab or compact collapsible footer so all banking actions (borrow/repay/credit line) remain one click away.

#### 4C. 总裁驾驶舱 (`ui/panels/report_panel.gd`, ref `#11`)
- **Top Hero KPI Row:** 3–4 crisp KPI tiles (`企业净资产 · 全村第N名`, `上月营业净利`, `当前终局预估评级 · XX/104分`, `债务与峰会奖杯`).
- **Visual 4-Era Timeline Strip + 2-Column Overview Body:**
  - **Left Column:** Add `#11`'s horizontal 4-era visual stepper (`80s PC启蒙` → `90s 互联网浪潮` → `00s 移动互联` → `10s-20s AI信创`) with completed/active/locked markers, directly above the **双路径年代主线目标卡** (Path A / Path B progress badges + reward claim CTA + sub-milestone progress bars).
  - **Right Column:** Clean **近 12 个月营收与双轨成本/净现金流柱线图** on warm gridded parchment, paired directly below with **中关村净资产排行 Top 5** highlighting the player's company row in soft gold.
  - Keep existing deep-dive tabs (`财务现金流与企业年史` / `分年代阶段目标链`) and `查看终局殿堂` button fully functional.

#### 4D. 终局 104 分制成就殿堂 (`ui/panels/settings_saves_panel.gd` + `core/progression_sim.gd`, ref `#15`)
- **Data Exposure (`core/progression_sim.gd`):**
  - In `evaluate_final_score()`, add a backward-compatible `"breakdown"` array of 6 dictionaries (`{ "id", "title", "subtitle", "score", "max" }`) populated from the exact 6 already-computed components:
    1. `净资产绝对值+排名` (`nw_absolute + nw_rank` / `34`)
    2. `时代里程碑` (`milestone_pts` / `26`)
    3. `自研实业与精品` (`own_score` / `18`)
    4. `敲钟上市IPO` (`ipo_pts` / `8`)
    5. `企业声望` (`rep_pts` / `8`)
    6. `并购与制造生态` (`eco_pts` / `10`)
- **Layout Upgrade (`settings_saves_panel.gd::render_ending`):**
  - Keep the top `GoldenRibbonBanner` (`终局成就殿堂 · 创业 X 年荣光评定`).
  - Upgrade the hero stage card into `#15`'s signature **Left Crest + Right 6-Dimension Breakdown** layout:
    - Left: enlarged `GoldenLaunchCrest` (`SSS级 · XX / 104分`, rank title, company/archetype/script/hardcore badges).
    - Right: 6 crisp horizontal progress rows (`title`, `subtitle`, brass/sage fill bar, `score/max` and `pct%`), followed by the concise epilogue line.
  - Retain the 4 KPI tiles, 2-column milestone grid, chronicle highlight card, and bottom action row (`EndingActions` with `返回中关村继续经营` / `开启2026+无尽经营模式` / `查看名人堂荣耀榜` / `开启新一局中关村传奇`).

### Phase 5: 中度差距面板瘦身与细节修补 (ref `#01`, `#02`, `#06`, `#21`)
- **卖场与渠道中心 (`market_panel.gd`, `market_sourcing_view.gd`, `market_shelf_view.gd`, ref `#01/#02`):**
  - Consolidate the currently stacked double summary bars above the segmented tabs into one streamlined top status strip (`总吞吐 · 代理柜位点阵 · 季节/热销提示 · 扩建展厅/地图快捷入口`), recovering ~45–60px of vertical breathing room for the 2-column card grid.
  - In `market_sourcing_view.gd`: simplify the filter/sort strip to a single compact bar matching `#01`, keeping product pedestals (`ProductPedestal`), 3-column metric bays (`单台毛利 / 预估月利 / 预计回本`), and clean CTA buttons prominent.
  - In `market_shelf_view.gd`: tighten top summary & bulk-action bar (`一键补齐低库存 / 批量建议定价 / 智能托管`), keep card padding generous, and stay strictly `<= 960` lines (extracting a small helper if needed).
- **海淀人才中心 (`talent_panel.gd`, ref `#06`):**
  - Slim down the stacked top summary cards into a compact single-row KPI + facility upgrade strip so the 2-column team grid starts higher in the viewport.
  - Style staff cards cleanly after `#06`: crisp square portrait on left, name + role badge + inline 3-stat row (`技术 / 商业 / 管理`), recessed 3-column metric bay (`当前月薪 / 忠诚度 / 工龄`), and clean bottom action bar (`加薪稳忠` green / `岗位调配·谈心` neutral / two-step `ConfirmActionButton` `解雇` red).
- **友商外交与全角色对话弹窗名牌修复 (`ui/ui_widgets.gd::make_framed_npc_card`, `interaction_panel.gd`, ref `#13/#21`):**
  - Fix the global caption truncation in `UiWidgets.make_framed_npc_card()` affecting all 3 character dialogs (`18_npc_dialogue_event.png`, `19_staff_chat_interaction.png`, `20_rival_ceo_diplomacy.png` — e.g., `"E牌销冠·渠道奇兵"`, `"开发实验室·许胜和"`, `"技公司·段总（董"`): widen/wrap caption labels cleanly (`autowrap_mode = AUTOWRAP_WORD_SMART`, concise formatting, zero left/right edge clipping).
- **商战战略并购子页升级 (`ui/panels/rivalry_panel.gd::_render_ma_tab`, ref `#07`):**
  - Upgrade M&A from flat rows to `#07`'s 2-column friendly (Deep Sage) vs high-risk hostile (Cinnabar soft wash) cards featuring relationship gauge, `UiWidgets.make_metric_triplet_bay` (`友商估值 / 收购总报价 / 并购收益`), cash-safety/warning pill, and two-step `ConfirmActionButton` for high-risk buyouts while keeping all-cash and IPO-leveraged buyout actions intact.
- **开场四十年历史长卷与地产/名人堂微调 (`scenes/intro_scroll_overlay.gd`, `estate_panel.gd`, `hall_of_fame_panel.gd`, ref `#16/#19/#23`):**
  - Restyle `intro_scroll_overlay.gd` header/footer bars from heavy dark charcoal into `#16`'s warm parchment scroll framing (`#F5F1E8` + antique brass border + 4-stage `1984 → 1994 → 2005 → 2022` era timeline + `#CFA052` brass CTA) while keeping skip/enter controls intact.
  - Lightly polish `estate_panel.gd` card metric bays (`MetricTripletBay`) and `hall_of_fame_panel.gd` achievement medal frames toward `#19`/`#23`.

### Phase 6: 全链路回归验证与视觉对比更新
1. `python tools/validate_data.py` — 0 data errors.
2. `python tools/check_ui_tokens.py` — 0 raw hex literals, font floors respected, all panel/entrypoint line budgets satisfied.
3. `powershell -File godot_v2/run_all_tests.ps1` — all 8 suites pass (`run_tests`, `deep_qa_suite`, `ui_smoke_test`, `deep_ui_e2e`, `audio_suite`, `stage2_anim_test`, `stage3_sim_test`, `compile_shaders`), 0 ObjectDB leaks, `>= 1877` assertions.
4. `powershell -File godot_v2/run_render_probe.ps1 -ShotDir artifacts/design_full_pass_final` (plus fresh market shots if needed) — 23 OpenGL screenshots captured, `[PERF_GATE_OK]`, `[LAYOUT_OK]`, `0` layout violations, `office_static_draws <= 4`, `3d_multimesh_batches <= 80`.
5. Run `python artifacts/build_ui_comparison.py` and visually inspect `artifacts/comparison_01..04.jpg` plus `02b_city_map_night.png`, `04_office_interior.png`, `14_office_tier3_penthouse.png`, `20_rival_ceo_diplomacy.png` to confirm every screen meets V2.8 quality.

---

## 6. What Is Left to the Builder

- Exact pixel padding, border widths, and corner radii chosen within the V2.8 4-tier geometry table (`14px` shell / `10px` container / `7–8px` control / `6px` tag).
- Internal helper decomposition and file naming when splitting large panels (e.g., `finance_stocks_view.gd`, `market_shelf_helpers.gd`) to maintain `check_ui_tokens.py` budgets cleanly.
- Fine-tuning exact lighting/cloud shader numeric constants in `maquette_terrain.gd` and `maquette_materials.gd` after inspecting `02_city_map.png` and `02b_city_map_night.png` renders.
- Choosing exact StyleBox caching patterns and signal wiring inside each panel.
