class_name EndgameChronicle
extends RefCounted

# v3.7 叙事引擎：6 项终局扩展称号、6 段 43 年编年史结语、8 条 2027+ 无尽快讯、
# 15 拐点《中关村商报》风向吹风与 15 封五主角跨洋专属来信（全文零感叹号、零 AI 腔）。

const WIND_FORECASTS: Array = [
	{"ym": 199208, "t3": "外贸口有人说，韩国的存储器以后可能不用经香港转手了。", "t2": "两家外贸公司在打听首尔的工厂地址。转口商开始降价清库存。", "t0": "两国正式建交。韩系器件可以直接采购。", "t1_post": "上月起韩系器件可以直采。转口那 8% 加价没了，几家经港转手的贸易行开始找新生意。", "has_t4": false},
	{"ym": 199401, "t3": "调剂中心的人说，明年可能只剩一个汇率。", "t2": "全会文件写到了外汇体制改革。几家外贸公司提前结汇。", "t0": "央行公告：1 月 1 日起官方汇率与调剂汇率并轨。", "t1_post": "并轨第一个月，官方汇率从五块八调到八块七。进口贵了，出口的账第一次算得过来。", "has_t4": true},
	{"ym": 199708, "t3": "做东南亚生意的朋友说，泰国的银行在到处找美元。", "t2": "曼谷几家财务公司停业，东南亚客户开始拖款。", "t0": "泰国放弃固定汇率，泰铢当天跌了一成多。", "t1_post": "风暴从曼谷刮到首尔。东南亚的订单少了近两成，日韩器件反而便宜了三成多。", "has_t4": true},
	{"ym": 199807, "t3": "电子街上传，南边几个口岸最近查得紧。", "t2": "两家卖低价显卡的柜台上礼拜没进到货。", "t0": "全国打击走私工作会议即将召开。", "t1_post": "打私一个月，电子街关了十几家柜台。有发票的货卖得动了。", "has_t4": true},
	{"ym": 200006, "t3": "北美科技板又创新高。有人说这是最后一次。", "t2": "北美科技板一个月跌去两成多，湾区开始有公司裁员。", "t0": "北美央行再次加息。市场判断，估值回不去了。", "t1_post": "帕洛阿托的写字楼空出来不少，房东第一次主动谈价。", "has_t4": true},
	{"ym": 200111, "t3": "入世谈判据说到了最后一轮。", "t2": "日内瓦的工作组会议通过了入世文件。", "t0": "世贸组织部长级会议通过中国加入的决定。", "t1_post": "关税表换了新版本。进口器件便宜了，出口少交三个点。", "has_t4": true},
	{"ym": 200507, "t3": "海外媒体又在说人民币要升值。", "t2": "几家银行的远期结汇报价开始变了。", "t0": "央行公告：改为参考一篮子货币调节，对美元一次升值约 2%。", "t1_post": "汇改一个月，出口单的人民币回款少了一截。厂长说，废品率得再降。", "has_t4": true},
	{"ym": 200810, "t3": "北美两家房贷机构要被接管的说法越来越多。", "t2": "一家百年投行申请破产保护，北美订单开始延期。", "t0": "多国央行联合降息，国内出台扩大内需措施。", "t1_post": "欧美订单少了四分之一。拉美和中东的单子没怎么掉。", "has_t4": true},
	{"ym": 201106, "t3": "北美有几家中国公司被做空机构点名。", "t2": "又有两家停牌。投行的朋友说，下一批名单已经在写了。", "t0": "北美证券监管机构发布投资者提示，提醒注意借壳上市公司的风险。", "t1_post": "这一季，北美又有数家中国公司停牌或退市。账干净的公司，股价反而稳住了。", "has_t4": true},
	{"ym": 201503, "t3": "杭州在报一个跨境电商试点方案。", "t2": "几家物流公司在海外找仓库。", "t0": "国务院批复设立杭州跨境电商综合试验区。", "t1_post": "第一批海外仓开始收货。客户下单，第二天就能收到。", "has_t4": true},
	{"ym": 201508, "t3": "市场在猜中间价会不会放开。", "t2": "离岸价和在岸价的差越拉越大。", "t0": "央行完善中间价报价机制，当日中间价下调近 2%。", "t1_post": "一周之内，人民币贬了三个点左右。出口回款多了一截，进口器件的账要重算。", "has_t4": false},
	{"ym": 201807, "t3": "北美公布了一份加征关税的清单草案，里面有电子产品。", "t2": "清单定稿，第一批七月初生效。", "t0": "第一批关税生效。北美硬件进口税率升到 22%。", "t1_post": "北美硬件单子的账算不过来了。东南亚的组装厂开始招满员。", "has_t4": true},
	{"ym": 201911, "t3": "投行在问：北美上市的中国公司，要不要回香港再挂一次。", "t2": "一家大型电商公司向香港主板递交了二次上市申请。", "t0": "首家北美上市的中国公司在香港主板完成二次上市。", "t1_post": "双地挂牌的路通了。之后一年，又有几家排队回来。", "has_t4": false},
	{"ym": 202011, "t3": "货代说，空箱子都在北美，回不来。", "t2": "上海到美西的运费比年初翻了一倍多。", "t0": "上海港外锚地排队的船创了新高。", "t1_post": "这一个月，一只箱子到美西涨到四千多美元。长约客户只涨了一半。", "has_t4": true},
	{"ym": 202208, "t3": "北美的摘牌名单越列越长，有人说两边在谈。", "t2": "监管部门表示，审计监管合作谈判有了进展。", "t0": "两国监管机构签署审计监管合作协议。", "t1_post": "摘牌风险暂时缓和。北美科技板上的中国公司，股价当月回了一截。", "has_t4": false},
]

