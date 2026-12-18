#!/usr/bin/env node
// tools/beban/seed_manifest_from_rbxl.mjs
// Membaca file .rbxl (default: Loket-PPOB-Poles-20261218.rbxl) dan mengekspor
// manifest checksum FNV-1a 32-bit ke tools/beban/studio_synced_manifest.json
// sebagai baseline awal untuk generate_studio_sync.py.

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, "..", "..");

function fnv1a32(buf) {
	let h = 2166136261 >>> 0;
	for (let i = 0; i < buf.length; i++) {
		h ^= buf[i];
		h = Math.imul(h, 16777619) >>> 0;
	}
	return h >>> 0;
}

function lz4Decompress(src, outLen) {
	const out = Buffer.alloc(outLen);
	let i = 0;
	let o = 0;
	while (i < src.length) {
		const token = src[i++];
		let lit = token >> 4;
		if (lit === 15) {
			let b;
			do {
				b = src[i++];
				lit += b;
			} while (b === 255);
		}
		src.copy(out, o, i, i + lit);
		i += lit;
		o += lit;
		if (i >= src.length) break;
		const off = src[i] | (src[i + 1] << 8);
		i += 2;
		let match = (token & 0x0f) + 4;
		if (match === 19) {
			let b;
			do {
				b = src[i++];
				match += b;
			} while (b === 255);
		}
		for (let k = 0; k < match; k++) {
			out[o] = out[o - off];
			o++;
		}
	}
	return out;
}

function parseRbxlScripts(filePath) {
	const data = fs.readFileSync(filePath);
	if (data.subarray(0, 8).toString("latin1") !== "<roblox!") {
		throw new Error(`File bukan .rbxl biner valid: ${filePath}`);
	}
	let pos = 32;
	const classes = new Map();
	const props = new Map();
	const parents = new Map();

	while (pos < data.length) {
		const cname = data.subarray(pos, pos + 4).toString("latin1");
		const clen = data.readUInt32LE(pos + 4);
		const ulen = data.readUInt32LE(pos + 8);
		pos += 16;
		const raw = data.subarray(pos, pos + (clen || ulen));
		pos += clen || ulen;
		if (cname === "END\0") break;

		let chunk;
		if (clen === 0) {
			chunk = raw;
		} else if (raw[0] === 0x28 && raw[1] === 0xb5 && raw[2] === 0x2f && raw[3] === 0xfd) {
			chunk = zlib.zstdDecompressSync(raw);
		} else {
			chunk = lz4Decompress(raw, ulen);
		}

		if (cname === "INST") {
			const cid = chunk.readUInt32LE(0);
			const nlen = chunk.readUInt32LE(4);
			const cls = chunk.subarray(8, 8 + nlen).toString("utf8");
			let p = 8 + nlen + 1;
			const cnt = chunk.readUInt32LE(p);
			p += 4;
			const ids = [];
			let acc = 0;
			for (let i = 0; i < cnt; i++) {
				const u =
					((chunk[p + i] << 24) |
						(chunk[p + cnt + i] << 16) |
						(chunk[p + 2 * cnt + i] << 8) |
						chunk[p + 3 * cnt + i]) >>>
					0;
				acc += (u >>> 1) ^ -(u & 1);
				ids.push(acc);
			}
			classes.set(cid, { cls, ids });
		} else if (cname === "PROP") {
			const cid = chunk.readUInt32LE(0);
			const nlen = chunk.readUInt32LE(4);
			const pname = chunk.subarray(8, 8 + nlen).toString("utf8");
			let p = 8 + nlen;
			const ptype = chunk[p++];
			if (ptype === 1 && (pname === "Name" || pname === "Source")) {
				const { ids } = classes.get(cid);
				for (const iid of ids) {
					const slen = chunk.readUInt32LE(p);
					p += 4;
					const s = chunk.subarray(p, p + slen).toString("utf8");
					p += slen;
					if (!props.has(iid)) props.set(iid, {});
					props.get(iid)[pname] = s;
				}
			}
		} else if (cname === "PRNT") {
			let p = 1;
			const cnt = chunk.readUInt32LE(p);
			p += 4;
			const readRefs = (off) => {
				const res = [];
				let acc = 0;
				for (let i = 0; i < cnt; i++) {
					const u =
						((chunk[off + i] << 24) |
							(chunk[off + cnt + i] << 16) |
							(chunk[off + 2 * cnt + i] << 8) |
							chunk[off + 3 * cnt + i]) >>>
						0;
					acc += (u >>> 1) ^ -(u & 1);
					res.push(acc);
				}
				return res;
			};
			const ch = readRefs(p);
			const pr = readRefs(p + 4 * cnt);
			for (let i = 0; i < cnt; i++) parents.set(ch[i], pr[i]);
		}
	}

	const fullChain = (iid) => {
		const nodes = [];
		const seen = new Set();
		let cur = iid;
		while (cur >= 0 && !seen.has(cur)) {
			seen.add(cur);
			nodes.push({ id: cur, name: (props.get(cur) || {}).Name || `#${cur}` });
			cur = parents.has(cur) ? parents.get(cur) : -1;
		}
		return nodes.reverse();
	};

	const byRbxPath = new Map();
	for (const { cls, ids } of classes.values()) {
		if (cls === "Script" || cls === "LocalScript" || cls === "ModuleScript") {
			for (const iid of ids) {
				const chain = fullChain(iid);
				const rbxPath = chain.map((n) => n.name).join("/");
				const src = ((props.get(iid) || {}).Source || "").replace(/\r\n/g, "\n").replace(/\r/g, "\n");
				byRbxPath.set(rbxPath, { cls, src });
			}
		}
	}
	return byRbxPath;
}

