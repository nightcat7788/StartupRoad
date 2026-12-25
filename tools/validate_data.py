#!/usr/bin/env python3
"""Validate all 6 Zhongguancun V2 JSON data files in godot_v2/data/.

Stdlib-only (Python 3.10+), zero external path dependencies.
Exits 0 with a summary on success, or 1 with exact errors on failure.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = REPO_ROOT / "godot_v2" / "data"

DATA_FILES = (
    "protagonists.json",
    "categories.json",
    "catalog_products.json",
    "city_map.json",
    "silicon_valley_map.json",
    "domestic_tenders.json",
    "companies_talent.json",
    "events_milestones.json",
    "era_quests.json",
)

BANNED_TRADEMARKS = (
    "金山文稿",
    "WordStar",
    "CCDOS",
    "昇腾",
    "方正园",
    "方正激光",
    "海龙大厦",
    "鼎好电子",
    "科贸电子城",
    "太平洋数码",
    # Real-world tech trademarks, commercial brands & real-person names guarded against regression
    "英特微电子",
    "奔腾",
    "DirectX",
    "超微半导体",
    "速龙",
    "贺士",
    "海思特",
    "剑侠情缘",
    "西山文稿",
    "爱国者",
    "龙芯",
    "千问",
    "海淀智谱",
    "飞天企业云",
    "声霸",
    "纳斯达克",
    "中科院",
    "微电脑世界",
    "大众软件",
    "段永基",
    "王志东",
    "沈南鹏",
    "裘伯钧",
    "雷君",
    "柳志远",
    "倪光华",
    "万润涛",
    "任正衡",
    "GoldenGate",
    "Asahi",
    "Formosa",
    "Redwood",
    "Raj Patel",
)


def _check_unique_ids(
    items: list[dict[str, Any]],
    id_key: str,
    label: str,
    errors: list[str],
) -> set[Any]:
    seen: set[Any] = set()
    for idx, item in enumerate(items):
        if not isinstance(item, dict) or id_key not in item:
            errors.append(f"{label}[{idx}]: missing required key '{id_key}'")
            continue
        val = item[id_key]
        if val in seen:
            errors.append(f"{label}[{idx}]: duplicate {id_key}={val!r}")
        else:
            seen.add(val)
    return seen


def _scan_trademarks(
    obj: Any,
    filename: str,
    path: str,
    errors: list[str],
) -> None:
    if isinstance(obj, str):
        for term in BANNED_TRADEMARKS:
            if term in obj:
                errors.append(
                    f"{filename} ({path}): banned DOS/trademark string '{term}' in {obj!r}"
                )
    elif isinstance(obj, dict):
        for k, v in obj.items():
            _scan_trademarks(k, filename, f"{path}.<key:{k}>", errors)
            _scan_trademarks(v, filename, f"{path}.{k}" if path else str(k), errors)
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            _scan_trademarks(v, filename, f"{path}[{i}]", errors)


def validate_all(data_dir: Path = DATA_DIR) -> tuple[list[str], dict[str, int]]:
    errors: list[str] = []
    loaded: dict[str, Any] = {}

    # 1. Load & parse all 6 JSON files + trademark check
    for fname in DATA_FILES:
        fpath = data_dir / fname
        if not fpath.is_file():
            errors.append(f"{fname}: file not found at {fpath}")
            continue
        try:
            raw_text = fpath.read_text(encoding="utf-8")
            parsed = json.loads(raw_text)
        except (OSError, json.JSONDecodeError) as exc:
            errors.append(f"{fname}: invalid JSON ({exc})")
            continue
        if not isinstance(parsed, dict):
            errors.append(f"{fname}: top-level JSON value must be an object")
            continue
        loaded[fname] = parsed
        _scan_trademarks(parsed, fname, "", errors)

    if len(loaded) < len(DATA_FILES):
        return errors, {}

    # 2. Extract and verify non-empty collections
    protagonists = loaded["protagonists.json"].get("protagonists")
    categories = loaded["categories.json"].get("categories")
    products = loaded["catalog_products.json"].get("products")
    city_map = loaded["city_map.json"]
    blocks = city_map.get("blocks")
    landmarks = city_map.get("landmarks")
    grid = city_map.get("grid")
    ct = loaded["companies_talent.json"]
    companies = ct.get("companies")
    talents = ct.get("talents")
    stocks = ct.get("stocks")
    em = loaded["events_milestones.json"]
    events = em.get("events")
    milestones = em.get("milestones")
    era_quests = loaded["era_quests.json"].get("era_quests")

    list_collections = [
        ("protagonists.json:protagonists", protagonists),
        ("categories.json:categories", categories),
        ("catalog_products.json:products", products),
        ("city_map.json:landmarks", landmarks),
        ("city_map.json:grid", grid),
        ("companies_talent.json:companies", companies),
        ("companies_talent.json:talents", talents),
        ("companies_talent.json:stocks", stocks),
        ("events_milestones.json:events", events),
        ("events_milestones.json:milestones", milestones),
        ("era_quests.json:era_quests", era_quests),
    ]
    for label, coll in list_collections:
        if not isinstance(coll, list) or len(coll) == 0:
            errors.append(f"{label}: expected non-empty list")

    if not isinstance(blocks, dict) or len(blocks) == 0:
        errors.append("city_map.json:blocks: expected non-empty dict")

    if errors:
        return errors, {}

    # 3. Unique ID checks & protagonist numeric bounds
    _check_unique_ids(protagonists, "id", "protagonists", errors)
    for idx, pr in enumerate(protagonists):
        pid_s = pr.get("id", f"idx={idx}")
        if not isinstance(pr.get("title"), str) or not pr.get("title", "").strip():
            errors.append(f"protagonists[{pid_s}]: missing or empty title")
        for num_k, allow_zero in (("cash", True), ("debt", True), ("debt_monthly_rate", True), ("reputation", True)):
            v = pr.get(num_k)
            if not isinstance(v, (int, float)) or v < 0 or (not allow_zero and v == 0):
                errors.append(f"protagonists[{pid_s}]: invalid {num_k}={v!r}")
    cat_ids = _check_unique_ids(categories, "id", "categories", errors)
    _check_unique_ids(products, "pid", "catalog_products", errors)
    _check_unique_ids(products, "code", "catalog_products", errors)
    _check_unique_ids(landmarks, "id", "landmarks", errors)
    company_ids = _check_unique_ids(companies, "id", "companies", errors)
    _check_unique_ids(talents, "id", "talents", errors)
    _check_unique_ids(stocks, "id", "stocks", errors)
    _check_unique_ids(events, "id", "era_events", errors)
    _check_unique_ids(milestones, "id", "milestones", errors)
    _check_unique_ids(era_quests, "id", "era_quests", errors)
    for idx, eq in enumerate(era_quests):
        eq_id = eq.get("id", f"idx={idx}")
        sy, ey = eq.get("start_year"), eq.get("end_year")
        if not isinstance(sy, int) or not isinstance(ey, int) or not (1984 <= sy <= ey <= 2026):
            errors.append(f"era_quests[{eq_id}]: invalid year range ({sy!r}..{ey!r})")
        mps = eq.get("main_paths")
        if not isinstance(mps, list) or len(mps) < 2:
            errors.append(f"era_quests[{eq_id}]: expected >= 2 alternative main_paths")

    # 4. Category dims weight sum == 10 & lifecycle bounds (unlock < peak < sunset)
    for idx, cat in enumerate(categories):
        cid = cat.get("id", f"idx={idx}")
        dims = cat.get("dims")
        if not isinstance(dims, list) or len(dims) == 0:
            errors.append(f"categories[{cid}]: missing or empty 'dims'")
            continue
        weight_sum = sum(int(d.get("weight", 0)) for d in dims if isinstance(d, dict))
        if weight_sum != 10:
            errors.append(
                f"categories[{cid}] ({cat.get('name', '')}): dims weight sum={weight_sum}, expected 10"
            )
        um = cat.get("unlock_month")
        pm = cat.get("peak_month")
        sm = cat.get("sunset_month")
        if pm is not None or sm is not None:
            if not isinstance(um, int) or not isinstance(pm, int) or not isinstance(sm, int) or not (um < pm < sm):
                errors.append(
                    f"categories[{cid}] ({cat.get('name', '')}): lifecycle order violated (unlock={um!r}, peak={pm!r}, sunset={sm!r})"
                )

    # 5. Referential integrity: catalog_products.category_id
    for idx, prod in enumerate(products):
        pid = prod.get("pid", f"idx={idx}")
        cid = prod.get("category_id")
        if cid not in cat_ids:
            errors.append(
                f"catalog_products[pid={pid}] ({prod.get('name', '')}): invalid category_id={cid!r}"
            )
        rel_m = prod.get("release_month")
        ret_m = prod.get("retire_month")
        if not isinstance(rel_m, int) or rel_m < 0:
            errors.append(f"catalog_products[pid={pid}]: invalid release_month={rel_m!r}")
        if isinstance(rel_m, int) and isinstance(ret_m, int) and ret_m <= rel_m:
            errors.append(
                f"catalog_products[pid={pid}]: retire_month ({ret_m}) <= release_month ({rel_m})"
            )
        cp = prod.get("cost_price")
        rp = prod.get("retail_price")
        mp = prod.get("max_price")
        if (
            not isinstance(cp, (int, float))
            or not isinstance(rp, (int, float))
            or not isinstance(mp, (int, float))
            or not (0 < cp <= rp <= mp)
        ):
            errors.append(
                f"catalog_products[pid={pid}]: price order violated (cost={cp!r}, retail={rp!r}, max={mp!r})"
            )
        origin = prod.get("origin")
        if origin is not None and origin not in {"domestic", "hk_sz", "jp_kr_tw", "us_eu"}:
            errors.append(f"catalog_products[pid={pid}]: invalid origin={origin!r}")
        cmode = prod.get("channel_mode")
        if cmode is not None and cmode not in {"quota_import", "mall_rebate", "ecom_solution", "xinchuang_sv"}:
            errors.append(f"catalog_products[pid={pid}]: invalid channel_mode={cmode!r}")

    # 5b. Category shelf continuity: max uncovered gap in [unlock_month, sunset_month or 516) <= 60 months
    prods_by_cat: dict[int, list[dict[str, Any]]] = {}
    for prod in products:
        pcid = prod.get("category_id")
        if isinstance(pcid, int):
            prods_by_cat.setdefault(pcid, []).append(prod)
    for cat in categories:
        cid = cat.get("id")
        u_m = cat.get("unlock_month")
        if not isinstance(cid, int) or not isinstance(u_m, int):
            continue
        end_m = cat.get("sunset_month") if isinstance(cat.get("sunset_month"), int) else 516
        if end_m <= u_m:
            continue
        intervals: list[tuple[int, int]] = []
        for p in prods_by_cat.get(cid, []):
            rl, rt = p.get("release_month"), p.get("retire_month")
            if isinstance(rl, int) and isinstance(rt, int):
                a, b = max(u_m, rl), min(end_m, rt)
                if a < b:
                    intervals.append((a, b))
        intervals.sort()
        cur = u_m
        max_gap = 0
        max_win = (u_m, u_m)
        for a, b in intervals:
            if a > cur and (a - cur) > max_gap:
                max_gap = a - cur
                max_win = (cur, a)
            if b > cur:
                cur = b
        if end_m > cur and (end_m - cur) > max_gap:
            max_gap = end_m - cur
            max_win = (cur, end_m)
        if max_gap > 30:
            errors.append(
                f"categories[{cid}] ({cat.get('name', '')}): catalog shelf gap {max_gap}m (>30m) in months {max_win[0]}..{max_win[1]}"
            )

    # 6. Referential integrity: city_map grid & landmark.block_id
    cols = city_map.get("cols")
    rows = city_map.get("rows")
    if not isinstance(cols, int) or not isinstance(rows, int) or cols <= 0 or rows <= 0:
        errors.append(f"city_map: invalid cols={cols!r} rows={rows!r}")
    elif len(grid) != rows or any(not isinstance(r, list) or len(r) != cols for r in grid):
        errors.append(f"city_map: grid dimensions do not match rows={rows} x cols={cols}")

    block_keys = set(blocks.keys())
    for idx, lm in enumerate(landmarks):
        lid = lm.get("id", f"idx={idx}")
        bid = lm.get("block_id")
        if str(bid) not in block_keys:
            errors.append(
                f"landmarks[id={lid}] ({lm.get('name', '')}): block_id={bid!r} not in city_map.blocks"
            )
        lc, lr = lm.get("col"), lm.get("row")
        if isinstance(cols, int) and isinstance(rows, int):
            if not isinstance(lc, int) or not isinstance(lr, int) or not (0 <= lc < cols and 0 <= lr < rows):
                errors.append(f"landmarks[id={lid}]: out-of-bounds coords ({lc!r}, {lr!r})")
        oy = lm.get("open_year")
        if not isinstance(oy, int) or not (1984 <= oy <= 2026):
            errors.append(f"landmarks[id={lid}]: invalid open_year={oy!r}")
        bp = lm.get("buy_price")
        if not isinstance(bp, (int, float)) or bp <= 0:
            errors.append(f"landmarks[id={lid}]: invalid buy_price={bp!r}")
        if bool(lm.get("is_vacant_plot", False)):
            bc = lm.get("build_cost")
            if not isinstance(bc, (int, float)) or bc <= 0:
                errors.append(f"landmarks[id={lid}]: vacant plot missing positive build_cost={bc!r}")

    # 6b. Silicon Valley 36 landmarks (100..135) + landmark_meta
    sv_map = loaded["silicon_valley_map.json"]
    sv_landmarks = sv_map.get("landmarks")
    sv_meta = sv_map.get("landmark_meta")
    valid_sv_districts = {
        "sv_palo_alto", "sv_mountain_view", "sv_sand_hill", "sv_san_jose", "sv_bay_port"
    }
    if not isinstance(sv_landmarks, list) or len(sv_landmarks) != 36:
        errors.append(
            f"silicon_valley_map.json:landmarks: expected 36 landmarks, got {len(sv_landmarks) if isinstance(sv_landmarks, list) else 'invalid'}"
        )
    else:
        sv_ids = _check_unique_ids(sv_landmarks, "id", "sv_landmarks", errors)
        expected_sv_ids = set(range(100, 136))
        if sv_ids != expected_sv_ids:
            errors.append(
                f"silicon_valley_map.json: landmark IDs mismatch (missing={sorted(expected_sv_ids - sv_ids)}, extra={sorted(sv_ids - expected_sv_ids)})"
            )
        for idx, slm in enumerate(sv_landmarks):
            slid = slm.get("id", f"idx={idx}")
            if slm.get("city") != "sv":
                errors.append(f"sv_landmarks[id={slid}]: city must be 'sv'")
            dist = slm.get("district")
            if dist not in valid_sv_districts:
                errors.append(f"sv_landmarks[id={slid}]: invalid district={dist!r}")
            soy = slm.get("open_year")
            if not isinstance(soy, int) or not (2000 <= soy <= 2026):
                errors.append(f"sv_landmarks[id={slid}]: invalid open_year={soy!r}")
            sbp = slm.get("buy_price")
            if not isinstance(sbp, (int, float)) or sbp <= 0:
                errors.append(f"sv_landmarks[id={slid}]: invalid buy_price={sbp!r}")
            if bool(slm.get("is_vacant_plot", False)):
                sbc = slm.get("build_cost")
                if not isinstance(sbc, (int, float)) or sbc <= 0:
                    errors.append(f"sv_landmarks[id={slid}]: vacant plot missing positive build_cost={sbc!r}")
    if not isinstance(sv_meta, dict) or len(sv_meta) != 36:
        errors.append("silicon_valley_map.json:landmark_meta: expected 36 entries")
    else:
        for mk, mv in sv_meta.items():
            flav = mv.get("flavor", "") if isinstance(mv, dict) else ""
            if "!" in flav or "！" in flav:
                errors.append(f"silicon_valley_map.json:landmark_meta[{mk}]: exclamation mark disallowed in flavor")

    # 6c. Domestic framework tenders (24 items, months 4/10, valid category_id, zero exclamation marks)
    dt_json = loaded["domestic_tenders.json"]
    dt_list = dt_json.get("tenders")
    if not isinstance(dt_list, list) or len(dt_list) != 24:
        errors.append(
            f"domestic_tenders.json:tenders: expected 24 tenders, got {len(dt_list) if isinstance(dt_list, list) else 'invalid'}"
        )
    else:
        _check_unique_ids(dt_list, "id", "domestic_tenders", errors)
        for idx, td in enumerate(dt_list):
            tid = td.get("id", f"idx={idx}")
            if td.get("category_id") not in cat_ids:
                errors.append(f"domestic_tenders[{tid}]: invalid category_id={td.get('category_id')!r}")
            if td.get("month") not in {4, 10}:
                errors.append(f"domestic_tenders[{tid}]: month must be 4 or 10")
            for tk in ("buyer", "win_news", "lose_note"):
                tv = str(td.get(tk, ""))
                if "!" in tv or "！" in tv:
                    errors.append(f"domestic_tenders[{tid}].{tk}: exclamation mark disallowed")

    # 7. Referential integrity: companies, overseas_companies, talents, sv_talents, stocks
    for idx, co in enumerate(companies):
        coid = co.get("id", f"idx={idx}")
        tf = co.get("tech_focus")
        if tf not in cat_ids:
            errors.append(
                f"companies[id={coid}] ({co.get('name', '')}): invalid tech_focus={tf!r}"
            )

    overseas_cos = ct.get("overseas_companies", [])
    if not isinstance(overseas_cos, list) or len(overseas_cos) != 24:
        errors.append(
            f"companies_talent.json:overseas_companies: expected 24 items, got {len(overseas_cos) if isinstance(overseas_cos, list) else 'invalid'}"
        )
    else:
        ov_ids = _check_unique_ids(overseas_cos, "id", "overseas_companies", errors)
        if ov_ids != set(range(101, 125)):
            errors.append(f"overseas_companies: expected IDs 101..124, got mismatch")
        for idx, oco in enumerate(overseas_cos):
            ocid = oco.get("id", f"idx={idx}")
            if oco.get("tech_focus") not in cat_ids:
                errors.append(f"overseas_companies[id={ocid}]: invalid tech_focus={oco.get('tech_focus')!r}")
            if oco.get("rank_pool") != "overseas":
                errors.append(f"overseas_companies[id={ocid}]: rank_pool must be 'overseas'")

    sv_talents = ct.get("sv_talents", [])
    allowed_roles_sv = {"software", "hardware", "sales", "management"}
    if not isinstance(sv_talents, list) or len(sv_talents) != 18:
        errors.append(
            f"companies_talent.json:sv_talents: expected 18 items, got {len(sv_talents) if isinstance(sv_talents, list) else 'invalid'}"
        )
    else:
        svt_ids = _check_unique_ids(sv_talents, "id", "sv_talents", errors)
        if svt_ids != set(range(201, 219)):
            errors.append(f"sv_talents: expected IDs 201..218, got mismatch")
        for idx, st in enumerate(sv_talents):
            stid = st.get("id", f"idx={idx}")
            if st.get("role") not in allowed_roles_sv:
                errors.append(f"sv_talents[id={stid}]: invalid role={st.get('role')!r}")
            if st.get("city") != "sv":
                errors.append(f"sv_talents[id={stid}]: city must be 'sv'")
            q_txt = str(st.get("quote", ""))
            if "!" in q_txt or "！" in q_txt:
                errors.append(f"sv_talents[id={stid}].quote: exclamation mark disallowed")

    allowed_roles = {"software", "hardware", "sales", "management"}
    for idx, tal in enumerate(talents):
        tid = tal.get("id", f"idx={idx}")
        ay = tal.get("appear_year")
        if not isinstance(ay, int) or not (1984 <= ay <= 2026):
            errors.append(f"talents[id={tid}]: invalid appear_year={ay!r}")
        role = tal.get("role")
        if role not in allowed_roles:
            errors.append(f"talents[id={tid}]: invalid role={role!r}")
        sal = tal.get("monthly_salary")
        if not isinstance(sal, (int, float)) or sal <= 0:
            errors.append(f"talents[id={tid}]: invalid monthly_salary={sal!r}")
        is_free = bool(tal.get("free_agent", False))
        if not is_free:
            ecid = tal.get("employer_cid")
            if ecid not in company_ids:
                errors.append(
                    f"talents[id={tid}] ({tal.get('name', '')}): free_agent=false but employer_cid={ecid!r} not in companies"
                )

    for idx, stk in enumerate(stocks):
        sid = stk.get("id", f"idx={idx}")
        cid = stk.get("category_id")
        if cid not in cat_ids:
            errors.append(
                f"stocks[id={sid}] ({stk.get('name', '')}): invalid category_id={cid!r}"
            )
        ly = stk.get("list_year")
        lm_m = stk.get("list_month")
        if not isinstance(ly, int) or not (1984 <= ly <= 2026) or not isinstance(lm_m, int) or not (1 <= lm_m <= 12):
            errors.append(f"stocks[id={sid}]: invalid list date ({ly!r}-{lm_m!r})")
        low = stk.get("low_price")
        base = stk.get("base_price")
        high = stk.get("high_price")
        if (
            not isinstance(low, (int, float))
            or not isinstance(base, (int, float))
            or not isinstance(high, (int, float))
            or not (low <= base <= high)
        ):
            errors.append(
                f"stocks[id={sid}] ({stk.get('name', '')}): price bounds violated (low={low!r}, base={base!r}, high={high!r})"
            )

    # 8. Era events: >= 2 choices + valid date/choice schema + choice key whitelist + valid category_id
    valid_choice_keys = {
        "label", "cash", "rep", "rd_perm", "sales_perm", "sales_temp",
        "loyalty_all", "debt", "debt_rate", "rd_progress", "rival_rel",
        "set_flag", "hint", "effect_note", "action",
    }
    for idx, ev in enumerate(events):
        eid = ev.get("id", f"idx={idx}")
        ey, em_m = ev.get("year"), ev.get("month")
        if not isinstance(ey, int) or not (1984 <= ey <= 2026) or not isinstance(em_m, int) or not (1 <= em_m <= 12):
            errors.append(f"era_events[{eid}]: invalid date ({ey!r}-{em_m!r})")
        choices = ev.get("choices")
        if not isinstance(choices, list) or len(choices) < 2:
            n_ch = len(choices) if isinstance(choices, list) else 0
            errors.append(f"era_events[{eid}]: expected >= 2 choices, got {n_ch}")
        else:
            for ci, ch in enumerate(choices):
                if not isinstance(ch, dict) or not isinstance(ch.get("label"), str) or not ch.get("label", "").strip():
                    errors.append(f"era_events[{eid}].choices[{ci}]: missing non-empty label")
                else:
                    unknown_k = sorted(set(ch.keys()) - valid_choice_keys)
                    if unknown_k:
                        errors.append(f"era_events[{eid}].choices[{ci}]: unknown choice key(s) {unknown_k}")
        ecid = ev.get("category_id")
        if ecid is not None and ecid not in cat_ids:
            errors.append(f"era_events[{eid}]: invalid category_id={ecid!r}")

    counts = {
        "protagonists": len(protagonists),
        "categories": len(categories),
        "catalog_products": len(products),
        "blocks": len(blocks),
        "landmarks": len(landmarks),
        "sv_landmarks": len(sv_landmarks) if isinstance(sv_landmarks, list) else 0,
        "domestic_tenders": len(dt_list) if isinstance(dt_list, list) else 0,
        "companies": len(companies),
        "overseas_companies": len(overseas_cos) if isinstance(overseas_cos, list) else 0,
        "talents": len(talents),
        "sv_talents": len(sv_talents) if isinstance(sv_talents, list) else 0,
        "stocks": len(stocks),
        "era_events": len(events),
        "milestones": len(milestones),
        "era_quests": len(era_quests),
    }
    return errors, counts


def main() -> int:
    errors, counts = validate_all(DATA_DIR)
    if errors:
        print(f"DATA VALIDATION FAILED ({len(errors)} error(s)):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    summary = ", ".join(f"{k}={v}" for k, v in counts.items())
    print(f"DATA VALIDATION PASSED ({len(DATA_FILES)} files, 0 errors, 0 trademark hits): {summary}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
