#!/usr/bin/env python3
"""preview↔execute 断言套件的 mutation 自检（本地临时工具，不提交）。

用法：
    python tools/_mut_check.py            # 跑全部变异
    python tools/_mut_check.py M1 M2      # 只跑指定变异

每个变异：
    1. 备份目标 core 文件；
    2. 施加变异（改坏一处实现）；
    3. 跑新套件，**期望它变红**（M4 除外 —— 复用型盲区，预期恒绿）；
    4. 还原并校验**字节级一致**（md5 比对）；
    5. 复跑确认全绿。

这个脚本存在的意义：证明断言**不是恒真垃圾**。
若某变异未能让对应断言变红 ⇒ 该断言是恒真或覆盖不足 ⇒ 必须重写。
"""

import hashlib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
GODOT = REPO / ".tools" / "godot" / "Godot_v4.3-stable_win64_console.exe"
GODOT_ROOT = REPO / "godot_v2"
SUITE = "res://tests/preview_execute_consistency_test.gd"


def md5(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def run_suite() -> tuple[bool, str]:
    """跑新套件，返回 (是否全绿, 输出)。"""
    proc = subprocess.run(
        [str(GODOT), "--headless", "--quit-after", "600", "--path", str(GODOT_ROOT), "-s", SUITE],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        cwd=str(GODOT_ROOT),
        timeout=300,
    )
    out = proc.stdout + proc.stderr
    ok = "failed=0" in out and "[SUITE_COMPLETE]" in out
    return ok, out


# 变异定义：(编号, 相对路径, 旧文本, 新文本, 期望变红的断言编号)
MUTATIONS = [
    (
        "M1", "core/market_sim.gd",
        'var gross_rev := _sale_revenue(qty, net_unit, is_saas)',
        'var gross_rev := _sale_revenue(qty, net_unit, is_saas) + 1',
        "PX-MKT-01",
    ),
    (
        "M2", "core/estate_sim.gd",
        'var max_loan: int = mini(site_cap, leverage_room)',
        'var max_loan: int = mini(site_cap, leverage_room) * 2',
        "PX-EST-01",
    ),
    (
        "M3", "core/stock_sim.gd",
        '"cost": eff_cost,',
        '"cost": eff_cost + 1000,',
        "PX-STK-01",
    ),
    (
        "M4", "core/capital_short_sim.gd",
        'var net_raise: int = maxi(2000000, int(round(float(mini(raw_raise, raise_cap)) * (1.0 - fee_rate))))',
        'var net_raise: int = maxi(2000000, int(round(float(mini(raw_raise, raise_cap)) * (1.0 - fee_rate) * 0.9)))',
        "PX-CAP-01",
    ),
    (
        "M5", "core/operations_sim.gd",
        'return maxi(6000, int(round(raw_dev / step_dev)) * int(step_dev))',
        'return maxi(6000, int(round(raw_dev / step_dev)) * int(step_dev)) + 5000',
        "PX-OPS-01",
    ),
    (
        "M6", "core/market_sim.gd",
        'return _sale_revenue(maxi(0, int(od.get("qty", 0))), net_unit, not is_agency and target.get("business_model") == "saas")',
        'return _sale_revenue(maxi(0, int(od.get("qty", 0))), net_unit, false)',
        "PX-MKT-02",
    ),
    (
        "M9", "core/market_sim.gd",
        'return _sale_revenue(maxi(0, int(od.get("qty", 0))), net_unit, not is_agency and target.get("business_model") == "saas")',
        'return _sale_revenue(maxi(0, int(od.get("qty", 0))) + 7, net_unit, not is_agency and target.get("business_model") == "saas")',
        "PX-MKT-02",
    ),
    (
        "M7", "core/turn_engine.gd",
        'return payroll + frontline_payroll + rent + ad_spend + interest + holding_cost + shield_cost - discount',
        'return payroll + frontline_payroll + rent + ad_spend + interest + holding_cost + shield_cost - discount + 777',
        "PX-TRN-01",
    ),
    (
        "M8", "core/turn_engine.gd",
        'var interest_saved := state.debt_interest() - state.debt_interest(state.debt - payment)',
        'var interest_saved := state.debt_interest() - state.debt_interest(state.debt - payment) + 33',
        "PX-TRN-02",
    ),
]


def main() -> int:
    wanted = set(sys.argv[1:])
    if not GODOT.is_file():
        print(f"[FAIL] Godot not found: {GODOT}")
        return 2

    ok_before, out = run_suite()
    print("=== 基线复跑 ===")
    print(out.strip().splitlines()[-2] if out.strip() else "(no output)")
    if not ok_before:
        print("[FAIL] 套件在未变异状态下就不绿 —— 先修套件再谈 mutation")
        return 2

    results = []
    for mid, rel, old, new, expect in MUTATIONS:
        if wanted and mid not in wanted:
            continue
        target = REPO / "godot_v2" / rel
        text = target.read_text(encoding="utf-8")
        if old not in text:
            results.append((mid, expect, "SKIP-ANCHOR", f"锚点未找到于 {rel}"))
            print(f"[SKIP] {mid}: 锚点未找到于 {rel}")
            continue

        with tempfile.TemporaryDirectory() as td:
            backup = Path(td) / Path(rel).name
            shutil.copy2(target, backup)
            orig_md5 = md5(target)
            try:
                target.write_text(text.replace(old, new, 1), encoding="utf-8")
                green, mout = run_suite()
                red_lines = [
                    ln.strip() for ln in (mout).splitlines()
                    if "[FAIL]" in ln
                ]
                hit = any(expect in ln for ln in red_lines)
                if green:
                    status = "GREEN(expected only for M4)"
                else:
                    status = "RED"
                print(f"[{status}] {mid} → 期望 {expect} 变红"
                      + ("" if hit else "  ← 未命中期望断言编号!"))
                for ln in red_lines[:4]:
                    print("        " + ln)
                results.append((mid, expect, status, "; ".join(red_lines[:3])))
            finally:
                shutil.copy2(backup, target)
                assert md5(target) == orig_md5, f"{rel} 还原后 md5 不一致！"

    # 还原后复跑确认全绿
    ok_after, out2 = run_suite()
    print("\n=== 还原后复跑 ===")
    print(out2.strip().splitlines()[-2] if out2.strip() else "(no output)")
    if not ok_after:
        print("[FAIL] 还原后仍不绿 —— 有文件未还原干净！")
        return 2
    print("[OK] 全部变异已还原，套件复跑全绿。")

    print("\n=== 汇总 ===")
    for mid, expect, status, detail in results:
        print(f"  {mid:4s} 期望 {expect:12s} 实测 {status:22s} {detail[:110]}")

    # M4 是复用型盲区：预期恒绿（若变红说明断言锁错了目标）
    m4 = [r for r in results if r[0] == "M4"]
    if m4 and m4[0][2] != "GREEN(expected only for M4)":
        print("\n[WARN] M4 意外变红 —— 请复核 [PX-CAP-01] 是否锁到了共用字段。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
