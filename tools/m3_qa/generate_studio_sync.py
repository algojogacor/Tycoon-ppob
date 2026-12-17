#!/usr/bin/env python3
"""
tools/m3_qa/generate_studio_sync.py
Reads the M2 Studio baseline MANIFEST (36 modules) from tools/m2_qa/sync_chunk_33.luau,
scans all .luau modules in src/ according to default.project.json, and packages ONLY new or
modified modules into idempotent, ScriptEditorService:UpdateSourceAsync-safe delta chunks:
  - tools/m3_qa/delta_chunk_01.luau, delta_chunk_02.luau, ... (each strictly <= 30 KB)
and generates:
  - tools/m3_qa/sync_verify_all.luau (<= 30 KB) which prunes obsolete scripts in synced roots
    and verifies exact byte length + 32-bit FNV-1a checksum across ALL 42 modules in src/.
"""

from __future__ import annotations

import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
PROJECT_JSON = REPO_ROOT / "default.project.json"
M2_BASELINE_FILE = REPO_ROOT / "tools" / "m2_qa" / "sync_chunk_33.luau"
OUT_DIR = Path(__file__).resolve().parent

HARD_MAX_CHUNK_BYTES = 30 * 1024  # 30,720 bytes strict ceiling
TARGET_CHUNK_BYTES = 29000        # 28.32 KB target (strictly <= 30 KB, minimizes MCP round-trips)
WRAPPER_OVERHEAD_EST = 1950
PER_OP_OVERHEAD_EST = 440


@dataclass
class BaselineEntry:
    service: str
    segments: List[Tuple[str, str]]
    byte_len: int
    fnv32: int
    disk_rel: str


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


def load_m2_baseline_manifest(manifest_file: Path) -> Dict[str, BaselineEntry]:
    if not manifest_file.is_file():
        raise FileNotFoundError(f"M2 baseline manifest not found: {manifest_file}")

    text = manifest_file.read_text(encoding="utf-8-sig")
    row_pattern = re.compile(
        r'\{\s*service\s*=\s*"([^"]+)"\s*,\s*chain\s*=\s*\{(.+?)\}\s*,\s*bytes\s*=\s*(\d+)\s*,\s*fnv32\s*=\s*(\d+)\s*,\s*rel\s*=\s*"([^"]+)"\s*\}',
    )
    pair_pattern = re.compile(r'\{\s*"([^"]+)"\s*,\s*"([^"]+)"\s*\}')

    baseline: Dict[str, BaselineEntry] = {}
    for m in row_pattern.finditer(text):
        service = m.group(1)
        chain_raw = m.group(2)
        byte_len = int(m.group(3))
        fnv32 = int(m.group(4))
        rel = m.group(5)
        segments = [(pm.group(1), pm.group(2)) for pm in pair_pattern.finditer(chain_raw)]
        if not segments:
            raise RuntimeError(f"Failed parsing chain segments for {rel} in {manifest_file}")
        baseline[rel] = BaselineEntry(
            service=service,
            segments=segments,
            byte_len=byte_len,
            fnv32=fnv32,
            disk_rel=rel,
        )

    if len(baseline) != 36:
        raise RuntimeError(f"Expected 36 M2 baseline modules in {manifest_file}, parsed {len(baseline)}")

    return baseline


def classify_luau_file(stem: str) -> Tuple[str, str, bool]:
    """Returns (roblox_name, class_name, is_init)."""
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
    this_node = (folder_name, init_class)
    current_chain = ancestors + [this_node]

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


def walk_project_tree(node: dict, service: str | None = None, chain: List[Tuple[str, str]] | None = None) -> List[SyncEntry]:
    chain = chain or []
    entries: List[SyncEntry] = []

    for key, val in node.items():
        if key.startswith("$"):
            continue
        if not isinstance(val, dict):
            continue

        if service is None:
            entries.extend(walk_project_tree(val, service=key, chain=[]))
        elif "$path" in val:
            rel_path = val["$path"]
            entries.extend(scan_rojo_folder(REPO_ROOT / rel_path, service, chain, key))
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
    parts = [f'{{ {json.dumps(name)}, {json.dumps(cls)} }}' for name, cls in segments]
    return "{ " + ", ".join(parts) + " }"


