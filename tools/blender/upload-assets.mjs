// Uploads one game's committed Blender models (assets/<game>/<name>.fbx) and textures (<name>.png)
// with the Roblox Open Cloud Assets API, then writes tools/blender/<game>/uploaded.json.
// <game> is night (Hundred Demon Night), spire (Neon Spire), garden (Egg Garden) or stations
// (Animal Stations).
//
//   ROBLOX_API_KEY=... ROBLOX_CREATOR_USER_ID=... node tools/blender/upload-assets.mjs <game> [name ...]
//
// Run by .github/workflows/upload-assets.yml (environment `assets`). Never run with a key on a
// developer machine: credentials live only in the GitHub environment (CLAUDE.md rule 6).
// FBX uploads as assetType "Model" (a package of MeshParts, loaded in game with
// InsertService:LoadAsset); PNG uploads as "Decal". The decal's image id (what TextureID needs) is
// read from the decal's content via the Asset Delivery API when the key allows it
// (legacy-asset:manage); otherwise it stays null and the game resolves it from the decal at runtime.
// A second texture for an uploaded model is a file beside it named <asset>_<coat>.jpg (Animal Stations' coats,
// tools/blender/stations/coats.py): it uploads as a Decal of its own, under that name.

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const GAMES = {
	night: { label: "Hundred Demon Night", prefix: "HDN", untextured: ["slash_arc", "demon_wing", "blade_inferno", "blade_lightning", "blade_void", "blade_galaxy", "blade_gold", "blade_shadow"] },
	spire: { label: "Neon Spire", prefix: "NSP", untextured: [] },
	garden: { label: "Egg Garden", prefix: "EGG", untextured: ["egg_shell_fragment"] },
	stations: { label: "Animal Stations", prefix: "AST", untextured: [] },
};
const game = process.argv[2];
if (!GAMES[game]) {
	console.error(`usage: node tools/blender/upload-assets.mjs <${Object.keys(GAMES).join("|")}> [name ...]`);
	process.exit(1);
}
const { label, prefix } = GAMES[game];
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const MANIFEST = path.join(ROOT, `tools/blender/${game}/manifest.json`);
const OUT = path.join(ROOT, `tools/blender/${game}/uploaded.json`);
const FILES = path.join(ROOT, `assets/${game}`);
const API = "https://apis.roblox.com";
// Tinted by code (Color must show), so they stay untextured.
const UNTEXTURED = new Set(GAMES[game].untextured);

