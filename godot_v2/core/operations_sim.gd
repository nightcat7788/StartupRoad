class_name OperationsSim
extends RefCounted

# 自研基础工期倍率（让早期产品约 7–9 月、中后期大作约 9–14 月完成，告别 2–3 月速成刷爆市场）
const RD_BASE_MONTH_SCALE: float = 1.65

# 1996 DOS《中关村启示录》风格三档研发预算投入（省钱保命 / 标准平衡 / 重金冲神作）
const BUDGET_TIERS: Array = [
	{"tier": 0, "name": "精简省钱", "cost_mult": 0.75, "speed_mod": -0.12, "quality_mod": -4, "desc": "预算 0.75× · 速度 -12% · 品质 -4（现金吃紧保命试水）"},
	{"tier": 1, "name": "标准投入", "cost_mult": 1.00, "speed_mod": 0.00, "quality_mod": 0, "desc": "预算 1.00× · 标准工期与品质（均衡稳健）"},
	{"tier": 2, "name": "重金攻坚", "cost_mult": 1.55, "speed_mod": 0.18, "quality_mod": 5, "desc": "预算 1.55× · 速度 +18% · 品质 +5（冲击 90+ 一代神作）"},
]

# 现实科技企业三类自研工程技术路线（敏捷量产 / 均衡旗舰 / 底层硬核自主内核）
const RD_ROUTES: Array = [
	{"route": 0, "name": "实用量产", "cost_mult": 0.90, "speed_mod": 0.15, "quality_mod": -2, "unit_cost_mult": 0.88, "stock_mult": 1.20, "extra_life": 0, "patent_mult": 0.90, "desc": "预算 0.90× · 提速 +15% · 单件成本 -12% · 首销铺货 +20% · 品质 -2（快速抢占性价比市场）"},
	{"route": 1, "name": "均衡旗舰", "cost_mult": 1.00, "speed_mod": 0.00, "quality_mod": 0, "unit_cost_mult": 1.00, "stock_mult": 1.00, "extra_life": 0, "patent_mult": 1.00, "desc": "标准均衡工程架构，兼顾工期、良率与口碑"},
	{"route": 2, "name": "底层硬核", "cost_mult": 1.22, "speed_mod": -0.08, "quality_mod": 4, "unit_cost_mult": 1.05, "stock_mult": 0.95, "extra_life": 10, "patent_mult": 1.25, "desc": "预算 1.22× · 品质 +4 · 寿命 +10月 · 专利估值 +25% · 工期微延（深筑自主内核护城河）"},
]

# 在研项目三态工作节奏（玩家可在研发过程中实时切档权衡工期/品质/隐患）
const RD_WORK_PACES: Array = [
	{"pace": 0, "name": "精雕打磨", "speed_mod": -0.14, "bug_delta": -2, "quality_bonus": 3, "lead_loyalty": 0, "desc": "速度 -14% · 每月隐患 -2% · 成品品质 +3（细磨精品，冲刺 S 级神作）"},
	{"pace": 1, "name": "常规稳健", "speed_mod": 0.00, "bug_delta": 0, "quality_bonus": 0, "lead_loyalty": 0, "desc": "标准节奏，进度、隐患与品质均衡稳健"},
	{"pace": 2, "name": "冲刺赶工", "speed_mod": 0.24, "bug_delta": 3, "quality_bonus": -1, "lead_loyalty": -1, "desc": "速度 +24% · 每月隐患 +3% · 品质 -1 · 主程月忠诚 -1（抢先卡位旺季或压制竞品）"},
]

# v3.7 18 节点「三干四代 + 硅谷支线」真科技树（100% 保留旧 6 个 ID，含风口窗与攻关叙事）
const TECH_PLATFORMS: Array = [
	{
		"id": "cjk_kernel", "lane": "A", "name": "自主中文点阵与字库引擎",
		"unlock_year": 1984, "base_cost": 32000, "kappa": 0.04, "months": 2, "min_lab": 1, "min_tech": 58,
		"prereq": [], "prereq_any": [], "sv_only": false,
		"window_start": 198401, "window_end": 198712, "scope": "A · 软件底座",
		"effect_short": "软件自研品质 +2 · 软件研发提速 +8%",
		"pitch": "进口机器只认英文，机关和银行排队等汉字系统。字库谁先做出来，柜台就归谁。",
		"done_news": "本报讯 %s自研中文点阵字库通过鉴定，一级汉字全部可调，显示速度提高一倍。",
		"blocked_line": "二级字库刻到一半，十六点阵的「赢」字怎么排都糊成一团。老工程师趴在方格纸上描了三个晚上。",
		"breakthrough_line": "小周把常用字按使用频率重排了索引，开机调字从四秒降到一秒半。",
		"window_quote": "《中关村商报》：各部委的采购清单里，第一次写上了「须带汉字系统」。",
		"desc": "沉淀自主汉字编码、点阵压缩与高速打印驱动底层库，拔升公司全线软件产品的稳定性与开发效率。",
	},
	{
		"id": "gui_sdk", "lane": "A", "name": "跨品图形交互与统一 SDK",
		"unlock_year": 1992, "base_cost": 78000, "kappa": 0.04, "months": 3, "min_lab": 2, "min_tech": 68,
		"prereq": ["cjk_kernel"], "prereq_any": [], "sv_only": false,
		"window_start": 199203, "window_end": 199512, "scope": "A · 软件底座",
		"effect_short": "立项初始隐患 -4% · 自研新品首发热度 +8",
		"pitch": "用户开始用鼠标了，菜单还靠敲命令就会被淘汰。几条产品线得共用一套界面底座。",
		"done_news": "本报讯 %s统一图形开发包完工，三条软件线改用同一套窗口菜单，返修率下降两成。",
		"blocked_line": "中文菜单在窗口里总是错位半个字，美工和程序员为一个像素吵了一个礼拜。",
		"breakthrough_line": "中文字宽统一成英文两倍，排版规则写进底层，再没人为对齐吵过架。",
		"window_quote": "《中关村商报》：南方谈话之后，电子街一个月新开四十家店，柜台演示的全是带鼠标的图形界面。",
		"desc": "统一图形界面控件与硬件驱动接口规范，大幅减少联调缺陷并提升新品首发声量。",
	},
	{
		"id": "net_protocol", "lane": "A", "name": "高并发协议栈与加密安全内核",
		"unlock_year": 1998, "base_cost": 135000, "kappa": 0.04, "months": 3, "min_lab": 2, "min_tech": 74,
		"prereq": ["gui_sdk"], "prereq_any": [], "sv_only": false,
		"window_start": 199801, "window_end": 200112, "scope": "A · 软件底座",
		"effect_short": "软件盗版分流再减半 · 专利授权估值 +15%",
		"pitch": "网吧和门户网站一夜间冒出来，几千人同时在线一挤就断，还天天有人被盗号。",
		"done_news": "本报讯 %s高并发协议栈上线，单机承载万人在线，三个月未发生数据泄露。",
		"blocked_line": "压力测试开到五千人，服务器风扇像飞机起飞，然后整机重启。机房值班的小刘一宿没合眼。",
		"breakthrough_line": "每个连接的内存占用从八 K 压到两 K，同一台机器扛住了一万两千人。",
		"window_quote": "《中关村商报》：全国上网用户半年翻番，网吧门口排队的场景从海淀蔓延到了县城。",
		"desc": "自研高并发传输协议与硬件级鉴权内核，构筑正版防线并提升对外专利授权议价能力。",
	},
	{
		"id": "saas_engine", "lane": "A", "name": "云端账户计费与多端同步引擎",
		"unlock_year": 2006, "base_cost": 175000, "kappa": 0.045, "months": 3, "min_lab": 3, "min_tech": 78,
		"prereq": ["net_protocol"], "prereq_any": [], "sv_only": false,
		"window_start": 200601, "window_end": 200912, "scope": "A · 软件底座",
		"effect_short": "SaaS 月流失 7%→5.5% · 数字抽成 -2%",
		"pitch": "网上支付开通了，用户愿意按月付费，前提是账号、扣费、同步一次都别出错。",
		"done_news": "本报讯 %s云端计费引擎投用，百万账户按月扣费，差错率低于万分之一。",
		"blocked_line": "月初集中扣费那天，三百个账户被扣了两次。客服电话从早上响到半夜。",
		"breakthrough_line": "每笔扣费加唯一流水号，重复请求直接拦下，此后再没出过双扣。",
		"window_quote": "《中关村商报》：网购交易额连续三年翻番，用户第一次习惯了在网上为软件按月付钱。",
		"desc": "夯实订阅账户、云端同步与计费清分底座，降低 SaaS 客户流失并压缩海外数字平台抽成。",
	},
	{
		"id": "cloud_arch", "lane": "A", "name": "分布式云架构与虚拟化底座",
		"unlock_year": 2010, "base_cost": 240000, "kappa": 0.05, "months": 4, "min_lab": 3, "min_tech": 82,
		"prereq": ["saas_engine"], "prereq_any": [], "sv_only": false,
		"window_start": 201001, "window_end": 201412, "scope": "A · 软件底座",
		"effect_short": "全线研发提速 +10% · 寿命 +6 月 · 平台建造 -15%",
		"pitch": "机房一台服务器只跑一个系统，利用率不到两成。政企客户开始问能不能按需租用。",
		"done_news": "本报讯 %s分布式云底座通过验收，同等硬件承载的业务量提升四倍。",
		"blocked_line": "虚拟机迁移时偶发丢包，客户的交易系统断了七秒。项目经理在客户会议室站着听了一小时。",
		"breakthrough_line": "重写迁移时的内存同步顺序，热迁移全程中断压到两百毫秒以内。",
		"window_quote": "《中关村商报》：首批云计算服务创新试点城市名单公布，政企上云从概念走进了采购清单。",
		"desc": "打通分布式集群与多端持续演进架构，让全系产品拉长生命周期并提前解锁云订阅模式。",
	},
	{
		"id": "cad_pcb", "lane": "B", "name": "高速 PCB 与公版板卡架构",
		"unlock_year": 1986, "base_cost": 45000, "kappa": 0.04, "months": 2, "min_lab": 1, "min_tech": 64,
		"prereq": [], "prereq_any": [], "sv_only": false,
		"window_start": 198601, "window_end": 198912, "scope": "B · 硬件芯片",
		"effect_short": "硬件自研品质 +2 · 硬件制造成本 -6%",
		"pitch": "电子街上一块进口板卡卖到一台彩电的价。自己画得出板子，成本能压掉三成。",
		"done_news": "本报讯 %s四层公版主板图纸定稿，首批两百片试产良率过九成，三家装机店已下单。",
		"blocked_line": "第一版走线太密，开机十台有四台花屏。画图的老马说：「线太挤了，得给它留口气。」",
		"breakthrough_line": "改成四层板，地线单独铺一层，花屏没了，物料单反倒少了七个元件。",
		"window_quote": "《中关村商报》：兼容机组装店一年翻了两番，手里有自己板卡图纸的，不用再看港商脸色。",
		"desc": "建立标准化硬件原理图与模块化电路板公版体系，压低自有硬件量产成本。",
	},
	{
		"id": "smt_yield", "lane": "B", "name": "自动化 SMT 贴片与精密品控",
		"unlock_year": 1992, "base_cost": 85000, "kappa": 0.04, "months": 3, "min_lab": 2, "min_tech": 70,
		"prereq": ["cad_pcb"], "prereq_any": [], "sv_only": false,
		"window_start": 199203, "window_end": 199612, "scope": "B · 硬件芯片",
		"effect_short": "良率 Lv2-3 升级费 -15% · 硬件隐患增速 -20%",
		"pitch": "手工插件一天一百块板子，返修一半。订单翻了倍，再不上贴片线就交不了货。",
		"done_news": "本报讯 %s首条自动贴片线投产，日产板卡由百片升至两千片，抽检合格率九成八。",
		"blocked_line": "贴片机是二手的，说明书只有日文。车间主任拿着字典一页页查，进度拖了一个月。",
		"breakthrough_line": "回流焊温控曲线调到第十一版，虚焊率从百分之五降到千分之三。",
		"window_quote": "《中关村商报》：沿海电子厂的扩产潮北上，海淀第一次有了整栋楼的贴片车间。",
		"desc": "导入表面贴装工艺与自动回流品控，压低工厂高阶良率投入并抑制硬件隐患爬升。",
	},
	{
		"id": "soc_arch", "lane": "B", "name": "嵌入式架构与自主芯片工具链",
		"unlock_year": 1999, "base_cost": 155000, "kappa": 0.045, "months": 4, "min_lab": 2, "min_tech": 76,
		"prereq": ["smt_yield"], "prereq_any": [], "sv_only": false,
		"window_start": 199901, "window_end": 200312, "scope": "B · 硬件芯片",
		"effect_short": "CPU/主板/显卡品质上限 +2 · 硬件专利 +12%",
		"pitch": "机顶盒和学习机都要芯片，进口方案的授权费比芯片本身还贵，得有自己的工具链。",
		"done_news": "本报讯 %s嵌入式芯片工具链发布，编译调试全流程自主，两款数字家电方案出样。",
		"blocked_line": "第一颗样片回来，一上电就发烫，示波器上一片乱码。项目组在流片厂门口吃了三天盒饭。",
		"breakthrough_line": "查出是时钟树布线太长，改版后功耗降了四成，样片顺利点亮。",
		"window_quote": "《中关村商报》：数字家电成了新风口，国内芯片设计公司两年里从十几家增至上百家。",
		"desc": "掌握嵌入式芯片前端编译与验证工具链，抬升核心板卡与处理器品质天花板。",
	},
	{
		"id": "mobile_integration", "lane": "B", "name": "高密度移动终端集成与功耗控制",
		"unlock_year": 2009, "base_cost": 210000, "kappa": 0.045, "months": 3, "min_lab": 3, "min_tech": 80,
		"prereq": ["soc_arch"], "prereq_any": [], "sv_only": false,
		"window_start": 200901, "window_end": 201312, "scope": "B · 硬件芯片",
		"effect_short": "手机/硬件首销产能 +20% · 续航口碑 +10%",
		"pitch": "3G 牌照发了，手机要塞进更多芯片还得撑一整天。续航差一小时，柜台就卖不动。",
		"done_news": "本报讯 %s高密度集成方案量产，整机减薄两毫米，续航延长三成。",
		"blocked_line": "样机连放一小时视频就烫手，测试员把它放进冰箱冷藏室才敢接着跑。",
		"breakthrough_line": "射频和处理器拉开距离，加一层石墨散热片，机身表面温度降了八度。",
		"window_quote": "《中关村商报》：3G 牌照发放后，县城营业厅的智能机柜台从一节扩到了三节。",
		"desc": "攻克移动终端高密度堆叠与热管理，扩大智能手机与前沿硬件首销铺货规模。",
	},
	{
		"id": "domestic_silicon", "lane": "B", "name": "自主指令集与先进封装国产栈",
		"unlock_year": 2018, "base_cost": 340000, "kappa": 0.06, "months": 5, "min_lab": 4, "min_tech": 86,
		"prereq": ["soc_arch"], "prereq_any": [], "sv_only": false,
		"window_start": 201806, "window_end": 202312, "scope": "B · 硬件芯片",
		"effect_short": "免疫 2018+ 断供涨价/限产 · 信创竞标 +10 分",
		"pitch": "海外高端芯片开始限供，交期从八周拉到四十周。再不自己做，产线就要停。",
		"done_news": "本报讯 %s自主指令集处理器配合先进封装量产，关键器件国产化率过九成。",
		"blocked_line": "第一批封装良率只有六成，晶圆每片都是钱。财务每周五把报废清单摆到研发总监桌上。",
		"breakthrough_line": "封装厂和设计团队合署办公三个月，良率爬到九成二，单颗成本降了一半。",
		"window_quote": "《中关村商报》：海外高端芯片交期普遍超过三十周，整机厂开始把国产替代写进年度预算。",
		"desc": "打通自主指令集与先进封装国产栈，免疫高端硬件供应链断供并大幅加分政企信创集采。",
	},
	{
		"id": "erp_workflow", "lane": "C", "name": "企业级数据库与行业标准工作流",
		"unlock_year": 1988, "base_cost": 42000, "kappa": 0.035, "months": 2, "min_lab": 1, "min_tech": 62,
		"prereq": [], "prereq_any": [], "sv_only": false,
		"window_start": 198801, "window_end": 199212, "scope": "C · 商业生态",
		"effect_short": "政企集采 +6 分 · 方案代理维保 +15%",
		"pitch": "财政系统推行会计电算化，国营大厂的账本要搬进电脑。先过评审的先拿订单。",
		"done_news": "本报讯 %s通用财务数据库通过电算化评审，可处理万笔凭证，首批进驻七家国营厂。",
		"blocked_line": "月底结账一跑就是一整夜，第二天早上数据库还锁着。财务科长打电话问：「我们到底几点能下班？」",
		"breakthrough_line": "凭证表按月份拆开建索引，结账从九个小时缩到四十分钟。",
		"window_quote": "《中关村商报》：会计电算化评审名单公布，入围软件过半来自海淀。",
		"desc": "沉淀高可靠事务数据库与行业表单流引擎，在年度政企框架集采中占据评审优势。",
	},
	{
		"id": "multimedia_3d", "lane": "C", "name": "实时图形渲染与多媒体编解码",
		"unlock_year": 1996, "base_cost": 95000, "kappa": 0.04, "months": 3, "min_lab": 2, "min_tech": 72,
		"prereq": [], "prereq_any": ["gui_sdk", "cad_pcb"], "sv_only": false,
		"window_start": 199601, "window_end": 199912, "scope": "C · 商业生态",
		"effect_short": "游戏/多媒体/显卡品质 +3 · 媒体评测 +2",
		"pitch": "家用电脑开始卖声卡光驱套餐。没有自己的渲染和解码，游戏和教学光盘都做不起来。",
		"done_news": "本报讯 %s三维渲染与视频解码引擎完工，普通家用机可流畅播放全屏影像。",
		"blocked_line": "三维场景里人物一转身就掉帧，来测试的大学生说：「像在看幻灯片。」",
		"breakthrough_line": "远处的物体换成低精度模型，帧率翻了一倍，画面看不出差别。",
		"window_quote": "《中关村商报》：多媒体电脑开始进入工薪家庭，电子街周末的客流里一半是带着孩子的家长。",
		"desc": "打通三维图形管线与音视频编解码，全面拉升文娱软件与图形显卡的口碑与媒体评分。",
	},
	{
		"id": "search_bigdata", "lane": "C", "name": "海量索引、推荐算法与数据中台",
		"unlock_year": 2004, "base_cost": 160000, "kappa": 0.045, "months": 3, "min_lab": 3, "min_tech": 77,
		"prereq": [], "prereq_any": ["net_protocol", "erp_workflow"], "sv_only": false,
		"window_start": 200401, "window_end": 200712, "scope": "C · 商业生态",
		"effect_short": "互联网/云需求 +10% · 广宣 ROI +15%",
		"pitch": "网页数量一年翻几倍，用户找不到东西就走。广告主只认能精准投放的平台。",
		"done_news": "本报讯 %s海量索引与推荐系统上线，日处理网页过亿，广告点击率提高近一倍。",
		"blocked_line": "索引一重建就是三天，期间新网页全搜不到。运营在群里贴了张截图：「用户在骂了。」",
		"breakthrough_line": "改成增量索引，新网页十五分钟内可搜，全量重建只放在周末夜里跑。",
		"window_quote": "《中关村商报》：网络广告收入首次超过部分传统媒体，搜索框成了最值钱的一块屏幕。",
		"desc": "构建大规模索引与定向投放算法，提升互联网与云产品需求并放大品牌广告转化。",
	},
	{
		"id": "open_platform_kit", "lane": "C", "name": "跨端开发者生态与隐私合规框架",
		"unlock_year": 2014, "base_cost": 260000, "kappa": 0.05, "months": 4, "min_lab": 3, "min_tech": 82,
		"prereq": [], "prereq_any": ["cloud_arch", "search_bigdata"], "sv_only": false,
		"window_start": 201401, "window_end": 201805, "scope": "C · 商业生态",
		"effect_short": "欧洲合规罚单 -40% · 生态开发者月增速 +20%",
		"pitch": "开发者要一套接口通吃各种终端，欧洲客户先问的是用户数据存在哪、谁能看。",
		"done_news": "本报讯 %s跨端开发者平台与隐私合规框架上线，首月入驻开发者逾三千家。",
		"blocked_line": "欧洲律师寄来四十页问卷，光「数据保留期限」一项就改了六稿。",
		"breakthrough_line": "权限申请改成逐项弹出、随时可撤回，欧洲客户的合规审核一次通过。",
		"window_quote": "《中关村商报》：欧陆数据保护条例即将生效，出海企业的法务预算一年涨了三倍。",
		"desc": "统一多端开放接口与数据脱敏合规方案，加速开放平台开发者汇聚并化解欧洲数据罚单风险。",
	},
	{
		"id": "ai_foundation", "lane": "C", "name": "国产大模型与智算推理底座",
		"unlock_year": 2020, "base_cost": 420000, "kappa": 0.065, "months": 5, "min_lab": 4, "min_tech": 88,
		"prereq": ["cloud_arch"], "prereq_any": ["domestic_silicon", "sv_ai_kernel"], "sv_only": false,
		"window_start": 202001, "window_end": 202612, "scope": "C · 智算终局",
		"effect_short": "全线自研品质 +3 · 旗舰溢价 +6% · 智算终局评价",
		"pitch": "大模型成了政企标配，客户要的是数据不出机房、推理跑在国产算力上。",
		"done_news": "本报讯 %s国产大模型底座发布，在国产算力集群上完成千亿参数训练。",
		"blocked_line": "训练到第十九天，集群里一块卡出错，三周的进度退回到四天前的存档点。",
		"breakthrough_line": "加了分段存档和故障卡自动隔离，同样的故障再来，只损失二十分钟。",
		"window_quote": "《中关村商报》：大模型备案名单逐批公布，政企采购单上多了一栏「国产算力适配」。",
		"desc": "汇聚自主算力或跨洋算子双分支的终局智算底座，赋予全线自研产品旗舰级溢价。",
	},
	{
		"id": "sv_compiler_os", "lane": "S", "name": "硅谷极客编译与微内核技术",
		"unlock_year": 2000, "base_cost": 140000, "kappa": 0.045, "months": 3, "min_lab": 1, "min_tech": 78,
		"prereq": [], "prereq_any": [], "sv_only": true,
		"window_start": 200006, "window_end": 200306, "scope": "S · 硅谷前沿",
		"effect_short": "硅谷蓝图工期 -15% · 回传软件品质上限 +2",
		"pitch": "湾区公司接连关门，做编译器和微内核的老手在找工作，一年前请都请不到。",
		"done_news": "本报讯 %s硅谷实验室完成自研编译器与微内核，代码已回传国内产品线。",
		"blocked_line": "湾区同事坚持先写测试再写功能，国内团队嫌慢，头一个月两边几乎没合并过代码。",
		"breakthrough_line": "两边约定每晚自动构建，谁让构建变红谁请咖啡，三周后红灯少了九成。",
		"window_quote": "《中关村商报》：北美科技板较高点跌去七成，帕洛阿托的写字楼开始按季度打折出租。",
		"desc": "依托湾区编译与微内核人才，缩短硅谷前沿蓝图研发周期并拔高回传国内量产软件上限。",
	},
	{
		"id": "sv_global_cloud", "lane": "S", "name": "全球多区边缘云与跨境支付栈",
		"unlock_year": 2008, "base_cost": 210000, "kappa": 0.045, "months": 3, "min_lab": 2, "min_tech": 82,
		"prereq": ["sv_compiler_os"], "prereq_any": [], "sv_only": true,
		"window_start": 200807, "window_end": 201112, "scope": "S · 硅谷前沿",
		"effect_short": "海外数字部署费 -35% · 欧美数字溢价 +6%",
		"pitch": "数字商店把软件卖到全世界，欧美用户却嫌下载慢、付款难，退款率居高不下。",
		"done_news": "本报讯 %s硅谷团队建成多区边缘云与跨境支付栈，欧美用户下载提速三倍。",
		"blocked_line": "欧洲节点上线第一周，信用卡拒付率一成二。湾区的财务每天凌晨给北京打电话对账。",
		"breakthrough_line": "接入当地三种常用支付方式，拒付率降到百分之二以下。",
		"window_quote": "《中关村商报》：金融危机余波未平，数字商店逆势增长，国内开发者第一次直接面对全球用户。",
		"desc": "在欧美部署边缘加速与本地支付清算，大幅压低软件出海部署成本并提升欧美售价溢价。",
	},
	{
		"id": "sv_ai_kernel", "lane": "S", "name": "硅谷异构算子与大模型训练框架",
		"unlock_year": 2018, "base_cost": 360000, "kappa": 0.055, "months": 4, "min_lab": 2, "min_tech": 88,
		"prereq": ["sv_global_cloud"], "prereq_any": [], "sv_only": true,
		"window_start": 201807, "window_end": 202212, "scope": "S · 硅谷前沿",
		"effect_short": "可作 ai_foundation 跨洋前置 · AI 北美需求 +15%",
		"pitch": "湾区实验室在比谁的模型更大，算子库决定一张卡能发挥出几成算力。",
		"done_news": "本报讯 %s硅谷实验室发布异构算子库与训练框架，同等算力训练提速四成。",
		"blocked_line": "跨洋合规审查要求算子源码分开存放，北京和湾区的代码仓一度不能互通。",
		"breakthrough_line": "框架拆成公开层和本地层，合规审查通过，两地团队又能每天合并代码。",
		"window_quote": "《中关村商报》：湾区多家实验室发布超大参数模型，算力采购从按台计改成了按集群计。",
		"desc": "掌握硅谷异构算子库与分布式训练栈，可与国产栈二选一汇聚至终局智算底座。",
	},
]

