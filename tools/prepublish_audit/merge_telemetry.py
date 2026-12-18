#!/usr/bin/env python3
r"""
tools/prepublish_audit/merge_telemetry.py

Merges the 4 Studio MCP output files (p1_houses, p2_ornaments, p3_landmarks, p4_props_npcs_plots)
into a single verified `tools/prepublish_audit/world_telemetry.json`.

Usage:
  python tools/prepublish_audit/merge_telemetry.py <p1.txt> <p2.txt> <p3.txt> <p4.txt>
"""

from __future__ import annotations

import json
import pathlib
import sys

OUT_PATH = pathlib.Path(r"d:\Projects\tycoon-loket-ppob\tools\prepublish_audit\world_telemetry.json")


def main() -> None:
    if len(sys.argv) != 5:
        print("Usage: merge_telemetry.py <p1> <p2> <p3> <p4>", file=sys.stderr)
        sys.exit(2)

    merged: dict = {}
    for p_str in sys.argv[1:]:
        raw = pathlib.Path(p_str).read_text(encoding="utf-8")
        if raw.rstrip().endswith("(truncated)"):
            raise RuntimeError(f"Chunk {p_str} was truncated ({len(raw)} bytes)!")
        data = json.loads(raw)
        chunk_name = data.pop("chunk", p_str)
        print(f"LOADED {chunk_name}: {len(raw)} bytes, keys={list(data.keys())}")
        merged.update(data)

    required_keys = [
        "meta",
        "RumahWarga",
        "PolishingGangWarga",
        "SungaiSawahDanGapura",
        "RoadsAndGangs",
        "TiangDanKabel",
        "LandmarksKampung",
        "ExchangePoints",
        "PropertiHidup",
        "QuestNPCs",
        "WargaAmbient",
        "Plots",
    ]
    missing = [k for k in required_keys if k not in merged]
    if missing:
        raise RuntimeError(f"Merged telemetry missing keys: {missing}")

    OUT_PATH.write_text(json.dumps(merged, indent=2, ensure_ascii=False), encoding="utf-8")
    summary = {
        "streamingEnabled": merged["meta"]["streamingEnabled"],
        "strayWorldScripts": merged["meta"]["strayWorldScriptCount"],
        "tempTestScripts": len(merged["meta"]["tempTestScripts"]),
        "tempDummyPresent": merged["meta"]["tempDummyPresent"],
        "RumahWarga": len(merged["RumahWarga"]),
        "PolishingGangWarga": len(merged["PolishingGangWarga"]),
        "Gapuras": len(merged["SungaiSawahDanGapura"]["Gapuras"]),
        "Bridges": len(merged["SungaiSawahDanGapura"]["Bridges"]),
        "Saungs": len(merged["SungaiSawahDanGapura"]["Saungs"]),
        "RambuArahKayu": len(merged["RoadsAndGangs"]["RambuArahKayu"]),
        "PortalGangs": len(merged["RoadsAndGangs"]["PortalGangs"]),
        "LandmarksKampung": len(merged["LandmarksKampung"]),
        "PropertiHidup": len(merged["PropertiHidup"]),
        "TiangPoles": merged["TiangDanKabel"]["poleCount"],
        "ExchangePoints": len(merged["ExchangePoints"]),
        "QuestNPCs": len(merged["QuestNPCs"]),
        "WargaAmbient": len(merged["WargaAmbient"]),
        "Plots": len(merged["Plots"]),
    }
    print(f"MERGED_OK -> {OUT_PATH} ({OUT_PATH.stat().st_size} bytes)")
    print("COUNTS:", json.dumps(summary))


if __name__ == "__main__":
    main()
