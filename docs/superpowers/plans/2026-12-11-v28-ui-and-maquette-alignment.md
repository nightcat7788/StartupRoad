# 《创业之路》Design System V2.8 全界面与 3D 沙盘视觉对齐 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Align all remaining high-gap and medium-gap 2D UI screens (`#14`, `#31`, `#04`, `#05`, `#11`, `#15`, `#01`, `#02`, `#06`, `#21`) and the 3D city maquette atmosphere (`#31`) with Design System V2.8 while preserving 100% of gameplay mechanics, automated test contracts, and OpenGL 3.3 performance budgets.

**Architecture:** Changes are decoupled into 9 incremental tasks: shared HUD/score foundation helpers → Office Interior (`office_interior_view.gd`) → Main 2D HUD & Brand Promo card (`main.gd` / `city_map_view.gd`) → 3D Maquette lighting/cloud-sea/materials (`scenes/maquette/`) → the 4 core management panels (`research_setup_view.gd`, `finance_stocks_view.gd` + `finance_panel.gd`, `report_panel.gd`, `settings_saves_panel.gd`) → medium-gap header slimming & diplomacy clipping fix (`market_*`, `talent_panel.gd`, `interaction_panel.gd`) → full 8-suite test + 23-screen OpenGL render probe + comparison board verification. Because this workspace is not a git repository, each task closes with automated verification gates instead of git commits.

**Tech Stack:** Godot 4.3 (`gl_compatibility` / OpenGL 3.3), GDScript, GLSL sky shader, Python 3 (`tools/validate_data.py`, `tools/check_ui_tokens.py`, `artifacts/build_ui_comparison.py`), PowerShell (`godot_v2/run_all_tests.ps1`, `godot_v2/run_render_probe.ps1`).

**Spec:** `docs/superpowers/specs/2026-12-11-v28-ui-and-maquette-alignment-design.md`

## Global Constraints

- Zero raw `Color("#...")` literals in `godot_v2/ui/panels/**`, `godot_v2/ui/game_panels.gd`, and `godot_v2/ui/v2_panels.gd` (`python tools/check_ui_tokens.py` must pass).
- No font size `< 11` in `ui/panels/**`; readable prose floor is `12px` (`ThemeFactory.FONT_META`).
- File line budgets enforced by `tools/check_ui_tokens.py`: every script under `ui/panels/` `<= 1000` lines; `scenes/city_3d_maquette.gd <= 450`, `ui/panels/market_panel.gd <= 250`, `ui/game_panels.gd <= 1050`, `ui/v2_panels.gd <= 250`, `ui/panels/research_panel.gd <= 700`.
- Performance & layout budgets enforced by `godot_v2/perf-baseline.json` and `godot_v2/tests/render_probe.gd`: `max_3d_multimesh_batches <= 80`, `max_labels_draws_in_probe <= 32`, `max_office_static_redraws <= 4`, `max_layout_violations == 0` at `1366x820`, `min_automated_assertions >= 1877`.
- Preserve `render_probe.gd` node/field contracts: `_main._btn_city` (3 parents up = top HUD bar), `_main._btn_talent` (3 parents up = bottom dock bar), `_main._guide_card`, `_main._guide_wrap`, `_main._toast_panel`, `_main._panels`.
- Preserve all E2E button/label substrings and shortcuts (`"招入研发"`, `"下一月"`, `"返回中关村继续经营"`, `set_map_filter("own")`, etc.) and Android touch-mode (`ThemeFactory.touch_mode_active`) single-column responsiveness via `ThemeFactory.responsive_grid_columns()` and `ThemeFactory.eff_btn_height()`.
- Zero gameplay controls deleted: any non-mockup playable action must remain accessible via secondary strip, sub-tab, expander, or tooltip.

## Review Focus

1. **Modal-to-Office transition leaving `_hq_badge` or modal scrim half-faded (`04_office_interior.png` regression):** Switching views or closing modals into the Office view must immediately present `_hq_badge` at full opacity (`modulate.a == 1.0`) when no modal is open — pinned in Task 2.
2. **Right-side Brand Promo card colliding with `landmark_drawer_panel`, bottom `turn_pod`, or narrow/touch viewports at `1366x820`:** Opening the landmark drawer or switching to office view / touch mode must immediately hide `_map_ad_popover`, and its bottom edge must clear the bottom turn pod with `0` layout violations — pinned in Task 3.
3. **Late-game 2022 full-unlock bottom dock horizontal overflow (`23_city_map_2022_future.png`):** When all 6 bottom dock panels are unlocked alongside the optional bottom-left ticker and turn pod at `1366x820`, the ticker must yield/hide cleanly so `0` controls clip outside `1366px` — pinned in Task 3.
4. **Pre-IPO (1984–1990) vs Post-IPO (1992+) states in Finance panel & Bankrupt/43-year states in Ending Hall of Fame:** Both pre-market (`not StockSim.is_market_open(state)`) and post-IPO stock/capital views, and both bankrupt/mid-game/43-year 104-point breakdowns, must render without null-key crashes or negative/overflowing progress bars — pinned in Tasks 1, 6, and 7.
5. **Daytime warm-sunlift overexposing roofs or breaking Night mode (`02b_city_map_night.png`) / `max_3d_multimesh_batches`:** Adjusting `maquette_terrain.gd` and `maquette_materials.gd` must keep night mood dramatic, avoid blown-out white roofs (`tonemap_white = 6.0`), and add `0` extra MultiMesh batches — pinned in Task 4.

---

### Task 1: Shared V2.8 HUD Frame Helper & 104-Point Score Breakdown Data

**Files:**
- Modify: `godot_v2/ui/theme_factory.gd` (add `make_brass_hud_panel` and warm-chart/card tokens if missing)
- Modify: `godot_v2/core/progression_sim.gd:431-565` (add backward-compatible `"breakdown"` array to `evaluate_final_score`)
- Test: `godot_v2/tests/run_tests.gd` (add assertions verifying 6-dimension breakdown sum, max == 104, and bankrupt/normal keys)

