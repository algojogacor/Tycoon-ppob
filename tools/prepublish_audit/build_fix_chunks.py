#!/usr/bin/env python3
r"""
tools/prepublish_audit/build_fix_chunks.py

Splits large Edit-mode Luau scripts (`fix_01_houses_and_yards.luau` 99 KB and
`fix_03_lively_interiors.luau` 85 KB) into ordered `< 31 KB` Studio Edit chunks
(`fix_01_p1..p4.luau` and `fix_03_p1..p3.luau`) WITHOUT relying on `_G` (which
does NOT persist across stateless Studio MCP `execute_luau` calls!).

Mechanism (field-proven in M2/M3/M4 Studio sync):
- Chunks 1..N-1 stage exact byte slices into a temporary `ModuleScript` in
  `ServerStorage._AuditStage_<id>` via `ScriptEditorService:UpdateSourceAsync`
  (with `.Source` fallback).
- Chunk N writes the final slice, verifies exact byte length + FNV-1a 32-bit
  hash of the assembled `.Source`, clones to a fresh `ModuleScript` (avoiding
  Edit-mode require cache), destroys the staging module, executes `pcall(require, clone)`,
  ALWAYS destroys the clone (zero leftover scripts!), and returns the exact
  verbatim return string of the original script!
"""

from __future__ import annotations

import pathlib

AUDIT_DIR = pathlib.Path(r"d:\Projects\tycoon-loket-ppob\tools\prepublish_audit")
MAX_SLICE_BYTES = 26500  # Leaves headroom for loader wrapper so every chunk < 30.5 KB (< 32 KB)


def fnv1a_32(data: bytes) -> int:
    h = 0x811C9DC5
    for b in data:
        h ^= b
        h = (h * 0x01000193) & 0xFFFFFFFF
    return h


def pick_delimiter(text: str) -> tuple[str, str]:
    for n in range(6, 16):
        eq = "=" * n
        open_d = f"[{eq}["
        close_d = f"]{eq}]"
        if open_d not in text and close_d not in text:
            return open_d, close_d
    raise RuntimeError("Could not find unused Lua long-bracket delimiter")


def slice_by_lines(text: str, max_bytes: int) -> list[tuple[int, str]]:
    """Splits UTF-8 text strictly on newline boundaries into <= max_bytes chunks."""
    chunks: list[tuple[int, str]] = []
    lines = text.splitlines(keepends=True)
    cur_parts: list[str] = []
    cur_bytes = 0
    offset = 0
    for line in lines:
        lb = len(line.encode("utf-8"))
        if cur_parts and cur_bytes + lb > max_bytes:
            s = "".join(cur_parts)
            chunks.append((offset, s))
            offset += len(s.encode("utf-8"))
            cur_parts = [line]
            cur_bytes = lb
        else:
            cur_parts.append(line)
            cur_bytes += lb
    if cur_parts:
        s = "".join(cur_parts)
        chunks.append((offset, s))
    return chunks


STAGE_HELPER = r'''local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")

local STAGE_NAME = "{stage_name}"

local function getOrCreateStage(reset: boolean): ModuleScript
	local existing = ServerStorage:FindFirstChild(STAGE_NAME)
	if reset and existing then
		existing:Destroy()
		existing = nil
	end
	if existing and existing:IsA("ModuleScript") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local mod = Instance.new("ModuleScript")
	mod.Name = STAGE_NAME
	mod.Parent = ServerStorage
	return mod
end

local function writeSlice(mod: ModuleScript, offset: number, slice: string): number
	local finalLen = 0
	local ok, err = pcall(function()
		ScriptEditorService:UpdateSourceAsync(mod, function(old: string)
			if offset == 0 then
				finalLen = #slice
				return slice
			end
			assert(#old == offset, string.format("Out-of-order chunk on %s: expected offset %d, got %d", STAGE_NAME, offset, #old))
			local nextSrc = old .. slice
			finalLen = #nextSrc
			return nextSrc
		end)
	end)
	if not ok then
		local anyMod: any = mod
		local curSrc = anyMod.Source :: string
		if offset == 0 then
			anyMod.Source = slice
			finalLen = #slice
		else
			assert(#curSrc == offset, string.format("Out-of-order fallback on %s: expected %d, got %d (%s)", STAGE_NAME, offset, #curSrc, tostring(err)))
			local nextSrc = curSrc .. slice
			anyMod.Source = nextSrc
			finalLen = #nextSrc
		end
	end
	return finalLen
end
'''

