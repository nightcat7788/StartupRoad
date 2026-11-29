extends RefCounted

const ICON_PATHS := {
	"dashboard": "res://assets/ui/dashboard.svg",
	"projects": "res://assets/ui/projects.svg",
	"research": "res://assets/ui/research.svg",
	"market": "res://assets/ui/market.svg",
	"talent": "res://assets/ui/talent.svg",
	"estate": "res://assets/ui/estate.svg",
	"finance": "res://assets/ui/finance.svg",
	"report": "res://assets/ui/report.svg",
	"save": "res://assets/ui/save.svg",
	"advance": "res://assets/ui/advance.svg"
}

static func icon(id: String) -> Texture2D:
	if not ICON_PATHS.has(id):
		return null
	return load(String(ICON_PATHS[id])) as Texture2D

static func action_icon(action: String, payload: String = "") -> String:
	if action == "goto":
		return payload if ICON_PATHS.has(payload) else "dashboard"
	match action:
		"save", "export_backup", "import_backup":
			return "save"
		"advance":
			return "advance"
		"project":
			return "projects"
		"research", "release", "produce", "update_product", "price", "specialty":
			return "research"
		"deliver", "restock", "sign_agency", "advertise", "negotiate", "renew", "bulk":
			return "market"
		"hire", "hire_role", "train", "department", "department_budget":
			return "talent"
		"buy_property", "sell_property", "maintain_property", "upgrade_office":
			return "estate"
		"loan", "repay", "collect_receivable":
			return "finance"
		"report", "claim_achievement":
			return "report"
	return ""