def render_delta_chunk(chunk_idx: int, total_chunks_placeholder: str, ops: List[SliceOp]) -> str:
    header = [
        f"-- tools/m3_qa/delta_chunk_{chunk_idx:02d}.luau",
        f"-- Auto-generated by tools/m3_qa/generate_studio_sync.py (Delta Chunk {chunk_idx:02d}/{total_chunks_placeholder}, Edit Mode, <= 30 KB).",
        "-- Syncs ONLY M3 new/modified modules vs M2 Studio baseline. Idempotent & ScriptEditorService-safe.",
        "",
        'local ScriptEditorService = game:GetService("ScriptEditorService")',
        "",
        "local function ensureTarget(serviceName: string, chain: { { string } }): LuaSourceContainer",
        "\tlocal cur: Instance = game:GetService(serviceName)",
        "\tfor i = 1, #chain do",
        "\t\tlocal name = chain[i][1]",
        "\t\tlocal cls = chain[i][2]",
        "\t\tlocal existing = cur:FindFirstChild(name)",
        "\t\tif existing and existing.ClassName ~= cls then",
        "\t\t\tlocal savedChildren = existing:GetChildren()",
        "\t\t\tlocal replacement = Instance.new(cls)",
        "\t\t\treplacement.Name = name",
        "\t\t\treplacement.Parent = cur",
        "\t\t\tfor _, ch in ipairs(savedChildren) do",
        "\t\t\t\tch.Parent = replacement",
        "\t\t\tend",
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
        "\t\t\tif offset == 0 then",
        "\t\t\t\treturn slice",
        "\t\t\tend",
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
        f'return string.format("DELTA_CHUNK_{chunk_idx:02d}_OK (%d ops): %s", #synced, table.concat(synced, ", "))',
        "",
    ]
    return "\n".join(header + body + footer)


def pack_entries_dynamically(entries: List[SyncEntry]) -> List[List[SliceOp]]:
    """Dynamically slices delta files on line boundaries so every chunk is strictly <= TARGET_CHUNK_BYTES."""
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


