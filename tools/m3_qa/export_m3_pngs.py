#!/usr/bin/env python3
r"""
tools/m3_qa/export_m3_pngs.py

Converts Studio `screen_capture` outputs (JPG/PNG) into verified genuine PNG files
(`89 50 4E 47 0D 0A 1A 0A` header, > 10 KB, non-zero luminance variance) in:
  - d:\Projects\tycoon-loket-ppob\docs\screenshots\
"""

from __future__ import annotations

import json
import os
import sys
from PIL import Image, ImageStat

DOCS_DIR = r"d:\Projects\tycoon-loket-ppob\docs\screenshots"

REQUIRED_FILES = [
    "m3_1_quest_daily.png",
    "m3_2_customerpedia_struk_emas.png",
    "m3_3_rebirth_qol_modal.png",
    "m3_4_vip_customer_counter.png",
    "m3_5_mobile_hud_m3.png",
]

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
MIN_SIZE_BYTES = 10 * 1024  # > 10 KB requirement


def export_all(mapping: dict[str, str]) -> None:
    missing_keys = [k for k in REQUIRED_FILES if k not in mapping]
    if missing_keys:
        raise ValueError(f"m3_png_map.json missing required screenshot keys: {missing_keys}")

    os.makedirs(DOCS_DIR, exist_ok=True)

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
                f"Capture for {filename} looks blank/solid (stddev={avg_std:.2f}, mean={avg_mean:.1f})!"
            )

        dst_docs = os.path.join(DOCS_DIR, filename)
        img.save(dst_docs, format="PNG", optimize=True)

        with open(dst_docs, "rb") as fh:
            hdr = fh.read(8)
        if hdr != PNG_MAGIC:
            raise AssertionError(f"Invalid PNG signature in {dst_docs}: {hdr.hex()}")

        size_bytes = os.path.getsize(dst_docs)
        if size_bytes <= MIN_SIZE_BYTES:
            raise AssertionError(f"PNG file {dst_docs} too small ({size_bytes} bytes <= 10 KB)!")

        size_kb = size_bytes / 1024.0
        results.append(
            f"{filename}: {img.size[0]}x{img.size[1]} PNG (89 50 4E 47) {size_kb:.1f} KB "
            f"[mean={avg_mean:.1f}, std={avg_std:.1f}] -> {dst_docs}"
        )

    print("\n".join(results))


def main() -> None:
    map_path = (
        sys.argv[1]
        if len(sys.argv) >= 2
        else os.path.join(os.path.dirname(os.path.abspath(__file__)), "m3_png_map.json")
    )
    with open(map_path, "r", encoding="utf-8-sig") as fh:
        mapping = json.load(fh)
    export_all(mapping)


if __name__ == "__main__":
    main()