function walkLuau(dir, out = []) {
	for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
		const full = path.join(dir, entry.name);
		if (entry.isDirectory()) walkLuau(full, out);
		else if (entry.isFile() && full.endsWith(".luau")) out.push(full);
	}
	return out;
}

function diskRelToRbxPath(relPosix) {
	const parts = relPosix.split("/");
	// relPosix starts with "src/shared/..." | "src/server/..." | "src/client/..."
	let root;
	if (parts[1] === "shared") root = ["ReplicatedStorage", "Shared"];
	else if (parts[1] === "server") root = ["ServerScriptService", "Server"];
	else if (parts[1] === "client") root = ["StarterPlayer", "StarterPlayerScripts", "Client"];
	else throw new Error(`Root tidak dikenal: ${relPosix}`);

	const rest = parts.slice(2);
	const fn = rest[rest.length - 1];
	if (fn === "init.client.luau" || fn === "init.server.luau" || fn === "init.luau") {
		rest.pop();
	} else {
		rest[rest.length - 1] = fn.replace(/(\.(client|server))?\.luau$/, "");
	}
	return root.concat(rest).join("/");
}

const inputRbxl = process.argv[2]
	? path.resolve(process.argv[2])
	: path.join(REPO_ROOT, "Loket-PPOB-Poles-20261218.rbxl");
const outJson = process.argv[3]
	? path.resolve(process.argv[3])
	: path.join(__dirname, "studio_synced_manifest.json");

const rbxlScripts = parseRbxlScripts(inputRbxl);
const diskFiles = walkLuau(path.join(REPO_ROOT, "src")).sort();
const modules = {};
let matched = 0;

for (const absFile of diskFiles) {
	const rel = path.relative(REPO_ROOT, absFile).split(path.sep).join("/");
	const rbxPath = diskRelToRbxPath(rel);
	const rec = rbxlScripts.get(rbxPath);
	if (!rec) continue;
	const buf = Buffer.from(rec.src, "utf8");
	modules[rel] = {
		rbxPath,
		className: rec.cls,
		bytes: buf.length,
		fnv32: fnv1a32(buf),
	};
	matched++;
}

const manifest = {
	seededFrom: path.basename(inputRbxl),
	seededAt: new Date().toISOString(),
	moduleCount: matched,
	modules,
};

fs.writeFileSync(outJson, JSON.stringify(manifest, null, 2) + "\n", "utf8");
console.log(`SEED_MANIFEST_OK: ${matched} modules seeded from ${path.basename(inputRbxl)} -> ${path.relative(REPO_ROOT, outJson)}`);