**Interfaces:**
- Produces:
  - `ThemeFactory.make_brass_hud_panel(radius: int = 11, pad_x: int = 10, pad_y: int = 5, border_w: int = 2) -> StyleBoxFlat`
  - `ThemeFactory.attach_brass_rivets(panel: Control, accent: Color = COL_BRASS_FRAME_HI) -> void` (lightweight `_draw` corner rivet accent on HUD containers)
  - `ProgressionSim.evaluate_final_score(state: GameState, data: DataLoader)["breakdown"] -> Array[Dictionary]` where each entry has `{"id": String, "title": String, "subtitle": String, "score": int, "max": int}` and the 6 `max` values sum to `ProgressionSim.SCORE_MAX` (`104`).

- [ ] **Step 1: Add failing test for 104-point `breakdown` contract in `godot_v2/tests/run_tests.gd`**

Add a test block next to the existing `evaluate_final_score` assertions in `godot_v2/tests/run_tests.gd` asserting:
- `ev.has("breakdown")` is true and `(ev["breakdown"] as Array).size() == 6`
- Sum of `max` across the 6 entries equals `ProgressionSim.SCORE_MAX` (`104`)
- Sum of `score` across the 6 entries equals `int(ev["raw_score"])` (and for non-bankrupt equals `int(ev["score"])`)
- Every entry has non-empty `"title"`, `"subtitle"`, and `0 <= score <= max`.

- [ ] **Step 2: Run `run_tests.gd` headless to confirm the new test fails**

Run:
```powershell
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 2700 --path "godot_v2" -s res://tests/run_tests.gd
```
Expected: FAIL on missing `"breakdown"` key.

- [ ] **Step 3: Expose `"breakdown"` in `ProgressionSim.evaluate_final_score()` (`godot_v2/core/progression_sim.gd`)**

Store the 6 already-computed dimension integers (`nw_pts = nw_absolute + nw_rank`, `ms_pts = milestone_score(...)`, `own_score`, `ipo_pts`, `rep_pts`, `eco_pts`) into local variables before summing `score`, and attach `"breakdown"` to the returned dictionary with the exact 6 spec labels:
1. `净资产绝对值+排名` (`max: 34`)
2. `时代里程碑` (`max: 26`)
3. `自研实业与精品` (`max: 18`)
4. `敲钟上市IPO` (`max: 8`)
5. `企业声望` (`max: 8`)
6. `并购与制造生态` (`max: 10`)

- [ ] **Step 4: Add `make_brass_hud_panel()` and `attach_brass_rivets()` in `godot_v2/ui/theme_factory.gd`**

Implement both static helpers using existing V2.8 tokens (`COL_HUD_BG`, `COL_BRASS_FRAME`, `COL_BRASS_FRAME_HI`, `COL_SURFACE_RAISED`, `COL_INK_OUTLINE`). Guard `attach_brass_rivets` with a metadata flag (`"brass_rivets_attached"`) so repeated refreshes never duplicate signal connections.

- [ ] **Step 5: Run `run_tests.gd` and `check_ui_tokens.py` to verify PASS**

Run:
```powershell
python tools/check_ui_tokens.py
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 2700 --path "godot_v2" -s res://tests/run_tests.gd
```
Expected: `[PASS]` from `check_ui_tokens.py`, `[SUITE_COMPLETE]` with 0 failures from `run_tests.gd`.

---

### Task 2: Phase 1 — 总部内景重塑 (`scenes/office_interior_view.gd`, `scenes/main.gd`, ref `#14`)

**Files:**
- Modify: `godot_v2/scenes/office_interior_view.gd` (`OfficeStaticLayer._draw_static_body`, `set_overlay_dimmed`, `_build_hq_badge`, `refresh_drawer`, `_rebuild_staff_popover`, ambient bubble drawing & clamping)
- Modify: `godot_v2/scenes/main.gd` (connect `_office_view.facility_upgrade_requested` to new `_on_office_facility_upgrade(dept: String)`, ensure `_switch_main_view("office")` immediately calls `_office_view.set_overlay_dimmed(false, true)`)
- Test: `godot_v2/tests/deep_ui_e2e.gd` (add assertions verifying `_hq_badge.modulate.a >= 0.99` immediately on switching to `"office"` with no modal open, verifying `facility_upgrade_requested` signal upgrades a department facility cleanly, and verifying `office_static_draws <= 4`)

**Interfaces:**
- Consumes: `EstateSim.facility_level(state, dept)`, `EstateSim.facility_upgrade_cost(state, dept, next_lvl)`, `EstateSim.facility_max_level(dept)`, `EstateSim.upgrade_office_facility(state, dept)`, `ThemeFactory.make_brass_hud_panel()`.
- Produces:
  - Signal `OfficeInteriorView.facility_upgrade_requested(dept: String)`
  - Method `OfficeInteriorView.set_overlay_dimmed(on: bool, immediate: bool = false) -> void` (backward-compatible default parameter `immediate = false`).

- [ ] **Step 1: Add failing E2E assertions in `godot_v2/tests/deep_ui_e2e.gd`**

In the office-view section of `deep_ui_e2e.gd`, assert:
- Immediately after `_main.call("_switch_main_view", "office")` with `_panels.visible == false`, `_office_view.get("_hq_badge").modulate.a >= 0.99`.
- `_office_view.has_signal("facility_upgrade_requested")` is true, and emitting `"lab"` when affordable increases `EstateSim.facility_level(state, "lab")` by 1.

- [ ] **Step 2: Run `deep_ui_e2e.gd` to confirm the new assertions fail**

