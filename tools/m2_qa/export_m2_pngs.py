#!/usr/bin/env python3
r"""
tools/m2_qa/export_m2_pngs.py

Converts Studio `screen_capture` outputs (JPG/PNG) into verified genuine PNG files
(`89 50 4E 47 0D 0A 1A 0A` header) in BOTH:
  - d:\Projects\tycoon-loket-ppob\docs\screenshots\
  - C:\Users\Arya Rizky\.gemini\antigravity\brain\ff97b114-e62f-45f6-8b92-6e43b2ebd901\

Also checks non-zero luminance variance so minimized-Studio black/grey frames are caught immediately.
"""

from __future__ import annotations

import json
import os
import sys
from PIL import Image, ImageStat

DOCS_DIR = r"d:\Projects\tycoon-loket-ppob\docs\screenshots"
BRAIN_DIR = r"C:\Users\Arya Rizky\.gemini\antigravity\brain\ff97b114-e62f-45f6-8b92-6e43b2ebd901"

REQUIRED_FILES = [
    "m2_1_shop_4tab.png",
    "m2_2_expanded_wing_kasir.png",
    "m2_3_disruption_kucing_mcb.png",
    "m2_4_exchange_modal.png",
    "m2_5_mobile_qris_drawer.png",
]

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"


def export_all(mapping: dict[str, str]) -> None:
    missing_keys = [k for k in REQUIRED_FILES if k not in mapping]
    if missing_keys:
        raise ValueError(f"m2_png_map.json missing required screenshot keys: {missing_keys}")

    os.makedirs(DOCS_DIR, exist_ok=True)
    os.makedirs(BRAIN_DIR, exist_ok=True)

    results: list[str] = []
    for filename in REQUIRED_FILES:
        src_path = mapping[filename]
        if not src_path or not os.path.isfile(src_path):
            raise FileNotFoundError(f"Missing source capture for {filename}: {src_path!r}")

        img = Image.open(src_path).convert("RGB")
        stat = ImageStat.Stat(img)
        avg_std = sum(stat.stddev) / 3.0
        avg_mean = sum(stat.mean) / 3.0
        if avg_std < 6.0:
            raise RuntimeError(
                f"Capture for {filename} looks blank/solid (stddev={avg_std:.2f}, mean={avg_mean:.1f})! "
                "Ensure Roblox Studio window is restored/visible before screen_capture."
            )

        dst_docs = os.path.join(DOCS_DIR, filename)
        dst_brain = os.path.join(BRAIN_DIR, filename)
        img.save(dst_docs, format="PNG", optimize=True)
        img.save(dst_brain, format="PNG", optimize=True)

        for out_path in (dst_docs, dst_brain):
            with open(out_path, "rb") as fh:
                hdr = fh.read(8)
            if hdr != PNG_MAGIC:
                raise AssertionError(f"Invalid PNG signature in {out_path}: {hdr.hex()}")

        size_kb = os.path.getsize(dst_docs) / 1024.0
        results.append(
            f"{filename}: {img.size[0]}x{img.size[1]} PNG (89 50 4E 47) {size_kb:.1f} KB "
            f"[mean={avg_mean:.1f}, std={avg_std:.1f}] -> {dst_docs}"
        )

    print("\n".join(results))


def main() -> None:
    map_path = (
        sys.argv[1]
        if len(sys.argv) >= 2
        else os.path.join(os.path.dirname(os.path.abspath(__file__)), "m2_png_map.json")
    )
    with open(map_path, "r", encoding="utf-8-sig") as fh:
        mapping = json.load(fh)
    export_all(mapping)


if __name__ == "__main__":
    main()
