#!/usr/bin/env python3
"""Design System V2.8 UI Token, Typography Floor & Module Budget Guard."""
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
GODOT_ROOT = REPO_ROOT / "godot_v2"
UI_DIR = GODOT_ROOT / "ui"
PANELS_DIR = UI_DIR / "panels"

HEX_COLOR_RE = re.compile(r'Color\s*\(\s*["\']#[0-9A-Fa-f]{3,8}["\']\s*\)')
FONT_OVERRIDE_RE = re.compile(r'add_theme_font_size_override\s*\(\s*["\']font_size["\']\s*,\s*(\d+)\s*\)')

REQUIRED_THEME_TOKENS = [
    "COL_SURFACE",
    "COL_SURFACE_WARM",
    "COL_MODAL_CANVAS",
    "COL_BAY_BG",
    "COL_BRAND_NAVY",
    "COL_PRIMARY",
    "COL_AGENCY",
    "COL_SURFACE_AGENCY",
    "COL_GOLD",
    "COL_RED",
    "FONT_HERO",
    "FONT_SECTION",
    "FONT_CARD_TITLE",
    "FONT_BODY",
    "FONT_META",
    "func set_touch_mode(",
    "func eff_font_size(",
    "func eff_btn_height(",
    "func responsive_grid_columns(",
]

REQUIRED_WIDGET_FACTORIES = [
    "func make_segmented_tab_bar(",
    "func make_filter_pill_bar(",
    "func make_stage_card(",
    "func make_metric_triplet_bay(",
    "func make_confirm_action_button(",
]

ENTRYPOINT_LINE_BUDGETS = {
    "scenes/city_3d_maquette.gd": 450,
    "ui/panels/market_panel.gd": 250,
    "ui/game_panels.gd": 1050,
    "ui/v2_panels.gd": 250,
    "ui/panels/research_panel.gd": 700,
    "ui/panels/talent_panel.gd": 1000,
    "ui/panels/report_panel.gd": 1000,
    "ui/panels/finance_panel.gd": 1000,
    "ui/panels/v37/v37_panel_registry.gd": 200,
    "ui/panels/v37/v37_domestic_widgets.gd": 450,
    "ui/panels/v38/v38_strategy_widgets.gd": 500,
    "ui/panels/trade/global_trade_panel.gd": 250,
    "ui/panels/trade/trade_nodes_view.gd": 220,
    "ui/panels/trade/trade_shipping_view.gd": 350,
    "ui/panels/trade/trade_sourcing_view.gd": 250,
    "ui/panels/trade/trade_capital_view.gd": 350,
    "ui/panels/trade/short_defense_view.gd": 200,
    "ui/panels/trade/trade_incident_drawer.gd": 200,
    "ui/panels/research/research_tech_tree_view.gd": 350,
    "ui/panels/research/tech_tree_canvas.gd": 300,
    "ui/panels/hof/hof_progress_view.gd": 260,
    "ui/hud/twin_city_capsule.gd": 200,
    "ui/hud/short_war_strip.gd": 120,
    "ui/start/difficulty_picker.gd": 200,
}


def strip_gdscript_comment(raw_line: str) -> str:
    """Strip GDScript '#' comments only outside single/double-quoted strings."""
    in_str = ""
    escape = False
    for i, ch in enumerate(raw_line):
        if in_str:
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == in_str:
                in_str = ""
        else:
            if ch in ('"', "'"):
                in_str = ch
            elif ch == "#":
                return raw_line[:i]
    return raw_line


def extract_make_label_sizes(code: str) -> list[int]:
    """Linear-time O(N) extractor for the 2nd argument of make_label(text, size, ...)."""
    sizes: list[int] = []
    needle = "make_label("
    start = 0
    while True:
        idx = code.find(needle, start)
        if idx == -1:
            break
        p = idx + len(needle)
        depth = 1
        in_str = ""
        escape = False
        args: list[str] = []
        arg_start = p
        while p < len(code) and depth > 0:
            ch = code[p]
            if in_str:
                if escape:
                    escape = False
                elif ch == "\\":
                    escape = True
                elif ch == in_str:
                    in_str = ""
            else:
                if ch in ('"', "'"):
                    in_str = ch
                elif ch in ("(", "[", "{"):
                    depth += 1
                elif ch in (")", "]", "}"):
                    depth -= 1
                    if depth == 0:
                        args.append(code[arg_start:p].strip())
                        break
                elif ch == "," and depth == 1:
                    args.append(code[arg_start:p].strip())
                    arg_start = p + 1
            p += 1
        if len(args) >= 2 and args[1].isdigit():
            sizes.append(int(args[1]))
        start = idx + len(needle)
    return sizes


