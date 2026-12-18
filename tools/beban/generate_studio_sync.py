#!/usr/bin/env python3
"""
tools/beban/generate_studio_sync.py
Dynamic Rojo -> Roblox Studio delta sync chunk generator & verifier.

Features:
- Discovers ALL .luau scripts mapped by default.project.json dynamically (no hardcoded count).
- Enforces hard guardrails: MonetizationConfig.luau untouched (2084 B, FNV-1a 1477779556),
  0 unmapped .luau files under src/, and 0 `;(` Luau parser hazards.
- Emits delta chunks strictly <= 28 KB using ScriptEditorService:UpdateSourceAsync
  (wrapped in ChangeHistoryService:TryBeginRecording/FinishRecording, Edit mode guard).
- Emits compact sync_verify_all.luau (<= 28 KB even at 120+ modules) that prunes stale scripts
  under synced roots and verifies exact byte length + 32-bit FNV-1a checksum via GetEditorSource.
- Supports:
    python tools/beban/generate_studio_sync.py                  # delta vs studio_synced_manifest.json
    python tools/beban/generate_studio_sync.py --files a b      # target specific files
    python tools/beban/generate_studio_sync.py --full           # sync all src/ modules
    python tools/beban/generate_studio_sync.py --mark-synced    # update manifest after Studio verify PASS
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
PROJECT_JSON = REPO_ROOT / "default.project.json"
DEFAULT_MANIFEST = Path(__file__).resolve().parent / "studio_synced_manifest.json"
DEFAULT_OUT_DIR = Path(__file__).resolve().parent / "sync_out"

EXPECTED_MONETIZATION_REL = "src/shared/Config/MonetizationConfig.luau"
EXPECTED_MONETIZATION_BYTES = 2084
EXPECTED_MONETIZATION_FNV32 = 1477779556

HARD_MAX_CHUNK_BYTES = 28 * 1024  # 28,672 B strict ceiling
TARGET_CHUNK_BYTES = 27400
WRAPPER_OVERHEAD_EST = 2500
PER_OP_OVERHEAD_EST = 420

SVC_SHORT = {
    "ReplicatedStorage": "RS",
    "ServerScriptService": "SSS",
    "StarterPlayer": "SP",
}


@dataclass
class SyncEntry:
    service: str
    segments: List[Tuple[str, str]]  # list of (name, className) under service
    source: str                      # LF-normalized UTF-8 source
    disk_rel: str
    byte_len: int
    fnv32: int
    delta_reason: str = ""


@dataclass
class SliceOp:
    entry: SyncEntry
    offset: int
    payload: str
    part_idx: int
    part_total: int


def fnv1a_32(data: bytes) -> int:
    h = 2166136261
    for b in data:
        h ^= b
        h = (h * 16777619) & 0xFFFFFFFF
    return h


def classify_luau_file(stem: str) -> Tuple[str, str, bool]:
    if stem == "init.server":
        return ("", "Script", True)
    if stem == "init.client":
        return ("", "LocalScript", True)
    if stem == "init":
        return ("", "ModuleScript", True)
    if stem.endswith(".server"):
        return (stem[: -len(".server")], "Script", False)
    if stem.endswith(".client"):
        return (stem[: -len(".client")], "LocalScript", False)
    return (stem, "ModuleScript", False)


def scan_rojo_folder(
    disk_dir: Path,
    service: str,
    ancestors: List[Tuple[str, str]],
    folder_name: str,
) -> List[SyncEntry]:
    if not disk_dir.is_dir():
        raise FileNotFoundError(f"Missing mapped directory: {disk_dir}")

    luau_files = sorted(
        [p for p in disk_dir.iterdir() if p.is_file() and p.suffix in (".luau", ".lua")],
        key=lambda p: p.name.lower(),
    )
    subdirs = sorted(
        [p for p in disk_dir.iterdir() if p.is_dir() and not p.name.startswith(".")],
        key=lambda p: p.name.lower(),
    )

    init_file = None
    init_class = "Folder"
    child_files: List[Path] = []

    for f in luau_files:
        _, cls, is_init = classify_luau_file(f.stem)
        if is_init:
            if init_file is not None:
                raise RuntimeError(f"Multiple init files in {disk_dir}")
            init_file = f
            init_class = cls
        else:
            child_files.append(f)

    entries: List[SyncEntry] = []
    current_chain = ancestors + [(folder_name, init_class)]

    if init_file is not None:
        raw = init_file.read_text(encoding="utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
        raw_bytes = raw.encode("utf-8")
        entries.append(
            SyncEntry(
                service=service,
                segments=current_chain,
                source=raw,
                disk_rel=init_file.relative_to(REPO_ROOT).as_posix(),
                byte_len=len(raw_bytes),
                fnv32=fnv1a_32(raw_bytes),
            )
        )

    for cf in child_files:
        r_name, r_cls, _ = classify_luau_file(cf.stem)
        raw = cf.read_text(encoding="utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
        raw_bytes = raw.encode("utf-8")
        entries.append(
            SyncEntry(
                service=service,
                segments=current_chain + [(r_name, r_cls)],
                source=raw,
                disk_rel=cf.relative_to(REPO_ROOT).as_posix(),
                byte_len=len(raw_bytes),
                fnv32=fnv1a_32(raw_bytes),
            )
        )

    for sd in subdirs:
        entries.extend(scan_rojo_folder(sd, service, current_chain, sd.name))

    return entries


def walk_project_tree(
    node: dict,
    service: Optional[str] = None,
    chain: Optional[List[Tuple[str, str]]] = None,
) -> List[SyncEntry]:
    chain = chain or []
    entries: List[SyncEntry] = []

    for key, val in node.items():
        if key.startswith("$") or not isinstance(val, dict):
            continue
        if service is None:
            entries.extend(walk_project_tree(val, service=key, chain=[]))
        elif "$path" in val:
            entries.extend(scan_rojo_folder(REPO_ROOT / val["$path"], service, chain, key))
        else:
            cls = val.get("$className", "Folder")
            entries.extend(walk_project_tree(val, service=service, chain=chain + [(key, cls)]))

    return entries


def make_long_bracket_literal(text: str) -> str:
    eq_len = 5
    while f"]{'=' * eq_len}]" in text:
        eq_len += 1
    eq = "=" * eq_len
    return f"[{eq}[\n{text}]{eq}]"


def format_segments_luau(segments: List[Tuple[str, str]]) -> str:
    parts = [f'{{{json.dumps(name)},{json.dumps(cls)}}}' for name, cls in segments]
    return "{" + ",".join(parts) + "}"


def render_delta_chunk(chunk_idx: int, total_chunks_label: str, ops: List[SliceOp]) -> str:
    header = [
        f"-- Auto-generated Studio Sync Chunk {chunk_idx:02d}/{total_chunks_label} (Edit Mode, <= 28 KB).",
        'local RunService = game:GetService("RunService")',
        'assert(not RunService:IsRunning(), "Sync wajib dijalankan di mode Edit (bukan Play)!")',
        'local ScriptEditorService = game:GetService("ScriptEditorService")',
        'local ChangeHistoryService = game:GetService("ChangeHistoryService")',
        'local recId = ChangeHistoryService:TryBeginRecording("SyncDiskToStudio_Chunk_' + f'{chunk_idx:02d}")',
        "",
        "local function ensureTarget(serviceName: string, chain: { { string } }): LuaSourceContainer",
        "\tlocal cur: Instance = game:GetService(serviceName)",
        "\tfor i = 1, #chain do",
        "\t\tlocal name, cls = chain[i][1], chain[i][2]",
        "\t\tlocal existing = cur:FindFirstChild(name)",
        "\t\tif existing and existing.ClassName ~= cls then",
        "\t\t\tlocal savedChildren = existing:GetChildren()",
        "\t\t\tlocal replacement = Instance.new(cls)",
        "\t\t\treplacement.Name = name",
        "\t\t\treplacement.Parent = cur",
        "\t\t\tfor _, ch in ipairs(savedChildren) do ch.Parent = replacement end",
        "\t\t\texisting:Destroy()",
        "\t\t\texisting = replacement",
        "\t\telseif not existing then",
        "\t\t\texisting = Instance.new(cls)",
        "\t\t\texisting.Name = name",
        "\t\t\texisting.Parent = cur",
        "\t\tend",
        "\t\tcur = existing",
        "\tend",
        "\treturn cur :: LuaSourceContainer",
        "end",
        "",
        "local function writeSlice(inst: LuaSourceContainer, offset: number, slice: string)",
        "\tlocal ok, err = pcall(function()",
        "\t\tScriptEditorService:UpdateSourceAsync(inst, function(old: string)",
        "\t\t\tif offset == 0 then return slice end",
        '\t\t\tassert(#old >= offset, "Out-of-order chunk on " .. inst:GetFullName())',
        "\t\t\treturn string.sub(old, 1, offset) .. slice",
        "\t\tend)",
        "\tend)",
        "\tif not ok then",
        "\t\tlocal anyInst: any = inst",
        "\t\tlocal curSrc = anyInst.Source :: string",
        "\t\tif offset == 0 then",
        "\t\t\tanyInst.Source = slice",
        "\t\telse",
        '\t\t\tassert(#curSrc >= offset, "Out-of-order chunk on " .. inst:GetFullName() .. ": " .. tostring(err))',
        "\t\t\tanyInst.Source = string.sub(curSrc, 1, offset) .. slice",
        "\t\tend",
        "\tend",
        "end",
        "",
        "local synced = {}",
    ]

    body: List[str] = []
    for op in ops:
        seg_str = format_segments_luau(op.entry.segments)
        lit = make_long_bracket_literal(op.payload)
        label = f"{op.entry.disk_rel} ({op.part_idx}/{op.part_total})"
        body.append(
            f"do\n"
            f"\tlocal inst = ensureTarget({json.dumps(op.entry.service)}, {seg_str})\n"
            f"\twriteSlice(inst, {op.offset}, {lit})\n"
            f"\ttable.insert(synced, {json.dumps(label)})\n"
            f"end"
        )

    footer = [
        "if recId then",
        "\tChangeHistoryService:FinishRecording(recId, Enum.FinishRecordingOperation.Commit)",
        "end",
        f'return string.format("DELTA_CHUNK_{chunk_idx:02d}_OK (%d ops): %s", #synced, table.concat(synced, ", "))',
        "",
    ]
    return "\n".join(header + body + footer)


def pack_entries_dynamically(entries: List[SyncEntry]) -> List[List[SliceOp]]:
    batches: List[List[SliceOp]] = []
    cur_batch: List[SliceOp] = []

    for entry in entries:
        lines = entry.source.splitlines(keepends=True)
        if not lines:
            lines = [""]
        line_idx = 0
        offset = 0
        raw_pieces: List[Tuple[int, str]] = []

        while line_idx < len(lines):
            cur_rendered_len = (
                len(render_delta_chunk(len(batches) + 1, "99", cur_batch).encode("utf-8"))
                if cur_batch
                else WRAPPER_OVERHEAD_EST
            )
            avail = TARGET_CHUNK_BYTES - cur_rendered_len - PER_OP_OVERHEAD_EST
            if avail < 2048 and cur_batch:
                batches.append(cur_batch)
                cur_batch = []
                continue

            max_payload = max(2048, avail)
            buf: List[str] = []
            buf_b = 0
            while line_idx < len(lines):
                ln = lines[line_idx]
                lb = len(ln.encode("utf-8"))
                if lb > (TARGET_CHUNK_BYTES - WRAPPER_OVERHEAD_EST - PER_OP_OVERHEAD_EST):
                    raise ValueError(f"Single line too long ({lb}B) in {entry.disk_rel}")
                if buf and (buf_b + lb > max_payload):
                    break
                buf.append(ln)
                buf_b += lb
                line_idx += 1

            if not buf:
                if cur_batch:
                    batches.append(cur_batch)
                    cur_batch = []
                    continue
                raise RuntimeError(f"Could not pack line in {entry.disk_rel}")

            piece = "".join(buf)
            op = SliceOp(entry=entry, offset=offset, payload=piece, part_idx=0, part_total=0)

            test_size = len(render_delta_chunk(len(batches) + 1, "99", cur_batch + [op]).encode("utf-8"))
            if cur_batch and test_size > TARGET_CHUNK_BYTES:
                line_idx -= len(buf)
                batches.append(cur_batch)
                cur_batch = []
                continue

            raw_pieces.append((offset, piece))
            cur_batch.append(op)
            offset += len(piece.encode("utf-8"))

        assert offset == entry.byte_len, f"Offset mismatch for {entry.disk_rel}: {offset} != {entry.byte_len}"
        assert "".join(p for _, p in raw_pieces) == entry.source, f"Lossless check failed for {entry.disk_rel}"
        total_parts = len(raw_pieces)
        part_counter = 0
        for b in batches + ([cur_batch] if cur_batch else []):
            for op in b:
                if op.entry is entry and op.part_total == 0:
                    part_counter += 1
                    op.part_idx = part_counter
                    op.part_total = total_parts
        assert part_counter == total_parts

    if cur_batch:
        batches.append(cur_batch)

    return batches


def render_verify_all_script(
    entries: List[SyncEntry],
    allow_prune: bool = True,
    manifest_overrides: Optional[Dict[str, dict]] = None,
) -> str:
    # Compact representation: { "RS", "Shared/RemotesContract", "M", bytes, fnv32, "src/..." }
    cls_code = {
        "Folder": "F",
        "ModuleScript": "M",
        "Script": "S",
        "LocalScript": "L",
        "StarterPlayerScripts": "SPS",
    }
    manifest_rows: List[str] = []
    extra_folders: set[Tuple[str, str]] = set()
    override_map = manifest_overrides or {}

    for e in entries:
        sc = SVC_SHORT[e.service]
        path_parts = [n for n, _ in e.segments]
        acc: List[str] = []
        for idx, (n, c) in enumerate(e.segments):
            acc.append(n)
            if idx < len(e.segments) - 1:
                extra_folders.add((sc, "/".join(acc) + "::" + cls_code.get(c, c)))
        ov = override_map.get(e.disk_rel)
        if ov is not None:
            exp_cls = cls_code.get(ov.get("className", e.segments[-1][1]), "M")
            exp_bytes = int(ov["bytes"])
            exp_fnv = int(ov["fnv32"])
        else:
            exp_cls = cls_code.get(e.segments[-1][1], e.segments[-1][1])
            exp_bytes = e.byte_len
            exp_fnv = e.fnv32
        manifest_rows.append(
            f'\t{{{json.dumps(sc)},{json.dumps("/".join(path_parts))},{json.dumps(exp_cls)},{exp_bytes},{exp_fnv},{json.dumps(e.disk_rel)}}},'
        )

    folder_rows = [
        f'\t[{json.dumps(sc + "/" + key)}] = true,'
        for sc, key in sorted(extra_folders)
    ]

    lines = [
        "-- Auto-generated Studio Sync Verifier (Edit Mode).",
        'local RunService = game:GetService("RunService")',
        'assert(not RunService:IsRunning(), "Verifikasi sync wajib dijalankan di mode Edit!")',
        'local ScriptEditorService = game:GetService("ScriptEditorService")',
        'local ChangeHistoryService = game:GetService("ChangeHistoryService")',
        "local bit32 = bit32",
        "",
        'local SVC = { RS = "ReplicatedStorage", SSS = "ServerScriptService", SP = "StarterPlayer" }',
        'local CLS = { F = "Folder", M = "ModuleScript", S = "Script", L = "LocalScript", SPS = "StarterPlayerScripts" }',
        "",
        "local function fnv1a32(str: string): number",
        "\tlocal h = 2166136261",
        "\tfor i = 1, #str do",
        "\t\th = bit32.bxor(h, string.byte(str, i))",
        "\t\tlocal lo = (h % 65536) * 0x0193",
        "\t\tlocal hi = (math.floor(h / 65536) * 0x0193) % 65536",
        "\t\tlocal shift24 = (h % 256) * 16777216",
        "\t\th = (lo + hi * 65536 + shift24) % 4294967296",
        "\tend",
        "\treturn h",
        "end",
        "",
        "local function readSrc(inst: LuaSourceContainer): string",
        "\tlocal ok, s = pcall(function() return ScriptEditorService:GetEditorSource(inst) end)",
        '\tif ok and typeof(s) == "string" then return string.gsub(string.gsub(s, "\\r\\n", "\\n"), "\\r", "\\n") end',
        '\treturn string.gsub(string.gsub(((inst :: any).Source :: string), "\\r\\n", "\\n"), "\\r", "\\n")',
        "end",
        "",
        "local MANIFEST = {",
        *manifest_rows,
        "}",
        "",
        "local ALLOWED: { [string]: boolean } = {",
        *folder_rows,
        "}",
        "for _, item in ipairs(MANIFEST) do",
        '\tALLOWED[item[1] .. "/" .. item[2] .. "::" .. item[3]] = true',
        "end",
        "",
        'local recId = ChangeHistoryService:TryBeginRecording("VerifyAndPruneStudioSync")',
        'local staleBridge = game:GetService("ServerScriptService"):FindFirstChild("_StudioTestBridge")',
        "if staleBridge then staleBridge:Destroy() end",
        'local staleQaRemote = game:GetService("ReplicatedStorage"):FindFirstChild("_StudioQARemote")',
        "if staleQaRemote then staleQaRemote:Destroy() end",
        "",
        "local REV_CLS = { Folder = 'F', ModuleScript = 'M', Script = 'S', LocalScript = 'L', StarterPlayerScripts = 'SPS' }",
        "local pruned = {}",
        "local function pruneSubtree(sc: string, inst: Instance, relPath: string)",
        "\tfor _, child in ipairs(inst:GetChildren()) do",
        '\t\tlocal childRel = relPath .. "/" .. child.Name',
        '\t\tlocal cc = REV_CLS[child.ClassName] or child.ClassName',
        '\t\tlocal key = sc .. "/" .. childRel .. "::" .. cc',
        "\t\tif not ALLOWED[key] then",
        "\t\t\ttable.insert(pruned, child:GetFullName())",
        "\t\t\tchild:Destroy()",
        "\t\telse",
        "\t\t\tpruneSubtree(sc, child, childRel)",
        "\t\tend",
        "\tend",
        "end",
        "",
        'for _, r in ipairs({ { "RS", { "Shared" } }, { "SSS", { "Server" } }, { "SP", { "StarterPlayerScripts", "Client" } } }) do',
        "\tif " + ("true" if allow_prune else "false") + " then",
        "\t\tlocal cur: Instance? = game:GetService(SVC[r[1]])",
        "\t\tfor _, seg in ipairs(r[2]) do cur = if cur then cur:FindFirstChild(seg) else nil end",
        '\t\tif cur then pruneSubtree(r[1], cur, table.concat(r[2], "/")) end',
        "\tend",
        "end",
        "if recId then ChangeHistoryService:FinishRecording(recId, Enum.FinishRecordingOperation.Commit) end",
        "",
        "local issues = {}",
        "local totalBytes = 0",
        "for _, item in ipairs(MANIFEST) do",
        "\tlocal cur: Instance? = game:GetService(SVC[item[1]])",
        '\tfor _, seg in ipairs(string.split(item[2], "/")) do',
        "\t\tcur = if cur then cur:FindFirstChild(seg) else nil",
        "\tend",
        "\tlocal expectedClass = CLS[item[3]]",
        "\tif not cur then",
        '\t\ttable.insert(issues, "MISSING: " .. item[6])',
        "\telseif cur.ClassName ~= expectedClass then",
        '\t\ttable.insert(issues, string.format("CLASS_MISMATCH %s: got %s expected %s", item[6], cur.ClassName, expectedClass))',
        "\telse",
        "\t\tlocal src = readSrc(cur :: LuaSourceContainer)",
        "\t\ttotalBytes += #src",
        "\t\tif #src ~= item[4] then",
        '\t\t\ttable.insert(issues, string.format("LEN_MISMATCH %s: got %d expected %d", item[6], #src, item[4]))',
        "\t\telse",
        "\t\t\tlocal actualHash = fnv1a32(src)",
        "\t\t\tif actualHash ~= item[5] then",
        '\t\t\t\ttable.insert(issues, string.format("HASH_MISMATCH %s: got %u expected %u", item[6], actualHash, item[5]))',
        "\t\t\tend",
        "\t\tend",
        "\tend",
        "end",
        "",
        "if #issues > 0 then",
        '\terror("SYNC_VERIFY_FAILED:\\n" .. table.concat(issues, "\\n"))',
        "end",
        "",
        "return string.format(",
        '\t"SYNC_VERIFY_PASS: %d/%d modules exact (total %d bytes) | Pruned=%d (%s)",',
        '\t#MANIFEST, #MANIFEST, totalBytes, #pruned, if #pruned > 0 then table.concat(pruned, ", ") else "none"',
        ")",
        "",
    ]
    return "\n".join(lines)


def audit_guardrails(all_entries: List[SyncEntry]) -> None:
    disk_src_files = {
        p.relative_to(REPO_ROOT).as_posix()
        for p in (REPO_ROOT / "src").rglob("*.luau")
        if p.is_file()
    }
    mapped_src_files = {e.disk_rel for e in all_entries}
    unmapped = sorted(disk_src_files - mapped_src_files)
    if unmapped:
        raise RuntimeError(f"Unmapped .luau files under src/: {unmapped}")

    mon = next((e for e in all_entries if e.disk_rel == EXPECTED_MONETIZATION_REL), None)
    if not mon:
        raise RuntimeError(f"Missing {EXPECTED_MONETIZATION_REL}")
    if mon.byte_len != EXPECTED_MONETIZATION_BYTES or mon.fnv32 != EXPECTED_MONETIZATION_FNV32:
        raise RuntimeError(
            f"GUARDRAIL VIOLATION: {EXPECTED_MONETIZATION_REL} modified! "
            f"(bytes={mon.byte_len} vs {EXPECTED_MONETIZATION_BYTES}, fnv32={mon.fnv32} vs {EXPECTED_MONETIZATION_FNV32})"
        )

    semi_paren_re = re.compile(r"^\s*;\s*\(")
    for e in all_entries:
        for lineno, line in enumerate(e.source.splitlines(), start=1):
            if semi_paren_re.match(line):
                raise RuntimeError(f"GUARDRAIL VIOLATION `;(` at {e.disk_rel}:{lineno}: {line}")


def load_manifest(path: Path) -> Dict[str, dict]:
    if not path.is_file():
        return {}
    data = json.loads(path.read_text(encoding="utf-8-sig"))
    return data.get("modules", {})


def save_manifest(path: Path, entries: List[SyncEntry]) -> None:
    modules = {}
    for e in sorted(entries, key=lambda x: x.disk_rel):
        rbx_path = e.service + "/" + "/".join(n for n, _ in e.segments)
        modules[e.disk_rel] = {
            "rbxPath": rbx_path,
            "className": e.segments[-1][1],
            "bytes": e.byte_len,
            "fnv32": e.fnv32,
        }
    payload = {
        "seededFrom": "studio_verified_disk",
        "seededAt": datetime.now(timezone.utc).isoformat(),
        "moduleCount": len(modules),
        "modules": modules,
    }
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")


def dry_run_verify(delta_entries: List[SyncEntry], chunk_paths: List[Path]) -> int:
    def key_of(svc: str, segs: List[Tuple[str, str]]) -> str:
        return svc + "/" + "/".join(f"{n}::{c}" for n, c in segs)

    op_re = re.compile(
        r'do\s+local inst = ensureTarget\("([^"]+)",\s*(\{.+?\})\)\s+'
        r"writeSlice\(inst,\s*(\d+),\s*\[(=+)\[\n(.*?)\]\4\]\)\s+"
        r'table\.insert\(synced,\s*"([^"]+)"\)\s+end',
        re.DOTALL,
    )
    pair_re = re.compile(r'\{"([^"]+)","([^"]+)"\}')
    virtual: Dict[str, bytes] = {}
    ops = 0
    for cp in chunk_paths:
        raw = cp.read_text(encoding="utf-8")
        matches = list(op_re.finditer(raw))
        if not matches:
            raise RuntimeError(f"Dry-run found 0 writeSlice ops in {cp}")
        for m in matches:
            svc = m.group(1)
            segs = [(pm.group(1), pm.group(2)) for pm in pair_re.finditer(m.group(2))]
            offset = int(m.group(3))
            payload = m.group(5).encode("utf-8")
            k = key_of(svc, segs)
            if offset == 0:
                virtual[k] = payload
            else:
                old = virtual.get(k, b"")
                if len(old) < offset:
                    raise RuntimeError(f"Dry-run out-of-order slice on {k}: {len(old)} < {offset}")
                virtual[k] = old[:offset] + payload
            ops += 1

    for e in delta_entries:
        k = key_of(e.service, e.segments)
        actual = virtual.get(k)
        if actual is None:
            raise RuntimeError(f"Dry-run missing {e.disk_rel}")
        if len(actual) != e.byte_len or fnv1a_32(actual) != e.fnv32:
            raise RuntimeError(f"Dry-run mismatch on {e.disk_rel}: len={len(actual)}/{e.byte_len}")
    return ops


def main() -> int:
    ap = argparse.ArgumentParser(description="Dynamic Rojo -> Roblox Studio delta sync generator")
    ap.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST, help="Path to studio_synced_manifest.json")
    ap.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR, help="Output folder for delta chunks & verifier")
    ap.add_argument("--full", action="store_true", help="Emit chunks for ALL modules in src/")
    ap.add_argument("--files", nargs="+", help="Emit chunks ONLY for matching relative paths or suffixes")
    ap.add_argument("--mark-synced", action="store_true", help="Update manifest JSON to match current disk src/ (or only --files if given)")
    ap.add_argument("--mark-from-verify", type=Path, help="Update manifest JSON directly from an exact sync_verify_all.luau that passed in Studio (race-free)")
    ap.add_argument("--no-prune", action="store_true", help="Skip pruning unknown scripts during verify")
    args = ap.parse_args()

    if args.mark_from_verify:
        vtxt = args.mark_from_verify.read_text(encoding="utf-8-sig")
        svc_map = {"RS": "ReplicatedStorage", "SSS": "ServerScriptService", "SP": "StarterPlayer"}
        cls_map = {"F": "Folder", "M": "ModuleScript", "S": "Script", "L": "LocalScript", "SPS": "StarterPlayerScripts"}
        row_re = re.compile(r'\{"(RS|SSS|SP)","([^"]+)","([A-Z]+)",(\d+),(\d+),"([^"]+)"\}')
        modules = {}
        for m in row_re.finditer(vtxt):
            sc, rpath, cc, b_len, h_val, rel = m.groups()
            modules[rel] = {
                "rbxPath": svc_map[sc] + "/" + rpath,
                "className": cls_map.get(cc, cc),
                "bytes": int(b_len),
                "fnv32": int(h_val),
            }
        if not modules:
            print(f"ERROR: Could not parse any MANIFEST rows from {args.mark_from_verify}", file=sys.stderr)
            return 1
        payload = {
            "seededFrom": str(args.mark_from_verify.name),
            "seededAt": datetime.now(timezone.utc).isoformat(),
            "moduleCount": len(modules),
            "modules": dict(sorted(modules.items())),
        }
        args.manifest.parent.mkdir(parents=True, exist_ok=True)
        args.manifest.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        print(f"MANIFEST_UPDATED_FROM_VERIFY: {len(modules)} modules -> {args.manifest.relative_to(REPO_ROOT).as_posix()}")
        return 0

    project = json.loads(PROJECT_JSON.read_text(encoding="utf-8-sig"))
    all_entries = walk_project_tree(project["tree"])
    if not all_entries:
        print("ERROR: No Luau modules found via default.project.json", file=sys.stderr)
        return 1

    audit_guardrails(all_entries)
    baseline = load_manifest(args.manifest)

    if args.mark_synced:
        if args.files:
            wanted = [f.replace("\\", "/") for f in args.files]
            updated = 0
            for e in all_entries:
                if any(e.disk_rel == w or e.disk_rel.endswith("/" + w) or e.disk_rel.endswith(w) for w in wanted):
                    rbx_path = e.service + "/" + "/".join(n for n, _ in e.segments)
                    baseline[e.disk_rel] = {
                        "rbxPath": rbx_path,
                        "className": e.segments[-1][1],
                        "bytes": e.byte_len,
                        "fnv32": e.fnv32,
                    }
                    updated += 1
            payload = {
                "seededFrom": "studio_verified_partial",
                "seededAt": datetime.now(timezone.utc).isoformat(),
                "moduleCount": len(baseline),
                "modules": dict(sorted(baseline.items())),
            }
            args.manifest.parent.mkdir(parents=True, exist_ok=True)
            args.manifest.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
            print(f"MANIFEST_UPDATED_PARTIAL: {updated} files updated (total {len(baseline)}) -> {args.manifest.relative_to(REPO_ROOT).as_posix()}")
            return 0
        save_manifest(args.manifest, all_entries)
        print(f"MANIFEST_UPDATED: {len(all_entries)} modules -> {args.manifest.relative_to(REPO_ROOT).as_posix()}")
        return 0

    delta_entries: List[SyncEntry] = []
    verify_entries: List[SyncEntry] = all_entries
    verify_overrides: Dict[str, dict] = {}
    allow_prune = not args.no_prune

    if args.full:
        for e in all_entries:
            e.delta_reason = "FULL"
            delta_entries.append(e)
    elif args.files:
        wanted = [f.replace("\\", "/") for f in args.files]
        selected_rels = set()
        for e in all_entries:
            if any(e.disk_rel == w or e.disk_rel.endswith("/" + w) or e.disk_rel.endswith(w) for w in wanted):
                e.delta_reason = "TARGETED"
                delta_entries.append(e)
                selected_rels.add(e.disk_rel)
        if not delta_entries:
            print(f"ERROR: No modules matched --files {args.files}", file=sys.stderr)
            return 1
        # In targeted --files mode, verify selected files against disk and other existing baseline files against baseline manifest
        verify_entries = []
        for e in all_entries:
            if e.disk_rel in selected_rels:
                verify_entries.append(e)
            elif e.disk_rel in baseline:
                verify_entries.append(e)
                verify_overrides[e.disk_rel] = baseline[e.disk_rel]
        allow_prune = False
    else:
        for e in all_entries:
            b = baseline.get(e.disk_rel)
            if not b:
                e.delta_reason = "NEW"
                delta_entries.append(e)
            elif (
                b.get("bytes") != e.byte_len
                or b.get("fnv32") != e.fnv32
                or b.get("className") != e.segments[-1][1]
            ):
                e.delta_reason = f"MODIFIED ({b.get('bytes')}B -> {e.byte_len}B)"
                delta_entries.append(e)

    args.out_dir.mkdir(parents=True, exist_ok=True)
    for old in args.out_dir.glob("delta_chunk_*.luau"):
        old.unlink()
    verify_path = args.out_dir / "sync_verify_all.luau"
    if verify_path.exists():
        verify_path.unlink()

    batches = pack_entries_dynamically(delta_entries)
    total_chunks = len(batches)
    chunk_paths: List[Path] = []
    for idx, batch in enumerate(batches, start=1):
        content = render_delta_chunk(idx, f"{total_chunks:02d}", batch)
        b_len = len(content.encode("utf-8"))
        if b_len > HARD_MAX_CHUNK_BYTES:
            raise RuntimeError(f"delta_chunk_{idx:02d}.luau exceeded 28 KB ({b_len} B)")
        out_file = args.out_dir / f"delta_chunk_{idx:02d}.luau"
        out_file.write_text(content, encoding="utf-8", newline="\n")
        chunk_paths.append(out_file)

    verify_content = render_verify_all_script(
        verify_entries,
        allow_prune=allow_prune,
        manifest_overrides=verify_overrides,
    )
    v_len = len(verify_content.encode("utf-8"))
    if v_len > HARD_MAX_CHUNK_BYTES:
        raise RuntimeError(f"sync_verify_all.luau exceeded 28 KB ({v_len} B)")
    verify_path.write_text(verify_content, encoding="utf-8", newline="\n")

    ops = dry_run_verify(delta_entries, chunk_paths) if delta_entries else 0

    print(f"Total src/ modules: {len(all_entries)} | Delta to sync: {len(delta_entries)} | Chunks: {total_chunks} | Verifying: {len(verify_entries)}")
    for e in delta_entries:
        print(f"  - [{e.delta_reason}] {e.disk_rel} ({e.byte_len:,} B, fnv32={e.fnv32})")
    for cp in chunk_paths:
        sz = cp.stat().st_size
        print(f"  -> {cp} ({sz:,} B / {sz/1024:.2f} KB)")
    print(f"  -> {verify_path} ({v_len:,} B / {v_len/1024:.2f} KB)")
    print(f"DRY_RUN_VERIFY_PASS: {len(delta_entries)} delta modules verified across {ops} writeSlice ops; manifest verifies {len(verify_entries)}/{len(verify_entries)} modules.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
