# Design System: 《创业之路》（Startup Road）

**Engine & Surface:** Godot 4.3 (`gl_compatibility` / OpenGL 3.3) · Desktop PC Tycoon Simulation  
**Source of Truth:** Adapted from Google Labs `stitch-skills` (`design-md` & `taste-design`) semantic design standards for a 1984–2026 Zhongguancun business & architectural maquette simulation.

---

## 1. Visual Theme & Atmosphere

《创业之路》 adopts an **Architectural Editorial Atelier & Charcoal-Pine Tycoon HUD** aesthetic — calm, tactile, and authoritative, like a hand-crafted urban architectural model resting beside an archival ledger from 1980s–2020s Beijing Zhongguancun.

* **Density (6 / 10 — Balanced Tycoon Cockpit):** Information-rich enough for multi-product inventory, R&D sliders, stock tickers, and real estate management without feeling cramped; breathing room is preserved via consistent card margins and wrapping flow containers.
* **Variance (5 / 10 — Structured Editorial Hierarchy):** Clear asymmetric splits for primary dashboards (e.g., R&D sliders paired with a live 3-axis radar chart; stock ticker list paired with candlestick/cashflow view) paired with disciplined 2-column grids for catalog and portfolio browsing.
* **Motion (6 / 10 — Tactile Spring Feedback):** Crisp, spring-eased hover/press scale micro-interactions (`0.09s–0.11s`), smooth lateral drawer slides (`0.18s`), and gentle modal fade-ins — never sluggish, never flashy.
* **Dual-Surface Harmony:** The 3D miniature city map is framed by translucent **Obsidian-Pine Floating HUD Islands**, while management modals open onto **Warm Architectural Parchment Paper** topped by a deep **Charcoal-Pine & Antique Brass** executive header bar.

---

## 2. Color Palette & Semantic Roles

All colors adhere to a warm, desaturated mineral-and-paper palette (accent saturation strictly disciplined; no pure `#000000` black, no AI purple-neon glows, no cold blue shadows on warm paper).

### A. Paper & Light Modal Surfaces
* **Warm Architectural Parchment** (`#F6F5F0`) — Primary modal canvas background (`COL_BG`, `COL_MODAL_CANVAS`).
* **Ivory Drafting Paper** (`#FAF9F5`) — Elevated card, input, and active tab pill surface (`COL_SURFACE`).
* **Hero Ivory Card** (`#FFFDF8`) — High-emphasis KPI tile fill (`make_kpi_tile`).
* **Stone Sand Wash** (`#EFECE4`) — Secondary toolbars, inset notice strips, and hover states (`COL_SURFACE_ALT`).
* **Muted Linen Track** (`#E7E4DA`) — Segmented tab tracks and disabled control wells (`COL_SURFACE_SOFT`).
* **Warm Hairline Stone** (`#DDD8CC`) — Subtle 1px structural card borders (`COL_CARD_BORDER`).
* **Defined Draftsman Rule** (`#CBC7BC`) — Secondary button outlines and input frames (`COL_BORDER`).

### B. Charcoal-Pine Floating HUD & Headers
* **Obsidian-Pine Glass** (`rgba(26, 32, 30, 0.86)`) — Translucent floating HUD islands over the 3D city (`COL_HUD_BG`).
* **Raised Pine Slate** (`rgba(40, 48, 45, 0.88)`) — Interactive HUD buttons and pill states (`COL_HUD_SURFACE`).
* **Deep Charcoal-Pine** (`#2E3B35`) — Executive modal header bar, primary body ink, and structural navigation buttons (`COL_BRAND_NAVY`, `COL_TEXT`).
* **Muted Olive Ink** (`#4E5A54`) — Secondary copy and metadata (`COL_TEXT_SUB`).
* **Weathered Stone Ink** (`#6D7771`) — Captions, helper text, and muted labels (`COL_MUTED`).
* **Warm Cream Ink** (`#F4F1EA`) — Primary typography on dark HUD and modal headers (`COL_HUD_TEXT`).

### C. Calibrated Semantic Accents (Strictly 4 Functional Roles)
* **Deep Architectural Sage** (`#2F5E4E`, hover `#23493C`, soft wash `#DCE6DA`) — **Primary Workflow Action** (`positive` / `COL_PRIMARY`): restock, confirm production, active tab underlines, progress fills, focus rings.
* **Warm Antique Brass** (`#B57D24`, hover `#9A681A`, highlight `#D9A648`, soft wash `#F9F1DF`) — **High-Impact Commercial CTA & Prestige Accent** (`gold` / `COL_GOLD`): upgrades, flagship launches, tenders, IPO milestones, executive header hairline rules, and active HUD gold underlines.
* **Muted Cinnabar** (`#B44538`, hover `#94362B`, soft wash `#F7E6E3`) — **Risk, Deficit & Destructive Actions** (`danger` / `COL_RED`): stockouts, overflow alerts, debt warnings, cancel/liquidate buttons, and 《中关村商报》 gazette masthead (`#8B1A1E`).
* **Archival Indigo Slate** (`#5C5F8F`, soft wash `#ECECF4`) — **Quiet Editorial Metadata Only** (patent/ecosystem tags; never used for glowing buttons).