const PROTAG_LETTERS: Array = [
	{"protag": "heir", "ym": 199402, "sender": "香港的关叔", "title": "葵涌的仓钥匙", "body": "并轨了。你那边要是想往外走货，我在葵涌的仓和相熟的报关行可以借你用。头一年不收管理费，第二年按行价算。你父亲当年帮过我，这个人情我记着。", "flag": "letter_heir_1994"},
	{"protag": "heir", "ym": 200005, "sender": "香港的关叔", "title": "湾区先租别买", "body": "我侄子在湾区做商铺中介，说帕洛阿托这两个月退租的公司排着队。他让我带句话：别急着买，先租，房东现在什么条件都肯谈。去不去你定，要去的话他陪你看楼。", "flag": "letter_heir_2000"},
	{"protag": "heir", "ym": 201806, "sender": "香港的关叔", "title": "东南亚组装厂", "body": "转口这条路我走了三十年，规矩一年比一年细。我在东南亚有一间组装厂，最后一道工序可以放在那里做，原产地按规矩办，单证你自己的人来做，我只出地方。", "flag": "letter_heir_2018"},
	{"protag": "speculator", "ym": 199402, "sender": "深圳的黄老板", "title": "外贸公司的门路", "body": "并轨以后汇率就一个数了，以前靠两个价差吃饭的人，这个月都在找新活路。我现在只做实单，接单、出货、结汇，一分钱算一分钱。你那边有好货，我这边有外贸公司的门路。", "flag": "letter_spec_1994"},
	{"protag": "speculator", "ym": 200005, "sender": "深圳的黄老板", "title": "别人割肉时手里有钱", "body": "北美科技板跌成这样，有人说是坑，我说是价。不过价还没到底。楼别买，先租个小的占位置，等明年后年再看。我在股市里学到的就这一句：别人割肉的时候，你手里得有钱。", "flag": "letter_spec_2000"},
	{"protag": "speculator", "ym": 201105, "sender": "深圳的黄老板", "title": "别乱，账上留钱", "body": "做空这帮人，跟当年电子市场里压价的是一路人：先放消息，再等你自己乱。你别乱就行。账上留够钱，该回购的时候手不要软。", "flag": "letter_spec_2011"},
	{"protag": "researcher", "ym": 199402, "sender": "所里的郑工", "title": "压箱底的板卡专利", "body": "所里有几项板卡设计的专利一直压在柜子里，现在允许转让给企业了。你们出口的板子要是用得上，我帮你问问价。所里的意思是，与其放着过期，不如让它们出去挣点钱。", "flag": "letter_res_1994"},
	{"protag": "researcher", "ym": 200005, "sender": "所里的郑工", "title": "访问学者名额", "body": "斯坦湾那边的开源研究院在招访问学者，所里今年有两个名额。我倒觉得现在去正好，人家闲下来了，肯坐下来跟你聊。你要是开湾区的实验室，我可以推荐一个学生过去。", "flag": "letter_res_2000"},
	{"protag": "researcher", "ym": 201806, "sender": "所里的郑工", "title": "一九九八年的指令集资料", "body": "断供这件事，所里二十年前就有人想到过。当年那套指令集方案的资料还在资料室，没人看。我退休前去翻了一遍，有一半还能用。你要的话，我把复印件寄过来。", "flag": "letter_res_2018"},
	{"protag": "tsinghua", "ym": 199402, "sender": "导师周教授", "title": "三个懂英语的实习生", "body": "系里今年有三个学生想去你那里实习，都是做中文排版的，英语也好。你们要往外卖软件，说明书和界面得有人翻，他们可以跟着一起做。", "flag": "letter_thu_1994"},
	{"protag": "tsinghua", "ym": 200005, "sender": "师兄李一舟", "title": "帕洛阿托的编译器组", "body": "公司账上的钱撑到年底。组里八个人，有五个在想回国的事。你要是来湾区，我可以带两个人过去，都是做编译器的。你要是不来，我可能自己回北京了。", "flag": "letter_thu_2000"},
	{"protag": "tsinghua", "ym": 201806, "sender": "师兄李一舟", "title": "想回北京做底层", "body": "湾区这边现在什么都要查，我们组的项目暂停了，护照上的签证还剩一年。我想回北京做点自己的东西，做底层的，不受别人卡的那种。你那边还缺人吗？", "flag": "letter_thu_2018"},
	{"protag": "comeback", "ym": 199402, "sender": "信贷科老钱", "title": "别拿短贷垫长款", "body": "外贸那边结汇慢，回款要压一两个月，别拿短贷去垫长款。九二年你就栽在这上面，这回别再来一次。", "flag": "letter_cb_1994"},
	{"protag": "comeback", "ym": 200005, "sender": "信贷科老钱", "title": "别借钱去湾区", "body": "我见过三回泡沫了，每回都有人说这回不一样。去湾区可以，别借钱去。你账上的钱要是撑不过十八个月，就先租个车库，楼以后有的是。", "flag": "letter_cb_2000"},
	{"protag": "comeback", "ym": 201105, "sender": "信贷科老钱", "title": "把账从头对一遍", "body": "北美那边做空的报告我看了几份，路数跟当年追我债的人一样：先找你最虚的那一处，然后往死里打。你把自己的账从头对一遍，哪一条是真的，先处理哪一条。假的那些，他们打不动你。", "flag": "letter_cb_2011"},
]