Run:
```powershell
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: FAIL on missing signal / alpha check.

- [ ] **Step 3: Fix overlay dimming & soften backdrop edge vignette in `godot_v2/scenes/office_interior_view.gd`**

- Update `set_overlay_dimmed(on: bool, immediate: bool = false)`: when `immediate` is true (or `on == false` while entering office view), kill `_dim_tween` and snap `_hq_badge.modulate.a` and `_staff_popover.modulate.a` directly to `target_a`.
- In `OfficeStaticLayer._draw_static_body()`, soften top/bottom edge vignette alpha from `0.42–0.46` to subtle warm charcoal `0.20–0.24` so Tier 1/2/3 office interiors render warm and bright while preserving `OfficeStaticLayer` caching (`office_static_draws <= 4`).

- [ ] **Step 4: Rebuild `_hq_badge` as `#14` 3-Department Facility Upgrade Card & wire `facility_upgrade_requested`**

- Add `signal facility_upgrade_requested(dept: String)`.
- Restyle `_hq_badge` with dark pine brass header (`{HQ_NAME} · Lv.{tier} · 工位 {used}/{cap}` + `← 3D沙盘` button + `扩建` button) and 3 horizontal department rows:
  1. `研发实验室 Lv.X (+XX%研发速度)` + antique-brass `升级` button (`facility_upgrade_requested.emit("lab")`)
  2. `销售旗舰展厅 Lv.X (+X代理柜位)` + antique-brass `升级` button (`facility_upgrade_requested.emit("sales")`)
  3. `行政管理部 Lv.X (托管上限X款)` + antique-brass `升级` button (`facility_upgrade_requested.emit("mgmt")`)
- Clicking each department label button still emits `zone_clicked` (`"lab"` / `"sales"` / `"mgmt"`).
- Keep the HQ upgrade progress bar + live operational status strip (`研发进度 / 展厅缺货 / 月薪·均忠诚`) in a compact recessed footer bay inside `_hq_badge`.
- Anchor `_hq_badge` top-left (`offset_left = 14`, `offset_top = 68`) when `not _guide_visible`, and automatically move it to top-right (`anchor_left = 1.0`, `offset_left = -342`) when `_guide_visible` is true so zero overlap happens with `_guide_card`.
- In `scenes/main.gd`, connect `_office_view.facility_upgrade_requested` to `_on_office_facility_upgrade(dept: String)` which calls `EstateSim.upgrade_office_facility(state, dept)`, plays `"unlock"` SFX, shows toast feedback, and calls `_refresh_all()`. In `_switch_main_view("office")`, call `_office_view.set_overlay_dimmed(_panels.visible and not is_lm_drawer, true)`.

- [ ] **Step 5: Upgrade staff status bubbles (with viewport + `_hq_badge` clamping) & `#14` staff interaction popover**

- In `office_interior_view.gd::_draw()`, draw ambient/staff speech bubbles in crisp warm-ivory (`COL_SURFACE_RAISED`, `COL_INK_OUTLINE` hairline border, soft warm shadow, pointer triangle) and clamp every bubble rect inside `[16..size.x - 16, 68..size.y - 96]` and away from `_hq_badge.get_rect()` so text never clips behind cards.
- In `_rebuild_staff_popover()`, apply `#14`'s clean card hierarchy: bold `{name} · {dept} (Lv.{lv})` header, 2-column stat summary (`能力 / 状态 / 薪资 / 满意度 / 当前任务`), Deep Sage `一对一谈心 / 委派攻坚` button, and Antique Brass `调整所属部门` button.

- [ ] **Step 6: Verify `deep_ui_e2e.gd` and `ui_smoke_test.gd` PASS**

Run:
```powershell
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/ui_smoke_test.gd
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: `[SUITE_COMPLETE]` on both with 0 failures and 0 ObjectDB leaks.

---

### Task 3: Phase 2 — 主界面 2D HUD 规整与右侧「全城品牌广宣投放」浮卡 (`scenes/main.gd`, `scenes/city_map_view.gd`, ref `#31`)

**Files:**
- Modify: `godot_v2/scenes/main.gd` (`_build_top_hud`, `_map_filter_bar`, `_map_district_bar`, `_map_ad_popover`, `_build_bottom_dock_and_turn_pod`, `_refresh_map_filter_bar`, `_toggle_map_ad_popover`, `_refresh_all`, `_apply_safe_area`)
- Modify: `godot_v2/scenes/city_map_view.gd` (ensure HUD occluder rects sync cleanly with `_map_ad_popover` visibility)
- Test: `godot_v2/tests/deep_ui_e2e.gd` (add assertions checking default-open Brand Promo card visibility on city map, auto-hide when landmark drawer opens, collapse/reopen toggle, and late-game 6-button bottom dock layout bounds at `1366x820`)

**Interfaces:**
- Consumes: `ThemeFactory.make_brass_hud_panel()`, `ThemeFactory.attach_brass_rivets()`.
- Produces:
  - Preserved `_main._btn_city` (3 parents up = top HUD bar) and `_main._btn_talent` (3 parents up = bottom dock bar) hierarchy for `render_probe.gd`.
  - `_main._map_ad_user_collapsed: bool` state distinguishing manual user collapse from automatic drawer/view hiding.

- [ ] **Step 1: Add failing E2E assertions in `godot_v2/tests/deep_ui_e2e.gd`**

Assert:
- On desktop city map with no modal/drawer open, `_main.get("_map_ad_popover").visible` is true and its rect stays within viewport bounds above the bottom turn pod.
- Opening `"landmark"` drawer immediately sets `_main.get("_map_ad_popover").visible == false`; closing the drawer restores it (unless user collapsed it).
- `set_map_filter("own")` still succeeds cleanly.

- [ ] **Step 2: Run `deep_ui_e2e.gd` to confirm failure**

Run:
```powershell
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: FAIL because `_map_ad_popover` currently defaults to `visible = false`.

- [ ] **Step 3: Harmonize Top HUD & Bottom Dock with `#31` brass-riveted styling in `godot_v2/scenes/main.gd`**

