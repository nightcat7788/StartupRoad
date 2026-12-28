class_name NpcEventSim
extends RefCounted

# 员工与商界 NPC 交互事件体系：
# 1) 52 人风格普通员工招聘会（低月薪、高忠诚、实用型，对应 GAME.RSC 0x13D0 LOW 池）
# 2) 传奇人物性格标签与实战成长/夜校培训
# 3) 在职 NPC 主动敲门汇报职场对话事件（挖角挽留、技术突破、渠道公关、降本建议）

const GENERIC_POOL_NAMES: Array = [
	{"name": "窦雁翎", "gender": "女", "trait": "高校应届 · 细心稳重"},
	{"name": "韩永坚", "gender": "男", "trait": "机电厂老兵 · 硬件扎实"},
	{"name": "赵志强", "gender": "男", "trait": "中关村柜台熟手 · 善谈判"},
	{"name": "林小雅", "gender": "女", "trait": "财务计算机双修 · 极高忠诚"},
	{"name": "周明远", "gender": "男", "trait": "汇编爱好者 · 性价比高"},
	{"name": "孙海燕", "gender": "女", "trait": "海淀渠道能手 · 勤恳踏实"},
	{"name": "郑国华", "gender": "男", "trait": "研究所助理 · 调试严谨"},
	{"name": "陈晓峰", "gender": "男", "trait": "电子一条街跑单王"},
	{"name": "杨文静", "gender": "女", "trait": "文档排版能手 · 稳定性高"},
	{"name": "何志勇", "gender": "男", "trait": "主板焊修达人 · 吃苦耐劳"},
	{"name": "吴晓敏", "gender": "女", "trait": "高校采购对接专员"},
	{"name": "刘建军", "gender": "男", "trait": "微机组装老法师 · 极高忠诚"},
	{"name": "张秀兰", "gender": "女", "trait": "行政统筹能手 · 降耗增效"},
	{"name": "徐伟明", "gender": "男", "trait": "C语言新锐 · 成长迅速"},
	{"name": "郭建国", "gender": "男", "trait": "北方渠道老江湖"},
	{"name": "许嘉欣", "gender": "女", "trait": "软件测试专员 · 细致入微"},
]

const LEGEND_TRAITS: Dictionary = {
	"谢伯川": "代码泰斗 · 研发攻坚之魂",
	"方凌霄": "极客劳模 · 警惕友商高薪挖角",
	"陆承远": "贸工技掌舵 · 渠道经营大师",
	"严光华": "汉卡芯片泰斗 · 硬件品质加成",
	"顾明涛": "实业元老 · 忠诚磐石",
	"纪永安": "战略稳健 · 大局掌控者",
	"韩振钧": "全才高管 · 综合管理强手",
	"宋志明": "软件奇才 · 需重点加薪稳心",
	"秦怀先": "资深架构师 · 高阶技术中坚",
	"孙致和": "华北渠道大师 · 卖场冲量王牌",
	"高纪远": "硬件名将 · 板卡工艺专家",
	"程庆辰": "精密硬件元老 · 良率压舱石",
	"曲一帆": "推荐算法先锋 · 移动增长奇才",
	"贺云川": "即时通讯架构师 · 生态大师",
	"穆正言": "通信与芯片掌舵 · 攻坚铁军",
	"岑启明": "国产算力科学家 · 芯片底层专家",
	"齐鸿宇": "安全与产品极客 · 爆款操盘手",
	"钟海川": "网游与内容先锋 · 精品研发官",
	"裴兴邦": "地推铁军统帅 · 渠道扩张之王",
	"程思远": "移动出行与消费增长操盘手",
	"林致远": "云原生与基础设施架构老兵",
	"卫南舟": "科技资本教父 · 投融资大拿",
	"陆明川": "移动操作系统与端云架构领军",
	"苏清澜": "大数据推荐与商业化增长奇才",
	"许景明": "国产数据库与分布式存储专家",
	"宋嘉禾": "智能终端供应链与出海操盘手",
	"谢长风": "大模型预训练与推理加速先锋",
	"季书瑶": "政企云生态与品牌公关领航者",
	"陆星河": "国产智算芯片架构师 · 算力破壁人",
}

const ARCHETYPE_LABELS: Dictionary = {
	"tech_purist": "技术偏执",
	"profit_driven": "实干分红",
	"loyal_veteran": "忠诚老黄牛",
	"ambitious_star": "高能野心家",
}

const CEO_SURNAMES: Array = ["段", "王", "张", "陈", "赵", "林", "李", "周", "吴", "孙", "徐", "郑", "冯", "蒋", "沈", "韩"]
const CEO_TITLES: Array = ["董事长", "总经理", "总裁", "掌门人"]


static func staff_archetype(member: Dictionary) -> String:
	var nm: String = String(member.get("name", ""))
	if nm in ["谢伯川", "秦怀先", "严光华", "王和树", "蒋飞", "许晶平", "高纪远"]:
		return "tech_purist"
	if nm in ["方凌霄", "宋志明", "召大勋", "冯小毛", "罗为", "蓝心玉"]:
		return "ambitious_star"
	if nm in ["顾明涛", "陆承远", "程庆辰", "韩振钧", "张玉峰", "金燕"]:
		return "loyal_veteran"
	if nm in ["纪永安", "孙致和", "刘志强", "赵常川", "郑国英"]:
		return "profit_driven"
	var tech: int = int(member.get("tech_skill", 65))
	var biz: int = int(member.get("biz_skill", 65))
	var loy: int = int(member.get("loyalty", 75))
	var is_leg: bool = bool(member.get("legendary", false))
	if is_leg and loy < 75:
		return "ambitious_star"
	if tech >= 82 and tech >= biz + 8:
		return "tech_purist"
	if bool(member.get("is_generic", false)):
		var g_mod: int = absi(int(member.get("id", 0))) % 3
		if g_mod == 0:
			return "loyal_veteran"
		if g_mod == 1:
			return "tech_purist"
		return "profit_driven"
	if loy >= 88:
		return "loyal_veteran"
	return "profit_driven"


static func staff_archetype_label(member_or_code: Variant) -> String:
	var code: String = String(member_or_code) if member_or_code is String else staff_archetype(member_or_code as Dictionary)
	return String(ARCHETYPE_LABELS.get(code, "实干分红"))


static func staff_archetype_loyalty_drift(state: GameState, member: Dictionary) -> int:
	var arch: String = staff_archetype(member)
	match arch:
		"tech_purist":
			if not state.active_projects.is_empty():
				return 1
			for op in state.own_products:
				if int(op.get("version", 1)) >= 2:
					return 1
			if state.turn_index >= 12 and state.own_products.is_empty():
				return -1
			return 0
		"ambitious_star":
			if state.ipo_completed or state.reputation >= 65:
				return 1
			if state.reputation < 35 and state.office_tier <= 1:
				return -1
			return 0
		"loyal_veteran":
			return 1 if state.cash >= 0 else 0
		"profit_driven":
			var last_rev: int = int(state.last_month_summary.get("revenue", 0))
			var era_c_m: float = EstateSim.era_economy_mult(state.year)
			if state.cash >= int(round(250000.0 * era_c_m)) or last_rev >= int(round(60000.0 * EstateSim.era_ops_mult(state.year))):
				return 1
			if state.cash < int(round(20000.0 * EstateSim.era_ops_mult(state.year))):
				return -1
			return 0
	return 0


static func rival_ceo_name(rv: Dictionary) -> String:
	var rid: int = absi(int(rv.get("id", 0)))
	var nm: String = String(rv.get("name", "友商"))
	if "五通" in nm:
		return "段总（董事长）"
	if "博雅" in nm:
		return "王教授（首席顾问）"
	if "大北方" in nm:
		return "张董（总经理）"
	if "思维" in nm:
		return "柳总（总裁）"
	if "通信电脑" in nm:
		return "陈总裁（掌门人）"
	if "海科" in nm:
		return "沈董（常务董事）"
	if "海华" in nm:
		return "高总（总经理）"
	if "新纪元" in nm:
		return "王总（首席产品官）"
	if "中科软件" in nm:
		return "裘总（总架构师）"
	if "科苑软件" in nm:
		return "孙总（总经理）"
	if "昆仑山" in nm:
		return "徐总（总裁）"
	if "启明星" in nm:
		return "冯博士（首席科学家）"
	if "金龙" in nm:
		return "赵总（董事长）"
	if "华新" in nm:
		return "吴总（总经理）"
	if "远南" in nm:
		return "郑总（总裁）"
	if "八达岭" in nm:
		return "韩总（实业掌门）"
	if "广通" in nm:
		return "许总（首席执行官）"
	if "通达" in nm:
		return "蒋总（总经理）"
	if "金海" in nm:
		return "刘总（董事长）"
	if "云帆" in nm:
		return "马总（创始人）"
	if "智核" in nm or "灵境" in nm:
		return "梁博士（首席架构师）"
	if "潮汐" in nm or "云桥" in nm:
		return "张总（创始人）"
	if "星越" in nm:
		return "雷总（联合创始人）"
	if "星游" in nm:
		return "蔡总（联合创始人）"
	if "极云" in nm:
		return "范总（首席执行官）"
	if "华芯" in nm:
		return "胡院士（首席科学家）"
	if "启元" in nm:
		return "陆博士（创始人）"
	var sur: String = String(CEO_SURNAMES[rid % CEO_SURNAMES.size()])
	var ttl: String = String(CEO_TITLES[(rid / 3) % CEO_TITLES.size()])
	return "%s%s" % [sur, ttl]


static func rival_ceo_portrait_member(rv: Dictionary) -> Dictionary:
	var rid: int = absi(int(rv.get("id", 0)))
	var is_f: bool = (rid % 5 == 0)
	var p_idx: int = (50 + (rid % 2)) if is_f else (20 + (rid % 30))
	return {"id": rid + 3, "portrait_idx": p_idx, "name": rival_ceo_name(rv), "gender": "女" if is_f else "男", "age": 38 + (rid % 14)}


static func rival_dialogue_line(state: GameState, rv: Dictionary, context: String = "") -> String:
	var rel: int = int(rv.get("relation", 0))
	var style: String = String(rv.get("style", "稳健型"))
	var nm: String = String(rv.get("name", "友商"))
	var rv_cash: int = int(rv.get("cash", 200000))
	var cname: String = state.company_name

	if context == "ma_negotiation":
		if rv_cash < 300000:
			return "“唉，最近现金流确实紧……%s 老板既然诚心接盘，只要价格公道、善待老兄弟们，这牌子我忍痛交给你！”" % cname
		if rel >= 40:
			return "“老朋友开口谈战略合并，咱们不用绕弯子。把条款摊桌面上，两家合体横扫中关村！”"
		return "“想吞并我们【%s】？%s 老板胃口不小啊！没拿出真金白银的溢价，免谈！”" % [nm, cname]
	if context == "price_war":
		return "“%s 这波杀价太狠了！中关村不是谁嗓门大谁就能赢，咱们拿下一代产品和渠道硬碰硬！”" % cname
	if context == "tea_party":
		return "“海淀这杯茉莉花茶得常喝！中关村同行冤家宜解不宜结，%s 老板下回有大项目记得带咱们一起赚！”" % cname

	if "五通" in nm and rel >= 0:
		return "“%s 老板来了？咱们中关村第一批下海的人讲究格局——先活下来，再把民族品牌打响！”" % cname
	if "思维" in nm and rel >= 0:
		return "“贸工技三条腿得走稳。%s 近期势头很猛，渠道和自研两手抓，值得咱们认真对标！”" % cname
	if "博雅" in nm and rel >= 0:
		return "“搞核心技术得坐得住冷板凳。%s 老板要是真心看重自主研发，咱们学院路随时欢迎交流！”" % cname
	if "中科软件" in nm and rel >= 0:
		return "“软件这行最怕浮躁。咱们拼的是代码功底和用户体验，%s 的新品我也在盯着看呢！”" % cname
	if ("星越" in nm or "星游" in nm) and rel >= 0:
		return "“移动与互动时代讲究极致性价比和爆款口碑！%s 老板要是看好生态联动，咱们不妨在渠道和内容上搭个桥！”" % cname
	if ("云帆" in nm or "极云" in nm) and rel >= 0:
		return "“企业上云和云原生架构是未来十年的基础设施底座。%s 若有政企大单需要云端协同，随时找我们联合交付！”" % cname
	if ("智核" in nm or "华芯" in nm) and rel >= 0:
		return "“芯片没有捷径，唯有代际压强研发与良率死磕！%s 能在中关村坚守自主研发，我们打心眼里敬佩！”" % cname
	if ("灵境" in nm or "启元" in nm) and rel >= 0:
		return "“大模型和通用智能体正重塑一切软件与硬件！中关村走到今天，%s 这样的同行越多，咱们越要把国产算力和开源生态推向世界！”" % cname
	if rel >= 40:
		return "“%s 老板大驾光临！咱们在中关村也算老战友了，渠道互推、专利授权都可以坐下来敞开聊，合作共赢！”" % cname
	if rel >= 15:
		return "“稀客稀客！最近常在《中关村商报》看到 %s 的大名。我们向来偏%s打法，有机会可以联手把蛋糕做大。”" % [cname, style]
	if rel <= -30:
		return "“哼，%s 老板居然还有胆子登门？咱们在中关村的账还没算清呢——除非你拿出足够的诚意，否则商场见真章！”" % cname
	if rel <= -10:
		return "“最近咱们在几个赛道上撞得挺狠啊。%s 来势汹汹，我们也不可能坐以待毙，今天找我有什么条件不妨直说。”" % cname
	return "“欢迎来访。中关村这地方风起云涌，我们走的是%s路线。不知 %s 老板今天是来谈合作，还是来探口风的？”" % [style, cname]


static func staff_dialogue_line(state: GameState, member: Dictionary) -> String:
	var nm: String = String(member.get("name", "员工"))
	var loy: int = int(member.get("loyalty", 75))
	var aff: int = int(member.get("affection", 40))
	var room: String = String(member.get("room", "lab"))
	var arch: String = staff_archetype(member)

	# 1. 危急处境优先响应（挖角预警 / 账面缺钱）
	if loy < 58:
		if arch == "ambitious_star":
			return "“老板，说句掏心窝子的话，隔壁两家大厂猎头天天堵门开双倍薪水。我要的不光是钱，还有能干大事的舞台！”"
		return "“老板，最近好几家友商猎头给我递橄榄枝……我也想留在 %s，但您得让我看到诚意和盼头啊。”" % state.company_name
	if state.cash < 15000:
		if arch == "loyal_veteran":
			return "“账上钱紧我心里有数。咱老中关村人什么苦没吃过？您稳住大盘，工资晚两天发兄弟们也能扛！”"
		return "“我看最近公司账面现金有点紧，大家心里多少有点慌。只要您拿稳大方向，我们勒紧裤腰带也能顶过去！”"

	# 2. 重大里程碑祝贺（并购 / IPO）与核心传奇专属台词智能轮换，彻底解除被常规热销句永久短路的问题
	if state.ma_deals_done > 0 and aff >= 60 and ((state.turn_index + int(member.get("id", 0))) % 2 == 0):
		return "“刚拿下战略并购，整个中关村都在议论咱们 %s！现在行业话语权已经完全站到咱们这边了！”" % state.company_name
	if state.ipo_completed and aff >= 60 and ((state.turn_index + int(member.get("id", 0))) % 2 == 0):
		return "“从当初的小柜台一路敲钟 IPO，跟着老板闯中关村这辈子值了！下一仗咱们冲刺科技帝国巅峰！”"
	var leg_line: String = ""
	match nm:
		"谢伯川":
			leg_line = "“代码写到兴头上根本停不下来。只要环境清静、研发方向对路，咱们一定能做出让全国用户拍案叫绝的精品！”"
		"方凌霄":
			leg_line = "“中关村的机会稍纵即逝，咱们既要埋头写好代码，也得抬头看清市场风口。老板有空多和我碰碰产品节奏！”"
		"陆承远":
			leg_line = "“先靠贸把现金流打厚，再把工和技扎扎实实立起来。渠道和品牌攥在手里，谁也打不垮咱们！”"
		"严光华":
			leg_line = "“没有自己的核心板卡和芯片技术，永远受制于人！只要实验室设备跟上，硬件成本和品质我来把关！”"
		"顾明涛":
			leg_line = "“企业做大了最怕内耗。把财务、制度和人心稳住，每月省下来的都是实打实的纯利润！”"
		"纪永安":
			leg_line = "“海淀这片地界，既要懂市场也要懂大局。大客户招标和银企关系交给我去跑，准保替公司拿下好条件！”"
		"韩振钧":
			leg_line = "“管理不是管死人，是让研发敢冲、销售敢卖、账面不乱。公司每上一层台阶，我替您把后院看牢！”"
		"宋志明":
			leg_line = "“软件迭代就得快半拍！用户要的是顺手和稳定，咱们这代架构我脑子里已经有更绝的优化思路了！”"
		"秦怀先":
			leg_line = "“核心算法差一分，产品档次就差一截。别急着抄近道，把底层打牢了，V2、V3 才能越做越轻松！”"
		"孙致和":
			leg_line = "“中关村大街到华北各大高校的渠道我闭着眼都能串起来！货备足了，剩下的交给我去冲量！”"
		"高纪远", "程庆辰":
			leg_line = "“硬件讲究的是工艺和良率。产线调顺了，不仅返修少，单台制造成本还能再压下去一截！”"
		"曲一帆", "贺云川":
			leg_line = "“互联网与移动时代拼的是体验与留存。把架构和推荐引擎打磨到极致，用户口碑会自己长出翅膀！”"
		"穆正言", "岑启明":
			leg_line = "“算力和底层芯片没有捷径，唯有压强投入！只要板凳坐得住，咱们一定能在核心赛道杀出血路！”"
		"齐鸿宇", "钟海川":
			leg_line = "“做产品得直击用户痛点，与其四平八稳，不如把核心体验拉满，在中关村一炮打响！”"
		"裴兴邦", "程思远":
			leg_line = "“渠道就是生命线！地推和线上增长双管齐下，把咱们的产品铺到每一家门店与企业手里！”"
		"林致远", "卫南舟":
			leg_line = "“产业升级离不开资本与底层基础设施共振。把节奏踩准，咱们的市值和护城河都会越筑越厚！”"
		"陆明川", "许景明":
			leg_line = "“高并发与云原生架构决定产品的上限！把底层稳定性压到五个九，政企和互联网大单自然源源不断！”"
		"苏清澜", "宋嘉禾":
			leg_line = "“好内容和强发行相辅相成。只要产品体验够惊艳，全球玩家的口碑会替咱们打穿所有渠道！”"
		"谢长风", "陆星河":
			leg_line = "“从自主芯片指令集到千亿参数大模型，核心算力必须攥在自己手里！老板放心，这场硬仗我带队拿下！”"
		"季书瑶":
			leg_line = "“科技企业从十亿走向百亿，靠的是现金流纪律与精准并购整合。财务和资本棋盘交给我来为您兜底！”"
	if not leg_line.is_empty() and ((state.turn_index + int(member.get("id", 0))) % 3 != 0):
		return leg_line

	# 3. 实况处境台词（爆款 / 并购 / IPO / 合伙人 / 攻坚）
	var hot_prod: String = ""
	for op in state.own_products:
		if int(op.get("last_month_sold", 0)) >= 35 or int(op.get("weighted_score", 0)) >= 85:
			hot_prod = String(op.get("name", ""))
			break
	if not hot_prod.is_empty():
		return "“老板，【%s】在中关村卖爆了！柜台电话都快打爆，大家这阵子干活走路都带风！”" % hot_prod
	if state.ma_deals_done > 0 and aff >= 60:
		return "“刚拿下战略并购，整个中关村都在议论咱们 %s！现在行业话语权已经完全站到咱们这边了！”" % state.company_name
	if state.ipo_completed and aff >= 60:
		return "“从当初的小柜台一路敲钟 IPO，跟着老板闯中关村这辈子值了！下一仗咱们冲刺科技帝国巅峰！”"
	if aff >= 80:
		return "“老板，跟着你在 %s 闯中关村是我最不后悔的决定！不管外面开多高薪水，咱兄弟齐心，一定做成传奇！”" % state.company_name
	if room == "lab" and not state.active_projects.is_empty():
		var pr_nm: String = String(state.active_projects[0].get("name", "新项目"))
		return "“【%s】的核心模块我已经跑通大半了！批点攻坚补贴，我带队熬两个通宵就能把进度往前推一大截！”" % pr_nm
	if not leg_line.is_empty():
		return leg_line

	# 3. 岗位与性格原型兜底短句
	if room == "sales":
		return "“中关村大街这阵子客流很旺！海淀几家高校和部委采购办我都混熟了，老板一声令下我就去把大单签回来！”"
	if room == "mgmt":
		return "“本月各部门账目和租金我都核对好了，能省的杂费一分不浪费，大客户招标动态我也替您盯紧着！”"
	if arch == "tech_purist":
		return "“老板，别光顾着倒腾代理货，给研发室多立几个硬核自研项目，我手早就痒了！”"
	return "“老板找我？团队氛围挺不错的，手头工作都在稳步推进。您今天是想聊发展规划，还是给我派个攻坚任务？”"


