#!/usr/bin/env python3
"""探针失败棘轮判定（已知经济债务不阻断，新增失败必须阻断）。

背景：core 里有 3 支「强制探针」（dominance_probe / route_divergence_probe /
midgame_density_probe），它们设计上以 exit 非 0 表示断言失败。但历史上这 3 支
从未被任何 runner 调用过——其中 2 支当前是红的，且失败指向真实的经济问题：

  · dominance_probe：M11「纯铺满代理」终局净资产增益 +16~17.6%，超 +15% 上限
    ⇒ 代理铺货是条未收口的套利路径
  · route_divergence_probe：同种子三流派终局分化仅 1.23~1.26x，低于 1.35x
    ⇒ 三条路线的玩法差异不足以让玩家感知选择有意义

本轮硬约束是「禁止改玩家可见数值」，修这两条等于改经济参数，超出授权范围。
因此把它们显式登记为**已知债务**（core/_arch/known_probe_failures.json），
既不隐藏（CI 日志会打 ::warning::），也不阻断（只有新增失败才阻断）。

判定规则：
  · 实际失败条数 <= 基线条数 且 无基线外的新失败 ⇒ 放行（KNOWN-FAIL）
  · 失败条数超基线 或 出现基线外的新失败 ⇒ 阻断
  · 超时 / 缺哨兵 / 脚本错误 / 对象泄漏 ⇒ 始终阻断（由 CI 的独立检查负责，
    本脚本只处理「断言失败」这一类）

用法（CI 中）：
    PROBE_NAME=dominance_probe PROBE_OUT="<探针输出全文>" python3 tools/check_probe_ratchet.py
退出码 0 = 放行；非 0 = 阻断。
"""

import json
import os
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
BASELINE_FILE = REPO_ROOT / "godot_v2" / "core" / "_arch" / "known_probe_failures.json"


def self_check():
    """基线自检：确认基线文件自身格式正确、已知失败文本能在对应探针输出中命中。

    目的：基线若与探针实际输出脱节（探针改了判据文本），棘轮会把「全部失败」
    都当成新增而阻断——这本身是安全侧失败（假红），但会让 CI 长期红却无人知道根因。
    自检在 CI 的 guards job 里跑，能提前发现基线腐化。
    """
    if not BASELINE_FILE.exists():
        print(f"[FAIL] 缺少已知失败基线：{BASELINE_FILE}")
        return 1
    data = json.loads(BASELINE_FILE.read_text(encoding="utf-8"))
    probes = {k: v for k, v in data.items() if isinstance(v, dict) and "failed_count" in v}
    if not probes:
        print("[FAIL] 基线文件里没有任何探针条目")
        return 1
    problems = []
    for name, entry in probes.items():
        count = int(entry.get("failed_count", 0))
        texts = entry.get("known_failures", [])
        if count != len(texts):
            problems.append(f"{name}: failed_count={count} 与 known_failures 条数 {len(texts)} 不一致")
        for t in texts:
            if not t or len(str(t)) < 8:
                problems.append(f"{name}: known_failures 条目过短，无法稳定匹配：{t!r}")
        if count == 0 and texts:
            problems.append(f"{name}: failed_count=0 但列了 {len(texts)} 条已知失败")
    if problems:
        print(f"[FAIL] 已知失败基线自检失败（{len(problems)} 项）：")
        for p in problems:
            print(f"  · {p}")
        return 1
    total = sum(int(e.get("failed_count", 0)) for e in probes.values())
    detail = "、".join(f"{k}={int(v.get('failed_count', 0))}" for k, v in probes.items())
    print(
        f"已知失败基线自检通过：{len(probes)} 支探针，登记 {total} 项已知经济债务（{detail}）。"
    )
    return 0


def main():
    if "--self-check" in sys.argv:
        return self_check()

    probe_name = os.environ.get("PROBE_NAME", "")
    probe_out = os.environ.get("PROBE_OUT", "")

    if not probe_name:
        print("PROBE_NAME 未设置", file=sys.stderr)
        return 1
    if not BASELINE_FILE.exists():
        print(f"缺少已知失败基线：{BASELINE_FILE}", file=sys.stderr)
        return 1

    data = json.loads(BASELINE_FILE.read_text(encoding="utf-8"))
    entry = data.get(probe_name)
    if entry is None:
        # 兼容：runner 的 Name 字段可能与脚本文件名不同（如 route_divergence vs route_divergence_probe）。
        # 通过基线的 _runner_name_map 反查；仍找不到则任何失败都必须阻断。
        name_map = data.get("_runner_name_map", {})
        for key, alias in name_map.items():
            if alias == probe_name or key == probe_name:
                entry = data.get(key)
                break
    if entry is None:
        # 不在已知债务清单里 → 任何失败都必须阻断。
        # ★ 必须往 stderr 写原因：ci_suite_verdict.py 靠 proc.stderr 拼 VERDICT_REASON，
        #   静默 return 会让「fast/heavy 套件断言失败」这条最常见的 CI 失败路径
        #   拿到空原因 ⇒ 失败处置表（按 VERDICT_REASON 分类）无从定位。
        print(
            f"BLOCK {probe_name}: 不在已知失败基线里（仅 probes job 的套件可登记为已知债务），"
            f"任何失败都必须修代码",
            file=sys.stderr,
        )
        return 1

    base_count = int(entry.get("failed_count", 0))
    known_texts = [str(t) for t in entry.get("known_failures", [])]

    actual = [line for line in probe_out.splitlines() if line.startswith("[FAIL]")]
    # 新失败 = 不匹配任何已知失败文本的失败行
    new_failures = []
    for line in actual:
        if not any(known in line for known in known_texts):
            new_failures.append(line)

    if len(actual) <= base_count and not new_failures:
        print(f"OK {probe_name}: {len(actual)}/{base_count} 已知失败，无新增")
        return 0

    print(
        f"BLOCK {probe_name}: 实际失败 {len(actual)} / 基线 {base_count}，新增 {len(new_failures)}",
        file=sys.stderr,
    )
    for line in new_failures:
        print(f"  新增失败: {line}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
