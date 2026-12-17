#!/usr/bin/env python3
"""Search Roblox Creator Store unauthenticated audio endpoints for Tycoon Loket PPOB.

Queries:
  - https://apis.roblox.com/toolbox-service/v1/marketplace/3
  - https://apis.roblox.com/toolbox-service/v1/items/details

Produces:
  d:\\Projects\\tycoon-loket-ppob\\tools\\stage0_sfx_candidates.json

Note: Creator Store `duration` is a rounded integer hint (often 0 for <1s SFX)
and must be treated only as `durationHint`. Ground-truth `IsLoaded` and
`Sound.TimeLength` are measured in Roblox Studio by `stage0-world`.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

MARKETPLACE_URL = "https://apis.roblox.com/toolbox-service/v1/marketplace/3"
DETAILS_URL = "https://apis.roblox.com/toolbox-service/v1/items/details"

SORT_RELEVANCE = 3

UA = "Mozilla/5.0 (roblox-sfx stage0-sfx)"

# Official / curated Roblox Creator Store audio library accounts
CREATOR_ROBLOX = 1
CREATOR_PRO_SOUND_EFFECTS = 7462895450
CREATOR_APM_OFFICIAL = 7462718749
CREATOR_DISTROKID_OFFICIAL = 7135127272

OFFICIAL_CREATOR_IDS = {
    CREATOR_ROBLOX,
    CREATOR_PRO_SOUND_EFFECTS,
    CREATOR_APM_OFFICIAL,
    CREATOR_DISTROKID_OFFICIAL,
}

OFFICIAL_CREATOR_NAMES = {
    "roblox",
    "prosoundeffects",
    "apmofficial",
    "distrokidofficial",
    "monstercat",
    "epidemicsound",
    "soundideas",
    "universalproductionmusic",
}

# Brand / copyrighted game / meme / off-tone exclusions
GLOBAL_DENY_SUBSTRINGS = [
    "undertale", "gaster", "mario", "sonic the hedgehog", "minecraft", "pokemon", "zelda",
    "fnaf", "freddy", "among us", "fortnite", "roblox oof", "skibidi", "meme",
    "windows", "iphone", "apple", "samsung", "android", "discord", "skype",
    "hikvision", "sony", "nintendo", "playstation", "xbox", "tiktok", "spotify",
    "squid game", "anime", "naruto", "jojo", "spongebob", "vine boom", "bruh",
    "dodge", "ford", "toyota", "honda", "bmw", "mercedes", "kia", "hyundai",
    "epson", "canon", "hp ", "brother", "zingspeed", "star wars",
    "clash royale", "brawl stars", "valorant", "csgo", "half life", "portal",
    "animal crossing", "stardew", "terraria", "deltarune", "omori", "hollow knight",
    "earrape", "loud", "scream", "jumpscare", "horror", "gunshot", "explosion",
    "evil", "demon", "zombie", "monster", "death",
]

# Vocal / lyrics / non-chill exclusions for BGM
BGM_DENY_SUBSTRINGS = [
    "vocal", "vocals", "feat", "ft.", "lyrics", "singing", "singer", "voice",
    "rap", "hip hop", "trap", "phonk", "metal", "rock", "dubstep", "edm",
    "techno", "hardstyle", "sad", "dark", "scary", "creepy", "battle", "boss",
    "epic", "action", "dramatic", "horror", "christmas", "xmas", "halloween",
    "club", "party", "workout", "drill", "remix", "nightcore", "sped up",
    "slowed", "reverb", "8d", "cyberpunk", "synthwave", "w/ vocals",
]


def http_get_json(url: str, params: dict, tries: int = 6) -> dict:
    qs = urllib.parse.urlencode(params)
    full = f"{url}?{qs}"
    last_err: Exception | None = None
    for attempt in range(tries):
        try:
            req = urllib.request.Request(full, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=30) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
            last_err = exc
            throttled = isinstance(exc, urllib.error.HTTPError) and exc.code == 429
            wait = (8.0 if throttled else 1.5) * (attempt + 1)
            print(f"  [retry {attempt+1}/{tries}] {exc} -> sleeping {wait:.1f}s", file=sys.stderr)
            time.sleep(wait)
    raise RuntimeError(f"Request failed after {tries} tries: {full} ({last_err})")


def search_marketplace(
    keyword: str,
    limit: int = 25,
    sort: int = SORT_RELEVANCE,
    audio_type: str | None = None,
    creator_id: int | None = None,
) -> list[int]:
    ids: list[int] = []
    cursor = ""
    while len(ids) < limit:
        params: dict = {
            "limit": min(30, limit - len(ids)),
            "keyword": keyword,
            "sortType": sort,
        }
        if audio_type:
            params["audioTypes"] = audio_type
        if creator_id is not None:
            params["creatorTargetId"] = creator_id
            params["creatorType"] = 1
        if cursor:
            params["cursor"] = cursor
        page = http_get_json(MARKETPLACE_URL, params)
        rows = page.get("data") or []
        if not rows:
            break
        for r in rows:
            aid = int(r["id"])
            if aid not in ids:
                ids.append(aid)
        cursor = page.get("nextPageCursor") or ""
        if not cursor:
            break
    return ids[:limit]


_DETAILS_CACHE: dict[int, dict] = {}


def fetch_details(ids: list[int]) -> list[dict]:
    missing = [i for i in ids if i not in _DETAILS_CACHE]
    for idx in range(0, len(missing), 30):
        chunk = missing[idx : idx + 30]
        page = http_get_json(DETAILS_URL, {"assetIds": ",".join(str(x) for x in chunk)})
        for row in page.get("data") or []:
            asset = row.get("asset") or {}
            audio = asset.get("audioDetails") or {}
            creator = row.get("creator") or {}
            voting = row.get("voting") or {}
            product = row.get("fiatProduct") or {}
            aid = asset.get("id")
            if aid is None:
                continue
            _DETAILS_CACHE[int(aid)] = {
                "id": int(aid),
                "name": (asset.get("name") or audio.get("title") or "").strip(),
                "title": (audio.get("title") or "").strip(),
                "audioType": audio.get("audioType") or "",
                "artist": (audio.get("artist") or "").strip(),
                "album": (audio.get("musicAlbum") or "").strip(),
                "description": (asset.get("description") or "").strip(),
                "duration": asset.get("duration"),
                "creator_id": creator.get("id"),
                "creator": (creator.get("name") or "").strip(),
                "creator_verified": bool(creator.get("isVerifiedCreator")),
                "up_votes": int(voting.get("upVotes") or 0),
                "free": bool(product.get("isFree", False)),
                "approved": bool(asset.get("isAssetHashApproved", True)),
                "visibility": asset.get("visibilityStatus", 0),
                "has_scripts": bool(asset.get("hasScripts", False)),
            }
    return [_DETAILS_CACHE[i] for i in ids if i in _DETAILS_CACHE]


def is_official(row: dict) -> bool:
    if row["creator_id"] in OFFICIAL_CREATOR_IDS:
        return True
    return row["creator"].lower().replace(" ", "") in OFFICIAL_CREATOR_NAMES


# 14 role specs for Tycoon Loket PPOB
ROLES = [
    {
        "key": "sfx_ui_click",
        "kind": "SoundEffect",
        "band": (0.05, 0.6),
        "hint_min": 0,
        "hint_max": 1,
        "stem_cap": 2,
        "searches": [
            ("Roblox_UI", CREATOR_ROBLOX, 25),
            ("UI Click", CREATOR_ROBLOX, 15),
            ("mouse click", CREATOR_PRO_SOUND_EFFECTS, 20),
            ("toggle button", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("ui click", None, 25),
            ("soft button click", None, 15),
        ],
        "name_any": ["click", "tap", "button"],
        "name_none": [
            "loop", "guitar", "music", "ambience", "insect", "crab", "roar",
            "pillow", "wet", "gun", "reload", "rifle", "camera", "shutter", "door",
            "shaver", "wall switch", "thunk", "metallic dull", "clock", "ticking",
            "pen", "lighter", "seatbelt", "buckle", "double", "triple", "multiple",
        ],
        "prefer_words": ["roblox_ui", "ui", "soft", "small", "bright", "simple", "mouse", "button", "click"],
    },
    {
        "key": "sfx_numpad_beep",
        "kind": "SoundEffect",
        "band": (0.05, 0.5),
        "hint_min": 0,
        "hint_max": 1,
        "stem_cap": 3,
        "searches": [
            ("Cell Phone Button Presses", CREATOR_PRO_SOUND_EFFECTS, 20),
            ("Single Tone", CREATOR_PRO_SOUND_EFFECTS, 20),
            ("Cordless Phone Single Beeps", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("keypad beep", None, 20),
            ("button beep", None, 20),
            ("touch tone", None, 15),
        ],
        "name_any": ["beep", "button press", "keypad", "tone", "dtmf", "blip", "numpad"],
        "name_none": [
            "alarm", "siren", "heart", "monitor", "flatline", "microwave", "truck",
            "reverse", "bomb", "c4", "timer", "countdown", "horn", "car", "censor",
            "bleep", "multiple", "cluster", "squelch", "glitch", "sequence", "long",
            "loop", "error", "wrong", "fail", "buzzer", "descending",
        ],
        "prefer_words": ["single", "button", "press", "keypad", "numpad", "short", "beep", "tone", "phone"],
    },
    {
        "key": "sfx_pc_ding",
        "kind": "SoundEffect",
        "band": (0.2, 1.5),
        "hint_min": 0,
        "hint_max": 2,
        "stem_cap": 2,
        "searches": [
            ("Synth Chime Single", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Synth Sparkle Tone", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Key Dings", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("notification ding", None, 25),
            ("success chime", None, 25),
            ("ui confirm", None, 20),
            ("digital chime", None, 20),
        ],
        "name_any": ["ding", "chime", "success", "confirm", "notify", "notification", "ping", "complete", "positive"],
        "name_none": [
            "gas pump", "elevator", "door", "car", "seatbelt", "microwave", "oven",
            "boxing", "fight", "church", "clock", "wind", "ship", "train", "error",
            "fail", "wrong", "loop", "music", "guitar", "bell tower", "muted",
        ],
        "prefer_words": ["synth", "ding", "chime", "sparkle", "notification", "success", "digital", "ui", "confirm", "complete"],
    },
    {
        "key": "sfx_pc_lag",
        "kind": "SoundEffect",
        "band": (0.2, 1.5),
        "hint_min": 0,
        "hint_max": 2,
        "stem_cap": 2,
        "searches": [
            ("Glitchy Beeps", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Video Breakup Glitch", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Video Static Distortion", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Alarm Buzzer", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("retro error", None, 25),
            ("computer glitch", None, 25),
            ("error buzz", None, 20),
        ],
        "name_any": ["error", "glitch", "buzz", "static", "lag", "fail", "malfunction", "deny", "warning"],
        "name_none": [
            "light bulb", "bee", "wasp", "fly", "mosquito", "insect", "hair", "clipper",
            "shaver", "saw", "neon", "fluorescent", "hum loop", "ambience", "long",
            "music", "song", "beat", "dubstep", "bass", "stadium",
        ],
        "prefer_words": ["glitch", "glitchy", "retro", "error", "static", "computer", "digital", "video", "buzz", "short"],
    },
    {
        "key": "sfx_qris_beep",
        "kind": "SoundEffect",
        "band": (0.1, 1.0),
        "hint_min": 0,
        "hint_max": 1,
        "stem_cap": 2,
        "searches": [
            ("Scanner Beeps", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Cordless Phone Single Beeps", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Beeps Simple", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("barcode scanner", None, 25),
            ("scanner beep", None, 25),
            ("checkout beep", None, 20),
            ("payment chime", None, 20),
        ],
        "name_any": ["scan", "scanner", "barcode", "beep", "checkout", "payment", "cashier", "pos", "approve"],
        "name_none": [
            "sci-fi", "laser", "alien", "radar", "sonar", "police", "radio", "printer",
            "fax", "elevator", "subway", "train", "car", "lathe", "alarm", "siren",
            "heart", "bomb", "microwave", "error", "fail", "denied", "glitch", "squelch",
        ],
        "prefer_words": ["scanner", "barcode", "scan", "checkout", "cashier", "payment", "single", "beep", "pos", "simple"],
    },
    {
        "key": "sfx_cash_drawer",
        "kind": "SoundEffect",
        "band": (0.3, 1.8),
        "hint_min": 0,
        "hint_max": 2,
        "stem_cap": 4,
        "searches": [
            ("Cash Register", CREATOR_PRO_SOUND_EFFECTS, 25),
            ("cash register", None, 25),
            ("cash drawer", None, 20),
            ("cha ching", None, 15),
        ],
        "name_any": ["cash", "register", "drawer", "ching", "kaching", "till"],
        "name_none": [
            "receipt", "printout", "paper", "music", "song", "loop", "ambience",
            "gun", "shot", "coin flip",
        ],
        "prefer_words": ["cash", "register", "drawer", "kaching", "ching", "open"],
    },
    {
        "key": "sfx_dotmatrix_print",
        "kind": "SoundEffect",
        "band": (0.8, 5.0),
        "hint_min": 1,
        "hint_max": 5,
        "stem_cap": 3,
        "searches": [
            ("receipt printout", CREATOR_PRO_SOUND_EFFECTS, 20),
            ("computer printer", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("fax machine", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("printer start", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("dot matrix printer", None, 20),
            ("receipt printer", None, 20),
        ],
        "name_any": ["receipt printout", "computer printer", "printer", "dot matrix", "fax machine", "receipt printer"],
        "name_none": [
            "wheelchair", "toaster", "car", "engine", "music", "song", "voice", "jam",
            "error", "bell", "carriage", "ding", "typewriter key", "single",
        ],
        "prefer_words": ["register", "receipt", "printout", "computer", "printer", "whirring", "dot", "matrix", "fax"],
    },
    {
        "key": "sfx_paper_tear",
        "kind": "SoundEffect",
        "band": (0.2, 1.5),
        "hint_min": 0,
        "hint_max": 2,
        "stem_cap": 2,
        "searches": [
            ("Paper Tear", CREATOR_PRO_SOUND_EFFECTS, 20),
            ("Tear Plain Paper", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Rip Paper", CREATOR_PRO_SOUND_EFFECTS, 20),
            ("Paper Bag Rips", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("paper tear", None, 25),
            ("paper rip", None, 20),
        ],
        "name_any": ["paper", "receipt"],
        "name_require_second": ["tear", "rip"],
        "name_none": [
            "wood", "bow", "creak", "cloth", "fabric", "flesh", "meat", "velcro",
            "tape", "duct", "cardboard", "box", "plastic", "crumple", "flip", "turn",
            "page", "book", "write", "pencil", "scissors", "cut", "music", "song",
        ],
        "prefer_words": ["paper", "tear", "rip", "fast", "plain", "short", "receipt", "quickly"],
    },
    {
        "key": "sfx_printer_jam",
        "kind": "SoundEffect",
        "band": (0.2, 1.8),
        "hint_min": 0,
        "hint_max": 2,
        "stem_cap": 2,
        "searches": [
            ("Servo Motor", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Metal Ratchet Small", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Ratchet Wrench Gear", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Lever Mechanism Crank", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Pump Cycle Machine Mechanical", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("paper jam", None, 20),
            ("printer jam", None, 20),
            ("mechanical jam", None, 20),
            ("printer error", None, 20),
        ],
        "name_any": ["jam", "clunk", "ratchet", "servo", "mechanism", "mechanical", "printer", "gear", "motor", "stall"],
        "name_none": [
            "robot", "footstep", "transform", "pig", "music", "jam session",
            "basketball", "traffic", "berry", "jelly", "toast", "gun", "rifle",
            "pistol", "shotgun", "ammo", "weapon", "sword", "punch", "car", "crash",
            "can", "cans", "curtain", "rake", "blinder", "heavy clunking hits",
        ],
        "prefer_words": ["printer", "jam", "paper", "mechanical", "mechanism", "clunk", "servo", "motor", "ratchet", "gear", "small"],
    },
    {
        "key": "sfx_coin_reward",
        "kind": "SoundEffect",
        "band": (0.3, 2.0),
        "hint_min": 0,
        "hint_max": 2,
        "stem_cap": 2,
        "searches": [
            ("Coin", CREATOR_ROBLOX, 15),
            ("Coins Or Keys Jingle", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Coins Drop", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Coin Throws", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("coin reward", None, 25),
            ("coin pickup", None, 25),
            ("coin collect", None, 25),
        ],
        "name_any": ["coin", "coins", "gold", "money", "reward", "clink", "jingle"],
        "name_none": [
            "chain", "chains", "robot", "heavy", "slot machine", "jackpot long",
            "music", "song", "loop", "flip", "spin", "toss", "vending", "pay phone",
        ],
        "prefer_words": ["cointransfer", "coin", "coins", "jingle", "clink", "pickup", "collect", "reward", "chime"],
    },
    {
        "key": "sfx_upgrade_buy",
        "kind": "SoundEffect",
        "band": (0.4, 3.0),
        "hint_min": 1,
        "hint_max": 3,
        "stem_cap": 2,
        "searches": [
            ("fanfare", CREATOR_APM_OFFICIAL, 25),
            ("Cartoon Fanfare", CREATOR_APM_OFFICIAL, 10),
            ("More Than 270 Fanfares", CREATOR_APM_OFFICIAL, 20),
            ("chime", CREATOR_APM_OFFICIAL, 20),
            ("level up", None, 25),
            ("upgrade sound", None, 25),
            ("achievement chime", None, 25),
            ("victory chime", None, 20),
        ],
        "name_any": [
            "level", "upgrade", "fanfare", "game show", "skyline", "simple chimes",
            "achievement", "victory", "unlock", "reward", "celebrat", "powerup",
            "purchase", "complete", "chime", "ta dah", "winner",
        ],
        "name_none": [
            "music", "song", "loop", "vanish", "dribble", "mystery", "fail", "lose",
            "game over", "seat belt", "overture", "bugle", "car", "phone", "door",
            "sounder",
        ],
        "prefer_words": ["fanfare", "level", "up", "upgrade", "game show", "chime", "cartoon", "achievement", "victory", "unlock"],
    },
    {
        "key": "sfx_vip_spawn",
        "kind": "SoundEffect",
        "band": (0.4, 3.0),
        "hint_min": 0,
        "hint_max": 3,
        "stem_cap": 2,
        "searches": [
            ("Store Entry Bell", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Desk Bell Rings", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("Musical Doorbell", CREATOR_APM_OFFICIAL, 15),
            ("Door Chime", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("shop bell", None, 25),
            ("doorbell chime", None, 25),
            ("golden chime", None, 20),
            ("royal chime", None, 20),
        ],
        "name_any": ["bell", "chime", "doorbell", "ding", "dong", "golden", "royal", "sparkle"],
        "name_none": [
            "church", "cathedral", "funeral", "cowbell", "boxing", "bike", "bicycle",
            "sleigh", "christmas", "alarm", "fire", "school", "car", "elevator",
            "subway", "train", "metal hit", "gas pump", "water",
        ],
        "prefer_words": ["store", "entry", "shop", "musical", "doorbell", "desk", "bell", "chime", "golden", "royal"],
    },
    {
        "key": "sfx_customer_angry",
        "kind": "SoundEffect",
        "band": (0.3, 2.0),
        "hint_min": 1,
        "hint_max": 2,
        "stem_cap": 2,
        "searches": [
            ("Door Buzzer", CREATOR_PRO_SOUND_EFFECTS, 15),
            ("wrong buzzer", None, 25),
            ("error buzzer", None, 25),
            ("fail buzzer", None, 20),
            ("sad trombone", None, 20),
            ("gentle buzzer", None, 15),
            ("negative buzzer", None, 15),
            ("cartoon fail", None, 20),
        ],
        "name_any": ["buzzer", "wrong", "fail", "trombone", "wah", "negative", "gentle", "grumble", "groan"],
        "name_none": [
            "elephant", "robot", "animal", "creature", "growl", "beast", "bear",
            "lion", "dog", "wolf", "dragon", "pain", "hurt", "stomach", "fart",
            "burp", "bee", "fly", "insect", "alarm", "stadium", "tycoon",
            "wheel of fortune",
        ],
        "prefer_words": ["wrong", "buzzer", "gentle", "fail", "sad", "trombone", "door", "negative", "short"],
    },
    {
        "key": "bgm_loket_chill",
        "kind": "Music",
        "band": (15.0, 300.0),
        "hint_min": 25,
        "hint_max": 240,
        "stem_cap": 2,
        "searches": [
            ("EASY ACOUSTIC CHILL", CREATOR_APM_OFFICIAL, 20),
            ("lofi chill", CREATOR_APM_OFFICIAL, 25),
            ("bossa nova", CREATOR_APM_OFFICIAL, 20),
            ("coffee shop", CREATOR_APM_OFFICIAL, 20),
            ("acoustic guitar instrumental", CREATOR_DISTROKID_OFFICIAL, 15),
        ],
        "name_any": [],
        "name_none": BGM_DENY_SUBSTRINGS,
        "prefer_words": [
            "bed version", "underscore", "instrumental", "lofi", "acoustic",
            "chill", "bossa", "guitar", "coffee", "morning", "easy", "sunny",
        ],
    },
]


def passes_filters(row: dict, role: dict) -> tuple[bool, str]:
    if not row["free"]:
        return False, "not free"
    if not row["approved"]:
        return False, "not hash approved"
    if row["visibility"] not in (0, None):
        return False, f"visibility={row['visibility']}"
    if row["has_scripts"]:
        return False, "has scripts"

    hay = f"{row['name']} {row['title']} {row['artist']} {row['album']} {row['description']}".lower()
    name_hay = f"{row['name']} {row['title']}".lower()

    for bad in GLOBAL_DENY_SUBSTRINGS:
        if bad in hay:
            return False, f"global deny '{bad}'"

    deny_target = hay if role["kind"] == "Music" else name_hay
    for bad in role.get("name_none", []):
        if bad in deny_target:
            return False, f"role deny '{bad}'"

    name_any = role.get("name_any") or []
    if name_any and not any(w in name_hay for w in name_any):
        return False, "no required term in name"

    req2 = role.get("name_require_second") or []
    if req2 and not any(w in name_hay for w in req2):
        return False, "missing second required term in name"

    want_kind = role["kind"]
    atype = row["audioType"]
    if want_kind == "Music":
        if atype != "Music":
            return False, f"audioType={atype} != Music"
    else:
        if atype == "Music":
            return False, "Music track for SFX role"

    dur = row["duration"]
    if dur is not None:
        if dur < role["hint_min"] or dur > role["hint_max"]:
            return False, f"durationHint={dur} outside [{role['hint_min']}, {role['hint_max']}]"

    if role["key"] == "bgm_loket_chill":
        if not is_official(row):
            return False, "prefer official licensed BGM only"
        # Guarantee zero vocals via explicit instrumental/bed/underscore markers
        if not (
            "bed version" in name_hay
            or "underscore" in name_hay
            or "instrumental" in name_hay
            or "instrumental" in row["album"].lower()
        ):
            return False, "BGM missing explicit instrumental/bed/underscore tag"
        if "(vocal" in hay or "with vocal" in hay or "sung" in hay:
            return False, "vocal track"

    return True, ""


def score_candidate(row: dict, role: dict) -> float:
    s = 0.0
    hay = f"{row['name']} {row['title']} {row['album']} {row['artist']}".lower()
    name_l = row["name"].lower()

    if row["creator_id"] == CREATOR_ROBLOX:
        s += 15.0
    elif row["creator_id"] in (CREATOR_PRO_SOUND_EFFECTS, CREATOR_APM_OFFICIAL):
        s += 14.0
    elif row["creator_id"] == CREATOR_DISTROKID_OFFICIAL:
        s += 11.0
    elif is_official(row):
        s += 10.0
    elif row["creator_verified"]:
        s += 3.0

    if row["audioType"] == role["kind"]:
        s += 4.0

    matched_pref = sum(1 for w in role.get("prefer_words", []) if w in hay)
    s += min(10.0, matched_pref * 2.2)

    if role["key"] == "bgm_loket_chill":
        if "bed version" in name_l or "underscore" in name_l:
            s += 7.0
        elif "instrumental" in name_l:
            s += 6.0
        if "acoustic" in hay or "guitar" in hay:
            s += 2.0  # slight warmth boost for kampung acoustic mix alongside lofi
        dur = row["duration"] or 0
        if 90 <= dur <= 200:
            s += 3.0
        elif 45 <= dur < 90:
            s += 1.5
    else:
        lo, hi = role["band"]
        dur = row["duration"]
        if dur is not None:
            if lo <= dur <= hi:
                s += 3.0
            elif dur == 0 and lo < 0.5:
                s += 3.1

    if not re.search(r"[a-zA-Z]{3,}", row["name"]):
        s -= 8.0
    if re.fullmatch(r"[0-9_\-. ]+", row["name"]):
        s -= 10.0
    if row["up_votes"] > 0:
        s += min(3.0, row["up_votes"] / 25.0)

    return round(s, 2)


def pick_diverse(
    rows: list[dict],
    target_count: int,
    stem_cap: int,
    global_used_ids: set[int],
    album_cap: int | None = None,
) -> list[dict]:
    picked: list[dict] = []
    seen_ids: set[int] = set()
    stem_counts: dict[str, int] = {}
    album_counts: dict[str, int] = {}

    for r in rows:
        aid = r["id"]
        if aid in seen_ids or aid in global_used_ids:
            continue
        stem = re.sub(r"\(sfx\)", "", r["name"].lower())
        stem = re.sub(r"\b\d+\b", "", stem)
        stem = re.sub(r"[^a-z]+", " ", stem).strip()
        if stem_counts.get(stem, 0) >= stem_cap:
            continue
        alb = r.get("album", "").lower().strip()
        if album_cap and alb and album_counts.get(alb, 0) >= album_cap:
            continue
        seen_ids.add(aid)
        stem_counts[stem] = stem_counts.get(stem, 0) + 1
        if alb:
            album_counts[alb] = album_counts.get(alb, 0) + 1
        picked.append(r)
        if len(picked) >= target_count:
            break

    # Top up if caps left us under target_count
    if len(picked) < target_count:
        for r in rows:
            aid = r["id"]
            if aid not in seen_ids and aid not in global_used_ids:
                seen_ids.add(aid)
                picked.append(r)
                if len(picked) >= target_count:
                    break
    return picked


def run(per_role: int, out_path: Path) -> int:
    output: dict[str, list[dict]] = {}
    global_used_ids: set[int] = set()

    for role in ROLES:
        key = role["key"]
        print(f"=== Searching {key} ({role['kind']}, band={role['band']}) ===", file=sys.stderr)
        cand_ids: list[int] = []
        seen_ids: set[int] = set()
        for kw, cid, lim in role["searches"]:
            try:
                found = search_marketplace(
                    kw,
                    limit=lim,
                    sort=SORT_RELEVANCE,
                    audio_type=role["kind"] if cid is None else None,
                    creator_id=cid,
                )
            except Exception as exc:
                print(f"  [warn] query={kw!r} cid={cid}: {exc}", file=sys.stderr)
                continue
            for aid in found:
                if aid not in seen_ids:
                    seen_ids.add(aid)
                    cand_ids.append(aid)

        details = fetch_details(cand_ids)
        kept: list[dict] = []
        for row in details:
            ok, _reason = passes_filters(row, role)
            if not ok:
                continue
            r_copy = dict(row)
            r_copy["score"] = score_candidate(row, role)
            kept.append(r_copy)

        kept.sort(key=lambda r: (-r["score"], -r["up_votes"], r["id"]))
        alb_cap = 3 if key == "bgm_loket_chill" else None
        chosen = pick_diverse(
            kept,
            target_count=per_role,
            stem_cap=role.get("stem_cap", 2),
            global_used_ids=global_used_ids,
            album_cap=alb_cap,
        )
        for c in chosen:
            global_used_ids.add(c["id"])

        print(f"  pool={len(details)} passed={len(kept)} chosen={len(chosen)}", file=sys.stderr)
        for c in chosen:
            extra = f" | album={c['album']}" if c["album"] else ""
            print(
                f"    [{c['score']:>5.1f}] id={c['id']} dur={c['duration']} "
                f"type={c['audioType']} creator={c['creator']}({c['creator_id']}) "
                f"name={c['name']!r}{extra}",
                file=sys.stderr,
            )

        output[key] = [
            {
                "id": str(c["id"]),
                "name": c["name"],
                "creator": c["creator"],
                "durationHint": c["duration"] if c["duration"] is not None else 0,
            }
            for c in chosen
        ]

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(output, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"\nWrote {len(output)} roles ({sum(len(v) for v in output.values())} candidates) -> {out_path}", file=sys.stderr)

    missing = [k for k, v in output.items() if len(v) < 5]
    if missing:
        print(f"WARNING: roles with <5 candidates: {missing}", file=sys.stderr)
        return 1
    return 0


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if hasattr(sys.stderr, "reconfigure"):
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")

    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        "--out",
        default=str(Path(__file__).resolve().parent / "stage0_sfx_candidates.json"),
        help="Output JSON file path",
    )
    ap.add_argument("--per-role", type=int, default=7, help="Candidates per role (5-8)")
    args = ap.parse_args()
    return run(args.per_role, Path(args.out))


if __name__ == "__main__":
    raise SystemExit(main())
