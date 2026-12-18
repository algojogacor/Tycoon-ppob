#!/usr/bin/env python3
r"""
tools/prepublish_audit/convert_audit_pngs.py

Converts Roblox Studio `screen_capture` offloaded JPEG/PNG files into verified genuine PNGs
(`\x89PNG\r\n\x1a\n` magic header, > 10 KB, Image.verify() + full decode + non-blank luminance)
into `docs/screenshots/audit_before/` or `docs/screenshots/audit_after/`.

Usage:
  python tools/prepublish_audit/convert_audit_pngs.py <out_dir> <map.json>
"""

from __future__ import annotations

import json
import os
import sys
from PIL import Image, ImageStat

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
MIN_SIZE_BYTES = 10 * 1024

EXPECTED_21 = [
    "cat1_rumah_cs_mawar2.png",
    "cat1_rumah_cs_kenanga1.png",
    "cat1_rumah_cs_masjid1.png",
    "cat1_rumah_tingkat_kontrakan.png",
    "cat1_rumah_limasan_betawi.png",
    "cat1_gang_panorama_warga.png",
    "cat2_gapura_utara.png",
    "cat2_gapura_selatan.png",
    "cat2_gapura_barat_timur.png",
    "cat2_rambu_alun_halte.png",
    "cat2_props_floating_sepeda_warungtini.png",
    "cat2_jembatan_sawah_tiang.png",
    "cat3_warung_penyetan.png",
    "cat3_warteg_warung_tini.png",
    "cat3_bank_pasar.png",
    "cat3_sd_taman_bacaan_posyandu.png",
    "cat3_balai_musholla_posronda.png",
    "cat3_ruko_fotocopy_pangkas.png",
    "cat4_plots_1_2.png",
    "cat4_plots_3_4.png",
    "cat4_plots_5_6.png",
]


def convert_all(out_dir: str, mapping: dict[str, str], strict_all_21: bool = True) -> None:
    if strict_all_21:
        missing = [f for f in EXPECTED_21 if f not in mapping]
        if missing:
            raise ValueError(f"Mapping missing expected screenshots: {missing}")

    os.makedirs(out_dir, exist_ok=True)
    keys = EXPECTED_21 if strict_all_21 else list(mapping.keys())

    ok_lines: list[str] = []
    for filename in keys:
        src = mapping[filename]
        if not src or not os.path.isfile(src):
            raise FileNotFoundError(f"Source file missing for {filename}: {src!r}")

        with Image.open(src) as raw:
            img = raw.convert("RGB")

        stat = ImageStat.Stat(img)
        avg_std = sum(stat.stddev) / 3.0
        avg_mean = sum(stat.mean) / 3.0
        if avg_std < 6.0:
            raise RuntimeError(
                f"Capture {filename} looks blank/solid (std={avg_std:.2f}, mean={avg_mean:.1f})!"
            )

        dst = os.path.join(out_dir, filename)
        img.save(dst, format="PNG", optimize=True)

        with open(dst, "rb") as fh:
            hdr = fh.read(8)
        if hdr != PNG_MAGIC:
            raise AssertionError(f"Invalid PNG magic for {dst}: {hdr.hex()}")

        size_bytes = os.path.getsize(dst)
        if size_bytes <= MIN_SIZE_BYTES:
            raise AssertionError(f"PNG too small for {dst}: {size_bytes} bytes")

        with Image.open(dst) as chk:
            if chk.format != "PNG":
                raise AssertionError(f"Unexpected format {chk.format} for {dst}")
            chk.verify()
        with Image.open(dst) as dec:
            dec.load()
            w, h = dec.size

        ok_lines.append(
            f"OK {filename}: {w}x{h} PNG (89 50 4E 47) {size_bytes/1024.0:.1f} KB "
            f"[mean={avg_mean:.1f}, std={avg_std:.1f}]"
        )

    print("\n".join(ok_lines))
    print(f"VERIFIED_PNG_COUNT={len(ok_lines)}/{len(keys)} in {out_dir}")


def main() -> None:
    if len(sys.argv) < 3:
        print("Usage: convert_audit_pngs.py <out_dir> <map.json> [--partial]", file=sys.stderr)
        sys.exit(2)
    out_dir = sys.argv[1]
    map_path = sys.argv[2]
    strict_all_21 = "--partial" not in sys.argv[3:]
    with open(map_path, "r", encoding="utf-8-sig") as fh:
        mapping = json.load(fh)
    convert_all(out_dir, mapping, strict_all_21=strict_all_21)


if __name__ == "__main__":
    main()