# 6 大中关村跨品类黄金生态套装（对应两组互补品类均有现货自研在售即激活高额专属销量加成）
const PRODUCT_SUITES: Array = [
	{"id": "suite_cjk_office", "name": "汉字办公双璧", "groups": [[0], [11]], "group_labels": ["文字处理", "汉卡/激光照排"], "bonus": 0.14, "desc": "文字处理软件 + 自主汉卡/照排硬件联动，机关报社打包采购销量 +14%！"},
	{"id": "suite_enterprise", "name": "企服数智套件", "groups": [[1], [3, 5]], "group_labels": ["财务管理", "系统工具/工业系统"], "bonus": 0.14, "desc": "财务软件 + 系统/工业底层协同部署，企业级复购销量 +14%！"},
	{"id": "suite_media_pc", "name": "影音娱乐黄金组合", "groups": [[2, 4], [9, 10]], "group_labels": ["游戏/多媒体", "图形显卡/声网卡"], "bonus": 0.15, "desc": "热门文娱软件 + 自研显卡/声网卡捆绑装机，玩家口碑销量 +15%！"},
	{"id": "suite_pc_core", "name": "全栈整机硬件底座", "groups": [[15], [16, 8, 13]], "group_labels": ["工业主板", "微处理器/存储驱动"], "bonus": 0.16, "desc": "自主主板 + 国产 CPU/高速存储整机协同，硬件套装销量 +16%！"},
	{"id": "suite_mobile_net", "name": "移动互联双核生态", "groups": [[17], [18]], "group_labels": ["互联网服务", "智能手机"], "bonus": 0.16, "desc": "国民级互联网平台 + 自主智能手机预装闭环，双品销量 +16%！"},
	{"id": "suite_ai_cloud", "name": "国产智算全栈底座", "groups": [[19], [20]], "group_labels": ["云计算大数据", "人工智能大模型"], "bonus": 0.18, "desc": "自主云底座 + 国产大模型软硬一体交付，智算全栈销量 +18%！"},
]


static func _tech_def(node_id: String) -> Dictionary:
	for tp in TECH_PLATFORMS:
		if String((tp as Dictionary)["id"]) == node_id:
			return tp as Dictionary
	return {}


static func _recent_12m_own_gp(state: GameState) -> int:
	if state == null or state.history.is_empty():
		return 0
	var n: int = mini(12, state.history.size())
	var total: int = 0
	for i in range(state.history.size() - n, state.history.size()):
		var row: Dictionary = state.history[i] as Dictionary
		var gp: int = int(row.get("gross_profit", 0))
		var rev: int = maxi(1, int(row.get("sales_revenue", 1)))
		var own_r: int = int(row.get("own_rev", 0))
		if own_r > 0:
			total += roundi(float(gp) * clampf(float(own_r) / float(rev), 0.0, 1.0))
	return maxi(0, total)


static func is_tech_in_window(state: GameState, def: Dictionary) -> bool:
	if state == null or def.is_empty():
		return false
	var ym: int = state.year * 100 + state.month
	return ym >= int(def.get("window_start", 198401)) and ym <= int(def.get("window_end", 198401))


static func max_tech_slots(state: GameState) -> int:
	if state == null:
		return 1
	if EstateSim.facility_level(state, "lab") >= 3 or state.sv_opened:
		return 2
	return 1


static func tech_platform_cost(state: GameState, def: Dictionary) -> int:
	var base_c: int = int(def.get("base_cost", 40000))
	var mult: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	var base_scaled: float = float(base_c) * mult
	# v3.7 防滚雪球规模缩放：max(基准×ops, κ_node × 近 12 月自研毛利)
	var kappa: float = float(def.get("kappa", 0.04))
	var gp12: int = _recent_12m_own_gp(state)
	var raw_c: float = maxf(base_scaled, kappa * float(gp12))
	if is_tech_in_window(state, def):
		raw_c *= 0.75
	# 「自立门户」跃迁赋予对应赛道节点费用 -20%；泡沫清盘拍卖定向折扣
	if state != null and not state.agency_leaps_done.is_empty():
		for leap_v in state.agency_leaps_done.values():
			if String(leap_v) == "independent":
				raw_c *= 0.80
				break
	var nid_c: String = String(def.get("id", ""))
	if state != null and nid_c == "sv_compiler_os" and bool(state.story_flags.get("bubble_auc_107_pat", false)):
		raw_c *= 0.70
	elif state != null and nid_c == "saas_engine" and bool(state.story_flags.get("bubble_auc_111_bill", false)):
		raw_c *= 0.80
	var step: float = 50000.0 if raw_c >= 1000000.0 else (10000.0 if raw_c >= 200000.0 else 1000.0)
	return maxi(15000, int(round(raw_c / step)) * int(step))


static func _tech_effective_months(state: GameState, def: Dictionary) -> int:
	var m: int = maxi(1, int(def.get("months", 3)))
	var speed_mult: float = 1.0
	if is_tech_in_window(state, def):
		m = maxi(1, m - 1)
	if state != null:
		for leap_v in state.agency_leaps_done.values():
			if String(leap_v) == "joint":
				speed_mult += 0.15
				break
		var has_legend_lab: bool = false
		for s_v in state.staff:
			var s_d: Dictionary = s_v as Dictionary
			if String(s_d.get("room", "")) == "lab" and bool(s_d.get("legendary", false)):
				has_legend_lab = true
				break
		if has_legend_lab:
			speed_mult += 0.20
		var aff_list: Array = TalentSim.team_sv_perks(state).get("tech_node_affinity", []) as Array
		if aff_list.has(String(def.get("id", ""))):
			speed_mult += 0.25
		if bool(def.get("sv_only", false)):
			speed_mult += DomesticSimExt.expat_sv_speed_bonus(state)
	return maxi(1, int(round(float(m) / speed_mult)))


static func tech_node_view(state: GameState, node_id: String) -> Dictionary:
	# 单源 UI 视图接口：返回 5 态（done/researching/available/window/locked）、缩放经费、缺项与跨干标识
	var def: Dictionary = _tech_def(node_id)
	if def.is_empty():
		return {"ok": false}
	var done: bool = state != null and state.rd_tech_platforms.has(node_id)
	var active_p: Dictionary = {}
	if state != null:
		for ap_v in state.active_tech_projects:
			if String((ap_v as Dictionary).get("id", "")) == node_id:
				active_p = ap_v as Dictionary
				break
	var in_win: bool = is_tech_in_window(state, def)
	var cost: int = tech_platform_cost(state, def)
	var eff_m: int = _tech_effective_months(state, def)
	var missing: PackedStringArray = PackedStringArray()
	if state != null and not done and active_p.is_empty():
		if bool(def.get("sv_only", false)) and not state.sv_opened:
			missing.append("需先开通硅谷实验室")
		var req_yr: int = int(def.get("unlock_year", 1984))
		if state.year < req_yr:
			missing.append("%d 年开放" % req_yr)
		for pre_id in (def.get("prereq", []) as Array):
			if not state.rd_tech_platforms.has(String(pre_id)):
				missing.append("需前置【%s】" % String(_tech_def(String(pre_id)).get("name", String(pre_id))))
		var any_list: Array = def.get("prereq_any", []) as Array
		if not any_list.is_empty():
			var hit_any: bool = false
			var any_names: PackedStringArray = PackedStringArray()
			for aid in any_list:
				var as_id: String = String(aid)
				if state.rd_tech_platforms.has(as_id):
					hit_any = true
				any_names.append(String(_tech_def(as_id).get("name", as_id)))
			if not hit_any:
				missing.append("需前置其一：%s" % " 或 ".join(any_names))
		var sv_req: bool = bool(def.get("sv_only", false))
		var lab_cnt: int = 0
		var max_t: int = 0
		for m in state.staff:
			var md: Dictionary = m as Dictionary
			if String(md.get("room", "")) == "lab":
				if (not sv_req) or String(md.get("city", "zgc")) == "sv" or String(md.get("origin", "")) == "sv" or state.sv_opened:
					lab_cnt += 1
					max_t = maxi(max_t, int(md.get("tech_skill", 50)))
		var min_lab: int = int(def.get("min_lab", 1))
		var min_tech: int = int(def.get("min_tech", 55))
		if lab_cnt < min_lab:
			missing.append("研发工程师 %d/%d 人" % [lab_cnt, min_lab])
		if max_t < min_tech:
			missing.append("主程技术 %d/%d" % [max_t, min_tech])
		if state.active_tech_projects.size() >= max_tech_slots(state):
			missing.append("基础科研槽已满（%d/%d）" % [state.active_tech_projects.size(), max_tech_slots(state)])
		if state.cash < cost:
			missing.append("资金需 %s" % ThemeFactory.fmt_compact_money(cost))
	var status: String = "done" if done else ("researching" if not active_p.is_empty() else ("locked" if not missing.is_empty() else ("window" if in_win else "available")))
	var cross_tag: String = ""
	if not (def.get("prereq_any", []) as Array).is_empty():
		cross_tag = "跨干汇聚"
	var progress_v: float = 100.0 if done else float(active_p.get("progress", 0.0))
	var rem_m: int = 0 if done else int(active_p.get("remaining_months", eff_m))
	return {
		"ok": true,
		"id": node_id,
		"lane": String(def.get("lane", "A")),
		"name": String(def.get("name", "")),
		"scope": String(def.get("scope", "")),
		"unlock_year": int(def.get("unlock_year", 1984)),
		"status_5state": status,
		"scaled_cost": cost,
		"effective_months": eff_m,
		"missing_text": " · ".join(missing),
		"cross_route_tag": cross_tag,
		"window_active": in_win,
		"progress": progress_v,
		"remaining_months": rem_m,
		"effect_short": String(def.get("effect_short", "")),
		"pitch": String(def.get("pitch", "")),
		"blocked_line": String(def.get("blocked_line", "")),
		"breakthrough_line": String(def.get("breakthrough_line", "")),
		"window_quote": String(def.get("window_quote", "")),
		"prereq": (def.get("prereq", []) as Array).duplicate(),
		"prereq_any": (def.get("prereq_any", []) as Array).duplicate(),
	}


static func tech_platform_bonuses(state: GameState, kind: String = "", category_id: int = -1) -> Dictionary:
	var res: Dictionary = {
		"count": 0,
		"quality_bonus": 0,
		"rd_speed_bonus": 0.0,
		"hw_cost_disc": 0.0,
		"init_bug_cut": 0,
		"awareness_bonus": 0.0,
		"piracy_mult": 1.0,
		"patent_mult": 1.0,
		"extra_life": 0,
		"price_mult": 1.0,
		"bug_growth_mult": 1.0,
		"tender_bonus": 0,
		"media_score_bonus": 0,
		"ad_roi_mult": 1.0,
		"eco_dev_mult": 1.0,
		"supply_immune": false,
		"mobile_stock_mult": 1.0,
		"saas_churn_cut": 0.0,
	}
	if state == null or state.rd_tech_platforms.is_empty():
		return res
	res["count"] = state.rd_tech_platforms.size()
	for pid_raw in state.rd_tech_platforms:
		var pid: String = String(pid_raw)
		match pid:
			"cjk_kernel":
				if kind == "software":
					res["quality_bonus"] = int(res["quality_bonus"]) + 2
					res["rd_speed_bonus"] = float(res["rd_speed_bonus"]) + 0.08
			"cad_pcb":
				if kind == "hardware":
					res["quality_bonus"] = int(res["quality_bonus"]) + 2
				res["hw_cost_disc"] = float(res["hw_cost_disc"]) + 0.06
			"gui_sdk":
				res["init_bug_cut"] = int(res["init_bug_cut"]) + 4
				res["awareness_bonus"] = float(res["awareness_bonus"]) + 8.0
			"net_protocol":
				res["piracy_mult"] = float(res["piracy_mult"]) * 0.50
				res["patent_mult"] = float(res["patent_mult"]) * 1.15
			"saas_engine":
				res["saas_churn_cut"] = float(res["saas_churn_cut"]) + 0.015
			"cloud_arch":
				res["rd_speed_bonus"] = float(res["rd_speed_bonus"]) + 0.10
				res["extra_life"] = int(res["extra_life"]) + 6
			"smt_yield":
				if kind == "hardware":
					res["bug_growth_mult"] = float(res["bug_growth_mult"]) * 0.80
			"soc_arch":
				if kind == "hardware":
					res["patent_mult"] = float(res["patent_mult"]) * 1.12
					if category_id in [9, 15, 16]:
						res["quality_bonus"] = int(res["quality_bonus"]) + 2
			"mobile_integration":
				if kind == "hardware":
					res["mobile_stock_mult"] = float(res["mobile_stock_mult"]) * 1.20
			"domestic_silicon":
				res["supply_immune"] = true
				res["tender_bonus"] = int(res["tender_bonus"]) + 10
			"erp_workflow":
				res["tender_bonus"] = int(res["tender_bonus"]) + 6
			"multimedia_3d":
				res["media_score_bonus"] = int(res["media_score_bonus"]) + 2
				if category_id in [2, 4, 9]:
					res["quality_bonus"] = int(res["quality_bonus"]) + 3
			"search_bigdata":
				res["ad_roi_mult"] = float(res["ad_roi_mult"]) * 1.15
			"open_platform_kit":
				res["eco_dev_mult"] = float(res["eco_dev_mult"]) * 1.20
			"ai_foundation":
				res["quality_bonus"] = int(res["quality_bonus"]) + 3
				res["price_mult"] = float(res["price_mult"]) * 1.06
			"sv_compiler_os":
				# 硅谷蓝图工期 -15% 与回传品质上限 +3 在 SiliconValleySim.estimate_blueprint_cost 实装，此处补充微内核软件专利加成
				if kind == "software":
					res["patent_mult"] = float(res["patent_mult"]) * 1.05
	if kind == "software" and bool(state.story_flags.get("bubble_auc_107_pat", false)):
		res["patent_mult"] = float(res["patent_mult"]) * 1.05
	# v3.7 全局属性严格封顶：品质 <= +6、提速 <= +28%、专利估值 <= 1.35×
	res["quality_bonus"] = mini(6, int(res["quality_bonus"]))
	res["rd_speed_bonus"] = minf(0.28, float(res["rd_speed_bonus"]))
	res["patent_mult"] = minf(1.35, float(res["patent_mult"]))
	return res


static func start_tech_node(state: GameState, platform_id: String) -> Dictionary:
	# v3.7 正式独立科研槽攻关入口（耗时 2–5 月，不占用产品研发槽）
	var vw: Dictionary = tech_node_view(state, platform_id)
	if not bool(vw.get("ok", false)):
		return {"ok": false, "msg": "未找到该科技节点定义。"}
	var st_s: String = String(vw["status_5state"])
	if st_s == "done":
		return {"ok": false, "msg": "【%s】已完成攻关，无需重复投入。" % String(vw["name"])}
	if st_s == "researching":
		return {"ok": false, "msg": "【%s】正在基础科研槽攻关中（剩余 %d 月）。" % [String(vw["name"]), int(vw["remaining_months"])]}
	if st_s == "locked":
		return {"ok": false, "msg": "【%s】暂未满足条件：%s。" % [String(vw["name"]), String(vw["missing_text"])]}
	var cost: int = int(vw["scaled_cost"])
	var months: int = int(vw["effective_months"])
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.active_tech_projects.append({
		"id": platform_id,
		"name": String(vw["name"]),
		"total_months": months,
		"remaining_months": months,
		"progress": 0.0,
		"cost_paid": cost,
		"started_turn": state.turn_index,
		"window_active": bool(vw["window_active"]),
	})
	return {
		"ok": true,
		"platform_id": platform_id,
		"cost": cost,
		"months": months,
		"msg": "已启动基础科研攻关【%s】（投入 %s · 预计 %d 个月完工）。" % [String(vw["name"]), ThemeFactory.fmt_compact_money(cost), months],
	}


static func step_monthly_tech_projects(state: GameState, events: Array) -> void:
	if state == null or state.active_tech_projects.is_empty():
		return
	var rd_m_tech: float = float(V38StrategySim.mandate_modifiers(state).get("rd_speed_mult", 1.0))
	if bool(state.story_flags.get("v38_oss_boost", false)):
		rd_m_tech *= 1.10
	var kept: Array = []
	for ap_v in state.active_tech_projects:
		var ap: Dictionary = ap_v as Dictionary
		var acc: float = float(ap.get("progress_acc", 0.0)) + rd_m_tech
		var step_m: int = int(floor(acc))
		acc -= float(step_m)
		ap["progress_acc"] = acc
		var rem: int = int(ap.get("remaining_months", 1)) - step_m
		var tot: int = maxi(1, int(ap.get("total_months", 2)))
		var pid: String = String(ap.get("id", ""))
		var def: Dictionary = _tech_def(pid)
		if rem <= 0:
			if not state.rd_tech_platforms.has(pid):
				state.rd_tech_platforms.append(pid)
			state.add_reputation(3)
			var done_tmpl: String = String(def.get("done_news", "本报讯 %s攻克底层技术【" + String(ap.get("name", "")) + "】。"))
			var news_txt: String = done_tmpl % state.company_name if done_tmpl.contains("%s") else done_tmpl
			state.add_chronicle("核心技术栈", "攻克公司级底层平台【%s】（%s）。" % [String(def.get("name", pid)), String(def.get("effect_short", ""))])
			events.append({
				"type": "tech_completed",
				"tier": 1,
				"room": "lab",
				"platform_id": pid,
				"title": "科技节点完工 · %s" % String(def.get("name", pid)),
				"text": news_txt,
			})
		else:
			ap["remaining_months"] = rem
			ap["progress"] = clampf((float(tot - rem) + acc) / float(tot) * 100.0, 5.0, 95.0)
			kept.append(ap)
	state.active_tech_projects = kept


static func boost_active_tech_progress(state: GameState, pct_add: float = 30.0) -> void:
	# 标准战/政企中标直注 +30% 进度到首个在研基础科技节点
	if state == null or state.active_tech_projects.is_empty():
		return
	var ap: Dictionary = state.active_tech_projects[0] as Dictionary
	var tot: int = maxi(1, int(ap.get("total_months", 3)))
	var cut_m: int = maxi(1, int(round(float(tot) * pct_add / 100.0)))
	ap["remaining_months"] = maxi(1, int(ap.get("remaining_months", 2)) - cut_m)
	ap["progress"] = clampf(float(ap.get("progress", 0.0)) + pct_add, 0.0, 95.0)


static func unlock_tech_platform(state: GameState, platform_id: String) -> Dictionary:
	# 保留直接攻克入口以兼容历史回归单测，同时复用新 18 节点前置校验与规模缩放成本
	var vw: Dictionary = tech_node_view(state, platform_id)
	if not bool(vw.get("ok", false)):
		return {"ok": false, "msg": "未找到该底层技术栈定义。"}
	var st_s: String = String(vw["status_5state"])
	if st_s == "done":
		return {"ok": false, "msg": "【%s】已完成自研攻关，无需重复投入。" % String(vw["name"])}
	if st_s == "locked":
		return {"ok": false, "msg": "【%s】暂未满足条件：%s。" % [String(vw["name"]), String(vw["missing_text"])]}
	var cost: int = int(vw["scaled_cost"])
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.rd_tech_platforms.append(platform_id)
	state.add_reputation(3)
	state.add_chronicle("核心技术栈", "攻克公司级底层平台【%s】（%s）。" % [String(vw["name"]), String(vw["effect_short"])])
	return {
		"ok": true,
		"msg": "成功攻克底层技术栈【%s】（支出 %s）：%s，行业声望 %s。" % [String(vw["name"]), ThemeFactory.fmt_compact_money(cost), String(vw["effect_short"]), GameState.fmt_rep_delta(state.rep_last_delta)],
		"platform_id": platform_id,
		"cost": cost,
	}


static func active_product_suites(state: GameState) -> Dictionary:
	var owned_cats: Dictionary = {}
	if state != null:
		for op in state.own_products:
			if int(op.get("stock", 0)) > 0:
				owned_cats[int(op.get("category_id", -1))] = true
	var suites_out: Array = []
	var cat_bonus_map: Dictionary = {}
	var active_cnt: int = 0
	var active_names: Array = []
	for s in PRODUCT_SUITES:
		var groups: Array = s["groups"]
		var hit_g0: bool = false
		var hit_g1: bool = false
		for c0 in groups[0]:
			if owned_cats.has(int(c0)):
				hit_g0 = true
				break
		for c1 in groups[1]:
			if owned_cats.has(int(c1)):
				hit_g1 = true
				break
		var is_act: bool = hit_g0 and hit_g1
		var bonus_v: float = float(s["bonus"])
		if is_act:
			active_cnt += 1
			active_names.append(String(s["name"]))
			for g_arr in groups:
				for cid_v in g_arr:
					var ci_k: int = int(cid_v)
					cat_bonus_map[ci_k] = maxf(float(cat_bonus_map.get(ci_k, 0.0)), bonus_v)
		suites_out.append({
			"id": String(s["id"]),
			"name": String(s["name"]),
			"groups": groups,
			"group_labels": s["group_labels"],
			"bonus": bonus_v,
			"desc": String(s["desc"]),
			"hit_0": hit_g0,
			"hit_1": hit_g1,
			"active": is_act,
		})
	return {
		"suites": suites_out,
		"active_count": active_cnt,
		"active_names": active_names,
		"cat_bonus_map": cat_bonus_map,
	}


static func potential_suites_for_category(state: GameState, category_id: int) -> Array:
	var info: Dictionary = active_product_suites(state)
	var out: Array = []
	for s in info["suites"]:
		var groups: Array = s["groups"]
		var in_0: bool = (groups[0] as Array).has(category_id)
		var in_1: bool = (groups[1] as Array).has(category_id)
		if not in_0 and not in_1:
			continue
		var other_hit: bool = bool(s["hit_1"]) if in_0 else bool(s["hit_0"])
		out.append({
			"name": String(s["name"]),
			"bonus_pct": int(round(float(s["bonus"]) * 100.0)),
			"ready_to_activate": other_hit and not bool(s["active"]),
			"already_active": bool(s["active"]),
			"partner_label": String((s["group_labels"] as Array)[1 if in_0 else 0]),
		})
	return out


static func set_project_work_pace(state: GameState, proj_id: int, pace: int) -> Dictionary:
	var p_clamped: int = clampi(pace, 0, RD_WORK_PACES.size() - 1)
	for proj in state.active_projects:
		if int(proj.get("id", -1)) == proj_id:
			proj["work_pace"] = p_clamped
			var pd: Dictionary = RD_WORK_PACES[p_clamped]
			return {
				"ok": true,
				"msg": "【%s】研发节奏已切换为「%s」（%s）" % [String(proj.get("name", "")), String(pd["name"]), String(pd["desc"])],
				"work_pace": p_clamped,
			}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func effective_base_dev_months(cat: Dictionary, next_ver: int = 1, has_predecessor: bool = false) -> int:
	var base_m: int = maxi(6, int(round(float(cat.get("dev_months", 4)) * RD_BASE_MONTH_SCALE)))
	if has_predecessor and next_ver >= 2:
		# V2/V3 享受架构复用提速；V4+ 随历史技术债与兼容回归测试累积，工期逐步回归完整换代周期（防后期3个月速刷到 V30+）
		if next_ver == 2:
			return maxi(4, int(round(float(base_m) * 0.75)))
		if next_ver == 3:
			return maxi(4, int(round(float(base_m) * 0.68)))
		var mature_mult: float = lerpf(0.85, 1.45, clampf(float(next_ver - 4) / 8.0, 0.0, 1.0))
		var floor_m: int = 7 if next_ver >= 6 else 5
		return maxi(floor_m, int(round(float(base_m) * mature_mult)))
	return base_m


static func preview_project_init_progress(state: GameState, category_id: int, pred: Dictionary = {}, reuse: Dictionary = {}) -> float:
	var eff_pred: Dictionary = pred if not pred.is_empty() else predecessor_preview(state, category_id)
	var ag_exp: Dictionary = MarketSim.agency_category_expertise(state, category_id)
	var sv_bp: Dictionary = SiliconValleySim.ready_blueprint_for_category(state, category_id)
	var sv_add: float = float(int(sv_bp.get("init_progress_bonus", 15))) if not sv_bp.is_empty() else 0.0
	var next_ver: int = int(eff_pred.get("next_version", 1))
	var eff_reuse: Dictionary = reuse if not reuse.is_empty() else (cross_category_reuse_preview(state, category_id) if next_ver == 1 else {})
	return minf(45.0, float(eff_pred.get("init_progress", 0.0)) + float(ag_exp.get("init_progress", 0.0)) + sv_add + float(int(eff_reuse.get("init_prog", 0))))


static func format_eta_launch_date(state: GameState, months_left: int) -> String:
	var target_turn: int = (state.turn_index if state != null else 0) + maxi(1, months_left)
	return "%d年%02d月" % [1984 + target_turn / 12, target_turn % 12 + 1]