FINAL_EXEC = r'''
local function fnv1a32(s: string): number
	local h = 0x811C9DC5
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		-- Exact 32-bit FNV-1a multiply by 16777619 (0x01000193) avoiding float53 precision loss
		local lo = bit32.band(h, 0xFFFF)
		local hi = bit32.rshift(h, 16)
		local mulLo = bit32.band(lo * 0x01000193, 0xFFFFFFFF)
		local mulHi = bit32.band(hi * 0x01000193, 0xFFFF)
		h = bit32.band(mulLo + bit32.lshift(mulHi, 16), 0xFFFFFFFF)
	end
	return h
end

local assembled = (mod :: any).Source :: string
if #assembled ~= {expected_len} then
	mod:Destroy()
	error(string.format("{label}_LEN_MISMATCH: got %d expected {expected_len}", #assembled))
end
local gotHash = fnv1a32(assembled)
if gotHash ~= {expected_hash} then
	mod:Destroy()
	error(string.format("{label}_HASH_MISMATCH: got 0x%08X expected 0x{expected_hash:08X}", gotHash))
end

local runMod = mod:Clone()
runMod.Name = "_AuditExec_{short_id}_" .. tostring(math.floor(os.clock() * 1000))
runMod.Parent = ServerStorage
mod:Destroy()

local okExec, result = pcall(require, runMod)
runMod:Destroy()

-- Extra sweep: ensure zero temporary staging/exec ModuleScripts remain
for _, ch in ipairs(ServerStorage:GetChildren()) do
	if ch.Name == STAGE_NAME or string.find(ch.Name, "_AuditExec_{short_id}_", 1, true) then
		ch:Destroy()
	end
end

if not okExec then
	error("{label}_EXEC_FAILED: " .. tostring(result))
end
return tostring(result)
'''


def build_chunks_for(src_filename: str, prefix: str, short_id: str, max_slice_bytes: int) -> list[pathlib.Path]:
    src_path = AUDIT_DIR / src_filename
    raw = src_path.read_text(encoding="utf-8")
    norm = raw.replace("\r\n", "\n")
    norm_bytes = norm.encode("utf-8")
    expected_len = len(norm_bytes)
    expected_hash = fnv1a_32(norm_bytes)

    open_d, close_d = pick_delimiter(norm)
    slices = slice_by_lines(norm, max_slice_bytes)
    total = len(slices)

    # Dry-run reassembly check
    reassembled = "".join(s for _, s in slices)
    assert reassembled == norm, f"Dry-run reassembly mismatch for {src_filename}"
    assert fnv1a_32(reassembled.encode("utf-8")) == expected_hash

    # Clean any stale chunks for this prefix
    for old in AUDIT_DIR.glob(f"{prefix}_p*.luau"):
        old.unlink()

    stage_name = f"_AuditStage_{short_id}"
    label = prefix.upper()
    out_paths: list[pathlib.Path] = []

    for idx, (offset, sl) in enumerate(slices, 1):
        is_first = idx == 1
        is_last = idx == total
        out_path = AUDIT_DIR / f"{prefix}_p{idx}.luau"

        header = (
            f"--!strict\n"
            f"-- tools/prepublish_audit/{out_path.name} (Chunk {idx}/{total} of {src_filename}, stateless Edit-mode safe)\n"
            f"-- Stages slice [{offset}..{offset + len(sl.encode('utf-8'))}] into ServerStorage.{stage_name}"
            + (" and executes+cleans up.\n\n" if is_last else ".\n\n")
        )
        body = header + STAGE_HELPER.format(stage_name=stage_name)
        body += f"\nlocal mod = getOrCreateStage({'true' if is_first else 'false'})\n"
        body += f"local written = writeSlice(mod, {offset}, {open_d}\n{sl}{close_d})\n"

        if is_last:
            body += FINAL_EXEC.format(
                expected_len=expected_len,
                expected_hash=expected_hash,
                label=label,
                short_id=short_id,
            )
        else:
            body += f'return string.format("{label}_P{idx}_STAGED: %d/{expected_len} bytes -> run {prefix}_p{idx + 1}.luau next", written)\n'

        out_path.write_text(body, encoding="utf-8", newline="\n")
        out_size = out_path.stat().st_size
        assert out_size < 32 * 1024, f"{out_path.name} is {out_size} bytes (>= 32 KB)!"
        print(f"BUILT {out_path.name}: {out_size} bytes (slice={len(sl.encode('utf-8'))}B, offset={offset})")
        out_paths.append(out_path)

    print(f"DRY_RUN_PASS {src_filename}: {total} chunks, {expected_len} bytes, FNV1a=0x{expected_hash:08X}")
    return out_paths


def main() -> None:
    # fix_01 (99.4 KB) -> 4 chunks (~26 KB each, all < 32 KB)
    build_chunks_for("fix_01_houses_and_yards.luau", "fix_01", "01", max_slice_bytes=26500)
    # fix_03 (~90 KB) -> 4 chunks (~25 KB each, all strictly < 30 KB)
    build_chunks_for("fix_03_lively_interiors.luau", "fix_03", "03", max_slice_bytes=26500)


if __name__ == "__main__":
    main()
