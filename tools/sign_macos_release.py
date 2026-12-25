"""Re-sign a Godot-exported macOS ZIP with rcodesign ad-hoc signatures.

Godot 4.3's built-in lipo/code-sign path can leave a zero-byte main executable
on some Windows hosts. Export with codesign/codesign=0, then use this script to
sign the valid Universal binary and repack without losing ZIP executable bits.
"""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import stat
import subprocess
import tempfile
import zipfile


def _mode_from_info(info: zipfile.ZipInfo, fallback: int = 0o644) -> int:
    mode = (info.external_attr >> 16) & 0o777
    return mode or fallback


def _write_zip(source_root: Path, output_zip: Path, originals: list[zipfile.ZipInfo]) -> None:
    original_by_name = {info.filename: info for info in originals}
    files = sorted(p for p in source_root.rglob("*") if p.is_file())
    with zipfile.ZipFile(output_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for path in files:
            name = path.relative_to(source_root).as_posix()
            old = original_by_name.get(name)
            if old is not None:
                info = zipfile.ZipInfo(name, date_time=old.date_time)
                info.comment = old.comment
                info.extra = old.extra
                info.internal_attr = old.internal_attr
                info.create_system = old.create_system
                mode = _mode_from_info(old)
            else:
                from datetime import datetime
                info = zipfile.ZipInfo(name, date_time=datetime.now().timetuple()[:6])
                info.create_system = 3
                mode = 0o755 if "/Contents/MacOS/" in name else 0o644
            if "/Contents/MacOS/" in name:
                mode |= stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH
            info.external_attr = (mode & 0xFFFF) << 16
            info.flag_bits |= 0x800
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, path.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--zip", required=True, dest="zip_path")
    parser.add_argument("--rcodesign", required=True)
    parser.add_argument("--p12", default="", help="Optional Developer ID Application .p12 path")
    parser.add_argument("--notary-api-key", default="", help="Optional App Store Connect API key JSON for rcodesign notary-submit --staple")
    args = parser.parse_args()
    zip_path = Path(args.zip_path).resolve()
    rcodesign = Path(args.rcodesign).resolve()
    if not zip_path.is_file() or not rcodesign.is_file():
        raise SystemExit("macOS ZIP or rcodesign executable is missing")

    with tempfile.TemporaryDirectory(prefix="_signing_", dir=zip_path.parent) as tmp:
        root = Path(tmp)
        with zipfile.ZipFile(zip_path) as zf:
            originals = zf.infolist()
            root_resolved = root.resolve()
            for info in originals:
                target = root / info.filename
                if not target.resolve().is_relative_to(root_resolved):
                    raise SystemExit(f"Unsafe ZIP entry path traversal blocked: {info.filename}")
                if info.is_dir():
                    target.mkdir(parents=True, exist_ok=True)
                    continue
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(zf.read(info))
                os.chmod(target, _mode_from_info(info))

        apps = [p for p in root.iterdir() if p.is_dir() and p.suffix == ".app"]
        if len(apps) != 1:
            raise SystemExit(f"Expected exactly one .app bundle, found {len(apps)}")
        app = apps[0]
        executables = list((app / "Contents" / "MacOS").iterdir())
        if len(executables) != 1 or not executables[0].is_file() or executables[0].stat().st_size == 0:
            raise SystemExit("macOS main executable is missing or empty before signing")
        sign_cmd = [str(rcodesign), "sign"]
        if args.p12:
            sign_cmd.extend(["--p12-file", str(Path(args.p12).resolve()), "--code-signature-flags", "runtime"])
            p12_pass = os.environ.get("ZGC_MAC_SIGN_PASS_INTERNAL", "") or os.environ.get("ZGC_MAC_SIGN_PASS", "")
            if p12_pass:
                pw_file = root / ".p12_password.tmp"
                pw_file.write_text(p12_pass, encoding="utf-8")
                try:
                    os.chmod(pw_file, 0o600)
                except OSError:
                    pass
                sign_cmd.extend(["--p12-password-file", str(pw_file)])
        sign_cmd.append(str(app))
        try:
            subprocess.run(sign_cmd, check=True)
        finally:
            pw_tmp = root / ".p12_password.tmp"
            if pw_tmp.exists():
                pw_tmp.unlink()
        if args.notary_api_key:
            subprocess.run(
                [str(rcodesign), "notary-submit", "--api-key-path", str(Path(args.notary_api_key).resolve()), "--staple", str(app)],
                check=True,
            )

        repacked = zip_path.with_suffix(".signed.tmp.zip")
        _write_zip(root, repacked, originals)
        with zipfile.ZipFile(repacked) as zf:
            bad = zf.testzip()
            if bad is not None:
                raise SystemExit(f"Corrupt signed ZIP entry: {bad}")
        repacked.replace(zip_path)
    print(f"MACOS_ADHOC_SIGN_OK {zip_path}")


if __name__ == "__main__":
    main()