- Apply `ThemeFactory.make_brass_hud_panel()` and `ThemeFactory.attach_brass_rivets()` across the top HUD pods (`brand/date`, `cash/reputation/capacity`, `sw_pill` 5-venue switcher + settings) and bottom dock (`dock_center` 6 management panels + antique-brass framed `下一月` / `+3月` turn pod) with subtle brass hairline dividers (`|`).
- Keep the exact 5-top / 6-bottom hub split and exact 3-parent chain from `_btn_city` and `_btn_talent` so `render_probe.gd` checks the true top/bottom bars with 0 violations.
- Add a compact bottom-left ticker pill (`_bottom_ticker_pill`, displaying latest monthly sales/event highlight like `"上月..."`) that automatically hides whenever `viewport_w < 1260` or `dock_center` + `turn_pod` + ticker width would exceed `viewport_w - 36` (protecting `23_city_map_2022_future.png` from overflow).

- [ ] **Step 4: Restyle Map Filter / Island Pills & Rebuild Compact `#31` 「全城品牌广宣投放」 Card**

- Restyle `_map_filter_bar` (`全部街区 / 待拍空地 / 我方据点 / 友商版图`) and `_map_district_bar` (`主岛 / 群岛 / 五道口 / 上地 / 永丰`) into `#31`'s warm parchment pill tracks (`COL_SURFACE` + `COL_BRASS_FRAME` hairline, active Deep Sage fill).
- Rebuild `_map_ad_popover` into a compact `248px`-wide `#31` floating card anchored right (`offset_left = -262`, `offset_right = -14`, positioned cleanly below `_map_district_bar` and well above the bottom turn pod):
  - Dark charcoal-pine header bar (`全城品牌广宣投放` + compact `收起` button setting `_map_ad_user_collapsed = true`).
  - Warm parchment body with 4 clean selectable tier cards (`未投放`, `街景灯箱`, `电子城巨幕`, `夜航发光飞艇` — active tier highlighted in warm gold fill + `✓`).
  - Bottom capacity status badge (`门店吞吐充足·无溢出` in sage green or `客流溢出 XX%` in cinnabar).
  - Compact collapsible `"标语与定位 ▾"` footer row revealing the existing custom-slogan `LineEdit`, `"设标语"`, `"定位广告区"`, and `"单品广宣（去卖场）"` controls when expanded (collapsed by default so card height stays `~270px`).
- Update `_refresh_map_filter_bar()` and `_toggle_map_ad_popover()`: show `_map_ad_popover` by default on desktop city map when no modal/landmark drawer is open and `not _map_ad_user_collapsed` and `not ThemeFactory.touch_mode_active`; show compact `"广宣 ▾"` reopen pill only when `_map_ad_user_collapsed` or touch mode. Keep `_city_view.set_hud_occluder_controls(...)` synced.

- [ ] **Step 5: Verify `deep_ui_e2e.gd` and `ui_smoke_test.gd` PASS**

Run:
```powershell
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 2700 --path "godot_v2" -s res://tests/ui_smoke_test.gd
```
Expected: `[SUITE_COMPLETE]` on both with 0 failures.

---

### Task 4: Phase 3 — 3D 城市沙盘云海与暖阳材质精修 (`scenes/maquette/`, ref `#31`)

**Files:**
- Modify: `godot_v2/scenes/maquette/maquette_terrain.gd` (`_setup_environment_and_camera`, `apply_atmosphere`, `_build_static_island_and_canal`, `_build_expansion_islands_and_cloud_bridges`)
- Modify: `godot_v2/scenes/maquette/maquette_materials.gd` (`_init_materials` — sandstone cliff/plinth warmth, warm brick/foliage/canal tones)
- Test: `godot_v2/tests/compile_shaders.gd` + `godot_v2/run_render_probe.ps1` (verify shader compilation, `3d_multimesh_batches <= 80`, `[PERF_GATE_OK]`, and visually inspect daytime `02_city_map.png` + night `02b_city_map_night.png`)

**Interfaces:**
- Consumes: Existing `maquette_terrain.gd` sky shader (`_sky_shader`) and `maquette_materials.gd` PBR material cache.
- Produces: Tuned daytime/dusk/night atmosphere & diorama material palette with **0** new MultiMesh batches and **0** extra raymarch steps (remains 8 steps with `!AT_CUBEMAP_PASS`).

- [ ] **Step 1: Refine `_sky_shader` daytime cloud-sea & horizon mist in `godot_v2/scenes/maquette/maquette_terrain.gd`**

- Keep the exact 8-step loop and `!AT_CUBEMAP_PASS` bypass.
- Shift daytime horizon & sky to `#31`'s warm sunlit tone (`day_hor = vec3(0.84, 0.88, 0.89)`, `day_zen = vec3(0.32, 0.56, 0.78)`).
- Soften daytime under-island abyss (`mix(vec3(0.74, 0.80, 0.85), vec3(0.06, 0.08, 0.13), u_night)`) and warm up sunlit cloud-sea colors (`cl_lt` warm ivory `vec3(0.99, 0.98, 0.95)`, `cl_sh` airy mist `vec3(0.66, 0.73, 0.80)`) with slightly fuller daytime density (`0.54` step blend) so the 4 islands float over a soft painterly cloud sea while dusk/night cloud curves remain unchanged.

- [ ] **Step 2: Tune warm sunlit daylight lighting & island cliff warmth in `maquette_terrain.gd` and `maquette_materials.gd`**

- In `_setup_environment_and_camera()` and `apply_atmosphere()`:
  - Shift daytime ambient color from `#B8C8D8` to warm mist `#D6D4C8` (energy `0.42` daytime → `0.32` night), daytime `tonemap_exposure` `0.82` → `0.94` night (keeping `tonemap_white = 6.0`), daytime sun `#FFECD2` (energy `1.04`), fill `#C2D4E2` (energy `0.20`).
  - Keep night moonlight, emissive multipliers, and glow thresholds balanced so `02b_city_map_night.png` preserves crisp warm window glow without washing out.
