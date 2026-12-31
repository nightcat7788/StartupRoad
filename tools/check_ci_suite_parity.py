#!/usr/bin/env python3
"""CI / 本地测试套件集合一致性守卫（防「全绿幻觉」）。

背景
----
本工程曾经出现过的最严重问题不是「某个测试挂了」，而是「CI 显示全绿，
但回归网其实只剩 1/4」。原始 CI 只跑 9 套（本地 20 套中的 9 套），
断言预算下限又被压到 2225 —— 结果是「删掉一半测试」这个动作，
CI 根本发现不了。绿灯是假的。

本守卫把「CI 到底跑了哪些套件」变成一个**可机器判定的事实**，
并在三个方向上同时设卡：

1. **集合相等（不是包含）**
   CI 的套件集合 CI_SET 必须与本地 runner 的套件集合 LOCAL_SET **完全相等**。
   用包含关系（⊆）判定是不够的：只要 CI 少跑一套、或者多跑一套，
   集合就不相等 → 直接失败。这堵死了「悄悄从 CI 里删套件」。

2. **跨 job 收集**
   拆分后同一个套件可能出现在不同 job（fast / heavy），因此提取逻辑
   扫描**整个 ci.yml 文本**，而不是某个 job 的 for 循环。只要任意 job
   里出现了 res://tests/xxx.gd，就会被计入 CI_SET。

3. **断言预算不得被悄悄下调**
   perf-baseline.json 的 min_automated_assertions 必须 ≥ 本地实测断言数
   的 90%。这条卡的是「把预算改小以让 CI 变绿」这条路。

用法
----
    python tools/check_ci_suite_parity.py [--repo-root .]

退出码非 0 即为不一致，CI 判定失败。
"""

import argparse
import json
import re
import sys
from pathlib import Path

# 套件脚本在 CI / 本地 runner 里的书写形式：res://tests/xxx.gd
# 同时兼容 .ps1 里可能出现的单引号包裹形式。
SUITE_RE = re.compile(r"res://tests/([A-Za-z0-9_\-]+)\.gd")

# perf-baseline.json 里断言预算的字段名
BUDGET_FIELD = "min_automated_assertions"

# perf-baseline.json 里「套件数量下界」的字段名。
#
# 为什么需要下界（这是本守卫最容易出现的假绿）：
#   本守卫的全部价值在于「它提取到的东西是真的」。若 ci.yml 与 run_all_tests.ps1
#   的**写法同时**变化（例如都改成变量引用、或都换了路径前缀），
#   正则可能两边都提取到**同一个子集** ⇒ 集合相等成立 ⇒ **恒真通过**。
#   「空集」已被 `if not ci_set` 堵住，但「非空子集」这一档需要下界来堵。
#
# 下界**从基线读**（不硬编码在此脚本里）：套件集合变化时只需改基线，
# 不必回头改代码 —— 与「口径写进基线、不写死」的纪律一致。
MIN_SUITES_FIELD = "min_ci_suites"