static func _calc_project_monthly_gain(
	state: GameState,
	data: DataLoader,
	proj: Dictionary,
	avg_tech: float,
	lab_count: int,
	partner_rd: float,
	share_div: float,
	proj_count: int = -1
) -> float:
	var cat_id: int = int(proj.get("category_id", 0))
	var cat: Dictionary = data.categories_by_id.get(cat_id, {})
	var kind: String = String(proj.get("kind", cat.get("kind", "software")))
	var lead_m: Dictionary = _resolve_project_lead(state, proj, kind)
	var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
	var role_spd: float = 0.06 if (not lead_m.is_empty() and String(lead_m.get("role", "")) == kind) else 0.0
	var spec_spd: float = 0.06 if TalentSim.is_lead_category_specialist(lead_m, cat_id) else 0.0
	var leg_spd: float = float(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_speed", 0.0)) * 0.65 if not lead_m.is_empty() else 0.0
	var eff_spd_tech: float = lead_tech * 0.65 + avg_tech * 0.35
	var bt_idx: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
	var bt_spd: float = float((BUDGET_TIERS[bt_idx] as Dictionary).get("speed_mod", 0.0)) * 0.80
	var rt_idx: int = clampi(int(proj.get("rd_route", 1)), 0, RD_ROUTES.size() - 1)
	var rt_spd: float = float((RD_ROUTES[rt_idx] as Dictionary).get("speed_mod", 0.0)) * 0.80
	var pace_idx: int = clampi(int(proj.get("work_pace", 1)), 0, RD_WORK_PACES.size() - 1)
	var pace_spd: float = float((RD_WORK_PACES[pace_idx] as Dictionary).get("speed_mod", 0.0)) * 0.80
	var plat_b: Dictionary = tech_platform_bonuses(state, kind)
	var plat_spd: float = float(plat_b.get("rd_speed_bonus", 0.0)) * 0.80
	var tech_req: int = category_tech_req(cat)
	var req_spd_pen: float = -clampf(float(tech_req - int(round(eff_spd_tech))) * 0.008, 0.0, 0.24) if eff_spd_tech < float(tech_req) else 0.0
	var cto_spd: float = float(TalentSim.executive_bonus_summary(state).get("rd_speed_bonus", 0.0)) + IndustrySim.wonder_rd_speed_bonus(state)
	var raw_spd: float = clampf(
		0.44 + (eff_spd_tech / 210.0) + minf(0.24, float(maxi(0, lab_count - 1)) * 0.08) + EstateSim.total_rd_bonus(state) * 0.55 + minf(0.14, partner_rd * 0.60) + role_spd + spec_spd + leg_spd + cto_spd + bt_spd + rt_spd + pace_spd + plat_spd + req_spd_pen,
		0.42, 1.55 + cto_spd
	)
	var prio_mult: float = 1.0
	# proj_count < 0 时取当前在研数；工期预估预览“即将立项”的项目时传入立项后的数量，优先级系数才与月结一致
	if (proj_count if proj_count >= 0 else state.active_projects.size()) >= 2:
		prio_mult = 1.20 if bool(proj.get("is_priority", false)) else 0.85
	var cliff_spd_mult: float = 1.20 if (bool(proj.get("cliff_pivot", false)) or not _find_active_cliff_pivot(state, cat_id).is_empty()) else 1.0
	var speed_mult: float = clampf(raw_spd * prio_mult * cliff_spd_mult, 0.38, 1.75 * cliff_spd_mult)
	var mand_rd_spd: float = float(V38StrategySim.mandate_modifiers(state).get("rd_speed_mult", 1.0))
	var edge_spd: float = 1.12 if (state != null and bool(state.story_flags.get("v38_edge_boost", false)) and (cat_id in [5, 6, 20])) else 1.0
	return maxf(0.35, (speed_mult / share_div) * mand_rd_spd * edge_spd)


static func estimate_project_monthly_step(state: GameState, data: DataLoader, proj: Dictionary, count_extra: int = 0) -> Dictionary:
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var lab_count: int = int(lab_info.get("count", 0))
	if lab_count <= 0:
		return {"step_pct": 0.0, "months_left": 99}
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var partner_rd: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "lab")) * 0.08)
	# count_extra：预览“即将立项”的新项目时传 1，把立项后的并行分摊与非优先级减速都算进去（同 settle_monthly_research），
	# 否则已有项目在跑时预估工期会明显偏短
	var proj_cnt: int = maxi(1, state.active_projects.size() + maxi(0, count_extra))
	var share_div: float = 1.0 + float(maxi(0, proj_cnt - 1)) * 0.40
	var monthly_gain: float = _calc_project_monthly_gain(state, data, proj, avg_tech, lab_count, partner_rd, share_div, proj_cnt)
	var total_m: float = maxf(4.0, float(proj.get("total_months", 7)))
	var step_pct: float = (monthly_gain / total_m) * 100.0
	var rem_pct: float = maxf(0.0, 100.0 - float(proj.get("progress", 0.0)))
	var base_step := step_pct
	var boost_months := ExecMeeting.research_months(state, proj)
	if boost_months > 0:
		step_pct *= 1.0 + ExecMeeting.RD_BOOST
	var months_left: int = maxi(1, int(ceil(rem_pct / maxf(1.0, step_pct))))
	if boost_months > 0 and months_left > boost_months:
		months_left = boost_months + ceili((rem_pct - step_pct * boost_months) / maxf(1.0, base_step))
	return {"step_pct": step_pct, "months_left": months_left}


const SAAS_ELIGIBLE_CATS: Array[int] = [0, 1, 2, 3, 6, 17, 19]

const CROSS_CAT_REUSE_RULES: Array = [
	{"from": [0, 1], "to": [19], "init_prog": 10, "bug_cut": 3, "cost_disc": 0.08, "q_bonus": 0, "hw_disc": 0.0, "hype": 0},
	{"from": [3, 5], "to": [17], "init_prog": 10, "bug_cut": 3, "cost_disc": 0.08, "q_bonus": 0, "hw_disc": 0.0, "hype": 0},
	{"from": [11, 7], "to": [15, 9], "init_prog": 10, "bug_cut": 0, "cost_disc": 0.0, "q_bonus": 0, "hw_disc": 0.04, "hype": 0},
	{"from": [9, 16], "to": [20], "both_from": true, "init_prog": 10, "init_prog_both": 18, "bug_cut": 0, "cost_disc": 0.0, "q_bonus": 0, "q_bonus_both": 2, "hw_disc": 0.0, "hype": 0},
	{"from": [10, 12], "to": [18], "init_prog": 10, "bug_cut": 0, "cost_disc": 0.08, "q_bonus": 0, "hw_disc": 0.0, "hype": 0},
	{"from": [17], "to": [18, 19], "init_prog": 10, "bug_cut": 0, "cost_disc": 0.0, "q_bonus": 0, "hw_disc": 0.0, "hype": 10},
	{"from": [2, 4], "to": [9, 6], "init_prog": 8, "bug_cut": 0, "cost_disc": 0.0, "q_bonus": 1, "hw_disc": 0.0, "hype": 0},
	{"from": [6, 19], "to": [20], "init_prog": 12, "bug_cut": 4, "cost_disc": 0.0, "q_bonus": 0, "hw_disc": 0.0, "hype": 0},
]


static func is_saas_eligible(state: GameState, cat_id: int) -> bool:
	if state == null or not SAAS_ELIGIBLE_CATS.has(cat_id):
		return false
	return state.year >= 2013 or state.rd_tech_platforms.has("saas_engine") or state.rd_tech_platforms.has("cloud_arch")


static func full_stack_domestic(state: GameState) -> bool:
	if state == null:
		return false
	if not (state.rd_tech_platforms.has("domestic_silicon") and state.rd_tech_platforms.has("ai_foundation")):
		return false
	if not state.strategic_vc.is_empty() or state.vc_rounds_done > 0:
		return false
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if int(od.get("category_id", -1)) == 16 and not bool(od.get("obsolete", false)) and int(od.get("weighted_score", 0)) >= 80:
			return true
	return false


static func active_saas_count(state: GameState) -> int:
	if state == null:
		return 0
	var cnt: int = 0
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if String(od.get("business_model", "buyout")) == "saas" and not bool(od.get("obsolete", false)):
			cnt += 1
	return cnt


static func total_saas_subs(state: GameState) -> int:
	if state == null:
		return 0
	var tot: float = 0.0
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if String(od.get("business_model", "buyout")) != "saas":
			continue
		tot += float(od.get("saas_paying_subs", 0.0))
		for c_v in (od.get("saas_cohorts", []) as Array):
			tot += float((c_v as Dictionary).get("subs", 0.0))
	return int(round(tot))


static func saas_mrr_share_12m(state: GameState) -> float:
	if state == null:
		return 0.0
	var mrr_tot: float = 0.0
	var sw_tot: float = 0.0
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if String(od.get("kind", "software")) != "software":
			continue
		sw_tot += float(maxi(0, int(od.get("total_revenue", 0))))
		mrr_tot += float(maxi(0, int(od.get("saas_mrr_last", 0)))) * 12.0
	return clampf(mrr_tot / maxf(1.0, sw_tot), 0.0, 1.0)


static func saas_24m_npv_ratio(has_saas_engine: bool = false, bug_risk: int = 4, stale_months: int = 0, has_net_protocol: bool = false) -> float:
	# v3.7 §6.1 单订户闭式 24 月 NPV 校验（月贴现 0.9%，2013+ 软件买断盗版 10% [net_protocol 5%]，
	# 首年云包 0.55P 扣 12% 带宽，第 13..24 月净 MRR 0.050P 按流失率 h 衰减）
	var disc_r: float = 0.009
	var piracy: float = 0.05 if has_net_protocol else 0.10
	var buyout_npv: float = (1.0 - piracy) * 0.87
	var h: float = 0.055 if has_saas_engine else 0.070
	if bug_risk > 12:
		h = 0.20
	if stale_months > 18:
		h = minf(0.35, h + 0.04)
	var saas_npv: float = 0.55 * (1.0 - 0.12)
	var surv: float = 1.0
	for m in range(12, 24):
		var df: float = 1.0 / pow(1.0 + disc_r, float(m))
		saas_npv += surv * 0.050 * df
		surv *= (1.0 - h)
	return snappedf(saas_npv / maxf(0.001, buyout_npv), 0.001)


static func category_era_gen(cat_id: int, year: int) -> int:
	# 单源复用 category_era_benchmark 年代断点，返回 0..3 代际编号
	match cat_id:
		0:
			return 0 if year < 1995 else (1 if year < 2008 else (2 if year < 2021 else 3))
		1:
			return 0 if year < 1998 else (1 if year < 2012 else 2)
		2:
			return 0 if year < 2001 else (1 if year < 2012 else 2)
		3:
			return 0 if year < 2002 else (1 if year < 2015 else 2)
		4:
			return 0 if year < 2004 else (1 if year < 2013 else 2)
		5:
			return 0 if year < 2008 else 1
		6:
			return 0 if year < 2015 else 1
		7, 8, 13:
			return 0 if year < 2002 else (1 if year < 2014 else 2)
		9:
			return 0 if year < 2000 else (1 if year < 2018 else 2)
		10, 12:
			return 0 if year < 2002 else (1 if year < 2016 else 2)
		11:
			return 0 if year < 1996 else 1
		15:
			return 0 if year < 2005 else 1
		16:
			return 0 if year < 2008 else (1 if year < 2019 else 2)
		17:
			return 0 if year < 2012 else 1
		18:
			return 0 if year < 2019 else 1
		19:
			return 0 if year < 2018 else 1
		20:
			return 0 if year < 2024 else 1
	return 0


static func cross_category_reuse_preview(state: GameState, target_cat_id: int) -> Dictionary:
	# 8 条跨品类组件复用反哺链（前序赛道有品质 >=75 自研品，单项目硬封顶：起步 <=+18%、隐患 <=-4%、费用 <=-8%）
	if state == null:
		return {"init_prog": 0, "bug_cut": 0, "cost_disc": 0.0, "q_bonus": 0, "hw_disc": 0.0, "hype": 0}
	var qualified: Dictionary = {}
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if not bool(od.get("acquired_from_rival", false)) and int(od.get("weighted_score", 0)) >= 75:
			qualified[int(od.get("category_id", -1))] = true
	for ck in state.category_markets.keys():
		var cm: Dictionary = state.category_markets[ck] as Dictionary
		if int(cm.get("prev_best_q", 0)) >= 75:
			qualified[int(ck)] = true
	var init_p: int = 0
	var bug_c: int = 0
	var cost_d: float = 0.0
	var qb: int = 0
	var hwd: float = 0.0
	var hp: int = 0
	for r_v in CROSS_CAT_REUSE_RULES:
		var r: Dictionary = r_v as Dictionary
		if not (r["to"] as Array).has(target_cat_id):
			continue
		var hits: int = 0
		for fc in (r["from"] as Array):
			if qualified.has(int(fc)):
				hits += 1
		if hits <= 0:
			continue
		if bool(r.get("both_from", false)) and hits >= (r["from"] as Array).size():
			init_p += int(r.get("init_prog_both", r["init_prog"]))
			qb += int(r.get("q_bonus_both", r["q_bonus"]))
		else:
			init_p += int(r["init_prog"])
			qb += int(r["q_bonus"])
		bug_c += int(r["bug_cut"])
		cost_d += float(r["cost_disc"])
		hwd += float(r["hw_disc"])
		hp += int(r["hype"])
	return {
		"init_prog": mini(18, init_p),
		"bug_cut": mini(4, bug_c),
		"cost_disc": minf(0.08, cost_d),
		"q_bonus": mini(2, qb),
		"hw_disc": minf(0.04, hwd),
		"hype": mini(10, hp),
	}


static func category_era_benchmark(cat_id: int, year: int) -> String:
	match cat_id:
		0:
			return "早期字符排版与点阵字库时代" if year < 1995 else ("图形视窗 WYSIWYG 办公套件浪潮" if year < 2008 else ("跨端文档协同与政企信创适配" if year < 2021 else "AI 辅助写作与云端智能办公底座"))
		1:
			return "电算化单机总账替代手工记账" if year < 1998 else ("集团级财务与 ERP 产供销一体" if year < 2012 else "云端 SaaS 财税与智能业财融合")
		2:
			return "中文单机 RPG 与策略黄金启蒙" if year < 2001 else ("宽带 3D 网络游戏与点卡大潮" if year < 2012 else "跨端精品手游与 3A 引擎自研")
		3:
			return "单机系统优化与杀毒防护刚需" if year < 2002 else ("全网联防杀毒与极速装机工具" if year < 2015 else "零信任云安全与全栈开发者工具链")
		4:
			return "光盘百科与互动语音教学兴起" if year < 2004 else ("宽带互动音视频与远程教学套件" if year < 2013 else "高清流媒体、在线慕课与数字内容引擎")
		5:
			return "工控实时监控与国产操作系统探索" if year < 2008 else "工业互联网 PLC 与自主可控信创内核"
		6:
			return "专家知识库与中文语音识别探索" if year < 2015 else "深度学习视觉质检与企业级 AI Agent"
		7, 8, 13:
			return "商用针打、软驱与磁存储普及潮" if year < 2002 else ("光驱、液晶与企业级高速存储阵列" if year < 2014 else "PCIe NVMe 固态阵列与智算中心外设")
		9:
			return "SVGA 2D 加速与多媒体视频解压" if year < 2000 else ("3D 硬件渲染与游戏显卡竞赛" if year < 2018 else "光线追踪与国产通用 GPU 算力卡")
		10, 12:
			return "拨号 Modem 与局域网声网卡普及" if year < 2002 else ("千兆宽带 VPN 网关与企业级无线" if year < 2016 else "高速光互联与 5G 边缘通信模组")
		11:
			return "汉字系统硬件加速与报社激光照排黄金期" if year < 1996 else "专业出版排版与特种行业嵌入式字库卡"
		15:
			return "386/586 兼容机主板与国产整机崛起" if year < 2005 else "双路数据中心高密服务器与国产信创主板"
		16:
			return "x86 兼容架构探索与商用微处理器" if year < 2008 else ("多核自主指令集 CPU 与国产替代攻坚" if year < 2019 else "先进制程自主处理器与端云异构算力芯")
		17:
			return "门户网站、即时通讯与宽带搜索爆发" if year < 2012 else "超级 App 协同生态与实时音视频平台"
		18:
			return "3G/4G 触控智能手机全民换机潮" if year < 2019 else "5G 折叠屏旗舰与端侧 AI 智能终端"
		19:
			return "虚拟化私有云与分布式大数据起步" if year < 2018 else "云原生容器、湖仓一体与国产信创云底座"
		20:
			return "千亿参数大模型训练与国产万卡智算集群" if year < 2024 else "多模态通用智能体与具身智能算力平台"
	return "中关村核心软硬件自主创新赛道"


# 按真实历史年代门槛分档的自研产品默认命名（[解锁年份, 名称]，杜绝 2008 折叠屏 / 2012 5G与光追 / 2020 具身大脑等穿越命名）
const CATEGORY_NAME_PRESETS: Dictionary = {
	0: [[1984, "文星汉字排版"], [1996, "鸿文办公套件"], [2016, "海淀云文档"]],
	1: [[1984, "金算盘财务"], [1998, "通达集团 ERP"], [2016, "智汇云财税"]],
	2: [[1986, "中州剑侠"], [2001, "星海江湖网游"], [2013, "长安幻想手游"], [2022, "星穹 3A 大作"]],
	3: [[1985, "神盾工具箱"], [1999, "海淀安全卫士"], [2016, "极速云防引擎"]],
	4: [[1990, "启迪多媒体"], [2004, "博闻远程课堂"], [2014, "视界在线慕课台"]],
	5: [[1988, "昆仑实时内核"], [2006, "天工工控 OS"], [2019, "星核信创系统"]],
	6: [[1994, "灵犀专家系统"], [2015, "智瞳视觉引擎"], [2023, "星枢智能体"]],
	7: [[1984, "飞鸿商用针打"], [1995, "飞鸿激光外设"], [2015, "极光智显终端"]],
	8: [[1985, "天马高速软驱"], [1995, "金盾便携磁碟"]],
	9: [[1986, "凌云图形加速卡"], [1998, "赤霄 3D 显卡"], [2018, "苍穹光追卡"]],
	10: [[1988, "千里声网通"], [2003, "鲲鹏千兆网关"], [2019, "极速光联卡"]],
	11: [[1986, "龙文高速汉卡"], [1989, "华章激光排版卡"], [1993, "紫光字库卡"]],
	12: [[1990, "疾风调制解调器"], [1999, "飞翼宽带猫"]],
	13: [[1992, "曜石倍速光驱"], [2011, "星驰高速固态盘"], [2016, "极光 NVMe 盘"]],
	15: [[1992, "泰山兼容主板"], [2004, "麒麟工作站主板"], [2016, "磐石双路服务器"]],
	16: [[1994, "龙跃微处理器"], [2006, "天枢多核 CPU"], [2020, "星河智算芯"]],
	17: [[2000, "飞鸽即时通"], [2005, "中关村门户网"], [2014, "星云协同平台"]],
	18: [[2008, "星曜触控手机"], [2014, "极光 4G 旗舰"], [2019, "凌霄 5G 折叠旗舰"]],
	19: [[2013, "天枢分布式云"], [2017, "星河容器底座"], [2021, "海淀信创云"]],
	20: [[2020, "昆仑智算加速卡"], [2023, "启明星大模型"], [2025, "灵犀具身大脑"]],
}


static func suggest_product_name(state: GameState, cat: Dictionary, next_ver: int) -> String:
	var cid: int = int(cat.get("id", 0))
	var presets: Array = CATEGORY_NAME_PRESETS.get(cid, [])
	if not presets.is_empty():
		var chosen: String = String((presets[0] as Array)[1])
		for entry in presets:
			var pair: Array = entry as Array
			if state.year >= int(pair[0]):
				chosen = String(pair[1])
		return "%s %d.0" % [chosen, next_ver]
	var short_co: String = state.company_name.left(2)
	var short_cat: String = String(cat.get("name", "自研产品")).split("/")[0].split("(")[0].strip_edges().left(4)
	return "%s%s %d.0" % [short_co, short_cat, next_ver]


static func category_tech_req(cat: Dictionary) -> int:
	# 还原 DOS GAME.RSC 品类难度系数 coeff (1.4..9.2) 对应的建议主程技术门槛 (18..86)
	var coeff: float = float(cat.get("coeff", 2.0))
	return clampi(int(round(coeff * 10.5)), 18, 86)


static func estimate_project_cost(state: GameState, data: DataLoader, category_id: int, budget_tier: int = 1, rd_route: int = 1) -> int:
	var cat: Dictionary = data.categories_by_id.get(category_id, {})
	if cat.is_empty():
		return 20000
	var pred: Dictionary = predecessor_preview(state, category_id)
	var next_ver: int = int(pred.get("next_version", 1))
	var base_dev_cost: int = int(cat.get("dev_cost", 20000))
	var ver_mult: float = 1.0 + float(next_ver - 1) * 0.28
	var perk_rd: Dictionary = state.founder_talent()
	var v1_disc: float = float(perk_rd.get("rd_v1_cost_disc", 0.0)) if next_ver == 1 else 0.0
	var bt: Dictionary = BUDGET_TIERS[clampi(budget_tier, 0, BUDGET_TIERS.size() - 1)]
	var b_mult: float = float(bt.get("cost_mult", 1.0))
	var rt: Dictionary = RD_ROUTES[clampi(rd_route, 0, RD_ROUTES.size() - 1)]
	var r_mult: float = float(rt.get("cost_mult", 1.0))
	# 立项成本随年代研发通胀曲线增长（1984=1.0x -> 2000=6.2x -> 2015=20.5x -> 2026=29.0x），与真实科研投入及市场规模对齐
	var era_rd_mult: float = EstateSim.era_rd_cost_mult(state.year)
	var raw_dev: float = float(base_dev_cost) * ver_mult * era_rd_mult * (1.0 - v1_disc) * b_mult * r_mult
	if state != null and bool(state.story_flags.get("v38_oss_boost", false)) and String(cat.get("kind", "software")) == "software":
		raw_dev *= 0.92
	var step_dev: float = 50000.0 if raw_dev >= 1000000.0 else (10000.0 if raw_dev >= 200000.0 else 500.0)
	return maxi(6000, int(round(raw_dev / step_dev)) * int(step_dev))


static func suggest_upgrade_name(old_name: String, next_ver: int) -> String:
	var clean: String = old_name.strip_edges()
	var parts: PackedStringArray = clean.split(" ")
	if parts.size() >= 2 and (parts[parts.size() - 1].ends_with(".0") or parts[parts.size() - 1].begins_with("V")):
		parts.resize(parts.size() - 1)
		return "%s %d.0" % [" ".join(parts), next_ver]
	return "%s %d.0" % [clean, next_ver]