### D. Warm-Tinted Elevation Shadows
* **Parchment Micro-Shadow** (`rgba(36, 31, 23, 0.08)` to `0.10`) — Used on all light cards, KPI tiles, and elevated active tab pills. Cold blue/navy shadows (`rgba(15, 25, 51, ...)`) are strictly replaced.
* **Modal & HUD Ambient Shadow** (`rgba(20, 18, 13, 0.40)` to `0.44`) — Deep warm charcoal shadow anchoring floating modals and HUD islands cleanly over the 3D scene.

---

## 3. Typography Rules

* **Font Stack:** Clean CJK Sans-Serif (`Microsoft YaHei UI` → `Microsoft YaHei` → `PingFang SC` → `Noto Sans CJK SC` → `Segoe UI`), medium weight `500` for body and bold weight `700` for headings, badges, buttons, and KPI numerals. Light hinting with grayscale antialiasing for razor-crisp Chinese legibility at 1366×768 and 1080p+.
* **Type Scale & Hierarchy:**
  * **Modal Display Title:** `19px` Bold, Warm Cream (`#F6EEDC`) on Charcoal-Pine header.
  * **KPI Hero Numeral:** `20px` Bold, semantic hue (Sage / Brass / Cinnabar / Charcoal-Pine).
  * **Section Header:** `16px` Bold, Charcoal-Pine (`#2E3B35`), paired with a `3×16px` Antique Brass vertical accent bar.
  * **Card Title:** `15px` Bold, Charcoal-Pine (`#2E3B35`).
  * **Body & Controls:** `13px–14px` Regular/Medium, Charcoal-Pine / Muted Olive Ink.
  * **Metadata Floor:** `12px` minimum for all readable prose and sub-labels (11px reserved strictly for compact uppercase/numeric micro-badges).
* **No Generic Serif in Dashboards:** Serif styling is omitted from operational dashboards; only 《中关村商报》 retains vintage newsprint color warmth (`#F5EFE0`) while keeping clean sans legibility.

---

## 4. Unified Geometry & Component Stylings

A strict **4-tier corner radius scale** eliminates visual clashes (such as sharp 2px squares sitting inside 20px pill bars):

| Tier | Physical Description | Exact Radius | Components |
| :--- | :--- | :---: | :--- |
| **Shell** | Calm Architectural Curve | `14px` (`13px` inner header) | Modal frames, right-side landmark drawer, primary HUD islands |
| **Container** | Softly Rounded Drafting Card | `10px` | Content cards, KPI tiles, status banners, segmented tab tracks |
| **Control** | Crisp Tactile Control | `7px–8px` | Primary/secondary/ghost buttons, active tab pills, modal close button, inputs |
| **Tag** | Precision Editorial Stamp | `6px` | Status badges, trend tags, dimension chips, ESC keycap (`4px`) |

### Component Specifications
* **Buttons (`ThemeFactory.style_role_button` / `style_ghost_button`):** `7px` corners, crisp 1px borders, zero neon outer glows, tactile hover lift and press darken. Primary (`Deep Sage`), High-Impact (`Warm Antique Brass`), Structural (`Charcoal-Pine`), Secondary (`Ivory Paper` with `1px` stone outline), Danger (`Muted Cinnabar`).
* **Segmented Tab Bars (`ThemeFactory.make_tab_track_box` + `style_pill_tab`):** `10px` Muted Linen track (`#E7E4DA`, 1px warm hairline border, `5px/4px` padding). Active tab renders as an elevated **Ivory Drafting Paper pill (`#FAF9F5`, `7px` radius)** with a whisper-soft warm shadow, `2px` Deep Sage bottom indicator, and bold Deep Sage ink.
* **Cards (`UiWidgets.make_card`):** `10px` corners, Ivory Paper fill (`#FAF9F5`), 1px Warm Hairline Stone border (`#DDD8CC`), warm micro-shadow (`4px`), and an optional cleanly inset `2px` semantic top metallic accent bar (inset `10px` from edges to respect corner curvature).
* **KPI Tiles (`UiWidgets.make_kpi_tile`):** `10px` corners, Hero Ivory fill (`#FFFDF8`), 1px Warm Hairline border, warm micro-shadow, `3×13px` semantic vertical accent bar next to the muted label, and a `20px` bold numeral restricted to 4 calibrated hues (no rainbow KPI cards).
* **Status Badges (`UiWidgets.make_badge`):** `6px` corners, `8px×2px` padding, 1px hairline border tinted at `22%` alpha of the foreground ink for crisp print definition. Informational hues normalize to archival parchmentneutral so only profit, alert, and brass prestige badges compete for attention.
* **Modal Header (`GamePanels._set_modal_header`):** Deep Charcoal-Pine (`#2E3B35`) with `13px` top corners, `2px` Antique Brass bottom hairline, `9px`-radius brass-tinted icon badge, and an `8px`-radius dark translucent `✕ ESC` close button that shifts to Muted Cinnabar on hover.

