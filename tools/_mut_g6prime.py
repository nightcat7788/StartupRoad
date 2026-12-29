#!/usr/bin/env python3
"""G6′ 守卫的变异自检（V6 / V6′ / V10）—— 本地临时工具，不提交。

用法：python tools/_mut_g6prime.py

三个变异点（对应规格 §7 的 V6 / V6′ / V10）：
  V6   注入 `state.set("__not_a_field__", 1)`        ⇒ 必红（F1–F4 字面量形态）
  V6′  注入 `_get_arr(state, &"__not_a_field__")`      ⇒ 必红（F5–F8 meta 兜底形态）
  V10  注入非助手位置的 `state.set_meta("x", 1)`        ⇒ 必红（G6″ meta 旁路）

每个变异：备份 → 施加 → 跑守卫（期望红）→ 还原 → **md5 校验字节一致** → 复跑确认绿。
"""

import hashlib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
GUARD = REPO / "tools" / "check_core_architecture.py"
GODOT_ROOT = REPO / "godot_v2"


def md5(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def run_guard() -> tuple[int, str]:
    proc = subprocess.run(
        [sys.executable, str(GUARD), str(GODOT_ROOT)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
        cwd=str(REPO), timeout=180,
    )
    return proc.returncode, proc.stdout + proc.stderr


#: (编号, 目标相对路径, 锚点, 注入文本, 期望出现在输出里的关键词)
MUTATIONS = [
    (
        "V6", "godot_v2/core/turn_engine.gd",
        "static func create_new_game(",
        'func _mut_v6_probe(state: GameState) -> void:\n'
        '\tstate.set("__not_a_field__", 1)\n\n\n',
        "__not_a_field__",
    ),
    (
        "V6'", "godot_v2/core/turn_engine.gd",
        "static func create_new_game(",
        'func _mut_v6p_probe(state: GameState) -> void:\n'
        '\tvar _a: Array = _get_arr(state, &"__not_a_field__")\n\n\n',
        "__not_a_field__",
    ),
    (
        "V10", "godot_v2/core/turn_engine.gd",
        "static func create_new_game(",
        'func _mut_v10_probe(state: GameState) -> void:\n'
        '\tstate.set_meta("x", 1)\n\n\n',
        "meta 兜底助手之外",
    ),
]


def main() -> int:
    rc, out = run_guard()
    print("=== 基线复跑 ===")
    print(out.strip().splitlines()[-1] if out.strip() else "(no output)")
    if rc != 0:
        print("[FAIL] 守卫在未变异状态下就不绿 —— 先修守卫再谈 mutation")
        return 2

    results = []
    for mid, rel, anchor, inject, expect_kw in MUTATIONS:
        target = REPO / rel
        text = target.read_text(encoding="utf-8")
        if anchor not in text:
            results.append((mid, "SKIP-ANCHOR", "锚点未找到"))
            print(f"[SKIP] {mid}: 锚点未找到于 {rel}")
            continue
        with tempfile.TemporaryDirectory() as td:
            backup = Path(td) / Path(rel).name
            shutil.copy2(target, backup)
            orig_md5 = md5(target)
            try:
                target.write_text(text.replace(anchor, inject + anchor, 1), encoding="utf-8")
                rc2, out2 = run_guard()
                hit = expect_kw in out2
                status = "RED" if rc2 != 0 else "GREEN"
                print(f"[{status}] {mid} ⇒ 期望守卫报红"
                      + ("" if hit else f"  ← 输出中未见关键词 {expect_kw!r}"))
                for ln in [l for l in out2.splitlines() if l.strip().startswith("·")][:3]:
                    print("        " + ln.strip())
                results.append((mid, status, "命中" if hit else "未命中"))
            finally:
                shutil.copy2(backup, target)
                assert md5(target) == orig_md5, f"{rel} 还原后 md5 不一致！"

    rc3, out3 = run_guard()
    print("\n=== 还原后复跑 ===")
    print(out3.strip().splitlines()[-1] if out3.strip() else "(no output)")
    if rc3 != 0:
        print("[FAIL] 还原后仍不绿 —— 有文件未还原干净！")
        return 2

    print("\n=== 汇总 ===")
    bad = []
    for mid, status, detail in results:
        print(f"  {mid:5s} 实测 {status:6s} {detail}")
        if status != "RED":
            bad.append(mid)
    if bad:
        print(f"\n[FAIL] {bad} 未报红 ⇒ 守卫对该形态覆盖不足。")
        return 1
    print("\n[OK] 三个变异点全部报红，且还原后守卫复绿。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