static func available_categories(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	for c in data.categories:
		if int(c.get("unlock_month", 0)) <= state.turn_index:
			out.append(c)
	return out


# 品类生命周期（现实科技史）：成长 → 巅峰 → 退潮 → 退市。
# peak_month = 需求开始下滑的月份；sunset_month = 正式退市月份（需求钉在余温档，禁止新立项）。
# 无 sunset_month 的品类视为长青赛道（软件类转型不死）。
static func category_lifecycle(state: GameState, cat: Dictionary) -> Dictionary:
	var sunset_m: int = int(cat.get("sunset_month", -1))
	if sunset_m < 0:
		return {"phase": "alive", "mult": 1.0, "months_left": -1, "peak_month": -1, "sunset_month": -1, "note": ""}
	var peak_m: int = int(cat.get("peak_month", sunset_m - 24))
	var note: String = String(cat.get("sunset_note", ""))
	var evolves: bool = bool(cat.get("evolves_at_sunset", false))
	var t: int = state.turn_index if state != null else 0
	if t >= sunset_m:
		if evolves:
			return {"phase": "alive", "mult": 1.0, "reborn": true, "months_left": -1, "peak_month": peak_m, "sunset_month": sunset_m, "note": note}
		return {"phase": "sunset", "mult": 0.25, "months_left": 0, "peak_month": peak_m, "sunset_month": sunset_m, "note": note}
	if t >= peak_m:
		var span: int = maxi(1, sunset_m - peak_m)
		var prog: float = clampf(float(t - peak_m) / float(span), 0.0, 1.0)
		var floor_m: float = 0.72 if evolves else 0.25
		# 线性滑落到余温档 ×0.25（汉卡 1994 峰值 → 1995 腰斩 → 1996 清仓）；代际重生硬件温和换代后恢复 ×1.0
		return {"phase": "decline", "mult": lerpf(1.0, floor_m, prog), "evolves": evolves, "months_left": sunset_m - t, "peak_month": peak_m, "sunset_month": sunset_m, "note": note}
	return {"phase": "alive", "mult": 1.0, "months_left": sunset_m - t, "peak_month": peak_m, "sunset_month": sunset_m, "note": note}


static func is_own_product_sunset(state: GameState, cat: Dictionary, op: Dictionary) -> bool:
	var lc: Dictionary = category_lifecycle(state, cat)
	if String(lc.get("phase", "alive")) == "sunset":
		return true
	if bool(lc.get("reborn", false)):
		var reborn_year: int = 1984 + int(cat.get("sunset_month", 0)) / 12
		return int(op.get("launch_year", state.year if state != null else reborn_year)) < reborn_year
	return false


# 可立项赛道 = 已解锁且未退市。available_categories 保持「已解锁」语义（科技树计数/历史完整性），
# 退市品类从立项卡槽移除，但仍在 available_categories 中可见（用于图鉴与存量产品展示）。
static func rd_open_categories(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	for c in available_categories(state, data):
		if String(category_lifecycle(state, c).get("phase", "alive")) != "sunset":
			out.append(c)
	return out


static func retired_categories(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	for c in available_categories(state, data):
		if String(category_lifecycle(state, c).get("phase", "alive")) == "sunset":
			out.append(c)
	return out


# 自研产品年代化基准寿命（按上市年冻结，旧档按 current_year - age_months/12 回推）
# 温和梯度：硬件 60 -> 56 -> 52 -> 48；软件 66 -> 63 -> 60 -> 56，兼顾年代加速与后期双线现金流衔接
static func product_base_life(prod: Dictionary, current_year: int = 1984) -> int:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var launch_y: int = int(prod.get("launch_year", 0))
	if launch_y <= 0:
		launch_y = maxi(1984, current_year - int(prod.get("age_months", 0)) / 12)
	if launch_y <= 1993:
		return 60 if is_hw else 66
	if launch_y <= 2003:
		return 56 if is_hw else 63
	if launch_y <= 2013:
		return 52 if is_hw else 60
	return 48 if is_hw else 56


static func product_max_life(prod: Dictionary, current_year: int = 1984) -> int:
	return product_base_life(prod, current_year) + int(prod.get("focus_extra_life", 0)) + clampi(int(prod.get("sp_life_bonus", 0)), 0, 12)


static func product_obsolete_age(max_life: int) -> int:
	return maxi(max_life - 12, int(round(float(max_life) * 0.80)))


static func _iteration_complexity(ver: int) -> float:
	# 首代和首次升级维持原难度。后续每代兼容旧功能的工程量递增，到 V9 趋稳。
	return clampf(float(ver - 2) / 7.0, 0.0, 1.0)


static func _foundation_iteration_relief(state: GameState) -> float:
	if state == null:
		return 0.0
	var plat_r: float = minf(7.5, float(state.rd_tech_platforms.size()) * 0.60)
	var lab_r: float = float(EstateSim.facility_level(state, "lab")) * 0.90
	var cto_r: float = 1.8 if int(state.executives.get("cto", -1)) >= 0 else 0.0
	var wonder_r: float = 2.0 if float(IndustrySim.wonder_rd_quality_bonus(state)) > 0.0 else 0.0
	return clampf(plat_r + lab_r + cto_r + wonder_r, 0.0, 14.0)


static func iteration_quality_floor(prev_best_q: int, ver: int = 2, foundation_relief: float = 0.0) -> int:
	# 早期招牌作品的历史最高分不能给所有后续版本永久保送精品；但真实攻关底层平台与实验室底座可缓释技术债滑坡。
	var eff_drop: float = maxf(4.0, 18.0 - clampf(foundation_relief, 0.0, 14.0) * 0.75)
	return maxi(40, mini(prev_best_q - 6, 88) - roundi(eff_drop * _iteration_complexity(ver)))


static func focus_trait_threshold(ver: int) -> int:
	return 5 if ver <= 2 else (6 if ver <= 4 else 7)


static func effective_focus_benchmarks(cat_d: Dictionary, version: int = 1, budget: int = -1) -> Array:
	var dims: Array = cat_d.get("dims", []) as Array
	var w: Array[int] = [
		clampi(int((dims[0] as Dictionary).get("weight", 4)) if dims.size() > 0 else 4, 1, 8),
		clampi(int((dims[1] as Dictionary).get("weight", 3)) if dims.size() > 1 else 3, 1, 8),
		clampi(int((dims[2] as Dictionary).get("weight", 3)) if dims.size() > 2 else 3, 1, 8),
	]
	var eff_budget: int = budget if budget > 0 else focus_budget_for_version(version)
	var lift: int = int(floor(float(maxi(0, eff_budget - 10)) * 0.75))
	if lift <= 0:
		return [w[0], w[1], w[2]]
	var orig_sum: int = maxi(1, w[0] + w[1] + w[2])
	var target_sum: int = mini(24, orig_sum + lift)
	var scale: float = float(target_sum) / float(orig_sum)
	var out: Array[int] = [0, 0, 0]
	var rems: Array[float] = [0.0, 0.0, 0.0]
	var cur_sum: int = 0
	for i in range(3):
		var exact_v: float = float(w[i]) * scale
		var fl: int = clampi(int(floor(exact_v)), 1, 8)
		out[i] = fl
		rems[i] = exact_v - float(fl)
		cur_sum += fl
	while cur_sum < target_sum:
		var best_i: int = -1
		var best_rem: float = -9999.0
		for i in range(3):
			if out[i] >= 8:
				continue
			if best_i < 0 or rems[i] > best_rem + 0.0001 or (absf(rems[i] - best_rem) <= 0.0001 and w[i] > w[best_i]):
				best_i = i
				best_rem = rems[i]
		if best_i < 0:
			break
		out[best_i] += 1
		rems[best_i] -= 1.0
		cur_sum += 1
	return [out[0], out[1], out[2]]


static func focus_trait_bonuses(focus_alloc: Array, ver: int = 1, cat_d: Dictionary = {}, state: GameState = null, budget_override: int = -1) -> Dictionary:
	var th: int = focus_trait_threshold(ver)
	var eff_budget: int = budget_override if budget_override > 0 else focus_budget_for_version(ver)
	var w_eff: Array = effective_focus_benchmarks(cat_d, ver, eff_budget)
	var d_th: int = 0
	if ver >= 3 and state != null:
		var eb_t: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
		d_th = int(eb_t.get("trait_th_delta", 0))
		if d_th == 0:
			var doc_v: Variant = state.get("doctrine")
			if doc_v != null and String(doc_v) == "tech":
				d_th = -1
		d_th = clampi(d_th, -1, 0)
	var f0_v: int = int(focus_alloc[0]) if focus_alloc.size() > 0 else 4
	var f1_v: int = int(focus_alloc[1]) if focus_alloc.size() > 1 else 3
	var f2_v: int = int(focus_alloc[2]) if focus_alloc.size() > 2 else 3
	var over_req: int = maxi(1, 2 + d_th)
	var base_th: int = maxi(4, th + d_th)
	var req0: int = maxi(base_th, int(w_eff[0]) + over_req)
	var req1: int = maxi(base_th, int(w_eff[1]) + over_req)
	var req2: int = maxi(base_th, int(w_eff[2]) + over_req)
	var d0: int = maxi(0, f0_v - (req0 - 1)) if f0_v >= req0 else 0
	var d1: int = maxi(0, f1_v - (req1 - 1)) if f1_v >= req1 else 0
	var d2: int = maxi(0, f2_v - (req2 - 1)) if f2_v >= req2 else 0
	var hype_b: float = clampf(float(d0) * 0.055, 0.0, 0.18) if f0_v >= req0 else 0.0
	var perf_m: float = 1.0 + (clampf(float(d1) * 0.04, 0.0, 0.14) if f1_v >= req1 else 0.0)
	var life_b: int = mini(14, d2 * 4) if f2_v >= req2 else 0
	var trait_cnt: int = (1 if f0_v >= req0 else 0) + (1 if f1_v >= req1 else 0) + (1 if f2_v >= req2 else 0)
	var axis_th: Array = [req0, req1, req2]
	return {
		"threshold": base_th,
		"axis_thresholds": axis_th,
		"benchmarks": w_eff,
		"trait_count": trait_cnt,
		"hype_months": 3 if f0_v >= req0 else 0,
		"hype_boost": hype_b,
		"perf_price_mult": perf_m,
		"extra_life": life_b,
		"trait_text": format_focus_traits(f0_v, f1_v, f2_v, hype_b, perf_m, life_b, base_th, axis_th),
	}


const ITERATION_ALIGN_OFFSET: float = 11.0
const EXCEPTIONAL_SCORE := 96


static func product_grade(score: int) -> String:
	return "S级精品" if score >= EXCEPTIONAL_SCORE else ("A级力作" if score >= 78 else ("B级良品" if score >= 65 else "C级初版"))


static func expected_base_q(team_raw: float, ver: int, prev_best_q: int = 0, route_budget_mod: float = 0.0, cliff_inherit: bool = false, execution: float = 0.0, specialist: bool = false, foundation_relief: float = 0.0) -> float:
	# 先算班底与技术传承，避免高预算被算入前代实力或在封顶时失效。
	var base_q := team_raw - route_budget_mod
	if (ver >= 2 or cliff_inherit) and prev_best_q > 0:
		var step_bonus: float = 2.0 if (ver < 2 and cliff_inherit) else clampf(4.0 - 0.5 * float(ver - 1), 0.5, 3.5)
		var prev_base_q: float = float(prev_best_q) - ITERATION_ALIGN_OFFSET
		if base_q < prev_base_q - 12.0:
			base_q = lerpf(base_q, prev_base_q, 0.5)
		else:
			base_q = clampf(prev_base_q, base_q, base_q + 7.5) + step_bonus
	# 对齐三维另有约 11 分。高端团队的常驻加成逐渐收敛，给项目本身留出提分空间。
	var excess := maxf(0.0, base_q - 76.0)
	var team := minf(base_q, 76.0) + 4.0 * excess / (4.0 + excess)
	var planned := team + maxf(0.0, route_budget_mod) + maxf(0.0, execution)
	var quality := minf(planned, 76.0) + maxf(0.0, planned - 76.0) * 0.44
	# 成熟产品依赖品类专长、底层技术平台/实验室底座、预算与执行打磨对冲架构复杂度，让长线投入的自研旗舰仍能冲击 A+/S 级。
	var relief := (4.0 if specialist else 0.0) + maxf(0.0, route_budget_mod - 5.0) + maxf(0.0, execution - 7.0) + clampf(foundation_relief, 0.0, 14.0)
	var complexity_cost := maxf(0.0, 19.0 - relief) * _iteration_complexity(ver)
	return quality + minf(0.0, route_budget_mod) + minf(0.0, execution) - complexity_cost


static func focus_budget_for_version(ver: int) -> int:
	return clampi(10 + maxi(0, ver - 1) * 2, 10, 18)


static func normalize_focus_alloc(focus_alloc: Array, budget: int = 10) -> Array:
	var target: int = clampi(budget, 3, 24)
	var out: Array = [
		clampi(int(focus_alloc[0]) if focus_alloc.size() > 0 else 4, 1, 8),
		clampi(int(focus_alloc[1]) if focus_alloc.size() > 1 else 3, 1, 8),
		clampi(int(focus_alloc[2]) if focus_alloc.size() > 2 else 3, 1, 8),
	]
	var total: int = int(out[0]) + int(out[1]) + int(out[2])
	while total < target:
		var pick: int = -1
		for i in range(3):
			if int(out[i]) < 8 and (pick < 0 or int(out[i]) < int(out[pick])):
				pick = i
		if pick < 0:
			break
		out[pick] = int(out[pick]) + 1
		total += 1
	while total > target:
		var pick: int = -1
		for i in range(2, -1, -1):
			if int(out[i]) > 1 and (pick < 0 or int(out[i]) > int(out[pick])):
				pick = i
		if pick < 0:
			break
		out[pick] = int(out[pick]) - 1
		total -= 1
	return out


static func recommended_focus_for_category(cat: Dictionary, budget: int = 10, ver: int = -1) -> Array:
	var dims: Array = cat.get("dims", []) as Array
	var w_orig: Array[int] = [
		clampi(int((dims[0] as Dictionary).get("weight", 4)) if dims.size() > 0 else 4, 1, 8),
		clampi(int((dims[1] as Dictionary).get("weight", 3)) if dims.size() > 1 else 3, 1, 8),
		clampi(int((dims[2] as Dictionary).get("weight", 3)) if dims.size() > 2 else 3, 1, 8),
	]
	var target: int = clampi(budget, 3, 24)
	var eff_ver: int = ver if ver > 0 else clampi(1 + maxi(0, (target - 10) / 2), 1, 5)
	var w_eff: Array = effective_focus_benchmarks(cat, eff_ver, target)
	var out: Array = w_eff.duplicate()
	var th: int = focus_trait_threshold(eff_ver)
	var total: int = int(out[0]) + int(out[1]) + int(out[2])
	# 优先将有限超配集中投向一条可触发卖点特质的轴，达成「零缺口 + 1 特质」
	var rem_pts: int = maxi(0, target - total)
	if rem_pts > 0:
		var focus_axis: int = -1
		var best_w: int = -1
		for i in range(3):
			var req_i: int = maxi(th, int(w_eff[i]) + 2)
			var need_i: int = maxi(0, req_i - int(out[i]))
			if req_i <= 8 and need_i <= rem_pts:
				if focus_axis < 0 or w_orig[i] > best_w:
					focus_axis = i
					best_w = w_orig[i]
		if focus_axis >= 0:
			var add_v: int = mini(rem_pts, 8 - int(out[focus_axis]))
			out[focus_axis] = int(out[focus_axis]) + add_v
			total += add_v
	while total < target:
		var best_i: int = -1
		var best_score: float = -9999.0
		for i in range(3):
			if int(out[i]) >= 8:
				continue
			var sc: float = float(w_orig[i]) * 2.0 - float(int(out[i]) - int(w_eff[i])) * 2.5
			if best_i < 0 or sc > best_score + 0.001 or (absf(sc - best_score) <= 0.001 and w_orig[i] > w_orig[best_i]):
				best_i = i
				best_score = sc
		if best_i < 0:
			break
		out[best_i] = int(out[best_i]) + 1
		total += 1
	return normalize_focus_alloc(out, target)


static func adjust_focus_alloc(focus_alloc: Array, idx: int, delta_v: int, budget: int = 10) -> Array:
	var cur: Array = normalize_focus_alloc(focus_alloc, budget)
	if idx < 0 or idx > 2 or delta_v == 0:
		return cur
	var nxt: int = clampi(int(cur[idx]) + delta_v, 1, 8)
	if nxt == int(cur[idx]):
		return cur
	var other: int = (idx + 1) % 3
	if int(cur[other]) - delta_v < 1 or int(cur[other]) - delta_v > 8:
		other = (idx + 2) % 3
	if int(cur[other]) - delta_v < 1 or int(cur[other]) - delta_v > 8:
		return cur
	cur[idx] = nxt
	cur[other] = int(cur[other]) - delta_v
	return cur


static func focus_dim_align_bonus(f_player: int, w_market: int) -> float:
	if f_player < w_market:
		return 10.0 - float(w_market - f_player) * 3.0
	return 10.0 + minf(1.8, float(f_player - w_market) * 0.40)


static func focus_grade_label(dims: Array, focus_alloc: Array, ver: int = -1, state: GameState = null, budget_override: int = -1) -> String:
	var f_sum: int = 0
	for k in range(mini(3, focus_alloc.size())):
		f_sum += int(focus_alloc[k])
	var eff_budget: int = budget_override if budget_override > 0 else (focus_budget_for_version(ver) if ver > 0 else clampi(f_sum, 10, 18))
	var eff_ver: int = ver if ver > 0 else clampi(1 + maxi(0, (eff_budget - 10) / 2), 1, 5)
	var cat_stub: Dictionary = {"dims": dims}
	var w_eff: Array = effective_focus_benchmarks(cat_stub, eff_ver, eff_budget)
	var deficit: int = 0
	var surplus: int = 0
	for i in range(mini(3, dims.size())):
		var mw: int = int(w_eff[i]) if i < w_eff.size() else int((dims[i] as Dictionary).get("weight", 3))
		var fp: int = int(focus_alloc[i]) if i < focus_alloc.size() else 3
		deficit += maxi(0, mw - fp)
		surplus += maxi(0, fp - mw)
	var tb_g: Dictionary = focus_trait_bonuses(focus_alloc, eff_ver, cat_stub, state, eff_budget)
	var trait_cnt: int = int(tb_g.get("trait_count", 0))
	if deficit == 0:
		if trait_cnt >= 1:
			return "S+级·旗舰超标"
		return "S级·全面超标" if surplus >= 2 else "S级·完美契合"
	return "A级·精准切入" if deficit <= 1 else "B级·差异定位"


static func _find_active_cliff_pivot(state: GameState, successor_cat_id: int, include_consumed: bool = false) -> Dictionary:
	if state == null:
		return {}
	var cd_v: Variant = state.get("cliff_decisions")
	if not (cd_v is Dictionary):
		return {}
	var cd: Dictionary = cd_v as Dictionary
	var best_entry: Dictionary = {}
	var best_q: int = -1
	for k in cd.keys():
		var ev: Variant = cd[k]
		if not (ev is Dictionary):
			continue
		var entry: Dictionary = ev as Dictionary
		if int(entry.get("choice", 0)) != 1:
			continue
		if int(entry.get("successor_id", -1)) != successor_cat_id:
			continue
		if bool(entry.get("resolved", false)) or (not include_consumed and bool(entry.get("inherit_consumed", false))):
			continue
		var obq: int = int(entry.get("old_best_q", 0))
		if best_entry.is_empty() or obq > best_q:
			best_q = obq
			best_entry = entry
	return best_entry


# 版本号和换代退役都按品类结算。直接查询在研项目，读档、撤项、上市无需同步额外的锁。
static func active_project_for_category(state: GameState, category_id: int) -> Dictionary:
	for project in state.active_projects:
		if int(project.get("category_id", -1)) == category_id:
			return project
	return {}


static func project_lock_message(project: Dictionary) -> String:
	return "【%s】正在研发中，同一赛道需等项目上市或中止后才能再次立项。" % String(project.get("name", "已有项目"))


static func predecessor_preview(state: GameState, category_id: int) -> Dictionary:
	var cat_k: String = str(category_id)
	var next_ver: int = int(state.category_max_version.get(cat_k, 0)) + 1
	var prev_best_q: int = 0
	var prev_units: int = 0
	var prev_ids: Array = []
	var prev_names: Array = []

	var mkt_rec: Dictionary = state.category_markets.get(cat_k, {})
	if not mkt_rec.is_empty():
		prev_best_q = maxi(prev_best_q, int(mkt_rec.get("prev_best_q", 0)))
		prev_units = maxi(prev_units, int(mkt_rec.get("prev_units", 0)))

	var active_units_sum: int = 0
	var shipped_ver: int = int(state.category_max_version.get(cat_k, 0))
	for p in state.own_products:
		if int(p.get("category_id", -1)) == category_id:
			var pv_i: int = int(p.get("version", 1))
			next_ver = maxi(next_ver, pv_i + 1)
			if bool(p.get("acquired_from_rival", false)):
				# 买断品只保证版本号连续，不算「正式上市前代」：不得继承起步进度 / 换机潮 / 品质保底
				continue
			shipped_ver = maxi(shipped_ver, pv_i)
			prev_best_q = maxi(prev_best_q, int(p.get("weighted_score", 0)))
			active_units_sum += int(p.get("total_sold", 0))
			prev_ids.append(int(p.get("id", -1)))
			prev_names.append(String(p.get("name", "")))
	prev_units = maxi(prev_units, active_units_sum)

	# 只有正式上市的自研前代才提供起步进度和换机潮。
	var has_pred: bool = shipped_ver >= 1
	var cliff_entry: Dictionary = _find_active_cliff_pivot(state, category_id)
	var has_cliff: bool = not cliff_entry.is_empty()
	if has_cliff:
		var old_q_c: int = int(cliff_entry.get("old_best_q", 0))
		prev_best_q = maxi(prev_best_q, maxi(0, old_q_c - 8))
	var init_prog: float = (20.0 if next_ver >= 3 else 10.0) if has_pred else 0.0
	var f_rel_prev: float = _foundation_iteration_relief(state)
	var q_floor: int = iteration_quality_floor(prev_best_q, next_ver, f_rel_prev) if ((has_pred or has_cliff) and prev_best_q > 0) else 0
	var wave_months: int = 4 if (has_pred or has_cliff) else 0
	var wave_boost: float = clampf(0.16 + float(prev_units) / 4500.0, 0.16, 0.34) if has_pred else (0.20 if has_cliff else 0.0)
	if has_cliff:
		wave_boost = maxf(wave_boost, 0.20)
	var focus_budget: int = focus_budget_for_version(next_ver) if has_pred else (10 + int(state.founder_talent().get("rd_v1_extra_focus", 0)))
	var badge: String = "初代全新立项（V1.0）" if next_ver == 1 else "首次自研（V%d），买断品不提供代际加成" % next_ver
	if has_cliff and not has_pred:
		badge = "技术断崖跨品类继承：继承口碑 %d 分 · 研发 +20%% · 4月换机潮 +%d%%" % [prev_best_q, int(round(wave_boost * 100.0))]
	elif has_pred:
		var cut_txt: String = "工期75折" if next_ver == 2 else ("工期7折" if next_ver == 3 else ("工期8折" if next_ver <= 5 else "大版本重构周期"))
		if q_floor > 0:
			badge = "V%d 代际继承：%s · 起步 +%d%% · 保底 %d 分 · 4月换机潮 +%d%%" % [next_ver, cut_txt, int(init_prog), q_floor, int(round(wave_boost * 100.0))]
		else:
			badge = "V%d 代际迭代：%s · 起步 +%d%% · 4月换机潮 +%d%%" % [next_ver, cut_txt, int(init_prog), int(round(wave_boost * 100.0))]
		if has_cliff:
			badge += " · 断崖研发 +20%"
	var launch_bonus := ProductLegacy.awareness_bonus(state, category_id)
	if launch_bonus > 0:
		badge += " · 系列口碑带来上市知名度 +%d" % launch_bonus
	return {
		"category_id": category_id,
		"legacy_awareness": launch_bonus,
		"next_version": next_ver,
		"has_predecessor": has_pred,
		"cliff_pivot": has_cliff,
		"prev_best_q": prev_best_q,
		"prev_units": prev_units,
		"active_predecessor_ids": prev_ids,
		"active_predecessor_names": prev_names,
		"init_progress": init_prog,
		"quality_floor": q_floor,
		"wave_months": wave_months,
		"wave_boost": wave_boost,
		"focus_budget": focus_budget,
		"badge": badge,
	}


static func assign_project_lead(state: GameState, proj_id: int, talent_id: int) -> Dictionary:
	for proj in state.active_projects:
		if int(proj.get("id", -1)) != proj_id:
			continue
		if talent_id < 0:
			var auto_m: Dictionary = TalentSim.best_rd_lead(state, String(proj.get("kind", "software")))
			if auto_m.is_empty():
				proj["lead_talent_id"] = -1
				proj["lead_name"] = ""
				return {"ok": true, "msg": "已清空【%s】主程指派。" % String(proj.get("name", ""))}
			proj["lead_talent_id"] = int(auto_m.get("id", -1))
			proj["lead_name"] = String(auto_m.get("name", ""))
			return {"ok": true, "msg": "已自动委任 %s 出任【%s】项目主程！" % [String(proj["lead_name"]), String(proj.get("name", ""))]}
		for m in state.staff:
			if int(m.get("id", -1)) == talent_id:
				if String(m.get("room", "")) != "lab":
					return {"ok": false, "msg": "%s 当前不在【研发实验室】，无法担任项目主程。" % String(m.get("name", ""))}
				proj["lead_talent_id"] = talent_id
				proj["lead_name"] = String(m.get("name", ""))
				return {"ok": true, "msg": "已委任 %s（技术 %d）出任【%s】项目主程！" % [String(m.get("name", "")), int(m.get("tech_skill", 65)), String(proj.get("name", ""))], "project": proj}
		return {"ok": false, "msg": "未找到该在职员工。"}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func _resolve_project_lead(state: GameState, proj: Dictionary, kind: String) -> Dictionary:
	var lid: int = int(proj.get("lead_talent_id", -1))
	if lid >= 0:
		for m in state.staff:
			if int(m.get("id", -1)) == lid and String(m.get("room", "")) == "lab":
				return m
	var fallback: Dictionary = TalentSim.best_rd_lead(state, kind)
	if not fallback.is_empty():
		proj["lead_talent_id"] = int(fallback.get("id", -1))
		proj["lead_name"] = String(fallback.get("name", ""))
	return fallback


static func _record_category_heritage(state: GameState, category_id: int, score: int, units: int) -> void:
	var cat_k: String = str(category_id)
	if not state.category_markets.has(cat_k):
		state.category_markets[cat_k] = {"capacity": 10000, "base": 10000, "trend_pct": 2.0}
	var rec: Dictionary = state.category_markets[cat_k]
	rec["prev_best_q"] = maxi(int(rec.get("prev_best_q", 0)), score)
	rec["prev_units"] = maxi(int(rec.get("prev_units", 0)), units)


static func start_project(
	state: GameState,
	data: DataLoader,
	category_id: int,
	custom_name: String = "",
	focus_alloc: Array = [4, 3, 3],
	lead_talent_id: int = -1,
	retire_predecessor: bool = false,
	budget_tier: int = 1,
	rd_route: int = 1,
	business_model: String = "buyout"
) -> Dictionary:
	if not data.categories_by_id.has(category_id):
		return {"ok": false, "msg": "无效的软硬件品类。"}
	var cat: Dictionary = data.categories_by_id[category_id]
	if int(cat.get("unlock_month", 0)) > state.turn_index:
		return {"ok": false, "msg": "该品类尚未解锁（需第 %d 月）。" % int(cat.get("unlock_month", 0))}
	var lc_gate: Dictionary = category_lifecycle(state, cat)
	if String(lc_gate.get("phase", "alive")) == "sunset":
		var sm: int = int(lc_gate.get("sunset_month", 0))
		return {"ok": false, "msg": "【%s】赛道已于 %d 年退出市场——%s。请转向新赛道立项迭代产品。" % [String(cat.get("name", "")), 1984 + sm / 12, String(lc_gate.get("note", "技术已被替代"))]}
	var active := active_project_for_category(state, category_id)
	if not active.is_empty():
		return {"ok": false, "msg": project_lock_message(active)}
	var max_slots: int = EstateSim.max_rd_projects(state)
	if state.active_projects.size() >= max_slots:
		return {"ok": false, "msg": "当前研发中心并行槽位已满（%d/%d），请前往【地图】租建独立【研发中心】扩充实验室！" % [state.active_projects.size(), max_slots]}
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	if int(lab_info.get("count", 0)) <= 0:
		return {"ok": false, "msg": "研发实验室暂无技术人员，请先在人才市场招募研发人才！"}

	var kind: String = String(cat.get("kind", "software"))
	var pred: Dictionary = predecessor_preview(state, category_id)
	var next_ver: int = int(pred.get("next_version", 1))
	var tier_clamped: int = clampi(budget_tier, 0, BUDGET_TIERS.size() - 1)
	var route_clamped: int = clampi(rd_route, 0, RD_ROUTES.size() - 1)
	var dev_cost: int = estimate_project_cost(state, data, category_id, tier_clamped, route_clamped)
	var reuse: Dictionary = cross_category_reuse_preview(state, category_id) if next_ver == 1 else {"init_prog": 0, "bug_cut": 0, "cost_disc": 0.0, "q_bonus": 0, "hw_disc": 0.0, "hype": 0}
	var reuse_cd: float = float(reuse.get("cost_disc", 0.0))
	if reuse_cd > 0.0:
		dev_cost = maxi(8000, int(round(float(dev_cost) * (1.0 - reuse_cd) / 500.0)) * 500)
	if state.cash < dev_cost:
		return {"ok": false, "msg": "立项研发经费需 ¥%d，现金不足。" % dev_cost}
	state.cash -= dev_cost
	state.record_ledger("operating_expense", dev_cost)
	var ag_exp: Dictionary = MarketSim.agency_category_expertise(state, category_id)
	var sv_relay: Dictionary = SiliconValleySim.consume_ready_blueprint_for_category(state, category_id)
	var sv_prog_add: float = float(int(sv_relay.get("init_progress_bonus", 0)))
	var reuse_prog_add: float = float(int(reuse.get("init_prog", 0)))
	var init_prog_total: float = minf(45.0, float(pred.get("init_progress", 0.0)) + float(ag_exp.get("init_progress", 0.0)) + sv_prog_add + reuse_prog_add)
	var eff_biz_model: String = "saas" if (business_model == "saas" and is_saas_eligible(state, category_id)) else "buyout"

	var lead_member: Dictionary = {}
	if lead_talent_id >= 0:
		for m in state.staff:
			if int(m.get("id", -1)) == lead_talent_id and String(m.get("room", "")) == "lab":
				lead_member = m
				break
	if lead_member.is_empty():
		lead_member = TalentSim.best_rd_lead(state, kind)
	var eff_lead_id: int = int(lead_member.get("id", -1))
	var eff_lead_name: String = String(lead_member.get("name", ""))

	var proj_name: String = custom_name.strip_edges()
	if proj_name.is_empty():
		proj_name = suggest_product_name(state, cat, next_ver)

	# 规范化三项玩家侧重分配（按代际配额 V1=10 / V2=12 / V3=14 / V4=16 / V5+=18，每维 1..8）
	var focus_budget: int = int(pred.get("focus_budget", 10))
	var norm_f: Array = normalize_focus_alloc(focus_alloc, focus_budget)
	var f0: int = int(norm_f[0])
	var f1: int = int(norm_f[1])
	var f2: int = int(norm_f[2])

	var tech_req_init: int = category_tech_req(cat)
	var lead_tech_init: int = int(lead_member.get("tech_skill", 55)) if not lead_member.is_empty() else 55
	var init_bugs: int = 10
	if route_clamped == 0:
		init_bugs += 8
	elif route_clamped == 2:
		init_bugs -= 4
	if tier_clamped == 0:
		init_bugs += 6
	elif tier_clamped == 2:
		init_bugs -= 4
	if lead_tech_init < tech_req_init:
		init_bugs += mini(10, int(round(float(tech_req_init - lead_tech_init) * 0.45)))
	var plat_init: Dictionary = tech_platform_bonuses(state, kind)
	init_bugs -= int(plat_init.get("init_bug_cut", 0)) + int(reuse.get("bug_cut", 0))
	init_bugs = clampi(init_bugs, 2, 34)

	var proj: Dictionary = {
		"id": state.next_project_id,
		"name": proj_name,
		"category_id": category_id,
		"category_name": String(cat.get("name", "")),
		"kind": kind,
		"version": next_ver,
		"focus": [f0, f1, f2],
		"progress": init_prog_total,
		"total_months": effective_base_dev_months(cat, next_ver, bool(pred.get("has_predecessor", false))),
		"budget": dev_cost,
		"pilot_limit": floori(float(dev_cost) * 0.60),
		"budget_tier": tier_clamped,
		"rd_route": route_clamped,
		"work_pace": 1,
		"pace_q_weighted_sum": 0.0,
		"pace_q_weight": 0.0,
		"agency_q_bonus": int(ag_exp.get("quality_bonus", 0)),
		"sv_q_bonus": int(sv_relay.get("quality_cap_bonus", 0)),
		"sv_hw_disc": float(sv_relay.get("hw_cost_discount", 0.0)),
		"reuse_q_bonus": int(reuse.get("q_bonus", 0)) + (2 if (category_id in [2, 4, 9] and int(state.story_flags.get("bubble_gfx_q_charges", 0)) > 0) else 0),
		"reuse_hw_disc": float(reuse.get("hw_disc", 0.0)),
		"reuse_hype_bonus": int(reuse.get("hype", 0)),
		"start_era_gen": category_era_gen(category_id, state.year),
		"business_model": eff_biz_model,
		"bug_risk": init_bugs,
		"qa_passes": 0,
		"qa_quality_bonus": 0,
		"extra_funded": false,
		"is_priority": state.active_projects.is_empty(),
		"lead_talent_id": eff_lead_id,
		"lead_name": eff_lead_name,
		"retire_predecessor": retire_predecessor,
		"prev_best_q": int(pred.get("prev_best_q", 0)),
		"prev_units": int(pred.get("prev_units", 0)),
		"cliff_pivot": bool(pred.get("cliff_pivot", false)),
		"focus_budget": int(pred.get("focus_budget", 10)),
	}
	if bool(pred.get("cliff_pivot", false)):
		var cliff_use: Dictionary = _find_active_cliff_pivot(state, category_id)
		if not cliff_use.is_empty():
			cliff_use["inherit_consumed"] = true
	if category_id in [2, 4, 9] and int(state.story_flags.get("bubble_gfx_q_charges", 0)) > 0:
		state.story_flags["bubble_gfx_q_charges"] = maxi(0, int(state.story_flags["bubble_gfx_q_charges"]) - 1)
	state.next_project_id += 1
	state.active_projects.append(proj)
	ProgressionSim.unlock_feature(state, "research")
	var eta_live: Dictionary = estimate_project_monthly_step(state, data, proj)
	var est_m_live: int = int(eta_live.get("months_left", int(proj["total_months"])))
	if est_m_live >= 99:
		est_m_live = int(proj["total_months"])
	var launch_date_s: String = format_eta_launch_date(state, est_m_live)
	var fac_hint: String = ""
	if kind == "hardware" and ProgressionSim.unlock_feature(state, "factory"):
		fac_hint = " 硬件赛道同步解锁顶部【工厂】！"
	var lead_hint: String = "（主程：%s）" % eff_lead_name if not eff_lead_name.is_empty() else ""
	var tier_lbl: String = String((BUDGET_TIERS[tier_clamped] as Dictionary)["name"])
	var inherit_hint: String = " 继承前代底蕴起步 +%d%%！" % int(proj["progress"]) if float(proj["progress"]) > 0.0 else ""
	state.record_decision("start_rd", proj_name, "自研立项", {"proj_id": int(proj["id"]), "cost": dev_cost, "prog_after": float(proj["progress"])})
	return {"ok": true, "msg": "已立项自研【%s】%s（%s ¥%d），预计约 %d 个月（%s）上市。%s%s" % [proj_name, lead_hint, tier_lbl, dev_cost, est_m_live, launch_date_s, inherit_hint, fac_hint], "project": proj, "est_months": est_m_live, "est_launch_date": launch_date_s}


static func set_priority_project(state: GameState, proj_id: int) -> Dictionary:
	var target_name: String = ""
	for proj in state.active_projects:
		var is_hit: bool = int(proj.get("id", -1)) == proj_id
		proj["is_priority"] = is_hit
		if is_hit:
			target_name = String(proj.get("name", "项目"))
	if target_name.is_empty():
		return {"ok": false, "msg": "未找到该在研项目。"}
	return {"ok": true, "msg": "已将【%s】设为研发室头号重点项目（多项目并行时人手倾斜提速 +20%%，其余项目 -15%%）！" % target_name}


static func inject_project_funding(state: GameState, proj_id: int) -> Dictionary:
	for proj in state.active_projects:
		if int(proj.get("id", -1)) != proj_id:
			continue
		if bool(proj.get("extra_funded", false)):
			return {"ok": false, "msg": "【%s】本轮已追加过攻坚经费，无法重复追加。" % String(proj.get("name", ""))}
		var add_cost: int = maxi(4000, int(round(float(int(proj.get("budget", 20000))) * 0.35 / 500.0)) * 500)
		if state.cash < add_cost:
			return {"ok": false, "msg": "追加研发攻坚经费需 ¥%d，现金不足。" % add_cost}
		state.cash -= add_cost
		state.record_ledger("operating_expense", add_cost)
		proj["extra_funded"] = true
		proj["budget"] = int(proj.get("budget", 0)) + add_cost
		# 进度封顶 96% 且只增不减：临近完工的项目追加经费只买品质 +3，不得倒扣进度
		var prog_before: float = float(proj.get("progress", 0.0))
		proj["progress"] = maxf(prog_before, minf(96.0, prog_before + 10.0))
		var prog_gain: int = int(round(float(proj["progress"]) - prog_before))
		state.record_decision("rd_sprint", String(proj["name"]), "研发攻坚注资", {"proj_id": proj_id, "cost": add_cost, "prog_after": float(proj["progress"]), "prog_gain": prog_gain})
		return {"ok": true, "msg": "已为【%s】追加攻坚经费 ¥%d：进度立刻 +%d%%，成品品质额外 +3！" % [String(proj["name"]), add_cost, prog_gain], "cost": add_cost}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func project_qa_cost(proj: Dictionary) -> int:
	return maxi(2500, int(round(float(int(proj.get("budget", 20000))) * 0.14 / 500.0)) * 500)


static func run_project_qa(state: GameState, proj_id: int) -> Dictionary:
	# DOS 经典封测除虫 / 样机联调：在上市前压低 Bug 隐患并打磨成品品质（每项目最多 2 轮）
	for proj in state.active_projects:
		if int(proj.get("id", -1)) != proj_id:
			continue
		var prog: float = float(proj.get("progress", 0.0))
		if int(round(prog)) < 25:
			return {"ok": false, "msg": "【%s】研发进度需达到 25%% 以上才能启动封测除虫。" % String(proj.get("name", ""))}
		var passes: int = int(proj.get("qa_passes", 0))
		if passes >= 2:
			return {"ok": false, "msg": "【%s】已完成全部 2 轮封测除虫。" % String(proj.get("name", ""))}
		var bugs: int = int(proj.get("bug_risk", 0))
		if bugs <= 0:
			return {"ok": false, "msg": "【%s】当前已零隐患，无需额外除虫测试。" % String(proj.get("name", ""))}
		var qa_cost: int = project_qa_cost(proj)
		if state.cash < qa_cost:
			return {"ok": false, "msg": "启动封测除虫需测试经费 ¥%d，现金不足。" % qa_cost}
		state.cash -= qa_cost
		state.record_ledger("operating_expense", qa_cost)
		var lab_lvl: int = EstateSim.facility_level(state, "lab")
		var cut: int = 30 if lab_lvl >= 2 else 24
		var new_bugs: int = maxi(0, bugs - cut)
		proj["bug_risk"] = new_bugs
		proj["qa_passes"] = passes + 1
		proj["qa_quality_bonus"] = int(proj.get("qa_quality_bonus", 0)) + 2
		proj["progress"] = minf(99.0, prog + 4.0)
		var is_hw: bool = String(proj.get("kind", "software")) == "hardware"
		var act_lbl: String = "样机压力联调" if is_hw else "封测除虫"
		state.record_decision("rd_qa", String(proj["name"]), act_lbl, {"proj_id": proj_id, "cost": qa_cost, "bug_before": bugs, "bug_after": new_bugs})
		return {
			"ok": true,
			"msg": "【%s】完成第 %d 轮%s（支出 ¥%d）：隐患 %d%% → %d%%，品质打磨 +2，进度 +4%%！" % [
				String(proj["name"]), passes + 1, act_lbl, qa_cost, bugs, new_bugs
			],
			"cost": qa_cost,
			"bug_risk": new_bugs,
		}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func early_release_project(
	state: GameState,
	data: DataLoader,
	proj_id: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	# DOS 经典 RC 抢先发售博弈：进度 >= 80% 可提前 1-2 月卡位旺季或压制竞品，但带少量未修隐患（后续可用 SP/OTA 补丁根治）
	for i in range(state.active_projects.size()):
		var proj: Dictionary = state.active_projects[i]
		if int(proj.get("id", -1)) != proj_id:
			continue
		var prog: float = float(proj.get("progress", 0.0))
		if prog < 80.0:
			return {"ok": false, "msg": "【%s】进度仅 %d%%，需达到 80%% 候选发布（RC）阶段方可抢先上市！" % [String(proj.get("name", "")), int(round(prog))]}
		var lab_info: Dictionary = TalentSim.room_power(state, "lab")
		var lab_count: int = maxi(1, int(lab_info.get("count", 1)))
		var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
		var eff_rng: RandomNumberGenerator = rng
		if eff_rng == null:
			eff_rng = RandomNumberGenerator.new()
			eff_rng.seed = state.rng_seed + state.turn_index * 3571 + proj_id * 97
		state.active_projects.remove_at(i)
		_ensure_priority_project(state)
		var evs: Array = []
		var launched: Dictionary = _launch_finished_project(state, data, proj, avg_tech, lab_count, eff_rng, evs, true)
		var l_stk: int = int(launched["stock"])
		var l_uc: int = int(launched.get("unit_cost", 0))
		var l_val: int = int(launched.get("init_stock_cost", l_stk * l_uc))
		var msg_s: String = "【%s】已提前抢发上市！评分 %d 分（隐患 %d%%，后续可发补丁根治），首批铺货 %d 套（单位成本 ¥%d · 计入库存货值 %s，已由研发立项经费承担）！" % [
			String(launched["name"]),
			int(launched["weighted_score"]),
			int(launched.get("bug_risk", 0)),
			l_stk,
			l_uc,
			ThemeFactory.fmt_compact_money(l_val),
		]
		state.record_decision("launch_own", String(launched["name"]), "RC 抢先发售", {"prod_id": int(launched.get("id", -1)), "score": int(launched["weighted_score"])})
		return {
			"ok": true,
			"msg": msg_s,
			"product": launched,
			"events": evs,
			"init_stock": l_stk,
			"unit_cost": l_uc,
			"init_stock_cost": l_val,
			"cost_bearer": "研发立项经费承担",
		}
	return {"ok": false, "msg": "未找到该在研项目。"}


static func hardware_launch_cost_mult(state: GameState, cat_id: int, launch_reuse_disc: float = 0.0) -> float:
	# 首发硬件成本系数唯一口径：战略流派折扣 ×（1 − 硅谷接力/组件复用降本 − Noah 芯片折扣）
	# 下限 0.50，再乘 2018–2023 供应链压力。立项预估与首发结算必须调用同一函数，
	# 否则「单台毛利」会和实际首发 unit_cost 不一致。
	if state == null:
		return 1.0
	var hw_doc: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("hw_cost_mult", 1.0))
	var sv_hw_d: float = clampf(launch_reuse_disc, 0.0, 0.16)
	var noah_chip_d: float = float(TalentSim.team_sv_perks(state).get("compute_chip_cost_disc", 0.0)) if (state.year >= 2020 and cat_id in [16, 20]) else 0.0
	var sc_press: Dictionary = DomesticSimExt.supply_chain_pressure(state, cat_id)
	return maxf(0.50, hw_doc * (1.0 - sv_hw_d - noah_chip_d)) * float(sc_press.get("cost_mult", 1.0))


static func _launch_unit_cost(year: int, cat: Dictionary, price: int, route: Dictionary, hw_mult: float) -> int:
	# 量产测试与交付成本在 1990 年后逐年增加，2015 年起封顶 +25%。已发行产品沿用原成本。
	var production := 1.0 + clampf(float(year - 1990) * 0.01, 0.0, 0.25)
	var ratio := float(cat.get("unit_cost_ratio", 0.22)) * float(route.get("unit_cost_mult", 1.0))
	return maxi(70, roundi(float(price) * ratio * hw_mult * production))


static func project_launch_forecast(
	state: GameState,
	data: DataLoader,
	category_id: int,
	focus_alloc: Array,
	lead_talent_id: int = -1,
	budget_tier: int = 1,
	rd_route: int = 1
) -> Dictionary:
	# DOS 经典立项前市场调研与品质预估：实时计算赛道竞品态势、预期评分区间与预计售价/毛利
	var cat: Dictionary = data.categories_by_id.get(category_id, {})
	if cat.is_empty():
		return {}
	var kind: String = String(cat.get("kind", "software"))
	var dims: Array = cat.get("dims", [])
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var lead_m: Dictionary = {}
	if lead_talent_id >= 0:
		for m in state.staff:
			if int(m.get("id", -1)) == lead_talent_id and String(m.get("room", "")) == "lab":
				lead_m = m
				break
	if lead_m.is_empty():
		lead_m = TalentSim.best_rd_lead(state, kind)
	var lead_id: int = int(lead_m.get("id", -1))
	var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
	var support_sum: float = 0.0
	var support_cnt: int = 0
	for m2 in state.staff:
		if String(m2.get("room", "")) == "lab" and int(m2.get("id", -1)) != lead_id:
			support_sum += float(int(m2.get("tech_skill", 55)))
			support_cnt += 1
	var support_avg: float = maxf(55.0, (support_sum / float(support_cnt)) if support_cnt > 0 else 55.0)
	var eff_tech: float = 0.68 * lead_tech + 0.32 * support_avg

	var pred: Dictionary = predecessor_preview(state, category_id)
	var next_ver: int = int(pred.get("next_version", 1))
	var ag_exp: Dictionary = MarketSim.agency_category_expertise(state, category_id)
	var bt_i: int = clampi(budget_tier, 0, BUDGET_TIERS.size() - 1)
	var rt_i: int = clampi(rd_route, 0, RD_ROUTES.size() - 1)
	var rt_d: Dictionary = RD_ROUTES[rt_i]
	var role_b: float = 4.0 if (not lead_m.is_empty() and String(lead_m.get("role", "")) == kind) else 0.0
	var spec_b: float = 3.0 if TalentSim.is_lead_category_specialist(lead_m, category_id) else 0.0
	var leg_b: float = float(int(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_quality", 0))) if not lead_m.is_empty() else 0.0
	var dist_b: float = float(int(EstateSim.district_bonus_summary(state, data).get("rd_quality_bonus", 0)))
	var fac_b: float = float(int(EstateSim.facility_bonuses(state).get("rd_quality_bonus", 0)))
	var protag_b: float = float(int(state.founder_talent().get("rd_quality_bonus", 0)))
	var rd_b: float = minf(10.0, EstateSim.total_rd_bonus(state) * 12.0)
	var support_syn: float = minf(10.0, float(support_cnt) * 2.2)
	var req_delta: float = clampf((eff_tech - float(category_tech_req(cat))) * 0.25, -8.0, 4.0)
	var plat_fc: Dictionary = tech_platform_bonuses(state, kind, category_id)
	var plat_q_fc: float = float(int(plat_fc.get("quality_bonus", 0))) + (float(FactorySim.yield_quality_bonus(state)) if kind == "hardware" else 0.0)
	var bt_q_fc: float = float(int((BUDGET_TIERS[bt_i] as Dictionary).get("quality_mod", 0)))
	var rt_q_fc: float = float(int(rt_d.get("quality_mod", 0)))
	var route_q_mod_fc: float = bt_q_fc + rt_q_fc
	var cto_q_fc: float = float(int(TalentSim.executive_bonus_summary(state).get("rd_quality_bonus", 0)) + IndustrySim.wonder_rd_quality_bonus(state))
	var strat_fc: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var strat_q_fc: float = float(int(strat_fc.get("rd_quality_bonus", 0))) + float(strat_fc.get("rd_quality_add", 0.0))
	var team_raw: float = eff_tech * 0.60 + 2.0 + support_syn + rd_b + role_b + spec_b + leg_b + cto_q_fc + dist_b + fac_b + protag_b + strat_q_fc + plat_q_fc + route_q_mod_fc + float(int(ag_exp.get("quality_bonus", 0))) + req_delta
	var cliff_fc: bool = bool(pred.get("cliff_pivot", false))
	var base_q: float = expected_base_q(team_raw, next_ver, int(pred.get("prev_best_q", 0)), route_q_mod_fc, cliff_fc, 0.0, spec_b > 0.0, _foundation_iteration_relief(state))

	var fc_budget: int = int(pred.get("focus_budget", 10))
	var eff_focus_fc: Array = normalize_focus_alloc(focus_alloc, fc_budget)
	var w_eff_fc: Array = effective_focus_benchmarks(cat, next_ver, fc_budget)
	var align_sum: float = 0.0
	for i in range(3):
		var wm: int = int(dims[i].get("weight", 3)) if i < dims.size() else 3
		var we: int = int(w_eff_fc[i]) if i < w_eff_fc.size() else wm
		var fp: int = int(eff_focus_fc[i]) if i < eff_focus_fc.size() else 3
		align_sum += focus_dim_align_bonus(fp, we) * float(wm)
	var mid_score: int = clampi(int(round(base_q + align_sum / 10.0 + 1.0)), 36, 98)
	var q_floor: int = int(pred.get("quality_floor", 0))
	if (next_ver >= 2 or cliff_fc) and q_floor > 0:
		mid_score = clampi(maxi(mid_score, q_floor), 36, 98)
	var est_low: int = clampi(maxi(q_floor, mid_score - 3), 35, 97)
	var est_high: int = clampi(mid_score + 4, est_low + 1, 99)

	var tb_fc: Dictionary = focus_trait_bonuses(eff_focus_fc, next_ver, cat, state, fc_budget)
	var perf_m: float = float(tb_fc.get("perf_price_mult", 1.0))
	var plat_price_m_fc: float = float(plat_fc.get("price_mult", 1.0))
	var anchor_p_fc: float = EstateSim.category_anchor_price(cat, state.year)
	var est_price: int = maxi(280, int(round(anchor_p_fc * (0.85 + float(mid_score) / 115.0) * perf_m * plat_price_m_fc / 10.0)) * 10)
	# 与首发结算同公式：含供应链压力、0.50 下限、硅谷蓝图/组件复用硬件降本（只读预览，不消耗蓝图）。
	var reuse_fc: Dictionary = cross_category_reuse_preview(state, category_id) if (kind == "hardware" and next_ver == 1) else {}
	var sv_fc: Dictionary = SiliconValleySim.ready_blueprint_for_category(state, category_id) if kind == "hardware" else {}
	var hw_m_fc: float = hardware_launch_cost_mult(state, category_id, float(sv_fc.get("hw_cost_discount", 0.0)) + float(reuse_fc.get("hw_disc", 0.0))) if kind == "hardware" else 1.0
	var est_cost: int = _launch_unit_cost(state.year, cat, est_price, rt_d, hw_m_fc)
	var est_margin: int = maxi(0, est_price - est_cost)

	# 统计同赛道在售友商竞品情报
	var rival_cnt: int = 0
	var top_rp: Dictionary = {}
	for rp in state.rival_products:
		if int(rp.get("category_id", -1)) != category_id:
			continue
		rival_cnt += 1
		if top_rp.is_empty() or int(rp.get("quality", 0)) > int(top_rp.get("quality", 0)):
			top_rp = rp

	var mkt_hint: String = "空白蓝海赛道（无友商竞品 · 首发红利 +12%）"
	var beat_top: bool = true
	if rival_cnt > 0:
		var top_q: int = int(top_rp.get("quality", 60))
		var top_p: int = int(top_rp.get("price", 800))
		beat_top = mid_score >= top_q
		var edge_s: String = "有望正面超越" if beat_top else "落后 %d 分·建议强主程或重金" % (top_q - mid_score)
		mkt_hint = "在售竞品 %d 款 · 头号【%s·%s】（%d分 / ¥%d）· %s" % [
			rival_cnt,
			String(top_rp.get("rival_name", "友商")),
			String(top_rp.get("name", "竞品")),
			top_q,
			top_p,
			edge_s,
		]
	return {
		"est_low": est_low,
		"est_high": est_high,
		"mid_score": mid_score,
		"est_price": est_price,
		"est_cost": est_cost,
		"est_margin": est_margin,
		"rival_count": rival_cnt,
		"top_rival_name": String(top_rp.get("rival_name", "")),
		"top_rival_prod": String(top_rp.get("name", "")),
		"top_rival_score": int(top_rp.get("quality", 0)),
		"top_rival_price": int(top_rp.get("price", 0)),
		"beat_top": beat_top,
		"market_hint": mkt_hint,
	}


static func primary_project(state: GameState) -> Dictionary:
	if state.active_projects.is_empty():
		return {}
	for p in state.active_projects:
		if bool(p.get("is_priority", false)):
			return p
	return state.active_projects[0]


static func _ensure_priority_project(state: GameState) -> void:
	if state.active_projects.is_empty():
		return
	for p in state.active_projects:
		if bool(p.get("is_priority", false)):
			return
	state.active_projects[0]["is_priority"] = true


static func _purge_orders_for_own_product(state: GameState, prod_id: int) -> void:
	var target_key: String = "own:%d" % prod_id
	var kept_od: Array = []
	for od in state.pending_orders:
		if String(od.get("product_key", "")) != target_key:
			kept_od.append(od)
	state.pending_orders = kept_od


static func cancel_project(state: GameState, proj_id: int) -> Dictionary:
	for i in range(state.active_projects.size()):
		var proj: Dictionary = state.active_projects[i]
		if int(proj.get("id", -1)) != proj_id:
			continue
		var nm: String = String(proj.get("name", "项目"))
		var prog: float = clampf(float(proj.get("progress", 0.0)), 0.0, 99.0)
		var rem_ratio: float = maxf(0.0, (100.0 - prog) / 100.0)
		var refund: int = int(round(float(int(proj.get("budget", 0))) * rem_ratio * 0.40 / 100.0)) * 100
		if bool(proj.get("cliff_pivot", false)):
			var cliff_rst: Dictionary = _find_active_cliff_pivot(state, int(proj.get("category_id", -1)), true)
			if not cliff_rst.is_empty():
				cliff_rst["inherit_consumed"] = false
		state.active_projects.remove_at(i)
		_ensure_priority_project(state)
		state.cash += refund
		# 研发经费退款冲回原支出，属偶发非经营损益
		state.record_ledger("non_operating", refund)
		return {"ok": true, "msg": "已中止在研项目【%s】及时止损，收回剩余研发经费 ¥%d。" % [nm, refund], "refund": refund}
	return {"ok": false, "msg": "未找到该在研项目。"}


# 迭代中验证的共用组件可以降低前代的售后工作量。只按实际研发进度和
# 本月同品类旧版正毛利认定，签约、继承进度、买来的产品均不产生抵扣。
static func _support_reuse(state: GameState, project: Dictionary, progress_gain: float) -> int:
	if progress_gain <= 0.0 or int(project.get("version", 1)) < 2:
		return 0
	var family_margin := 0
	for item in state.own_products:
		if int(item.get("category_id", -1)) != int(project.category_id) or int(item.get("version", 1)) >= int(project.version):
			continue
		if not bool(item.get("acquired_from_rival", false)) and not bool(item.get("obsolete", false)):
			family_margin += int(item.get("last_month_gross_profit", 0))
	var work_value := maxi(0, int(project.get("budget", 0))) * minf(progress_gain, 100.0) / 100.0
	return roundi(minf(maxi(0, family_margin) * 0.02, work_value * 0.10))


static func settle_monthly_research(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> int:
	if state.active_projects.is_empty():
		return 0
	var reuse_savings := 0
	var lab_info: Dictionary = TalentSim.room_power(state, "lab")
	var lab_count: int = int(lab_info.get("count", 0))
	var avg_tech: float = float(lab_info.get("avg_tech", 55.0))
	var partner_rd: float = minf(0.24, float(NpcEventSim.partner_bonus_count(state, "lab")) * 0.08)
	var share_div: float = 1.0 + float(maxi(0, state.active_projects.size() - 1)) * 0.40

	var remaining: Array = []
	for proj in state.active_projects:
		if lab_count <= 0:
			remaining.append(proj)
			continue
		var cat_id: int = int(proj.get("category_id", 0))
		var cat: Dictionary = data.categories_by_id.get(cat_id, {})
		var kind: String = String(proj.get("kind", cat.get("kind", "software")))
		var lead_m: Dictionary = _resolve_project_lead(state, proj, kind)
		var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
		var eff_spd_tech: float = lead_tech * 0.65 + avg_tech * 0.35
		var bt_idx: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
		var rt_idx: int = clampi(int(proj.get("rd_route", 1)), 0, RD_ROUTES.size() - 1)
		var pace_idx: int = clampi(int(proj.get("work_pace", 1)), 0, RD_WORK_PACES.size() - 1)
		var pace_d: Dictionary = RD_WORK_PACES[pace_idx]
		var tech_req: int = category_tech_req(cat)
		var monthly_gain: float = _calc_project_monthly_gain(state, data, proj, avg_tech, lab_count, partner_rd, share_div)
		if ExecMeeting.research_months(state, proj) > 0:
			monthly_gain *= 1.0 + ExecMeeting.RD_BOOST

		var total_m: float = maxf(4.0, float(proj.get("total_months", effective_base_dev_months(cat))))
		var prev_p: float = float(proj.get("progress", 0.0))
		var next_p: float = minf(100.0, prev_p + (monthly_gain / total_m) * 100.0)
		var prog_delta: float = maxf(0.0, next_p - prev_p)
		proj["progress"] = next_p
		# 按月度实际推进进度加权累计节奏品质修正，封死「前 85% 冲刺、末月切精雕」白嫖漏洞
		if prog_delta > 0.001:
			proj["last_progress_turn"] = state.turn_index
			reuse_savings += _support_reuse(state, proj, prog_delta)
			var pace_q_m: float = float(int(pace_d.get("quality_bonus", 0)))
			proj["pace_q_weighted_sum"] = float(proj.get("pace_q_weighted_sum", 0.0)) + pace_q_m * prog_delta
			proj["pace_q_weight"] = float(proj.get("pace_q_weight", 0.0)) + prog_delta
		# 每月编码/硬件试制累积少量复杂度隐患（高技术、精雕打磨与底层硬核路线隐患更低；冲刺赶工会增隐患并小幅消耗主程精力）
		var bug_add: int = 3 + int(pace_d.get("bug_delta", 0))
		if rt_idx == 0:
			bug_add += 2
		elif rt_idx == 2:
			bug_add -= 1
		if eff_spd_tech >= float(tech_req + 10):
			bug_add -= 1
		elif eff_spd_tech < float(tech_req):
			bug_add += 2
		if bug_add > 0:
			var bm_p: float = float(tech_platform_bonuses(state, String(proj.get("kind", "software")), int(proj.get("category_id", -1))).get("bug_growth_mult", 1.0))
			bm_p *= float(V38StrategySim.mandate_modifiers(state).get("bug_growth_mult", 1.0))
			if String(proj.get("kind", "")) == "hardware":
				bm_p *= FactorySim.yield_bug_growth_mult(state)
				if state.trade_jpkr_alt_until > state.turn_index:
					bm_p *= 1.20
			bug_add = maxi(1, int(round(float(bug_add) * bm_p)))
		proj["bug_risk"] = clampi(int(proj.get("bug_risk", 10)) + bug_add, 0, 58)
		var lead_loy_d: int = int(pace_d.get("lead_loyalty", 0))
		if lead_loy_d != 0 and not lead_m.is_empty():
			lead_m["loyalty"] = clampi(int(lead_m.get("loyalty", 75)) + lead_loy_d, 20, 100)
		# DOS 研发期突发灵感突破 / 工程联调卡壳（每项目至多触发一次，增强研发过程临场决策感）
		var p_now: float = float(proj["progress"])
		if p_now >= 22.0 and p_now < 92.0 and not bool(proj.get("lab_event_triggered", false)):
			var roll_lab: float = rng.randf()
			var brk_prob: float = 0.24 if (eff_spd_tech >= float(tech_req) or bt_idx == 2) else 0.12
			var hrd_prob: float = 0.22 if (eff_spd_tech < float(tech_req) or rt_idx == 0) else 0.08
			if roll_lab < brk_prob:
				proj["lab_event_triggered"] = true
				proj["progress"] = minf(96.0, p_now + 7.0)
				proj["bug_risk"] = maxi(0, int(proj["bug_risk"]) - 6)
				proj["qa_quality_bonus"] = int(proj.get("qa_quality_bonus", 0)) + 2
				var ln_b: String = String(lead_m.get("name", "研发团队")) if not lead_m.is_empty() else "研发团队"
				events.append({
					"type": "rd_breakthrough",
					"room": "lab",
					"title": "研发灵感突破",
					"text": "%s 在【%s】核心模块攻关中灵光乍现：进度 +7%%、隐患 -6%%、成品品质 +2！" % [ln_b, String(proj["name"])],
				})
			elif roll_lab < brk_prob + hrd_prob:
				proj["lab_event_triggered"] = true
				proj["bug_risk"] = clampi(int(proj["bug_risk"]) + 7, 0, 62)
				var hurdle_txt: String = "样机板卡布线出现信号串扰" if kind == "hardware" else "底层内存与边界兼容出现异常"
				events.append({
					"type": "rd_hurdle",
					"room": "lab",
					"title": "工程联调预警",
					"text": "【%s】研发中遭遇%s（隐患 +7%%），建议在研发中心执行「封测除虫 / 样机联调」及时化解。" % [String(proj["name"]), hurdle_txt],
				})
		if float(proj["progress"]) >= 100.0:
			# 完整走完 100% 研发周期自带收尾集成联调，自动清除 14% 隐患
			proj["bug_risk"] = maxi(0, int(proj.get("bug_risk", 10)) - 14)
			_launch_finished_project(state, data, proj, avg_tech, lab_count, rng, events, false)
		else:
			events.append({
				"type": "research_progress",
				"room": "lab",
				"title": "研发推进",
				"text": "【%s】研发进度 %d%%（隐患 %d%%）" % [String(proj["name"]), int(round(float(proj["progress"]))), int(proj.get("bug_risk", 0))],
			})
			remaining.append(proj)
	state.active_projects = remaining
	_ensure_priority_project(state)
	return reuse_savings


static func _launch_finished_project(
	state: GameState,
	data: DataLoader,
	proj: Dictionary,
	avg_tech: float,
	lab_count: int,
	rng: RandomNumberGenerator,
	events: Array,
	early_ship: bool = false
) -> Dictionary:
	var cat_id: int = int(proj.get("category_id", 0))
	var launched: Dictionary = _finalize_product(state, data, proj, avg_tech, lab_count, rng, early_ship)
	launched["source_project_id"] = int(proj.get("id", -1))
	if ExecMeeting.research_months(state, proj) > 0:
		var plan := ExecMeeting.plan(state)
		plan["released"] = true
		plan["work"] = "《%s》已上市，评分 %d" % [launched.name, int(launched.weighted_score)]
	var retired_old_names: Array = []
	if bool(proj.get("retire_predecessor", false)) and int(launched["version"]) >= 2:
		var kept_p: Array = []
		for old_p in state.own_products:
			if int(old_p.get("category_id", -1)) == cat_id and int(old_p.get("version", 1)) < int(launched["version"]):
				if not bool(old_p.get("acquired_from_rival", false)):
					_record_category_heritage(state, cat_id, int(old_p.get("weighted_score", 0)), int(old_p.get("total_sold", 0)))
				salvage_own_product_stock(state, old_p)
				_purge_orders_for_own_product(state, int(old_p.get("id", -1)))
				retired_old_names.append(String(old_p.get("name", "")))
			else:
				kept_p.append(old_p)
		state.own_products = kept_p
	var cat_k_fin: String = str(cat_id)
	state.category_max_version[cat_k_fin] = maxi(int(state.category_max_version.get(cat_k_fin, 0)), int(launched["version"]))
	state.own_products.append(launched)
	state.total_own_products_launched += 1
	if int(launched.get("weighted_score", 0)) >= 80:
		state.total_premium_products += 1
	state.add_reputation(3 if early_ship else 5)
	if state.total_own_products_launched == 1 or int(launched["version"]) >= 2 or int(launched["weighted_score"]) >= 78:
		state.add_chronicle("自研发布", "正式发布自研产品【%s】（%d分 · %s%s）" % [
			String(launched["name"]),
			int(launched["weighted_score"]),
			String(launched.get("media_rating", "")),
			" · 抢发版" if early_ship else "",
		])
	var wave_note: String = "（V%d 换机潮启动：4个月销量 +%d%%）" % [int(launched["version"]), int(round(float(launched.get("upgrade_wave_boost", 0.0)) * 100.0))] if int(launched.get("upgrade_wave_months", 0)) > 0 else ""
	var ret_note: String = " 前代【%s】已自动退役换代。" % "、".join(retired_old_names) if not retired_old_names.is_empty() else ""
	var lead_txt: String = "（主程 %s 领衔）" % String(launched.get("lead_name", "")) if not String(launched.get("lead_name", "")).is_empty() else ""
	var bug_note: String = " 残留隐患 %d%%（建议发补丁修复）。" % int(launched.get("bug_risk", 0)) if int(launched.get("bug_risk", 0)) >= 18 else ""
	var media_note: String = " %s「%s」" % [String(launched.get("media_rating", "")), String(launched.get("media_review", ""))]
	var init_stk_n: int = int(launched.get("init_stock", launched.get("stock", 0)))
	var init_uc_n: int = int(launched.get("unit_cost", 0))
	var init_val_n: int = int(launched.get("init_stock_cost", init_stk_n * init_uc_n))
	# 试产成本已在立项时付清。上市时从原研发费用转为存货，售出时才结转销货成本。
	state.record_ledger("operating_expense", -init_val_n)
	state.record_ledger("inventory_purchase", init_val_n)
	state.record_ledger("pilot_stock_transfer", init_val_n)
	events.append({
		"type": "research_completed",
		"room": "lab",
		"title": "自研新品抢先上市！" if early_ship else "自研新品发布！",
		"lead_name": String(launched.get("lead_name", "")),
		"product_name": String(launched["name"]),
		"category_id": cat_id,
		"version": int(launched["version"]),
		"weighted_score": int(launched["weighted_score"]),
		"early_ship": early_ship,
		"retired_old_names": retired_old_names.duplicate(),
		"init_stock": init_stk_n,
		"unit_cost": init_uc_n,
		"init_stock_cost": init_val_n,
		"cost_bearer": "研发立项经费承担",
		"text": "【%s】%s正式上市！三维加权评分 %d 分（零售价 ¥%d；首批试产铺货 %d 套，单位成本 ¥%d，计入库存货值 %s，已由研发立项经费承担）。%s%s%s%s" % [
			String(launched["name"]),
			lead_txt,
			int(launched["weighted_score"]),
			int(launched["sell_price"]),
			init_stk_n,
			init_uc_n,
			ThemeFactory.fmt_compact_money(init_val_n),
			wave_note,
			ret_note,
			bug_note,
			media_note,
		],
		"product_id": int(launched["id"]),
	})
	return launched


static func format_focus_traits(f0_v: int, f1_v: int, f2_v: int, hype_boost: float, perf_price_mult: float, extra_life: int, threshold: int = 5, axis_thresholds: Array = []) -> String:
	var th0: int = int(axis_thresholds[0]) if axis_thresholds.size() > 0 else threshold
	var th1: int = int(axis_thresholds[1]) if axis_thresholds.size() > 1 else threshold
	var th2: int = int(axis_thresholds[2]) if axis_thresholds.size() > 2 else threshold
	var traits: PackedStringArray = PackedStringArray()
	if f0_v >= th0:
		traits.append("爆款易用（首销3月+%d%%）" % int(round(hype_boost * 100.0)))
	if f1_v >= th1:
		traits.append("性能旗舰（溢价+%d%%）" % int(round((perf_price_mult - 1.0) * 100.0)))
	if f2_v >= th2:
		traits.append("长寿品质（寿命+%d月）" % extra_life)
	return " · ".join(traits)


static func _finalize_product(
	state: GameState,
	data: DataLoader,
	proj: Dictionary,
	avg_tech: float,
	lab_count: int,
	rng: RandomNumberGenerator,
	early_ship: bool = false
) -> Dictionary:
	var cat_id: int = int(proj.get("category_id", 0))
	var cat: Dictionary = data.categories_by_id.get(cat_id, {})
	var kind: String = String(cat.get("kind", "software"))
	var dims: Array = cat.get("dims", [])
	var focus: Array = proj.get("focus", [4, 3, 3])
	var ver: int = int(proj.get("version", 1))

	# 主程主导品质公式（彻底防稀释：配低级辅助工程师只增协同，绝不拉低主程品质）
	var lead_m: Dictionary = _resolve_project_lead(state, proj, kind)
	var lead_id: int = int(lead_m.get("id", -1))
	var lead_name: String = String(lead_m.get("name", ""))
	var lead_tech: float = float(int(lead_m.get("tech_skill", avg_tech))) if not lead_m.is_empty() else avg_tech
	var support_sum: float = 0.0
	var support_cnt: int = 0
	for m in state.staff:
		if String(m.get("room", "")) == "lab" and int(m.get("id", -1)) != lead_id:
			support_sum += float(int(m.get("tech_skill", 55)))
			support_cnt += 1
	var raw_support_avg: float = (support_sum / float(support_cnt)) if support_cnt > 0 else 55.0
	var support_avg_tech: float = maxf(55.0, raw_support_avg)
	var effective_tech: float = 0.68 * lead_tech + 0.32 * support_avg_tech

	var role_q_bonus: float = 4.0 if (not lead_m.is_empty() and String(lead_m.get("role", "")) == kind) else 0.0
	var spec_q_bonus: float = 3.0 if TalentSim.is_lead_category_specialist(lead_m, cat_id) else 0.0
	var leg_q_bonus: float = float(int(TalentSim.legend_trait_bonus(lead_m, kind).get("rd_quality", 0))) if not lead_m.is_empty() else 0.0
	var dist_q_bonus: float = float(int(EstateSim.district_bonus_summary(state, data).get("rd_quality_bonus", 0)))
	var fac_q_bonus: float = float(int(EstateSim.facility_bonuses(state).get("rd_quality_bonus", 0)))
	var support_syn: float = minf(10.0, float(support_cnt) * 2.2)

	var protag_q_bonus: float = float(int(state.founder_talent().get("rd_quality_bonus", 0)))
	var rd_q_from_bonus: float = minf(10.0, EstateSim.total_rd_bonus(state) * 12.0)
	var bt_idx_q: int = clampi(int(proj.get("budget_tier", 1)), 0, BUDGET_TIERS.size() - 1)
	var bt_q_mod: float = float(int((BUDGET_TIERS[bt_idx_q] as Dictionary).get("quality_mod", 0)))
	var rt_idx_q: int = clampi(int(proj.get("rd_route", 1)), 0, RD_ROUTES.size() - 1)
	var rt_def_q: Dictionary = RD_ROUTES[rt_idx_q]
	var rt_q_mod: float = float(int(rt_def_q.get("quality_mod", 0)))
	var ag_q_bonus: float = float(int(proj.get("agency_q_bonus", 0))) + float(int(proj.get("sv_q_bonus", 0))) + float(int(proj.get("reuse_q_bonus", 0)))
	var extra_fund_q: float = 3.0 if bool(proj.get("extra_funded", false)) else 0.0
	var qa_q_bonus: float = float(int(proj.get("qa_quality_bonus", 0)))
	var final_bugs: int = clampi(int(proj.get("bug_risk", 8)) + (14 if early_ship else 0), 0, 65)
	var early_gap_pen: float = 0.0
	if early_ship:
		var prog_gap: float = maxf(0.0, 100.0 - float(proj.get("progress", 85.0)))
		early_gap_pen = -clampf(2.5 + prog_gap * 0.22, 2.5, 6.5)
	var bug_q_mod: float = 2.0 if final_bugs <= 8 else (-clampf(float(final_bugs - 22) * 0.16, 0.0, 5.5) if final_bugs >= 24 else 0.0)
	var tech_req_q: int = category_tech_req(cat)
	var req_q_delta: float = clampf((effective_tech - float(tech_req_q)) * 0.25, -8.0, 4.0)
	var pace_idx_q: int = clampi(int(proj.get("work_pace", 1)), 0, RD_WORK_PACES.size() - 1)
	var pace_q_weight: float = float(proj.get("pace_q_weight", 0.0))
	var pace_q_mod: float = (float(proj.get("pace_q_weighted_sum", 0.0)) / pace_q_weight) if pace_q_weight > 0.01 else float(int((RD_WORK_PACES[pace_idx_q] as Dictionary).get("quality_bonus", 0)))
	var plat_fin: Dictionary = tech_platform_bonuses(state, kind, cat_id)
	var plat_q_fin: float = float(int(plat_fin.get("quality_bonus", 0))) + (float(FactorySim.yield_quality_bonus(state)) if kind == "hardware" else 0.0)
	var prev_best_q: int = int(proj.get("prev_best_q", 0))
	var prev_units: int = int(proj.get("prev_units", 0))
	# 「正式上市前代」与 predecessor_preview 同一规则：买断品（acquired_from_rival）只保证版本号连续，
	# 其评分 / 销量不算前代底蕴，也不得让下一代仅凭版本号白拿换机潮
	var has_pred_fin: bool = int(state.category_max_version.get(str(cat_id), 0)) >= 1
	for existing_p in state.own_products:
		if int(existing_p.get("category_id", -1)) != cat_id or bool(existing_p.get("acquired_from_rival", false)):
			continue
		has_pred_fin = true
		prev_best_q = maxi(prev_best_q, int(existing_p.get("weighted_score", 0)))
		prev_units = maxi(prev_units, int(existing_p.get("total_sold", 0)))
	var cto_q_bonus: float = float(int(TalentSim.executive_bonus_summary(state).get("rd_quality_bonus", 0)) + IndustrySim.wonder_rd_quality_bonus(state))
	var strat_fin: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var strat_q_fin: float = float(int(strat_fin.get("rd_quality_bonus", 0))) + float(strat_fin.get("rd_quality_add", 0.0))
	var has_cliff_fin: bool = bool(proj.get("cliff_pivot", false))
	if not has_cliff_fin:
		var cliff_late: Dictionary = _find_active_cliff_pivot(state, cat_id)
		if not cliff_late.is_empty():
			has_cliff_fin = true
			prev_best_q = maxi(prev_best_q, maxi(0, int(cliff_late.get("old_best_q", 0)) - 8))
			cliff_late["inherit_consumed"] = true
	var setup_raw: float = effective_tech * 0.60 + 2.0 + support_syn + rd_q_from_bonus + role_q_bonus + spec_q_bonus + leg_q_bonus + cto_q_bonus + dist_q_bonus + fac_q_bonus + protag_q_bonus + strat_q_fin + plat_q_fin + bt_q_mod + rt_q_mod + ag_q_bonus + req_q_delta
	var dev_exec_mod := pace_q_mod + extra_fund_q + qa_q_bonus + maxf(0.0, bug_q_mod)
	var f_rel_fin: float = _foundation_iteration_relief(state)
	var base_q := expected_base_q(setup_raw, ver, prev_best_q, bt_q_mod + rt_q_mod, has_cliff_fin, dev_exec_mod, spec_q_bonus > 0.0, f_rel_fin)
	# 抢发和未修复的缺陷按原值扣分，强团队也不能用溢出分抵消。
	base_q += early_gap_pen + minf(0.0, bug_q_mod)
	var dim_scores: Array = []
	var weighted_sum: float = 0.0
	var f0_v: int = int(focus[0]) if focus.size() > 0 else 4
	var f1_v: int = int(focus[1]) if focus.size() > 1 else 3
	var f2_v: int = int(focus[2]) if focus.size() > 2 else 3
	var proj_budget: int = int(proj.get("focus_budget", focus_budget_for_version(ver) if has_pred_fin else 10))
	var w_eff_fin: Array = effective_focus_benchmarks(cat, ver, proj_budget)
	for i in range(3):
		var w_market: int = int(dims[i].get("weight", 3)) if i < dims.size() else 3
		var w_eff_i: int = int(w_eff_fin[i]) if i < w_eff_fin.size() else w_market
		var f_player: int = int(focus[i]) if i < focus.size() else 3
		# 玩家研发投入：按代际抬升有效标尺 w_eff 判定对齐，低于标尺扣分、达标满分、超配解锁特质
		var align_bonus: float = focus_dim_align_bonus(f_player, w_eff_i)
		var raw_s: float = base_q + align_bonus + rng.randf_range(-3.0, 5.0)
		var sc: int = clampi(int(round(raw_s)), 32, 99)
		dim_scores.append(sc)
		weighted_sum += float(sc * w_market)

	var weighted_score: int = clampi(int(round(weighted_sum / 10.0)), 35, 99)

	# 三轴定位差异化真实权衡（每轴需 >= max(th, w_eff + 2)，技术流派 V3+ 减 1，保留旗舰流派取舍）
	var tb_fin: Dictionary = focus_trait_bonuses([f0_v, f1_v, f2_v], ver, cat, state, proj_budget)
	var hype_months: int = int(tb_fin.get("hype_months", 0))
	var hype_boost: float = float(tb_fin.get("hype_boost", 0.0))
	var perf_price_mult: float = float(tb_fin.get("perf_price_mult", 1.0))
	var extra_life: int = int(tb_fin.get("extra_life", 0))
	var focus_trait: String = String(tb_fin.get("trait_text", ""))

	# V2+ 或技术断崖跨品类继承：品质保底与 4 个月换机潮
	if (ver >= 2 or has_cliff_fin) and prev_best_q > 0:
		var q_floor: int = iteration_quality_floor(prev_best_q, ver, f_rel_fin)
		if weighted_score < q_floor:
			var lift: int = q_floor - weighted_score
			weighted_score = q_floor
			for i in range(dim_scores.size()):
				dim_scores[i] = clampi(int(dim_scores[i]) + lift, 35, 99)

	var iter_wave: bool = (ver >= 2 and has_pred_fin) or has_cliff_fin
	var wave_months: int = 4 if iter_wave else 0
	var wave_boost: float = clampf(0.16 + float(prev_units) / 4500.0, 0.16, 0.34) if iter_wave else 0.0
	if has_cliff_fin:
		wave_boost = maxf(wave_boost, 0.20)
	_record_category_heritage(state, cat_id, weighted_score, prev_units)

	var anchor_p: float = EstateSim.category_anchor_price(cat, state.year)
	var plat_price_m: float = float(plat_fin.get("price_mult", 1.0))
	var sell_price: int = maxi(280, int(round(anchor_p * (0.85 + float(weighted_score) / 115.0) * perf_price_mult * plat_price_m / 10.0)) * 10)
	var is_saas_fin: bool = String(proj.get("business_model", "buyout")) == "saas"
	var hw_cost_m_fin: float = hardware_launch_cost_mult(state, cat_id, float(proj.get("sv_hw_disc", 0.0)) + float(proj.get("reuse_hw_disc", 0.0))) if kind == "hardware" else 1.0
	var unit_cost: int = maxi(10, int(round(float(sell_price) * 0.02))) if is_saas_fin else _launch_unit_cost(state.year, cat, sell_price, rt_def_q, hw_cost_m_fin)
	var init_scale: float = maxf(1.0, EstateSim.era_market_scale(state.year) * 0.75)
	var raw_init_stock: int = int(round(float(70 if kind == "software" else (45 if EstateSim.total_factory_capacity(state) > 0 else 30)) * init_scale))
	var mob_stock_m: float = float(plat_fin.get("mobile_stock_mult", 1.0))
	var init_stock: int = maxi(20, int(round(float(raw_init_stock) * float(rt_def_q.get("stock_mult", 1.0)) * mob_stock_m / 5.0)) * 5)
	if kind == "hardware" and mob_stock_m > 1.01:
		state.add_reputation(1)
	# 立项经费至少四成用于开发。预算不足就缩小试产批次，旧存档按已付项目预算推算。
	var budget := maxi(0, int(proj.get("budget", 0)))
	var max_pilot := floori(float(budget) * 0.60)
	var pilot_limit := clampi(int(proj.get("pilot_limit", max_pilot)), 0, max_pilot)
	init_stock = mini(init_stock, floori(float(pilot_limit) / float(unit_cost)))
	extra_life += int(rt_def_q.get("extra_life", 0)) + int(plat_fin.get("extra_life", 0)) + (18 if is_saas_fin else 0)

	var dim_names: Array = []
	for i in range(3):
		dim_names.append(String(dims[i].get("name", "指标%d" % (i + 1))) if i < dims.size() else "指标%d" % (i + 1))

	# 随年代演进的行业媒体评审星级与评语（80s/90s 经典纸媒 -> 00s IT 报刊 -> 10s 极客移动 -> 20s 硬科技评测）
	var best_dim_idx: int = 0
	for di_m in range(1, dim_scores.size()):
		if int(dim_scores[di_m]) > int(dim_scores[best_dim_idx]):
			best_dim_idx = di_m
	var best_dim_nm: String = String(dim_names[best_dim_idx]) if best_dim_idx < dim_names.size() else "核心性能"
	var m_top: String = "《华夏电子周刊》"
	var m_hi: String = "《微机前沿评鉴》"
	var m_mid: String = "《软件生活月刊》"
	var m_low: String = "《海淀科技报》"
	if state.year >= 2020:
		m_top = "《前沿硬科技评论》"
		m_hi = "《国产算力评测室》"
		m_mid = "《硅谷与中关村内参》"
		m_low = "《科技新品快评》"
	elif state.year >= 2010:
		m_top = "《极客科技周刊》"
		m_hi = "《云端架构观察》"
		m_mid = "《移动互联评测》"
		m_low = "《海淀数码简评》"
	elif state.year >= 1998:
		m_top = "《数字商业评论》"
		m_hi = "《科技数码报》"
		m_mid = "《软件生活月刊》"
		m_low = "《数码市场导刊》"
	var sv_joint: bool = int(proj.get("sv_q_bonus", 0)) > 0
	var media_eval_sc: int = mini(100, weighted_score + int(plat_fin.get("media_score_bonus", 0)) + (4 if sv_joint else 0))
	var media_rating: String = "★★★★★ 殿堂神作" if media_eval_sc >= EXCEPTIONAL_SCORE else ("★★★★☆ 行业标杆" if media_eval_sc >= 82 else ("★★★★ 精品力作" if media_eval_sc >= 72 else ("★★★ 实用之选" if media_eval_sc >= 60 else "★★ 尚待打磨")))
	var media_tier_k: String = "m_top" if media_eval_sc >= EXCEPTIONAL_SCORE else ("m_hi" if media_eval_sc >= 78 else ("m_mid" if media_eval_sc >= 68 else "m_low"))
	var media_pub_nm: String = m_top if media_tier_k == "m_top" else (m_hi if media_tier_k == "m_hi" else (m_mid if media_tier_k == "m_mid" else m_low))
	var is_saas_m: bool = String(proj.get("business_model", "buyout")) == "saas"
	var cat_gen_m: int = category_era_gen(cat_id, state.year)
	var start_gen_m: int = int(proj.get("start_era_gen", cat_gen_m))
	var is_old_gen_m: bool = (start_gen_m < cat_gen_m) or (cat_gen_m >= 2 and weighted_score < 76)
	var is_new_pioneer_m: bool = cat_gen_m >= 1 and ver == 1 and not is_old_gen_m
	if ver >= 2:
		GlobalTradeSim.reset_custom_on_new_gen(state)
	var media_review: String = MediaReviewExt.format_media_review(
		state,
		String(proj.get("name", "自研新品")),
		cat_id,
		media_pub_nm,
		media_tier_k,
		best_dim_nm,
		int(proj.get("sv_q_bonus", 0)) > 0,
		is_saas_m,
		final_bugs <= 12,
		is_old_gen_m,
		is_new_pioneer_m
	)

	# 发布时一次性继承本系列最高荣誉，在研期间走红的前代同样有效。
	var launch_bonus := ProductLegacy.awareness_bonus(state, cat_id)
	var prod: Dictionary = {
		"id": state.next_product_id,
		"name": String(proj.get("name", "自研新品")),
		"category_id": cat_id,
		"category_name": String(cat.get("name", "")),
		"kind": kind,
		"version": ver,
		"budget_tier": bt_idx_q,
		"rd_route": rt_idx_q,
		"rd_route_name": String(rt_def_q.get("name", "均衡旗舰")),
		"patent_mult": float(rt_def_q.get("patent_mult", 1.0)),
		"lead_talent_id": lead_id,
		"lead_name": lead_name,
		"dim_names": dim_names,
		"dim_scores": dim_scores,
		"weighted_score": weighted_score,
		"media_rating": media_rating,
		"media_review": media_review,
		"unit_cost": unit_cost,
		"hw_cost_mult_applied": hw_cost_m_fin,
		"base_price": sell_price,
		"sell_price": sell_price,
		"stock": init_stock,
		"init_stock": init_stock,
		"init_stock_cost": init_stock * unit_cost,
		"stock_cost": init_stock * unit_cost,
		"dev_cost": maxi(1000, budget - init_stock * unit_cost),
		"total_gross_profit": 0,
		"roi_break_even_notified": false,
		"blockbuster_notified": false,
		"age_months": 0,
		"launch_year": state.year,
		"era_gen": category_era_gen(cat_id, state.year),
		"business_model": "saas" if is_saas_fin else "buyout",
		"saas_cohorts": [],
		"saas_paying_subs": 0.0,
		"saas_mrr_last": 0,
		"last_patch_turn": state.turn_index,
		"sp_count": 0,
		"sp_life_bonus": 0,
		"sv_joint_signed": sv_joint,
		"total_sold": 0,
		"total_revenue": 0,
		"upgrade_wave_months": wave_months,
		"upgrade_wave_boost": wave_boost,
		"launch_hype_months": hype_months,
		"launch_hype_boost": hype_boost,
		"focus_extra_life": extra_life,
		"focus_trait": focus_trait,
		"patent_licensed_rivals": [],
		"patent_income_total": 0,
		"last_patent_turn": -99,
		"packaging_upgraded": false,
		"bug_risk": final_bugs,
		"early_shipped": early_ship,
		"protection_level": 0,
		"sales_channel": 0,
		"legacy_awareness": launch_bonus,
		"awareness": clampf(36.0 + float(state.reputation) * 0.35 + float(weighted_score) * 0.18 + float(plat_fin.get("awareness_bonus", 0.0)), 36.0, 82.0) + launch_bonus,
		"last_launch_promo_turn": -99,
	}
	state.next_product_id += 1
	return prod


static func restock_unit_cost(state: GameState, prod: Dictionary, fab_override: float = -1.0) -> Dictionary:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var hw_doc_ratio: float = 1.0
	if is_hw:
		var cur_hw_m: float = float(ProgressionSim.era_and_strategy_bonuses(state).get("hw_cost_mult", 1.0))
		var applied_hw_m: float = maxf(0.5, float(prod.get("hw_cost_mult_applied", 1.0)))
		hw_doc_ratio = cur_hw_m / applied_hw_m
	var fcap: int = EstateSim.total_factory_capacity(state)
	if is_hw and fcap <= 0:
		# 无自有工厂时统一走 FactorySim 当前最高已解锁外部代工厂口径（已含奇观折扣与 hw_doc_ratio）
		var fc: Dictionary = FactorySim.foundry_unit_cost(state, prod, "", fab_override)
		return {
			"unit_cost": int(fc["unit_cost"]),
			"mult": float(fc["mult"]),
			"is_hw": true,
			"has_factory": false,
			"foundry": fc.get("foundry", {}),
		}
	var mult: float = EstateSim.hardware_cost_multiplier(state) if (is_hw and fcap > 0) else 1.0
	if is_hw:
		var leg_hw_disc: float = 0.0
		for m in state.staff:
			if String(m.get("room", "")) == "lab":
				leg_hw_disc = maxf(leg_hw_disc, float(TalentSim.legend_trait_bonus(m, "hardware").get("hw_cost_discount", 0.0)))
		var plat_hw_disc: float = float(tech_platform_bonuses(state, "hardware").get("hw_cost_disc", 0.0))
		var yield_disc: float = FactorySim.yield_cost_discount(state)
		var src_disc: float = GlobalTradeSim.active_sourcing_discount(state, true)
		var cto_hw_disc: float = float(TalentSim.executive_bonus_summary(state).get("hw_cost_discount", 0.0)) + (fab_override if fab_override >= 0.0 else IndustrySim.wonder_hw_discount(state))
		var mod_hw_disc: float = 0.05 if bool(state.story_flags.get("v38_module_discount", false)) else 0.0
		var noah_disc_r: float = float(TalentSim.team_sv_perks(state).get("compute_chip_cost_disc", 0.0)) if (state.year >= 2020 and int(prod.get("category_id", -1)) in [16, 20]) else 0.0
		var sc_p_own: Dictionary = DomesticSimExt.supply_chain_pressure(state, int(prod.get("category_id", -1)))
		# 合并工厂良率、海外淘货、传奇与科技树全部降本，严守自有工厂 >= 0.50 底线后叠加 2018-2023 供应链压力
		mult = maxf(0.50, (mult - leg_hw_disc - plat_hw_disc - yield_disc - src_disc - cto_hw_disc - mod_hw_disc - noah_disc_r) * hw_doc_ratio) * float(sc_p_own.get("cost_mult", 1.0))
	var min_uc: int = 10 if String(prod.get("business_model", "buyout")) == "saas" else 40
	var unit_c: int = maxi(min_uc, int(round(float(int(prod.get("unit_cost", 100))) * mult)))
	return {"unit_cost": unit_c, "mult": mult, "is_hw": is_hw, "has_factory": fcap > 0}


static func frontline_staffing(state: GameState) -> Dictionary:
	# v3.7 B1 基层运营编制（隐性人力）：按近 3 月主营均收分桶自动配置，保护 1984 穷主角免受首年拖累
	if state == null:
		return {"headcount": 0, "wage_per_head": 210, "monthly_cost": 0, "eff": 1.0, "rev_avg": 0}
	var n: int = mini(3, state.history.size())
	var rev_sw: float = 0.0
	var rev_hw: float = 0.0
	var rev_ag: float = 0.0
	var rev_total: float = 0.0
	for i in range(state.history.size() - n, state.history.size()):
		var row: Dictionary = state.history[i] as Dictionary
		# 子公司有独立运营成本，不能再按其全额营收配置总部一线人手和渠道管理费。
		var other := maxi(0, int(row.get("other_operating_rev", 0)))
		var subsidiary := clampi(int(row.get("ma_operating_income", 0)), 0, other)
		var r_m := float(int(row.get("sales_revenue", 0)) + other - subsidiary)
		if r_m <= 0.0:
			continue
		rev_total += r_m
		if row.has("own_sw_rev") or row.has("own_hw_rev") or row.has("agency_rev"):
			var sw_r: float = float(int(row.get("own_sw_rev", 0)))
			var hw_r: float = float(int(row.get("own_hw_rev", 0)))
			var ag_r: float = float(int(row.get("agency_rev", 0)))
			var rem: float = maxf(0.0, r_m - sw_r - hw_r - ag_r)
			rev_sw += sw_r + rem * 0.5
			rev_hw += hw_r
			rev_ag += ag_r + rem * 0.5
		else:
			rev_sw += r_m * 0.50
			rev_hw += r_m * 0.20
			rev_ag += r_m * 0.30
	if n <= 0 or rev_total <= 0.0:
		return {"headcount": 0, "wage_per_head": 210, "monthly_cost": 0, "eff": 1.0, "rev_avg": 0}
	var avg_sw: float = rev_sw / float(n)
	var avg_hw: float = rev_hw / float(n)
	var avg_ag: float = rev_ag / float(n)
	var avg_tot: float = rev_total / float(n)
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var r_free: float = 15000.0 * ops_m
	if avg_tot <= r_free:
		var w0: int = roundi(210.0 * minf(EstateSim.era_wage_mult(state.year), 2.4 * ops_m))
		var eff0: float = 1.06 if state.strategic_mandate == "cash_discipline" else 1.0
		return {"headcount": 0, "wage_per_head": w0, "monthly_cost": 0, "eff": eff0, "rev_avg": roundi(avg_tot)}
	var mgmt_lv: int = EstateSim.facility_level(state, "mgmt")
	var has_coo: bool = int(state.executives.get("coo", -1)) >= 0
	var eff_d_fl: DataLoader = EstateSim.resolve_data(null)
	var has_tall_hq: bool = false
	for s_e in state.owned_sites:
		var sd_e: Dictionary = s_e as Dictionary
		if String(sd_e.get("role", "")) != "hq" or EstateSim.is_site_inactive(String(sd_e.get("mode", ""))):
			continue
		var lm_fl: Dictionary = eff_d_fl.landmarks_by_id.get(int(sd_e.get("landmark_id", -1)), {}) as Dictionary if eff_d_fl != null else {}
		if int(sd_e.get("floors", lm_fl.get("floors", 0))) >= 12:
			has_tall_hq = true
			break
	var eff: float = minf(1.40, 1.0 + 0.06 * float(mgmt_lv) + (0.10 if has_coo else 0.0) + (0.05 if has_tall_hq else 0.0) + (0.06 if state.strategic_mandate == "cash_discipline" else 0.0))
	var p_sw: float = 2400.0 * ops_m * eff
	var p_hw: float = 4800.0 * ops_m * eff
	var p_ag: float = 7200.0 * ops_m * eff
	var hc_f: float = 0.0
	hc_f += maxf(0.0, avg_sw - r_free * (avg_sw / avg_tot)) / maxf(1.0, p_sw)
	hc_f += maxf(0.0, avg_hw - r_free * (avg_hw / avg_tot)) / maxf(1.0, p_hw)
	hc_f += maxf(0.0, avg_ag - r_free * (avg_ag / avg_tot)) / maxf(1.0, p_ag)
	if hc_f > 55.0:
		# C1 连续平滑规模效应：55 人以上大型企业信息化与中台共享摊薄边际基层用工，避免后期千万月营收线性膨胀出天价薪酬
		hc_f = 55.0 + (45.0 / 0.68) * (pow(1.0 + (hc_f - 55.0) / 45.0, 0.68) - 1.0)
	var hc: int = ceili(hc_f)
	var wage_per: int = roundi(210.0 * minf(EstateSim.era_wage_mult(state.year), 2.4 * ops_m))
	return {
		"headcount": hc,
		"wage_per_head": wage_per,
		"monthly_cost": hc * wage_per,
		"eff": eff,
		"rev_avg": roundi(avg_tot),
	}


static func outsource_limits(state: GameState) -> Dictionary:
	var cap_s: float = EstateSim.era_factory_capacity_scale(state.year) if state != null else 1.0
	var best_f: Dictionary = FactorySim.resolve_external_foundry(state) if state != null else {}
	# 月度总产能上限 = 共享外协总池（最高已解锁档产能），与工厂面板口径完全同源
	var m_cap: int = int(best_f.get("monthly_cap", maxi(120, int(round(120.0 * cap_s / 10.0)) * 10)))
	# 单批上限保持年代缩放基线口径（80 台基数），不随已解锁代工厂档位浮动：
	# 该上限的语义是"单笔补货不得吃掉整月产能"，属于节奏控制而非产能定价；
	# 若跟随代工厂档位放开，会在 1984 年凭空放大单笔批量（口径蔓延）。
	var b_cap: int = mini(m_cap, maxi(80, int(round(80.0 * cap_s / 10.0)) * 10))
	return {
		"monthly_cap": m_cap,
		"batch_cap": b_cap,
		"foundry_name": String(best_f.get("name", "外协代工")),
		"foundry_id": String(best_f.get("id", "")),
	}


static func restock_own_product(state: GameState, prod_id: int, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "生产/复制数量必须大于 0。"}
	for p in state.own_products:
		if int(p.get("id", -1)) == prod_id:
			var is_hw: bool = String(p.get("kind", "software")) == "hardware"
			var fcap: int = EstateSim.total_factory_capacity(state)
			var eff_qty: int = qty
			var out_lim: Dictionary = outsource_limits(state)
			var out_mcap: int = int(out_lim["monthly_cap"])
			var out_bcap: int = int(out_lim["batch_cap"])
			if is_hw and fcap <= 0:
				var out_rem: int = maxi(0, out_mcap - state.outsource_used_this_month)
				if out_rem <= 0:
					return {"ok": false, "msg": "本月无厂外协加工配额（%d台/月）已用尽，请下月再补或租建自有工厂！" % out_mcap}
				eff_qty = mini(eff_qty, mini(out_bcap, out_rem))
			elif is_hw and fcap > 0:
				var sc_cap_own: Dictionary = DomesticSimExt.supply_chain_pressure(state, int(p.get("category_id", -1)))
				var fac_rem: int = int(round(float(FactorySim.available_capacity(state)) * float(sc_cap_own.get("cap_mult", 1.0))))
				if fac_rem < eff_qty:
					var sc_note_own: String = "（2018-2023 供应链限产 %.0f%%）" % [float(sc_cap_own.get("cap_mult", 1.0)) * 100.0] if bool(sc_cap_own.get("active", false)) else ""
					return {"ok": false, "msg": "本月自有工厂剩余产能不足（需 %d / 剩 %d 台）%s，请调小批量或扩建工厂。" % [eff_qty, fac_rem, sc_note_own]}
			# 统一走 restock_unit_cost 计算软硬件单件生产成本（工厂与研发室传奇硬件名将折扣完全对齐）
			var cost_info: Dictionary = restock_unit_cost(state, p)
			var mult: float = float(cost_info["mult"])
			var unit_c: int = int(cost_info["unit_cost"])
			var cost: int = unit_c * eff_qty
			if state.cash < cost:
				return {"ok": false, "msg": "生产/压盘成本需 ¥%d，现金不足。" % cost}
			state.cash -= cost
			if is_hw and fcap <= 0:
				state.outsource_used_this_month += eff_qty
				# 按厂分账（与工厂面板代工同一口径）：卖场补货默认走当前最高已解锁代工厂
				var ofid: String = String(out_lim.get("foundry_id", ""))
				if not ofid.is_empty():
					state.outsource_used_by_foundry[ofid] = int(state.outsource_used_by_foundry.get(ofid, 0)) + eff_qty
			elif is_hw and fcap > 0:
				state.factory_used_this_month += eff_qty
			GameState.add_stock_with_cost(p, false, eff_qty, cost)
			state.record_ledger("inventory_purchase", cost)
			var extra_tip: String = ""
			if is_hw and fcap > 0:
				extra_tip = "（自有工厂降本 -%d%%）" % int(round((1.0 - mult) * 100.0))
			elif is_hw and fcap <= 0:
				var f_lbl: String = String(out_lim.get("foundry_name", "外部代工"))
				var mk_pct: int = int(round((mult - 1.0) * 100.0))
				var mk_s: String = ("+%d%%" % mk_pct) if mk_pct >= 0 else ("%d%%" % mk_pct)
				extra_tip = "（%s代工 %s，单批上限 %d，建工厂更省钱）" % [f_lbl, mk_s, out_bcap]
			return {"ok": true, "msg": "【%s】补货 %d 套（单价 ¥%d，总成本 ¥%d）%s，当前库存 %d。" % [String(p["name"]), eff_qty, unit_c, cost, extra_tip, int(p["stock"])], "cost": cost}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func salvage_own_product_stock(state: GameState, op: Dictionary) -> int:
	# 到龄、手动下架和换代共用此入口。先留档，余货回收不算销量。
	ProductLegacy.archive(state, op)
	var rem_stk: int = maxi(0, int(op.get("stock", 0)))
	if rem_stk <= 0:
		return 0
	var salv_unit: int = maxi(1, int(round(float(int(op.get("unit_cost", 100))) * 0.50)))
	var salv_cash: int = rem_stk * salv_unit
	var salv_cogs: int = GameState.consume_stock_cost(op, false, rem_stk)
	state.cash += salv_cash
	state.total_revenue += salv_cash
	state.record_ledger("sales_revenue", salv_cash)
	state.record_ledger("sales_cogs", salv_cogs)
	return salv_cash


static func retire_own_product(state: GameState, prod_id: int) -> Dictionary:
	for i in range(state.own_products.size()):
		if int(state.own_products[i].get("id", -1)) == prod_id:
			var p_ret: Dictionary = state.own_products[i]
			var nm: String = String(p_ret.get("name", "自研产品"))
			var rem_stk: int = maxi(0, int(p_ret.get("stock", 0)))
			var salv: int = salvage_own_product_stock(state, p_ret)
			if not bool(p_ret.get("acquired_from_rival", false)):
				_record_category_heritage(state, int(p_ret.get("category_id", 0)), int(p_ret.get("weighted_score", 0)), int(p_ret.get("total_sold", 0)))
			_purge_orders_for_own_product(state, prod_id)
			state.own_products.remove_at(i)
			state.record_off_shelf("own", nm, rem_stk, salv, "主动下架")
			var salv_s: String = "（余货按 5 折回收 ¥%d）" % salv if salv > 0 else ""
			return {"ok": true, "msg": "已将老一代自研产品【%s】主动下架停产%s，腾出货架聚焦新品。" % [nm, salv_s], "salvage": salv}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func set_own_product_price(state: GameState, prod_id: int, new_price: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) == prod_id:
			var min_p: int = int(p.get("unit_cost", 100)) + 40
			var ref_p: int = int(p.get("base_price", p.get("sell_price", 1000)))
			var max_p: int = maxi(min_p + 200, int(round(float(ref_p) * 2.5)))
			var clamped: int = clampi(new_price, min_p, max_p)
			var old_p: int = int(p.get("sell_price", clamped))
			var cancelled_flash: bool = false
			if int(p.get("flash_sale_months", 0)) > 0 and clamped > old_p:
				p["flash_sale_months"] = 0
				cancelled_flash = true
			p["sell_price"] = clamped
			if cancelled_flash:
				MarketSim.finish_flash_sale(p)
			var fl_note: String = "（提价已提前结束限时特卖）" if cancelled_flash else ""
			return {"ok": true, "msg": "【%s】零售价已调整为 ¥%d（合理区间 ¥%d–¥%d）%s。" % [String(p["name"]), clamped, min_p, max_p, fl_note]}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func estimate_patent_license_offer(state: GameState, data: DataLoader, prod: Dictionary) -> Dictionary:
	var score: int = int(prod.get("weighted_score", 0))
	var licensed: Array = prod.get("patent_licensed_rivals", [])
	var can_lic: bool = score >= 72 and licensed.size() < 2 and (state.turn_index - int(prod.get("last_patent_turn", -99))) >= 3
	var cat: Dictionary = data.categories_by_id.get(int(prod.get("category_id", 0)), {})
	var coeff: float = float(cat.get("coeff", 2.0))
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	# 锚定产品自身立项年代与原始研发投入，堵死“1984 古董产品囤到 2024 按 29 倍卖专利”套利漏洞
	var ref_year: int = int(prod.get("launch_year", state.year))
	var ops_m: float = EstateSim.era_ops_mult(ref_year)
	var q_factor: float = clampf(float(score - 60) / 25.0, 0.45, 1.45)
	var recorded_dev: int = int(prod.get("dev_cost", 0))
	var base_dev_ref: float = float(recorded_dev) if recorded_dev > 0 else float(int(cat.get("dev_cost", 20000))) * EstateSim.era_rd_cost_mult(ref_year)
	var strat_pat_b: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var mand_pat_m: float = float(V38StrategySim.mandate_modifiers(state).get("patent_val_mult", 1.0))
	var pat_perk: float = (1.0 + float(state.founder_talent().get("patent_bonus", 0.0)) + float(strat_pat_b.get("patent_mult_bonus", 0.0))) * float(strat_pat_b.get("patent_royalty_mult", 1.0)) * mand_pat_m
	var route_pat_m: float = float(prod.get("patent_mult", 1.0)) * float(tech_platform_bonuses(state, String(prod.get("kind", "")), int(prod.get("category_id", -1))).get("patent_mult", 1.0))
	# 倍率乘在封顶之前，单次首付锚定原始研发投入 0.65x（院所专家身份可放宽至 0.65x * pat_perk），杜绝零销售白嫖 4-14x 暴利
	var raw_upfront: int = int(round(float(base_p) * (8.0 + coeff * 1.8) * q_factor * maxf(1.0, ops_m * 0.75) * pat_perk * route_pat_m / 1000.0)) * 1000
	var max_upfront: int = maxi(12000, int(round(base_dev_ref * 0.65 * pat_perk / 1000.0)) * 1000)
	var min_upfront: int = mini(max_upfront, maxi(8000, int(round(base_dev_ref * 0.25 / 1000.0)) * 1000))
	var upfront: int = clampi(raw_upfront, min_upfront, max_upfront)
	var monthly_royalty: int = maxi(1500, int(round(float(upfront) * 0.05 / 500.0)) * 500)
	return {
		"can_license": can_lic,
		"licensed_count": licensed.size(),
		"max_licenses": 2,
		"upfront": upfront,
		"monthly_royalty": monthly_royalty,
		"months": 6,
		"total_est": upfront + monthly_royalty * 6,
	}


static func has_patent_license(licensed: Array, rival_id: int) -> bool:
	# 旧档经 JSON 读回的公司编号可能是浮点数，Array.has 不会匹配整型。
	for value in licensed:
		if int(value) == rival_id:
			return true
	return false


static func license_out_product_patent(state: GameState, data: DataLoader, prod_id: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		var score: int = int(p.get("weighted_score", 0))
		if score < 72:
			return {"ok": false, "msg": "【%s】评分仅 %d 分，对外技术授权需达到 72 分以上行业水准！" % [String(p["name"]), score]}
		var licensed: Array = p.get("patent_licensed_rivals", [])
		if licensed.size() >= 2:
			return {"ok": false, "msg": "【%s】已对外授权给 2 家中关村厂商，达到单品专利授权上限。" % String(p["name"])}
		if state.turn_index - int(p.get("last_patent_turn", -99)) < 3:
			return {"ok": false, "msg": "【%s】近期刚签过专利授权，3 个月后可再次对外开放授权。" % String(p["name"])}
		var offer: Dictionary = estimate_patent_license_offer(state, data, p)
		var upfront: int = int(offer["upfront"])
		var monthly_r: int = int(offer["monthly_royalty"])
		var roy_months: int = int(offer.get("months", 6))
		var best_rv: Dictionary = {}
		var fallback_rv: Dictionary = {}
		for rv in RivalAiSim.active_rivals(state):
			var rid: int = int(rv.get("id", -1))
			if has_patent_license(licensed, rid) or int(rv.get("relation", 0)) < -10:
				continue
			if fallback_rv.is_empty() or int(rv.get("cash", 0)) > int(fallback_rv.get("cash", 0)):
				fallback_rv = rv
			if int(rv.get("cash", 0)) >= upfront and (best_rv.is_empty() or int(rv.get("cash", 0)) > int(best_rv.get("cash", 0))):
				best_rv = rv
		if best_rv.is_empty():
			if fallback_rv.is_empty():
				return {"ok": false, "msg": "当前暂无符合合作关系（关系 ≥ -10）的潜在被授权友商，请先举办茶话会缓和关系。"}
			return {"ok": false, "msg": "潜在合作友商现金流紧张，暂无法承担首期授权费 %s。" % ThemeFactory.fmt_compact_money(upfront)}
		var rvid: int = int(best_rv["id"])
		var rv_name: String = String(best_rv["name"])
		best_rv["cash"] = maxi(0, int(best_rv.get("cash", 0)) - upfront)
		licensed.append(rvid)
		p["patent_licensed_rivals"] = licensed
		p["last_patent_turn"] = state.turn_index
		p["patent_income_total"] = int(p.get("patent_income_total", 0)) + upfront
		state.total_patent_income += upfront
		state.cash += upfront
		state.total_revenue += upfront
		state.record_ledger("other_operating_rev", upfront)
		state.add_reputation(3)
		RivalrySim.adjust_rival_relation(state, rvid, 15)
		best_rv["reputation"] = mini(99, int(best_rv.get("reputation", 25)) + 2)
		state.active_patent_royalties.append({
			"product_id": prod_id,
			"product_name": String(p["name"]),
			"rival_id": rvid,
			"rival_name": rv_name,
			"monthly_fee": monthly_r,
			"months_left": roy_months,
		})
		state.add_chronicle("专利授权", "向【%s】对外授权《%s》核心专利（首期 %s + %d月版税）" % [rv_name, String(p["name"]), ThemeFactory.fmt_compact_money(upfront), roy_months])
		return {
			"ok": true,
			"msg": "成功向【%s】授权《%s》核心专利！首期授权费 ¥%d 即刻到账，未来 %d 个月按对方现金每月最多收取版税 ¥%d（关系 +15 · 声望 %s · 自销稀释 -14%%）！" % [rv_name, String(p["name"]), upfront, roy_months, monthly_r, GameState.fmt_rep_delta(state.rep_last_delta)],
			"upfront": upfront,
			"monthly_royalty": monthly_r,
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func settle_monthly_patent_royalties(state: GameState, events: Array) -> int:
	if state.active_patent_royalties.is_empty():
		return 0
	var total_paid: int = 0
	var kept: Array = []
	var paid_count := 0
	var payers := {}
	for rv in RivalAiSim.active_rivals(state):
		if int(rv.get("id", -1)) >= 0:
			payers[int(rv["id"])] = rv
	for roy in state.active_patent_royalties:
		var payer: Dictionary = payers.get(int(roy.get("rival_id", -1)), {})
		var remaining := int(roy.get("months_left", 1))
		if payer.is_empty() or remaining <= 0:
			continue
		# 首期款在签约时已经结清。每月只转移当月实付，现金不足的差额不跨期追收。
		var fee := mini(int(roy.get("monthly_fee", 0)), int(payer.get("cash", 0)))
		if fee > 0:
			payer["cash"] = int(payer["cash"]) - fee
			total_paid += fee
			paid_count += 1
			var pid_r: int = int(roy.get("product_id", -1))
			for op in state.own_products:
				if int(op.get("id", -1)) == pid_r:
					op["patent_income_total"] = int(op.get("patent_income_total", 0)) + fee
					break
		if remaining > 1:
			roy["months_left"] = remaining - 1
			kept.append(roy)
	state.active_patent_royalties = kept
	if total_paid > 0:
		state.total_patent_income += total_paid
		state.cash += total_paid
		state.total_revenue += total_paid
		state.record_ledger("other_operating_rev", total_paid)
		events.append({
			"type": "patent_royalty",
			"room": "lab",
			"title": "自研专利版税到账",
			"amount": total_paid,
			"text": "对外技术授权本月收回专利版税 ¥%d（%d 项合约持续创收）！" % [total_paid, paid_count],
		})
	return total_paid


static func post_launch_gain(prod: Dictionary, points: int) -> int:
	# 上市后的改版可以补短板，满分留给首发。旧档已有的 99 分保持不变。
	var score := int(prod.get("weighted_score", 70))
	if score >= 98:
		return 0
	return mini(points, maxi(1, 92 - score))


static func score_gain_text(gain: int) -> String:
	return "评分 +%d" % gain if gain > 0 else "评分不变"


static func packaging_upgrade_cost(state: GameState, prod: Dictionary) -> int:
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	var raw_pk: float = float(base_p) * 14.0 * EstateSim.era_ops_mult(state.year)
	var step_pk: float = 10000.0 if raw_pk >= 200000.0 else 1000.0
	return maxi(10000, int(round(raw_pk / step_pk)) * int(step_pk))


static func upgrade_product_packaging(state: GameState, prod_id: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		if bool(p.get("packaging_upgraded", false)):
			return {"ok": false, "msg": "【%s】已发布过精装典藏改版，建议直接研发下一代 V%d！" % [String(p["name"]), int(p.get("version", 1)) + 1]}
		var cost: int = packaging_upgrade_cost(state, p)
		if state.cash < cost:
			return {"ok": false, "msg": "精装典藏改版投入需 ¥%d，现金不足。" % cost}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		p["packaging_upgraded"] = true
		var old_score: int = int(p.get("weighted_score", 70))
		var gain := post_launch_gain(p, 3)
		p["weighted_score"] = old_score + gain
		if not bool(p.get("acquired_from_rival", false)):
			state.record_premium_threshold_crossing(old_score, int(p["weighted_score"]))
		p["focus_extra_life"] = int(p.get("focus_extra_life", 0)) + 8
		p["launch_hype_months"] = maxi(int(p.get("launch_hype_months", 0)), 3)
		p["launch_hype_boost"] = maxf(float(p.get("launch_hype_boost", 0.0)), 0.14)
		state.add_reputation(2)
		return {"ok": true, "msg": "【%s】精装典藏改版上市（投入 ¥%d），%s（现 %d 分）、寿命 +8 月、焕新热销 3 月（+14%%）！" % [String(p["name"]), cost, score_gain_text(gain), int(p["weighted_score"])]}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func maintenance_patch_label(state: GameState, prod: Dictionary) -> String:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	if state.year >= 2012:
		return "OTA 固件升级" if is_hw else "OTA 云端迭代"
	if state.year >= 2000:
		return "Rev.B 硬件修订" if is_hw else "在线 SP 补丁"
	return "工艺改良版" if is_hw else "软件补丁盘"


static func release_service_pack(state: GameState, data: DataLoader, prod_id: int) -> Dictionary:
	return V38StrategySim.release_service_pack(state, data, prod_id)


static func release_maintenance_patch(state: GameState, prod_id: int) -> Dictionary:
	return V38StrategySim.release_service_pack(state, EstateSim.resolve_data(null), prod_id)


static func protection_tier_info(state: GameState, prod: Dictionary, level: int) -> Dictionary:
	# DOS 经典差异化护城河：软件反盗版加密（序列号 -> 加密狗/云鉴权） vs 硬件品控认证（行业安规 -> 全国联保）
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var lv: int = clampi(level, 0, 2)
	var base_p: int = int(prod.get("base_price", prod.get("sell_price", 800)))
	var ops_m: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	if is_hw:
		if lv == 0:
			return {"level": 0, "name": "出厂常规检验", "cost": 0, "trust_bonus": 0.0, "tender_bonus": 0.0, "desc": "基础出厂质检，无额外渠道认证加成"}
		if lv == 1:
			var c1h: int = maxi(5000, int(round(float(base_p) * 5.5 * ops_m / 500.0)) * 500)
			return {"level": 1, "name": "安规质检认证", "cost": c1h, "trust_bonus": 0.05, "tender_bonus": 0.04, "desc": "返修损耗 -60% · 渠道信任销量 +5% · 政企招标 +4%"}
		var c2h: int = maxi(9000, int(round(float(base_p) * 9.5 * ops_m / 500.0)) * 500)
		return {"level": 2, "name": "全国联保认证", "cost": c2h, "trust_bonus": 0.10, "tender_bonus": 0.08, "desc": "返修损耗归零 · 渠道信任销量 +10% · 政企招标 +8% · 声望 +2"}
	if lv == 0:
		return {"level": 0, "name": "未加密裸版", "cost": 0, "piracy_cut": 0.0, "tender_bonus": 0.0, "desc": "热门正版软件易遭街边盗版拷贝分流"}
	if lv == 1:
		var c1s: int = maxi(4000, int(round(float(base_p) * 5.0 * ops_m / 500.0)) * 500)
		var nm1: String = "软盘密钥校验" if (state != null and state.year < 1998) else ("序列号激活" if (state != null and state.year < 2012) else "本地授权校验")
		return {"level": 1, "name": nm1, "cost": c1s, "piracy_cut": 0.60, "tender_bonus": 0.03, "desc": "削减 60% 盗版分流损耗 · 政企采购信任 +3%"}
	var c2s: int = maxi(8000, int(round(float(base_p) * 9.0 * ops_m / 500.0)) * 500)
	var nm2: String = "硬件加密狗" if (state != null and state.year < 2000) else ("光盘联网加密" if (state != null and state.year < 2012) else "云端账号鉴权")
	return {"level": 2, "name": nm2, "cost": c2s, "piracy_cut": 0.92, "tender_bonus": 0.08, "desc": "削减 92% 盗版分流损耗 · 政企采购溢价 +8% · 声望 +2"}


static func upgrade_product_protection(state: GameState, prod_id: int) -> Dictionary:
	for p in state.own_products:
		if int(p.get("id", -1)) != prod_id:
			continue
		var cur_lv: int = clampi(int(p.get("protection_level", 0)), 0, 2)
		if cur_lv >= 2:
			return {"ok": false, "msg": "【%s】已达到最高防护/认证等级 Lv.2。" % String(p.get("name", ""))}
		var nxt_lv: int = cur_lv + 1
		var info: Dictionary = protection_tier_info(state, p, nxt_lv)
		var cost: int = int(info.get("cost", 5000))
		if state.cash < cost:
			return {"ok": false, "msg": "升级「%s」需投入 ¥%d，现金不足。" % [String(info["name"]), cost]}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		p["protection_level"] = nxt_lv
		state.add_reputation(2 if nxt_lv == 2 else 1)
		return {
			"ok": true,
			"msg": "【%s】已升级为「%s」Lv.%d（支出 ¥%d）：%s！" % [
				String(p["name"]), String(info["name"]), nxt_lv, cost, String(info["desc"])
			],
			"cost": cost,
			"protection_level": nxt_lv,
		}
	return {"ok": false, "msg": "未找到该自研产品。"}


static func product_piracy_and_defect_drag(state: GameState, prod: Dictionary) -> Dictionary:
	var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
	var prot_lv: int = clampi(int(prod.get("protection_level", 0)), 0, 2)
	var prot_info: Dictionary = protection_tier_info(state, prod, prot_lv)
	var bugs: int = clampi(int(prod.get("bug_risk", 0)), 0, 65)
	var defect_pct: float = 0.0
	if bugs >= 14:
		defect_pct = clampf(float(bugs - 10) * 0.0032, 0.0, 0.14)
	if is_hw:
		if prot_lv == 1:
			defect_pct *= 0.40
		elif prot_lv >= 2:
			defect_pct = 0.0
		var trust_b: float = float(prot_info.get("trust_bonus", 0.0))
		var lbl_h: String = "返修损耗 -%d%%" % int(round(defect_pct * 100.0)) if defect_pct >= 0.01 else ("品控加成 +%d%%" % int(round(trust_b * 100.0)) if trust_b > 0.0 else "品控平稳")
		return {
			"piracy_pct": 0.0,
			"defect_pct": defect_pct,
			"trust_bonus": trust_b,
			"tender_bonus": float(prot_info.get("tender_bonus", 0.0)),
			"net_mult": clampf(1.0 + trust_b - defect_pct, 0.80, 1.12),
			"prot_name": String(prot_info["name"]),
			"status_label": lbl_h,
		}
	# 软件盗版分流：订阅制 SaaS 云端鉴权零盗版；盒装买断软件（尤其 1986-2012 实体盘时代）受街边盗版冲击
	var piracy_pct: float = 0.0
	var age_m: int = int(prod.get("age_months", 0))
	var sold_tot: int = int(prod.get("total_sold", 0))
	var score: int = int(prod.get("weighted_score", 60))
	if String(prod.get("business_model", "buyout")) != "saas" and age_m >= 2 and score >= 65 and sold_tot >= 35:
		var era_piracy_base: float = 0.12 if (state != null and state.year <= 2012) else 0.05
		var pop_scale: float = clampf(0.65 + float(score - 65) * 0.012 + float(mini(300, sold_tot)) / 1000.0, 0.65, 1.25)
		var cut: float = float(prot_info.get("piracy_cut", 0.0))
		var plat_pm: float = float(tech_platform_bonuses(state, "software").get("piracy_mult", 1.0))
		piracy_pct = clampf(era_piracy_base * pop_scale * (1.0 - cut) * plat_pm, 0.0, 0.15)
	var total_drag: float = clampf(piracy_pct + defect_pct, 0.0, 0.22)
	var lbl_s: String = ""
	if piracy_pct >= 0.03 and defect_pct >= 0.02:
		lbl_s = "盗版 -%d%% · Bug -%d%%" % [int(round(piracy_pct * 100.0)), int(round(defect_pct * 100.0))]
	elif piracy_pct >= 0.03:
		lbl_s = "盗版分流 -%d%%" % int(round(piracy_pct * 100.0))
	elif defect_pct >= 0.02:
		lbl_s = "Bug 退货 -%d%%" % int(round(defect_pct * 100.0))
	else:
		lbl_s = "正版护航" if prot_lv >= 1 else "口碑平稳"
	return {
		"piracy_pct": piracy_pct,
		"defect_pct": defect_pct,
		"trust_bonus": 0.0,
		"tender_bonus": float(prot_info.get("tender_bonus", 0.0)),
		"net_mult": clampf(1.0 - total_drag, 0.78, 1.0),
		"prot_name": String(prot_info["name"]),
		"status_label": lbl_s,
	}


static func own_product_competitiveness(state: GameState, _data: DataLoader, prod: Dictionary) -> Dictionary:
	# 自研产品综合竞争力引擎：产品力(品质/防护/补丁/改版) + 性价比(定价对比基准与对手) + 品牌渠道势能(热度/渠道/生态)
	var cat_id: int = int(prod.get("category_id", 0))
	var score: int = int(prod.get("weighted_score", 65))
	var sell_p: int = maxi(1, int(prod.get("sell_price", 1000)))
	var base_p: int = maxi(1, int(prod.get("base_price", sell_p)))
	var age_m: int = int(prod.get("age_months", 0))
	var max_life: int = product_max_life(prod, state.year)
	var is_obs: bool = bool(prod.get("obsolete", age_m >= product_obsolete_age(max_life)))

	var comp: Dictionary = RivalAiSim.category_competition_info(state, cat_id, score, sell_p)
	var r_cnt: int = int(comp.get("rival_count", 0))
	var top_rq: int = int(comp.get("top_rival_quality", 0))
	var share_pct: int = int(comp.get("share_pct", 50))
	var q_delta: int = (score - top_rq) if r_cnt > 0 else (score - clampi(52 + state.turn_index / 24, 52, 78))

	var drag: Dictionary = product_piracy_and_defect_drag(state, prod)
	var drag_loss: float = float(drag.get("piracy_pct", 0.0)) + float(drag.get("defect_pct", 0.0))
	var prot_lv: int = clampi(int(prod.get("protection_level", 0)), 0, 2)
	var ver: int = maxi(1, int(prod.get("version", 1)))

	# 1. 产品力 (0..100)
	var prod_f: float = float(score)
	prod_f += clampf(float(q_delta) * 0.65, -10.0, 10.0)
	prod_f += float(prot_lv) * 2.5
	if bool(prod.get("packaging_upgraded", false)):
		prod_f += 2.0
	if bool(prod.get("sp_patched", false)):
		prod_f += 2.0
	prod_f -= drag_loss * 70.0
	if is_obs:
		prod_f -= 14.0
	var prod_idx: int = clampi(int(round(prod_f)), 18, 100)

	# 2. 性价比 (0..100)
	var ratio: float = float(sell_p) / float(base_p)
	var val_f: float = 82.0 - (ratio - 1.0) * 85.0
	if ratio > 1.18:
		val_f -= (ratio - 1.18) * 65.0
	elif ratio < 0.96:
		val_f += minf(12.0, (0.96 - ratio) * 45.0)
	var avg_rp: int = int(comp.get("avg_rival_price", 0))
	if r_cnt > 0 and avg_rp > 0:
		var vs_rv_p: float = float(sell_p) / float(avg_rp)
		val_f += clampf((1.05 - vs_rv_p) * 24.0, -10.0, 10.0)
	var value_idx: int = clampi(int(round(val_f)), 20, 100)

	# 3. 品牌与渠道势能 (0..100)
	var aw: float = float(prod.get("awareness", 45.0))
	var ch_idx: int = clampi(int(prod.get("sales_channel", 0)), 0, 2)
	var suite_map: Dictionary = active_product_suites(state).get("cat_bonus_map", {}) as Dictionary
	var has_suite: bool = float(suite_map.get(cat_id, 0.0)) > 0.0
	var has_eco: bool = bool(MarketSim.ecosystem_synergy_info(state).get("active", false))
	var brand_f: float = 28.0 + aw * 0.48 + float(ch_idx) * 7.0 + float(state.company_ad_tier) * 4.5 + float(mini(3, ver - 1)) * 3.5
	if has_suite:
		brand_f += 7.0
	if has_eco:
		brand_f += 5.0
	if not state.distributors.is_empty():
		brand_f += minf(10.0, float(state.distributors.size()) * 2.5)
	var brand_idx: int = clampi(int(round(brand_f)), 20, 100)

	var index: int = clampi(int(round(float(prod_idx) * 0.50 + float(value_idx) * 0.25 + float(brand_idx) * 0.25)), 15, 100)
	var tier: String = "even"
	var label: String = "旗鼓相当"
	var price_tol_bonus: float = 0.0
	var demand_mult: float = 1.00
	var order_weight: float = 1.20
	var dist_pull_mult: float = 0.88
	if not is_obs and index >= 80 and (r_cnt == 0 or share_pct >= 50 or q_delta >= 4):
		tier = "leader"
		label = "品类领跑"
		price_tol_bonus = 0.09
		demand_mult = 1.12
		order_weight = 2.60
		dist_pull_mult = 1.28
	elif not is_obs and index >= 66:
		tier = "strong"
		label = "强势角逐"
		price_tol_bonus = 0.04
		demand_mult = 1.04
		order_weight = 1.80
		dist_pull_mult = 1.06
	elif index < 52 or is_obs:
		tier = "under_pressure"
		label = "承压待改"
		price_tol_bonus = -0.02
		demand_mult = 0.90
		order_weight = 0.75
		dist_pull_mult = 0.60

	# 精准 1 行短板诊断与行动指引
	var advice: String = ""
	if is_obs:
		advice = "产品已老化，建议研发下一代或限时清仓回笼现金" if active_project_for_category(state, cat_id).is_empty() else "下一代正在研发，建议限时清仓回笼现金"
	elif drag_loss >= 0.04:
		advice = "%s，建议在【研发→自研图鉴】升级加密/认证或发补丁" % String(drag.get("status_label", "存在盗版或缺陷损耗"))
	elif ratio > 1.18 + price_tol_bonus:
		advice = "当前溢价偏高（公允价 %.0f%%），建议回调公允价拉动转化" % (ratio * 100.0)
	elif r_cnt > 0 and q_delta <= -4:
		advice = "评分落后榜首 %s %d 分，建议发补丁或精装改版" % [String(comp.get("top_rival_name", "友商")), -q_delta]
	elif aw < 48.0:
		advice = "市场热度偏低（%d），建议开启广宣或办发布会打响口碑" % int(round(aw))
	elif tier == "leader":
		var leader_cost_r: float = float(maxi(1, int(prod.get("unit_cost", 200)))) / float(maxi(1, base_p))
		var leader_fee_r: float = float((MarketSim.SALES_CHANNELS[ch_idx] as Dictionary).get("fee_rate", 0.0))
		advice = "已确立品类领跑：最优售价可上探至公允价 %d%%（定价权）、压制同赛道友商 -24%% 销量，适合扩招下游代理商放量！" % int(round(MarketSim.best_price_ratio(1.15 + price_tol_bonus, leader_cost_r, leader_fee_r) * 100.0))
	else:
		advice = "表现稳健，补齐软硬生态/行业套装或拓展下游代理商可冲击品类领跑"

	return {
		"index": index,
		"tier": tier,
		"label": label,
		"prod_idx": prod_idx,
		"value_idx": value_idx,
		"brand_idx": brand_idx,
		"q_delta": q_delta,
		"share_pct": share_pct,
		"rival_count": r_cnt,
		"top_rival_name": String(comp.get("top_rival_name", "")),
		"top_rival_quality": top_rq,
		"price_tol_bonus": price_tol_bonus,
		"demand_mult": demand_mult,
		"order_weight": order_weight,
		"dist_pull_mult": dist_pull_mult,
		"advice": advice,
	}