- In `_build_static_island_and_canal()` and `_build_expansion_islands_and_cloud_bridges()`, replace cold concrete cliff colors (`#54524E`, `#393E44`, `#47494C`) with warm handcrafted sandstone/earth tones (`#7A6E60`, `#4E4A44`, `#685D51`).
- In `maquette_materials.gd::_init_materials()`, warm up concrete/sidewalk parchment tint and moss-green canopy richness subtly without adding materials or batches.

- [ ] **Step 3: Run `compile_shaders.gd` and `run_render_probe.ps1` to verify shader validity & 3D perf budget**

Run:
```powershell
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 2700 --path "godot_v2" -s res://tests/compile_shaders.gd
powershell -ExecutionPolicy Bypass -File godot_v2/run_render_probe.ps1 -ShotDir artifacts/v28_midcheck
```
Expected: `[SUITE_COMPLETE]` from `compile_shaders.gd`; `[PASS] render_probe` with `[PERF_GATE_OK]` and `[LAYOUT_OK]`. Visually inspect `artifacts/v28_midcheck/02_city_map.png`, `02b_city_map_night.png`, and `04_office_interior.png` via `read` to confirm warm cloud-sea, clean night mood, and bright office interior!

---

### Task 5: Phase 4A — 研发与智造中心立项工坊双栏重构 (`ui/panels/research_setup_view.gd`, ref `#04`)

**Files:**
- Modify: `godot_v2/ui/panels/research_setup_view.gd` (stay `<= 850` lines, 0 raw hex)
- Test: `godot_v2/tests/deep_ui_e2e.gd`, `tools/check_ui_tokens.py`

**Interfaces:**
- Consumes: `UiWidgets.make_dark_pine_header_bar()`, `UiWidgets.make_metric_triplet_bay()`, `ThemeFactory.get_staff_portrait()`, `ThemeFactory.responsive_grid_columns()`, `ThemeFactory.COL_BLUEPRINT_BG`.
- Produces: Preserves exact `ResearchSetupView.render(...) -> LineEdit` signature and existing button/slider callback semantics.

- [ ] **Step 1: Inspect `research_setup_view.gd` lines 101–574 to map all existing controls, callbacks, and blueprint radar class**

Read `godot_v2/ui/panels/research_setup_view.gd` lines 101–574 so zero existing controls (budget tier, route, retire previous toggle, lead swap, guide pulse target, name input) are missed.

- [ ] **Step 2: Restructure `ResearchSetupView.render()` into `#04`'s 2-column split**

- Keep active project pods compact at top when `not state.active_projects.is_empty()`.
- Below, build a responsive 2-column split (`HBoxContainer` when desktop `cols >= 2`, `VBoxContainer` when touch/narrow):
  - **Left column (`赛道选择与规格打磨`):** `UiWidgets.make_dark_pine_header_bar("赛道选择与规格打磨", "blueprint", "%d/%d" % [...])`, wrapping category selector pills, **enlarged `#214768` Blueprint Radar chart** (`custom_minimum_size.y >= 190`, full column width), the 3 dimension weighting sliders directly beneath it, and the product name `LineEdit` + preset badge.
  - **Right column (`研发团队与立项测算`):** `UiWidgets.make_dark_pine_header_bar("研发团队与立项测算", "talent", "研发工位 %d人" % lab_staff.size())`, **4-slot lab team portrait strip** (up to 4 square portrait cards with name, role/tech skill badge, gold highlight on active lead, click to switch lead; empty slots show compact `+ 招研发` shortcut calling `on_goto_hire`), crisp **3-column recessed metric bay** (`预计成品品质` / `总研发预算` / `建议公允售价`), compact budget-tier & route pill selectors + retire-prev checkbox, and prominent full-width Deep Sage CTA button (`立项启动研发`) with `on_guide_pulse` hook preserved.

- [ ] **Step 3: Verify `check_ui_tokens.py`, `ui_smoke_test.gd`, and `deep_ui_e2e.gd` PASS**

Run:
```powershell
python tools/check_ui_tokens.py
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: 0 token/line-budget violations and `[SUITE_COMPLETE]`.

---

### Task 6: Phase 4B — 金融与资本中心行情与 IPO 市值管理双栏重构 (`ui/panels/finance_stocks_view.gd`, `ui/panels/finance_panel.gd`, ref `#05`)

**Files:**
- Create: `godot_v2/ui/panels/finance_stocks_view.gd` (extract `StockSparkChart` + `render_stocks` so both files stay well below the 1000-line guard; 0 raw hex)
- Modify: `godot_v2/ui/panels/finance_panel.gd` (delegate `render_stocks` to `FinanceStocksView.render_stocks` while keeping `render_factory` untouched and public API 100% compatible)
- Test: `godot_v2/tests/deep_ui_e2e.gd`, `tools/check_ui_tokens.py`

**Interfaces:**
- Consumes: `StockSim`, `TurnEngine`, `UiWidgets.make_kpi_tile()`, `UiWidgets.make_dark_pine_header_bar()`, `UiWidgets.make_filter_pill_bar()`, `ThemeFactory.responsive_grid_columns()`.
- Produces:
  - `FinanceStocksView.render_stocks(box: VBoxContainer, state: GameState, data: DataLoader, selected_stock_id: int, on_select: Callable, on_action: Callable) -> void`
  - `FinancePanel.render_stocks(...)` keeps its exact existing signature delegating to `FinanceStocksView`.

- [ ] **Step 1: Read `godot_v2/ui/panels/finance_panel.gd` lines 1–135 and 220–480 to capture all stock/IPO/credit/buyback/dividend actions**

Confirm every action callback (`StockSim.buy_stock`, `sell_stock`, `take_bank_loan`, `trigger_ipo`, `buyback`, `dividend`, `TurnEngine.repay_debt`) and any filter/selection state.

