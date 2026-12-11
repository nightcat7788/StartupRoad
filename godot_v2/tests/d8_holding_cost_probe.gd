extends "res://tests/d7_loan_rate_sens_probe.gd"

# D8-a 阶梯地产持有成本扫档：同一经营 bot、同一 seed，仅改变第 3 栋起年化持有率。
# 复用 D7 的 basic / leveraged / cashonly 路线，并补 basic2（正常两栋）与 four（四栋成就）。


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== D8-a 地产持有成本（单变量 h，固定 seed=77031）==========")
	for h in [0.010, 0.014, 0.018]:
		var arms: Array = [
			{"tag": "basic", "kind": "flat", "r": 0.0065, "bot": "basic", "k": 1.0, "prot": "heir", "mult": 1.0, "h": h},
			{"tag": "basic2", "kind": "flat", "r": 0.0065, "bot": "basic2", "k": 1.0, "prot": "heir", "mult": 1.0, "h": h, "max_buys": 2},
			{"tag": "节制囤楼", "kind": "flat", "r": 0.0065, "bot": "leveraged", "k": 0.7, "prot": "heir", "mult": 1.0, "h": h},
			{"tag": "节制东山", "kind": "flat", "r": 0.0065, "bot": "leveraged", "k": 0.7, "prot": "comeback", "mult": 0.75, "h": h},
			{"tag": "全现金", "kind": "flat", "r": 0.0065, "bot": "cashonly", "k": 1.0, "prot": "heir", "mult": 1.0, "h": h},
			{"tag": "全现金东山", "kind": "flat", "r": 0.0065, "bot": "cashonly", "k": 1.0, "prot": "comeback", "mult": 0.75, "h": h},
			{"tag": "四栋成就", "kind": "flat", "r": 0.0065, "bot": "four", "k": 1.0, "prot": "heir", "mult": 1.0, "h": h, "max_buys": 4},
		]
		var basic_nw: int = -1
		var basic2_nw: int = -1
		var upper_ok: bool = true
		var survival_ok: bool = true
		var four_ok: bool = true
		for arm in arms:
			var out: Dictionary = _run_one(data, arm)
			var tag: String = String(arm["tag"])
			if tag == "basic":
				basic_nw = int(out["nw"])
				continue
			if tag == "basic2":
				basic2_nw = int(out["nw"])
			if tag in ["节制囤楼", "全现金", "节制东山", "全现金东山"]:
				upper_ok = upper_ok and int(out["nw"]) <= int(round(float(basic_nw) * 1.5))
			if tag == "四栋成就":
				four_ok = four_ok and not String(out["end"]).begins_with("破产") and int(out["buys"]) >= 4
			survival_ok = survival_ok and not String(out["end"]).begins_with("破产")
			print("[D8ROW] h=%.1f%% %-12s | %-8s | %-14s | nw=%s | estate=%s | buys=%d | vs basic %.2fx" % [
				h * 100.0, tag, String(arm["prot"]), String(out["end"]), _w(int(out["nw"])), _w(int(out["est"])),
				int(out["buys"]), float(out["nw"]) / float(maxi(1, basic_nw)),
			])
		var basic2_drop: float = 1.0 - float(basic2_nw) / float(maxi(1, basic_nw))
		var gate_ok: bool = upper_ok and survival_ok and four_ok and basic2_drop <= 0.08
		print("[D8_GATE] h=%.1f%% upper=%s survival=%s four=%s basic2_drop=%.2f%% => %s" % [
			h * 100.0, str(upper_ok), str(survival_ok), str(four_ok), basic2_drop * 100.0, "PASS" if gate_ok else "REVIEW",
		])
	print("[D8_SENS_DONE]")
	quit(0)