static func random_office_bubble(state: GameState, member: Dictionary, rng: RandomNumberGenerator = null) -> String:
	var room: String = String(member.get("room", "lab"))
	var arch: String = staff_archetype(member)
	var pool: Array = []

	if state.cash < 15000:
		pool.append("现金有点紧，得抓紧回款！")
		pool.append("省着点花，咬牙顶过去！")
	if state.last_store_overflow_pct >= 15 and room == "sales":
		pool.append("卖场挤爆了！快扩建货架！")
		pool.append("客流溢出啦，赶紧加柜台！")
	if state.ipo_completed:
		pool.append("上市公司气场就是不一样！")
	if state.ma_deals_done > 0:
		pool.append("刚并购完友商，士气爆棚！")
	if not state.active_patent_royalties.is_empty():
		pool.append("专利版税月月进账真香！")

	# 年代氛围特色气泡（让 1984—2026 办公室日常随时代变迁更有代入感）
	if state.year < 1990:
		pool.append("电子一条街今天又挤满采购的！")
	elif state.year < 1996:
		pool.append("586 微机与汉卡订单排到月底啦！")
	elif state.year < 2003:
		pool.append("56K 拨号和门户网站热度爆表！")
	elif state.year < 2012:
		pool.append("宽带与智能手机换机潮来势汹汹！")
	elif state.year < 2020:
		pool.append("企业上云和移动流量都在翻倍涨！")
	else:
		pool.append("大模型与算力集群满载运转中！")

	if room == "lab":
		if not state.active_projects.is_empty():
			var pnm: String = String(state.active_projects[0].get("name", "新项目")).left(6)
			pool.append("【%s】核心算法跑通了！" % pnm)
			pool.append("通宵调完这段代码就能提速！")
			pool.append("再磨一磨指标，稳拿高分！")
		else:
			pool.append("实验室空着呢，快立新项目！")
			pool.append("我在研究下一代技术架构…")
	elif room == "sales":
		pool.append("卖场刚走了一批大单！")
		pool.append("高校采购办刚来打听报价！")
		pool.append("隔壁又在偷偷抄咱定价…")
		if not state.own_products.is_empty():
			pool.append("咱自研货口碑越传越响！")
	else:
		pool.append("本月固定杂费又省下一笔！")
		pool.append("部委招标公告刚刷出来！")
		pool.append("全员士气稳稳的，安心扩张！")

	if arch == "ambitious_star" and int(member.get("loyalty", 75)) < 68:
		pool.append("又接到猎头电话了，哼…")
	elif arch == "loyal_veteran":
		pool.append("踏踏实实干，公司准起飞！")

	# P1/P2 新系统状态联动气泡：奇观 / 高管层 / 老将传帮带 / 1995 短剧本
	if not state.wonders_built.is_empty():
		if state.wonders_built.has("chip_fab"):
			pool.append("咱自家芯片产线点亮了！")
		if state.wonders_built.has("ai_compute"):
			pool.append("智算中心跑得飞快！")
		if state.wonders_built.has("global_hq"):
			pool.append("全球总部气派得很！")
	if int(state.executives.get("cto", -1)) >= 0 or int(state.executives.get("coo", -1)) >= 0 or int(state.executives.get("cfo", -1)) >= 0:
		pool.append("高管早会刚把方向拍稳！")
	if not state.retired_legacy.is_empty():
		pool.append("老前辈留下的功底真顶用！")
	if int(member.get("age", 28)) >= 58:
		pool.append("想趁退前多带个好徒弟…")
	if state.scenario_id == "1995" and state.year <= 2010:
		pool.append("黄金年代，把握商机！")

	if pool.is_empty():
		return "中关村这波机会不能错过！"
	var idx: int = rng.randi_range(0, pool.size() - 1) if rng != null else (absi(int(member.get("id", 0)) + state.turn_index) % pool.size())
	return String(pool[idx])


static func partner_bonus_count(state: GameState, room: String = "") -> int:
	var cnt: int = 0
	for m in state.staff:
		if int(m.get("affection", 40)) >= 80:
			if room.is_empty() or String(m.get("room", "")) == room:
				cnt += 1
	return cnt


static func interact_with_staff(state: GameState, talent_id: int, action: String, rng: RandomNumberGenerator) -> Dictionary:
	var member: Dictionary = {}
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			member = m
			break
	if member.is_empty():
		return {"ok": false, "msg": "未找到该在职员工。"}

	var nm: String = String(member.get("name", "员工"))
	if action == "train":
		return train_staff(state, talent_id)

	if int(member.get("last_chat_turn", -99)) == state.turn_index:
		return {"ok": false, "msg": "本月已与 %s 深度互动过，下月可再次交谈或安排任务。" % nm}

	var cur_aff: int = int(member.get("affection", 40))
	var was_partner: bool = cur_aff >= 80
	var fac_aff_bonus: int = int(EstateSim.facility_bonuses(state).get("affection_bonus", 0))

	match action:
		"heart_talk":
			member["last_chat_turn"] = state.turn_index
			var loy_add: int = 6 + mini(4, state.reputation / 20)
			var aff_add: int = 12 + fac_aff_bonus
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + loy_add)
			member["affection"] = mini(100, cur_aff + aff_add)
			var bonus_txt: String = ""
			if rng.randf() < 0.35:
				if String(member.get("room", "lab")) == "lab" and not state.active_projects.is_empty():
					var p_ht: Dictionary = OperationsSim.primary_project(state)
					p_ht["progress"] = minf(99.0, float(p_ht.get("progress", 0.0)) + 5.0)
					bonus_txt = " 谈话中迸发灵感，主力研发进度 +5%！"
				else:
					state.add_reputation(1)
					bonus_txt = " 士气大振，公司口碑 %s！" % GameState.fmt_rep_delta(state.rep_last_delta)
			var partner_txt: String = " ★ 晋升【创业合伙人】（常驻效能 +8%）！" if (not was_partner and int(member["affection"]) >= 80) else ""
			member["mood"] = mini(100, int(member.get("mood", 78)) + 12)
			return {"ok": true, "msg": "与 %s 促膝长谈：忠诚 +%d，情绪 +12，默契度升至 %d。%s%s" % [nm, loy_add, int(member["affection"]), bonus_txt, partner_txt]}

		"dinner_bonus":
			var bonus_cost: int = staff_dinner_cost(state)
			if state.cash < bonus_cost:
				return {"ok": false, "msg": "发绩效红包/聚餐需 ¥%d，现金不足。" % bonus_cost}
			state.cash -= bonus_cost
			state.record_ledger("operating_expense", bonus_cost)
			member["last_chat_turn"] = state.turn_index
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 16)
			member["mood"] = mini(100, int(member.get("mood", 78)) + 18)
			member["affection"] = mini(100, cur_aff + 18 + fac_aff_bonus)
			var partner_txt2: String = " ★ 晋升【创业合伙人】（常驻效能 +8%）！" if (not was_partner and int(member["affection"]) >= 80) else ""
			return {"ok": true, "msg": "请 %s 吃海淀涮羊肉并发绩效红包（¥%d）：忠诚 +16，情绪 +18，默契度升至 %d！%s" % [nm, bonus_cost, int(member["affection"]), partner_txt2]}

		"assign_mission":
			var mission_cost: int = staff_mission_cost(state)
			if state.cash < mission_cost:
				return {"ok": false, "msg": "专项攻坚补贴需 ¥%d，现金不足。" % mission_cost}
			var room_s: String = String(member.get("room", "lab"))
			# 每部门每月限执行 1 次专项攻坚，彻底封堵雇 N 名低薪员工同回合无限刷招标与 1 回合完工旗舰研发漏洞
			if int(state.mission_used_turns.get(room_s, -99)) == state.turn_index:
				return {"ok": false, "msg": "本月【%s】已执行过专项攻坚任务，下月可继续委派！" % String(TalentSim.ROOM_LABELS.get(room_s, room_s))}
			if room_s == "lab":
				if state.active_projects.is_empty():
					return {"ok": false, "msg": "当前研发室无在研项目，先去【三维研发】立项后再委派攻坚！"}
				state.cash -= mission_cost
				state.record_ledger("operating_expense", mission_cost)
				member["last_chat_turn"] = state.turn_index
				state.mission_used_turns[room_s] = state.turn_index
				var p_mis: Dictionary = OperationsSim.primary_project(state)
				p_mis["progress"] = minf(99.0, float(p_mis.get("progress", 0.0)) + 11.0)
				member["tech_skill"] = mini(99, int(member.get("tech_skill", 65)) + 1)
				member["affection"] = mini(100, cur_aff + 10)
				return {"ok": true, "msg": "%s 领命通宵攻坚！【%s】研发进度 +11%%，技术实力 +1，默契度 %d！" % [nm, String(p_mis["name"]), int(member["affection"])]}
			elif room_s == "sales":
				state.cash -= mission_cost
				state.record_ledger("operating_expense", mission_cost)
				member["last_chat_turn"] = state.turn_index
				state.mission_used_turns[room_s] = state.turn_index
				member["biz_skill"] = mini(99, int(member.get("biz_skill", 65)) + 1)
				member["affection"] = mini(100, cur_aff + 10)
				# 若有在售产品，立刻带回一张专属溢价大客户订单；否则给 2 月销量加成
				var pool: Array = []
				for op in state.own_products:
					if bool(op.get("obsolete", false)):
						continue
					var fair_op: int = mini(int(op["sell_price"]), int(round(float(int(op.get("base_price", op["sell_price"]))) * 1.35)))
					pool.append({"key": "own:%d" % int(op["id"]), "name": String(op["name"]), "price": fair_op})
				for ag in state.agencies:
					if bool(ag.get("retired", false)):
						continue
					var fair_ag: int = mini(int(ag["sell_price"]), int(round(float(int(ag.get("retail_price", ag["sell_price"]))) * 1.25)))
					pool.append({"key": "ag:%d" % int(ag["pid"]), "name": String(ag["name"]), "price": fair_ag})
				if not pool.is_empty() and state.pending_orders.size() < 5:
					var pick: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
					var o_qty: int = maxi(10, int(round(float(24 + rng.randi_range(0, 16)) * EstateSim.era_market_scale(state.year) / 5.0)) * 5)
					var o_price: int = int(round(float(pick["price"]) * 1.12))
					state.pending_orders.append({
						"id": state.next_order_id,
						"kind": "tender",
						"client_name": "%s引荐 · 海淀重点客户" % nm,
						"product_key": String(pick["key"]),
						"product_name": String(pick["name"]),
						"qty": o_qty,
						"unit_price": o_price,
						"expires_in": 3,
					})
					state.next_order_id += 1
					return {"ok": true, "msg": "%s 跑断腿拉回大单：【%s】×%d 台（1.12× 溢价 ¥%d），快去【代理订单】交付！" % [nm, String(pick["name"]), o_qty, o_price]}
				state.temp_sales_boost = maxf(state.temp_sales_boost, 0.12)
				state.temp_sales_months = maxi(state.temp_sales_months, 2)
				return {"ok": true, "msg": "%s 深耕海淀商圈，未来 2 个月全渠道销量 +12%%，商务能力 +1！" % nm}
			else:
				state.cash -= mission_cost
				state.record_ledger("operating_expense", mission_cost)
				member["last_chat_turn"] = state.turn_index
				state.mission_used_turns[room_s] = state.turn_index
				state.add_reputation(2)
				member["affection"] = mini(100, cur_aff + 10)
				for m2 in state.staff:
					m2["loyalty"] = mini(100, int(m2.get("loyalty", 75)) + 3)
				return {"ok": true, "msg": "%s 统筹中关村公关与内务：全员忠诚 +3，公司声望 %s！" % [nm, GameState.fmt_rep_delta(state.rep_last_delta)]}
	return {"ok": false, "msg": "未知互动选项。"}


static func scaled_event_cash(state: GameState, base: int, tier: String = "medium", is_reward: bool = false) -> int:
	# M10：NPC 事件收支按经营规模（近 3 月均毛利 4%/12%/30%）与物价系数折算；支出严格封顶 35% 现金，正向奖励不受低现金拖累
	var eff_base: int = maxi(100, base)
	var pct: float = 0.12
	if tier == "minor":
		pct = 0.04
	elif tier == "major":
		pct = 0.30
	var ops_m: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	var gp_sum: float = 0.0
	var gp_cnt: int = 0
	if state != null and not state.history.is_empty():
		var start_i: int = maxi(0, state.history.size() - 3)
		for i in range(start_i, state.history.size()):
			var h_d: Dictionary = state.history[i] as Dictionary
			gp_sum += maxf(0.0, float(int(h_d.get("gross_profit", 0))))
			gp_cnt += 1
	var gp3: float = (gp_sum / float(gp_cnt)) if gp_cnt > 0 else 0.0
	var raw: float = maxf(float(eff_base) * ops_m, pct * gp3)
	if is_reward or state == null:
		var r_step: float = 1000.0 if raw >= 10000.0 else 500.0
		return maxi(eff_base, int(round(raw / r_step)) * int(r_step))
	if state.cash <= 0:
		# 负现金/零现金时不再免费免疫负面事件，保留 20% 应急/违约最低底线
		return maxi(100, int(round(float(eff_base) * 0.20)))
	var cash_cap: float = 0.35 * float(state.cash)
	if cash_cap < float(eff_base):
		var low_cap: int = int(floor(cash_cap / 100.0)) * 100
		return maxi(1, low_cap) if low_cap > 0 else maxi(1, int(floor(cash_cap)))
	var capped: float = minf(raw, cash_cap)
	var step: float = 1000.0 if capped >= 10000.0 else 500.0
	var rounded: int = int(floor(capped / step)) * int(step)
	return maxi(eff_base, mini(int(floor(cash_cap)), rounded))


static func staff_dinner_cost(state: GameState) -> int:
	return int(round(1600.0 * EstateSim.era_ops_mult(state.year) / 200.0)) * 200


static func staff_mission_cost(state: GameState) -> int:
	return int(round(1200.0 * EstateSim.era_ops_mult(state.year) / 100.0)) * 100


static func rival_promo_cost(state: GameState) -> int:
	return int(round(6000.0 * EstateSim.era_ops_mult(state.year) / 500.0)) * 500


static func rival_license_cost(state: GameState) -> int:
	return int(round(18000.0 * EstateSim.era_ops_mult(state.year) / 500.0)) * 500


static func team_building_cost(state: GameState) -> int:
	return maxi(2000, int(round(float(maxi(1, state.staff.size())) * 800.0 * EstateSim.era_ops_mult(state.year) / 500.0)) * 500)


static func team_building_all(state: GameState) -> Dictionary:
	if state.staff.is_empty():
		return {"ok": false, "msg": "当前尚未招募任何员工。"}
	if int(state.mission_used_turns.get("team_building", -99)) == state.turn_index:
		return {"ok": false, "msg": "本月已举办过全员团建稳心活动，下月可再次组织！"}
	var cost: int = team_building_cost(state)
	if state.cash < cost:
		return {"ok": false, "msg": "组织全员团建需 ¥%d，现金不足。" % cost}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.mission_used_turns["team_building"] = state.turn_index
	var fac_aff: int = int(EstateSim.facility_bonuses(state).get("affection_bonus", 0))
	for m in state.staff:
		m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 10)
		m["mood"] = mini(100, int(m.get("mood", 75)) + 18)
		m["affection"] = mini(100, int(m.get("affection", 40)) + 8 + fac_aff)
	return {"ok": true, "msg": "全员中关村聚餐团建圆满举办（花费 ¥%d）：全部 %d 名员工情绪 +18、忠诚 +10、默契 +%d！" % [cost, state.staff.size(), 8 + fac_aff]}


static func interact_with_rival(state: GameState, rival_id: int, action: String) -> Dictionary:
	var rv: Dictionary = {}
	for r in state.rivals:
		if int(r.get("id", -1)) == rival_id:
			rv = r
			break
	if rv.is_empty():
		return {"ok": false, "msg": "未找到该友商公司。"}
	if RivalrySim.is_rival_acquired(state, rival_id):
		return {"ok": false, "msg": "【%s】已被我方战略并购整合，无需再登门会谈。" % String(rv.get("name", "友商"))}
	if int(rv.get("found_year", 1984)) > state.year:
		return {"ok": false, "msg": "该企业尚未成立，暂不可登门会谈。"}

	var rname: String = String(rv.get("name", "友商"))
	var ceo: String = rival_ceo_name(rv)
	var rel: int = int(rv.get("relation", 0))
	var last_t: int = int(rv.get("last_diplomacy_turn", -99))
	if state.turn_index - last_t < 2 and action != "befriend":
		return {"ok": false, "msg": "近期刚与 %s 谈判过，间隔 2 个月后可再次登门。" % rname}

	match action:
		"befriend":
			var res_bf: Dictionary = RivalrySim.befriend_rival(state, rival_id)
			if bool(res_bf.get("ok", false)):
				rv["last_diplomacy_turn"] = state.turn_index
			return res_bf
		"joint_promo":
			var promo_cost: int = rival_promo_cost(state)
			if rel < 20:
				return {"ok": false, "msg": "与 %s 关系需达到 +20（行业友好）才可联合渠道促销，请先办茶话会！" % rname}
			if state.cash < promo_cost:
				return {"ok": false, "msg": "联合促销共摊费用需 ¥%d，现金不足。" % promo_cost}
			state.cash -= promo_cost
			state.record_ledger("operating_expense", promo_cost)
			rv["last_diplomacy_turn"] = state.turn_index
			rv["relation"] = clampi(rel + 8, -100, 100)
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.15)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			return {"ok": true, "msg": "与 %s（%s）达成联合促销！未来 2 个月全渠道销量 +15%%，双方关系升至 %d！" % [rname, ceo, int(rv["relation"])]}
		"patent_license":
			var lic_cost: int = rival_license_cost(state)
			if rel < 10:
				return {"ok": false, "msg": "与 %s 关系需 >= +10 才愿合法授权专利（或走黑道去商战刺探）。" % rname}
			if state.active_projects.is_empty():
				return {"ok": false, "msg": "当前无在研项目，暂无需购买专利技术授权。"}
			if state.cash < lic_cost:
				return {"ok": false, "msg": "合法专利授权费需 ¥%d，现金不足。" % lic_cost}
			state.cash -= lic_cost
			state.record_ledger("operating_expense", lic_cost)
			rv["last_diplomacy_turn"] = state.turn_index
			rv["relation"] = clampi(rel + 6, -100, 100)
			var p_lic: Dictionary = OperationsSim.primary_project(state)
			p_lic["progress"] = minf(98.0, float(p_lic.get("progress", 0.0)) + 24.0)
			return {"ok": true, "msg": "向 %s 合法购得专利授权（¥%d，零诉讼风险）！【%s】研发进度跃升 +24%%！" % [rname, lic_cost, String(p_lic["name"])]}
		"pressure_clash":
			rv["last_diplomacy_turn"] = state.turn_index
			rv["relation"] = clampi(rel - 22, -100, 100)
			var my_power: int = state.reputation * 5000 + state.cash
			var rv_power: int = int(rv.get("reputation", 25)) * 5000 + int(rv.get("cash", 200000))
			if my_power >= rv_power:
				state.add_reputation(3)
				rv["reputation"] = maxi(10, int(rv.get("reputation", 25)) - 3)
				return {"ok": true, "msg": "你在中关村媒体公开叫板 %s（%s），气势压倒对手！我方声望 %s，双方关系降至 %d。" % [rname, ceo, GameState.fmt_rep_delta(state.rep_last_delta), int(rv["relation"])]}
			state.add_reputation(-2)
			return {"ok": true, "msg": "向实力更强的 %s 叫板反遭舆论反击，声望 -2，双方关系降至 %d（请谨慎挑衅巨头）。" % [rname, int(rv["relation"])]}
	return {"ok": false, "msg": "未知商业谈判选项。"}


static func personality_tag(member: Dictionary) -> String:
	var nm: String = String(member.get("name", ""))
	if LEGEND_TRAITS.has(nm):
		return String(LEGEND_TRAITS[nm])
	var custom_t: String = String(member.get("trait", ""))
	if not custom_t.is_empty():
		return custom_t
	var tech: int = int(member.get("tech_skill", 65))
	var biz: int = int(member.get("biz_skill", 65))
	var loy: int = int(member.get("loyalty", 75))
	if loy >= 90:
		return "铁杆骨干 · 极高忠诚"
	if tech >= 85:
		return "核心极客 · 研发主力"
	if biz >= 85:
		return "王牌销冠 · 渠道奇兵"
	return "中关村实干派"


static func paid_refresh_cost(state: GameState, focus_dept: String = "balanced") -> int:
	var base_v: float = 600.0 if focus_dept == "balanced" else 1000.0
	var floor_v: int = 500 if focus_dept == "balanced" else 800
	return maxi(floor_v, int(round(base_v * EstateSim.era_wage_mult(state.year) / 100.0)) * 100)


static func paid_refresh_menu_items(state: GameState) -> Array:
	var c_bal: int = paid_refresh_cost(state, "balanced")
	var c_tgt: int = paid_refresh_cost(state, "sales")
	return [
		{"id": "balanced", "label": "全岗位均衡刷新（%s · 研/销/管全覆盖）" % ThemeFactory.fmt_compact_money(c_bal), "disabled": state.cash < c_bal},
		{"id": "sales", "label": "定向招销售人才（%s · 保底3名销售）" % ThemeFactory.fmt_compact_money(c_tgt), "disabled": state.cash < c_tgt},
		{"id": "mgmt", "label": "定向招管理人才（%s · 保底3名管理）" % ThemeFactory.fmt_compact_money(c_tgt), "disabled": state.cash < c_tgt},
		{"id": "lab", "label": "定向招研发人才（%s · 保底3名研发）" % ThemeFactory.fmt_compact_money(c_tgt), "disabled": state.cash < c_tgt},
	]


static func paid_refresh_generic_candidates(state: GameState, focus_dept: String = "balanced") -> Dictionary:
	var f_key: String = focus_dept if focus_dept in ["balanced", "lab", "sales", "mgmt"] else "balanced"
	var cost: int = paid_refresh_cost(state, f_key)
	if state.cash < cost:
		return {"ok": false, "msg": "举办专场招聘会需 %s，当前现金不足。" % ThemeFactory.fmt_compact_money(cost)}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	var refresh_seq: int = int(state.story_flags.get("generic_refresh_n", 0)) + 1
	state.story_flags["generic_refresh_n"] = refresh_seq
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 7919 + state.next_generic_talent_id * 131 + refresh_seq * 4999
	refresh_generic_candidates(state, rng, f_key)
	var tag_map: Dictionary = {"balanced": "全岗位专场招聘会", "sales": "销售专场定向招聘会", "mgmt": "管理专场定向招聘会", "lab": "研发专场定向招聘会"}
	return {
		"ok": true,
		"focus": f_key,
		"msg": "已举办【%s】（支出 %s），新到 %d 名候选人供现场直招！" % [String(tag_map.get(f_key, "专场招聘会")), ThemeFactory.fmt_compact_money(cost), state.generic_candidates.size()],
	}


