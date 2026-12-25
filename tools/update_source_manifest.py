"""Generate or verify SOURCE_MANIFEST.json for the current project.godot version."""

import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST_PATH = ROOT / "SOURCE_MANIFEST.json"


def _detect_package_name() -> str:
    proj = ROOT / "godot_v2" / "project.godot"
    if proj.is_file():
        m = re.search(r'^config/version="([^"]+)"', proj.read_text(encoding="utf-8"), re.MULTILINE)
        if m:
            return f"StartupRoad_v{m.group(1)}_source"
    return "StartupRoad_source"


PACKAGE = _detect_package_name()
SKIP_PARTS = {
    ".git", ".godot", ".tools", ".workbuddy", ".zcode", ".superpowers",
    ".tmp", "__pycache__", "builds", "reference", "artifacts", "audio_out", "videos",
}


def _iter_source_paths() -> list[tuple[Path, bool]]:
    if (ROOT / ".git").exists():
        res = subprocess.run(
            ["git", "-C", str(ROOT), "ls-files", "--eol", "-z"],
            capture_output=True,
            check=False,
        )
        if res.returncode == 0 and res.stdout:
            out: list[tuple[Path, bool]] = []
            for raw in res.stdout.split(b"\0"):
                if not raw:
                    continue
                # Hash working tree edits with the line endings Git will commit.
                # --eol distinguishes text from binary assets, even with text=auto.
                info, name = raw.split(b"\t", 1)
                normalize_lf = b"eol=lf" in info and b"w/-text" not in info
                rel = name.decode("utf-8", errors="surrogateescape")
                p = ROOT / rel
                if p.is_file() and not any(part in SKIP_PARTS for part in p.relative_to(ROOT).parts):
                    out.append((p, normalize_lf))
            return out
    return [
        (p, False) for p in sorted(ROOT.rglob("*"))
        if p.is_file() and not any(part in SKIP_PARTS for part in p.relative_to(ROOT).parts)
    ]


def collect_manifest() -> dict:
    files = []
    for path, normalize_lf in _iter_source_paths():
        relative = path.relative_to(ROOT).as_posix()
        if relative == "SOURCE_MANIFEST.json" or relative.endswith((".log", ".DS_Store", ".pyc", ".pyo")):
            continue
        data = path.read_bytes()
        if normalize_lf:
            data = data.replace(b"\r\n", b"\n")
        files.append({"path": relative, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()})
    files.sort(key=lambda item: (item["path"].lower(), item["path"]))
    return {
        "package": PACKAGE,
        "file_count": len(files),
        "uncompressed_bytes": sum(item["size"] for item in files),
        "files": files,
    }


def main() -> int:
    expected = collect_manifest()
    if "--check" not in sys.argv:
        MANIFEST_PATH.write_text(json.dumps(expected, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
        print(f"SOURCE MANIFEST UPDATED: {expected['file_count']} files, {expected['uncompressed_bytes']} bytes")
        return 0

    if not MANIFEST_PATH.is_file():
        print("SOURCE MANIFEST CHECK FAILED: SOURCE_MANIFEST.json is missing")
        return 1
    actual = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    if actual == expected:
        print(f"SOURCE MANIFEST CHECK PASSED: {expected['file_count']} files, 0 differences")
        return 0

    expected_files = {item["path"]: item for item in expected["files"]}
    actual_files = {item["path"]: item for item in actual.get("files", [])}
    changed = sorted(path for path in expected_files.keys() & actual_files.keys() if expected_files[path] != actual_files[path])
    missing = sorted(expected_files.keys() - actual_files.keys())
    extra = sorted(actual_files.keys() - expected_files.keys())
    print(json.dumps({
        "expected_package": PACKAGE,
        "actual_package": actual.get("package"),
        "expected_file_count": expected["file_count"],
        "actual_file_count": actual.get("file_count"),
        "changed": changed,
        "missing": missing,
        "extra": extra,
    }, ensure_ascii=False, indent=2))
    print("SOURCE MANIFEST CHECK FAILED: run python tools/update_source_manifest.py")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
