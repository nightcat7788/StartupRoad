#!/usr/bin/env python3
"""Run the complete Godot regression suite through godot_tool.py only."""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time
from datetime import datetime, timezone

DEFAULT_TESTS = [
    "test_simulation.gd",
    "test_business_events.gd",
    "test_difficulty.gd",
    "test_risk_checks.gd",
    "test_quarterly.gd",
    "test_automation.gd",
    "test_audio.gd",
    "test_brand.gd",
    "test_pricing.gd",
    "test_negotiation.gd",
    "test_customers.gd",
    "test_departments.gd",
    "test_patents.gd",
    "test_supply.gd",
    "test_quality.gd",
    "test_trends.gd",
    "test_keyboard.gd",
    "test_usability.gd",
    "test_graphical_ui.gd",
    "long_run_balance.gd",
    "test_sponsor_journey.gd",
    "test_product_journey.gd",
    "test_finance_journey.gd",
    "test_receivable_balance.gd",
]


def invoke_broker(
    plugin_root: Path,
    arguments: list[str],
    env: dict[str, str],
    timeout: int,
) -> tuple[dict, list[str]]:
    command = [sys.executable, str(plugin_root / "scripts" / "godot_tool.py"), *arguments]
    started = time.monotonic()
    try:
        completed = subprocess.run(
            command,
            cwd=plugin_root,
            env=env,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            check=False,
        )
    except subprocess.TimeoutExpired as error:
        return {
            "ok": False,
            "error": f"broker timeout after {timeout}s",
            "stdout": error.stdout or "",
            "stderr": error.stderr or "",
        }, command
    elapsed = time.monotonic() - started
    raw = completed.stdout.strip()
    try:
        payload = json.loads(raw) if raw else {}
    except json.JSONDecodeError:
        payload = {}
    if completed.returncode != 0 or not payload:
        return {
            "ok": False,
            "error": f"broker exit {completed.returncode}",
            "stdout": completed.stdout,
            "stderr": completed.stderr,
            "elapsedSeconds": round(elapsed, 3),
        }, command
    payload.setdefault("ok", False)
    payload["brokerProcessStderr"] = completed.stderr
    payload["elapsedSeconds"] = round(elapsed, 3)
    return payload, command


def run_test(
    project: Path,
    plugin_root: Path,
    test_name: str,
    env: dict[str, str],
    timeout: int,
) -> dict:
    script = project / "tests" / test_name
    record = {"test": test_name, "ok": False, "script": str(script)}
    started = time.monotonic()
    if not script.is_file():
        record["error"] = "test script not found"
        return record
    plan, plan_command = invoke_broker(
        plugin_root,
        ["test-plan", "--project", str(project), "--script", str(script)],
        env,
        timeout,
    )
    record["planCommand"] = plan_command
    if not plan.get("ok") or not plan.get("planId"):
        record["error"] = "test-plan failed"
        record["plan"] = plan
        return record
    plan_id = plan["planId"]
    record["planId"] = plan_id
    result, run_command = invoke_broker(
        plugin_root,
        [
            "run-tests",
            "--project",
            str(project),
            "--script",
            str(script),
            "--plan-id",
            plan_id,
            "--confirm-token",
            plan_id,
        ],
        env,
        timeout,
    )
    record["runCommand"] = run_command
    record["returnCode"] = result.get("returnCode")
    record["stdout"] = result.get("stdout", result.get("error", ""))
    record["stderr"] = result.get("stderr", result.get("brokerProcessStderr", ""))
    record["elapsedSeconds"] = round(time.monotonic() - started, 3)
    reasons = []
    if not result.get("ok"):
        reasons.append(result.get("error", "run-tests failed"))
    if result.get("returnCode") != 0:
        reasons.append(f"Godot return code {result.get('returnCode')}")
    if record["stderr"].strip():
        reasons.append("stderr is not empty")
    record["ok"] = not reasons
    if reasons:
        record["error"] = "; ".join(str(reason) for reason in reasons)
    return record