const key = process.env.ROBLOX_API_KEY;
const userId = process.env.ROBLOX_CREATOR_USER_ID;
if (!key || !userId) {
	console.error("ROBLOX_API_KEY and ROBLOX_CREATOR_USER_ID must be set");
	process.exit(1);
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function call(url, init = {}, tries = 5) {
	for (let attempt = 1; ; attempt++) {
		const res = await fetch(url, { ...init, headers: { "x-api-key": key, ...(init.headers ?? {}) } });
		if (res.ok) return res;
		const body = await res.text();
		// 429 and 5xx are worth retrying; anything else is a real error.
		if (attempt < tries && (res.status === 429 || res.status >= 500)) {
			await sleep(2000 * attempt);
			continue;
		}
		throw new Error(`${init.method ?? "GET"} ${url} -> ${res.status} ${body.slice(0, 300)}`);
	}
}

async function create(assetType, file, contentType, displayName, description) {
	const form = new FormData();
	form.append(
		"request",
		JSON.stringify({ assetType, displayName, description, creationContext: { creator: { userId: String(userId) } } }),
	);
	form.append("fileContent", new Blob([fs.readFileSync(file)], { type: contentType }), path.basename(file));
	const op = await (await call(`${API}/assets/v1/assets`, { method: "POST", body: form })).json();
	const opPath = op.path ?? `operations/${op.operationId}`;
	for (let i = 0; i < 60; i++) {
		const state = await (await call(`${API}/assets/v1/${opPath}`)).json();
		if (state.done) {
			if (state.error || !state.response?.assetId) throw new Error(`${displayName}: ${JSON.stringify(state.error ?? state)}`);
			return Number(state.response.assetId);
		}
		await sleep(Math.min(1000 * 2 ** Math.min(i, 3), 8000));
	}
	throw new Error(`${displayName}: operation ${opPath} not done after polling`);
}

// The decal's content is a small model whose Texture points at the image asset.
// The decal's XML is served only once Roblox has processed it; a short poll, because from CI it
// usually is not ready in time, and the game resolves the decal's image at runtime anyway.
let unresolved = 0; // after three decals in a row, later ones are not asked: a big batch would run out of time
async function imageOf(decalId) {
	if (unresolved >= 3) return null;
	let lastError = "no id in the decal";
	for (let attempt = 0; attempt < 3; attempt++) {
		try {
			const { location } = await (await call(`${API}/asset-delivery-api/v1/assetId/${decalId}`)).json();
			const text = Buffer.from(await (await fetch(location)).arrayBuffer()).toString("latin1");
			const ids = [...text.matchAll(/(?:id=|rbxassetid:\/\/)(\d+)/g)].map((m) => Number(m[1])).filter((id) => id !== decalId);
			if (ids[0]) {
				unresolved = 0;
				return ids[0];
			}
		} catch (err) {
			lastError = err.message;
		}
		await new Promise((r) => setTimeout(r, 5000));
	}
	unresolved += 1;
	console.warn(`  image id for decal ${decalId} not resolved (${lastError}); fill it by hand (Studio: game:GetObjects("rbxassetid://${decalId}")[1].Texture)`);
	return null;
}

const manifest = JSON.parse(fs.readFileSync(MANIFEST, "utf8"));
const wanted = process.argv.slice(3).flatMap((a) => a.split(",")).map((s) => s.trim()).filter(Boolean);
// UI icons: decal-only PNGs in assets/<game>/icons/, named like the GardenIcons keys.
const ICONS = path.join(FILES, "icons");
const icons = fs.existsSync(ICONS) ? fs.readdirSync(ICONS).filter((f) => /^(garden_icon|ui)_.*[.]png$/.test(f)).map((f) => f.slice(0, -4)) : [];
const COAT_FILE = /^(.+)_(rainbow|ember|frost|storm|obsidian|verdant|gilded|spectral|galaxy|prismatic)[.]jpg$/;
const coats = fs.readdirSync(FILES).filter((f) => manifest[COAT_FILE.exec(f)?.[1]]);
const extras = [
	...icons.map((n) => [n, `${n}.png`, ICONS, "UI icon (tools/icons)"]),
	...coats.map((f) => [f.slice(0, -4), f, FILES, "painted coat of a model (tools/blender)"]),
];
for (const name of wanted) if (!manifest[name] && !extras.some(([n]) => n === name)) throw new Error(`unknown asset ${name}`);
const uploaded = fs.existsSync(OUT) ? JSON.parse(fs.readFileSync(OUT, "utf8")) : {};
const failed = [];

for (const name of Object.keys(manifest)) {
	if (wanted.length && !wanted.includes(name)) continue;
	const description = `${label}: ${name} (custom Blender model, tools/blender/${game})`;
	try {
		console.log(`${name}: uploading model`);
		const model = await create("Model", path.join(FILES, `${name}.fbx`), "model/fbx", `${prefix} ${name}`, description);
		let decal = null;
		let texture = null;
		if (!UNTEXTURED.has(name)) {
			console.log(`${name}: uploading texture`);
			decal = await create("Decal", path.join(FILES, `${name}.png`), "image/png", `${prefix} ${name} texture`, description);
			texture = await imageOf(decal);
		}
		uploaded[name] = { model, decal, texture };
		fs.writeFileSync(OUT, JSON.stringify(uploaded, null, 2) + "\n"); // keep progress if a later asset fails
	} catch (err) {
		console.error(`${name}: FAILED ${err.message}`);
		failed.push(name);
	}
}

for (const [name, file, folder, what] of extras) {
	if (wanted.length && !wanted.includes(name)) continue;
	try {
		console.log(`${name}: uploading image`);
		const type = file.endsWith(".jpg") ? "image/jpeg" : "image/png";
		const decal = await create("Decal", path.join(folder, file), type, `${prefix} ${name}`, `${label}: ${what}`);
		uploaded[name] = { model: null, decal, texture: await imageOf(decal) };
		fs.writeFileSync(OUT, JSON.stringify(uploaded, null, 2) + "\n");
	} catch (err) {
		console.error(`${name}: FAILED ${err.message}`);
		failed.push(name);
	}
}

console.log("\nasset                     model            decal            texture");
for (const [name, u] of Object.entries(uploaded)) {
	console.log(`${name.padEnd(25)} ${String(u.model).padEnd(16)} ${String(u.decal).padEnd(16)} ${u.texture}`);
}
if (failed.length) {
	console.error(`\nFailed: ${failed.join(", ")}`);
	process.exit(1);
}