const ENDLESS_DISPATCHES: Array = [
	{"id": "endless_v37_edge_model_appliance", "title": "冰箱里装了推理芯片", "base": "海淀几家家电厂开始在冰箱和空调里装本地推理芯片，断网也能听懂指令。", "cond": "ai"},
	{"id": "endless_v37_satellite_terminal", "title": "卫星终端下乡", "base": "低轨卫星宽带的家用终端降到一台手机的价格，山区的乡镇卫生院第一次开了远程门诊。", "cond": "comm"},
	{"id": "endless_v37_old_street_museum", "title": "老街变成了博物馆", "base": "电子一条街的旧址挂牌成了产业博物馆，第一展厅放着八十年代柜台的老照片。", "cond": "start84"},
	{"id": "endless_v37_robot_retrofit", "title": "老厂房里的机器人", "base": "北五环外几座老厂房改成了机器人试产线，一条线上的工人从四十个减到六个，另外三十四个去学了运维。", "cond": "factory"},
	{"id": "endless_v37_solid_battery", "title": "笔记本一周充一次电", "base": "固态电池中试线投产，样机笔记本一次充满能用一周。电池厂的人说，量产要看良率，和当年做主板一个道理。", "cond": ""},
	{"id": "endless_v37_data_corridor", "title": "跨境数据有了新规", "base": "新一版跨境数据流动规则落地，企业数据出境改为分级备案。", "cond": "export3"},
	{"id": "endless_v37_founders_retire", "title": "第一代创业者退休了", "base": "1984 年那一批在中关村开公司的人，陆续办了退休。", "cond": "veteran"},
	{"id": "endless_v37_quantum_cloud", "title": "量子计算机可以租了", "base": "一台量子计算原型机开放云端试用，按分钟计费，排队要等两个礼拜。研究院的人说，十年后再看它有没有用。", "cond": "ai_node"},
]


static func _ym_add_months(ym: int, delta_m: int) -> int:
	var y: int = int(ym / 100)
	var m: int = (ym % 100) - 1 + delta_m
	y += int(floor(float(m) / 12.0))
	var mm: int = posmod(m, 12) + 1
	return y * 100 + mm