# 本地实测的全量断言数（2026-12-29 在 Windows 本机跑完全量套件所得）。
# 该数字只作为「预算下限锚点」使用：预算下限相对它最多允许 10% 的松，
# 以容忍 CI 机器性能差异导致的计数抖动，但不允许成比例缩水。
#
# ★ 变更记录（口径漂移修复）：
#   16837 → 17065（+228）。原值 16837 是 CI 尚为 20 套时的实测值；
#   接入 4 支新套件后实测 24 套合计 17065
#   （preview_execute 143 + dominance_probe 27 + route_divergence_probe 26 + midgame_density_probe 32 = 228）。
#   锚点未同步 ⇒ 预算下限被算松：floor(16837*0.9)=15153，正确应为 floor(17065*0.9)=15358，
#   即守卫对「断言缩水」的容忍度比设计意图多放了 205 条。
#   预算本身（perf-baseline.json 的 16000）无需改动：16000 ≥ 15358 仍成立，
#   余量从 5.0% 变为 6.2%，仍在「约 5% 余量」的设计区间内。
#
#   17065 → 17211（+146，2026-12-29）。接入 B3 现金契约套件 cash_contract_test
#   （实测 146 断言全绿），套件数 24 → 25。锚点同步后下限为 floor(17211*0.9)=15489，
#   预算 16000 仍成立，余量 = 16000 − 15489 = 511 条（3.3%）。
#   ★ 注意余量已从 6.2% 降到 3.3%：锚点还能再涨 **568** 条（到 17779 时
#     floor(17779*0.9)=16001 > 16000 即触线），约等于再接入 2 套同量级套件。
#     触线时必须**上调预算**（不是下调锚点）—— 下调锚点等于把门禁放松。
#   ★ 余量与触线值必须按 floor 实算，不要用 `预算*10//9 - 锚点` 这类整除近似
#     （实测偏差 2 条：近似给 566，实算 568）。
#
#   17211 → 17339（+128，2026-12-31）。本轮修复地产容量/买断路径、首发成本公式与流派披露，
#   run_tests 新增 32 条路径/成本/文案回归断言（1162 → 1194），v38_iteration_test 随工厂
#   绝对公式对齐增加 24 条有效断言（2159 → 2183），v400_empire_test 增加 2 条金额单位
#   不换行断言（71 → 73），commercial_vertical_test 新增 51 条商业现场回归断言（0 → 51），其余套件数量与结果保持稳定。
#   锚点同步后下限 floor(17339*0.9)=15605，预算 16000 仍成立。
#
#   17339 → 17352（+13，2026-12-31）。commercial_vertical_test 从 51 增至 64，
#   覆盖非阻断现场、主线/NPC 弹窗保护、存读档、真实封测、满级广告、自研余货回收及挑战单位。
#   其余套件保持全绿；最新 26 套实测合计 17352，预算下限 floor(17352*0.9)=15616。
#
#   17352 → 17354（+2，2026-12-31）。commercial_vertical_test 从 64 增至 66，
#   补齐 1984 短剧本与完整 43 年剧本的 ms_empire 双向回归，防止短剧本误领百万元奖励。
#   17354 → 17357（+3，2026-12-31）。commercial_vertical_test 从 66 增至 69，
#   新增真实代理开局与末月连盈落档验证，保证动态目标与已保存结果包含同一个最后月份。
#   17357 → 17359（+2，2026-12-31）。commercial_vertical_test 从 69 增至 71，
#   预开贸易通道不计挑战成果，海外仓/品牌驻地才计为实际海外经营节点。
#   17359 → 17362（+3，2026-12-31）。commercial_vertical_test 从 71 增至 74，
#   修正三个挑战的初始倒计时，避免显示缺省 11 个月。
#
# 若在本地跑出明显不同的数值，请同步更新这里，并在提交信息中说明原因。
LOCAL_MEASURED_ASSERTIONS = 17362

# 预算下限相对本地实测值的最小比例（0.9 = 允许最多 10% 松动）
MIN_BUDGET_RATIO = 0.9


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def extract_ci_suites(ci_text: str) -> set:
    """从整个 ci.yml 文本里提取套件集合（跨 job 收集）。

    不按 job 切分，因为套件可能分布在 fast / heavy 等任意 job 中；
    只要文件里出现过 res://tests/xxx.gd 就计入。
    """
    return set(SUITE_RE.findall(ci_text))


def extract_local_suites(ps1_text: str) -> set:
    """从 run_all_tests.ps1 里提取本地 runner 的套件集合。"""
    return set(SUITE_RE.findall(ps1_text))


