#!/usr/bin/env python3
"""
从 1996 DOS 原版考古数据 (zgcqsl_dos_data.json + MAP.MSK) 生成完整 43 年 (1984-2026)
godot_v2/data/*.json 静态配置表：
- protagonists.json: 5 档经典开局
- categories.json: 20 大软硬件与数字科技品类（16 原版 + 4 现代），每类严格 3 维权重和=10
- catalog_products.json: 100 款横跨 1984-2026 历史货架（68 原版 + 32 现代）
- city_map.json: 36x36 中关村科创城地形 + 14 座原创商业地标 + 8 块可拍储备空地
- companies_talent.json: 30 对手公司 + 55 合规化名传奇人物 + 20 行业联动股
- events_milestones.json: 19 场历史大事件/互动抉择 + 10 级阶段里程碑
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
    "求伯君": "裘伯钧", "雷  军": "雷君", "雷军": "雷君",
    "柳专志": "柳志远", "偬光南": "倪光华", "万闰南": "万润涛",
    "段水基": "段永基", "沈国均": "沈国钧", "王志缉": "王志东",
    "张玉逢": "张玉峰", "刘  强": "刘强", "包  全": "包全",
    "李  敏": "李敏", "王  先": "王先", "金  燕": "金燕",
    "刘  扬": "刘扬", "梁  优": "梁优", "蒋  飞": "蒋飞",
    "孙  名": "孙明", "方  乔": "方乔", "万  山": "万山",
    "张  晶": "张晶", "罗  为": "罗为", "周  克": "周克",
    "林  镇": "林镇", "雷  鹏": "雷鹏",
}
ROLE_NAMES = ["software", "hardware", "sales", "management"]


def clean_name(raw: str) -> str:
    if raw in NAME_MAP:
        return NAME_MAP[raw]
    compact = "".join(raw.split())
    return NAME_MAP.get(compact, compact)


def infer_catalog_category(pid: int, name: str) -> int:
    if pid <= 30: return 12
    if pid <= 54: return 16
    if name in ("CCDOS", "CED", "WRDSTAR", "WPS1.0"): return 0
    if name in ("PC人猿", "小精灵"): return 2
    if name == "PCT": return 3
    if name == "阳光": return 7
    if name in ("I360k", "I360kA", "I720kA"): return 8
    if name in ("Hou01", "CGA01"): return 9
    return 0


def map_product_display(name: str) -> tuple[str, str]:
    if name.startswith("贺士"): return name.replace("贺士", "海思特 "), "海思特通讯"
    if name.startswith("MT"): return "多科 " + name, "多科电子"
    if name.startswith("UDS"): return "联数 " + name, "联数设备"
    if name.startswith("VI"): return "威讯 " + name, "威讯通讯"
    if name.startswith("BULLET"): return "飞弹 " + name, "飞弹通讯"
    if name.startswith("AWIA"): return "爱华 " + name, "爱华电子"
    if name.startswith("TIACOM"): return "泰康 " + name, "泰康通讯"
    if name.startswith("GD-"): return "国达 " + name, "国达通讯"
    if name.startswith("INTE"):
        s = name[4:]
        return ("英特 奔腾 P5", "英特微电子") if s == "PUT" else (f"英特 {s}", "英特微电子")
    if name.startswith("MTK"): return "迈科 " + name[3:], "迈科芯片"
    if name.startswith("AND"): return "超微 " + name[3:], "超微半导体"
    if name.startswith("CY"): return "赛瑞 " + name[2:], "赛瑞微电子"
    special = {
        "CCDOS": ("长城中文系统", "长城软件"),
        "CED": ("汉字全屏编辑 CED", "科海软件"),
        "WRDSTAR": ("字星文稿系统", "星微软件"),
        "WPS1.0": ("西山文稿 1.0", "西山软件"),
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


MODERN_CATEGORIES = [
    {
        "id": 17, "name": "互联网与即时通讯", "kind": "software", "coeff": 5.4,
        "dev_cost": 92000, "dev_months": 6, "base_unit_price": 2400, "unit_cost_ratio": 0.14,
        "market_cap_base": 48000, "unlock_month": 192, # 2000年
        "dims": [{"name": "并发稳定性", "weight": 4}, {"name": "社交粘性", "weight": 4}, {"name": "商业变现", "weight": 2}],
    },
    {
        "id": 18, "name": "智能手机与移动终端", "kind": "hardware", "coeff": 6.8,
        "dev_cost": 145000, "dev_months": 7, "base_unit_price": 3600, "unit_cost_ratio": 0.44,
        "market_cap_base": 62000, "unlock_month": 288, # 2008年
        "dims": [{"name": "触控交互", "weight": 4}, {"name": "续航工艺", "weight": 3}, {"name": "应用生态", "weight": 3}],
    },
    {
        "id": 19, "name": "云计算与大数据平台", "kind": "software", "coeff": 7.6,
        "dev_cost": 180000, "dev_months": 8, "base_unit_price": 5200, "unit_cost_ratio": 0.18,
        "market_cap_base": 38000, "unlock_month": 348, # 2013年
        "dims": [{"name": "算力弹性", "weight": 4}, {"name": "数据安全", "weight": 4}, {"name": "成本效率", "weight": 2}],
    },
    {
        "id": 20, "name": "大模型与AI算力芯片", "kind": "hardware", "coeff": 9.2,
        "dev_cost": 260000, "dev_months": 9, "base_unit_price": 9800, "unit_cost_ratio": 0.36,
        "market_cap_base": 45000, "unlock_month": 432, # 2020年
        "dims": [{"name": "推理精度", "weight": 5}, {"name": "算力能效", "weight": 3}, {"name": "生态兼容", "weight": 2}],
    },
]

# 32 款 1990-2026 中后期技术演进货架（与 68 款原版合为 100 款完整 43 年货架！）
MODERN_CATALOG = [
    # 1990-1999 承上启下（72..180月）
    (68, "XSWP97", "西山文稿 97 桌面版", "西山软件", 0, 1280, [58, 62, 65], 156, 228),
    (69, "SVGA2M", "彩翼 SVGA 2M 加速卡", "鸿宇显示", 9, 1450, [54, 58, 56], 108, 180),
    (70, "CD4X", "光速 4X 倍速光驱", "华存储", 13, 1800, [56, 54, 55], 120, 192),
    (71, "ISDN64", "捷通 ISDN 64K 专线猫", "海思特通讯", 12, 2600, [62, 60, 58], 144, 216),
    (72, "P2-350", "英特 奔腾 II-350", "英特微电子", 16, 4800, [70, 68, 66], 168, 240),
    (73, "TNT3D", "烈焰 3D 图形加速卡", "鸿宇显示", 9, 2200, [68, 72, 70], 174, 246),
    (74, "ERP99", "金算盘企业财务 ERP", "中科软件", 1, 3400, [66, 70, 64], 180, 276),
    (75, "JIANXIA", "剑侠情缘单机典藏版", "西山互动", 2, 480, [74, 72, 76], 162, 240),
    # 2000-2007 互联网与宽带爆发（192..282月）
    (76, "ADSL-M", "迅驰 ADSL 宽带路由猫", "海思特通讯", 12, 1150, [68, 70, 72], 192, 288),
    (77, "IM2000", "企鹅即时通讯企业版", "南山互联", 17, 1600, [72, 78, 70], 196, 300),
    (78, "P4-2400", "英特 奔腾 4 处理器", "英特微电子", 16, 3900, [76, 75, 74], 204, 288),
    (79, "MP3-256", "爱国者随身数码 MP3", "海淀数码", 4, 980, [70, 74, 72], 216, 300),
    (80, "LCD17", "清影 17寸液晶显示器", "长成微机", 7, 2800, [75, 76, 74], 228, 324),
    (81, "MMO2004", "江湖风云大型网游包", "创世互动", 2, 860, [78, 80, 79], 240, 336),
    (82, "DUALCORE", "超微 速龙双核处理器", "超微半导体", 16, 4200, [82, 80, 79], 258, 348),
    (83, "PORTAL06", "中关村门户建站套件", "星浪互联", 17, 2900, [78, 76, 77], 264, 360),
    # 2008-2015 智能手机与移动互联（288..384月）
    (84, "SMART-G1", "幻影触控智能手机 1代", "海淀无线", 18, 3200, [78, 76, 80], 288, 372),
    (85, "NETBOOK", "轻翼超极本移动办公机", "长成微机", 15, 4400, [80, 82, 79], 300, 384),
    (86, "MI-PHONE", "发烧国民智能手机 Pro", "新锐智造", 18, 2100, [84, 83, 86], 324, 408),
    (87, "PAD-HD", "悦读高清平板电脑", "海淀数码", 18, 2800, [82, 80, 81], 330, 420),
    (88, "MOBILE-G", "指尖传奇手游发行权", "西山互动", 2, 1350, [84, 86, 85], 342, 432),
    (89, "CLOUD-V1", "飞天企业云主机集群", "云起科技", 19, 5400, [85, 84, 82], 354, 468),
    (90, "4G-MATE", "昆仑 4G 全网通旗舰机", "昆仑终端", 18, 3800, [88, 86, 87], 366, 456),
    (91, "SSD-512", "闪速 NVMe 固态硬盘", "华存储", 8, 1250, [86, 88, 85], 378, 480),
    # 2016-2026 云计算、自主芯片与 AI 大模型（396..515月）
    (92, "BIGDATA", "星河大数据风控中台", "云起科技", 19, 6800, [88, 89, 86], 396, 516),
    (93, "RTX-GPU", "光追旗舰图形计算卡", "鸿宇显示", 9, 5600, [90, 92, 89], 408, 516),
    (94, "5G-FLAG", "昆仑 5G 折叠旗舰手机", "昆仑终端", 18, 6200, [92, 91, 90], 426, 516),
    (95, "LOONG-CPU", "龙芯自主桌面处理器", "中科微电", 16, 4900, [89, 90, 88], 438, 516),
    (96, "CLOUD-AI", "智算弹性云训练平台", "云起科技", 19, 8400, [92, 93, 91], 450, 516),
    (97, "LLM-API", "千问通用大模型企业版", "海淀智谱", 20, 7600, [94, 92, 93], 468, 516),
    (98, "AI-GPU9", "星辰级 AI 算力加速卡", "中科智算", 20, 12800, [96, 94, 95], 480, 516),
    (99, "AGENT-OS", "全栈自主 AI 智能体工作站", "中关村先锋", 20, 14500, [98, 96, 97], 492, 516),
]


def build_events_and_milestones() -> dict:
    events = [
        {
            "id": "ev_1984_rd_wave", "year": 1984, "month": 4, "category_id": 0, "sector_boost": 0.10,
            "unlock_feature": "research",
            "title": "中关村自主研发浪潮 · 研发中心启幕",
            "desc": "单靠倒卖代理终究受制于人！高校院所的青年程序员纷纷在中关村支起机房写代码，你的团队正式具备自主立项能力，顶部【研发中心】全面解锁！",
            "choices": [
                {"label": "购置 286 开发机与编译手册（-¥6,000 · 研发效率永久+4% · 声望+4）", "cash": -6000, "rep": 4, "rd_perm": 0.04},
                {"label": "借用高校机房起步节省现金（+¥5,000 · 声望+2）", "cash": 5000, "rep": 2, "sales_temp": 0.05},
            ],
        },
        {
            "id": "ev_1984_street", "year": 1984, "month": 6, "category_id": 0, "sector_boost": 0.18,
            "title": "中关村“电子一条街”热潮初起",
            "desc": "海淀南路至白颐路两侧涌现数十家民办科技公司，高校与科研院所微机采购需求井喷。你决定如何借势破局？",
            "choices": [
                {"label": "重金投放海淀宣传横幅（-¥12,000 · 声望+8 · 下季销量暴涨）", "cash": -12000, "rep": 8, "sales_temp": 0.20},
                {"label": "低调深耕高校关系（声望+3 · 稳健增长）", "cash": 0, "rep": 3, "sales_temp": 0.06},
            ],
        },
        {
            "id": "ev_1985_salon", "year": 1985, "month": 4, "category_id": 3, "sector_boost": 0.12,
            "unlock_feature": "rivalry",
            "title": "海淀企业家茶话会 · 行业竞合启幕",
            "desc": "随着中关村企业陆续崛起，友商之间的渠道碰撞与行业合作日渐频繁。底部【商战外交】正式开放，可登门拜访友商掌门结盟或刺探市场景气！",
            "choices": [
                {"label": "做东举办中关村同业联谊会（-¥8,000 · 声望+6 · 渠道永久+3%）", "cash": -8000, "rep": 6, "sales_perm": 0.03},
                {"label": "专注自家柜台稳抓回款（+¥12,000 · 声望+2）", "cash": 12000, "rep": 2, "sales_temp": 0.08},
            ],
        },
        {
            "id": "ev_1986_factory_zone", "year": 1986, "month": 1, "category_id": 7, "sector_boost": 0.14,
            "unlock_feature": "factory",
            "title": "海淀电子产业基地招商 · 生产工厂解锁",
            "desc": "中关村周边电子组装与板卡配套日趋成熟，顶部【生产工厂】正式开放！租建工业制造基地不仅可让自研硬件降本量产，还能承接中关村 OEM 代工赚取实业现金流！",
            "choices": [
                {"label": "申请海淀实业技改贴息补贴（+¥18,000 · 声望+4）", "cash": 18000, "rep": 4, "sales_temp": 0.06},
                {"label": "提前采购 SMT 焊接测试仪（-¥10,000 · 研发永久+4% · 声望+6）", "cash": -10000, "rep": 6, "rd_perm": 0.04},
            ],
        },
        {
            "id": "ev_1986_pc_boom", "year": 1986, "month": 4, "category_id": 11, "sector_boost": 0.22,
            "title": "国产微机与汉卡热销全国",
            "desc": "部委办公自动化工程启动，汉字处理软件与 286 微机出现结构性缺货，一批渠道商愿意预付定金锁货。",
            "choices": [
                {"label": "承接渠道商预付备货（+¥28,000 · 声望+4）", "cash": 28000, "rep": 4, "sales_temp": 0.10},
                {"label": "将利润反哺研发奖金（-¥8,000 · 全员忠诚+10）", "cash": -8000, "rep": 3, "loyalty_all": 10},
            ],
        },
        {
            "id": "ev_1987_ip_war", "year": 1987, "month": 3, "category_id": 2, "sector_boost": -0.06,
            "unlock_feature": "espionage_law",
            "title": "中关村版权暗战与知识产权法务潮",
            "desc": "随着软硬件销量井喷，盗版软盘、挖角窃密与恶性竞争开始在海淀抬头！底部正式升级为【商战法务】，解锁企业反间谍防火墙、定向猎头渗透与海淀法院维权诉讼！",
            "choices": [
                {"label": "聘请海淀律所起草保密制度（-¥12,000 · 声望+8 · 全员忠诚+6）", "cash": -12000, "rep": 8, "loyalty_all": 6},
                {"label": "以战养战强化市场情报网（-¥8,000 · 声望+4 · 下季销量+10%）", "cash": -8000, "rep": 4, "sales_temp": 0.10},
            ],
        },
        {
            "id": "ev_1988_zone", "year": 1988, "month": 5, "category_id": 11, "sector_boost": 0.25,
            "title": "北京市新技术产业开发试验区正式挂牌",
            "desc": "国家正式批准设立中关村新技术产业开发试验区，“三减三免”税收优惠落地，高新技术企业迎来政策红利！",
            "choices": [
                {"label": "申请高新企业退税补贴（+¥65,000 · 声望+6）", "cash": 65000, "rep": 6, "sales_temp": 0.12},
                {"label": "发起中关村技术标准联盟（-¥15,000 · 声望+14 · 研发提速）", "cash": -15000, "rep": 14, "rd_perm": 0.05},
            ],
        },
        {
            "id": "ev_1990_tight", "year": 1990, "month": 3, "category_id": 12, "sector_boost": -0.15,
            "title": "宏观信贷收紧与进口关税调整",
            "desc": "市场流动性短期趋紧，部分激进扩张的小微代理商资金链断裂，中关村街头出现低价清仓潮。",
            "choices": [
                {"label": "逆周期稳现金流（压缩开支 +¥20,000）", "cash": 20000, "rep": 0, "sales_temp": -0.05},
                {"label": "趁机低价收购同业客户渠道（-¥35,000 · 声望+10 · 渠道+5%）", "cash": -35000, "rep": 10, "sales_perm": 0.05},
            ],
        },
        {
            "id": "ev_1990_stock_exchange", "year": 1990, "month": 12, "category_id": 0, "sector_boost": 0.22,
            "unlock_feature": "stock_market",
            "title": "沪深证券交易所鸣锣开市 · 科创股市解锁",
            "desc": "1990 年底上海与深圳证券交易所先后正式鸣锣开业！底部【银行信贷】华丽升级为【科创股市】，首批 6 只中关村科技股正式挂牌交易，后续将随年代持续扩容！",
            "choices": [
                {"label": "设立企业证券投资专户研究行情（-¥10,000 · 声望+6）", "cash": -10000, "rep": 6, "sales_temp": 0.08},
                {"label": "坚守主业实干观望资本风云（+¥20,000 · 全员忠诚+6）", "cash": 20000, "rep": 3, "loyalty_all": 6},
            ],
        },
        {
            "id": "ev_1992_spring", "year": 1992, "month": 4, "category_id": 0, "sector_boost": 0.30,
            "unlock_feature": "ipo",
            "title": "1992 南巡春风与股份制上市浪潮",
            "desc": "市场经济春风吹遍神州，全国民营企业与体制内精英纷纷涌入中关村！股份制改造全面提速，【企业敲钟 IPO 上市】通道正式开放！",
            "choices": [
                {"label": "大举扩招并举办中关村新品发布会（-¥40,000 · 声望+12 · 销量+22%）", "cash": -40000, "rep": 12, "sales_temp": 0.22},
                {"label": "顺势提价扩大利润率（+¥90,000 · 声望+4）", "cash": 90000, "rep": 4, "sales_temp": 0.08},
            ],
        },
        {
            "id": "ev_1995_win95", "year": 1995, "month": 9, "category_id": 9, "sector_boost": 0.28,
            "title": "图形视窗时代降临 · 跨国巨头压境",
            "desc": "海外图形操作系统与办公套件大举入华，本土 DOS 软件与传统汉卡面临生死转型，唯有拥抱图形界面与多媒体方能突围！",
            "choices": [
                {"label": "砸重金升级图形化研发引擎（-¥80,000 · 研发效率永久+8% · 声望+10）", "cash": -80000, "rep": 10, "rd_perm": 0.08},
                {"label": "联合国产软件厂商共抗外敌（-¥25,000 · 全员忠诚+12 · 声望+8）", "cash": -25000, "rep": 8, "loyalty_all": 12},
            ],
        },
        {
            "id": "ev_1998_web_dawn", "year": 1998, "month": 6, "category_id": 12, "sector_boost": 0.25,
            "title": "拨号上网热潮与第一代门户诞生",
            "desc": "56K Modem 轰鸣声响彻高校宿舍，海淀黄庄出现首批网吧与风险投资机构，互联网浪潮呼啸而至！",
            "choices": [
                {"label": "设立互联网前瞻孵化小组（-¥60,000 · 声望+10 · 研发+5%）", "cash": -60000, "rep": 10, "rd_perm": 0.05},
                {"label": "狂卖 Modem 与多媒体整机收割红利（+¥150,000）", "cash": 150000, "rep": 3, "sales_temp": 0.15},
            ],
        },
        {
            "id": "ev_2000_dotcom", "year": 2000, "month": 5, "category_id": 17, "sector_boost": -0.22,
            "title": "2000 科网泡沫震荡 · 互联网赛道解锁",
            "desc": "纳斯达克科技股剧烈回调，烧钱无营收的网站纷纷倒下；但拥有扎实造血能力的科技企业迎来绝佳并购与人才抄底窗口！",
            "choices": [
                {"label": "稳守实业现金流并吸纳外溢人才（-¥50,000 · 全员忠诚+10 · 声望+8）", "cash": -50000, "rep": 8, "loyalty_all": 10},
                {"label": "趁低潮重仓布局互联网与即时通讯（-¥120,000 · 渠道永久+6% · 声望+12）", "cash": -120000, "rep": 12, "sales_perm": 0.06},
            ],
        },
        {
            "id": "ev_2003_online", "year": 2003, "month": 5, "category_id": 17, "sector_boost": 0.30,
            "title": "线上办公、电商与网游逆势爆发",
            "desc": "线下电子卖场客流短暂受阻，但宽带普及、在线通讯与网络游戏迎来历史性爆发拐点！",
            "choices": [
                {"label": "迅速铺设全国线上直销体系（-¥90,000 · 渠道永久+8% · 声望+8）", "cash": -90000, "rep": 8, "sales_perm": 0.08},
                {"label": "捐赠远程办公软件支援抗疫（-¥50,000 · 声望+18 · 全员忠诚+10）", "cash": -50000, "rep": 18, "loyalty_all": 10},
            ],
        },
        {
            "id": "ev_2008_mobile", "year": 2008, "month": 8, "category_id": 18, "sector_boost": 0.28,
            "title": "北京盛会与 3G 智能手机黎明",
            "desc": "中关村科技之光惊艳世界，电容触控智能手机正式登场，【智能手机与移动终端】万亿级新赛道全面解锁！",
            "choices": [
                {"label": "重资卡位智能手机供应链（-¥180,000 · 研发+6% · 声望+12）", "cash": -180000, "rep": 12, "rd_perm": 0.06},
                {"label": "借盛会东风大促数码与软件（+¥280,000 · 声望+6）", "cash": 280000, "rep": 6, "sales_temp": 0.18},
            ],
        },
        {
            "id": "ev_2013_cloud", "year": 2013, "month": 6, "category_id": 19, "sector_boost": 0.32,
            "title": "4G 移动大爆炸与云计算元年",
            "desc": "移动支付、手游与企业上云席卷全国，中关村软件园成为全球瞩目的创新高地，【云计算与大数据平台】正式解锁！",
            "choices": [
                {"label": "自建企业级云计算数据中心（-¥260,000 · 渠道+8% · 研发+6%）", "cash": -260000, "rep": 12, "sales_perm": 0.08, "rd_perm": 0.06},
                {"label": "主攻移动终端与爆款手游发行（+¥420,000 · 声望+8）", "cash": 420000, "rep": 8, "sales_temp": 0.20},
            ],
        },
        {
            "id": "ev_2018_supply", "year": 2018, "month": 7, "category_id": 16, "sector_boost": 0.18,
            "title": "核心器件供应链博弈 · 自主可控号角",
            "desc": "外部芯片与工业软件断供警钟敲响，国产替代从口号变为刚需，资本与政企订单全面向自主核心技术倾斜！",
            "choices": [
                {"label": "启动“备胎计划”自主芯片专项（-¥350,000 · 研发永久+10% · 声望+16）", "cash": -350000, "rep": 16, "rd_perm": 0.10},
                {"label": "扩大国产替代政企集采交付（+¥500,000 · 声望+6）", "cash": 500000, "rep": 6, "sales_temp": 0.15},
            ],
        },
        {
            "id": "ev_2020_ai", "year": 2020, "month": 4, "category_id": 20, "sector_boost": 0.35,
            "title": "智能算力纪元 · 大模型与 AI 芯片解锁",
            "desc": "数字化转型全面提速，【大模型与 AI 算力芯片】终极赛道解锁，中关村海淀再次站在全球人工智能浪潮最前沿！",
            "choices": [
                {"label": "All-in 万卡智算集群与大模型自研（-¥500,000 · 研发+10% · 声望+15）", "cash": -500000, "rep": 15, "rd_perm": 0.10},
                {"label": "聚焦行业垂直 AI 算力交付变现（+¥800,000 · 声望+8）", "cash": 800000, "rep": 8, "sales_temp": 0.22},
            ],
        },
        {
            "id": "ev_2024_agi", "year": 2024, "month": 3, "category_id": 20, "sector_boost": 0.40,
            "title": "通用智能体（Agent）产业爆发",
            "desc": "AI 智能体深入千行百业，国产算力与开源大模型走向世界舞台，四十载中关村创业传奇迎来巅峰冲刺！",
            "choices": [
                {"label": "发布开源生态引领行业标准（-¥300,000 · 声望拉满 · 销量+30%）", "cash": -300000, "rep": 25, "sales_temp": 0.30},
                {"label": "全球化商业冲刺冲击千亿市值（+¥1,200,000 · 声望+10）", "cash": 1200000, "rep": 10, "sales_temp": 0.20},
            ],
        },
    ]

    milestones = [
        {"id": "ms_first_team", "title": "聚贤起步", "desc": "招募至少 2 名核心人才", "reward_cash": 15000, "reward_rep": 3},
        {"id": "ms_first_product", "title": "自主破冰", "desc": "成功研发并上市首款自研软硬件产品", "reward_cash": 35000, "reward_rep": 6},
        {"id": "ms_million_club", "title": "中关村百万富翁", "desc": "公司净资产突破 ¥1,000,000", "reward_cash": 80000, "reward_rep": 8},
        {"id": "ms_own_tower", "title": "海淀置业地主", "desc": "全款买断至少 1 座中关村地标写字楼", "reward_cash": 100000, "reward_rep": 10},
        {"id": "ms_ace_product", "title": "一代神作", "desc": "研发出三维加权评分 ≥ 85 分的王牌自研产品", "reward_cash": 120000, "reward_rep": 12},
        {"id": "ms_stock_profit", "title": "科创股神", "desc": "在科创股市累计实现股票投资盈利超过 ¥100,000", "reward_cash": 80000, "reward_rep": 6},
        {"id": "ms_spy_law", "title": "商战老手", "desc": "成功完成至少 1 次情报刺探或赢得 1 场知识产权诉讼", "reward_cash": 60000, "reward_rep": 6},
        {"id": "ms_ipo", "title": "敲钟上市", "desc": "带领公司成功 IPO 上市登陆主板/科创板", "reward_cash": 300000, "reward_rep": 15},
        {"id": "ms_ten_million", "title": "千万级科技领军", "desc": "公司净资产突破 ¥10,000,000", "reward_cash": 250000, "reward_rep": 12},
        {"id": "ms_empire", "title": "中关村千亿传奇", "desc": "公司净资产突破 ¥100,000,000 或走完 43 年时代长河", "reward_cash": 1000000, "reward_rep": 20},
    ]
    return {"events": events, "milestones": milestones}


def build_all():
    OUT_DATA.mkdir(parents=True, exist_ok=True)
    raw = json.loads(ARCHAEOLOGY_JSON.read_text(encoding="utf-8"))

    # 1. protagonists.json
    protagonists = [
        {"id": "heir", "title": "海外传承创业家", "tag": "轻松开局", "cash": 200000, "debt": 0, "debt_monthly_rate": 0.0, "reputation": 22, "rd_bonus": 0.0, "sales_bonus": 0.05, "bio": raw["protagonists"][0]["bio"], "accent_color": "#2A9D8F"},
        {"id": "speculator", "title": "南下商海实业客", "tag": "标准开局", "cash": 100000, "debt": 0, "debt_monthly_rate": 0.0, "reputation": 14, "rd_bonus": 0.0, "sales_bonus": 0.12, "bio": raw["protagonists"][1]["bio"], "accent_color": "#E9A03B"},
        {"id": "tsinghua", "title": "海淀高校技术才女", "tag": "研发特长", "cash": 35000, "debt": 0, "debt_monthly_rate": 0.0, "reputation": 16, "rd_bonus": 0.18, "sales_bonus": 0.0, "bio": raw["protagonists"][2]["bio"], "accent_color": "#3B82F6"},
        {"id": "researcher", "title": "院所辞职技术骨干", "tag": "低息贷款", "cash": 50000, "debt": 50000, "debt_monthly_rate": 0.006, "reputation": 12, "rd_bonus": 0.12, "sales_bonus": 0.04, "bio": raw["protagonists"][3]["bio"], "accent_color": "#8B5CF6"},
        {"id": "comeback", "title": "背水一战老商海", "tag": "硬核还债", "cash": 25000, "debt": 100000, "debt_monthly_rate": 0.014, "reputation": 8, "rd_bonus": 0.05, "sales_bonus": 0.18, "bio": raw["protagonists"][4]["bio"], "accent_color": "#EF4444"},
    ]
    (OUT_DATA / "protagonists.json").write_text(json.dumps({"protagonists": protagonists}, ensure_ascii=False, indent=2), encoding="utf-8")

    # 2. categories.json (16 原版 + 4 现代 = 20 大品类，按历史代际逐步开放，1984-01 仅开放 3 个经典起步赛道)
    CATEGORY_UNLOCK_MONTH = {
        0: 0,    # 1984-01 文字处理/办公软件
        1: 0,    # 1984-01 财务管理软件
        7: 0,    # 1984-01 外设/打印/机械硬件
        3: 12,   # 1985-01 应用工具软件
        8: 12,   # 1985-01 软盘/磁盘驱动器
        2: 24,   # 1986-01 游戏软件
        9: 24,   # 1986-01 显示卡/图形卡
        11: 24,  # 1986-01 汉卡/排版卡
        5: 48,   # 1988-01 工业程控/系统软件
        10: 48,  # 1988-01 通讯/声网卡
        4: 72,   # 1990-01 多媒体/教育软件
        12: 72,  # 1990-01 调制解调器(Modem)
        13: 96,  # 1992-01 光驱/大容量存储
        15: 96,  # 1992-01 主板
        6: 120,  # 1994-01 专家AI智能软件
        16: 120, # 1994-01 CPU芯片/主机
    }
    categories = []
    for c in raw["categories"]:
        if c["id"] == 14:
            continue
        is_hw = c["id"] >= 7
        base_dev_cost = int(round(c["coeff"] * 12000 + c["w4"] * 180))
        dev_months = max(3, min(10, int(round(2 + c["coeff"] * 1.1))))
        base_price = int(round(c["coeff"] * (720 if is_hw else 420)))
        categories.append({
            "id": c["id"], "name": c["label"], "kind": "hardware" if is_hw else "software",
            "coeff": c["coeff"], "dev_cost": base_dev_cost, "dev_months": dev_months,
            "base_unit_price": base_price, "unit_cost_ratio": 0.46 if is_hw else 0.16,
            "market_cap_base": c["market_cap_base"], "dims": c["dims"],
            "unlock_month": CATEGORY_UNLOCK_MONTH.get(c["id"], 24),
        })
    categories.extend(MODERN_CATEGORIES)
    (OUT_DATA / "categories.json").write_text(json.dumps({"categories": categories}, ensure_ascii=False, indent=2), encoding="utf-8")

    # 3. catalog_products.json (68 原版 + 32 现代 = 100 款横跨 43 年按年份渐进释放与准时淘汰货架)
    # 1984-01 首发仅开放 6 款最具代表性的起步经典（绝不一股脑全部堆出），其余 62 款按技术代际均匀铺开至 1996 年
    STARTER_PIDS_1984 = {31, 55, 58, 59, 61, 63}
    dos_list = list(raw["catalog_products_68"])
    non_starters = [p for p in dos_list if p["pid"] not in STARTER_PIDS_1984]
    non_starters.sort(key=lambda x: (x["release_month"], sum(x["stats"]), x["pid"]))
    rel_map = {}
    for pid_s in STARTER_PIDS_1984:
        rel_map[pid_s] = 0
    for idx_ns, p_ns in enumerate(non_starters):
        # 从第 2 月（1984-03）起平均每 ~2.3 个月陆续释放 1 款，横跨 1984–1996（月 2..146），衔接 1993–2025 现代货架
        rel_map[p_ns["pid"]] = 2 + int(round(idx_ns * (144.0 / max(1, len(non_starters) - 1))))

    catalog = []
    code_sanitize = {"CCDOS": "ZGDOS", "WRDSTAR": "WORDX", "WPS1.0": "XSWP1"}
    for p in dos_list:
        cat_id = infer_catalog_category(p["pid"], p["name"])
        display_name, vendor = map_product_display(p["name"])
        base_p = int(round(p["base_price"]))
        sign_fee = max(4000, int(round(base_p * 3.2 / 500.0)) * 500)
        rel_m = rel_map[p["pid"]]
        lifespan = 48 if p["pid"] in STARTER_PIDS_1984 else (42 + (p["pid"] % 3) * 6)
        catalog.append({
            "pid": p["pid"], "code": code_sanitize.get(p["name"], p["name"]), "name": display_name, "vendor": vendor,
            "category_id": cat_id, "cost_price": base_p, "wholesale_price": int(round(base_p * 1.3)),
            "retail_price": int(round(base_p * 1.5)), "max_price": int(round(base_p * 2.0)),
            "sign_fee": sign_fee, "stats": p["stats"], "quality": int(round(sum(p["stats"]) / 3.0)),
            "release_month": rel_m, "retire_month": rel_m + lifespan,
        })
    for pid, code, dname, vendor, cat_id, base_p, stats, rel, ret in MODERN_CATALOG:
        sign_fee = max(6000, int(round(base_p * 3.0 / 500.0)) * 500)
        catalog.append({
            "pid": pid, "code": code, "name": dname, "vendor": vendor,
            "category_id": cat_id, "cost_price": base_p, "wholesale_price": int(round(base_p * 1.3)),
            "retail_price": int(round(base_p * 1.5)), "max_price": int(round(base_p * 2.0)),
            "sign_fee": sign_fee, "stats": stats, "quality": int(round(sum(stats) / 3.0)),
            "release_month": rel, "retire_month": ret,
        })
    (OUT_DATA / "catalog_products.json").write_text(json.dumps({"products": catalog}, ensure_ascii=False, indent=2), encoding="utf-8")

    # 4. city_map.json —— 宏大 36×36 中关村科创大都市沙盘（5 大片区 + 4纵4横零死胡同闭环主干道 + 14 座经典地标 + 8 块可购储备空地）
    cols, rows = 36, 36
    # bid 编码约定：
    # 32=绿地草坪, 31=生态湖泊水面, 41=南北向柏油大道, 42=东西向柏油大道, 53=十字/T字斑马线路口,
    # 59=中关村双螺旋标志雕塑广场, 61=商办低矮配套街区, 62=高校/科研园区低层建筑, 63=工业仓储配套低层, 64=商业小铺与步行广场,
    # 65=可拍购储备空地(2×2), 1..4=工业基地地标, 11..28=写字楼/卖场/科研地标
    cells = [[[32, 0] for _ in range(cols)] for _ in range(rows)]

    # 4a. 四纵四横核心主干道（col 5, 13, 21, 29 & row 5, 13, 21, 29）+ 外环连通辅路，组成零死胡同闭环科技城路网
    v_roads = {5, 13, 21, 29}
    h_roads = {5, 13, 21, 29}
    for r in range(1, rows - 1):
        for c in v_roads:
            cells[r][c] = [41, 0]
    for c in range(1, cols - 1):
        for r in h_roads:
            cells[r][c] = [42, 0]
    # 外环连通线段（连接 5..29，彻底消除死胡同让车流与自行车潮顺畅循环）
    for c in range(5, 30):
        cells[1][c] = [42, 0]
        cells[34][c] = [42, 0]
    for r in range(5, 30):
        cells[r][1] = [41, 0]
        cells[r][34] = [41, 0]
    # 所有道路交汇点设为斑马线路口 (53)
    for r in range(1, rows - 1):
        for c in range(1, cols - 1):
            if cells[r][c][0] in (41, 42):
                has_v = (r > 0 and cells[r - 1][c][0] in (41, 42, 53)) or (r < rows - 1 and cells[r + 1][c][0] in (41, 42, 53))
                has_h = (c > 0 and cells[r][c - 1][0] in (41, 42, 53)) or (c < cols - 1 and cells[r][c + 1][0] in (41, 42, 53))
                if has_v and has_h:
                    cells[r][c] = [53, 0]

    # 4b. 三处生态水系公园：西北角海淀公园大湖、东北角未名学府湖区、东南角昆玉河生态湿地
    for (c, r) in ((2, 2), (3, 2), (4, 2), (2, 3), (3, 3), (4, 3), (2, 4), (3, 4)):
        cells[r][c] = [31, 0]
    for (c, r) in ((30, 2), (31, 2), (32, 2), (33, 2), (31, 3), (32, 3), (33, 3), (31, 4)):
        cells[r][c] = [31, 0]
    for (c, r) in ((31, 31), (32, 31), (31, 32), (32, 32)):
        cells[r][c] = [31, 0]

    # 4c. 标志性中关村「生命」双螺旋雕塑广场（位于中关村十字核心 (11,14)，c-r=-3 黄金通廊 1984-2026 永久零遮挡！）
    cells[14][11] = [59, 0]

    block_defs = {}
    for b in raw["blocks_36"]:
        bid = b["block_id"]
        kind = "factory" if b["type"] == 0 else ("office" if b["type"] == 1 else ("road" if bid in (41, 42, 53) else ("empty" if bid == 32 else ("park" if bid in (31, 33, 34, 35) else "landmark"))))
        block_defs[str(bid)] = {
            "block_id": bid, "width": 2 if (1 <= bid <= 28) else b["width"], "height": 2 if (1 <= bid <= 28) else b["height"], "kind": kind,
            "area": b["area_or_val"], "capacity": b["capacity"],
            "monthly_rent": max(1200, b["rent"] * 3) if b["rent"] > 0 else 0,
            "buy_price": max(40000, b["buy_price"] * 45) if b["buy_price"] > 0 else 0,
            "floors": b["floors"],
        }
    for ctx_bid, ctx_kind in [(61, "context_cbd"), (62, "context_rd"), (63, "context_factory"), (64, "context_mall")]:
        block_defs[str(ctx_bid)] = {"block_id": ctx_bid, "width": 1, "height": 1, "kind": ctx_kind, "area": 1, "capacity": 0, "monthly_rent": 0, "buy_price": 0, "floors": 3}
    block_defs["65"] = {"block_id": 65, "width": 2, "height": 2, "kind": "vacant_plot", "area": 4, "capacity": 0, "monthly_rent": 0, "buy_price": 95000, "floors": 0}

    # 14 座经典地标精准落位于 36×36 科创城核心片区（每座占独立临街 2×2 大地块，间距 ≥7-8 格，宏大舒展零遮挡）
    # 原创商业级中关村 14 座地标大厦命名表（全面脱离 1996 DOS 老版楼名）
    ORIGINAL_LANDMARK_NAMES = {
        0:  "硅街电子城",
        1:  "海淀创业小楼",
        2:  "西郊微电子工场",
        3:  "燕园智研大厦",
        4:  "昆仑实业大厦",
        5:  "知春商办中心",
        6:  "星火数码广场",
        7:  "京华科技商厦",
        8:  "海淀科贸大楼",
        9:  "学院路创新中心",
        10: "环宇科创中心",
        11: "凌云商业广场",
        12: "天枢科技广场",
        13: "永丰精密制造园",
    }

    # (col, row, bid, zone_type, zone_label, district, floors, mrent, bprice, scap, stcap, open_year)
    LANDMARK_MASTER = {
        # 🛍️ 东南核心商业电子卖场金三角
        0:  (15, 15, 14, "mall",      "商业卖场用地", "mall_zone",       12, 4600, 380000, 240, 48,  1984), # 硅街电子城
        6:  (15, 23, 17, "mall",      "商业卖场用地", "mall_zone",       17, 5800, 510000, 285, 85,  1990), # 星火数码广场
        7:  (23, 15, 24, "mall",      "商业卖场用地", "mall_zone",       24, 6800, 620000, 320, 120, 1993), # 京华科技商厦
        11: (23, 23, 26, "mall",      "商业卖场用地", "mall_zone",       25, 7200, 660000, 340, 125, 1996), # 凌云商业广场
        12: (15, 7,  28, "mall",      "商业卖场用地", "mall_zone",       26, 7600, 700000, 360, 130, 1996), # 天枢科技广场
        # 🔬 东北学院路高校科研软件园（毗邻高校与未名湖）
        3:  (15, 2,  22, "rd_office", "科研办公写字楼", "rd_zone",        18, 4200, 360000, 0,   95,  1984), # 燕园智研大厦
        9:  (23, 7,  23, "rd_office", "科研办公写字楼", "rd_zone",        22, 4800, 420000, 0,   125, 1987), # 学院路创新中心
        # 🏢 中央海淀创业商办大道（居中辐射全城）
        1:  (7,  7,  12, "mixed",     "综合商办写字楼", "cbd_zone",        8, 1800, 160000, 85,  24,  1984), # 海淀创业小楼（起步 HQ）
        5:  (7,  15, 15, "mixed",     "综合商办写字楼", "cbd_zone",       14, 3400, 290000, 145, 72,  1984), # 知春商办中心
        8:  (7,  23, 16, "mixed",     "综合商办写字楼", "cbd_zone",       16, 4000, 340000, 165, 80,  1984), # 海淀科贸大楼
        4:  (7,  2,  21, "mixed",     "综合商办写字楼", "cbd_zone",       20, 5200, 460000, 195, 100, 1987), # 昆仑实业大厦
        10: (2,  7,  25, "mixed",     "综合商办写字楼", "cbd_zone",       22, 6200, 560000, 230, 110, 1993), # 环宇科创中心
        # 🏭 西侧海淀电子工业制造基地（与商业/科研区严格隔离）
        2:  (2,  15, 2,  "factory",   "工业制造基地", "industrial_zone",  4, 2600, 210000, 0,   42,  1984), # 西郊微电子工场
        13: (2,  23, 3,  "factory",   "工业制造基地", "industrial_zone",  5, 3800, 300000, 0,   60,  1990), # 永丰精密制造园
    }

    for lid, spec in LANDMARK_MASTER.items():
        lc, lr, lbid, ztype, zlabel, dist, flr, mrent, bprice, scap, stcap, oyear = spec
        if str(lbid) not in block_defs:
            block_defs[str(lbid)] = {
                "block_id": lbid, "width": 2, "height": 2,
                "kind": "factory" if ztype == "factory" else "office",
                "area": 4, "capacity": stcap,
                "monthly_rent": mrent, "buy_price": bprice, "floors": flr,
            }

    landmarks = []
    occupied_lm_cells = set()
    for bldg in raw["buildings"]:
        lid = bldg["id"]
        spec = LANDMARK_MASTER.get(lid)
        if not spec:
            continue
        lc, lr, lbid, ztype, zlabel, dist, flr, mrent, bprice, scap, stcap, oyear = spec
        # 写入 2×2 地标占位（左上角 sub=0，其余 3 格 sub=1）
        for dr in range(2):
            for dc in range(2):
                cells[lr + dr][lc + dc] = [lbid, 0 if (dr == 0 and dc == 0) else 1]
                occupied_lm_cells.add((lc + dc, lr + dr))
        f_cap = (480 if lid == 2 else 680) if ztype == "factory" else 0
        landmarks.append({
            "id": lid, "name": ORIGINAL_LANDMARK_NAMES.get(lid, bldg["name"]), "col": lc, "row": lr,
            "block_id": lbid, "width": 2, "height": 2,
            "zone_type": ztype, "zone_label": zlabel, "district": dist, "floors": flr,
            "staff_capacity": stcap, "store_capacity": scap, "factory_capacity": f_cap,
            "monthly_rent": mrent, "buy_price": bprice, "open_year": oyear,
            "prestige": min(96, 35 + flr * 2),
            "is_vacant_plot": False,
        })

    # 4c2. 8 块遍布中关村五大片区的可拍购储备空地（支持囤地升值 + 自主选型开工自建大楼！）
    # (id, name, col, row, zone_type, zone_label, district, open_year, land_price, build_cost, floors, scap, stcap, fcap)
    VACANT_PLOTS = [
        (14, "海淀北路储备地",     10, 2,  "mixed",     "商办储备空地", "cbd_zone",        1984, 95000,  65000,  16, 175, 88,  0),
        (15, "学院路科研储备地",   23, 2,  "rd_office", "科研储备空地", "rd_zone",         1984, 115000, 75000,  20, 0,   115, 0),
        (16, "西区制造园储备地",   2,  30, "factory",   "工业储备空地", "industrial_zone", 1985, 105000, 70000,  6,  0,   72,  760),
        (17, "中关村东路商业空地", 30, 15, "mall",      "商业储备空地", "mall_zone",       1986, 140000, 90000,  22, 310, 110, 0),
        (18, "知春路南区储备地",   15, 30, "mixed",     "商办储备空地", "south_tech_zone", 1988, 155000, 95000,  22, 220, 115, 0),
        (19, "上地产业园储备地",   7,  30, "factory",   "工业储备空地", "industrial_zone", 1990, 165000, 105000, 8,  0,   92,  880),
        (20, "五道口科创空地",     30, 7,  "rd_office", "科研储备空地", "rd_zone",         1992, 185000, 115000, 24, 0,   140, 0),
        (21, "中关村未来城地王",   23, 30, "mixed",     "旗舰储备空地", "south_tech_zone", 1996, 240000, 145000, 28, 360, 160, 0),
    ]
    for (vid, vname, vc, vr, vzt, vzl, vdist, voy, vlp, vbc, vflr, vscap, vstcap, vfcap) in VACANT_PLOTS:
        for dr in range(2):
            for dc in range(2):
                cells[vr + dr][vc + dc] = [65, 0 if (dr == 0 and dc == 0) else 1]
                occupied_lm_cells.add((vc + dc, vr + dr))
        landmarks.append({
            "id": vid, "name": vname, "col": vc, "row": vr,
            "block_id": 65, "width": 2, "height": 2,
            "zone_type": vzt, "zone_label": vzl, "district": vdist, "floors": vflr,
            "staff_capacity": vstcap, "store_capacity": vscap, "factory_capacity": vfcap,
            "monthly_rent": 0, "buy_price": vlp, "build_cost": vbc, "open_year": voy,
            "prestige": min(98, 42 + vflr * 2),
            "is_vacant_plot": True,
        })

    # 4d. 在各超级街区的非地标空闲格点缀雅致低矮街区配套建筑（保留广阔绿化与南/东科创拓展留白）
    CONTEXT_SLOTS = [
        # 西区工业配套低层厂房/仓库 (63)
        (2, 18, 63), (4, 17, 63), (2, 26, 63), (4, 25, 63), (4, 32, 63),
        # 海淀商办大道低层社区/院落 (61)
        (10, 8, 61), (6, 11, 61), (10, 18, 61), (6, 19, 61), (10, 26, 61), (2, 10, 61), (11, 31, 61),
        # 学院路科研园低层实验楼/图书馆 (62)
        (19, 3, 62), (19, 9, 62), (27, 9, 62), (27, 3, 62), (32, 10, 62),
        # 东南商业卖场区临街数码小铺 (64)
        (19, 17, 64), (19, 25, 64), (27, 17, 64), (27, 25, 64), (31, 19, 64), (31, 24, 64), (19, 31, 64),
    ]
    for cc, cr, cbid in CONTEXT_SLOTS:
        if 0 <= cc < cols and 0 <= cr < rows and cells[cr][cc][0] == 32 and (cc, cr) not in occupied_lm_cells:
            cells[cr][cc] = [cbid, 0]

    (OUT_DATA / "city_map.json").write_text(json.dumps({"cols": cols, "rows": rows, "blocks": block_defs, "landmarks": landmarks, "grid": cells}, ensure_ascii=False), encoding="utf-8")

    # 5. companies_talent.json（对手分批创立、人才按真实辈分逐年登场、股票 1990 年底起分批 IPO 挂牌）
    comp_name_override = {"方正园公司": "博雅照排公司"}
    companies = []
    comp_idx = 0
    for comp in raw["companies"]:
        if comp["slot"] in (0, 31, 32): continue
        # 前 8 家初代元老 1984 开局即营业，其余 22 家在 1986-1998 随浪潮分批创立
        if comp_idx < 8:
            fyear = 1984
        elif comp_idx < 14:
            fyear = 1986 + (comp_idx - 8) // 2
        elif comp_idx < 22:
            fyear = 1989 + (comp_idx - 14) // 2
        else:
            fyear = 1993 + (comp_idx - 22) // 2
        tf_id = comp["cid"] % 16
        if tf_id == 14:
            tf_id = 15
        companies.append({
            "id": comp["cid"], "name": comp_name_override.get(comp["name"], comp["name"]), "initial_cash": max(180000, comp["cash_save000"]),
            "reputation": max(20, comp["rep_a"]), "tech_focus": tf_id, "found_year": fyear,
        })
        comp_idx += 1

    # 1984 首发仅放首批活跃人物：普通在野专才进海淀人才市场，传奇名将全部归属各自真实中关村公司（必须通过猎头/高薪挖角！）
    comp_by_id = {c["id"]: c for c in companies}
    # 经典历史人物 -> 真实归属中关村公司映射（cid 对应 companies 中的真实公司 ID）
    LEGEND_EMPLOYER_MAP = {
        4:  (2,  "联合创始人 · 副总裁",   1984), # 万润涛 -> 五通科技公司
        5:  (2,  "常务副总裁",           1984), # 段永基 -> 五通科技公司
        8:  (3,  "创始人 · 总经理",       1984), # 柳志远 -> 思维发展公司
        9:  (3,  "总工程师",             1984), # 倪光华 -> 思维发展公司
        11: (4,  "首席科学家",           1985), # 王先   -> 方正园公司
        27: (5,  "技术总监",             1984), # 吴晓君 -> 大北方电脑公司
        46: (6,  "硬件总师",             1984), # 周克   -> 通信电脑公司
        6:  (7,  "常务董事",             1986), # 沈国钧 -> 海科计算机公司
        10: (8,  "高级副总裁",           1986), # 张玉峰 -> 海华开发公司
        24: (9,  "首席架构师",           1990), # 王志东 -> 新希望电脑公司
        28: (11, "总设计师",             1988), # 裘伯钧 -> 中科软件公司
        29: (11, "研发总监",             1992), # 雷君   -> 中科软件公司
    }
    ROLE_TITLES = {
        "software": "首席软件架构师",
        "hardware": "硬件工程总监",
        "sales": "全国渠道总监",
        "management": "执行副总裁",
    }
    # 1984 首发海淀人才市场普通在野专才（覆盖软件/硬件/销售/管理，绝不含传奇大佬）
    STARTER_MARKET_IDS = {30, 31, 33, 51, 52, 53}
    talents = []
    extra_market_n = 0
    extra_legend_n = 0
    for idx, st in enumerate(raw["fixed_staff"]):
        tid = st["id"]
        role_s = ROLE_NAMES[st["role"] % 4]
        # 柳志远(8)等历史名人也强制标记为传奇名将；所有传奇人物必定供职于自己的公司，不在人才市场！
        is_leg = (st["skill_a"] >= 88 or st["skill_b"] >= 88 or tid in LEGEND_EMPLOYER_MAP)
        if is_leg:
            is_free = False
            if tid in LEGEND_EMPLOYER_MAP:
                emp_cid, emp_title, ayear = LEGEND_EMPLOYER_MAP[tid]
            else:
                # 分配给对应年代的真实中关村公司，并保证登场年份 >= 所在公司创立年份
                raw_cid = (st["company_or_slot"] % len(companies)) + 2
                if raw_cid not in comp_by_id:
                    raw_cid = companies[idx % len(companies)]["id"]
                emp_cid = raw_cid
                emp_title = ROLE_TITLES.get(role_s, "核心合伙人")
                ayear = max(comp_by_id[emp_cid]["found_year"], 1985 + int(round(extra_legend_n * 0.7)))
                extra_legend_n += 1
            emp_comp = comp_by_id.get(emp_cid, companies[0])
            emp_cid = emp_comp["id"]
            emp_name = emp_comp["name"]
            ayear = max(ayear, emp_comp["found_year"])
        else:
            # 普通专才全部进入海淀人才市场（分年代登场），绝不混入传奇人物
            is_free = True
            emp_cid = 0
            emp_name = ""
            emp_title = "自由职业专才"
            if tid in STARTER_MARKET_IDS:
                ayear = 1984
            else:
                ayear = 1985 + extra_market_n * 2
                extra_market_n += 1
        talents.append({
            "id": tid, "name": clean_name(st["name"]), "gender": st["gender"], "age": st["age"],
            "role": role_s, "tech_skill": st["skill_a"], "biz_skill": st["skill_b"],
            "grade": st["grade"], "loyalty": st["loyalty"],
            "monthly_salary": max(480, int(round(st["salary"] * 4.0 / 20.0)) * 20),
            "free_agent": is_free, "employer_cid": emp_cid, "employer_name": emp_name,
            "employer_title": emp_title, "legendary": is_leg, "appear_year": ayear,
        })

    stock_names = [
        "五通科技", "思维数码", "博雅激光", "海科微机", "中科软体",
        "大北汉字", "太极电脑", "海华信息", "通信系统", "新希多媒",
        "码王电子", "广通网络", "长成微机", "五环外设", "启明芯片",
        "金海存储", "华新互联", "远南移动", "八达岭云", "核心智算",
    ]
    # 沪深交易所 1990年12月开市首批 6 股 -> 1992-05(+5股) -> 1996-06(+5股) -> 2000/2008/2013/2020(+4现代股)
    stock_listing = [
        (1990, 12), (1990, 12), (1990, 12), (1990, 12), (1990, 12), (1990, 12),
        (1992, 5),  (1992, 5),  (1992, 5),  (1992, 5),  (1992, 5),
        (1996, 6),  (1996, 6),  (1996, 6),  (1996, 6),  (1996, 6),
        (2000, 5),  (2008, 8),  (2013, 6),  (2020, 4),
    ]
    # 让后 4 只股票无缝衔接 2000-2026 四大现代科技赛道（17/18/19/20）
    modern_sector_override = {16: 17, 17: 18, 18: 19, 19: 20}
    stocks = []
    for i, s in enumerate(raw["stocks_20"]):
        sec = modern_sector_override.get(i, s["sector_cat_id"] if s["sector_cat_id"] != 14 else 15)
        ly, lm = stock_listing[i]
        bp = max(10.0, round(s["price_save000"], 2))
        hp = max(round(s["high"], 2), round(bp * 2.2, 2))
        stocks.append({
            "id": s["id"], "code": f"ZGC{6001 + i}", "name": stock_names[i],
            "category_id": sec, "base_price": bp,
            "high_price": hp, "low_price": round(s["low"], 2),
            "list_year": ly, "list_month": lm,
        })
    (OUT_DATA / "companies_talent.json").write_text(json.dumps({"companies": companies, "talents": talents, "stocks": stocks}, ensure_ascii=False, indent=2), encoding="utf-8")

    # 6. events_milestones.json
    em = build_events_and_milestones()
    (OUT_DATA / "events_milestones.json").write_text(json.dumps(em, ensure_ascii=False, indent=2), encoding="utf-8")

    print(
        f"Generated FULL 43-YEAR godot_v2/data: "
        f"{len(protagonists)} protagonists, {len(categories)} categories, "
        f"{len(catalog)} catalog products, {len(landmarks)} landmarks, "
        f"{len(companies)} companies, {len(talents)} talents, {len(stocks)} stocks, "
        f"{len(em['events'])} era events, {len(em['milestones'])} milestones."
    )


if __name__ == "__main__":
    build_all()