---

## 5. Layout & Responsive Containment Principles

* **Zero Horizontal Overflow Guarantee:** Every scrollable modal and drawer wraps its `ScrollContainer` inside a `clip_contents = true` host and uses `ScrollContainer.SCROLL_MODE_SHOW_NEVER` (never `SCROLL_MODE_DISABLED`, which inflates container width beyond the modal frame).
* **Flow-First Dense Rows:** Any bar holding variable-count badges or `≥ 3` action buttons uses `HFlowContainer` (`h_separation = 6`, `v_separation = 4–6`) so controls wrap gracefully inside both 1366×768 and 1080p viewports.
* **Wrapping Variable Copy:** All dynamic strings (product names, client tenders, market briefs, status summaries) enable `TextServer.AUTOWRAP_WORD_SMART` + `SIZE_EXPAND_FILL`.
* **2-Column Catalog Discipline:** Market shelves, agency catalogs, and R&D portfolios use balanced 2-column grids where every internal badge strip and button toolbar wraps cleanly within `≤ 480px` card width.

---

## 6. Motion & Interaction Philosophy

* **Button Tactile Physics (`UiWidgets.attach_button_juice`):** Smooth cubic hover scale (`1.02–1.03×`, `0.09s`), instant tactile press compression (`0.96×`, canceling stale tweens), and spring-back `TRANS_BACK` release (`0.11s`).
* **Modal & Drawer Choreography:** Center modals fade and scale gently into focus; landmark drawers glide `48px` from the right edge (`0.18s`, `TRANS_CUBIC / EASE_OUT`) while keeping the left 3D city map clear and unblurred.
* **Restrained Focus Cues:** Onboarding highlights use a bounded two-beat sine pulse on the single active target CTA — never persistent blinking or distracting loops.

---

## 7. Anti-Patterns (Explicitly Banned)

* ❌ **No Emojis in UI Controls or Badges:** Never place Unicode emojis (`🔥`, `🔒`, `📍`, `💰`, etc.) inside buttons, badges, or KPI labels — use clean editorial text markers and monochrome SVG icons from `res://assets/ui/`.
* ❌ **No Pure Black (`#000000`) or Harsh Neon Glows:** Always use Charcoal-Pine (`#2E3B35`) / Obsidian-Pine (`#1A201E`) and restrained mineral tones.
* ❌ **No Cold Blue Shadows on Warm Paper:** Every shadow on parchment surfaces must be warm charcoal-olive tinted.
* ❌ **No Mismatched Corner Radii:** Never nest `2px` sharp tabs inside `20px` pill tracks or `3px` harsh close buttons inside `18px` rounded shells.
* ❌ **No Colliding Gold & Green CTA Roles:** High-impact commercial CTAs (`gold`) must read distinctly as Warm Antique Brass (`#B57D24`), separate from standard Deep Sage (`#2F5E4E`) workflow commits.
* ❌ **No Unbounded Single-Row `HBoxContainer` Overflows:** Never pack 4+ badges or 4+ buttons into a non-wrapping `HBoxContainer` inside a modal or 2-column card.

## 7. V2.8 Semantic Token & Modular Panel Architecture

* **Zero Raw Hex in Panels (`tools/check_ui_tokens.py`):** All 18 sub-panels under `res://ui/panels/` as well as `game_panels.gd` and `v2_panels.gd` reference semantic tokens from `ThemeFactory` (`#F5F1E8` warm sandstone `COL_SURFACE`, `#E6E0D3` recessed bay `COL_BAY_BG`, `#34423D` charcoal navy `COL_BRAND_NAVY`, `#3B6E5C` sage self-R&D `COL_PRIMARY`, `#457388` slate-blue agency `COL_AGENCY`, `#B37E2F` matte brass `COL_GOLD`, `#B55246` terracotta danger `COL_RED`) with zero raw `Color("#...")` literals.
* **5-Tier Typography Scale & Touch Big-Button Adaptation:** Standardized on `FONT_HERO (20)` / `FONT_SECTION (16)` / `FONT_CARD_TITLE (14)` / `FONT_BODY (13)` / `FONT_META (12)` with `ThemeFactory.eff_font_size()`, `ThemeFactory.eff_btn_height()`, and `ThemeFactory.responsive_grid_columns()` across all management modals.
* **Standardized V2.8 Composite Widgets (`UiWidgets`):** `make_segmented_tab_bar`, `make_filter_pill_bar`, `make_stage_card`, `make_metric_triplet_bay`, and two-step `make_confirm_action_button`.
