#!/usr/bin/env python3
"""Static Release Compliance & Version Consistency Gate for Startup Road."""
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
GODOT_ROOT = REPO_ROOT / "godot_v2"

PROJECT_VERSION_RE = re.compile(r'^config/version="([^"]+)"', re.MULTILINE)
PRESET_HEADER_RE = re.compile(r'^\[preset\.(\d+)\]\s*$')
PRESET_OPT_HEADER_RE = re.compile(r'^\[preset\.(\d+)\.options\]\s*$')
KV_RE = re.compile(r'^([A-Za-z0-9_./-]+)=(.*)$')
PROJECT_SETTING_VER_RE = re.compile(
    r'ProjectSettings\.get_setting\(\s*["\']application/config/version["\']\s*,\s*["\']([^"\']+)["\']\s*\)'
)


def _unquote(val: str) -> str:
    val = val.strip()
    if len(val) >= 2 and val[0] == '"' and val[-1] == '"':
        return val[1:-1]
    return val


def parse_export_presets(path: Path) -> dict[int, dict]:
    presets: dict[int, dict] = {}
    cur_idx: int | None = None
    in_options = False
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";") or line.startswith("#"):
            continue
        m_hdr = PRESET_HEADER_RE.match(line)
        if m_hdr:
            cur_idx = int(m_hdr.group(1))
            in_options = False
            presets.setdefault(cur_idx, {"meta": {}, "options": {}})
            continue
        m_opt = PRESET_OPT_HEADER_RE.match(line)
        if m_opt:
            cur_idx = int(m_opt.group(1))
            in_options = True
            presets.setdefault(cur_idx, {"meta": {}, "options": {}})
            continue
        if cur_idx is not None:
            m_kv = KV_RE.match(line)
            if m_kv:
                k, v = m_kv.group(1).strip(), m_kv.group(2).strip()
                bucket = "options" if in_options else "meta"
                presets[cur_idx][bucket][k] = v
    return presets