def main() -> int:
    errors: list[str] = []

    # 1. Zero raw hex Color("#...") in UI panels, HUD, start widgets & panel routers
    token_checked_files = sorted(PANELS_DIR.rglob("*.gd")) + sorted((UI_DIR / "hud").rglob("*.gd")) + sorted((UI_DIR / "start").rglob("*.gd")) + [
        UI_DIR / "game_panels.gd",
        UI_DIR / "v2_panels.gd",
    ]
    # 0. Self-test comment stripper & hex/font detectors so # inside strings is never swallowed
    assert HEX_COLOR_RE.search(strip_gdscript_comment('var c := Color("#FF0000") # ok')), "self-test: hex inside string must match"
    assert not HEX_COLOR_RE.search(strip_gdscript_comment('# Color("#FF0000")')), "self-test: hex in comment must be ignored"
    assert extract_make_label_sizes(strip_gdscript_comment('UiWidgets.make_label("#1", 10)')) == [10], "self-test: font size after # in string must parse"

    for path in token_checked_files:
        if not path.exists():
            errors.append(f"Missing expected UI script: {path.relative_to(REPO_ROOT)}")
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        if path.is_relative_to(PANELS_DIR) and len(lines) > 1000:
            errors.append(f"Panel file exceeds 1000-line modular budget ({len(lines)} lines): {path.relative_to(REPO_ROOT)}")
        for lineno, raw_line in enumerate(lines, 1):
            code = strip_gdscript_comment(raw_line)
            if HEX_COLOR_RE.search(code):
                errors.append(f"Raw hex Color literal forbidden in V2.8 panels ({path.relative_to(REPO_ROOT)}:{lineno}): {raw_line.strip()}")
            if path.is_relative_to(PANELS_DIR):
                found_sizes = extract_make_label_sizes(code) + [int(m.group(1)) for m in FONT_OVERRIDE_RE.finditer(code)]
                for fsize in found_sizes:
                    if fsize < 11:
                        errors.append(f"Font size {fsize}px below V2.8 minimum legibility floor ({path.relative_to(REPO_ROOT)}:{lineno}): {raw_line.strip()}")
                    if path.parent.name == "market" and fsize < 12:
                        errors.append(f"Market V2.8 panel font size {fsize}px below 12px floor ({path.relative_to(REPO_ROOT)}:{lineno}): {raw_line.strip()}")

    # 2. Required V2.8 tokens & widget factories
    tf_text = (UI_DIR / "theme_factory.gd").read_text(encoding="utf-8")
    for tok in REQUIRED_THEME_TOKENS:
        if tok not in tf_text:
            errors.append(f"theme_factory.gd missing required V2.8 symbol: {tok}")

    uw_text = (UI_DIR / "ui_widgets.gd").read_text(encoding="utf-8")
    for wf in REQUIRED_WIDGET_FACTORIES:
        if wf not in uw_text:
            errors.append(f"ui_widgets.gd missing required V2.8 widget factory: {wf}")

    # 3. Split mega-file line budgets
    for rel_path, max_lines in ENTRYPOINT_LINE_BUDGETS.items():
        fp = GODOT_ROOT / rel_path
        if not fp.exists():
            errors.append(f"Missing modularized entrypoint: godot_v2/{rel_path}")
            continue
        cnt = len(fp.read_text(encoding="utf-8").splitlines())
        if cnt > max_lines:
            errors.append(f"godot_v2/{rel_path} has {cnt} lines (exceeds V2.8 split budget {max_lines})")

    if errors:
        print(f"UI TOKEN & TYPOGRAPHY CHECK FAILED ({len(errors)} errors):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(
        f"UI TOKEN & TYPOGRAPHY CHECK PASSED ({len(token_checked_files)} UI scripts, "
        f"0 raw hex literals, font floor enforced, {len(ENTRYPOINT_LINE_BUDGETS)} budgeted entrypoints within budget)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