def main() -> int:
    parser = argparse.ArgumentParser(description="CI / local test suite parity guard")
    parser.add_argument(
        "--repo-root",
        default=str(Path(__file__).resolve().parents[1]),
        help="仓库根目录（默认取本脚本所在 tools/ 的上一级）",
    )
    args = parser.parse_args()
    root = Path(args.repo_root).resolve()

    ci_path = root / ".github" / "workflows" / "ci.yml"
    local_path = root / "godot_v2" / "run_all_tests.ps1"
    baseline_path = root / "godot_v2" / "perf-baseline.json"

    # 守卫缺失必须 fail —— 禁止「文件不在就静默跳过」。
    missing = [p for p in (ci_path, local_path, baseline_path) if not p.is_file()]
    if missing:
        print("[FAIL] 套件一致性守卫：缺少必需文件")
        for p in missing:
            print(f"  · {p}")
        return 1

    ci_set = extract_ci_suites(read_text(ci_path))
    local_set = extract_local_suites(read_text(local_path))

    failures = []

    # --- 方向 1：集合相等（非包含） ---
    only_ci = sorted(ci_set - local_set)
    only_local = sorted(local_set - ci_set)

    if only_ci:
        failures.append(
            "CI 跑了本地 runner 不存在的套件（CI 多跑）：" + ", ".join(only_ci)
        )
    if only_local:
        failures.append(
            "本地 runner 有套件但 CI 没跑（CI 少跑 / 回归网缺口）：" + ", ".join(only_local)
        )
    if not only_ci and not only_local:
        print(f"[PASS] 套件集合一致：CI 与本地 runner 各 {len(ci_set)} 套，完全相等。")

    if not ci_set:
        failures.append("未能从 ci.yml 提取到任何 res://tests/*.gd —— CI 套件列表疑似为空或格式已变。")

    # --- 方向 1b：套件数量下界（从基线读，不写死在本脚本里） ---
    # 堵住「两边都提取到同一个非空子集 ⇒ 集合相等 ⇒ 恒真通过」这一档假绿。
    try:
        baseline = json.loads(read_text(baseline_path))
        budget = int(baseline["budgets"][BUDGET_FIELD])
        min_suites = int(baseline["budgets"][MIN_SUITES_FIELD])
    except (ValueError, KeyError, TypeError) as exc:
        failures.append(f"无法从 {baseline_path.name} 读取 budgets.{BUDGET_FIELD} / {MIN_SUITES_FIELD}：{exc}")
        budget = None
        min_suites = None

    if min_suites is not None:
        if len(ci_set) < min_suites:
            failures.append(
                f"从 ci.yml 只提取到 {len(ci_set)} 套，低于基线下界 {min_suites} 套"
                f"（基线字段 budgets.{MIN_SUITES_FIELD}）—— 疑似两处写法同时变化、"
                f"正则只匹配到子集，集合相等成了假绿。"
            )
        elif len(local_set) < min_suites:
            failures.append(
                f"从 run_all_tests.ps1 只提取到 {len(local_set)} 套，低于基线下界 {min_suites} 套"
                f"（基线字段 budgets.{MIN_SUITES_FIELD}）—— 疑似本地 runner 的写法变化导致漏提取。"
            )
        else:
            print(
                f"[PASS] 套件数量下界：CI {len(ci_set)} 套 / 本地 {len(local_set)} 套，"
                f"均 ≥ 基线下界 {min_suites} 套。"
            )

    # --- 方向 2：断言预算不得被悄悄下调 ---
    if budget is not None:
        floor = int(LOCAL_MEASURED_ASSERTIONS * MIN_BUDGET_RATIO)
        if budget < floor:
            failures.append(
                f"断言预算 {budget} 低于本地实测 {LOCAL_MEASURED_ASSERTIONS} 的 "
                f"{int(MIN_BUDGET_RATIO * 100)}%（下限 {floor}）—— 疑似为让 CI 变绿而下调预算。"
            )
        else:
            print(
                f"[PASS] 断言预算 {budget} ≥ 本地实测 {LOCAL_MEASURED_ASSERTIONS} 的 "
                f"{int(MIN_BUDGET_RATIO * 100)}%（下限 {floor}）。"
            )

    if failures:
        print(f"[FAIL] 套件一致性守卫：{len(failures)} 处不一致")
        for f in failures:
            print(f"  · {f}")
        return 1

    print(
        f"套件一致性守卫通过：CI_SET == LOCAL_SET == {len(ci_set)} 套；"
        f"断言预算锚点 {LOCAL_MEASURED_ASSERTIONS} 未被削弱。"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
