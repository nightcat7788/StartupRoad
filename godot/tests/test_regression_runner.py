#!/usr/bin/env python3
"""Unit checks for regression baseline comparisons without starting Godot."""

from run_all_regressions import compare_records


def main() -> None:
    baseline = [
        {"test": "a", "ok": True, "elapsedSeconds": 2.0},
        {"test": "b", "ok": False, "elapsedSeconds": 3.0},
        {"test": "c", "ok": True, "elapsedSeconds": 4.0},
    ]
    current = [
        {"test": "d", "ok": True, "elapsedSeconds": 1.5},
        {"test": "b", "ok": True, "elapsedSeconds": 2.0},
        {"test": "a", "ok": False, "elapsedSeconds": 2.5},
    ]

    result = compare_records(baseline, current)

    assert result["regressedTests"] == ["a"]
    assert result["fixedTests"] == ["b"]
    assert result["newTests"] == ["d"]
    assert result["missingTests"] == ["c"]
    assert result["unchanged"] == 0
    assert result["baselineDurationSeconds"] == 9.0
    assert result["currentDurationSeconds"] == 6.0
    assert result["durationDeltaSeconds"] == -3.0
    assert {item["test"]: item["status"] for item in result["tests"]} == {
        "a": "regressed",
        "b": "fixed",
        "d": "new",
    }
    print("REGRESSION RUNNER PASS")


if __name__ == "__main__":
    main()