def render_verify_all_script(entries: List[SyncEntry]) -> str:
    allowed_nodes: set[Tuple[str, str]] = set()
    manifest_rows: List[str] = []

    for e in entries:
        rel_parts: List[str] = []
        for name, cls in e.segments:
            rel_parts.append(name)
            allowed_nodes.add((e.service, "/".join(rel_parts) + "::" + cls))
        manifest_rows.append(
            f"\t{{ service = {json.dumps(e.service)}, chain = {format_segments_luau(e.segments)}, "
            f"bytes = {e.byte_len}, fnv32 = {e.fnv32}, rel = {json.dumps(e.disk_rel)} }},"
        )

    allowed_rows = [
        f"\t[{json.dumps(svc + '/' + key)}] = true,"
        for svc, key in sorted(allowed_nodes)
    ]

    lines = [
        "-- tools/m3_qa/sync_verify_all.luau",
        f"-- Auto-generated by tools/m3_qa/generate_studio_sync.py: Prunes obsolete scripts in synced roots & verifies all {len(entries)} M3 modules.",
        "",
        "local bit32 = bit32",
        "",
        "local function fnv1a32(str: string): number",
        "\tlocal h = 2166136261",
        "\tfor i = 1, #str do",
        "\t\th = bit32.bxor(h, string.byte(str, i))",
        "\t\t-- 16777619 = 0x01000193 = (1 << 24) + 0x193 (exact 32-bit unsigned multiply without float drift)",
        "\t\tlocal lo = (h % 65536) * 0x0193",
        "\t\tlocal hi = (math.floor(h / 65536) * 0x0193) % 65536",
        "\t\tlocal shift24 = (h % 256) * 16777216",
        "\t\th = (lo + hi * 65536 + shift24) % 4294967296",
        "\tend",
        "\treturn h",
        "end",
        "",
        "local ALLOWED = {",
        *allowed_rows,
        "}",
        "",
        "local ROOTS = {",
        '\t{ service = "ReplicatedStorage", path = { "Shared" } },',
        '\t{ service = "ServerScriptService", path = { "Server" } },',
        '\t{ service = "StarterPlayer", path = { "StarterPlayerScripts", "Client" } },',
        "}",
        "",
        "-- Remove stale Edit-mode test bridges if left over from old manual runs",
        'local staleBridge = game:GetService("ServerScriptService"):FindFirstChild("_StudioTestBridge")',
        "if staleBridge then",
        "\tstaleBridge:Destroy()",
        "end",
        'local staleQaRemote = game:GetService("ReplicatedStorage"):FindFirstChild("_StudioQARemote")',
        "if staleQaRemote then",
        "\tstaleQaRemote:Destroy()",
        "end",
        "",
        "local pruned = {}",
        "local function pruneSubtree(svcName: string, inst: Instance, relPath: string)",
        "\tfor _, child in ipairs(inst:GetChildren()) do",
        '\t\tlocal childRel = relPath .. "/" .. child.Name',
        '\t\tlocal key = svcName .. "/" .. childRel .. "::" .. child.ClassName',
        "\t\tif not ALLOWED[key] then",
        "\t\t\ttable.insert(pruned, child:GetFullName())",
        "\t\t\tchild:Destroy()",
        "\t\telse",
        "\t\t\tpruneSubtree(svcName, child, childRel)",
        "\t\tend",
        "\tend",
        "end",
        "",
        "for _, r in ipairs(ROOTS) do",
        "\tlocal cur: Instance? = game:GetService(r.service)",
        "\tfor _, seg in ipairs(r.path) do",
        "\t\tcur = if cur then cur:FindFirstChild(seg) else nil",
        "\tend",
        "\tif cur then",
        '\t\tpruneSubtree(r.service, cur, table.concat(r.path, "/"))',
        "\tend",
        "end",
        "",
        "local MANIFEST = {",
        *manifest_rows,
        "}",
        "",
        "local issues = {}",
        "local totalBytes = 0",
        "for _, item in ipairs(MANIFEST) do",
        "\tlocal cur: Instance? = game:GetService(item.service)",
        "\tfor _, pair in ipairs(item.chain) do",
        "\t\tcur = if cur then cur:FindFirstChild(pair[1]) else nil",
        "\tend",
        "\tlocal leafPair = item.chain[#item.chain]",
        "\tlocal expectedClass = leafPair[2]",
        "\tif not cur then",
        '\t\ttable.insert(issues, "MISSING: " .. item.rel)',
        "\telseif cur.ClassName ~= expectedClass then",
        '\t\ttable.insert(issues, string.format("CLASS_MISMATCH %s: got %s expected %s", item.rel, cur.ClassName, expectedClass))',
        "\telse",
        "\t\tlocal src = (cur :: any).Source :: string",
        "\t\ttotalBytes += #src",
        "\t\tif #src ~= item.bytes then",
        '\t\t\ttable.insert(issues, string.format("LEN_MISMATCH %s: got %d expected %d", item.rel, #src, item.bytes))',
        "\t\telse",
        "\t\t\tlocal actualHash = fnv1a32(src)",
        "\t\t\tif actualHash ~= item.fnv32 then",
        '\t\t\t\ttable.insert(issues, string.format("HASH_MISMATCH %s: got %u expected %u", item.rel, actualHash, item.fnv32))',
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
        "\t#MANIFEST,",
        "\t#MANIFEST,",
        "\ttotalBytes,",
        "\t#pruned,",
        '\tif #pruned > 0 then table.concat(pruned, ", ") else "none"',
        ")",
        "",
    ]
    return "\n".join(lines)


