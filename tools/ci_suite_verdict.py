#!/usr/bin/env python3
"""单套件验收判定 —— CI 与本地 runner 共用的**唯一**判定实现。

背景
----
「已知失败棘轮」（tools/check_probe_ratchet.py）解决的是「存量经济债务不阻断、
新增失败必须阻断」。但围绕它的**外围编排**——什么算「崩溃类失败」（永远阻断）、
什么算「断言类失败」（可走棘轮）、什么时候才允许查棘轮——过去在 CI 的 bash
与本地 runner 的 PowerShell 里各写了一份。两份编排一旦漂移，就会出现
「同一支探针在本地放行、在 CI 阻断」或反之 —— 这正是本工程反复出现过的
TR13 类缺陷。

本脚本把**整个判定**收敛成一处：

    python tools/ci_suite_verdict.py --suite <name> --exit-code <n> [--timed-out]

从环境变量 SUITE_OUT 读取套件输出全文，输出一行机器可读的判定：

    VERDICT=PASS|KNOWN_FAIL|FAIL
    VERDICT_REASON=<人类可读原因>

判定规则（与本地 runner 原语义一致）：

1. **崩溃类失败**（永远阻断，不查棘轮）：
   超时 / 缺 [SUITE_COMPLETE] 哨兵 / 脚本错误 / 对象泄漏。
   这些是「套件没跑完」而非「断言不通过」，棘轮无权放行。
2. **断言类失败**（exit 非 0 且套件在已知失败基线里）：
   交给 check_probe_ratchet.py 判定 —— 失败条数不超基线且无基线外新失败 ⇒
   KNOWN_FAIL（放行 + 计数），否则 FAIL。
3. **陈旧白名单**：退出码 0 但 known_probe_failures.json 仍登记非零旧失败 ⇒
   STALE_BASELINE（阻断，必须按「修好一条移除一条」清空条目）。
4. **其它一切失败** ⇒ FAIL。
5. 退出码 0 且无崩溃类问题 ⇒ PASS。

判定失败时以退出码 1 退出；KNOWN_FAIL 与 PASS 以 0 退出。
"""

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent

# 崩溃类失败：脚本错误 / 解析错误 / 着色器错误 / 用户错误 / 引擎 ERROR
# （用 finditer 逐行匹配，行首锚定以避免误伤正常文本）
ERROR_RE = re.compile(
    r"(SCRIPT ERROR|Parse Error|SHADER ERROR|USER ERROR|(?:^|\s)ERROR:)",
    re.MULTILINE,
)

# 对象泄漏：Godot 在退出时若仍有未释放实例会打印这一行。
LEAK_MARKER = "ObjectDB instances leaked"

# 成功哨兵：套件跑到最后必须打印它，否则视为「没跑完」。
SENTINEL = "[SUITE_COMPLETE]"

# 断言失败计数行：xxx_RESULTS: passed=N failed=M
RESULTS_RE = re.compile(r"passed=(\d+)")


BASELINE_FILE = REPO_ROOT / "godot_v2" / "core" / "_arch" / "known_probe_failures.json"


def _load_ratchet():
    """定位已知失败棘轮脚本（唯一实现，不在此处复制其判定逻辑）。"""
    path = REPO_ROOT / "tools" / "check_probe_ratchet.py"
    return path if path.is_file() else None


def _baseline_failed_count(suite: str) -> int:
    """读取本套件仍挂着的旧失败数；任何异常都按 0（不扩大白名单权限）。"""
    try:
        data = json.loads(BASELINE_FILE.read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError):
        return 0
    entry = data.get(suite)
    if entry is None:
        # 与 check_probe_ratchet 的 runner Name ↔ 脚本名映射保持一致。
        for key, alias in (data.get("_runner_name_map", {}) or {}).items():
            if alias == suite or key == suite:
                entry = data.get(key)
                break
    if not isinstance(entry, dict):
        return 0
    try:
        return max(0, int(entry.get("failed_count", 0) or 0))
    except (TypeError, ValueError):
        return 0


