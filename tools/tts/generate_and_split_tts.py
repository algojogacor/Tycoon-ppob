#!/usr/bin/env python3
"""
Batch-generate 16 native Indonesian (id-ID / jv-ID) NPC & dictation voices via Gemini 3.8 TTS
using pure Indonesian speechMetadata.style (zero English accent, zero read-aloud prompt).

For each voice:
  1. Calls Gemini TTS once per voice (19 lines joined with <long pause>).
  2. Rotates cleanly across all API keys in GEMINI_API_KEYS with per-key cooldown (>= 22s/key).
  3. Splits raw WAV into 19 trimmed normalized MP3 clips under audio/clips/<voice_key>/.
  4. Packs all 19 clips with exact 0.28s digital silence gaps into ONE sprite-sheet MP3
     under audio/sheet_<voice_key>.mp3 (1 Roblox audio asset per voice!).
  5. Writes exact { s, d } cue offsets + metadata incrementally to tools/tts/sheets_manifest.json.

Security: NEVER hardcode, save, or print any API key.
"""

import argparse
import base64
import json
import math
import os
import re
import struct
import subprocess
import sys
import time
import urllib.error
import urllib.request
import wave

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
CATALOG_PATH = os.path.join(SCRIPT_DIR, "dialog_catalog.json")
MANIFEST_PATH = os.path.join(SCRIPT_DIR, "sheets_manifest.json")
FFMPEG_PATH = r"C:\ffmpeg\bin\ffmpeg.exe"
if not os.path.isfile(FFMPEG_PATH):
    FFMPEG_PATH = "ffmpeg"


def load_api_keys():
    keys = []
    multi = os.environ.get("GEMINI_API_KEYS", "")
    single = os.environ.get("GEMINI_API_KEY", "")
    for chunk in (multi.split(",") if multi else []):
        k = chunk.strip()
        if k and k not in keys:
            keys.append(k)
    if single.strip() and single.strip() not in keys:
        keys.insert(0, single.strip())
    return keys


def call_gemini_tts_native(model, fallback_model, voice_name, style_prompt, lines, keys, key_state):
    script_text = " <long pause> ".join(l["text"] for l in lines)
    payload = {
        "contents": [{
            "role": "user",
            "parts": [{
                "text": script_text,
                "speechMetadata": {"style": style_prompt},
            }],
        }],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {
                "voiceConfig": {
                    "prebuiltVoiceConfig": {"voiceName": voice_name}
                }
            },
        },
    }
    body = json.dumps(payload, ensure_ascii=False).encode("utf-8")

    models_to_try = [model]
    if fallback_model and fallback_model != model:
        models_to_try.append(fallback_model)

    last_err = None
    for mdl in models_to_try:
        # Try available non-exhausted keys in round-robin order
        for _ in range(len(keys)):
            idx = key_state["cursor"] % len(keys)
            key_state["cursor"] += 1
            if idx in key_state["exhausted"]:
                continue
            # Respect per-key 3 RPM (22s cooldown per key)
            last_used = key_state["last_used"].get(idx, 0.0)
            wait = key_state["per_key_cooldown"] - (time.time() - last_used)
            if wait > 0:
                print(f"  [rate-limit] key #{idx+1} cooling down {wait:.1f}s...")
                time.sleep(wait)

            key = keys[idx]
            url = f"https://generativelanguage.googleapis.com/v1beta/models/{mdl}:generateContent?key={key}"
            req = urllib.request.Request(url, data=body, headers={"Content-Type": "application/json"}, method="POST")
            key_state["last_used"][idx] = time.time()
            key_state["requests_used"] += 1
            try:
                with urllib.request.urlopen(req, timeout=120) as resp:
                    data = json.loads(resp.read().decode("utf-8"))
                    return data, mdl
            except urllib.error.HTTPError as e:
                err_txt = ""
                try:
                    err_txt = e.read().decode("utf-8", errors="replace")[:350]
                except Exception:
                    pass
                last_err = f"HTTP {e.code} model={mdl} key#{idx+1}: {err_txt}"
                if e.code == 429:
                    print(f"  [quota] key #{idx+1} hit 429 on {mdl}, marking/trying next...")
                    if "per day" in err_txt.lower() or "rpd" in err_txt.lower() or "daily" in err_txt.lower():
                        key_state["exhausted"].add(idx)
                    continue
                if e.code in (500, 502, 503, 504):
                    print(f"  [transient] HTTP {e.code} on {mdl} key#{idx+1}, retrying next key/model...")
                    continue
                raise RuntimeError(last_err)
            except Exception as e:
                last_err = f"{type(e).__name__}: {e}"
                print(f"  [err] {last_err}")
                continue
        # Reset exhausted flags? No, 429 RPD stays exhausted for that key; move to fallback model
        if mdl == model and len(models_to_try) > 1:
            print(f"  [fallback] switching to {fallback_model}...")
            # Clear daily flags only if fallback model might have separate quota
            key_state["exhausted"].clear()

    raise RuntimeError(last_err or "All keys/models failed")