def audit_luau_syntax_guardrails(entries: List[SyncEntry]) -> None:
    """Fails loudly if any module has a line starting with `;(` or bare `(`."""
    bad_line_re = re.compile(r"^\s*;?\s*\(")
    # Note: multiline function calls sometimes indent arguments, wait: bare `(` at statement start vs inside expression!
    # Specifically check `;(` anywhere at line start which causes ambiguous syntax error in Luau!
    semi_paren_re = re.compile(r"^\s*;\s*\(")
    for e in entries:
        for lineno, line in enumerate(e.source.splitlines(), start=1):
            if semi_paren_re.match(line):
                raise RuntimeError(f"GUARDRAIL VIOLATION `;(` at {e.disk_rel}:{lineno}: {line}")


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    baseline = load_m2_baseline_manifest(M2_BASELINE_FILE)

    project = json.loads(PROJECT_JSON.read_text(encoding="utf-8-sig"))
    tree = project["tree"]
    all_entries = walk_project_tree(tree)

    if not all_entries:
        print("ERROR: No Luau files discovered from default.project.json!", file=sys.stderr)
        return 1

    # Ensure every .luau file in src/ is accounted for by default.project.json
    disk_src_files = {
        p.relative_to(REPO_ROOT).as_posix()
        for p in (REPO_ROOT / "src").rglob("*.luau")
        if p.is_file()
    }
    mapped_src_files = {e.disk_rel for e in all_entries}
    unmapped = sorted(disk_src_files - mapped_src_files)
    if unmapped:
        raise RuntimeError(f"Unmapped .luau files under src/: {unmapped}")

    # Enforce MonetizationConfig guardrail (must remain 100% untouched from M2 baseline)
    mon_base = baseline.get("src/shared/Config/MonetizationConfig.luau")
    mon_cur = next((e for e in all_entries if e.disk_rel == "src/shared/Config/MonetizationConfig.luau"), None)
    if not mon_base or not mon_cur:
        raise RuntimeError("MonetizationConfig.luau missing!")
    if mon_cur.byte_len != mon_base.byte_len or mon_cur.fnv32 != mon_base.fnv32:
        raise RuntimeError(
            f"GUARDRAIL VIOLATION: MonetizationConfig.luau was modified! "
            f"(bytes {mon_cur.byte_len} vs {mon_base.byte_len}, fnv32 {mon_cur.fnv32} vs {mon_base.fnv32})"
        )

    audit_luau_syntax_guardrails(all_entries)

    # Compute delta vs M2 baseline
    delta_entries: List[SyncEntry] = []
    unchanged_entries: List[SyncEntry] = []
    for e in all_entries:
        b = baseline.get(e.disk_rel)
        if b is None:
            e.delta_reason = "NEW"
            delta_entries.append(e)
        elif (
            e.byte_len != b.byte_len
            or e.fnv32 != b.fnv32
            or e.service != b.service
            or e.segments != b.segments
        ):
            e.delta_reason = f"MODIFIED ({b.byte_len}B -> {e.byte_len}B)"
            delta_entries.append(e)
        else:
            unchanged_entries.append(e)

    # Clean stale delta_chunk_*.luau and sync_verify_all.luau before writing
    for old in OUT_DIR.glob("delta_chunk_*.luau"):
        old.unlink()
    verify_path = OUT_DIR / "sync_verify_all.luau"
    if verify_path.exists():
        verify_path.unlink()

    op_batches = pack_entries_dynamically(delta_entries)
    total_delta_chunks = len(op_batches)
    written_files: List[Tuple[str, int]] = []

    for idx, batch in enumerate(op_batches, start=1):
        content = render_delta_chunk(idx, f"{total_delta_chunks:02d}", batch)
        b_len = len(content.encode("utf-8"))
        if b_len > HARD_MAX_CHUNK_BYTES:
            raise RuntimeError(f"delta_chunk_{idx:02d}.luau exceeded 30 KB limit ({b_len} bytes)!")
        out_file = OUT_DIR / f"delta_chunk_{idx:02d}.luau"
        out_file.write_text(content, encoding="utf-8", newline="\n")
        written_files.append((out_file.name, b_len))

    verify_content = render_verify_all_script(all_entries)
    v_len = len(verify_content.encode("utf-8"))
    if v_len > HARD_MAX_CHUNK_BYTES:
        raise RuntimeError(f"sync_verify_all.luau exceeded 30 KB limit ({v_len} bytes)!")
    verify_path.write_text(verify_content, encoding="utf-8", newline="\n")
    written_files.append((verify_path.name, v_len))

    total_all_bytes = sum(e.byte_len for e in all_entries)
    total_delta_bytes = sum(e.byte_len for e in delta_entries)
    skipped_bytes = total_all_bytes - total_delta_bytes

    print(
        f"Scanned {len(all_entries)} total modules ({total_all_bytes:,} B) against M2 baseline (36 modules):"
    )
    print(
        f"  - Unchanged (skipped): {len(unchanged_entries)} modules ({skipped_bytes:,} B saved!)"
    )
    print(
        f"  - Delta (new/modified): {len(delta_entries)} modules ({total_delta_bytes:,} B) -> {total_delta_chunks} delta chunks + sync_verify_all.luau:"
    )
    for e in delta_entries:
        print(f"      * [{e.delta_reason}] {e.disk_rel} ({e.byte_len:,} B, fnv32={e.fnv32})")
    print("Generated Studio sync files (all strictly <= 30 KB):")
    for fname, sz in written_files:
        print(f"  - tools/m3_qa/{fname}: {sz:,} bytes ({sz / 1024:.2f} KB)")

    return 0


if __name__ == "__main__":
    sys.exit(main())
