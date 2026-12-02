#!/usr/bin/env python3
"""
从 1996 DOS 原版考古数据 (zgcqsl_dos_data.json + MAP.MSK) 生成 godot_v2/data/*.json 静态配置表。
全部采用合规化名映射，同时 100% 保留原版数值魂、26×32 城市网格、16 品类三维权重与 68 款历史货架。
"""
import json
import pathlib
import shutil
import struct

ROOT = pathlib.Path(r"C:\YQwork\zgcv2")
DOS_DIR = pathlib.Path(r"C:\temp\zgcqsl")
ARCHAEOLOGY_JSON = pathlib.Path(
    r"C:\Users\FLY\.gemini\antigravity\brain\e5bb9a3c-63c7-49b1-97c5-f345673f9ab5\scratch\zgcqsl_dos_data.json"
)
OUT_DATA = ROOT / "godot_v2" / "data"
OUT_ASSETS = ROOT / "godot_v2" / "assets"

NAME_MAP = {
    "求伯君": "裘伯钧",
    "雷  军": "雷君",
    "雷军": "雷君",
    "柳专志": "柳志远",
    "偬光南": "倪光华",
    "万闰南": "万润涛",
    "段水基": "段永基",
    "沈国均": "沈国钧",
    "王志缉": "王志东",
    "张玉逢": "张玉峰",
    "刘  强": "刘强",
    "包  全": "包全",
    "李  敏": "李敏",
    "王  先": "王先",
    "金  燕": "金燕",
    "刘  扬": "刘扬",
    "梁  优": "梁优",
    "蒋  飞": "蒋飞",
    "孙  名": "孙明",
    "方  乔": "方乔",
    "万  山": "万山",
    "张  晶": "张晶",
    "罗  为": "罗为",
    "周  克": "周克",
    "林  镇": "林镇",
    "雷  鹏": "雷鹏",
}

ROLE_NAMES = ["software", "hardware", "sales", "management"]


def clean_name(raw: str) -> str:
    if raw in NAME_MAP:
        return NAME_MAP[raw]
    compact = "".join(raw.split())
    return NAME_MAP.get(compact, compact)


def infer_catalog_category(pid: int, name: str) -> int:
    if pid <= 30:
        return 12  # Modem
    if pid <= 54:
        return 16  # CPU / 主机
    if name in ("CCDOS", "CED", "WRDSTAR", "WPS1.0"):
        return 0  # 文字处理/办公软件
    if name in ("PC人猿", "小精灵"):
        return 2  # 游戏软件
    if name == "PCT":
        return 3  # 应用工具
    if name == "阳光":
        return 7  # 办公外设
    if name in ("I360k", "I360kA", "I720kA"):
        return 8  # 软盘/磁盘驱动器
    if name in ("Hou01", "CGA01"):
        return 9  # 显卡
    return 0


def map_product_display(name: str) -> tuple[str, str]:
    """返回 (合规展示名, 厂商/品牌名)"""
    if name.startswith("贺士"):
        return name.replace("贺士", "海思特 "), "海思特通讯"
    if name.startswith("MT"):
        return "多科 " + name, "多科电子"
    if name.startswith("UDS"):
        return "联数 " + name, "联数设备"
    if name.startswith("VI"):
        return "威讯 " + name, "威讯通讯"
    if name.startswith("BULLET"):
        return "飞弹 " + name, "飞弹通讯"
    if name.startswith("AWIA"):
        return "爱华 " + name, "爱华电子"
    if name.startswith("TIACOM"):
        return "泰康 " + name, "泰康通讯"
    if name.startswith("GD-"):
        return "国达 " + name, "国达通讯"
    if name.startswith("INTE"):
        suffix = name[4:]
        if suffix == "PUT":
            return "英特 奔腾 P5", "英特微电子"
        return f"英特 {suffix}", "英特微电子"
    if name.startswith("MTK"):
        return "迈科 " + name[3:], "迈科芯片"
    if name.startswith("AND"):
        return "超微 " + name[3:], "超微半导体"
    if name.startswith("CY"):
        return "赛瑞 " + name[2:], "赛瑞微电子"
    special = {
        "CCDOS": ("长城中文 DOS", "长城软件"),
        "CED": ("汉字全屏编辑 CED", "科海软件"),
        "WRDSTAR": ("字星 WordStar", "星微软件"),
        "WPS1.0": ("金山文稿 1.0", "西山软件"),
        "PC人猿": ("PC 人猿历险", "创世游戏"),
        "小精灵": ("电子小精灵", "创世游戏"),
        "PCT": ("微机百宝箱 PCT", "中科工具"),
        "阳光": ("阳光针式打印机", "阳光外设"),
        "I360k": ("I-360K 软驱", "华存储"),
        "I360kA": ("I-360KA 增强软驱", "华存储"),
        "I720kA": ("I-720KA 高密软驱", "华存储"),
        "Hou01": ("鸿宇单显适配卡", "鸿宇显示"),
        "CGA01": ("彩图 CGA-01 显卡", "鸿宇显示"),
    }
    return special.get(name, (name, "中关村联营厂"))