- [ ] **Step 2: Create `godot_v2/ui/panels/finance_stocks_view.gd` implementing `#05` layout**

- Preserve pre-market (`not StockSim.is_market_open(state)`) clean 4-KPI + credit/loan + historical preview layout.
- For market-open state (`StockSim.is_market_open(state)`):
  - **Top 4 Hero KPI Tiles:** `公司可用现金`, `持仓总市值`, `持仓浮动盈亏`, `银行最高可贷额度`.
  - **2-Column Main Split** (responsive 1-col in touch/narrow):
    - **Left Column (`中关村证券交易所 · 实时行情与交易`):** Filter pills (`全部 / 电子硬件 / 软件 / 通信AI / 已持仓`), clean warm-parchment stock list rows (`COL_SURFACE_RAISED` / `COL_SURFACE_WARM`, selected row tinted `COL_AMBER_SOFT` with `COL_GOLD` left bar; red-up `COL_STOCK_UP` / green-down `COL_STOCK_DOWN` badges — replacing dark heavy bar rows), upgraded **`StockSparkChart`** rendered on `#FAF7F0` (`COL_SURFACE_RAISED`) warm gridded drafting paper with subtle horizontal/vertical gridlines, Y-axis price ticks, price line + translucent wash, and crisp trade action row (`买入` / `卖出半仓` / `清仓`).
    - **Right Column (`本公司市值管理`):** Dedicated brass-framed parchment card showing live IPO status:
      - If listed (`state.ipo_completed`): `当前股价 / 总市值 / 市场信心评级` 3-column bay + prominent Deep Sage/Brass buttons for **发起股份回购** and **派发年度股东分红** + shareholder structure summary.
      - If pre-IPO: IPO eligibility checklist + prominent antique-brass **申请敲钟上市** CTA.
    - Directly below the IPO card in the right column (or as a compact collapsible strip): concise **银行授信与双轨现金流** card with loan/repay buttons so banking stays 1 click away.
- Zero raw `Color("#...")` literals; every color uses `ThemeFactory.*` constants.

- [ ] **Step 3: Delegate `FinancePanel.render_stocks()` to `FinanceStocksView.render_stocks()`**

Update `godot_v2/ui/panels/finance_panel.gd` to delegate `render_stocks`, removing the duplicated `StockSparkChart` / stock code so `finance_panel.gd` drops from 824 lines to ~370 lines and `finance_stocks_view.gd` stays ~480 lines.

- [ ] **Step 4: Verify `check_ui_tokens.py`, `ui_smoke_test.gd`, and `deep_ui_e2e.gd` PASS**

Run:
```powershell
python tools/check_ui_tokens.py
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: 0 token/line violations and `[SUITE_COMPLETE]`.

---

### Task 7: Phase 4C & 4D — 总裁驾驶舱四年代进度轴 & 终局 104 分制成就殿堂 (`report_panel.gd`, `settings_saves_panel.gd`, ref `#11`, `#15`)