static func evaluate_ex_tag(state: GameState, grade: String, archetype_tag: String) -> Dictionary:
	var ex_tag: String = ""
	var ex_line: String = ""
	if state != null and not state.bankrupt:
		if state.npc_difficulty == "hardcore" and state.start_year <= 1984 and state.completed_43_years and grade in ["SS", "SSS"]:
			ex_tag = "硬核传奇开山人"
			ex_line = "对手从 1986 年起就没有让过你。四十三年后，名人堂这一页写的是你的名字。"
		elif state.short_wars_won >= 1 and state.listing_venue in ["na", "dual"]:
			ex_tag = "华尔街反杀王"
			var sfirm: String = String(state.short_war.get("seller_name", "做空机构"))
			ex_line = "%s押你会跌，最后平仓离场的是他们。股价只回到战前，公司一直还在那块板上。" % sfirm
		elif OperationsSim.full_stack_domestic(state):
			ex_tag = "全栈自主孤勇者"
			ex_line = "从指令集到大模型，这条链上的每一环都是自己做的。没拿过一分美元，也没被谁卡住过。"
		elif state.sv_opened and state.sv_relay_launches >= 3 and EstateSim.total_factory_capacity(state) > 0:
			ex_tag = "跨洋双城制造家"
			ex_line = "湾区出图纸，海淀出货。%d 款产品在两座城市之间走完了一个来回。" % state.sv_relay_launches
		elif GlobalTradeSim.export_open_count(state) >= 4 and state.q4_overseas_best_ratio >= 0.50 and state.trade_settled_batches >= 40:
			ex_tag = "黑五跨境大卖家"
			ex_line = "%d 批货漂过大洋。最好的那个年底，北美仓库在一个周末出空了。" % state.trade_settled_batches
		elif OperationsSim.saas_mrr_share_12m(state) >= 0.25 and OperationsSim.active_saas_count(state) >= 2:
			ex_tag = "云端订阅长跑者"
			ex_line = "软件不再装进盒子里卖。到 2026 年底，%d 家客户每个月按时续费。" % OperationsSim.total_saas_subs(state)
	var promote: bool = (archetype_tag in ["稳健开拓派", "中关村渠道能手"]) and not ex_tag.is_empty()
	return {"archetype_ex_tag": ex_tag, "archetype_ex_line": ex_line, "headline_promote": promote}


static func build_chronicle_closers(state: GameState, grade: String) -> String:
	if state == null or state.bankrupt:
		return ""
	var paras: Array[String] = []
	if state.npc_difficulty in ["challenge", "hardcore"] and state.completed_43_years:
		var dlbl: String = "硬核" if state.npc_difficulty == "hardcore" else "挑战"
		paras.append("这一局开在%s难度。银行的利息高一档，对手的新品好一截。四十三年下来，公司还在，评级 %s。" % [dlbl, grade])
	if state.short_wars_won >= 1 and paras.size() < 3:
		var sf: String = String(state.short_war.get("seller_name", "做空机构"))
		var pre_p: float = float(state.short_war.get("pre60_price", 60.0))
		paras.append("%s曾发布报告狙击本公司。空头平仓那天，股价回到 ¥%.2f，没有多涨一分。董事会的纪要里只记了一句：账经得起查。" % [sf, pre_p])
	if state.rd_tech_platforms.has("domestic_silicon") and paras.size() < 3:
		paras.append("自主指令集和先进封装那一关过了。那以后断供的名单一年比一年长，核心产线没有停过一天产。政企招标的评分表上，「自主可控」那一栏每次都拿满分。")
	if state.sv_opened and paras.size() < 3:
		paras.append("公司在帕洛阿托落下脚。两地差着十五六个小时，邮件总在对方睡着的时候到。这些年里，湾区实验室出了 %d 张蓝图，%d 款在海淀的车间里量产。" % [state.sv_blueprints_done, state.sv_relay_launches])
	if state.trade_settled_batches >= 10 and paras.size() < 3:
		paras.append("从第一批货经外贸公司出口算起，公司一共结了 %d 批跨洋货，开过 %d 个节点。单证核对表一直贴在显示器边上。" % [state.trade_settled_batches, GlobalTradeSim.export_open_count(state)])
	var subs_n: int = OperationsSim.total_saas_subs(state)
	if subs_n > 0 and paras.size() < 3:
		paras.append("公司把软件从盒子里拿出来，改成按月收费。到收官时仍有 %d 家客户每月续费，研发组再没断过更新。" % subs_n)
	if paras.is_empty():
		return ""
	return "\n\n四十三年里，还有几件事值得记下来。\n\n" + "\n\n".join(paras)