def count_assertions(text: str) -> int:
    """统计套件输出的断言数（取最后一个 passed=N）。

    与 CI 的 bash 与本地 runner 的 PowerShell 保持同一口径：
    取输出中**最后一个** passed=N（而非最后一个含 RESULTS:/[PASS] 的行）。
    """
    matches = RESULTS_RE.findall(text)
    return int(matches[-1]) if matches else 0


def main() -> int:
    parser = argparse.ArgumentParser(description="CI / local shared suite verdict")
    parser.add_argument("--suite", required=True, help="套件名（不含 .gd），用于查已知失败基线")
    parser.add_argument("--exit-code", type=int, required=True, help="套件进程退出码")
    parser.add_argument("--timed-out", action="store_true", help="套件是否被墙钟超时杀掉")
    args = parser.parse_args()

    text = os.environ.get("SUITE_OUT", "")

    has_sentinel = SENTINEL in text
    has_error = bool(ERROR_RE.search(text))
    has_leak = LEAK_MARKER in text
    timed_out = args.timed_out

    def emit(verdict: str, reason: str) -> int:
        print(f"VERDICT={verdict}")
        print(f"VERDICT_REASON={reason}")
        print(f"ASSERTIONS={count_assertions(text)}")
        return 0 if verdict in ("PASS", "KNOWN_FAIL") else 1

    # ---- 1. 崩溃类失败：永远阻断，不查棘轮 ----
    # 124 = GNU `timeout` 的超时退出码（CI 侧用 `timeout` 包住每个套件）。
    if args.timed_out or args.exit_code == 124:
        return emit("FAIL", "套件超时（墙钟上限触发）")
    if not has_sentinel:
        return emit("FAIL", f"缺少 {SENTINEL} 哨兵 —— 套件未跑到结尾（崩溃或提前退出）")
    if has_error:
        return emit("FAIL", "输出含脚本/解析/着色器/引擎错误")
    if has_leak:
        return emit("FAIL", f"输出含 {LEAK_MARKER} —— Godot 实例泄漏")

    # ---- 2. 陈旧白名单 / 退出码 0 ----
    if args.exit_code == 0:
        stale_n = _baseline_failed_count(args.suite)
        if stale_n > 0:
            return emit(
                "STALE_BASELINE",
                f"{args.suite} 已全绿，但白名单仍登记 {stale_n} 条旧失败；"
                "请按棘轮规则清空 known_probe_failures.json，避免回退被永久放行",
            )
        return emit("PASS", "退出码 0 且无崩溃类问题")

    # ---- 3. 退出码非 0 ⇒ 断言类失败，委托已知失败棘轮判定 ----
    # 关键纪律：**不在这里复制棘轮的判定逻辑**，而是直接调用
    # tools/check_probe_ratchet.py（本地 runner 与 CI 共用的那一份）。
    # 若把「失败条数 vs 基线」的比较再写一遍，两处迟早漂移 ⇒
    # 同一支探针在本地放行、在 CI 阻断（TR13 类缺陷）。
    ratchet = _load_ratchet()
    if ratchet is None:
        return emit("FAIL", f"{args.suite} 退出码 {args.exit_code}，且棘轮脚本缺失，无法判定")

    env = dict(os.environ)
    env["PROBE_NAME"] = args.suite
    env["PROBE_OUT"] = text
    # Windows 中文区域默认 GBK，强制子进程与读取都走 UTF-8，避免失败原因丢失。
    env["PYTHONUTF8"] = "1"
    try:
        proc = subprocess.run(
            [sys.executable, str(ratchet)],
            capture_output=True,
            encoding="utf-8",
            errors="replace",
            env=env,
            cwd=str(REPO_ROOT),
        )
    except OSError as exc:
        return emit("FAIL", f"{args.suite} 退出码 {args.exit_code}，且棘轮调用失败：{exc}")

    if proc.returncode == 0:
        reason = (proc.stdout or "").strip().splitlines()[-1] if (proc.stdout or "").strip() else "已知失败基线内"
        return emit("KNOWN_FAIL", reason)

    detail = (proc.stderr or "").strip()
    return emit("FAIL", f"{args.suite} 退出码 {args.exit_code}：{detail}")


if __name__ == "__main__":
    sys.exit(main())