def extract_wav_bytes(data, default_rate=24000):
    candidates = data.get("candidates") or []
    if not candidates:
        raise RuntimeError(f"No candidates: {json.dumps(data)[:300]}")
    parts = ((candidates[0].get("content") or {}).get("parts")) or []
    for p in parts:
        inl = p.get("inlineData") or p.get("inline_data")
        if inl and inl.get("data"):
            mime = inl.get("mimeType") or inl.get("mime_type") or ""
            raw = base64.b64decode(inl["data"])
            m = re.search(r"rate=(\d+)", mime)
            sr = int(m.group(1)) if m else default_rate
            return raw, sr, mime
    raise RuntimeError(f"No inline audio found: {json.dumps(candidates[0])[:300]}")


def write_wav(path, raw, sr, mime):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if raw[:4] == b"RIFF" or "wav" in mime.lower():
        with open(path, "wb") as f:
            f.write(raw)
        return
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(raw)


def read_wav_mono_s16(path):
    with wave.open(path, "rb") as wf:
        nch, sw, sr, nf = wf.getnchannels(), wf.getsampwidth(), wf.getframerate(), wf.getnframes()
        raw = wf.readframes(nf)
    if sw != 2:
        raise RuntimeError(f"Unsupported sample width {sw}")
    data = struct.unpack(f"<{nf * nch}h", raw)
    if nch == 1:
        return list(data), sr
    return [sum(data[i:i + nch]) // nch for i in range(0, len(data), nch)], sr


def compute_rms_frames(samples, sr, frame_ms=20):
    win = max(1, int(sr * frame_ms / 1000))
    rms = []
    for st in range(0, len(samples), win):
        ch = samples[st:st + win]
        if not ch:
            break
        s2 = sum(x * x for x in ch)
        rms.append(math.sqrt(s2 / len(ch)))
    return rms, win


def find_segs(rms, win, sr, amp_thr, min_sil_sec, min_sp_sec=0.12):
    min_sil_f = max(1, int(min_sil_sec / (win / sr)))
    min_sp_f = max(1, int(min_sp_sec / (win / sr)))
    segs = []
    i = 0
    n = len(rms)
    while i < n:
        if rms[i] >= amp_thr:
            s = i
            while i < n:
                if rms[i] >= amp_thr:
                    i += 1
                else:
                    j = i
                    while j < n and rms[j] < amp_thr:
                        j += 1
                    if j < n and (j - i) < min_sil_f:
                        i = j
                    else:
                        break
            if (i - s) >= min_sp_f:
                segs.append((s * win, min(len(rms) * win, i * win)))
        else:
            i += 1
    return segs


def detect_exact_segments(samples, sr, expected):
    rms, win = compute_rms_frames(samples, sr, frame_ms=20)
    peak = max(rms) if rms else 1.0
    if peak < 50:
        raise RuntimeError(f"Silent audio (peak={peak:.1f})")

    def is_sane(segs):
        if len(segs) != expected:
            return False
        durs = [(e - s) / sr for s, e in segs]
        if expected >= 19:
            return max(durs[:10]) <= 1.45 and min(durs[:10]) >= 0.20 and min(durs[10:]) >= 0.45 and max(durs[10:]) <= 4.5
        return max(durs) <= 4.5 and min(durs) >= 0.16

    for min_sil in (0.45, 0.55, 0.65, 0.75, 0.85, 0.95, 1.05, 0.38, 0.30):
        for ratio in (0.025, 0.04, 0.03, 0.05, 0.02, 0.06):
            segs = find_segs(rms, win, sr, max(160.0, peak * ratio), min_sil, 0.14)
            if is_sane(segs):
                return segs, f"sane_19 min_sil={min_sil}s ratio={ratio}"

    # Fallback: merge only internal short pauses strictly inside the phrase half (index >= 10)
    # when the first 10 digits are already cleanly isolated (ignoring tiny <0.22s breath blips).
    for min_sil in (0.35, 0.30, 0.50, 0.40):
        for ratio in (0.04, 0.025, 0.03):
            raw_segs = find_segs(rms, win, sr, max(160.0, peak * ratio), min_sil, 0.22)
            segs = list(raw_segs)
            if len(segs) > expected and expected >= 19:
                d10 = [(e - s) / sr for s, e in segs[:10]]
                if max(d10) <= 1.25 and min(d10) >= 0.20:
                    phrases = list(segs[10:])
                    while len(phrases) > (expected - 10):
                        best_i = min(range(len(phrases) - 1), key=lambda k: phrases[k + 1][0] - phrases[k][1])
                        phrases[best_i] = (phrases[best_i][0], phrases[best_i + 1][1])
                        phrases.pop(best_i + 1)
                    merged = list(segs[:10]) + phrases
                    if is_sane(merged):
                        return merged, f"merge_phrase_gaps min_sil={min_sil}s"

    raise RuntimeError(f"Could not split cleanly & sanely into {expected} segments")


def trim_and_fade(samples, sr, start, end, pad_ms=40):
    seg = samples[max(0, start):min(len(samples), end)]
    if not seg:
        return []
    peak = max(abs(x) for x in seg) or 1
    thr = max(100, int(peak * 0.02))
    lo, hi = 0, len(seg) - 1
    while lo < len(seg) and abs(seg[lo]) < thr:
        lo += 1
    while hi > lo and abs(seg[hi]) < thr:
        hi -= 1
    pad = int(sr * pad_ms / 1000)
    lo = max(0, lo - pad)
    hi = min(len(seg), hi + pad)
    out = list(seg[lo:hi])
    # Gentle 8ms fade-in/out to prevent clicks when pausing on sheet
    fl = min(int(sr * 0.008), len(out) // 4)
    for i in range(fl):
        g = i / max(1, fl)
        out[i] = int(out[i] * g)
        out[-1 - i] = int(out[-1 - i] * g)
    return out


def normalize_peak_pcm(samples, target_peak=26500):
    peak = max((abs(x) for x in samples), default=0)
    if peak < 100:
        return samples
    gain = min(4.0, target_peak / peak)
    return [max(-32767, min(32767, int(x * gain))) for x in samples]


def encode_mp3(pcm_wav, out_mp3):
    os.makedirs(os.path.dirname(out_mp3), exist_ok=True)
    cmd = [
        FFMPEG_PATH, "-y", "-hide_banner", "-loglevel", "error",
        "-i", pcm_wav,
        "-ar", "44100",
        "-ac", "1",
        "-codec:a", "libmp3lame",
        "-b:a", "96k",
        out_mp3,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg failed for {out_mp3}: {res.stderr}")


def save_manifest(manifest):
    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--voice", action="append", help="Generate/process specific voice keys only")
    ap.add_argument("--split-only", action="store_true", help="Reuse raw WAV files without API calls")
    ap.add_argument("--skip-existing", action="store_true", help="Skip voices already complete in manifest")
    ap.add_argument("--per-key-cooldown", type=float, default=22.0, help="Cooldown seconds per individual API key")
    args = ap.parse_args()

    with open(CATALOG_PATH, "r", encoding="utf-8") as f:
        catalog = json.load(f)

    audio_out = os.path.normpath(os.path.join(SCRIPT_DIR, catalog.get("audioOutDir", "../../audio")))
    clips_out = os.path.normpath(os.path.join(SCRIPT_DIR, catalog.get("clipsOutDir", "../../audio/clips")))
    raw_dir = os.path.normpath(os.path.join(SCRIPT_DIR, catalog.get("rawDir", "raw")))
    gap_sec = float(catalog.get("sheetGapSec", 0.28))
    os.makedirs(audio_out, exist_ok=True)
    os.makedirs(clips_out, exist_ok=True)
    os.makedirs(raw_dir, exist_ok=True)

    manifest = {
        "modelUsed": catalog["model"],
        "requestsUsed": 0,
        "voices": {},
    }
    if os.path.isfile(MANIFEST_PATH):
        try:
            with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
                manifest = json.load(f)
        except Exception:
            pass

    keys = []
    if not args.split_only:
        keys = load_api_keys()
        if not keys:
            print("ERROR: GEMINI_API_KEYS not set.", file=sys.stderr)
            sys.exit(2)
        print(f"[init] Loaded {len(keys)} API key(s) for round-robin rotation (cooldown={args.per_key_cooldown}s/key).")

    key_state = {
        "cursor": 0,
        "last_used": {},
        "exhausted": set(),
        "per_key_cooldown": args.per_key_cooldown,
        "requests_used": int(manifest.get("requestsUsed", 0)),
    }

    voices = [v for v in catalog["voices"] if not args.voice or v["key"] in args.voice]
    ok_count = 0
    for v in voices:
        vkey = v["key"]
        raw_wav = os.path.join(raw_dir, f"batch_{vkey}.wav")
        sheet_mp3 = os.path.join(audio_out, f"sheet_{vkey}.mp3")

        if args.skip_existing and vkey in manifest.get("voices", {}) and os.path.isfile(sheet_mp3):
            print(f"[skip] {vkey} already exists.")
            ok_count += 1
            continue

        model_used = manifest.get("voices", {}).get(vkey, {}).get("modelUsed", catalog["model"])
        if not args.split_only and not (os.path.isfile(raw_wav) and args.skip_existing):
            print(f"[tts] Generating {vkey} ({v['geminiVoice']} - {v['label']})...")
            try:
                resp, model_used = call_gemini_tts_native(
                    catalog["model"],
                    catalog.get("fallbackModel"),
                    v["geminiVoice"],
                    v["stylePrompt"],
                    v["lines"],
                    keys,
                    key_state,
                )
            except RuntimeError as e:
                print(f"[FAIL] {vkey}: {e}", file=sys.stderr)
                continue
            raw_bytes, sr, mime = extract_wav_bytes(resp, catalog.get("sampleRateHz", 24000))
            write_wav(raw_wav, raw_bytes, sr, mime)
            manifest["requestsUsed"] = key_state["requests_used"]
            manifest["modelUsed"] = model_used
            print(f"  [saved] {raw_wav} ({len(raw_bytes)} B, model={model_used})")
        elif not os.path.isfile(raw_wav):
            print(f"[skip-missing] {raw_wav} missing in --split-only mode")
            continue

        samples, sr = read_wav_mono_s16(raw_wav)
        expected = len(v["lines"])
        try:
            segs, method = detect_exact_segments(samples, sr, expected)
        except RuntimeError as e:
            print(f"[split-fail] {vkey}: {e}", file=sys.stderr)
            continue

        # Build trimmed normalized individual clips AND packed sprite sheet
        clip_dir = os.path.join(clips_out, vkey)
        os.makedirs(clip_dir, exist_ok=True)
        gap_samples = [0] * int(sr * gap_sec)
        sheet_pcm = [0] * int(sr * 0.10)  # tiny leading silence cushion
        cues = {}
        durs = []

        for item, (st, en) in zip(v["lines"], segs):
            trimmed = normalize_peak_pcm(trim_and_fade(samples, sr, st, en, pad_ms=40))
            dur = len(trimmed) / sr
            start_sec = len(sheet_pcm) / sr
            cues[item["slot"]] = {
                "s": round(start_sec, 4),
                "d": round(dur, 4),
                "text": item["text"],
                "group": item["group"],
            }
            durs.append(dur)

            # Save individual clip MP3 (reusable!)
            tmp_clip_wav = os.path.join(raw_dir, f"tmp_{vkey}_{item['slot']}.wav")
            clip_mp3 = os.path.join(clip_dir, f"{vkey}_{item['slot']}.mp3")
            with wave.open(tmp_clip_wav, "wb") as wf:
                wf.setnchannels(1)
                wf.setsampwidth(2)
                wf.setframerate(sr)
                wf.writeframes(struct.pack(f"<{len(trimmed)}h", *trimmed))
            encode_mp3(tmp_clip_wav, clip_mp3)
            try:
                os.remove(tmp_clip_wav)
            except OSError:
                pass

            sheet_pcm.extend(trimmed)
            sheet_pcm.extend(gap_samples)

        tmp_sheet_wav = os.path.join(raw_dir, f"tmp_sheet_{vkey}.wav")
        with wave.open(tmp_sheet_wav, "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(sr)
            wf.writeframes(struct.pack(f"<{len(sheet_pcm)}h", *sheet_pcm))
        encode_mp3(tmp_sheet_wav, sheet_mp3)
        try:
            os.remove(tmp_sheet_wav)
        except OSError:
            pass

        existing_id = (manifest.get("voices", {}).get(vkey) or {}).get("sheetAssetId", 0)
        manifest.setdefault("voices", {})[vkey] = {
            "key": vkey,
            "archetype": v["archetype"],
            "geminiVoice": v["geminiVoice"],
            "label": v["label"],
            "modelUsed": model_used,
            "sheetFile": sheet_mp3,
            "sheetDurationSec": round(len(sheet_pcm) / sr, 3),
            "sheetAssetId": existing_id,
            "splitMethod": method,
            "clips": cues,
        }
        save_manifest(manifest)
        ok_count += 1
        print(f"  [OK] {vkey:8s} | {method:28s} | sheet={len(sheet_pcm)/sr:5.2f}s | digits={min(durs[:10]):.2f}-{max(durs[:10]):.2f}s")

    print(f"[DONE] {ok_count}/{len(voices)} voices ready | totalRequests={manifest.get('requestsUsed')} | manifest={MANIFEST_PATH}")


if __name__ == "__main__":
    main()
