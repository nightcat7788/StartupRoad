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
    "companies_talent.json",
    "events_milestones.json",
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
    ]
    for label, coll in list_collections:
        if not isinstance(coll, list) or len(coll) == 0:
            errors.append(f"{label}: expected non-empty list")

    if not isinstance(blocks, dict) or len(blocks) == 0:
        errors.append("city_map.json:blocks: expected non-empty dict")

    if errors:
        return errors, {}

    # 3. Unique ID checks
    _check_unique_ids(protagonists, "id", "protagonists", errors)
    cat_ids = _check_unique_ids(categories, "id", "categories", errors)
    _check_unique_ids(products, "pid", "catalog_products", errors)
    _check_unique_ids(landmarks, "id", "landmarks", errors)
    company_ids = _check_unique_ids(companies, "id", "companies", errors)
    _check_unique_ids(talents, "id", "talents", errors)
    _check_unique_ids(stocks, "id", "stocks", errors)
    _check_unique_ids(events, "id", "era_events", errors)
    _check_unique_ids(milestones, "id", "milestones", errors)

    # 4. Category dims weight sum == 10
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
        if isinstance(rel_m, int) and isinstance(ret_m, int) and ret_m <= rel_m:
            errors.append(
                f"catalog_products[pid={pid}]: retire_month ({ret_m}) <= release_month ({rel_m})"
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

    # 7. Referential integrity: companies, talents, stocks
    for idx, co in enumerate(companies):
        coid = co.get("id", f"idx={idx}")
        tf = co.get("tech_focus")
        if tf not in cat_ids:
            errors.append(
                f"companies[id={coid}] ({co.get('name', '')}): invalid tech_focus={tf!r}"
            )

    for idx, tal in enumerate(talents):
        tid = tal.get("id", f"idx={idx}")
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

    # 8. Era events: >= 2 choices + valid category_id when non-negative
    for idx, ev in enumerate(events):
        eid = ev.get("id", f"idx={idx}")
        choices = ev.get("choices")
        if not isinstance(choices, list) or len(choices) < 2:
            n_ch = len(choices) if isinstance(choices, list) else 0
            errors.append(f"era_events[{eid}]: expected >= 2 choices, got {n_ch}")
        ecid = ev.get("category_id")
        if ecid is not None and ecid not in cat_ids:
            errors.append(f"era_events[{eid}]: invalid category_id={ecid!r}")

    counts = {
        "protagonists": len(protagonists),
        "categories": len(categories),
        "catalog_products": len(products),
        "blocks": len(blocks),
        "landmarks": len(landmarks),
        "companies": len(companies),
        "talents": len(talents),
        "stocks": len(stocks),
        "era_events": len(events),
        "milestones": len(milestones),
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
    print(f"DATA VALIDATION PASSED (6 files, 0 errors, 0 trademark hits): {summary}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