static func step_monthly_narrative(state: GameState, events: Array) -> void:
	if state == null:
		return
	var ym: int = state.year * 100 + state.month
	# 1. 15 拐点风向吹风（T-3 传闻 / T-2 证实入风声栏，不弹吐司；无同月 T4 时发 T0 定调）
	for wf_v in WIND_FORECASTS:
		var wf: Dictionary = wf_v as Dictionary
		var anchor: int = int(wf["ym"])
		if ym == _ym_add_months(anchor, -3):
			_push_wind_rumor(state, "风声", String(wf["t3"]))
		elif ym == _ym_add_months(anchor, -2):
			_push_wind_rumor(state, "证实", String(wf["t2"]))
		elif ym == anchor and not bool(wf.get("has_t4", false)):
			_push_wind_rumor(state, "定调", String(wf["t0"]))
			events.append({"type": "wind_official", "room": "finance", "title": "《中关村商报》经贸风向", "text": String(wf["t0"])})
		elif ym == _ym_add_months(anchor, 1):
			_push_wind_rumor(state, "复盘", String(wf["t1_post"]))

	# 2. 五主角跨洋专属来信（15 封，入收件箱并附带轻实效，不弹模态、不占 T1/T4 预算）
	for pl_v in PROTAG_LETTERS:
		var pl: Dictionary = pl_v as Dictionary
		if String(pl["protag"]) != state.protagonist_id:
			continue
		if int(pl["ym"]) != ym:
			continue
		var fk: String = String(pl["flag"])
		if state.story_flags.has(fk):
			continue
		state.story_flags[fk] = true
		var body_l: String = String(pl["body"])
		if fk == "letter_heir_1994":
			state.story_flags["hk_waive_until"] = state.turn_index + 12
			body_l += "\n（附赠：未来 12 个月港深节点免出货固定报关管理费。）"
		elif fk == "letter_res_1994" or fk == "letter_res_2018":
			OperationsSim.boost_active_tech_progress(state, 10.0)
			state.add_reputation(1)
			body_l += "\n（附赠：在研科技攻关进度 +10%，行业声望 +1。）"
		elif fk == "letter_thu_1994" or fk == "letter_thu_2000" or fk == "letter_thu_2018":
			state.rd_bonus = minf(GameState.RD_BONUS_CAP, state.rd_bonus + 0.01)
			body_l += "\n（附赠：研发团队协作提速 +1%。）"
		elif fk == "letter_cb_2011" or fk == "letter_spec_2011":
			state.inst_trust = mini(100, state.inst_trust + 3)
			body_l += "\n（附赠：提前核账防风险，机构信任 +3。）"
		else:
			state.add_reputation(1)
		state.add_inbox_message("biz", String(pl["sender"]), String(pl["title"]), body_l, "info")

	# 3. 2027+ 无尽模式《中关村商报》8 条新世代快讯（每年 1 月与 7 月，T0 商报角栏，不计 T1）
	if state.year >= 2027 and (state.month == 1 or state.month == 7):
		var slot: int = ((state.year - 2027) * 2 + (0 if state.month == 1 else 1)) % ENDLESS_DISPATCHES.size()
		var d: Dictionary = ENDLESS_DISPATCHES[slot] as Dictionary
		var body: String = String(d["base"])
		var cond: String = String(d.get("cond", ""))
		if cond == "start84" and state.start_year <= 1984:
			body += "其中一张照片的角落里，能认出%s当年的招牌。" % state.company_name
		elif cond == "factory" and EstateSim.total_factory_capacity(state) > 0:
			body += "%s的工厂报了第二批改造名单。" % state.company_name
		elif cond == "export3" and GlobalTradeSim.export_open_count(state) >= 3:
			body += "%s的合规部是第一批交材料的。" % state.company_name
		elif cond == "ai_node" and state.rd_tech_platforms.has("ai_foundation"):
			body += "%s的算法组申请了第一批机时。" % state.company_name
		_push_wind_rumor(state, "新世代", "%s：%s" % [String(d["title"]), body])


static func push_wind_rumor(state: GameState, tag: String, text: String, kind: String = "wind") -> void:
	if state == null or text.strip_edges().is_empty():
		return
	var ym: int = state.year * 100 + state.month
	for existing_v in state.wind_rumors:
		var ex: Dictionary = existing_v as Dictionary
		if String(ex.get("text", "")) == text and int(ex.get("ym", 0)) == ym:
			return
	state.wind_rumors.append({"ym": ym, "tag": tag, "text": text, "kind": kind, "turn": state.turn_index})
	while state.wind_rumors.size() > 16:
		state.wind_rumors.remove_at(0)


static func _push_wind_rumor(state: GameState, tag: String, text: String) -> void:
	push_wind_rumor(state, tag, text, "wind")
