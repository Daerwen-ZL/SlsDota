#!/usr/bin/env python3
"""scripts/gen_placeholders.py — 按 design/art-manifest.csv 生成占位美术。

为什么需要它：Dota 2 / AI 素材不能入库（版权），但工程必须能"干净克隆即可构建"。
因此仓库里只保留这类中性占位图（深色底 + 文件名标签），真实美术走 assets_local/ 覆盖。

用法（由 gen-placeholders.ps1 调用）：
    python gen_placeholders.py <repo_root> [--force]

依赖 Pillow（DSH 提供的 Python 运行时自带）。
"""

from __future__ import annotations

import csv
import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:  # pragma: no cover
    print("ERR Pillow not available", file=sys.stderr)
    raise SystemExit(1)

BG = (24, 22, 28)
FG = (232, 226, 240)
ACCENT = (94, 234, 212)
BORDER = (70, 66, 82)


def load_font(size: int):
    for name in ("segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def wrap(draw, text: str, font, max_w: int) -> list[str]:
    words = text.replace("_", " ").split()
    lines, cur = [], ""
    for w in words:
        trial = f"{cur} {w}".strip()
        if draw.textlength(trial, font=font) <= max_w:
            cur = trial
        else:
            if cur:
                lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines or [text]


def make_png(path: Path, w: int, h: int, label: str, kind: str) -> None:
    img = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(img)

    # 边框
    d.rectangle([2, 2, w - 3, h - 3], outline=BORDER, width=max(2, min(w, h) // 64))

    # 对角线（一眼看出是占位图）
    step = max(24, min(w, h) // 6)
    for x in range(-h, w, step):
        d.line([(x, h), (x + h, 0)], fill=(38, 35, 44), width=2)

    font_size = max(12, min(w, h) // 8)
    font = load_font(font_size)
    small = load_font(max(10, font_size // 2))

    lines = wrap(d, label, font, int(w * 0.86))
    line_h = font_size + 6
    total_h = len(lines) * line_h
    y = (h - total_h) // 2 - font_size // 2

    for line in lines:
        tw = d.textlength(line, font=font)
        d.text(((w - tw) / 2, y), line, font=font, fill=FG)
        y += line_h

    tag = kind.upper()
    tw = d.textlength(tag, font=small)
    d.rectangle([(w - tw) / 2 - 8, y + 8, (w + tw) / 2 + 8, y + 12 + small.size + 4], outline=ACCENT)
    d.text(((w - tw) / 2, y + 10), tag, font=small, fill=ACCENT)

    d.text((6, h - small.size - 10), f"{w}x{h}", font=small, fill=(120, 116, 130))

    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "PNG")


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: gen_placeholders.py <repo_root> [--force]", file=sys.stderr)
        return 2

    root = Path(sys.argv[1])
    force = "--force" in sys.argv
    manifest = root / "design" / "art-manifest.csv"
    if not manifest.exists():
        print(f"ERR manifest not found: {manifest}", file=sys.stderr)
        return 1

    created = skipped = 0
    with manifest.open(newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            rel = (row.get("path") or "").strip()
            if not rel:
                continue
            status = (row.get("status") or "placeholder").strip().lower()
            if status != "placeholder":
                continue
            out = root / "SlardarMod" / rel
            if out.exists() and not force:
                skipped += 1
                continue
            try:
                w = int(row.get("width") or 0)
                h = int(row.get("height") or 0)
            except ValueError:
                print(f"ERR bad size for {rel}", file=sys.stderr)
                return 1
            if w <= 0 or h <= 0:
                print(f"ERR missing size for {rel}", file=sys.stderr)
                return 1
            label = Path(rel).stem
            make_png(out, w, h, label, (row.get("kind") or "art").strip())
            created += 1
            print(f"  + {rel} ({w}x{h})")

    print(f"created {created}, skipped {skipped} (existing)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
