# tools/stage0_polish/export_stage0_pngs.py
# Converts Studio screen_capture JPG/PNG outputs into verified genuine PNGs (89 50 4E 47 header)
# into BOTH docs/screenshots/fase2_1..8_*.png AND the worker artifact folder.

import os
import sys
import json
from PIL import Image

DOCS_DIR = r"d:\Projects\tycoon-loket-ppob\docs\screenshots"
BRAIN_DIR = r"C:\Users\Arya Rizky\.gemini\antigravity\brain\879cdf72-c8c9-44d4-9fb2-89934743c792"

def export_all(mapping: dict):
    os.makedirs(DOCS_DIR, exist_ok=True)
    os.makedirs(BRAIN_DIR, exist_ok=True)
    results = []
    for filename, src_path in mapping.items():
        if not os.path.isfile(src_path):
            raise FileNotFoundError(f"Missing capture: {src_path}")
        img = Image.open(src_path).convert("RGB")
        dst_docs = os.path.join(DOCS_DIR, filename)
        dst_brain = os.path.join(BRAIN_DIR, filename)
        img.save(dst_docs, format="PNG", optimize=True)
        img.save(dst_brain, format="PNG", optimize=True)
        for p in (dst_docs, dst_brain):
            with open(p, "rb") as f:
                hdr = f.read(8)
            assert hdr[:4] == b"\x89PNG", f"Not a valid PNG header: {p}"
        results.append(f"{filename}: {img.size[0]}x{img.size[1]} PNG (89 50 4E 47) OK -> {dst_docs}")
    print("\n".join(results))

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python export_stage0_pngs.py <mapping.json>")
        sys.exit(1)
    with open(sys.argv[1], "r", encoding="utf-8-sig") as fh:
        export_all(json.load(fh))