def compare_records(baseline_records: list[dict], current_records: list[dict]) -> dict:
    baseline = {record["test"]: record for record in baseline_records}
    current = {record["test"]: record for record in current_records}
    transitions = []
    new_tests = []
    fixed_tests = []
    regressed_tests = []
    unchanged = 0
    for name, record in current.items():
        if name not in baseline:
            status = "new"
            new_tests.append(name)
            previous_ok = None
        else:
            previous_ok = bool(baseline[name].get("ok"))
            if previous_ok and not record["ok"]:
                status = "regressed"
                regressed_tests.append(name)
            elif not previous_ok and record["ok"]:
                status = "fixed"
                fixed_tests.append(name)
            else:
                status = "unchanged"
                unchanged += 1
        previous_duration = float(baseline.get(name, {}).get("elapsedSeconds", 0.0))
        duration_delta = round(float(record.get("elapsedSeconds", 0.0)) - previous_duration, 3)
        transitions.append({
            "test": name,
            "status": status,
            "previousOk": previous_ok,
            "ok": record["ok"],
            "durationDeltaSeconds": duration_delta,
        })
    missing_tests = sorted(set(baseline) - set(current))
    baseline_duration = sum(float(record.get("elapsedSeconds", 0.0)) for record in baseline_records)
    current_duration = sum(float(record.get("elapsedSeconds", 0.0)) for record in current_records)
    return {
        "newTests": sorted(new_tests),
        "missingTests": missing_tests,
        "fixedTests": sorted(fixed_tests),
        "regressedTests": sorted(regressed_tests),
        "unchanged": unchanged,
        "baselineDurationSeconds": round(baseline_duration, 3),
        "currentDurationSeconds": round(current_duration, 3),
        "durationDeltaSeconds": round(current_duration - baseline_duration, 3),
        "tests": transitions,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Run all ZGC2 Godot regressions via the broker")
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--plugin-root", type=Path, default=os.environ.get("GODOT_PLUGIN_ROOT"))
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN"))
    parser.add_argument("--tests", help="comma-separated subset of test file names")
    parser.add_argument("--timeout", type=int, default=90)
    parser.add_argument("--fail-fast", action="store_true")
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--report", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--update-baseline", action="store_true")
    parser.add_argument("--history", action="store_true", help="record history even for a subset run")
    parser.add_argument("--label", default="manual")
    args = parser.parse_args()
    if args.list:
        print("\n".join(DEFAULT_TESTS))
        return 0
    if not args.plugin_root or not args.godot_bin:
        parser.error("--plugin-root and --godot-bin (or their environment variables) are required")
    project = args.project.resolve()
    plugin_root = Path(args.plugin_root).resolve()
    tests = args.tests.split(",") if args.tests else DEFAULT_TESTS
    unknown = [name for name in tests if name not in DEFAULT_TESTS]
    if unknown:
        parser.error("unknown tests: " + ", ".join(unknown))
    env = os.environ.copy()
    env["GODOT_BIN"] = str(Path(args.godot_bin).resolve())
    records = []
    print(f"ZGC2 regression suite · {len(tests)} tests · strict stderr", flush=True)
    for index, test_name in enumerate(tests, 1):
        print(f"[{index}/{len(tests)}] {test_name} ...", flush=True)
        record = run_test(project, plugin_root, test_name, env, args.timeout)
        records.append(record)
        status = "PASS" if record["ok"] else "FAIL"
        print(f"  {status} · {record.get('elapsedSeconds', 0):.2f}s", flush=True)
        output_lines = [line for line in record.get("stdout", "").splitlines() if "PASS" in line]
        if output_lines:
            print("  " + output_lines[-1], flush=True)
        if not record["ok"]:
            print("  " + record.get("error", "unknown failure"), flush=True)
            if record.get("stderr"):
                print(record["stderr"].rstrip(), flush=True)
            if args.fail_fast:
                break
    passed = sum(1 for record in records if record["ok"])
    failed = len(records) - passed
    created_utc = datetime.now(timezone.utc).isoformat()
    report = {
        "suite": "ZGC2 Godot full regression",
        "label": args.label,
        "createdUtc": created_utc,
        "project": str(project),
        "strictStderr": True,
        "total": len(records),
        "passed": passed,
        "failed": failed,
        "ok": failed == 0 and len(records) == len(tests),
        "tests": records,
    }
    baseline_path = args.baseline or project / "artifacts" / "regression-baseline.json"
    if baseline_path.is_file():
        try:
            baseline_report = json.loads(baseline_path.read_text(encoding="utf-8"))
            report["baseline"] = str(baseline_path)
            report["comparison"] = compare_records(baseline_report.get("tests", []), records)
            comparison = report["comparison"]
            print(
                "BASELINE · %d regressed · %d fixed · %d new · %d missing · duration %+.2fs"
                % (
                    len(comparison["regressedTests"]),
                    len(comparison["fixedTests"]),
                    len(comparison["newTests"]),
                    len(comparison["missingTests"]),
                    comparison["durationDeltaSeconds"],
                ),
                flush=True,
            )
        except (OSError, json.JSONDecodeError, KeyError) as error:
            report["baselineError"] = str(error)
            print(f"BASELINE ERROR · {error}", flush=True)
    report_path = args.report or project / "artifacts" / "regression-report.json"
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    full_run = tests == DEFAULT_TESTS and len(records) == len(DEFAULT_TESTS)
    if args.update_baseline:
        if full_run and report["ok"]:
            baseline_path.parent.mkdir(parents=True, exist_ok=True)
            baseline_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
            print(f"BASELINE UPDATED · {baseline_path}", flush=True)
        else:
            print("BASELINE NOT UPDATED · requires a complete passing suite", flush=True)
    if full_run or args.history:
        history_path = project / "artifacts" / "regression-history.jsonl"
        history_path.parent.mkdir(parents=True, exist_ok=True)
        history_entry = {
            "createdUtc": created_utc,
            "label": args.label,
            "total": len(records),
            "passed": passed,
            "failed": failed,
            "ok": report["ok"],
            "durationSeconds": round(sum(float(record.get("elapsedSeconds", 0.0)) for record in records), 3),
            "tests": [
                {
                    "test": record["test"],
                    "ok": record["ok"],
                    "elapsedSeconds": record.get("elapsedSeconds", 0.0),
                }
                for record in records
            ],
        }
        with history_path.open("a", encoding="utf-8") as history_file:
            history_file.write(json.dumps(history_entry, ensure_ascii=False) + "\n")
        print(f"HISTORY APPENDED · {history_path}", flush=True)
    print(f"SUMMARY · {passed} passed · {failed} failed · report {report_path}", flush=True)
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
