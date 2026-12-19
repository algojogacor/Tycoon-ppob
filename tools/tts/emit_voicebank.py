#!/usr/bin/env python3
"""
Emit src/shared/Config/VoiceBank.luau from tools/tts/sheets_manifest.json.
Supports 16+ native Indonesian voices packed into 1 Roblox Audio sheet per voice
with exact { s = startSec, d = durSec } offsets.
"""
import argparse
import json
import os

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
MANIFEST_PATH = os.path.join(SCRIPT_DIR, "sheets_manifest.json")
OUT_LUAU = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "..", "src", "shared", "Config", "VoiceBank.luau"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--set-id", action="append", help="Set voice_key=assetId in manifest before emitting")
    args = ap.parse_args()

    with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
        m = json.load(f)

    if args.set_id:
        for pair in args.set_id:
            if "=" not in pair:
                continue
            k, v = pair.split("=", 1)
            k = k.strip()
            aid = int(v.strip())
            if k in m.get("voices", {}):
                m["voices"][k]["sheetAssetId"] = aid
        with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
            json.dump(m, f, indent=2, ensure_ascii=False)

    groups = {"bapak": [], "mas": [], "ibu": [], "mbak": []}
    voice_blocks = []

    for vkey in sorted(m.get("voices", {}).keys()):
        v = m["voices"][vkey]
        arch = v.get("archetype", "mas")
        if arch in groups:
            groups[arch].append(vkey)
        aid = int(v.get("sheetAssetId") or 0)
        clips = v.get("clips", {})
        clip_lines = []
        for slot in ["0","1","2","3","4","5","6","7","8","9","intro_1","intro_2","intro_3","repeat_1","repeat_2","greet_1","greet_2","thanks_1","thanks_2"]:
            if slot in clips:
                c = clips[slot]
                clip_lines.append(f'\t\t\t\t["{slot}"] = table.freeze({{ s = {c["s"]}, d = {c["d"]} }}),')
        voice_blocks.extend([
            f'\t\t["{vkey}"] = table.freeze({{',
            f'\t\t\tarchetype = "{arch}",',
            f'\t\t\tgeminiVoice = "{v.get("geminiVoice","")}",',
            f'\t\t\tlabel = "{v.get("label", vkey)}",',
            f'\t\t\tsheetAssetId = {aid},',
            f'\t\t\tsheetDuration = {v.get("sheetDurationSec", 0)},',
            '\t\t\tclips = table.freeze({',
            "\n".join(clip_lines),
            '\t\t\t}),',
            '\t\t}),',
        ])

    grp_lines = []
    for arch in ["bapak", "mas", "ibu", "mbak"]:
        items = ", ".join(f'"{k}"' for k in groups[arch])
        grp_lines.append(f'\t\t{arch} = table.freeze({{ {items} }}),')

    total_voices = len(m.get("voices", {}))
    luau = "\n".join([
        "--!strict",
        "-- VoiceBank.luau",
        f"-- {total_voices} suara penutur asli Indonesia (id-ID / jv-ID) hasil Gemini TTS,",
        "-- dikemas 1 lembar audio (sprite-sheet) per suara dengan penanda detik { s, d } presisi.",
        f"-- Sumber: tools/tts/sheets_manifest.json | model: {m.get('modelUsed')} | request sheet: {m.get('requestsUsed')}",
        "",
        "export type ClipRange = { s: number, d: number }",
        "export type VoiceSheet = {",
        "\tarchetype: string,",
        "\tgeminiVoice: string,",
        "\tlabel: string,",
        "\tsheetAssetId: number,",
        "\tsheetDuration: number,",
        "\tclips: { [string]: ClipRange },",
        "}",
        "",
        "local VoiceBank = {",
        f'\tmodelUsed = "{m.get("modelUsed", "gemini-3.8-flash-tts")}",',
        f"\trequestsUsed = {int(m.get('requestsUsed', 0))},",
        f"\tvoiceCount = {total_voices},",
        "\tGroups = table.freeze({",
        "\n".join(grp_lines),
        "\t}),",
        "\tVoices = table.freeze({",
        "\n".join(voice_blocks),
        "\t}),",
        "}",
        "",
        "return VoiceBank",
        "",
    ])

    with open(OUT_LUAU, "w", encoding="utf-8") as f:
        f.write(luau)
    print(f"Emitted {OUT_LUAU} ({total_voices} voices: { {k: len(v) for k, v in groups.items()} }).")


if __name__ == "__main__":
    main()
