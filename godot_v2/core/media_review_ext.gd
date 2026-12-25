class_name MediaReviewExt
extends RefCounted

# v3.7 4 档科技媒体点评词库扩展（24 条主题短评 + 4 条跨洋管制敞口，零感叹号）。
# 优先级：T6 自主芯片栈 > T7 跨洋管制 > T1 中美联合研发 > T2/T3 SaaS > T4/T5 跨代 > 默认。

const THEME_LINES: Dictionary = {
	"T1": {
		"m_top": "%s盛赞：北京和湾区两支团队接力开发，%s做到本代最高水准，时差没有拖慢这款产品。",
		"m_hi": "%s评测：湾区写底层，北京做本地化，分工清楚，%s实测领先同价位对手一截。",
		"m_mid": "%s短评：湾区团队带来了新的开发习惯，%s进步明显，个别本地化细节还要再磨。",
		"m_low": "%s简评：两地合作刚起步，%s尚可，沟通成本还看得出来，下一版值得等。",
	},
	"T2": {
		"m_top": "%s盛赞：订阅一年多，续费率仍居同类前列。%s每月都有更新，这笔月费花得值。",
		"m_hi": "%s评测：首年包定价克制，第二年起月费合理，%s持续迭代，企业客户续约意愿强。",
		"m_mid": "%s短评：按月付费比一次买断门槛低，小公司愿意先试，%s够用，续费稳定。",
		"m_low": "%s简评：订阅版刚上线，功能不多但更新勤，适合愿意陪产品一起长大的用户。",
	},
	"T3": {
		"m_top": "%s点评：这款当年被本刊盛赞的产品已停更半年，老用户开始成批退订，口碑在往下走。",
		"m_hi": "%s评测：版本隐患迟迟没修，月流失明显上升，再拖一个季度，订户池可能缩掉三成。",
		"m_mid": "%s短评：月费没涨，服务却慢了，客服排队要两天，已有老用户转投同类产品。",
		"m_low": "%s简评：上线半年三次大故障，月费照收，退订理由里写得最多的是「不稳定」。",
	},
	"T4": {
		"m_top": "%s盛赞：放在上一代，这是无可挑剔的产品。可行业已经换代，%s再好也盖不住架构老化。",
		"m_hi": "%s评测：%s依旧扎实，跑在新一代平台上却明显吃力，建议厂商尽快推出换代版本。",
		"m_mid": "%s短评：老架构的最后一个版本，%s尚可，适合预算有限、不急着换代的客户。",
		"m_low": "%s简评：上一代技术的收尾之作，能用，但不建议新客户采购。",
	},
	"T5": {
		"m_top": "%s盛赞：新一代架构的头一批产品里，%s的%s拉开了明显差距，换代窗口被它抢先占住。",
		"m_hi": "%s评测：换代后的第一款就把%s拉到新水平，老对手的在售型号一夜之间显得过时。",
		"m_mid": "%s短评：新一代入门款，%s已经超过上一代旗舰，价格还便宜一截。",
		"m_low": "%s简评：新代际的试水之作，%s有亮点，整体还要打磨。",
	},
	"T6": {
		"m_top": "%s盛赞：从指令集到封装全部自主，%s不输进口旗舰，断供传闻对它已经不构成威胁。",
		"m_hi": "%s评测：国产芯片栈第一次在%s上追平进口方案，政企采购清单可以放心写上它。",
		"m_mid": "%s短评：自主芯片版本价格略高，%s够用，好在交期稳定，不用再看海外排产。",
		"m_low": "%s简评：国产芯片栈的早期版本，生态适配还不全，主流业务能跑通。",
	},
	"T7": {
		"m_top": "%s盛赞：训练框架出自湾区实验室，%s领先同代，只是跨洋管制一旦收紧，供货会先受影响。",
		"m_hi": "%s评测：%s实测出色，但核心算子仍在湾区维护，采购方普遍要求附上本地化备份方案。",
		"m_mid": "%s短评：性能不差，价格也合适，政企客户问得最多的一句是「断了怎么办」。",
		"m_low": "%s简评：功能齐全，跨洋依赖偏重，建议厂商公开本地替代时间表。",
	},
}

const DEFAULT_LINES: Dictionary = {
	"m_top": "%s盛赞：%s达到本代顶尖水准，在中关村同赛道拉开身位。",
	"m_hi": "%s评测：%s表现突出，具备冲击赛道前列的产品力。",
	"m_mid": "%s短评：整体水准扎实，%s尤为突出，性价比受渠道认可。",
	"m_low": "%s简评：已具备商用交付能力，建议下代强化主程配置与研发投入。",
}


static func format_media_review(
	state: GameState,
	prod_name: String,
	cat_id: int,
	media_name: String,
	tier_key: String,
	best_dim_nm: String,
	is_sv_relayed: bool = false,
	is_saas_mature: bool = false,
	saas_healthy: bool = true,
	is_old_gen: bool = false,
	is_new_gen_pioneer: bool = false
) -> String:
	var tk: String = tier_key if tier_key in ["m_top", "m_hi", "m_mid", "m_low"] else "m_mid"
	var theme_id: String = ""
	if state != null:
		if state.year >= 2018 and state.rd_tech_platforms.has("domestic_silicon") and cat_id in [9, 15, 16, 18, 20]:
			theme_id = "T6"
		elif state.year >= 2018 and state.rd_tech_platforms.has("sv_ai_kernel") and not state.rd_tech_platforms.has("domestic_silicon") and cat_id in [6, 19, 20]:
			theme_id = "T7"
		elif is_sv_relayed and state.sv_opened:
			theme_id = "T1"
		elif is_saas_mature:
			theme_id = "T2" if saas_healthy else "T3"
		elif is_old_gen:
			theme_id = "T4"
		elif is_new_gen_pioneer:
			theme_id = "T5"
	if theme_id.is_empty():
		var d_tmpl: String = String(DEFAULT_LINES[tk])
		return (d_tmpl % [media_name]) if tk == "m_low" else (d_tmpl % [media_name, best_dim_nm])
	var tmpl: String = String((THEME_LINES[theme_id] as Dictionary)[tk])
	if theme_id == "T5" and tk == "m_top":
		return tmpl % [media_name, prod_name, best_dim_nm]
	if theme_id == "T3":
		return tmpl % [media_name]
	if theme_id == "T2" and tk == "m_low":
		return tmpl % [media_name]
	if theme_id == "T4" and tk == "m_low":
		return tmpl % [media_name]
	if theme_id == "T6" and tk == "m_low":
		return tmpl % [media_name]
	if theme_id == "T7" and tk in ["m_mid", "m_low"]:
		return tmpl % [media_name]
	return tmpl % [media_name, best_dim_nm]