def main() -> int:
    errors: list[str] = []

    project_godot = GODOT_ROOT / "project.godot"
    if not project_godot.exists():
        print("Missing godot_v2/project.godot", file=sys.stderr)
        return 1
    proj_text = project_godot.read_text(encoding="utf-8")
    m_ver = PROJECT_VERSION_RE.search(proj_text)
    if not m_ver:
        print("Missing application config/version in godot_v2/project.godot", file=sys.stderr)
        return 1
    version = m_ver.group(1).strip()
    parts = version.split(".")
    if len(parts) != 3 or not all(p.isdigit() for p in parts):
        errors.append(f"project.godot config/version '{version}' must follow X.Y.Z semver")
        pe_version = ""
        expected_and_code = -1
    else:
        pe_version = f"{version}.0"
        expected_and_code = int(parts[0]) * 10000 + int(parts[1]) * 100 + int(parts[2])

    # 1. export_presets.cfg (all 5 presets, version sync, Android SDK floors, AAB preset)
    presets_path = GODOT_ROOT / "export_presets.cfg"
    if not presets_path.exists():
        errors.append("Missing godot_v2/export_presets.cfg")
        presets = {}
    else:
        presets = parse_export_presets(presets_path)
        if len(presets) < 5 or any(i not in presets for i in range(5)):
            errors.append(
                f"export_presets.cfg must define 5 presets (preset.0..preset.4); found indices {sorted(presets.keys())}"
            )

    aab_preset_found = False
    android_presets_checked = 0
    for idx in sorted(presets.keys()):
        meta = presets[idx]["meta"]
        opts = presets[idx]["options"]
        pname = _unquote(meta.get("name", f"preset.{idx}"))
        plat = _unquote(meta.get("platform", ""))

        if plat == "Windows Desktop":
            fv = _unquote(opts.get("application/file_version", ""))
            pv = _unquote(opts.get("application/product_version", ""))
            if fv != pe_version:
                errors.append(f"preset.{idx} ({pname}) application/file_version='{fv}' != expected '{pe_version}'")
            if pv != pe_version:
                errors.append(f"preset.{idx} ({pname}) application/product_version='{pv}' != expected '{pe_version}'")

        elif plat == "macOS":
            sv = _unquote(opts.get("application/short_version", ""))
            av = _unquote(opts.get("application/version", ""))
            if sv != version:
                errors.append(f"preset.{idx} ({pname}) application/short_version='{sv}' != expected '{version}'")
            if av != version:
                errors.append(f"preset.{idx} ({pname}) application/version='{av}' != expected '{version}'")

        elif plat == "Android":
            android_presets_checked += 1
            vname = _unquote(opts.get("version/name", ""))
            vcode_raw = opts.get("version/code", "")
            if vname != version:
                errors.append(f"preset.{idx} ({pname}) version/name='{vname}' != expected '{version}'")
            if not vcode_raw.isdigit() or int(vcode_raw) != expected_and_code:
                errors.append(
                    f"preset.{idx} ({pname}) version/code='{vcode_raw}' != expected '{expected_and_code}'"
                )

            use_gradle = opts.get("gradle_build/use_gradle_build", "").lower() == "true"
            exp_fmt = opts.get("gradle_build/export_format", "")
            pkg_signed = opts.get("package/signed", "").lower() == "true"
            exp_path = _unquote(meta.get("export_path", ""))
            min_sdk_raw = _unquote(opts.get("gradle_build/min_sdk", ""))
            tgt_sdk_raw = _unquote(opts.get("gradle_build/target_sdk", ""))
            if use_gradle:
                if not min_sdk_raw.isdigit() or int(min_sdk_raw) < 24:
                    errors.append(
                        f"preset.{idx} ({pname}) gradle_build/min_sdk='{min_sdk_raw}' must be explicitly >= 24"
                    )
                if not tgt_sdk_raw.isdigit() or int(tgt_sdk_raw) < 36:
                    errors.append(
                        f"preset.{idx} ({pname}) gradle_build/target_sdk='{tgt_sdk_raw}' must be explicitly >= 36 (2026 Google Play requirement)"
                    )
            else:
                if min_sdk_raw or tgt_sdk_raw:
                    errors.append(
                        f"preset.{idx} ({pname}) non-Gradle Android preset must leave min_sdk/target_sdk empty for Godot 4.3 template export"
                    )
            if use_gradle and exp_fmt == "1" and not pkg_signed:
                aab_preset_found = True
                if not exp_path.endswith(".aab"):
                    errors.append(f"preset.{idx} ({pname}) AAB export_path='{exp_path}' must end with .aab")

    if android_presets_checked < 2:
        errors.append(f"Expected >= 2 Android presets (APK + Google Play AAB); found {android_presets_checked}")
    if not aab_preset_found:
        errors.append(
            "Missing Google Play AAB preset (Android with gradle_build/use_gradle_build=true, "
            "gradle_build/export_format=1, package/signed=false for external jarsigner signing)"
        )

    # 2. GDScript version fallback consistency
    ver_script_relpaths = [
        "scenes/main.gd",
        "ui/panels/hall_of_fame_panel.gd",
        "ui/panels/settings_saves_panel.gd",
    ]
    for rel in ver_script_relpaths:
        sp = GODOT_ROOT / rel
        if not sp.exists():
            errors.append(f"Missing versioned script: godot_v2/{rel}")
            continue
        text = sp.read_text(encoding="utf-8")
        matches = PROJECT_SETTING_VER_RE.findall(text)
        if not matches:
            errors.append(f"godot_v2/{rel} missing ProjectSettings.get_setting('application/config/version', ...)")
        for found_v in matches:
            if found_v != version:
                errors.append(
                    f"godot_v2/{rel} fallback version '{found_v}' != project.godot '{version}'"
                )

    # 3. perf-baseline.json version consistency
    perf_path = GODOT_ROOT / "perf-baseline.json"
    if not perf_path.exists():
        errors.append("Missing godot_v2/perf-baseline.json")
    else:
        try:
            perf_data = json.loads(perf_path.read_text(encoding="utf-8"))
            perf_ver = str(perf_data.get("version", ""))
            if perf_ver != version:
                errors.append(f"perf-baseline.json version='{perf_ver}' != project.godot '{version}'")
        except json.JSONDecodeError as exc:
            errors.append(f"perf-baseline.json invalid JSON: {exc}")

    # 4. build_release.ps1 capabilities
    build_ps1 = GODOT_ROOT / "build_release.ps1"
    if not build_ps1.exists():
        errors.append("Missing godot_v2/build_release.ps1")
    else:
        ps_text = build_ps1.read_text(encoding="utf-8")
        required_tokens = [
            ("SignCertThumbprint", "Windows Authenticode signing parameter"),
            ("ZGC_WIN_SIGN_THUMBPRINT", "Windows env-var signing hook"),
            ("RequireStoreSigning", "Strict store signing guard"),
            ("signtool", "Windows Authenticode signtool invocation"),
            ("rcodesign", "macOS rcodesign signing invocation"),
            ("ZGC_MAC_NOTARY_API_KEY", "macOS notarization env-var hook"),
            ("AndroidFormat", "AndroidFormat parameter"),
            ("'Apk'", "AndroidFormat Apk option"),
            ("'Aab'", "AndroidFormat Aab option"),
            ("Android (Google Play AAB)", "Google Play AAB preset reference"),
            ("jarsigner", "Android AAB jarsigner signing"),
            ("SHA256SUMS.txt", "SHA256SUMS.txt manifest generation"),
            ("'.aab'", "Root SHA256SUMS.txt .aab inclusion"),
        ]
        for tok, desc in required_tokens:
            if tok not in ps_text:
                errors.append(f"build_release.ps1 missing {desc} ('{tok}')")

    # 5. Single authoritative RELEASE_CHECKLIST.md (no duplicate under godot_v2/)
    if not (REPO_ROOT / "docs" / "RELEASE_CHECKLIST.md").is_file():
        errors.append("Missing unified docs/RELEASE_CHECKLIST.md")
    if (GODOT_ROOT / "RELEASE_CHECKLIST.md").exists():
        errors.append("Duplicate godot_v2/RELEASE_CHECKLIST.md found; consolidate into docs/RELEASE_CHECKLIST.md")

    if errors:
        print(f"RELEASE PRESET VALIDATION FAILED ({len(errors)} errors):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(
        f"RELEASE PRESET VALIDATION PASSED (version={version}, pe={pe_version}, "
        f"android_code={expected_and_code}, presets={len(presets)}, "
        f"android_presets={android_presets_checked}, google_play_aab=OK, build_release.ps1=OK)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