def build_all():
    OUT_DATA.mkdir(parents=True, exist_ok=True)
    raw = json.loads(ARCHAEOLOGY_JSON.read_text(encoding="utf-8"))

    # 1. protagonists.json (5 档经典开局)
    protagonists = [
        {
            "id": "heir",
            "title": "海外传承创业家",
            "tag": "轻松开局",
            "cash": 200000,
            "debt": 0,
            "debt_monthly_rate": 0.0,
            "reputation": 22,
            "rd_bonus": 0.0,
            "sales_bonus": 0.05,
            "bio": raw["protagonists"][0]["bio"],
            "accent_color": "#2A9D8F",
        },
        {
            "id": "speculator",
            "title": "南下商海实业客",
            "tag": "标准开局",
            "cash": 100000,
            "debt": 0,
            "debt_monthly_rate": 0.0,
            "reputation": 14,
            "rd_bonus": 0.0,
            "sales_bonus": 0.12,
            "bio": raw["protagonists"][1]["bio"],
            "accent_color": "#E9A03B",
        },
        {
            "id": "tsinghua",
            "title": "海淀高校技术才女",
            "tag": "研发特长",
            "cash": 35000,
            "debt": 0,
            "debt_monthly_rate": 0.0,
            "reputation": 16,
            "rd_bonus": 0.18,
            "sales_bonus": 0.0,
            "bio": raw["protagonists"][2]["bio"],
            "accent_color": "#3B82F6",
        },
        {
            "id": "researcher",
            "title": "院所辞职技术骨干",
            "tag": "低息贷款",
            "cash": 50000,
            "debt": 50000,
            "debt_monthly_rate": 0.006,
            "reputation": 12,
            "rd_bonus": 0.12,
            "sales_bonus": 0.04,
            "bio": raw["protagonists"][3]["bio"],
            "accent_color": "#8B5CF6",
        },
        {
            "id": "comeback",
            "title": "背水一战老商海",
            "tag": "硬核还债",
            "cash": 25000,
            "debt": 100000,
            "debt_monthly_rate": 0.014,
            "reputation": 8,
            "rd_bonus": 0.05,
            "sales_bonus": 0.18,
            "bio": raw["protagonists"][4]["bio"],
            "accent_color": "#EF4444",
        },
    ]
    (OUT_DATA / "protagonists.json").write_text(
        json.dumps({"protagonists": protagonists}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    # 2. categories.json (16 个有效软硬件品类 + 三维权重)
    categories = []
    for c in raw["categories"]:
        if c["id"] == 14:
            continue
        is_hw = c["id"] >= 7
        base_dev_cost = int(round(c["coeff"] * 12000 + c["w4"] * 180))
        dev_months = max(3, min(10, int(round(2 + c["coeff"] * 1.1))))
        base_price = int(round(c["coeff"] * (720 if is_hw else 420)))
        categories.append(
            {
                "id": c["id"],
                "name": c["label"],
                "kind": "hardware" if is_hw else "software",
                "coeff": c["coeff"],
                "dev_cost": base_dev_cost,
                "dev_months": dev_months,
                "base_unit_price": base_price,
                "unit_cost_ratio": 0.46 if is_hw else 0.16,
                "market_cap_base": c["market_cap_base"],
                "dims": c["dims"],
                "unlock_month": 0 if c["id"] in (0, 1, 2, 3, 7, 8, 9, 12) else (12 if c["id"] in (4, 5, 10, 11) else 24),
            }
        )
    (OUT_DATA / "categories.json").write_text(
        json.dumps({"categories": categories}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    # 3. catalog_products.json (68 款历史货架 + 价格带 + 三维评分)
    catalog = []
    for p in raw["catalog_products_68"]:
        cat_id = infer_catalog_category(p["pid"], p["name"])
        display_name, vendor = map_product_display(p["name"])
        base_p = int(round(p["base_price"]))
        # 代理签约门槛适中，保证前中期爽快周转
        sign_fee = max(4000, int(round(base_p * 3.2 / 500.0)) * 500)
        catalog.append(
            {
                "pid": p["pid"],
                "code": p["name"],
                "name": display_name,
                "vendor": vendor,
                "category_id": cat_id,
                "cost_price": base_p,
                "wholesale_price": int(round(base_p * 1.3)),
                "retail_price": int(round(base_p * 1.5)),
                "max_price": int(round(base_p * 2.0)),
                "sign_fee": sign_fee,
                "stats": p["stats"],
                "quality": int(round(sum(p["stats"]) / 3.0)),
                "release_month": p["release_month"],
                "retire_month": p["release_month"] + 48,
            }
        )
    (OUT_DATA / "catalog_products.json").write_text(
        json.dumps({"products": catalog}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    # 4. city_map.json (26×32 真实原版地图网格 + 36 地块 + 14 地标写字楼)
    mm = (DOS_DIR / "MAP.MSK").read_bytes()[4:]
    cols, rows = 26, 32
    cells = []
    # Find all top-left origins of buildable office/factory buildings in the 26x32 grid
    origin_offices = []
    origin_factories = []
    for r in range(rows):
        row_arr = []
        for c in range(cols):
            bid, _own, sub = struct.unpack_from("<HHH", mm, (r * cols + c) * 6)
            row_arr.append([bid, sub])
            if sub == 0:
                if 11 <= bid <= 28:
                    origin_offices.append((c, r, bid))
                elif 1 <= bid <= 4:
                    origin_factories.append((c, r, bid))
        cells.append(row_arr)

    block_defs = {}
    for b in raw["blocks_36"]:
        bid = b["block_id"]
        if b["type"] == 0:
            kind = "factory"
        elif b["type"] == 1:
            kind = "office"
        elif bid in (41, 42):
            kind = "road"
        elif bid == 32:
            kind = "empty"
        elif bid in (31, 33, 34, 35):
            kind = "park"
        else:
            kind = "landmark"
        block_defs[str(bid)] = {
            "block_id": bid,
            "width": b["width"],
            "height": b["height"],
            "kind": kind,
            "area": b["area_or_val"],
            "capacity": b["capacity"],
            "monthly_rent": max(1200, b["rent"] * 3) if b["rent"] > 0 else 0,
            "buy_price": max(40000, b["buy_price"] * 45) if b["buy_price"] > 0 else 0,
            "floors": b["floors"],
        }

    # Place the 14 iconic landmarks onto exact matching office/factory anchors on the 26x32 map
    used_anchors = set()
    landmarks = []
    all_anchors = origin_offices + origin_factories
    for bldg in raw["buildings"]:
        want_bid = bldg["block_id"]
        picked = None
        for c, r, bid in all_anchors:
            if bid == want_bid and (c, r) not in used_anchors:
                picked = (c, r, bid)
                break
        if not picked:
            for c, r, bid in all_anchors:
                if (c, r) not in used_anchors:
                    picked = (c, r, bid)
                    break
        if picked:
            used_anchors.add((picked[0], picked[1]))
            bdef = block_defs.get(str(picked[2]), {})
            is_factory = bdef.get("kind") == "factory" or "生产基地" in bldg["name"]
            monthly_rent = max(1800, int(round(bldg["price_or_area"] * 1.4)))
            buy_price = max(90000, int(round(bldg["price_or_area"] * 85)))
            landmarks.append(
                {
                    "id": bldg["id"],
                    "name": bldg["name"],
                    "col": picked[0],
                    "row": picked[1],
                    "block_id": picked[2],
                    "width": bdef.get("width", 2),
                    "height": bdef.get("height", 2),
                    "zone_type": "factory" if is_factory else "office",
                    "floors": max(3, bdef.get("floors", 8)),
                    "staff_capacity": max(12, bdef.get("capacity", 40)),
                    "store_capacity": 0 if is_factory else max(65, int(round(bldg["price_or_area"] / 18.0))),
                    "monthly_rent": monthly_rent,
                    "buy_price": buy_price,
                    "prestige": min(95, max(35, int(round(bldg["price_or_area"] / 55.0)) + 20)),
                }
            )

    (OUT_DATA / "city_map.json").write_text(
        json.dumps(
            {
                "cols": cols,
                "rows": rows,
                "blocks": block_defs,
                "landmarks": landmarks,
                "grid": cells,
            },
            ensure_ascii=False,
        ),
        encoding="utf-8",
    )

    # 5. companies_talent.json (30 家对手公司 + 55 传奇人物 + 20 股票种子预埋)
    companies = []
    for comp in raw["companies"]:
        if comp["slot"] in (0, 31, 32):
            continue
        companies.append(
            {
                "id": comp["cid"],
                "name": comp["name"],
                "initial_cash": max(180000, comp["cash_save000"]),
                "reputation": max(20, comp["rep_a"]),
                "tech_focus": comp["cid"] % 16,
            }
        )

    talents = []
    for idx, st in enumerate(raw["fixed_staff"]):
        role_code = ROLE_NAMES[st["role"] % 4]
        base_salary = max(480, int(round(st["salary"] * 4.0 / 20.0)) * 20)
        talents.append(
            {
                "id": st["id"],
                "name": clean_name(st["name"]),
                "gender": st["gender"],
                "age": st["age"],
                "role": role_code,
                "tech_skill": st["skill_a"],
                "biz_skill": st["skill_b"],
                "grade": st["grade"],
                "loyalty": st["loyalty"],
                "monthly_salary": base_salary,
                "free_agent": idx >= 27,
                "employer_cid": 0 if idx >= 27 else (st["company_or_slot"] % 30) + 2,
                "legendary": (st["skill_a"] >= 88 or st["skill_b"] >= 88),
            }
        )

    stocks = []
    stock_names = [
        "五通科技", "思维数码", "方正激光", "长成微机", "中科软体",
        "码王汉字", "太极电脑", "海华信息", "通达系统", "金海多媒",
        "昆仑电子", "广通网络", "新科集成", "五环外设", "启明芯片",
        "金龙存储", "华新主板", "远南工程", "八达岭光驱", "核心软件",
    ]
    for i, s in enumerate(raw["stocks_20"]):
        stocks.append(
            {
                "id": s["id"],
                "code": f"ZGC{6001 + i}",
                "name": stock_names[i],
                "category_id": s["sector_cat_id"] if s["sector_cat_id"] != 14 else 15,
                "base_price": max(8.0, s["price_save000"]),
                "high_price": s["high"],
                "low_price": s["low"],
            }
        )

    (OUT_DATA / "companies_talent.json").write_text(
        json.dumps(
            {
                "companies": companies,
                "talents": talents,
                "stocks": stocks,
            },
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )

    # Copy reusable clean assets from existing repo
    (OUT_ASSETS / "ui").mkdir(parents=True, exist_ok=True)
    (OUT_ASSETS / "art").mkdir(parents=True, exist_ok=True)
    for svg in (ROOT / "godot" / "assets" / "ui").glob("*.svg"):
        shutil.copy2(svg, OUT_ASSETS / "ui" / svg.name)
    for art in ["title-screen-key-art.webp", "building-atlas-transparent-v2.webp", "estate-hq-stone-c-v3.webp", "estate-rnd-stone-c-v3.webp"]:
        src = ROOT / "remake" / "assets" / "game-art" / art
        if src.exists():
            shutil.copy2(src, OUT_ASSETS / "art" / art)
    shutil.copy2(ROOT / "godot" / "icon.svg", ROOT / "godot_v2" / "icon.svg")

    print(
        f"Generated godot_v2/data: "
        f"{len(protagonists)} protagonists, {len(categories)} categories, "
        f"{len(catalog)} catalog products, {len(landmarks)} map landmarks ({cols}x{rows}), "
        f"{len(companies)} companies, {len(talents)} talents, {len(stocks)} stocks."
    )


if __name__ == "__main__":
    build_all()