**Files:**
- Modify: `godot_v2/ui/panels/report_panel.gd` (add 4-era visual stepper + dual-column overview with 12-month chart & Top-5 wealth ranking; stay `<= 850` lines)
- Modify: `godot_v2/ui/panels/settings_saves_panel.gd:523-657` (upgrade `render_ending` with Left Golden Laurel Crest + Right 6-dimension 104-point progress-bar breakdown consuming Task 1's `ev["breakdown"]`; stay `<= 800` lines)
- Test: `godot_v2/tests/deep_ui_e2e.gd`, `tools/check_ui_tokens.py`

**Interfaces:**
- Consumes: `ProgressionSim.evaluate_final_score(state, data)["breakdown"]` (from Task 1), `QuestSim.all_eras_report(state, data)`, `RivalAiSim.company_rankings(state, data)`, `UiWidgets.GoldenLaunchCrest`.
- Produces: Preserves `ReportPanel.render(...)` and `SettingsSavesPanel.render_ending(...)` signatures and all existing buttons (`"查看目标链"`, `"返回中关村继续经营"`, `"开启新一局中关村传奇"`).

- [ ] **Step 1: Read `report_panel.gd` lines 180–527 to map the existing 12-month chart, chronicle, and rankings widgets**

Inspect how the existing 12-month cashflow chart and rankings are rendered so we reuse and elevate them cleanly into `#11`'s 2-column dashboard.

- [ ] **Step 2: Upgrade `ReportPanel` (`godot_v2/ui/panels/report_panel.gd`, ref `#11`)**

- Upgrade top hero KPI row to surface `企业净资产 (全村第N名)`, `上月营业净利`, `当前终局预估评级 (Grade · score/104分)`, and `剩余负债 / 峰会奖杯`.
- In `_render_financial_overview_tab()`, present `#11`'s 2-column executive cockpit (responsive 1-column on narrow/touch):
  - **Left Column:** Build a clean **4-Era Horizontal Stepper** (`80s PC启蒙` → `90s 互联网浪潮` → `00s 移动互联` → `10s-20s AI信创`) highlighting completed (sage check), active (antique brass), and upcoming (muted stone) eras, directly above the **当前时代双路径主线目标卡** (Path A / Path B progress + reward claim button + sub-milestone progress bars + `"查看目标链 →"` shortcut).
  - **Right Column:** Render the **近 12 个月营收与净现金流柱线图** on warm gridded parchment, directly above **中关村财富榜 Top 5** (highlighting the player's row in `COL_AMBER_SOFT` with rank badge).
- Keep the existing net-worth breakdown, monthly P&L summary, chronicle highlights, and `查看终局殿堂` button cleanly below.

- [ ] **Step 3: Upgrade `SettingsSavesPanel.render_ending()` (`godot_v2/ui/panels/settings_saves_panel.gd`, ref `#15`)**

- Upgrade the hero `GameStageFrame` into `#15`'s signature 2-column layout (responsive 1-col in touch/narrow):
  - **Left Column:** Enlarged `UiWidgets.GoldenLaunchCrest` (`grade`, `score / 104分`, `rank_title`, `"成就殿堂级荣光"`), company title + archetype/scenario/hardcore/endless badges, and concise epilogue text.
  - **Right Column (`六维 104 分制评定明细`):** Iterate `ev.get("breakdown", [])` and render 6 crisp rows, each with `title`, `subtitle`, a warm recessed `ProgressBar` filled with `COL_GOLD` (if `pct >= 80`) or `COL_PRIMARY`, and right-aligned `"%d/%d  %d%%"` score readout (clamping `0..max` safely for bankrupt/zero-score edge cases).
- Keep the 4 summary KPI tiles, 2-column milestone grid, chronicle highlights, and `EndingActions` buttons intact.

- [ ] **Step 4: Verify `check_ui_tokens.py`, `ui_smoke_test.gd`, and `deep_ui_e2e.gd` PASS**

Run:
```powershell
python tools/check_ui_tokens.py
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: 0 token/line violations and `[SUITE_COMPLETE]`.

---

### Task 8: Phase 5A — 卖场与人才中心顶部瘦身 & 全对话弹窗名牌裁切修复 (`market_*`, `talent_panel.gd`, `ui_widgets.gd`, `interaction_panel.gd`, ref `#01`, `#02`, `#06`, `#13`, `#21`)

**Files:**
- Modify: `godot_v2/ui/panels/market_panel.gd` (stay `<= 250` lines!)
- Modify: `godot_v2/ui/panels/market/market_sourcing_view.gd` (stay `<= 700` lines)
- Modify: `godot_v2/ui/panels/market/market_shelf_view.gd` (stay `<= 960` lines; extract helper if needed)
- Modify: `godot_v2/ui/panels/talent_panel.gd` (stay `<= 550` lines)
- Modify: `godot_v2/ui/ui_widgets.gd` (`make_framed_npc_card` global portrait caption wrap/clipping fix)
- Modify: `godot_v2/ui/panels/interaction_panel.gd:150-165` (concise CEO portrait caption formatting)
- Test: `godot_v2/tests/deep_ui_e2e.gd`, `tools/check_ui_tokens.py`

**Interfaces:**
- Consumes: Existing `UiWidgets.make_segmented_tab_bar`, `make_filter_pill_bar`, `make_metric_triplet_bay`, `make_confirm_action_button`, `make_framed_npc_card`.
- Produces: Preserves every panel entrypoint signature and all market/talent/diplomacy E2E buttons.

- [ ] **Step 1: Slim `MarketPanel` top header & refine Sourcing/Shelf breathing room (`ref #01, #02`)**

- In `godot_v2/ui/panels/market_panel.gd` (strictly `<= 250` lines): tighten the `mall_deck` padding/margins (`6px` vertical, compact badge row) so the segmented tab bar sits higher, recovering ~40–55px vertical space for cards.
- In `market_sourcing_view.gd`: consolidate the sub-tab/filter/sort controls into a clean single-strip layout matching `#01`, keeping product pedestals, 3-column metric bays (`单台毛利 / 预估月利 / 预计回本`), and crisp green/blue CTAs clear.
- In `market_shelf_view.gd`: trim top summary padding and ensure card padding & 3-column shelf metrics stay crisp without exceeding 960 lines.

- [ ] **Step 2: Slim `TalentPanel` header & refine `#06` team cards (`godot_v2/ui/panels/talent_panel.gd`)**

- Compact the top KPI/facility banner into one streamlined strip so the 2-column staff grid starts higher.
- Polish `_build_talent_card()` toward `#06`: crisp square portrait on left, name + role badge + clean inline 3-stat row (`技术 / 商业 / 管理`), recessed 3-column metric bay (`当前月薪 / 忠诚度 / 工龄`), and clean bottom buttons (`加薪稳忠` green / `岗位调配·谈心` neutral / two-step red `解雇`).

- [ ] **Step 3: Fix global portrait caption truncation in `UiWidgets.make_framed_npc_card()` & `interaction_panel.gd` (`ref #13, #21`)**

- Inspect `UiWidgets.make_framed_npc_card()` in `godot_v2/ui/ui_widgets.gd`. Ensure the caption box has sufficient width (`>= 124px`), `autowrap_mode = TextServer.AUTOWRAP_WORD_SMART`, and clean padding so Chinese titles/tags never clip left or right across `18_npc_dialogue_event.png`, `19_staff_chat_interaction.png`, and `20_rival_ceo_diplomacy.png`.
- Format the rival CEO caption cleanly in `interaction_panel.gd` line 155.

- [ ] **Step 4: Verify `check_ui_tokens.py` and `deep_ui_e2e.gd` PASS**

Run:
```powershell
python tools/check_ui_tokens.py
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: 0 token/line-budget violations and `[SUITE_COMPLETE]`.

---

### Task 9: Phase 5B — 商战并购卡片升级、开场历史卷轴与地产/名人堂微调 (`rivalry_panel.gd`, `intro_scroll_overlay.gd`, `estate_panel.gd`, `hall_of_fame_panel.gd`, ref `#07`, `#16`, `#19`, `#23`)

**Files:**
- Modify: `godot_v2/ui/panels/rivalry_panel.gd:311-458` (`_render_ma_tab` upgraded to `#07` 2-col friendly/hostile M&A cards; stay `<= 650` lines)
- Modify: `godot_v2/scenes/intro_scroll_overlay.gd` (restyle framing & 4-stage timeline toward `#16` warm parchment scroll)
- Modify: `godot_v2/ui/panels/estate_panel.gd` (polish card `MetricTripletBay` toward `#19`; stay `<= 320` lines)
- Modify: `godot_v2/ui/panels/hall_of_fame_panel.gd` (polish medal frames & leaderboard rank crests toward `#23`; stay `<= 450` lines)
- Test: `godot_v2/tests/deep_ui_e2e.gd`, `tools/check_ui_tokens.py`

**Interfaces:**
- Consumes: `UiWidgets.make_metric_triplet_bay`, `UiWidgets.make_stage_card`, `UiWidgets.make_confirm_action_button`, `ThemeFactory.*`.
- Produces: Preserves all existing panel signatures and button callbacks.

- [ ] **Step 1: Upgrade `RivalryPanel._render_ma_tab()` to `#07` 2-column friendly/hostile M&A cards**

- Render M&A targets in a responsive 2-column grid (`ThemeFactory.responsive_grid_columns`).
- Friendly/neutral targets use Deep Sage accent (`COL_PRIMARY` / `COL_SURFACE_WARM`); hostile/high-cash-risk targets use Cinnabar accent (`COL_RED` / `COL_SURFACE_DANGER`).
- Include relationship gauge bar, `UiWidgets.make_metric_triplet_bay` (`友商估值` / `收购总报价` / `并购收益`), cash-safety status banner, and two-step `ConfirmActionButton` for high-risk hostile buyouts while preserving both all-cash and IPO-leveraged buyout buttons.

- [ ] **Step 2: Restyle `intro_scroll_overlay.gd` toward `#16` warm parchment scroll & polish `estate_panel.gd` / `hall_of_fame_panel.gd`**

- In `godot_v2/scenes/intro_scroll_overlay.gd`: replace heavy dark-navy top/bottom bars with warm parchment (`COL_SURFACE` / `COL_SURFACE_WARM`) + antique brass hairline trim (`COL_BRASS_FRAME`), 4-stage `1984 → 1994 → 2005 → 2022` connected timeline stepper, and `#CFA052` (`COL_BRAND_GOLD_HI`) primary enter CTA while preserving `Esc` skip and all chapter triggers.
- In `estate_panel.gd`: use `UiWidgets.make_metric_triplet_bay` inside property/vacant cards for crisp `#19` alignment.
- In `hall_of_fame_panel.gd`: enrich achievement card double-frame border contrast and top-3 rank badges (`#1/#2/#3` gold/silver/bronze crests) toward `#23`.

- [ ] **Step 3: Verify `check_ui_tokens.py`, `ui_smoke_test.gd`, and `deep_ui_e2e.gd` PASS**

Run:
```powershell
python tools/check_ui_tokens.py
& ".\.tools\godot\Godot_v4.3-stable_win64_console.exe" --headless --quit-after 3600 --path "godot_v2" -s res://tests/deep_ui_e2e.gd
```
Expected: 0 token/line-budget violations and `[SUITE_COMPLETE]`.

---

### Task 10: Phase 6 — 全链路回归测试、23 屏 OpenGL 探针与视觉对比板终检

**Files:**
- Verify (read/run): `tools/validate_data.py`, `tools/check_ui_tokens.py`, `godot_v2/run_all_tests.ps1`, `godot_v2/run_render_probe.ps1`, `artifacts/build_ui_comparison.py`
- Update outputs: `artifacts/design_full_pass_final/*.png`, `artifacts/comparison_01_hud_and_start.jpg` .. `artifacts/comparison_04_reports_and_events.jpg`

**Interfaces:**
- Consumes: All changes from Tasks 1–8.
- Produces: Fresh verified screenshots, updated comparison boards, and clean test/gate pass evidence.

- [ ] **Step 1: Run data validator, V2.8 UI token guard, and all 8 headless test suites**

Run:
```powershell
powershell -ExecutionPolicy Bypass -File godot_v2/run_all_tests.ps1
```
Expected: `[PASS] validate_data`, `[PASS] check_ui_tokens`, all 8 suites `[PASS]` with `0` ObjectDB leaks, `0` errors, and `>= 1877` total assertions.

- [ ] **Step 2: Run 23-screen OpenGL render probe into `artifacts/design_full_pass_final`**

Run:
```powershell
powershell -ExecutionPolicy Bypass -File godot_v2/run_render_probe.ps1 -ShotDir artifacts/design_full_pass_final
```
Expected: `[PASS] render_probe: 23 screenshots captured, perf-baseline budgets and layout gate satisfied.` (`[PERF_GATE_OK]`, `[LAYOUT_OK]`, `0` layout violations, `office_static_draws <= 4`, `3d_multimesh_batches <= 80`).

- [ ] **Step 3: Regenerate `artifacts/comparison_01..04.jpg` and visually inspect all updated screens**

Note: `artifacts/build_ui_comparison.py` currently points `02_market` at `artifacts/market_ui_aligned/*` while `render_probe.gd` writes fresh market renders to `artifacts/design_full_pass_final/07_market_catalog.png` and `17_shelf_market_share.png`. Either point `02_market` at the fresh `design_full_pass_final` renders (for catalog & shelf) or inspect both directly so no stale market screenshots mask regressions.

Run:
```powershell
python artifacts/build_ui_comparison.py
```
Then visually inspect with `read`:
- `artifacts/comparison_01_hud_and_start.jpg` (3D city map + HUD, wizard, office interior)
- `artifacts/comparison_02_market.jpg` + `artifacts/design_full_pass_final/07_market_catalog.png` + `17_shelf_market_share.png`
- `artifacts/comparison_03_core_panels.jpg` (R&D workshop, talent center, finance stocks/IPO)
- `artifacts/comparison_04_reports_and_events.jpg` (president cockpit, era event, ending 104-pt hall)
- `artifacts/design_full_pass_final/02b_city_map_night.png`, `14_office_tier3_penthouse.png`, `20_rival_ceo_diplomacy.png`, `23_city_map_2022_future.png`.

Fix any visual clipping, alignment flaw, or night-lighting issue found in the inspection and re-run Steps 1–3 until clean.