static func _pick_generic_roles(target_n: int, focus_dept: String, rng: RandomNumberGenerator) -> Array[String]:
	var roles: Array[String] = []
	if focus_dept == "sales":
		roles = ["sales", "sales", "sales", "mgmt" if rng.randi_range(0, 1) == 0 else "software"]
	elif focus_dept == "mgmt":
		roles = ["mgmt", "mgmt", "mgmt", "sales" if rng.randi_range(0, 1) == 0 else "software"]
	elif focus_dept == "lab":
		roles = ["software", "hardware", "software" if rng.randi_range(0, 1) == 0 else "hardware", "sales"]
	else:
		# 默认月度/均衡招聘会保底覆盖研发、销售、管理三大岗位，避免连续数月刷不到销售或管理人才
		var extra_r: String = ["software", "hardware", "sales", "mgmt"][rng.randi_range(0, 3)]
		roles = ["software" if rng.randi_range(0, 1) == 0 else "hardware", "sales", "mgmt", extra_r]
	return roles.slice(0, mini(target_n, roles.size()))


static func refresh_generic_candidates(state: GameState, rng: RandomNumberGenerator, focus_dept: String = "balanced") -> void:
	# 每月招聘会提供 4 名高忠诚(82-98)、低月薪(¥280-¥540)普通实用人才（还原 DOS LOW 通用池）
	var hired_names: Dictionary = {}
	for m in state.staff:
		hired_names[String(m.get("name", ""))] = true

	var pool: Array = []
	for item in GENERIC_POOL_NAMES:
		if not hired_names.has(String(item["name"])):
			pool.append(item)
	# 若基础 16 人名单已被招满或不足 4 人，自动补充海淀应届/社招新人确保招聘会常青不枯竭
	if pool.size() < 4:
		var surnames: Array = ["陈", "赵", "周", "徐", "孙", "杨", "黄", "林", "吴", "何", "宋", "高", "梁", "郑", "韩", "冯"]
		var given_m: Array = ["志远", "明哲", "文博", "晓峰", "思远", "启明", "俊杰", "文轩", "致远", "宇航"]
		var given_f: Array = ["海燕", "婉清", "佳宁", "思敏", "雨欣", "若琳", "晓雯", "知秋"]
		var gen_try: int = 0
		while pool.size() < 6 and gen_try < 36:
			gen_try += 1
			var is_f: bool = (rng.randi_range(0, 2) == 0)
			var sn: String = String(surnames[rng.randi_range(0, surnames.size() - 1)])
			var gn: String = String(given_f[rng.randi_range(0, given_f.size() - 1)]) if is_f else String(given_m[rng.randi_range(0, given_m.size() - 1)])
			var full_n: String = sn + gn
			if hired_names.has(full_n):
				continue
			hired_names[full_n] = true
			pool.append({"name": full_n, "gender": "女" if is_f else "男", "trait": "海淀高校应届高潜才俊"})
	if pool.is_empty():
		state.generic_candidates = []
		return

	var out: Array = []
	var used_idx: Dictionary = {}
	var target_n: int = mini(4, pool.size())
	var planned_roles: Array[String] = _pick_generic_roles(target_n, focus_dept, rng)
	var attempts: int = 0
	while out.size() < target_n and attempts < 24:
		attempts += 1
		var pick_i: int = rng.randi_range(0, pool.size() - 1)
		if used_idx.has(pick_i):
			continue
		used_idx[pick_i] = true
		var tmpl: Dictionary = pool[pick_i]
		var role_s: String = planned_roles[out.size()]
		var is_rd_r: bool = (role_s == "software" or role_s == "hardware")
		var tech: int = rng.randi_range(62, 78) if is_rd_r else rng.randi_range(48, 64)
		var biz: int = rng.randi_range(66, 82) if role_s == "mgmt" else (rng.randi_range(64, 80) if role_s == "sales" else rng.randi_range(48, 66))
		var base_sal: int = clampi(260 + (tech + biz - 100) * 4 + rng.randi_range(-20, 40), 260, 560)
		var sal: int = maxi(260, int(round(float(base_sal) * EstateSim.era_wage_mult(state.year) / 50.0)) * 50)
		var loy: int = rng.randi_range(84, 98)
		var era_trait: String = String(tmpl["trait"])
		if role_s == "mgmt":
			era_trait = "现代公司治理与产研效能管理骨干" if state.year >= 2020 else ("多业务线运营与财务风控管理专才" if state.year >= 2010 else ("股份制规范化管理与行政内控能手" if state.year >= 1998 else "海淀企业行政统筹与财务成本管家"))
		elif state.year >= 2020:
			era_trait = "AI 推理与云原生工程骨干" if role_s == "software" else ("国产芯片与硬件量产测试工程师" if role_s == "hardware" else "政企信创与大客户解决方案专家")
		elif state.year >= 2010:
			era_trait = "移动应用与全栈架构工程师" if role_s == "software" else ("智能硬件供应链与工艺专才" if role_s == "hardware" else "线上渠道增长与大区销售干将")
		elif state.year >= 1998:
			era_trait = "海淀软件园 C++/网络开发专才" if role_s == "software" else ("PC 主板与宽带设备调试技师" if role_s == "hardware" else "华北电脑城渠道操盘手")
		var cand: Dictionary = {
			"id": state.next_generic_talent_id,
			"name": String(tmpl["name"]),
			"gender": String(tmpl["gender"]),
			"age": rng.randi_range(22, 34),
			"role": role_s,
			"tech_skill": tech,
			"biz_skill": biz,
			"loyalty": loy,
			"monthly_salary": sal,
			"free_agent": true,
			"legendary": false,
			"is_generic": true,
			"trait": era_trait,
		}
		var c_prof: Dictionary = TalentSim.talent_profile(cand)
		cand["alma_mater"] = String(c_prof.get("alma_mater", ""))
		cand["specialty_cats"] = c_prof.get("specialty_cats", [])
		cand["specialty_label"] = String(c_prof.get("specialty_label", ""))
		out.append(cand)
		state.next_generic_talent_id += 1
	state.generic_candidates = out


static func hire_generic_candidate(state: GameState, cand_id: int, room: String = "lab") -> Dictionary:
	var cap: int = EstateSim.total_staff_capacity(state)
	if state.staff.size() >= cap:
		return {"ok": false, "msg": "办公工位已满（%d/%d），请先在大地图租楼或扩建。" % [state.staff.size(), cap]}
	for i in range(state.generic_candidates.size()):
		var c: Dictionary = state.generic_candidates[i]
		if int(c.get("id", -1)) != cand_id:
			continue
		var sal: int = int(c.get("monthly_salary", 320))
		if state.cash < sal:
			return {"ok": false, "msg": "入职首月签约费需 ¥%d，当前现金不足。" % sal}
		state.cash -= sal
		state.record_ledger("operating_expense", sal)
		var member: Dictionary = {
			"id": cand_id,
			"name": String(c["name"]),
			"gender": String(c.get("gender", "男")),
			"age": int(c.get("age", 25)),
			"role": String(c.get("role", "software")),
			"room": room,
			"tech_skill": int(c.get("tech_skill", 65)),
			"biz_skill": int(c.get("biz_skill", 65)),
			"loyalty": int(c.get("loyalty", 92)),
			"monthly_salary": sal,
			"legendary": false,
			"is_generic": true,
			"trait": String(c.get("trait", "中关村实干派")),
			"months_worked": 0,
		}
		state.staff.append(member)
		state.generic_candidates.remove_at(i)
		var rd_hint: String = ""
		if room == "lab" and ProgressionSim.unlock_feature(state, "research"):
			rd_hint = " 顶部【研发中心】同步解锁！"
		EstateSim.refresh_office_tier(state)
		return {"ok": true, "msg": "招聘会录用 %s（月薪 ¥%d · 忠诚 %d）加入%s！%s" % [String(member["name"]), sal, int(member["loyalty"]), String(TalentSim.ROOM_LABELS.get(room, room)), rd_hint], "member": member}
	return {"ok": false, "msg": "该应聘者已离场。"}


static func train_cost(state: GameState, member: Dictionary = {}) -> int:
	var disc: float = float(state.founder_talent().get("train_disc", 0.0))
	var skill_m: float = 1.0
	if not member.is_empty():
		var r_s: String = String(member.get("room", "lab"))
		var cur_sk: int = int(member.get("biz_skill", 65)) if (r_s == "sales" or r_s == "mgmt") else int(member.get("tech_skill", 65))
		skill_m = 1.0 + maxf(0.0, float(cur_sk - 65)) * 0.04
	return maxi(1000, int(round(3000.0 * EstateSim.era_ops_mult(state.year) * skill_m * (1.0 - disc) / 500.0)) * 500)


static func train_staff(state: GameState, talent_id: int) -> Dictionary:
	for m in state.staff:
		if int(m.get("id", -1)) != talent_id:
			continue
		var cd_left: int = 3 - (state.turn_index - int(m.get("last_trained_turn", -99)))
		if cd_left > 0:
			return {"ok": false, "msg": "%s 本季度已参加过进修，请 %d 个月后再安排。" % [String(m["name"]), cd_left]}
		var room: String = String(m.get("room", "lab"))
		var cap_sk: int = 96 if bool(m.get("legendary", false)) else 88
		var cur_sk: int = int(m.get("biz_skill", 65)) if (room == "sales" or room == "mgmt") else int(m.get("tech_skill", 65))
		if cur_sk >= cap_sk:
			return {"ok": false, "msg": "%s 当前能力已达专项进修上限（%d），请通过项目实战或导师带教进一步成长。" % [String(m["name"]), cap_sk]}
		var cost: int = train_cost(state, m)
		if state.cash < cost:
			return {"ok": false, "msg": "中关村夜校/专项进修学费需 ¥%d，现金不足。" % cost}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		m["last_trained_turn"] = state.turn_index
		var msg_stat: String = ""
		if room == "sales" or room == "mgmt":
			m["biz_skill"] = mini(cap_sk, cur_sk + 4)
			msg_stat = "商务能力 +%d (现 %d/%d)" % [int(m["biz_skill"]) - cur_sk, int(m["biz_skill"]), cap_sk]
		else:
			m["tech_skill"] = mini(cap_sk, cur_sk + 4)
			msg_stat = "技术能力 +%d (现 %d/%d)" % [int(m["tech_skill"]) - cur_sk, int(m["tech_skill"]), cap_sk]
		m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 6)
		m["mood"] = mini(100, int(m.get("mood", 78)) + 6)
		return {"ok": true, "msg": "%s 完成中关村专项进修（学费 ¥%d）：%s，忠诚/情绪 +6！" % [String(m["name"]), cost, msg_stat]}
	return {"ok": false, "msg": "未找到该员工。"}


