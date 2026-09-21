#!/usr/bin/env python3
"""Convert referenced game artwork to WebP, choosing the smallest encoding whose
reconstruction stays visually lossless (PSNR >= 40 dB against the PNG original).

Usage:
  python3 tools/optimize-assets.py            # convert and rewrite CSS references
  python3 tools/optimize-assets.py --dry-run  # report only

Requires Pillow + numpy in an isolated environment, e.g.
  ~/.workbuddy/binaries/python/envs/default/bin/python tools/optimize-assets.py
"""
import os
import re
import sys
import tempfile

from PIL import Image
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REMAKE = os.path.join(ROOT, 'remake')
ASSETS = os.path.join(REMAKE, 'assets')
MIN_PSNR = 40.0
QUALITY_LADDER = [82, 86, 90, 94]
DRY_RUN = '--dry-run' in sys.argv


def referenced_assets():
    """Every assets/... path referenced from shipped CSS/JS/HTML."""
    found = {}
    pattern = re.compile(r'assets/[A-Za-z0-9._/-]+')
    for name in sorted(os.listdir(REMAKE)):
        if not name.endswith(('.css', '.js', '.html')):
            continue
        if name.endswith('-test.js'):
            continue
        path = os.path.join(REMAKE, name)
        if not os.path.isfile(path):
            continue
        with open(path, encoding='utf-8') as handle:
            for match in pattern.findall(handle.read()):
                found.setdefault(match, set()).add(name)
    return found


def psnr(original, candidate):
    a = np.asarray(original.convert('RGB'), dtype=np.float64)
    b = np.asarray(candidate.convert('RGB'), dtype=np.float64)
    if a.shape != b.shape:
        return 0.0
    mse = float(np.mean((a - b) ** 2))
    if mse == 0:
        return 99.0
    return 10 * np.log10(255.0 * 255.0 / mse)


def best_encoding(image, source_size):
    """Return (bytes, quality_or_None) for the smallest acceptable WebP."""
    tmp = tempfile.mkdtemp(prefix='zgc-webp-')
    best = None
    for quality in QUALITY_LADDER:
        out = os.path.join(tmp, 'q%d.webp' % quality)
        image.save(out, 'WEBP', quality=quality, method=6)
        size = os.path.getsize(out)
        if size >= source_size:
            continue
        if psnr(image, Image.open(out)) < MIN_PSNR:
            continue
        if best is None or size < best[0]:
            with open(out, 'rb') as handle:
                best = (size, quality, handle.read())
    if best is None:
        out = os.path.join(tmp, 'lossless.webp')
        image.save(out, 'WEBP', lossless=True, method=6)
        size = os.path.getsize(out)
        if size < source_size:
            with open(out, 'rb') as handle:
                best = (size, None, handle.read())
        else:
            return None
    return best


def main():
    refs = referenced_assets()
    targets = sorted(r for r in refs if r.lower().endswith('.png'))
    if not targets:
        print('no referenced PNG artwork found')
        return 1
    print('引用到的 PNG 素材 %d 个' % len(targets))
    total_before = total_after = 0
    converted = []
    for rel in targets:
        source = os.path.join(REMAKE, rel)
        if not os.path.isfile(source):
            print('  缺失: ' + rel)
            continue
        before = os.path.getsize(source)
        total_before += before
        with Image.open(source) as image:
            image.load()
            encoded = best_encoding(image, before)
        if encoded is None:
            print('  %-46s 保留 PNG（WebP 未取得收益） %8.0f KB' % (rel, before / 1024))
            total_after += before
            continue
        size, quality, payload = encoded
        total_after += size
        target = os.path.join(REMAKE, rel[:-4] + '.webp')
        if not DRY_RUN:
            os.makedirs(os.path.dirname(target), exist_ok=True)
            with open(target, 'wb') as handle:
                handle.write(payload)
        converted.append((rel, rel[:-4] + '.webp'))
        mode = '无损' if quality is None else ('q%d' % quality)
        print('  %-46s %8.0f KB → %7.0f KB  (-%4.1f%%, %s)'
              % (rel, before / 1024, size / 1024, 100 * (1 - size / before), mode))

    print('\n合计 %.2f MB → %.2f MB（省 %.2f MB，%.0f%%）'
          % (total_before / 1048576, total_after / 1048576,
             (total_before - total_after) / 1048576,
             100 * (1 - total_after / total_before)))

    if DRY_RUN or not converted:
        return 0

    # Rewrite CSS references so the shipped build downloads WebP.
    touched = {}
    for old, new in converted:
        old_ref, new_ref = re.escape(old), new
        for name in refs[old]:
            path = os.path.join(REMAKE, name)
            with open(path, encoding='utf-8') as handle:
                text = handle.read()
            updated = re.sub(old_ref, new_ref, text)
            if updated != text:
                with open(path, 'w', encoding='utf-8') as handle:
                    handle.write(updated)
                touched[name] = touched.get(name, 0) + text.count(old)
    for name, count in sorted(touched.items()):
        print('更新引用 %s（%d 处）' % (name, count))
    return 0


if __name__ == '__main__':
    sys.exit(main())