static func step_monthly_growth_and_events(state: GameState, rng: RandomNumberGenerator, events: Array) -> void:
	# 1. 在职员工实战自然成长（常态每满 6 个月精进；同部门有资历导师“老带新”时加速至每 4 个月 +1 且忠诚 +2）
	var mentor_info: Dictionary = TalentSim.mentorship_summary(state)
	var mentee_ids: Dictionary = mentor_info.get("mentee_ids", {})
	for m in state.staff:
		var mw: int = int(m.get("months_worked", 0)) + 1
		m["months_worked"] = mw
		var is_mentored: bool = mentee_ids.has(int(m.get("id", -1)))
		var grow_step: int = 4 if is_mentored else 6
		if mw % grow_step == 0:
			var r: String = String(m.get("room", "lab"))
			if r == "lab" and int(m.get("tech_skill", 65)) < 98:
				m["tech_skill"] = mini(98, int(m.get("tech_skill", 65)) + 1)
			elif r == "sales" and int(m.get("biz_skill", 65)) < 98:
				m["biz_skill"] = mini(98, int(m.get("biz_skill", 65)) + 1)
			elif r == "mgmt":
				if int(m.get("biz_skill", 65)) < 98:
					m["biz_skill"] = mini(98, int(m.get("biz_skill", 65)) + 1)
				m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 2)
			if is_mentored:
				m["loyalty"] = mini(100, int(m.get("loyalty", 75)) + 2)

	# 2. 每月刷新招聘会普通人才池
	refresh_generic_candidates(state, rng)

	# 2.5 追踪在任高管任期（严格写入 story_flags，零破坏旧档兼容）
	_track_executive_tenures(state)

	# 3. 触发在职 NPC 职场互动对话事件（前中期每 4 月、1996 后放缓至每 6 月防弹窗疲劳；挖角危机不受静默开关屏蔽）
	if not state.pending_era_event.is_empty() or not state.pending_npc_event.is_empty():
		return
	if try_spawn_company_anniversary(state):
		return
	if state.staff.is_empty():
		return
	var cadence: int = 4 if state.year < 1996 else 6
	var on_npc_cadence: bool = state.turn_index >= 6 and (state.turn_index % cadence == 2)

	# 优先检查低忠诚员工触发“友商重金挖角”真实危机（先查传奇骨干，再查普通在职骨干，静默开关不屏蔽危机）
	var crisis_m: Dictionary = {}
	var salary_req_m: Dictionary = {}
	var dunegeek_shield: bool = String(state.strategic_vc.get("id", "")) == "vc_dunegeek" and String(state.strategic_vc.get("status", "")) in ["active", "extended"]
	if on_npc_cadence:
		for m_c in state.staff:
			var m_cd: Dictionary = m_c as Dictionary
			if bool(m_cd.get("legendary", false)):
				var poach_bar: int = 58 if not TalentSim.executive_role_of(state, int(m_cd.get("id", -1))).is_empty() else 72
				if int(m_cd.get("loyalty", 80)) < poach_bar:
					if dunegeek_shield and rng.randf() < 0.50:
						continue
					crisis_m = m_cd
					break
		if crisis_m.is_empty():
			for m_c2 in state.staff:
				var m_cd2: Dictionary = m_c2 as Dictionary
				if int(m_cd2.get("loyalty", 80)) < 56 and int(m_cd2.get("months_worked", 0)) >= 3:
					if dunegeek_shield and rng.randf() < 0.50:
						continue
					crisis_m = m_cd2
					break
		if crisis_m.is_empty():
			for m_s in state.staff:
				var m_sd: Dictionary = m_s as Dictionary
				var mi_s: Dictionary = TalentSim.staff_mood_info(state, m_sd)
				if bool(mi_s.get("needs_raise", false)) and int(mi_s.get("mood", 78)) < 54 and (state.turn_index - int(m_sd.get("last_salary_demand_turn", -99))) >= 6:
					salary_req_m = m_sd
					break

	# 传奇高管个人 2 幕战略剧情链（在任满 3 月触发第 1 幕，6–10 月后仍在任触发第 2 幕；挖角危机优先处理）
	if crisis_m.is_empty() and try_spawn_executive_arc(state, events):
		return

	if not on_npc_cadence:
		return
	if state.quiet_visitors and crisis_m.is_empty():
		return

	var era_m: float = EstateSim.era_economy_mult(state.year)
	var ops_m_v: float = EstateSim.era_ops_mult(state.year)
	# 每 8-12 个月穿插 1 位中关村外部行业名流访客（随年代从 5 位扩展至 10 位，按公司处境情境加权且不连续重复）
	if crisis_m.is_empty() and state.turn_index >= 8 and state.turn_index % (cadence * 2) == 2:
		var visitor_slots: int = 10 if state.year >= 2020 else (9 if state.year >= 2012 else (8 if state.year >= 2002 else (6 if state.year >= 1995 else 5)))
		var last_slot: int = int(state.mission_used_turns.get("last_visitor_slot", -1))
		var cash_tight: bool = state.cash < int(round(90000.0 * ops_m_v))
		var has_rd_p: bool = not state.active_projects.is_empty()
		var has_own_p: bool = not state.own_products.is_empty()
		var v_weights: Array[int] = []
		var v_total: int = 0
		for vs in range(visitor_slots):
			if vs == 5 and state.year >= 1999:
				v_weights.append(0)
				continue
			var vw: int = 0 if (vs == last_slot and visitor_slots > 1) else 10
			if vw > 0:
				if cash_tight and vs in [2, 4, 5]:
					vw += 14
				if has_rd_p and vs in [1, 3, 8, 9]:
					vw += 12
				if has_own_p and vs in [0, 4, 6, 7]:
					vw += 10
				if state.year >= 2002 and vs >= 6:
					vw += 5
			v_weights.append(vw)
			v_total += vw
		var visitor_roll: int = 0
		if v_total > 0:
			var v_pick: int = rng.randi_range(1, v_total)
			var v_acc: int = 0
			for vs2 in range(visitor_slots):
				v_acc += v_weights[vs2]
				if v_pick <= v_acc:
					visitor_roll = vs2
					break
		state.mission_used_turns["last_visitor_slot"] = visitor_roll
		if visitor_roll == 0:
			var media_c: int = int(round(5000.0 * ops_m_v / 500.0)) * 500
			state.pending_npc_event = {
				"kind": "visitor_media",
				"staff_id": -1,
				"staff_name": "林总编",
				"staff_member": {"id": 13, "name": "林总编", "gender": "女", "age": 34, "tech_skill": 70, "biz_skill": 95, "loyalty": 99, "monthly_salary": 0, "trait": "《中关村商报》王牌总编"},
				"title": "【外部访客】《中关村商报》林总编登门邀约专访",
				"dialogue": "“%s 老板您好！咱们报社下期想做一期中关村明星创业者头版人物专访，只要分摊 ¥%d 版面与拍摄费，定能让贵司名扬海淀！”" % [state.company_name, media_c],
				"choices": [
					{"label": "接受头版深度专访（¥%d）" % media_c, "desc": "行业声望大涨 +6，未来 2 个月全渠道销量 +12%！", "action": "visitor_media_yes", "cost": media_c},
					{"label": "谢绝采访，埋头做产品（¥0）", "desc": "零支出保持低调，团队专注口碑 +1。", "action": "visitor_decline", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "boss", "title": String(state.pending_npc_event["title"]), "text": "《中关村商报》林总编在会客室等你！"})
			return
		elif visitor_roll == 1:
			var grant_c: int = int(round(25000.0 * era_m / 1000.0)) * 1000
			var pre_c: int = int(round(15000.0 * era_m / 1000.0)) * 1000
			state.pending_npc_event = {
				"kind": "visitor_grant",
				"staff_id": -1,
				"staff_name": "陈顾问",
				"staff_member": {"id": 4, "name": "陈顾问", "gender": "男", "age": 48, "tech_skill": 92, "biz_skill": 82, "loyalty": 99, "monthly_salary": 0, "trait": "海淀科委高新扶持顾问"},
				"title": "【外部访客】海淀科委陈顾问上门考察高新资质",
				"dialogue": "“%s 自主研发势头不错！海淀区今年有高新技术企业专项扶持资金，您看是直接申领 ¥%d 现金补贴，还是对接高校专家帮在研项目提速？”" % [state.company_name, grant_c],
				"choices": [
					{"label": "申领海淀高新扶持补贴（+¥%d）" % grant_c, "desc": "财政扶持款 ¥%d 立即到账，声望 +2！" % grant_c, "action": "visitor_grant_cash", "cost": 0, "grant_amount": grant_c},
					{"label": "引入京城科研院所专家联合攻关（研发 +18%）", "desc": "主力在研项目进度 +18%%（若无在研则获 ¥%d 预研金），声望 +3！" % pre_c, "action": "visitor_grant_rd", "cost": 0, "pre_amount": pre_c},
				],
			}
			events.append({"type": "npc_event", "room": "lab", "title": String(state.pending_npc_event["title"]), "text": "海淀科委陈顾问带来高新扶持政策！"})
			return
		elif visitor_roll == 2:
			var loan_c: int = int(round(100000.0 * era_m / 10000.0)) * 10000
			state.pending_npc_event = {
				"kind": "visitor_bank",
				"staff_id": -1,
				"staff_name": "周主任",
				"staff_member": {"id": 12, "name": "周主任", "gender": "男", "age": 42, "tech_skill": 65, "biz_skill": 94, "loyalty": 99, "monthly_salary": 0, "trait": "中关村银行科技信贷主任"},
				"title": "【外部访客】中关村银行周主任登门授信",
				"dialogue": "“贵司近期现金流和信用评级相当亮眼！我们行里批了一笔年化极低的科技成长贴息贷（%s，月息仅 0.45%%），老板要不要拿去扩产抢地标？”" % ThemeFactory.fmt_compact_money(loan_c),
				"choices": [
					{"label": "签署低息科技成长贷（+%s，月息 0.45%%）" % ThemeFactory.fmt_compact_money(loan_c), "desc": "立刻获得 %s 低息弹药，可用于买地标或研发冲刺。" % ThemeFactory.fmt_compact_money(loan_c), "action": "visitor_bank_loan", "cost": 0, "loan_amount": loan_c},
					{"label": "谢过周主任，坚持自有资金稳健扩张", "desc": "不增加负债，稳健信用获银行赞誉（声望 +2）。", "action": "visitor_decline_bank", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "boss", "title": String(state.pending_npc_event["title"]), "text": "中关村银行周主任带着低息授信额度登门拜访！"})
			return
		elif visitor_roll == 3:
			var uni_c: int = int(round(12000.0 * ops_m_v / 1000.0)) * 1000
			state.pending_npc_event = {
				"kind": "visitor_univ",
				"staff_id": -1,
				"staff_name": "孙教授",
				"staff_member": {"id": 6, "name": "孙教授", "gender": "男", "age": 54, "tech_skill": 96, "biz_skill": 72, "loyalty": 99, "monthly_salary": 0, "trait": "学院路高校计算机系博导"},
				"title": "【外部访客】学院路孙教授洽谈产学研联合实验室",
				"dialogue": "“%s 老板，我们系里今年有一批非常扎实的硕士毕业生和前沿课题。只要赞助 ¥%d 建个产学研实践基地，既能永久提升贵司研发底蕴，也能为团队赋能！”" % [state.company_name, uni_c],
				"choices": [
					{"label": "共建产学研联合实验室（¥%d）" % uni_c, "desc": "永久研发提速 +2%、声望 +4，全员研发人员技术 +1！", "action": "visitor_univ_lab", "cost": uni_c},
					{"label": "受邀做客高校创业讲座（免费）", "desc": "零支出积累高校好感，公司声望 +2，全员忠诚 +3。", "action": "visitor_univ_talk", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "lab", "title": String(state.pending_npc_event["title"]), "text": "学院路孙教授来访洽谈高校产学研合作！"})
			return
		elif visitor_roll == 4:
			var deal_c: int = int(round(22000.0 * era_m / 1000.0)) * 1000
			state.pending_npc_event = {
				"kind": "visitor_buyer",
				"staff_id": -1,
				"staff_name": "赵总",
				"staff_member": {"id": 9, "name": "赵总", "gender": "男", "age": 44, "tech_skill": 60, "biz_skill": 93, "loyalty": 99, "monthly_salary": 0, "trait": "华北政企渠道大买家"},
				"title": "【外部访客】华北渠道大买家赵总登门寻货",
				"dialogue": "“久仰 %s 大名！我手头正操办华北十余家国企与高校的季度集采，老板是先签一笔 ¥%d 预付渠道框架金，还是联手推一把全渠道大促？”" % [state.company_name, deal_c],
				"choices": [
					{"label": "签署季度渠道框架预付款（+¥%d）" % deal_c, "desc": "立刻落袋渠道回款 ¥%d，公司声望 +2！" % deal_c, "action": "visitor_buyer_cash", "cost": 0, "deal_amount": deal_c},
					{"label": "让利联办华北渠道推广会（2月销量 +15%）", "desc": "未来 2 个月全渠道销量 +15%，销售部全员商务 +1！", "action": "visitor_buyer_promo", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "sales", "title": String(state.pending_npc_event["title"]), "text": "华北渠道大买家赵总带着大单合作意向来访！"})
			return
		elif visitor_roll == 5 and state.year < 1999:
			var vc_c: int = int(round(120000.0 * era_m / 10000.0)) * 10000
			state.pending_npc_event = {
				"kind": "visitor_vc",
				"staff_id": -1,
				"staff_name": "沈合伙人",
				"staff_member": {"id": 15, "name": "沈合伙人", "gender": "男", "age": 40, "tech_skill": 75, "biz_skill": 98, "loyalty": 99, "monthly_salary": 0, "trait": "中关村科创风险投资合伙人"},
				"title": "【外部访客】科创基金沈合伙人登门洽谈可转债",
				"dialogue": "“%s 的成长曲线我们在中关村创投圈关注了很久。我们愿以可转债形式注入 %s 发展金，老板意下如何？”" % [state.company_name, ThemeFactory.fmt_compact_money(vc_c)],
				"choices": [
					{"label": "接受科创可转债注资（+%s，低息 0.35%%）" % ThemeFactory.fmt_compact_money(vc_c), "desc": "获注 %s 发展资金（月息 0.35%%），声望 +4。" % ThemeFactory.fmt_compact_money(vc_c), "action": "visitor_vc_deal", "cost": 0, "vc_amount": vc_c},
					{"label": "谢绝外部资本，坚守 100% 独立控股权", "desc": "不稀释不举债，保持独立经营节奏，声望 +5。", "action": "visitor_vc_decline", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "boss", "title": String(state.pending_npc_event["title"]), "text": "中关村科创基金沈合伙人带着可转债方案来访。"})
			return
		elif visitor_roll == 6:
			var plat_c: int = int(round(16000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
			state.pending_npc_event = {
				"kind": "visitor_platform",
				"staff_id": -1,
				"staff_name": "方总监",
				"staff_member": {"id": 22, "name": "方总监", "gender": "女", "age": 34, "tech_skill": 74, "biz_skill": 95, "loyalty": 99, "monthly_salary": 0, "trait": "国民级线上分发平台生态总监"},
				"title": "【时代访客】线上应用平台方总监邀约首页推荐位",
				"dialogue": "“%s 老板您好！咱们平台下月启动国产精品软硬件专题月，只要投入 ¥%d 联合推广金，即可直通全国百万级线上用户首屏流量！”" % [state.company_name, plat_c],
				"choices": [
					{"label": "锁定首页重磅推荐位（¥%d）" % plat_c, "desc": "未来 3 个月全渠道销量 +18%，渠道效率永久 +2%，声望 +4！", "action": "visitor_platform_yes", "cost": plat_c},
					{"label": "先免费入驻普通榜单观察转化", "desc": "零支出小步试水，公司声望 +2，下月销量 +6%。", "action": "visitor_platform_free", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "sales", "title": String(state.pending_npc_event["title"]), "text": "线上生态平台方总监带着千万级流量方案登门！"})
			return
		elif visitor_roll == 7:
			var oem_deal_c: int = int(round(26000.0 * era_m / 1000.0)) * 1000
			state.pending_npc_event = {
				"kind": "visitor_global_oem",
				"staff_id": -1,
				"staff_name": "安德森",
				"staff_member": {"id": 24, "name": "安德森", "gender": "男", "age": 43, "tech_skill": 80, "biz_skill": 92, "loyalty": 99, "monthly_salary": 0, "trait": "亚太区海外科技渠道采购代表"},
				"title": "【时代访客】海外渠道代表安德森洽谈出海经销",
				"dialogue": "“我们在东南亚与欧洲的科技卖场非常看好 %s 的产品性价比！愿预付 ¥%d 首批出海样机费，或者直接联手打造海外旗舰品牌馆！”" % [state.company_name, oem_deal_c],
				"choices": [
					{"label": "收取首批出海样机预付款（+¥%d）" % oem_deal_c, "desc": "立即到账外汇结算款 ¥%d，公司声望 +3！" % oem_deal_c, "action": "visitor_global_oem_cash", "cost": 0, "deal_amount": oem_deal_c},
					{"label": "携手布局海外品牌旗舰渠道（销量 +16%）", "desc": "未来 2 个月全渠道销量 +16%，公司声望 +5，销售团队商务 +1！", "action": "visitor_global_oem_promo", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "sales", "title": String(state.pending_npc_event["title"]), "text": "海外渠道采购代表安德森来访洽谈科技出海！"})
			return
		elif visitor_roll == 8:
			var cld_c: int = int(round(20000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
			state.pending_npc_event = {
				"kind": "visitor_cloud_cio",
				"staff_id": -1,
				"staff_name": "宋首席",
				"staff_member": {"id": 27, "name": "宋首席", "gender": "男", "age": 39, "tech_skill": 93, "biz_skill": 86, "loyalty": 99, "monthly_salary": 0, "trait": "中关村云原生与信创联盟 CIO"},
				"title": "【时代访客】信创云联盟宋首席邀约加入生态适配",
				"dialogue": "“贵司在中关村的技术口碑极佳！投入 ¥%d 完成全国产云与信创互认证，不仅能永久强化研发效能，还能直接撬动国企云底座大单！”" % cld_c,
				"choices": [
					{"label": "投入 ¥%d 完成信创云生态互认证" % cld_c, "desc": "研发效率永久 +2%，主力在研进度 +16%，声望 +5！", "action": "visitor_cloud_cert", "cost": cld_c},
					{"label": "受邀发表云架构主题演讲（免费）", "desc": "零成本扩大行业影响力，声望 +3，研发人员忠诚 +5。", "action": "visitor_cloud_talk", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "lab", "title": String(state.pending_npc_event["title"]), "text": "信创云联盟宋首席来访共商生态互认证！"})
			return
		elif visitor_roll == 9:
			var ai_c: int = int(round(28000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
			state.pending_npc_event = {
				"kind": "visitor_ai_alliance",
				"staff_id": -1,
				"staff_name": "韩院长",
				"staff_member": {"id": 31, "name": "韩院长", "gender": "女", "age": 41, "tech_skill": 97, "biz_skill": 88, "loyalty": 99, "monthly_salary": 0, "trait": "北京人工智能开放算力研究院院长"},
				"title": "【时代访客】北京智算研究院韩院长邀约共享算力池",
				"dialogue": "“%s 老板，海淀正在筹建国产万卡开放智算联盟！贵司若分摊 ¥%d 算力节点经费，可将主力项目直接接入高速训练集群，大幅提速！”" % [state.company_name, ai_c],
				"choices": [
					{"label": "接入开放万卡智算节点（¥%d）" % ai_c, "desc": "主力在研项目进度 +26%，研发全员技术 +2，声望 +5！", "action": "visitor_ai_compute", "cost": ai_c},
					{"label": "开源部分工具代码换取算力券（免费）", "desc": "零支出展现开源格局，声望 +4，研发效率永久 +1%！", "action": "visitor_ai_open", "cost": 0},
				],
			}
			events.append({"type": "npc_event", "room": "lab", "title": String(state.pending_npc_event["title"]), "text": "北京智算研究院韩院长带着万卡开放算力方案来访！"})
			return

	# 优先机会：若我方拥有高口碑自研爆款（>=74分），每逢非外部访客周期有机会触发友商掌门登门求代理/高价求购
	if crisis_m.is_empty() and not state.own_products.is_empty() and state.turn_index >= 6 and (state.turn_index % (cadence * 2) != 2):
		if rng.randf() < 0.35 and try_spawn_rival_product_bid(state, rng, events):
			return

	# v3.1 真两难商业危机（与常规访客错峰触发、仅当公司现金流健康时出现，避免新手期死锁）
	if crisis_m.is_empty() and state.turn_index >= 18 and try_spawn_business_crisis(state, rng, events):
		return

	var target_m: Dictionary = crisis_m if not crisis_m.is_empty() else salary_req_m
	var ev_kind: String = "poach_crisis" if not crisis_m.is_empty() else ("salary_demand" if not salary_req_m.is_empty() else "")

	if target_m.is_empty():
		target_m = state.staff[rng.randi_range(0, state.staff.size() - 1)]
		var room_s: String = String(target_m.get("room", "lab"))
		if room_s == "lab" and not state.active_projects.is_empty():
			ev_kind = "tech_breakthrough"
		elif room_s == "lab" and not state.own_products.is_empty():
			ev_kind = "patent_eureka"
		elif room_s == "sales" and (not state.agencies.is_empty() or not state.own_products.is_empty()):
			ev_kind = "key_account_bid" if (rng.randi_range(0, 1) == 0 and state.pending_orders.size() < 5) else "sales_pitch"
		else:
			ev_kind = "morale_proposal"

	var tid: int = int(target_m.get("id", -1))
	var tname: String = String(target_m.get("name", "核心员工"))
	var act_rvs_n: Array = RivalAiSim.active_rivals(state)
	var rv_name: String = String(act_rvs_n[rng.randi_range(0, act_rvs_n.size() - 1)]["name"]) if not act_rvs_n.is_empty() else "中关村友商"

	match ev_kind:
		"salary_demand":
			target_m["last_salary_demand_turn"] = state.turn_index
			var cur_sd_sal: int = TalentSim.current_base_salary(state, target_m)
			var fair_sd_sal: int = TalentSim.expected_fair_salary(state, target_m)
			var ask_sal: int = maxi(cur_sd_sal + 100, int(round(maxf(float(cur_sd_sal) * 1.18, float(fair_sd_sal)) / 50.0)) * 50)
			state.pending_npc_event = {
				"kind": "salary_demand",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"ask_salary": ask_sal,
				"title": "【员工加薪诉求】%s 登门沟通薪酬期望" % tname,
				"dialogue": "“老板，最近物价和同行薪资涨得很快，我在这边干得挺拼，现在月薪 ¥%d 比市场行情（约 ¥%d）低了不少，心里有点落差，您看能不能给我涨到 ¥%d/月？”" % [cur_sd_sal, fair_sd_sal, ask_sal],
				"choices": [
					{
						"label": "批准调薪至 ¥%d/月（情绪 +28 · 忠诚 +14）" % ask_sal,
						"desc": "立刻兑现市场公平薪酬，%s 干劲大振，大幅降低被友商挖角风险。" % tname,
						"action": "salary_approve",
						"cost": 0,
					},
					{
						"label": "暂缓调薪、勉励共渡难关（¥0）",
						"desc": "不增加月薪开支，但 %s 情绪 -10、忠诚 -8，后续可能萌生跳槽念头。" % tname,
						"action": "salary_defer",
						"cost": 0,
					},
				],
			}
		"poach_crisis":
			var bonus_cost: int = maxi(TalentSim.current_base_salary(state, target_m) * 4, scaled_event_cash(state, 4000, "medium"))
			state.pending_npc_event = {
				"kind": "poach_crisis",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【核心人才告急】%s 遭 %s 重金挖角！" % [tname, rv_name],
				"dialogue": "“老板，%s 刚刚私下找到我，开出翻倍月薪邀请我过去带队。我心里其实还想留在 %s 干一番大事业，您看……”" % [rv_name, state.company_name],
				"choices": [
					{
						"label": "立刻加薪 +20%% 并发留任奖金（¥%d）" % bonus_cost,
						"desc": "支付 ¥%d 奖金并涨薪，%s 忠诚度大涨 +22，彻底打消跳槽念头。" % [bonus_cost, tname],
						"action": "retain_paid",
						"cost": bonus_cost,
					},
					{
						"label": "谈创业愿景与未来股权（不花现金）",
						"desc": "以情动人：声望高时可省钱稳住（忠诚 +6），但若对方忠诚过低可能当场离职！",
						"action": "retain_talk",
						"cost": 0,
					},
				],
			}
		"tech_breakthrough":
			var pr_tb: Dictionary = OperationsSim.primary_project(state)
			var pr_name: String = String(pr_tb.get("name", "主力新品"))
			var rd_ev_c: int = scaled_event_cash(state, 6000, "medium")
			state.pending_npc_event = {
				"kind": "tech_breakthrough",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【研发室捷报】%s 提出架构突破构想！" % tname,
				"dialogue": "“老板，我连夜重写了【%s】的底层模块，如果能批一笔 ¥%d 设备与联调经费，项目进度能直接提前一大截，顺便还能沉淀新技术！”" % [pr_name, rd_ev_c],
				"choices": [
					{
						"label": "特批 ¥%d 研发攻坚经费" % rd_ev_c,
						"desc": "【%s】研发进度 +22%%，%s 技术实力 +2、忠诚 +8！" % [pr_name, tname],
						"action": "boost_rd",
						"cost": rd_ev_c,
					},
					{
						"label": "口头嘉奖，按既定预算稳步推进",
						"desc": "节省资金，%s 研发进度稳步 +6%%、忠诚 +3。" % tname,
						"action": "steady_rd",
						"cost": 0,
					},
				],
			}
		"patent_eureka":
			var op_e: Dictionary = state.own_products[0]
			var op_nm: String = String(op_e.get("name", "自研产品"))
			var op_id_e: int = int(op_e.get("id", -1))
			var pat_ev_c: int = scaled_event_cash(state, 5000, "minor")
			var patch_medium: String = "云端 OTA 免费热更新包" if state.year >= 2008 else ("官网在线升级补丁" if state.year >= 1998 else "压盘发布免费升级包")
			state.pending_npc_event = {
				"kind": "patent_eureka",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【自研口碑升级】%s 发现【%s】内核优化方案" % [tname, op_nm],
				"dialogue": "“老板，我梳理完老用户反馈，找到了一套能大幅提升【%s】性能与稳定性的优化方案！批 ¥%d 推出%s，绝对能让口碑再上一个台阶！”" % [op_nm, pat_ev_c, patch_medium],
				"choices": [
					{
						"label": "投入 ¥%d 推送免费内核升级补丁" % pat_ev_c,
						"desc": "【%s】%s、寿命 +4 月，%s 技术 +1、公司声望 +2！" % [op_nm, OperationsSim.score_gain_text(OperationsSim.post_launch_gain(op_e, 2)), tname],
						"action": "patch_own_prod",
						"cost": pat_ev_c,
						"product_id": op_id_e,
					},
					{
						"label": "整理成技术白皮书投稿行业报刊（免费）",
						"desc": "零支出打响技术美誉，公司声望 +2，%s 忠诚 +4。" % tname,
						"action": "publish_whitepaper",
						"cost": 0,
					},
				],
			}
		"key_account_bid":
			var bid_ev_c: int = scaled_event_cash(state, 3500, "minor")
			var bid_org: String = "北京智算与信创专班" if state.year >= 2020 else ("中关村智慧政务云采购办" if state.year >= 2010 else "海淀信息办")
			state.pending_npc_event = {
				"kind": "key_account_bid",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【政企急单线索】%s 获悉%s重点采购招标" % [tname, bid_org],
				"dialogue": "“老板，我刚从%s打听到一笔紧急政企集采需求，愿出 1.18 倍溢价！批 ¥%d 标书与方案经费，我马上把这张大单锁进待履约订单！”" % [bid_org, bid_ev_c],
				"choices": [
					{
						"label": "批 ¥%d 标书经费立刻锁定 1.18× 急单" % bid_ev_c,
						"desc": "立即生成一张高溢价政企招标大单，%s 商务能力 +2！" % tname,
						"action": "spawn_vip_order",
						"cost": bid_ev_c,
					},
					{
						"label": "先维系关系，留待下轮常规竞标（免费）",
						"desc": "零支出稳健应对，%s 商务能力 +1、忠诚 +4。" % tname,
						"action": "keep_bid_relation",
						"cost": 0,
					},
				],
			}
		"sales_pitch":
			var sp_ev_c: int = scaled_event_cash(state, 4500, "minor")
			var expo_name: String = "中关村数智科技峰会路演" if state.year >= 2016 else ("京城互联网与数字展博会" if state.year >= 2002 else "海淀高校与部委联合产品观摩会")
			state.pending_npc_event = {
				"kind": "sales_pitch",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【渠道前线】%s 带来%s良机" % [tname, expo_name],
				"dialogue": "“老板，下月举办%s，行业大买家和媒体都会到场。咱们出 ¥%d 搭个精品展台，我保证把客流和口碑都打出来！”" % [expo_name, sp_ev_c],
				"choices": [
					{
						"label": "批准 ¥%d 展台公关预算" % sp_ev_c,
						"desc": "接下来 2 个月全渠道销量 +16%%、声望 +3，%s 商务能力 +2！" % tname,
						"action": "boost_sales",
						"cost": sp_ev_c,
					},
					{
						"label": "派员参会交流即可（零预算）",
						"desc": "零支出积累口碑，公司声望 +1，%s 忠诚 +4。" % tname,
						"action": "steady_sales",
						"cost": 0,
					},
				],
			}
		_:
			var sal_ev_c: int = scaled_event_cash(state, 3000, "minor")
			var care_ev_c: int = scaled_event_cash(state, 800, "minor")
			state.pending_npc_event = {
				"kind": "morale_proposal",
				"staff_id": tid,
				"staff_name": tname,
				"staff_member": target_m.duplicate(true),
				"title": "【团队建言】%s 提议举办中关村技术沙龙" % tname,
				"dialogue": "“老板，最近大家加班挺辛苦。花 ¥%d 办一场内部技术交流会加聚餐，既能凝聚全员士气，又能吸引中关村同行口碑！”" % sal_ev_c,
				"choices": [
					{
						"label": "慷慨批准 ¥%d 团队沙龙" % sal_ev_c,
						"desc": "全体在职员工忠诚度 +8，公司行业声望 +2！",
						"action": "team_salon",
						"cost": sal_ev_c,
					},
					{
						"label": "感谢建议，发加班补贴慰问个人（¥%d）" % care_ev_c,
						"desc": "仅花费 ¥%d，%s 忠诚度 +10。" % [care_ev_c, tname],
						"action": "personal_care",
						"cost": care_ev_c,
					},
					{
						"label": "口头表彰团队并承诺年底分红（免费）",
						"desc": "零现金支出，%s 忠诚度 +3，稳健过冬。" % tname,
						"action": "encourage_free",
						"cost": 0,
					},
				],
			}

	events.append({
		"type": "npc_event",
		"room": String(target_m.get("room", "mgmt")),
		"title": String(state.pending_npc_event["title"]),
		"text": "%s 正在办公室等你拍板决策！" % tname,
	})


static func _collect_product_bid(state: GameState, rival_id: int, price: int) -> bool:
	# 报价和交割可能跨月或跨存档，交割时复查买方资格与现金，不赊销版权。
	if rival_id < 0 or price <= 0:
		return false
	for buyer in RivalAiSim.active_rivals(state):
		if int(buyer.get("id", -1)) == rival_id and int(buyer.get("cash", 0)) >= price:
			buyer["cash"] = int(buyer["cash"]) - price
			return true
	return false


static func apply_npc_choice(state: GameState, choice_idx: int) -> Dictionary:
	if state.pending_npc_event.is_empty():
		return {"ok": false, "msg": "当前无待处理的员工汇报。"}
	var ev: Dictionary = state.pending_npc_event
	var choices: Array = ev.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "msg": "无效选项。"}
	var ch: Dictionary = choices[choice_idx]
	var cost: int = int(ch.get("cost", 0))
	var action: String = String(ch.get("action", ""))
	var tid: int = int(ev.get("staff_id", -1))
	var tname: String = String(ev.get("staff_name", "员工"))

	var member: Dictionary = {}
	for m in state.staff:
		if int(m.get("id", -1)) == tid:
			member = m
			break

	if action.begins_with("exec_arc_"):
		var ex_role_ck: String = String(ev.get("exec_role", ""))
		var ex_holder_ck: Dictionary = TalentSim.executive_member(state, ex_role_ck)
		if member.is_empty() or ex_holder_ck.is_empty() or int(ex_holder_ck.get("id", -2)) != tid:
			if not ex_role_ck.is_empty() and not bool(state.story_flags.get("exec_arc_%s_act1_done" % ex_role_ck, false)):
				state.story_flags.erase("exec_arc_seen_turn_%s" % ex_role_ck)
				state.story_flags.erase("exec_arc_seen_id_%s" % ex_role_ck)
			state.pending_npc_event = {}
			state.npc_events_resolved += 1
			return {"ok": true, "msg": "%s 已卸任或离职，该高管战略提案已自动结案（未扣费）。" % tname}

	if state.challenge_mode == "no_loan" and action in ["visitor_bank_loan", "visitor_vc_deal"]:
		return {"ok": false, "msg": "【零借贷纯净挑战】已开启：本局禁止接受银行低息贷款或可转债借款，请选择谢绝方案！"}
	if cost > 0 and state.cash < cost:
		return {"ok": false, "msg": "执行该决策需要 ¥%d，当前现金不足（可选择零成本或低成本方案）。" % cost}

	var needs_staff: bool = tid >= 0 and action in [
		"retain_paid", "retain_talk", "personal_care", "encourage_free",
		"boost_rd", "steady_rd", "boost_sales", "steady_sales",
		"patch_own_prod", "publish_whitepaper", "spawn_vip_order", "keep_bid_relation",
		"salary_approve", "salary_defer",
		"crisis_spinoff_retain", "crisis_spinoff_bless", "crisis_spinoff_enforce",
	]
	if needs_staff and member.is_empty():
		state.pending_npc_event = {}
		state.npc_events_resolved += 1
		return {"ok": true, "msg": "%s 已离职，该汇报事项已自动结案（未扣费）。" % tname}

	# 扣费前先核验目标项目/产品是否仍存在，避免中途取消/退市后白扣研发费
	if action == "boost_rd" and state.active_projects.is_empty():
		state.pending_npc_event = {}
		state.npc_events_resolved += 1
		return {"ok": true, "msg": "对应在研项目已结束，本次专项攻坚已自动结案（未扣费）。"}
	if action == "patch_own_prod":
		var check_pid: int = int(ch.get("product_id", -1))
		var found_patch_p: bool = false
		for op_ck in state.own_products:
			if int(op_ck.get("id", -1)) == check_pid:
				found_patch_p = true
				break
		if not found_patch_p:
			state.pending_npc_event = {}
			state.npc_events_resolved += 1
			return {"ok": true, "msg": "目标自研产品已停产下架，补丁优化方案已自动结案（未扣费）。"}

	if action in ["rival_bid_license", "rival_bid_sell"]:
		var bid_pid: int = int(ch.get("product_id", -1))
		var found_bid_p: bool = false
		for op_bd in state.own_products:
			if int(op_bd.get("id", -1)) == bid_pid:
				found_bid_p = true
				break
		if not found_bid_p:
			state.pending_npc_event = {}
			state.npc_events_resolved += 1
			return {"ok": true, "msg": "该自研产品已停产或售出，本次友商洽购已自动结案。"}

	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.pending_npc_event = {}
	state.npc_events_resolved += 1

	if action.begins_with("exec_arc_"):
		return _apply_exec_arc_choice(state, ev, ch, member, cost, action, tname)

	match action:
		"anniv_bonus":
			var yr_a: int = int(ev.get("anniv_years", 5))
			for m_ab in state.staff:
				m_ab["mood"] = mini(100, int(m_ab.get("mood", 75)) + 28)
				m_ab["loyalty"] = mini(100, int(m_ab.get("loyalty", 75)) + 16)
				m_ab["affection"] = mini(100, int(m_ab.get("affection", 40)) + 10)
				m_ab["needs_raise"] = false
			state.add_reputation(4)
			var msg_ab: String = "【%d 周年盛典】向全体 %d 名员工发放功勋纪念红包（%s）：全员情绪 +28、忠诚 +16、默契 +10，声望 %s！" % [yr_a, state.staff.size(), ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)]
			state.add_chronicle("%d周年庆" % yr_a, msg_ab)
			return {"ok": true, "msg": msg_ab}
		"anniv_gala":
			var yr_g: int = int(ev.get("anniv_years", 5))
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.18)
			state.temp_sales_months = maxi(state.temp_sales_months, 3)
			state.add_reputation(6)
			for m_ag in state.staff:
				m_ag["mood"] = mini(100, int(m_ag.get("mood", 75)) + 12)
			var msg_ag: String = "【%d 周年盛典】中关村行业答谢峰会盛大举行（%s）：未来 3 个月全渠道销量 +18%%、声望 %s，全员情绪 +12！" % [yr_g, ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)]
			state.add_chronicle("%d周年庆" % yr_g, msg_ag)
			return {"ok": true, "msg": msg_ag}
		"anniv_letter":
			var yr_l: int = int(ev.get("anniv_years", 5))
			state.add_reputation(2)
			for m_al in state.staff:
				m_al["mood"] = mini(100, int(m_al.get("mood", 75)) + 10)
				m_al["loyalty"] = mini(100, int(m_al.get("loyalty", 75)) + 6)
			var msg_al: String = "【%d 周年盛典】发表总裁致全员公开信，重温创业初心：全员情绪 +10、忠诚 +6、声望 %s！" % [yr_l, GameState.fmt_rep_delta(state.rep_last_delta)]
			state.add_chronicle("%d周年庆" % yr_l, msg_al)
			return {"ok": true, "msg": msg_al}
		"salary_approve":
			var ask_s: int = int(ev.get("ask_salary", 0))
			if not member.is_empty():
				var cur_ms2: int = TalentSim.current_base_salary(state, member)
				var tgt_ms2: int = maxi(cur_ms2 + 100, ask_s if ask_s > cur_ms2 else int(round(float(cur_ms2) * 1.18)))
				TalentSim.apply_member_base_salary(state, member, tgt_ms2)
				member["mood"] = mini(100, int(member.get("mood", 70)) + 28)
				member["loyalty"] = mini(100, int(member.get("loyalty", 70)) + 14)
				member["needs_raise"] = false
				member["last_raise_turn"] = state.turn_index
			var msg_sa: String = "已批准 %s 调薪至 ¥%d/月：情绪回升至 %d、忠诚度升至 %d！" % [tname, int(member.get("monthly_salary", ask_s)), int(member.get("mood", 90)), int(member.get("loyalty", 85))]
			state.add_inbox_message("talent", "批准加薪", "批准 %s 调薪诉求" % tname, msg_sa, "gold")
			return {"ok": true, "msg": msg_sa}
		"salary_defer":
			if not member.is_empty():
				member["mood"] = maxi(10, int(member.get("mood", 55)) - 10)
				member["loyalty"] = maxi(10, int(member.get("loyalty", 65)) - 8)
			var msg_sd: String = "暂缓了 %s 的调薪请求（情绪降至 %d、忠诚降至 %d），建议资金宽裕时尽快安抚。" % [tname, int(member.get("mood", 45)), int(member.get("loyalty", 57))]
			state.add_inbox_message("talent", "情绪预警", "暂缓 %s 加薪诉求" % tname, msg_sd, "danger")
			return {"ok": true, "msg": msg_sd}
		"retain_paid":
			if not member.is_empty():
				var old_s: int = TalentSim.current_base_salary(state, member)
				TalentSim.apply_member_base_salary(state, member, maxi(old_s + 100, int(round(float(old_s) * 1.2))))
				member["loyalty"] = mini(100, int(member.get("loyalty", 70)) + 22)
				member["mood"] = mini(100, int(member.get("mood", 70)) + 24)
				member["needs_raise"] = false
			var msg_rp: String = "成功高薪稳住 %s！忠诚度大幅提升至 %d、情绪回升至 %d，干劲十足！" % [tname, int(member.get("loyalty", 90)), int(member.get("mood", 92))]
			state.add_inbox_message("talent", "挖角化解", "高薪稳住 %s" % tname, msg_rp, "gold")
			return {"ok": true, "msg": msg_rp}
		"retain_talk":
			if not member.is_empty() and (state.reputation >= 25 or int(member.get("loyalty", 60)) >= 58):
				member["loyalty"] = mini(100, int(member.get("loyalty", 60)) + 6)
				member["mood"] = mini(100, int(member.get("mood", 70)) + 8)
				var msg_rt: String = "%s 被你的创业宏图打动，决定留下共创中关村辉煌（忠诚 +6、情绪 +8）！" % tname
				state.add_inbox_message("talent", "挖角化解", "挽留 %s 成功" % tname, msg_rt, "gold")
				return {"ok": true, "msg": msg_rt}
			if not member.is_empty():
				TalentSim.remove_poached_talent(state, tid)
			var msg_quit: String = "%s 婉拒了挽留，遗憾离职跳槽友商……（下次建议备足留任预算）" % tname
			state.add_inbox_message("talent", "员工跳槽", "%s 离职跳槽友商" % tname, msg_quit, "danger")
			return {"ok": true, "msg": msg_quit}
		"boost_rd":
			var p_brd: Dictionary = OperationsSim.primary_project(state)
			if not p_brd.is_empty():
				p_brd["progress"] = minf(98.0, float(p_brd.get("progress", 0.0)) + 22.0)
			if not member.is_empty():
				member["tech_skill"] = mini(99, int(member.get("tech_skill", 70)) + 2)
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			return {"ok": true, "msg": "研发攻坚大捷！主力项目进度 +22%%，%s 技术实力提升至 %d！" % [tname, int(member.get("tech_skill", 72))]}
		"steady_rd":
			var p_srd: Dictionary = OperationsSim.primary_project(state)
			if not p_srd.is_empty():
				p_srd["progress"] = minf(98.0, float(p_srd.get("progress", 0.0)) + 6.0)
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 3)
			return {"ok": true, "msg": "稳妥采纳 %s 建议，研发进度 +6%%，团队士气平稳。" % tname}
		"boost_sales":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.16)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			state.add_reputation(3)
			if not member.is_empty():
				member["biz_skill"] = mini(99, int(member.get("biz_skill", 70)) + 2)
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 6)
			return {"ok": true, "msg": "海淀高校联合展台人气爆棚！未来 2 月销量 +16%%、声望 %s，%s 商务能力 +2！" % [GameState.fmt_rep_delta(state.rep_last_delta), tname]}
		"steady_sales":
			state.add_reputation(1)
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 4)
			return {"ok": true, "msg": "%s 代表公司参会交流，公司声望 %s。" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"publish_whitepaper":
			state.add_reputation(2)
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 4)
			return {"ok": true, "msg": "%s 的技术白皮书登上行业核心期刊，公司声望 %s，团队士气稳步提升！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"keep_bid_relation":
			if not member.is_empty():
				member["biz_skill"] = mini(99, int(member.get("biz_skill", 65)) + 1)
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 4)
			return {"ok": true, "msg": "%s 稳健维系了政企客户关系，商务能力 +1、忠诚 +4！" % tname}
		"team_salon":
			for m2 in state.staff:
				m2["loyalty"] = mini(100, int(m2.get("loyalty", 75)) + 8)
				m2["affection"] = mini(100, int(m2.get("affection", 40)) + 8)
			state.add_reputation(2)
			return {"ok": true, "msg": "中关村技术沙龙圆满举办！全员忠诚 +8、默契 +8，行业声望 %s！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_media_yes":
			state.add_reputation(6)
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.12)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			return {"ok": true, "msg": "《中关村商报》头版人物专访反响热烈！公司声望 %s，未来 2 个月销量 +12%%！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_grant_cash":
			var g_amt: int = int(ch.get("grant_amount", 25000))
			state.cash += g_amt
			state.record_ledger("non_operating", g_amt)
			state.add_reputation(2)
			return {"ok": true, "msg": "海淀高新扶持资金 ¥%d 已拨付到账，声望 %s！" % [g_amt, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"visitor_grant_rd":
			state.add_reputation(3)
			var p_grd: Dictionary = OperationsSim.primary_project(state)
			if not p_grd.is_empty():
				p_grd["progress"] = minf(99.0, float(p_grd.get("progress", 0.0)) + 18.0)
				return {"ok": true, "msg": "京城科研院所专家联合攻关成功！【%s】研发进度跃升 +18%%，声望 %s！" % [String(p_grd.get("name", "主力项目")), GameState.fmt_rep_delta(state.rep_last_delta)]}
			var p_amt: int = int(ch.get("pre_amount", 15000))
			state.cash += p_amt
			state.record_ledger("non_operating", p_amt)
			return {"ok": true, "msg": "获批预研资助金 ¥%d，公司声望 %s！" % [p_amt, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"visitor_bank_loan":
			var add_loan: int = int(ch.get("loan_amount", 100000))
			state.cash += add_loan
			state.add_debt(add_loan, 0.0045)
			state.record_ledger("financing_in", add_loan)
			return {"ok": true, "msg": "低息科技成长贷 ¥%d 已放款（月息 %.2f%%），可加速扩张！" % [add_loan, state.debt_monthly_rate * 100.0]}
		"visitor_decline_bank":
			state.add_reputation(2)
			return {"ok": true, "msg": "礼貌谢绝信贷，稳健财务获中关村银行赞誉（声望 %s）。" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_univ_lab":
			state.add_rd_bonus(0.02)
			state.add_reputation(4)
			for ml in state.staff:
				if String(ml.get("room", "")) == "lab":
					ml["tech_skill"] = mini(99, int(ml.get("tech_skill", 65)) + 1)
			return {"ok": true, "msg": "与学院路高校共建产学研联合实验室成功！永久研发提速 +2%%、声望 %s、研发全员技术 +1！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_univ_talk":
			state.add_reputation(2)
			for mt in state.staff:
				mt["loyalty"] = mini(100, int(mt.get("loyalty", 75)) + 3)
			return {"ok": true, "msg": "高校创业分享会掌声雷动！公司声望 %s，全员忠诚 +3！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_buyer_cash":
			var d_amt: int = int(ch.get("deal_amount", 22000))
			state.cash += d_amt
			state.total_revenue += d_amt
			state.record_ledger("other_operating_rev", d_amt)
			state.add_reputation(2)
			return {"ok": true, "msg": "与华北渠道大买家签下季度集采框架，预付款 ¥%d 立即到账，声望 %s！" % [d_amt, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"visitor_buyer_promo":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.15)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			for ms in state.staff:
				if String(ms.get("room", "")) == "sales":
					ms["biz_skill"] = mini(99, int(ms.get("biz_skill", 65)) + 1)
			return {"ok": true, "msg": "华北渠道联合推广会大获成功！未来 2 月全渠道销量 +15%，销售部全员商务 +1！"}
		"visitor_global_oem_cash":
			var oem_amt: int = int(ch.get("deal_amount", 26000))
			state.cash += oem_amt
			state.total_revenue += oem_amt
			state.record_ledger("other_operating_rev", oem_amt)
			state.add_reputation(3)
			return {"ok": true, "msg": "与海外渠道代表安德森签下出海样机协议，外汇预付款 ¥%d 到账，声望 %s！" % [oem_amt, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"visitor_global_oem_promo":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.16)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			state.add_reputation(5)
			for ms_g in state.staff:
				if String(ms_g.get("room", "")) == "sales":
					ms_g["biz_skill"] = mini(99, int(ms_g.get("biz_skill", 65)) + 1)
			return {"ok": true, "msg": "成功联手打造海外旗舰品牌馆！未来 2 月全渠道销量 +16%%，声望 %s，销售团队商务 +1！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_cloud_talk":
			state.add_reputation(3)
			for ml_c in state.staff:
				if String(ml_c.get("room", "")) == "lab":
					ml_c["loyalty"] = mini(100, int(ml_c.get("loyalty", 75)) + 5)
			return {"ok": true, "msg": "受邀发表信创云架构主题演讲赢得满堂喝彩！声望 %s，研发团队忠诚 +5！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_vc_deal":
			var vc_amt: int = int(ch.get("vc_amount", 120000))
			state.cash += vc_amt
			state.add_debt(vc_amt, 0.0035)
			state.record_ledger("financing_in", vc_amt)
			state.add_reputation(4)
			return {"ok": true, "msg": "获科创基金战略可转债注资 ¥%d（综合月息 %.2f%%），行业声望 %s！" % [vc_amt, state.debt_monthly_rate * 100.0, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"visitor_vc_decline":
			state.add_reputation(5)
			return {"ok": true, "msg": "坚守独立自主控股权，赢得中关村创投圈高度敬意（声望 %s）！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_platform_yes":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.18)
			state.temp_sales_months = maxi(state.temp_sales_months, 3)
			# 永久渠道加成与读档端同一上限（GameState.SALES_BONUS_CAP），避免存读往返被单边截断
			state.sales_bonus = minf(GameState.SALES_BONUS_CAP, state.sales_bonus + 0.02)
			state.add_reputation(4)
			return {"ok": true, "msg": "登上国民级线上分发平台首屏推荐！未来 3 月销量 +18%%、永久渠道 +2%%、声望 %s！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_platform_free":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.06)
			state.temp_sales_months = maxi(state.temp_sales_months, 1)
			state.add_reputation(2)
			return {"ok": true, "msg": "已完成线上平台免费入驻，品牌声望 %s，下月销量 +6%%！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_cloud_cert":
			state.add_rd_bonus(0.02)
			state.add_reputation(5)
			var p_cc: Dictionary = OperationsSim.primary_project(state)
			if not p_cc.is_empty():
				p_cc["progress"] = minf(98.0, float(p_cc.get("progress", 0.0)) + 16.0)
			return {"ok": true, "msg": "顺利通过全国产信创云生态互认证！永久研发 +2%%、主力项目 +16%%、声望 %s！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_ai_compute":
			state.add_reputation(5)
			var p_ai: Dictionary = OperationsSim.primary_project(state)
			if not p_ai.is_empty():
				p_ai["progress"] = minf(98.0, float(p_ai.get("progress", 0.0)) + 26.0)
			for m_ai in state.staff:
				if String(m_ai.get("room", "")) == "lab":
					m_ai["tech_skill"] = mini(99, int(m_ai.get("tech_skill", 70)) + 2)
			return {"ok": true, "msg": "成功接入北京开放万卡智算集群！主力研发跃升 +26%%、研发全员技术 +2、声望 %s！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"visitor_ai_open":
			state.add_reputation(4)
			state.add_rd_bonus(0.01)
			return {"ok": true, "msg": "开源工具链赢得海淀开发者社区赞誉！声望 %s、永久研发效率 +1%%！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"patch_own_prod":
			var patch_pid: int = int(ch.get("product_id", -1))
			var p_nm_out: String = "主力自研产品"
			var patch_gain := 0
			for op_p in state.own_products:
				if int(op_p.get("id", -1)) == patch_pid:
					var old_score: int = int(op_p.get("weighted_score", 70))
					patch_gain = OperationsSim.post_launch_gain(op_p, 2)
					op_p["weighted_score"] = old_score + patch_gain
					if not bool(op_p.get("acquired_from_rival", false)):
						state.record_premium_threshold_crossing(old_score, int(op_p["weighted_score"]))
					op_p["focus_extra_life"] = int(op_p.get("focus_extra_life", 0)) + 4
					p_nm_out = String(op_p.get("name", p_nm_out))
					break
			state.add_reputation(2)
			if not member.is_empty():
				member["tech_skill"] = mini(99, int(member.get("tech_skill", 70)) + 1)
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 6)
			return {"ok": true, "msg": "【%s】内核优化补丁发布成功！%s、寿命 +4 月，%s 技术 +1、声望 %s！" % [p_nm_out, OperationsSim.score_gain_text(patch_gain), tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"spawn_vip_order":
			var pool_vip: Array = []
			for op_v in state.own_products:
				if bool(op_v.get("obsolete", false)):
					continue
				var base_p_v: int = int(op_v.get("base_price", op_v.get("sell_price", 1000)))
				var fair_p_v: int = mini(int(op_v.get("sell_price", base_p_v)), int(round(float(base_p_v) * 1.35)))
				pool_vip.append({"key": "own:%d" % int(op_v["id"]), "name": String(op_v["name"]), "price": fair_p_v})
			for ag_v in state.agencies:
				if bool(ag_v.get("retired", false)):
					continue
				var base_a_v: int = int(ag_v.get("retail_price", ag_v.get("sell_price", 1000)))
				var fair_a_v: int = mini(int(ag_v.get("sell_price", base_a_v)), int(round(float(base_a_v) * 1.25)))
				pool_vip.append({"key": "ag:%d" % int(ag_v["pid"]), "name": String(ag_v["name"]), "price": fair_a_v})
			if not member.is_empty():
				member["biz_skill"] = mini(99, int(member.get("biz_skill", 65)) + 2)
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 6)
			if not pool_vip.is_empty() and state.pending_orders.size() < 6:
				var pv_pick: Dictionary = pool_vip[0]
				var o_qty_v: int = maxi(15, int(round(30.0 * EstateSim.era_market_scale(state.year) / 5.0)) * 5)
				var o_price_v: int = int(round(float(int(pv_pick["price"])) * 1.18))
				state.pending_orders.append({
					"id": state.next_order_id,
					"kind": "tender",
					"client_name": "%s引荐 · 海淀政企重点急单" % tname,
					"product_key": String(pv_pick["key"]),
					"product_name": String(pv_pick["name"]),
					"qty": o_qty_v,
					"unit_price": o_price_v,
					"expires_in": 3,
				})
				state.next_order_id += 1
				return {"ok": true, "msg": "%s 锁定政企 1.18× 高溢价急单：【%s】×%d 台（¥%d/台），请前往【市场订单】交付！" % [tname, String(pv_pick["name"]), o_qty_v, o_price_v]}
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.14)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			return {"ok": true, "msg": "%s 成功打通海淀政企采购渠道，未来 2 月全渠道销量 +14%%！" % tname}
		"visitor_decline":
			state.add_reputation(1)
			return {"ok": true, "msg": "礼貌送别访客，专注主业稳健前行（声望 %s）。" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"rival_bid_license":
			var b_pid: int = int(ch.get("product_id", -1))
			var b_rid: int = int(ch.get("rival_id", -1))
			var b_rname: String = String(ch.get("rival_name", "友商"))
			var b_upfront: int = int(ch.get("upfront", 18000))
			var b_monthly: int = int(ch.get("monthly_fee", 4000))
			var b_pname: String = String(ch.get("product_name", "自研爆款"))
			var target_op_b: Dictionary = {}
			for op_b in state.own_products:
				if int(op_b.get("id", -1)) == b_pid:
					target_op_b = op_b
					break
			var lic_arr: Array = target_op_b.get("patent_licensed_rivals", []) if not target_op_b.is_empty() else []
			if OperationsSim.has_patent_license(lic_arr, b_rid) or lic_arr.size() >= 2:
				return {"ok": true, "msg": "【%s】渠道授权名额已达上限或已授权该友商，本次洽谈和平收场。" % b_pname}
			if not _collect_product_bid(state, b_rid, b_upfront):
				return {"ok": true, "msg": "【%s】已无法支付首期授权费，洽谈结束，未授出渠道权。" % b_rname}
			if not target_op_b.is_empty():
				lic_arr.append(b_rid)
				target_op_b["patent_licensed_rivals"] = lic_arr
				target_op_b["awareness"] = minf(100.0, float(target_op_b.get("awareness", 50.0)) + 10.0)
				target_op_b["patent_income_total"] = int(target_op_b.get("patent_income_total", 0)) + b_upfront
				b_pname = String(target_op_b.get("name", b_pname))
			state.cash += b_upfront
			state.total_revenue += b_upfront
			state.total_patent_income += b_upfront
			state.record_ledger("other_operating_rev", b_upfront)
			state.add_reputation(2)
			RivalrySim.adjust_rival_relation(state, b_rid, 14)
			state.active_patent_royalties.append({
				"product_id": b_pid,
				"product_name": b_pname,
				"rival_id": b_rid,
				"rival_name": b_rname,
				"monthly_fee": b_monthly,
				"months_left": 12,
			})
			state.add_chronicle("渠道授权", "向【%s】开放【%s】渠道代理授权（首付 %s + 12月分成）" % [b_rname, b_pname, ThemeFactory.fmt_compact_money(b_upfront)])
			return {"ok": true, "msg": "已授权【%s】代理分销【%s】，首付 ¥%d 到账，未来 12 个月按对方现金每月最多分成 ¥%d，双方关系 +14！" % [b_rname, b_pname, b_upfront, b_monthly]}
		"rival_bid_sell":
			var s_pid: int = int(ch.get("product_id", -1))
			var s_rid: int = int(ch.get("rival_id", -1))
			var s_rname: String = String(ch.get("rival_name", "友商"))
			var s_price: int = int(ch.get("buyout_price", 80000))
			var sold_op: Dictionary = {}
			for oi in range(state.own_products.size()):
				if int((state.own_products[oi] as Dictionary).get("id", -1)) == s_pid:
					if not _collect_product_bid(state, s_rid, s_price):
						return {"ok": true, "msg": "【%s】已无法支付买断款，交易取消，版权和库存仍归我方。" % s_rname}
					sold_op = state.own_products[oi] as Dictionary
					state.own_products.remove_at(oi)
					break
			if sold_op.is_empty():
				return {"ok": true, "msg": "该产品已不在售，版权交割已自动结案。"}
			var rem_sold_stk: int = maxi(0, int(sold_op.get("stock", 0)))
			if rem_sold_stk > 0:
				var sold_cogs: int = GameState.consume_stock_cost(sold_op, false, rem_sold_stk)
				state.record_ledger("sales_cogs", sold_cogs)
			OperationsSim._purge_orders_for_own_product(state, s_pid)
			var kept_roy: Array = []
			for roy_s in state.active_patent_royalties:
				if int((roy_s as Dictionary).get("product_id", -1)) != s_pid:
					kept_roy.append(roy_s)
			state.active_patent_royalties = kept_roy
			state.cash += s_price
			state.total_revenue += s_price
			state.record_ledger("other_operating_rev", s_price)
			state.add_reputation(2)
			RivalrySim.adjust_rival_relation(state, s_rid, 10)
			state.rival_products.append({
				"id": state.next_rival_prod_id,
				"rival_id": s_rid,
				"rival_name": s_rname,
				"name": String(sold_op.get("name", "收购产品")),
				"category_id": int(sold_op.get("category_id", 0)),
				"quality": int(sold_op.get("weighted_score", 75)),
				"price": int(sold_op.get("sell_price", 1000)),
				"release_turn": state.turn_index,
				"age_months": 0,
				"monthly_sales": maxi(35, int(round(float(int(sold_op.get("last_month_sold", 40))) / maxf(0.1, EstateSim.era_market_scale(state.year))))),
				"total_sold": 0,
			})
			state.next_rival_prod_id += 1
			var s_nm: String = String(sold_op.get("name", "自研产品"))
			state.add_chronicle("版权出让", "高价将【%s】全部版权出让予【%s】，一次性套现 %s！" % [s_nm, s_rname, ThemeFactory.fmt_compact_money(s_price)])
			return {"ok": true, "msg": "【%s】版权交割完成！一次性套现 ¥%d 入账，声望 %s，可集中兵力开发下一代旗舰！" % [s_nm, s_price, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"rival_bid_keep":
			var k_pid: int = int(ch.get("product_id", -1))
			for op_k in state.own_products:
				if int(op_k.get("id", -1)) == k_pid:
					op_k["awareness"] = minf(100.0, float(op_k.get("awareness", 50.0)) + 6.0)
					break
			state.add_reputation(1)
			return {"ok": true, "msg": "婉拒友商报价，坚持核心产品独家自营，市场热度 +6、声望 %s！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"encourage_free":
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 3)
			return {"ok": true, "msg": "口头肯定了 %s 的贡献并许诺年底激励（零支出，忠诚 +3）。" % tname}
		"crisis_recall_full":
			state.add_reputation(4)
			var rp_id: int = int(ch.get("product_id", -1))
			for op_rc in state.own_products:
				if int(op_rc.get("id", -1)) == rp_id:
					op_rc["awareness"] = minf(100.0, float(op_rc.get("awareness", 50.0)) + 8.0)
					break
			state.record_decision("crisis", "批次品控危机", "主动召回补偿", {"summary": "斥资 %s 守住口碑（声望 %s）" % [ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			state.add_chronicle("品控担当", "面对批次缺陷主动斥资 %s 全额召回，赢回用户信任！" % ThemeFactory.fmt_compact_money(cost))
			return {"ok": true, "msg": "已启动全额召回与换新方案！虽然破费 ¥%d，但赢得消费者交口称赞（声望 %s）！" % [cost, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"crisis_recall_cover":
			state.add_reputation(-6)
			state.temp_sales_penalty = minf(state.temp_sales_penalty, -0.10)
			state.temp_sales_penalty_months = maxi(state.temp_sales_penalty_months, 3)
			state.story_flags["covered_recall"] = true
			state.record_decision("crisis", "批次品控危机", "内部静默返修", {"summary": "保住现金，但声望 -6、3月销量 -10%（埋下口碑隐患）", "tone": "bad"})
			return {"ok": true, "msg": "已选择静默返修压下舆情：虽省下现金，但负面口碑发酵（声望 -6，未来 3 月销量 -10%%）。"}
		"crisis_supply_buy":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.08)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			state.add_reputation(3)
			state.record_decision("crisis", "上游断供涨价", "高价锁现货保供", {"summary": "斥资 %s 保住交付（2月销量 +8%%，声望 +3）" % ThemeFactory.fmt_compact_money(cost), "tone": "good"})
			return {"ok": true, "msg": "高价锁定现货渠道确保不断货！客户赞誉交付稳健（未来 2 月销量 +8%%，声望 %s）。" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"crisis_supply_alt":
			state.temp_sales_penalty = minf(state.temp_sales_penalty, -0.12)
			state.temp_sales_penalty_months = maxi(state.temp_sales_penalty_months, 2)
			var pr_alt: Dictionary = OperationsSim.primary_project(state)
			var alt_note: String = ""
			if not pr_alt.is_empty():
				pr_alt["progress"] = minf(98.0, float(pr_alt.get("progress", 0.0)) + 14.0)
				alt_note = "倒逼【%s】国产替代攻关进度 +14%%！" % String(pr_alt["name"])
			else:
				state.add_rd_bonus(0.01)
				alt_note = "倒逼团队沉淀替代方案（永久研发 +1%%）！"
			state.record_decision("crisis", "上游断供涨价", "暂缓出货换替代方案", {"summary": "2月销量 -12%，但" + alt_note, "tone": "warn"})
			return {"ok": true, "msg": "选择暂缓出货改换国产替代方案：未来 2 月销量 -12%%，但%s" % alt_note}
		"crisis_spinoff_retain":
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 70)) + 24)
				var old_sp: int = TalentSim.current_base_salary(state, member)
				TalentSim.apply_member_base_salary(state, member, maxi(old_sp + 100, int(round(float(old_sp) * 1.15))))
			for m_sr in state.staff:
				m_sr["loyalty"] = mini(100, int(m_sr.get("loyalty", 75)) + 6)
			state.add_reputation(2)
			state.record_decision("crisis", "核心骨干单飞预警", "重金期权挽留", {"summary": "留住 %s，全员忠诚 +6、声望 +2" % tname, "tone": "good"})
			return {"ok": true, "msg": "重金授予期权并提拔 %s！不仅留住核心骨干，更稳住全员军心（全员忠诚 +6）！" % tname}
		"crisis_spinoff_bless":
			for i_sb in range(state.staff.size()):
				if int(state.staff[i_sb].get("id", -1)) == tid:
					state.staff.remove_at(i_sb)
					break
			TalentSim._clear_talent_assignments(state, tid, "")
			state.add_reputation(5)
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.10)
			state.temp_sales_months = maxi(state.temp_sales_months, 3)
			state.record_decision("crisis", "核心骨干单飞预警", "大度祝福生态合作", {"summary": "%s 离职创业，但获生态反哺（声望 +5，3月销量 +10%%）" % tname, "tone": "good"})
			state.add_chronicle("大度格局", "支持骨干 %s 内部孵化外出创业并达成上下游协作，赢得中关村美誉！" % tname)
			return {"ok": true, "msg": "大度祝福 %s 出去闯荡并签下生态协作协议：团队惜别一员大将，但收获满村口碑（声望 %s，3月销量 +10%%）！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"crisis_spinoff_enforce":
			if not member.is_empty():
				member["loyalty"] = clampi(int(member.get("loyalty", 70)) - 22, 15, 100)
			for m_se in state.staff:
				m_se["loyalty"] = clampi(int(m_se.get("loyalty", 75)) - 6, 15, 100)
			state.record_decision("crisis", "核心骨干单飞预警", "竞业协议强硬压制", {"summary": "零成本强留 %s，但全员忠诚 -6" % tname, "tone": "bad"})
			return {"ok": true, "msg": "动用竞业条款强行叫停 %s 创业计划：人员暂留，但内部气氛骤冷（该员工忠诚 -22，全员忠诚 -6）。" % tname}
		"crisis_default_sue", "crisis_default_grace":
			# 旧版没有挂应收账款，存档中的旧事件不能据此产生额外收支。
			return {"ok": true, "msg": "核对后没有未收货款。旧渠道事件已结案，现金不变。"}
		"demo_campaign":
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.10)
			state.temp_sales_months = maxi(state.temp_sales_months, 3)
			state.record_decision("sales", "渠道巡展", "联合路演", {"summary": "支出 %s，未来 3 个月推广加成至少 10%%" % ThemeFactory.fmt_money(cost)})
			return {"ok": true, "msg": "联合路演已启动，支付 %s。未来 3 个月推广加成至少 10%%，记得检查现货。" % ThemeFactory.fmt_money(cost)}
		"demo_feedback", "workshop_tech", "workshop_sales":
			var field := "biz_skill" if action == "workshop_sales" else "tech_skill"
			var gain := 0
			for employee in state.staff:
				var old_value := int(employee.get(field, 0))
				var increment := clampi(100 - old_value, 0, 2)
				employee[field] = old_value + increment
				gain += increment
			var topic := "销售演练" if field == "biz_skill" else ("客户反馈复盘" if action == "demo_feedback" else "技术实训")
			state.record_decision("staff", topic, "团队培训", {"summary": "全员合计提升 %d 点" % gain})
			return {"ok": true, "msg": "%s结束，全员%s能力合计提升 %d 点。" % [topic, "业务" if field == "biz_skill" else "技术", gain]}
		"crisis_pr_fight":
			state.add_reputation(6)
			for op_pf in state.own_products:
				op_pf["awareness"] = minf(100.0, float(op_pf.get("awareness", 50.0)) + 12.0)
			state.record_decision("crisis", "恶意舆论抹黑", "硬核发布会辟谣", {"summary": "斥资 %s 彻底反转舆情（声望 +6，热度 +12）" % ThemeFactory.fmt_compact_money(cost), "tone": "good"})
			return {"ok": true, "msg": "召开硬核拆机评测发布会当场打假！舆情彻底反转（声望 %s，自研全线热度 +12）！" % GameState.fmt_rep_delta(state.rep_last_delta)}
		"crisis_pr_ignore":
			state.add_reputation(-4)
			var pr_ig: Dictionary = OperationsSim.primary_project(state)
			if not pr_ig.is_empty():
				pr_ig["progress"] = minf(98.0, float(pr_ig.get("progress", 0.0)) + 12.0)
			state.record_decision("crisis", "恶意舆论抹黑", "冷处理专注研发", {"summary": "零支出但声望 -4，主力在研 +12%", "tone": "warn"})
			return {"ok": true, "msg": "选择不打口水战、埋头做产品：短期声望 -4，主力在研项目提速 +12%%。"}
		_:
			if not member.is_empty():
				member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 10)
			return {"ok": true, "msg": "已发放慰问补贴，%s 深受鼓舞（忠诚 +10）。" % tname}


static func try_spawn_business_crisis(state: GameState, rng: RandomNumberGenerator, events: Array) -> bool:
	if state == null or not state.pending_npc_event.is_empty():
		return false
	var last_ct: int = int(state.story_flags.get("last_crisis_turn", -99))
	if state.turn_index - last_ct < 11:
		return false
	# 现金极度紧绷时不落井下石，防止新手期或困难开局直接死锁破产
	var safe_cash: int = maxi(40000, int(round(32000.0 * EstateSim.era_ops_mult(state.year))))
	if state.cash < safe_cash:
		return false
	if rng.randf() >= 0.42:
		return false
	var pool: Array[String] = []
	var partner := {}
	for dist in state.distributors:
		if int(dist.get("last_trade_turn", -99)) == state.turn_index - 1 and int(dist.get("last_month_rev", 0)) > int(partner.get("last_month_rev", 0)):
			partner = dist
	if not partner.is_empty() and not state.own_products.is_empty():
		pool.append("demo_campaign")
	for prod in state.own_products:
		if prod.get("kind", "") == "hardware" and not bool(prod.get("obsolete", false)):
			pool.append("supply_shortage")
			break
	if not state.own_products.is_empty():
		pool.append("quality_recall")
	if not state.own_products.is_empty() or not state.agencies.is_empty():
		pool.append("pr_storm")
	elif not state.staff.is_empty():
		pool.append("workshop")
	if state.staff.size() >= 5:
		pool.append("exec_spinoff")
	if pool.is_empty():
		return false
	var pick_kind: String = pool[rng.randi_range(0, pool.size() - 1)]
	state.story_flags["last_crisis_turn"] = state.turn_index

	match pick_kind:
		"quality_recall":
			var op_r: Dictionary = state.own_products[0] as Dictionary
			var op_nm: String = String(op_r.get("name", "自研新品"))
			var rc_cost: int = scaled_event_cash(state, 14000, "major")
			state.pending_npc_event = {
				"kind": "crisis_quality_recall",
				"staff_id": -1,
				"staff_name": "品控主管",
				"staff_member": {"id": 8, "name": "品控主管", "gender": "女", "age": 33, "tech_skill": 86, "biz_skill": 70, "loyalty": 99, "monthly_salary": 0, "trait": "质量保障负责人"},
				"title": "【突发危机】%s 曝出批次品控隐患！" % op_nm,
				"dialogue": "“老板紧急情况！质检复核发现【%s】近期出货批次存在偶发稳定性缺陷，已有大客户致电反馈。公开召回要赔一大笔钱，压下来又怕日后暴雷，您拍板吧！”" % op_nm,
				"choices": [
					{"label": "主动公开召回并免费换新（¥%d）" % rc_cost, "desc": "忍痛承担 ¥%d 召回成本，但守住口碑（声望 +4，产品热度 +8）。" % rc_cost, "action": "crisis_recall_full", "cost": rc_cost, "product_id": int(op_r.get("id", -1))},
					{"label": "内部静默返修、暂不公告（¥0）", "desc": "保住当下现金流，但口碑受损（声望 -6，3月销量 -10%，且可能埋下长期隐患）。", "action": "crisis_recall_cover", "cost": 0},
				],
			}
		"supply_shortage":
			var sp_cost: int = scaled_event_cash(state, 16000, "major")
			state.pending_npc_event = {
				"kind": "crisis_supply_shortage",
				"staff_id": -1,
				"staff_name": "供应链总监",
				"staff_member": {"id": 10, "name": "供应链总监", "gender": "男", "age": 38, "tech_skill": 78, "biz_skill": 88, "loyalty": 99, "monthly_salary": 0, "trait": "上游采供与物料调度"},
				"title": "【突发危机】上游核心元器件断供涨价！",
				"dialogue": "“老板，海外上游晶圆与关键组件突发紧缺，现货报价一夜暴涨！要么加价抢一批现货保交付，要么先放缓发货、倒逼咱们研发改用替代方案！”",
				"choices": [
					{"label": "加价锁定上游现货保供应（¥%d）" % sp_cost, "desc": "支付 ¥%d 锁货费，客户赞誉交付稳健（2月销量 +8%%，声望 +3）。" % sp_cost, "action": "crisis_supply_buy", "cost": sp_cost},
					{"label": "暂缓交付、倒逼国产替代攻关（¥0）", "desc": "零额外支出，未来 2 月销量 -12%，但主力在研进度 +14%（无在研则永久研发 +1%）。", "action": "crisis_supply_alt", "cost": 0},
				],
			}
		"exec_spinoff":
			var lead_m: Dictionary = state.staff[rng.randi_range(0, state.staff.size() - 1)] as Dictionary
			for m_cand in state.staff:
				if int(m_cand.get("tech_skill", 0)) + int(m_cand.get("biz_skill", 0)) > int(lead_m.get("tech_skill", 0)) + int(lead_m.get("biz_skill", 0)):
					lead_m = m_cand
			var l_nm: String = String(lead_m.get("name", "核心骨干"))
			var l_id: int = int(lead_m.get("id", -1))
			var keep_c: int = maxi(TalentSim.current_base_salary(state, lead_m) * 6, scaled_event_cash(state, 12000, "medium"))
			state.pending_npc_event = {
				"kind": "crisis_exec_spinoff",
				"staff_id": l_id,
				"staff_name": l_nm,
				"staff_member": lead_m.duplicate(true),
				"title": "【突发危机】骨干 %s 萌生单飞创业念头！" % l_nm,
				"dialogue": "“老板，跟您干了这么久学到很多……最近有投资人找到我，想投我出去单干。我知道这事让您为难，您给我指条明路吧。”",
				"choices": [
					{"label": "重金期权挽留并加薪 15%%（¥%d）" % keep_c, "desc": "留住 %s（忠诚 +24），全员军心大振（全员忠诚 +6，声望 +2）。" % l_nm, "action": "crisis_spinoff_retain", "cost": keep_c},
					{"label": "大度支持孵化、签生态协作（¥0，离职）", "desc": "%s 离职创业，但好聚好散赢得满村赞誉（声望 +5，3月销量 +10%%）。" % l_nm, "action": "crisis_spinoff_bless", "cost": 0},
					{"label": "动用竞业协议强硬叫停（¥0）", "desc": "零支出强行留人，但对方忠诚 -22、全员忠诚 -6。", "action": "crisis_spinoff_enforce", "cost": 0},
				],
			}
		"demo_campaign":
			var revenue := int(partner.last_month_rev)
			var fee := mini(scaled_event_cash(state, 15000, "major"), maxi(1, roundi(revenue * 0.10)))
			state.pending_npc_event = {
				"kind": "channel_demo", "staff_id": -1, "staff_name": "渠道经理",
				"staff_member": {"id": 14, "name": "渠道经理", "gender": "女", "age": 38, "trait": "渠道合作"},
				"title": "分销商邀请我们做联合路演",
				"dialogue": "「%s」上月提走了 %d 件「%s」，回款 %s。他们愿意借出场地。咱们做三个月巡展，还是请工程师听听老顾客的意见？" % [
					partner.name, partner.last_month_sold, partner.last_product, ThemeFactory.fmt_money(revenue)],
				"choices": [
					{"label": "联合路演 · %s" % ThemeFactory.fmt_money(fee), "desc": "立即支付推广费，未来 3 个月推广加成至少 10%，与同类加成取较高值。", "action": "demo_campaign", "cost": fee},
					{"label": "组织客户反馈会", "desc": "不花现金，全员技术 +2，最高 100。", "action": "demo_feedback", "cost": 0},
				],
			}
		"workshop":
			state.pending_npc_event = {
				"kind": "startup_workshop", "staff_id": -1, "staff_name": "创业园导师",
				"staff_member": {"id": 10, "name": "创业园导师", "gender": "男", "age": 44, "trait": "团队培训"},
				"title": "创业园开放日 · 首款产品怎么起步？",
				"dialogue": "园里给咱们留了一间实训室。上午拆机做原型，下午模拟客户谈判。团队只能抽出半天，想练哪一项？",
				"choices": [
					{"label": "打磨产品原型", "desc": "全员技术 +2，最高 100。", "action": "workshop_tech", "cost": 0},
					{"label": "练习客户谈判", "desc": "全员业务 +2，最高 100。", "action": "workshop_sales", "cost": 0},
				],
			}
		_:
			var pr_cost: int = scaled_event_cash(state, 13000, "medium")
			state.pending_npc_event = {
				"kind": "crisis_pr_storm",
				"staff_id": -1,
				"staff_name": "公关经理",
				"staff_member": {"id": 16, "name": "公关经理", "gender": "男", "age": 31, "tech_skill": 65, "biz_skill": 90, "loyalty": 99, "monthly_salary": 0, "trait": "品牌危机公关"},
				"title": "【突发危机】竞争对手暗中散播负面评测！",
				"dialogue": "“老板不好了！市面上突然冒出一堆针对 %s 主力产品的恶意拆解与不实传言，背后隐约有友商推波助澜。咱们是立刻开硬核发布会正面打假，还是冷处理埋头研发？”" % state.company_name,
				"choices": [
					{"label": "召开硬核拆机评测发布会辟谣（¥%d）" % pr_cost, "desc": "斥资 ¥%d 彻底反转舆情（声望 +6，自研全线热度 +12）。" % pr_cost, "action": "crisis_pr_fight", "cost": pr_cost},
					{"label": "不打口水战，专注打磨下一代（¥0）", "desc": "零支出但短期声望 -4，团队凝聚力转向研发（主力在研 +12%）。", "action": "crisis_pr_ignore", "cost": 0},
				],
			}

	events.append({
		"type": "npc_event",
		"room": "boss",
		"title": String(state.pending_npc_event["title"]),
		"text": String(state.pending_npc_event["title"]) + "，请到总裁办选择方案。",
	})
	return true


static func try_spawn_rival_product_bid(state: GameState, rng: RandomNumberGenerator, events: Array) -> bool:
	if state == null or not state.pending_npc_event.is_empty():
		return false
	var act_rvs: Array = RivalAiSim.active_rivals(state)
	if act_rvs.is_empty():
		return false
	var best_op: Dictionary = {}
	for op in state.own_products:
		var sc: int = int(op.get("weighted_score", 0))
		var age: int = int(op.get("age_months", 0))
		if sc >= 74 and age <= 36 and (best_op.is_empty() or sc > int(best_op.get("weighted_score", 0))):
			best_op = op
	if best_op.is_empty():
		return false
	var op_id: int = int(best_op.get("id", -1))
	var op_name: String = String(best_op.get("name", "自研爆款"))
	var op_score: int = int(best_op.get("weighted_score", 78))
	var raw_op_p: int = int(best_op.get("sell_price", 1000))
	var base_op_p: int = int(best_op.get("base_price", raw_op_p))
	var op_price: int = maxi(400, mini(raw_op_p, int(round(float(base_op_p) * 1.35))))
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var upfront: int = maxi(12000, int(round(float(op_price) * (10.0 + float(op_score) * 0.22) * ops_m / 1000.0)) * 1000)
	var monthly_r: int = maxi(2500, int(round(float(upfront) * 0.16 / 500.0)) * 500)
	var buyout_offer: int = maxi(65000, int(round(float(op_price) * (34.0 + float(op_score) * 0.85) * ops_m / 1000.0)) * 1000)
	# 保持一次抽签，沿名单选择能兑现两种报价的买家。没有合格买家时不打扰玩家。
	var start := rng.randi_range(0, act_rvs.size() - 1)
	var rv_pick := {}
	for i in range(act_rvs.size()):
		var bidder: Dictionary = act_rvs[(start + i) % act_rvs.size()]
		if int(bidder.get("id", -1)) >= 0 and int(bidder.get("cash", 0)) >= maxi(upfront, buyout_offer):
			rv_pick = bidder
			break
	if rv_pick.is_empty():
		return false
	var rvid: int = int(rv_pick["id"])
	var rv_name: String = String(rv_pick.get("name", "中关村友商"))
	var ceo_name: String = rival_ceo_name(rv_pick)

	state.pending_npc_event = {
		"kind": "rival_product_bid",
		"staff_id": -1,
		"staff_name": ceo_name,
		"staff_member": rival_ceo_portrait_member(rv_pick),
		"title": "【友商登门洽购】%s %s求代理/求购【%s】" % [rv_name, ceo_name, op_name],
		"dialogue": "“%s 老板，贵司自研的【%s】（%d分）在中关村卖得太火了！我们 %s 诚意登门：您看是授权我们代理分销（首付 %s + 12月渠道分成），还是以 %s 高价将版权出让给我们？”" % [
			state.company_name,
			op_name,
			op_score,
			rv_name,
			ThemeFactory.fmt_compact_money(upfront),
			ThemeFactory.fmt_compact_money(buyout_offer),
		],
		"choices": [
			{
				"label": "授权对方代理分销（首付 +%s + 12月分成 %s/月）" % [ThemeFactory.fmt_compact_money(upfront), ThemeFactory.fmt_compact_money(monthly_r)],
				"desc": "保留版权并照常自营，未来 12 个月按对方可用现金收取分成，关系 +14、产品热度 +10。",
				"action": "rival_bid_license",
				"cost": 0,
				"product_id": op_id,
				"product_name": op_name,
				"rival_id": rvid,
				"rival_name": rv_name,
				"upfront": upfront,
				"monthly_fee": monthly_r,
			},
			{
				"label": "高价出让该产品版权套现（一次性 +%s）" % ThemeFactory.fmt_compact_money(buyout_offer),
				"desc": "将【%s】版权移交【%s】立即套现大额现金，声望 +2，适合回笼资金冲刺地标或换代！" % [op_name, rv_name],
				"action": "rival_bid_sell",
				"cost": 0,
				"product_id": op_id,
				"product_name": op_name,
				"rival_id": rvid,
				"rival_name": rv_name,
				"buyout_price": buyout_offer,
			},
			{
				"label": "婉拒报价，坚守独家自营（¥0）",
				"desc": "绝不外流核心产品线，市场口碑发酵（产品热度 +6、声望 +1）。",
				"action": "rival_bid_keep",
				"cost": 0,
				"product_id": op_id,
			},
		],
	}
	events.append({
		"type": "npc_event",
		"room": "boss",
		"title": String(state.pending_npc_event["title"]),
		"text": "%s 掌门%s登门洽谈【%s】代理与版权收购！" % [rv_name, ceo_name, op_name],
	})
	return true


static func try_spawn_company_anniversary(state: GameState) -> bool:
	if state == null or state.month != 1:
		return false
	var sy: int = state.start_year if state.start_year > 0 else 1984
	var yrs: int = state.year - sy
	if not (yrs in [5, 10, 20, 30, 40]):
		return false
	var fkey: String = "anniv_%d" % yrs
	if bool(state.story_flags.get(fkey, false)):
		return false
	state.story_flags[fkey] = true
	var bonus_c: int = scaled_event_cash(state, maxi(3000, maxi(3, state.staff.size()) * 900), "medium")
	var gala_c: int = scaled_event_cash(state, 9000, "medium")
	state.pending_npc_event = {
		"kind": "company_anniversary",
		"anniv_years": yrs,
		"staff_id": -1,
		"staff_name": "公司行政委员会",
		"title": "【%d 周年创业盛典】%s 砥砺前行 %d 载！" % [yrs, state.company_name, yrs],
		"dialogue": "“时光荏苒，转眼间 %s 已在中关村扎根 %d 年！团队上下与渠道伙伴都在期待今年的周年庆典，请总裁拍板庆祝方案：”" % [state.company_name, yrs],
		"choices": [
			{"label": "发周年功勋红包与纪念章（%s）" % ThemeFactory.fmt_compact_money(bonus_c), "desc": "全员情绪 +28、忠诚 +16、默契 +10，行业声望 +4，彻底激发老中青团队凝聚力。", "action": "anniv_bonus", "cost": bonus_c},
			{"label": "举办中关村行业答谢峰会（%s）" % ThemeFactory.fmt_compact_money(gala_c), "desc": "邀请渠道商与媒体共庆，未来 3 个月全渠道销量 +18%、声望 +6、全员情绪 +12。", "action": "anniv_gala", "cost": gala_c},
			{"label": "发表总裁创业纪念公开信（¥0）", "desc": "轻装简行、厉行节约：全员情绪 +10、忠诚 +6、声望 +2。", "action": "anniv_letter", "cost": 0},
		],
	}
	return true


static func _track_executive_tenures(state: GameState) -> void:
	if state == null:
		return
	for role in TalentSim.EXECUTIVE_ORDER:
		var holder: Dictionary = TalentSim.executive_member(state, role)
		var seen_key: String = "exec_arc_seen_turn_%s" % role
		var id_key: String = "exec_arc_seen_id_%s" % role
		var act1_done: bool = bool(state.story_flags.get("exec_arc_%s_act1_done" % role, false))
		if holder.is_empty():
			if not act1_done:
				state.story_flags.erase(seen_key)
				state.story_flags.erase(id_key)
			continue
		var hid: int = int(holder.get("id", -1))
		if not state.story_flags.has(seen_key):
			state.story_flags[seen_key] = state.turn_index
			state.story_flags[id_key] = hid
		elif not act1_done and state.story_flags.has(id_key) and int(state.story_flags[id_key]) != hid:
			state.story_flags[seen_key] = state.turn_index
			state.story_flags[id_key] = hid


static func _exec_arc_act2_delay(state: GameState, role: String, staff_id: int) -> int:
	var role_offset: int = maxi(0, TalentSim.EXECUTIVE_ORDER.find(role))
	return 6 + (absi(state.rng_seed + staff_id * 7 + role_offset * 3 + state.turn_index) % 5)


static func try_spawn_executive_arc(state: GameState, events: Array) -> bool:
	if state == null or not state.pending_era_event.is_empty() or not state.pending_npc_event.is_empty():
		return false
	_track_executive_tenures(state)
	var last_arc_t: int = int(state.story_flags.get("exec_arc_last_turn", -99))
	if state.turn_index - last_arc_t < 2:
		return false

	# 第一优先：检视已过第 1 幕且满 6–10 月的在任高管，回收第 2 幕结局（离职/卸任则安全跳过）
	for role in TalentSim.EXECUTIVE_ORDER:
		var act1_done: bool = bool(state.story_flags.get("exec_arc_%s_act1_done" % role, false))
		var act2_done: bool = bool(state.story_flags.get("exec_arc_%s_act2_done" % role, false))
		if not act1_done or act2_done:
			continue
		var holder: Dictionary = TalentSim.executive_member(state, role)
		if holder.is_empty():
			continue
		var act1_id: int = int(state.story_flags.get("exec_arc_%s_act1_id" % role, -1))
		if act1_id >= 0 and int(holder.get("id", -1)) != act1_id:
			continue
		var act1_turn: int = int(state.story_flags.get("exec_arc_%s_act1_turn" % role, state.turn_index))
		var delay: int = clampi(int(state.story_flags.get("exec_arc_%s_act2_delay" % role, 7)), 6, 10)
		if state.turn_index - act1_turn < delay:
			continue
		return _spawn_exec_arc_node(state, role, holder, 2, events)

	# 第二优先：检视在任满 3 个月且尚未触发第 1 幕的传奇高管（单局每个职位仅触发 1 次）
	for role2 in TalentSim.EXECUTIVE_ORDER:
		var act1_done2: bool = bool(state.story_flags.get("exec_arc_%s_act1_done" % role2, false))
		if act1_done2:
			continue
		var holder2: Dictionary = TalentSim.executive_member(state, role2)
		if holder2.is_empty():
			continue
		var seen_key2: String = "exec_arc_seen_turn_%s" % role2
		if not state.story_flags.has(seen_key2):
			state.story_flags[seen_key2] = state.turn_index
			continue
		var seen_turn: int = int(state.story_flags.get(seen_key2, state.turn_index))
		if state.turn_index - seen_turn < 3:
			continue
		return _spawn_exec_arc_node(state, role2, holder2, 1, events)

	return false


static func _spawn_exec_arc_node(state: GameState, role: String, holder: Dictionary, arc_step: int, events: Array) -> bool:
	var def: Dictionary = TalentSim.EXECUTIVE_DEFS.get(role, {}) as Dictionary
	var exec_code: String = String(def.get("code", role.to_upper()))
	var exec_role_label: String = String(def.get("title", "传奇高管"))
	var tid: int = int(holder.get("id", -1))
	var tname: String = String(holder.get("name", exec_role_label))
	var kind: String = "exec_arc_%s_%d" % [role, arc_step]
	var room_key: String = "lab" if role == "cto" else ("sales" if role == "coo" else "mgmt")
	var title: String = ""
	var dialogue: String = ""
	var choices: Array = []

	if role == "cto" and arc_step == 1:
		var overhaul_cost: int = scaled_event_cash(state, 12000, "medium")
		title = "【CTO 战略建言】%s 请命重构核心底层架构" % tname
		dialogue = "“老板，咱们 %s 眼下产品迭代越来越快，但早期攒下的底层架构已经开始吃紧。给我批一笔 %s 专项预算，我带队把内核彻底重构一遍，半年后必筑起对手抄不走的护城河；要是您想先抢眼前的市场窗口期，我也能先赶工交付。”" % [
			state.company_name,
			ThemeFactory.fmt_compact_money(overhaul_cost),
		]
		choices = [
			{
				"label": "批准底层架构重构专项（¥%d）" % overhaul_cost,
				"desc": "短期投入 %s，%s 技术 +2、忠诚 +8、声望 +2，6–10 个月后迎来底层技术护城河爆发！" % [ThemeFactory.fmt_compact_money(overhaul_cost), tname],
				"action": "exec_arc_cto_1_overhaul",
				"cost": overhaul_cost,
			},
			{
				"label": "优先抢占当下市场窗口，暂缓重构（¥0）",
				"desc": "零现金支出，立即加速主力研发 +14%（无在研则 2 月销量 +10%），但 6–10 个月后可能面临技术债反噬。",
				"action": "exec_arc_cto_1_rush",
				"cost": 0,
			},
		]
	elif role == "cto" and arc_step == 2:
		var cto_branch: String = String(state.story_flags.get("exec_arc_cto_branch", "overhaul"))
		if cto_branch == "overhaul":
			var patent_bonus_c: int = scaled_event_cash(state, 14000, "medium", true)
			title = "【CTO 战略捷报】%s 重构大成，核心技术护城河贯通！" % tname
			dialogue = "“老板好消息！当年您拍板的新一代底层架构已经全线跑通，编译与运行效率跨代跃升！咱们是立刻把它沉淀成公司永久研发底座，还是优先灌注给当前旗舰研发线冲刺上市？”"
			choices = [
				{
					"label": "沉淀为公司永久研发底座（永久研发 +2%，声望 +3）",
					"desc": "永久研发效率 +2%%、公司声望 +3，研发部全员技术 +1，%s 忠诚 +10！" % tname,
					"action": "exec_arc_cto_2_moat",
					"cost": 0,
				},
				{
					"label": "全速赋能主力新品冲刺（研发进度 +24%%，无在研获技术授权金 +%s）" % ThemeFactory.fmt_compact_money(patent_bonus_c),
					"desc": "主力在研项目进度跃升 +24%%（若无在研则对外输出模块化方案回款 %s），永久研发 +1%%、声望 +2！" % ThemeFactory.fmt_compact_money(patent_bonus_c),
					"action": "exec_arc_cto_2_sprint",
					"cost": 0,
					"bonus_cash": patent_bonus_c,
				},
			]
		else:
			var fix_cost: int = scaled_event_cash(state, 10000, "medium")
			title = "【CTO 紧急排雷】%s 警告：早期赶工技术债集中爆发！" % tname
			dialogue = "“老板，之前为了抢市场窗口留下的底层耦合问题集中冒头了，线上故障率和开发返工都在飙升！现在批 %s 成立专项排雷小组能连根拔除顺便补齐架构；如果眼下钱紧，我带队熬夜打临时补丁先稳住局面。”" % ThemeFactory.fmt_compact_money(fix_cost)
			choices = [
				{
					"label": "斥资 %s 彻底清偿技术债并升级内核" % ThemeFactory.fmt_compact_money(fix_cost),
					"desc": "彻底化解故障隐患：永久研发 +1.5%%、公司声望 +2，%s 技术 +2、忠诚 +8！" % tname,
					"action": "exec_arc_cto_2_debt_fix",
					"cost": fix_cost,
				},
				{
					"label": "零预算通宵打热补丁稳住线上（¥0）",
					"desc": "零支出紧急止血保现金流；短期口碑微损（声望 -2），但团队经受历练（%s 技术 +1、忠诚 +4）。" % tname,
					"action": "exec_arc_cto_2_debt_patch",
					"cost": 0,
				},
			]
	elif role == "coo" and arc_step == 1:
		var blitz_cost: int = scaled_event_cash(state, 11500, "medium")
		title = "【COO 战略布局】%s 提议发起全国直营渠道大会战" % tname
		dialogue = "“老板，中关村本地盘子咱们已经站稳了，但全国重点城市的直营旗舰和二级分销网络还在空窗期。批一笔 %s 渠道拓荒费，我带队半年内把全国干线打穿；要是想先守稳现金流，咱们也可以零投入先做华北区域精耕。”" % ThemeFactory.fmt_compact_money(blitz_cost)
		choices = [
			{
				"label": "批准全国直营与分销渠道大会战（¥%d）" % blitz_cost,
				"desc": "投入 %s 铺设全国干线：未来 2 月销量 +10%%、声望 +2，%s 商务 +2、忠诚 +8，6–10 月后迎来全渠道吞吐爆发！" % [ThemeFactory.fmt_compact_money(blitz_cost), tname],
				"action": "exec_arc_coo_1_blitz",
				"cost": blitz_cost,
			},
			{
				"label": "暂不冒进，零预算精耕华北现有渠道（¥0）",
				"desc": "零支出稳健运营：公司声望 +1，%s 忠诚 +5，6–10 个月后复盘库存与区域周转效率。" % tname,
				"action": "exec_arc_coo_1_steady",
				"cost": 0,
			},
		]
	elif role == "coo" and arc_step == 2:
		var coo_branch: String = String(state.story_flags.get("exec_arc_coo_branch", "blitz"))
		if coo_branch == "blitz":
			var div_cash: int = scaled_event_cash(state, 20000, "major", true)
			title = "【COO 渠道丰收】%s 捷报：全国直营旗舰网络全面放量！" % tname
			dialogue = "“老板，咱们前期砸下去的全国直营和干线渠道彻底跑顺了！各地加盟与直营回款源源不断。您拍板：是把这波势能放大成季度全线冲量，还是先结算一笔 %s 渠道预收红利落袋为安？”" % ThemeFactory.fmt_compact_money(div_cash)
			choices = [
				{
					"label": "乘胜发起全国全渠道吞吐大促（3月销量 +16%，声望 +3）",
					"desc": "未来 3 个月全渠道销量 +16%%、声望 +3，销售部全员商务 +1，%s 忠诚 +10！" % tname,
					"action": "exec_arc_coo_2_surge",
					"cost": 0,
				},
				{
					"label": "结算全国渠道保证金与框架红利（+%s）" % ThemeFactory.fmt_compact_money(div_cash),
					"desc": "渠道回款红利 %s 立即入账，未来 2 月销量 +8%%、声望 +2，%s 忠诚 +8！" % [ThemeFactory.fmt_compact_money(div_cash), tname],
					"action": "exec_arc_coo_2_dividend",
					"cost": 0,
					"reward_cash": div_cash,
				},
			]
		else:
			var cons_cost: int = scaled_event_cash(state, 9000, "minor")
			var salvage_cash: int = scaled_event_cash(state, 12000, "medium", true)
			title = "【COO 库存整顿】%s 汇报：区域渠道周转承压，启动精益盘点" % tname
			dialogue = "“老板，虽然咱们没贸然扩全国，但近几个月华北老渠道的备货周转率开始放缓，部分旧货占压货架。您可以批 %s 补贴做一次精准清库换血，也可以零投入靠内部精益调度慢慢消化。”" % ThemeFactory.fmt_compact_money(cons_cost)
			choices = [
				{
					"label": "补贴渠道清库换新，重塑货架动销（¥%d）" % cons_cost,
					"desc": "投入 %s 激活渠道周转：未来 3 月销量 +12%%、声望 +3，%s 商务 +2、忠诚 +8！" % [ThemeFactory.fmt_compact_money(cons_cost), tname],
					"action": "exec_arc_coo_2_consolidate_paid",
					"cost": cons_cost,
				},
				{
					"label": "实施内部精益调度与压库变现（+%s）" % ThemeFactory.fmt_compact_money(salvage_cash),
					"desc": "零投入精简呆滞库存回笼 %s，声望 +1，%s 商务 +1、忠诚 +6。" % [ThemeFactory.fmt_compact_money(salvage_cash), tname],
					"action": "exec_arc_coo_2_consolidate_lean",
					"cost": 0,
					"reward_cash": salvage_cash,
				},
			]
	elif role == "cfo" and arc_step == 1:
		var warchest_cost: int = scaled_event_cash(state, 14000, "medium")
		title = "【CFO 资本谋略】%s 建言组建产业并购预备金与风控防线" % tname
		dialogue = "“老板，随着 %s 盘子越做越大，中关村资本圈和做空势力都盯上了咱们。如果拨一笔 %s 启动产业并购预备金与市值防御池，半年后极有机会收割一笔丰厚的资本红利；若您倾向保守，我们可以先零成本把内控审计和账务防火墙扎紧。”" % [
			state.company_name,
			ThemeFactory.fmt_compact_money(warchest_cost),
		]
		choices = [
			{
				"label": "拨付 %s 设立产业并购预备金与反做空防线" % ThemeFactory.fmt_compact_money(warchest_cost),
				"desc": "投入 %s 布局资本弹药：声望 +2，%s 商务 +2、忠诚 +8，6–10 个月后迎来资本运作丰收！" % [ThemeFactory.fmt_compact_money(warchest_cost), tname],
				"action": "exec_arc_cfo_1_warchest",
				"cost": warchest_cost,
			},
			{
				"label": "坚守现金为王，零预算推进合规内审升级（¥0）",
				"desc": "零现金支出筑牢财务合规底线：声望 +1，全员忠诚 +3，6–10 个月后迎战行业财税大考。",
				"action": "exec_arc_cfo_1_audit",
				"cost": 0,
			},
		]
	else:
		var cfo_branch: String = String(state.story_flags.get("exec_arc_cfo_branch", "warchest"))
		if cfo_branch == "warchest":
			var harvest_cash: int = scaled_event_cash(state, 26000, "major", true)
			var shared_cash: int = maxi(10000, int(round(float(harvest_cash) * 0.55 / 1000.0)) * 1000)
			title = "【CFO 资本大捷】%s 完美击退做空传闻并实现资产溢价变现！" % tname
			dialogue = "“老板，当年提前预留的并购预备金与反做空防线立了大功！不仅稳稳打爆了恶意唱空资金，咱们参投的产业链配套资产还顺利溢价退出，净赚一笔 %s 资本红利！您看是全额落袋回补现金，还是拿出一部分发全员功勋奖？”" % ThemeFactory.fmt_compact_money(harvest_cash)
			choices = [
				{
					"label": "全额资本红利落袋充实集团金库（+%s）" % ThemeFactory.fmt_compact_money(harvest_cash),
					"desc": "净收益 %s 立即到账，行业声望 +3，%s 忠诚 +10！" % [ThemeFactory.fmt_compact_money(harvest_cash), tname],
					"action": "exec_arc_cfo_2_harvest_cash",
					"cost": 0,
					"reward_cash": harvest_cash,
				},
				{
					"label": "资本收益半数留存、半数普发全员激励（+%s + 全员忠诚 +10）" % ThemeFactory.fmt_compact_money(shared_cash),
					"desc": "净入账 %s，全体在职员工忠诚 +10、默契 +8，声望 +4！" % ThemeFactory.fmt_compact_money(shared_cash),
					"action": "exec_arc_cfo_2_harvest_share",
					"cost": 0,
					"reward_cash": shared_cash,
				},
			]
		else:
			var rebate_cash: int = scaled_event_cash(state, 16000, "medium", true)
			title = "【CFO 审计完胜】%s 带队零瑕疵通过海淀科创财税大考！" % tname
			dialogue = "“老板好消息！刚结束的跨年度行业财税与合规专项复核，咱们凭着提前打牢的内控体系拿下了最高信用评级！银行和科委给了咱们两项优待：直接领取 %s 信用返税红利，或者把规范治理标杆推上头条大涨商誉。”" % ThemeFactory.fmt_compact_money(rebate_cash)
			choices = [
				{
					"label": "申领 A 级纳税信用返还与补贴（+%s，声望 +2）" % ThemeFactory.fmt_compact_money(rebate_cash),
					"desc": "合规返还金 %s 立即到账，声望 +2，%s 商务 +2、忠诚 +8！" % [ThemeFactory.fmt_compact_money(rebate_cash), tname],
					"action": "exec_arc_cfo_2_audit_rebate",
					"cost": 0,
					"reward_cash": rebate_cash,
				},
				{
					"label": "发布中关村治理白皮书，树行业透明标杆（声望 +4，全员忠诚 +6）",
					"desc": "零支出极大提振商誉与银企信任：声望 +4，全体员工忠诚 +6，%s 忠诚 +10！" % tname,
					"action": "exec_arc_cfo_2_audit_prestige",
					"cost": 0,
				},
			]

	state.story_flags["exec_arc_last_turn"] = state.turn_index
	state.pending_npc_event = {
		"kind": kind,
		"exec_role": role,
		"exec_code": exec_code,
		"exec_role_label": exec_role_label,
		"arc_step": arc_step,
		"staff_id": tid,
		"staff_name": tname,
		"staff_member": holder.duplicate(true),
		"title": title,
		"dialogue": dialogue,
		"choices": choices,
	}
	events.append({
		"type": "npc_event",
		"room": room_key,
		"title": title,
		"text": "%s %s 带着第 %d/2 幕专属战略方案前来汇报！" % [exec_code, tname, arc_step],
	})
	return true


static func _apply_exec_arc_choice(
	state: GameState,
	ev: Dictionary,
	ch: Dictionary,
	member: Dictionary,
	cost: int,
	action: String,
	tname: String
) -> Dictionary:
	var role: String = String(ev.get("exec_role", ""))
	var tid: int = int(ev.get("staff_id", -1))
	match action:
		"exec_arc_cto_1_overhaul":
			state.story_flags["exec_arc_cto_act1_done"] = true
			state.story_flags["exec_arc_cto_act1_turn"] = state.turn_index
			state.story_flags["exec_arc_cto_act1_id"] = tid
			state.story_flags["exec_arc_cto_branch"] = "overhaul"
			state.story_flags["exec_arc_cto_act2_delay"] = _exec_arc_act2_delay(state, "cto", tid)
			member["tech_skill"] = mini(99, int(member.get("tech_skill", 80)) + 2)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 8)
			state.add_reputation(2)
			state.add_chronicle("CTO 架构立项", "首席技术官 %s 获批 %s 专项经费，启动核心底层架构重构工程。" % [tname, ThemeFactory.fmt_compact_money(cost)])
			state.record_decision("exec_arc", "CTO 战略 · 架构重构", "批准底层重构", {"summary": "投入 %s 启动核心重构，静待技术护城河爆发" % ThemeFactory.fmt_compact_money(cost), "tone": "good"})
			return {"ok": true, "msg": "批准 CTO %s 启动底层架构重构（%s）：技术 +2、忠诚 +8、声望 %s，6–10 月后验收护城河成果！" % [tname, ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cto_1_rush":
			state.story_flags["exec_arc_cto_act1_done"] = true
			state.story_flags["exec_arc_cto_act1_turn"] = state.turn_index
			state.story_flags["exec_arc_cto_act1_id"] = tid
			state.story_flags["exec_arc_cto_branch"] = "rush"
			state.story_flags["exec_arc_cto_act2_delay"] = _exec_arc_act2_delay(state, "cto", tid)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 3)
			var rush_note: String = ""
			var pr_r: Dictionary = OperationsSim.primary_project(state)
			if not pr_r.is_empty():
				pr_r["progress"] = minf(98.0, float(pr_r.get("progress", 0.0)) + 14.0)
				rush_note = "主力项目【%s】研发进度 +14%%" % String(pr_r.get("name", "在研新品"))
			else:
				state.temp_sales_boost = maxf(state.temp_sales_boost, 0.10)
				state.temp_sales_months = maxi(state.temp_sales_months, 2)
				rush_note = "未来 2 月全渠道销量 +10%"
			state.add_chronicle("CTO 抢占窗口", "采纳首席技术官 %s 抢窗口方案，优先冲刺交付，暂缓底层重构。" % tname)
			state.record_decision("exec_arc", "CTO 战略 · 架构重构", "抢占窗口暂缓重构", {"summary": "零支出提速（%s），后续需留意技术债隐患" % rush_note, "tone": "warn"})
			return {"ok": true, "msg": "决定先抢市场窗口：%s，%s 忠诚 +3（后续需防范技术债）。" % [rush_note, tname]}
		"exec_arc_cto_2_moat":
			state.story_flags["exec_arc_cto_act2_done"] = true
			state.add_rd_bonus(0.02)
			state.add_reputation(3)
			for ml in state.staff:
				var mld: Dictionary = ml as Dictionary
				if String(mld.get("room", "")) == "lab":
					mld["tech_skill"] = mini(99, int(mld.get("tech_skill", 70)) + 1)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 10)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 10)
			state.add_chronicle("CTO 技术护城河", "首席技术官 %s 核心架构重构大成，永久研发底座跃升，中关村同行瞩目！" % tname)
			state.record_decision("exec_arc", "CTO 战略 · 护城河突破", "沉淀永久研发底座", {"summary": "永久研发 +2%%、声望 %s、研发全员技术 +1" % GameState.fmt_rep_delta(state.rep_last_delta), "tone": "good"})
			return {"ok": true, "msg": "CTO %s 核心架构圆满收官！永久研发 +2%%、声望 %s，研发全员技术 +1！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cto_2_sprint":
			state.story_flags["exec_arc_cto_act2_done"] = true
			state.add_rd_bonus(0.01)
			state.add_reputation(2)
			member["tech_skill"] = mini(99, int(member.get("tech_skill", 80)) + 1)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 8)
			var pr_sp: Dictionary = OperationsSim.primary_project(state)
			var sprint_note: String = ""
			if not pr_sp.is_empty():
				pr_sp["progress"] = minf(98.0, float(pr_sp.get("progress", 0.0)) + 24.0)
				sprint_note = "主力项目【%s】进度跃升 +24%%" % String(pr_sp.get("name", "在研新品"))
			else:
				var b_cash: int = int(ch.get("bonus_cash", 14000))
				state.cash += b_cash
				state.record_ledger("non_operating", b_cash)
				sprint_note = "模块化技术输出回款 +%s" % ThemeFactory.fmt_compact_money(b_cash)
			state.add_chronicle("CTO 架构赋能", "首席技术官 %s 将重构成果全力赋能产线，%s！" % [tname, sprint_note])
			state.record_decision("exec_arc", "CTO 战略 · 护城河突破", "全速赋能新品冲刺", {"summary": "%s，永久研发 +1%%、声望 %s" % [sprint_note, GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "新架构全力赋能：%s，永久研发 +1%%、声望 %s！" % [sprint_note, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cto_2_debt_fix":
			state.story_flags["exec_arc_cto_act2_done"] = true
			state.add_rd_bonus(0.015)
			state.add_reputation(2)
			member["tech_skill"] = mini(99, int(member.get("tech_skill", 80)) + 2)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 6)
			state.add_chronicle("CTO 排雷重构", "首席技术官 %s 率队斥资 %s 彻底清偿早期技术债，研发体系浴火重生！" % [tname, ThemeFactory.fmt_compact_money(cost)])
			state.record_decision("exec_arc", "CTO 战略 · 技术债排雷", "专项清偿升级内核", {"summary": "投入 %s 化险为夷，永久研发 +1.5%%、声望 %s" % [ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "CTO %s 顺利拔除技术债隐患！永久研发 +1.5%%、声望 %s，技术 +2！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cto_2_debt_patch":
			state.story_flags["exec_arc_cto_act2_done"] = true
			state.add_reputation(-2)
			member["tech_skill"] = mini(99, int(member.get("tech_skill", 80)) + 1)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 4)
			state.add_chronicle("CTO 应急止血", "面对早期赶工引发的技术债，首席技术官 %s 零预算带队通宵热修复稳住局面。" % tname)
			state.record_decision("exec_arc", "CTO 战略 · 技术债排雷", "零预算热补丁止血", {"summary": "保住现金流，短期声望 -2，%s 技术 +1" % tname, "tone": "warn"})
			return {"ok": true, "msg": "CTO %s 带队熬夜打好热补丁稳住线上：零支出保现金，声望 -2，技术 +1、忠诚 +4。" % tname}
		"exec_arc_coo_1_blitz":
			state.story_flags["exec_arc_coo_act1_done"] = true
			state.story_flags["exec_arc_coo_act1_turn"] = state.turn_index
			state.story_flags["exec_arc_coo_act1_id"] = tid
			state.story_flags["exec_arc_coo_branch"] = "blitz"
			state.story_flags["exec_arc_coo_act2_delay"] = _exec_arc_act2_delay(state, "coo", tid)
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.10)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			state.add_reputation(2)
			member["biz_skill"] = mini(99, int(member.get("biz_skill", 80)) + 2)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 8)
			state.add_chronicle("COO 渠道大会战", "首席运营官 %s 获批 %s 渠道拓荒费，挥师布局全国直营与分销网络。" % [tname, ThemeFactory.fmt_compact_money(cost)])
			state.record_decision("exec_arc", "COO 战略 · 全国渠道", "发起全国渠道会战", {"summary": "投入 %s 铺设干线，2月销量 +10%%、声望 %s" % [ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "COO %s 领命出征全国渠道！未来 2 月销量 +10%%、声望 %s，商务 +2，静待 6–10 月后全线放量！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_coo_1_steady":
			state.story_flags["exec_arc_coo_act1_done"] = true
			state.story_flags["exec_arc_coo_act1_turn"] = state.turn_index
			state.story_flags["exec_arc_coo_act1_id"] = tid
			state.story_flags["exec_arc_coo_branch"] = "steady"
			state.story_flags["exec_arc_coo_act2_delay"] = _exec_arc_act2_delay(state, "coo", tid)
			state.add_reputation(1)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 5)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 4)
			state.add_chronicle("COO 区域精耕", "首席运营官 %s 落实稳健策略，零预算精耕华北成熟渠道并优化周转。" % tname)
			state.record_decision("exec_arc", "COO 战略 · 全国渠道", "零预算精耕区域", {"summary": "守稳现金流，声望 %s，%s 忠诚 +5" % [GameState.fmt_rep_delta(state.rep_last_delta), tname], "tone": "good"})
			return {"ok": true, "msg": "采纳稳健区域精耕方案：零支出获声望 %s，%s 忠诚 +5。" % [GameState.fmt_rep_delta(state.rep_last_delta), tname]}
		"exec_arc_coo_2_surge":
			state.story_flags["exec_arc_coo_act2_done"] = true
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.16)
			state.temp_sales_months = maxi(state.temp_sales_months, 3)
			state.add_reputation(3)
			for ms in state.staff:
				var msd: Dictionary = ms as Dictionary
				if String(msd.get("room", "")) == "sales":
					msd["biz_skill"] = mini(99, int(msd.get("biz_skill", 70)) + 1)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 10)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 10)
			state.add_chronicle("COO 渠道吞吐飞跃", "首席运营官 %s 全国直营体系全面放量，掀起 3 个月全渠道热销狂潮！" % tname)
			state.record_decision("exec_arc", "COO 战略 · 渠道丰收", "全渠道吞吐大促", {"summary": "3月销量 +16%%、声望 %s、销售全员商务 +1" % GameState.fmt_rep_delta(state.rep_last_delta), "tone": "good"})
			return {"ok": true, "msg": "COO %s 全国渠道势能全开！未来 3 月销量 +16%%、声望 %s，销售部全员商务 +1！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_coo_2_dividend":
			state.story_flags["exec_arc_coo_act2_done"] = true
			var d_cash: int = int(ch.get("reward_cash", 20000))
			state.cash += d_cash
			state.record_ledger("non_operating", d_cash)
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.08)
			state.temp_sales_months = maxi(state.temp_sales_months, 2)
			state.add_reputation(2)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 8)
			state.add_chronicle("COO 渠道红利回款", "首席运营官 %s 结清全国渠道保证金与框架红利，%s 现金落袋入账！" % [tname, ThemeFactory.fmt_compact_money(d_cash)])
			state.record_decision("exec_arc", "COO 战略 · 渠道丰收", "结算渠道红利回款", {"summary": "回款 +%s，2月销量 +8%%、声望 %s" % [ThemeFactory.fmt_compact_money(d_cash), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "全国渠道红利 %s 立即到账！未来 2 月销量 +8%%、声望 %s，%s 忠诚 +8！" % [ThemeFactory.fmt_compact_money(d_cash), GameState.fmt_rep_delta(state.rep_last_delta), tname]}
		"exec_arc_coo_2_consolidate_paid":
			state.story_flags["exec_arc_coo_act2_done"] = true
			state.temp_sales_boost = maxf(state.temp_sales_boost, 0.12)
			state.temp_sales_months = maxi(state.temp_sales_months, 3)
			state.add_reputation(3)
			member["biz_skill"] = mini(99, int(member.get("biz_skill", 80)) + 2)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 6)
			state.add_chronicle("COO 渠道换新提效", "首席运营官 %s 投入 %s 完成老渠道清库换血，货架周转率焕然一新！" % [tname, ThemeFactory.fmt_compact_money(cost)])
			state.record_decision("exec_arc", "COO 战略 · 库存整顿", "补贴清库重塑动销", {"summary": "投入 %s，3月销量 +12%%、声望 %s" % [ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "COO %s 渠道清库换新大获成功！未来 3 月销量 +12%%、声望 %s，商务 +2！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_coo_2_consolidate_lean":
			state.story_flags["exec_arc_coo_act2_done"] = true
			var s_cash: int = int(ch.get("reward_cash", 12000))
			state.cash += s_cash
			state.record_ledger("non_operating", s_cash)
			state.add_reputation(1)
			member["biz_skill"] = mini(99, int(member.get("biz_skill", 80)) + 1)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 6)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 6)
			state.add_chronicle("COO 精益降库回款", "首席运营官 %s 通过内部精益调度消化压库，无痛回笼现金 %s！" % [tname, ThemeFactory.fmt_compact_money(s_cash)])
			state.record_decision("exec_arc", "COO 战略 · 库存整顿", "内部精益压库变现", {"summary": "零投入回笼 +%s，声望 %s" % [ThemeFactory.fmt_compact_money(s_cash), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "精益库存整顿完成：无痛回笼 %s，声望 %s，%s 商务 +1！" % [ThemeFactory.fmt_compact_money(s_cash), GameState.fmt_rep_delta(state.rep_last_delta), tname]}
		"exec_arc_cfo_1_warchest":
			state.story_flags["exec_arc_cfo_act1_done"] = true
			state.story_flags["exec_arc_cfo_act1_turn"] = state.turn_index
			state.story_flags["exec_arc_cfo_act1_id"] = tid
			state.story_flags["exec_arc_cfo_branch"] = "warchest"
			state.story_flags["exec_arc_cfo_act2_delay"] = _exec_arc_act2_delay(state, "cfo", tid)
			state.add_reputation(2)
			member["biz_skill"] = mini(99, int(member.get("biz_skill", 80)) + 2)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 8)
			state.add_chronicle("CFO 资本防线立项", "首席财务官 %s 获批 %s 设立产业并购预备金与反做空市值防御池。" % [tname, ThemeFactory.fmt_compact_money(cost)])
			state.record_decision("exec_arc", "CFO 战略 · 资本谋略", "设立并购预备金与防线", {"summary": "拨付 %s 布局资本弹药，声望 %s" % [ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "CFO %s 成功组建并购预备金与反做空防线（%s）：声望 %s、商务 +2，静待 6–10 月后资本丰收！" % [tname, ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cfo_1_audit":
			state.story_flags["exec_arc_cfo_act1_done"] = true
			state.story_flags["exec_arc_cfo_act1_turn"] = state.turn_index
			state.story_flags["exec_arc_cfo_act1_id"] = tid
			state.story_flags["exec_arc_cfo_branch"] = "audit"
			state.story_flags["exec_arc_cfo_act2_delay"] = _exec_arc_act2_delay(state, "cfo", tid)
			state.add_reputation(1)
			for ma in state.staff:
				var mad: Dictionary = ma as Dictionary
				mad["loyalty"] = mini(100, int(mad.get("loyalty", 75)) + 3)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 5)
			state.add_chronicle("CFO 合规内审升级", "首席财务官 %s 贯彻现金为王纪律，零成本升级全公司财务合规内控。" % tname)
			state.record_decision("exec_arc", "CFO 战略 · 资本谋略", "零预算合规内审升级", {"summary": "筑牢风控底线，声望 %s、全员忠诚 +3" % GameState.fmt_rep_delta(state.rep_last_delta), "tone": "good"})
			return {"ok": true, "msg": "CFO %s 完成内部合规审计升级：零支出获声望 %s，全员忠诚 +3！" % [tname, GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cfo_2_harvest_cash":
			state.story_flags["exec_arc_cfo_act2_done"] = true
			var h_cash: int = int(ch.get("reward_cash", 26000))
			state.cash += h_cash
			state.record_ledger("non_operating", h_cash)
			state.add_reputation(3)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 10)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 10)
			state.add_chronicle("CFO 资本丰收", "首席财务官 %s 击退恶意做空并完成产业资产溢价退出，净赚 %s 入库！" % [tname, ThemeFactory.fmt_compact_money(h_cash)])
			state.record_decision("exec_arc", "CFO 战略 · 资本大捷", "全额红利充实金库", {"summary": "净入账 +%s、声望 %s、%s 忠诚 +10" % [ThemeFactory.fmt_compact_money(h_cash), GameState.fmt_rep_delta(state.rep_last_delta), tname], "tone": "good"})
			return {"ok": true, "msg": "CFO %s 资本战役大获全胜！净红利 %s 入账，声望 %s，忠诚 +10！" % [tname, ThemeFactory.fmt_compact_money(h_cash), GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cfo_2_harvest_share":
			state.story_flags["exec_arc_cfo_act2_done"] = true
			var sh_cash: int = int(ch.get("reward_cash", 14000))
			state.cash += sh_cash
			state.record_ledger("non_operating", sh_cash)
			state.add_reputation(4)
			for ms2 in state.staff:
				var ms2d: Dictionary = ms2 as Dictionary
				ms2d["loyalty"] = mini(100, int(ms2d.get("loyalty", 75)) + 10)
				ms2d["affection"] = mini(100, int(ms2d.get("affection", 40)) + 8)
			state.add_chronicle("CFO 红利共享", "首席财务官 %s 资本获利后与全员共享功勋红利，集团回款 %s 且凝聚力空前！" % [tname, ThemeFactory.fmt_compact_money(sh_cash)])
			state.record_decision("exec_arc", "CFO 战略 · 资本大捷", "红利半数普发全员", {"summary": "净入账 +%s、全员忠诚 +10、声望 %s" % [ThemeFactory.fmt_compact_money(sh_cash), GameState.fmt_rep_delta(state.rep_last_delta)], "tone": "good"})
			return {"ok": true, "msg": "资本红利全员共享！集团净入账 %s，全员忠诚 +10、默契 +8，声望 %s！" % [ThemeFactory.fmt_compact_money(sh_cash), GameState.fmt_rep_delta(state.rep_last_delta)]}
		"exec_arc_cfo_2_audit_rebate":
			state.story_flags["exec_arc_cfo_act2_done"] = true
			var r_cash: int = int(ch.get("reward_cash", 16000))
			state.cash += r_cash
			state.record_ledger("non_operating", r_cash)
			state.add_reputation(2)
			member["biz_skill"] = mini(99, int(member.get("biz_skill", 80)) + 2)
			member["loyalty"] = mini(100, int(member.get("loyalty", 75)) + 8)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 8)
			state.add_chronicle("CFO 合规返税", "首席财务官 %s 带队零瑕疵通过海淀科创财税大考，获颁 A 级信用返税 %s！" % [tname, ThemeFactory.fmt_compact_money(r_cash)])
			state.record_decision("exec_arc", "CFO 战略 · 审计完胜", "申领 A 级信用返还", {"summary": "返还金 +%s、声望 %s、%s 商务 +2" % [ThemeFactory.fmt_compact_money(r_cash), GameState.fmt_rep_delta(state.rep_last_delta), tname], "tone": "good"})
			return {"ok": true, "msg": "财税合规大考圆满过关！信用返还金 %s 到账，声望 %s，%s 商务 +2！" % [ThemeFactory.fmt_compact_money(r_cash), GameState.fmt_rep_delta(state.rep_last_delta), tname]}
		"exec_arc_cfo_2_audit_prestige":
			state.story_flags["exec_arc_cfo_act2_done"] = true
			state.add_reputation(4)
			for mp in state.staff:
				var mpd: Dictionary = mp as Dictionary
				if int(mpd.get("id", -1)) == tid:
					mpd["loyalty"] = mini(100, int(mpd.get("loyalty", 75)) + 10)
				else:
					mpd["loyalty"] = mini(100, int(mpd.get("loyalty", 75)) + 6)
			member["affection"] = mini(100, int(member.get("affection", 45)) + 8)
			state.add_chronicle("CFO 合规标杆", "首席财务官 %s 发布中关村透明治理白皮书，公司荣膺海淀诚信标杆企业！" % tname)
			state.record_decision("exec_arc", "CFO 战略 · 审计完胜", "发布透明治理白皮书", {"summary": "零支出声望 %s、全员忠诚 +6" % GameState.fmt_rep_delta(state.rep_last_delta), "tone": "good"})
			return {"ok": true, "msg": "透明治理白皮书赢得中关村商界盛赞！声望 %s，全员忠诚 +6，%s 忠诚 +10！" % [GameState.fmt_rep_delta(state.rep_last_delta), tname]}
		_:
			if not role.is_empty():
				state.story_flags["exec_arc_%s_act2_done" % role] = true
			return {"ok": true, "msg": "%s 的战略汇报已归档结案。" % tname}
