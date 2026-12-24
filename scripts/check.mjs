#!/usr/bin/env node
// The one gate: `npm run check`. Nothing is done, committed or released until it passes.
//
//   1. Repo rules (seconds): exact pins everywhere, working doc links, no secrets, games
//      stay offline unless the owner approved otherwise, and every project has the shape
//      the launcher and the tools expect (stack/02-launcher-contract.md).
//   2. Every Godot project (launcher, games/*, templates/*): import, then its tests/.
//
//   node scripts/check.mjs            everything
//   node scripts/check.mjs --rules    1 only
//
// On Linux (WSL or CI) the Godot step uses the pinned Linux engine
// (node scripts/setup-linux.mjs); on Windows, the pinned Windows one (tools\setup.ps1).

import { execFile, execFileSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const problems = [];
let checks = 0;
const ok = (cond, problem) => {
  checks++;
  if (!cond) problems.push(problem);
};
const read = (p) => readFileSync(join(ROOT, p), "utf8");
const list = (dir) => (existsSync(join(ROOT, dir)) ? readdirSync(join(ROOT, dir)) : []);
const tracked = execFileSync("git", ["ls-files", "-co", "--exclude-standard"], { cwd: ROOT, encoding: "utf8" })
  .split("\n")
  .filter((f) => f && existsSync(join(ROOT, f)));
const textFile = (f) => /\.(md|gd|json|js|mjs|ps1|cmd|cfg|godot|tscn|tres|svg|py|txt|yml|import)$/.test(f) || /(^|\/)\.[a-z]+rc$/.test(f);
const SEMVER = /^\d+\.\d+\.\d+$/;

// --- 1a. Pins: every dependency names one exact version (stack/01-tech-stack.md) ----------

const pins = JSON.parse(read("tools/versions.json"));
const pkg = JSON.parse(read("package.json"));
const deps = { ...pkg.dependencies, ...pkg.devDependencies };
const exact = /^\d+\.\d+\.\d+(-[\w.]+)?$/;
const lock = JSON.parse(read("package-lock.json"));
for (const [dep, v] of Object.entries(deps)) {
  ok(exact.test(v), `package.json: ${dep} is "${v}", not an exact version`);
  ok(lock.packages[`node_modules/${dep}`]?.version === v, `package-lock.json: ${dep} isn't locked at ${v} (run npm install)`);
}
ok(pkg.engines?.node === pins.node, `package.json engines.node must be ${pins.node} (tools/versions.json)`);
ok(read(".nvmrc").trim() === pins.node, `.nvmrc must say ${pins.node}`);
ok(read(".npmrc").includes("save-exact=true"), ".npmrc must keep save-exact=true");
for (const line of read("requirements.txt").split("\n").map((l) => l.trim()).filter((l) => l && !l.startsWith("#"))) {
  ok(/^[A-Za-z0-9_.-]+==\d+(\.\d+)*$/.test(line), `requirements.txt: "${line}" must be name==exact.version`);
}
for (const [tool, hashKey, len] of [["godot", "win64_sha512", 128], ["godot", "linux_sha512", 128], ["godot", "templates_sha512", 128], ["blender", "sha256", 64], ["innosetup", "sha256", 64]]) {
  ok(new RegExp(`^[0-9a-f]{${len}}$`).test(pins[tool]?.[hashKey] ?? ""), `tools/versions.json: ${tool}.${hashKey} must be a ${len}-character checksum`);
}
ok(pins.godot.url.endsWith(`/${pins.godot.version}`), "tools/versions.json: godot url must name its version");
ok(exact.test(pins.blender.version) && pins.blender.url.includes(pins.blender.version), "tools/versions.json: blender url must name its version");
ok(exact.test(pins.innosetup.version) && pins.innosetup.url.includes(pins.innosetup.version), "tools/versions.json: innosetup url must name its version");
for (const wf of list(".github/workflows")) {
  const text = read(`.github/workflows/${wf}`);
  for (const [, action] of text.matchAll(/uses:\s*([^\s#]+)/g)) {
    if (action.startsWith("./")) continue;
    ok(/@(v\d+\.\d+\.\d+|[0-9a-f]{40})$/.test(action), `.github/workflows/${wf}: "${action}" must name an exact release (vX.Y.Z)`);
  }
  for (const [, v] of text.matchAll(/node-version:\s*"?([^"\s]+)/g)) ok(v === pins.node, `.github/workflows/${wf}: node-version ${v} must be ${pins.node}`);
  ok(!/npx\s+(--yes\s+)?[a-z@][\w./-]*@(latest|\^|~)/.test(text), `.github/workflows/${wf}: npx must run a pinned version, not @latest`);
}

// --- 1b. Doc links resolve -----------------------------------------------------------------

for (const doc of tracked.filter((f) => f.endsWith(".md"))) {
  for (const [, target] of read(doc).matchAll(/\]\(([^)#\s]+)(?:#[^)]*)?\)/g)) {
    if (/^[a-z]+:/.test(target)) continue;
    ok(existsSync(join(ROOT, dirname(doc), decodeURIComponent(target))), `${doc}: broken link -> ${target}`);
  }
}

// --- 1c. No secrets in the repo (stack/08-git-and-commits.md) ------------------------------

const SECRET = /\b(ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|gho_[A-Za-z0-9]{30,}|cfat_[A-Za-z0-9_-]{20,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{40,}|hf_[A-Za-z0-9]{30,}|AKIA[0-9A-Z]{16})\b|-----BEGIN [A-Z ]*PRIVATE KEY-----/;
for (const f of tracked.filter(textFile)) {
  if (statSync(join(ROOT, f)).size > 2_000_000) continue;
  ok(!SECRET.test(read(f)), `${f}: looks like it contains a secret key; remove it and rotate the key`);
}
ok(!tracked.some((f) => /(^|\/)(\.env(\..+)?|api[-_]keys[^/]*|export_credentials\.cfg|.*\.pfx|.*\.p12)$/.test(f)), "a secrets file (.env, api keys, export credentials, a signing certificate) is tracked by git");

// --- 1d. Offline by default (stack/11-player-trust.md) --------------------------------------
// A game reaches the network or runs other programs only with the owner's approval,
// recorded in its game.json as "permissions": {"network": "<why, who approved, when>"}.

const NETWORK = /\b(HTTPRequest|HTTPClient|WebSocketPeer|WebSocketMultiplayerPeer|StreamPeerTCP|StreamPeerTLS|TCPServer|UDPServer|PacketPeerUDP|ENetMultiplayerPeer|ENetConnection|WebRTC\w*|MultiplayerAPI|JavaScriptBridge|JavaScriptObject)\b/;
const PROCESSES = /\bOS\.(shell_open|shell_show_in_file_manager|execute|execute_with_pipe|create_process|create_instance|kill)\b/;
const permissionsOf = (p) => {
  try { return JSON.parse(read(`${p}/game.json`)).permissions ?? {}; } catch { return {}; }
};
for (const f of tracked.filter((f) => /^(games|templates|launcher)\/.*\.(gd|tscn)$/.test(f))) {
  const project = f.startsWith("launcher/") ? "launcher" : f.split("/").slice(0, 2).join("/");
  const granted = f.startsWith("launcher/") ? { processes: "the launcher starts games", network: "the store: games and updates from this repo's releases; asked for by the owner 2026-12-24" } : permissionsOf(project);
  const text = read(f);
  const net = text.match(NETWORK);
  ok(!net || granted.network, `${f}: uses ${net?.[0]}; games are offline unless the owner approves "permissions.network" in game.json (stack/11-player-trust.md)`);
  const proc = text.match(PROCESSES);
  ok(!proc || granted.processes, `${f}: uses ${proc?.[0]}; only the launcher runs other programs unless the owner approves "permissions.processes"`);
}

// --- 1e. Every project has the shape the launcher and the tools expect ----------------------

const [major, minor] = pins.godot.version.split(".");
const isTemplateOrLauncher = (p) => p === "launcher" || p.startsWith("templates/");
const projects = ["launcher", ...list("games").map((g) => `games/${g}`), ...list("templates").map((t) => `templates/${t}`)].filter((p) => statSync(join(ROOT, p)).isDirectory());
for (const p of projects) {
  const has = (f) => existsSync(join(ROOT, p, f));
  ok(has("project.godot"), `${p}: no project.godot`);
  if (!has("project.godot")) continue;
  const project = read(`${p}/project.godot`);
  const setting = (key) => project.match(new RegExp(`^${key}="([^"]*)"`, "m"))?.[1];
  // 2D games use Compatibility; a game whose game.json says "graphics": "3d" may use
  // Forward+, the default for 3D since 2026-12-01 (stack/05-performance.md, stack/13-3d-games.md).
  let is3d = false;
  try { is3d = JSON.parse(read(`${p}/game.json`)).graphics === "3d"; } catch {}
  ok(project.includes('rendering_method="gl_compatibility"') || (is3d && !isTemplateOrLauncher(p) && project.includes('rendering_method="forward_plus"')), `${p}/project.godot: a 2D game must use the Compatibility renderer; only a game.json "graphics": "3d" game may use Forward+ (stack/05-performance.md)`);
  ok(project.includes(`config/features=PackedStringArray("${major}.${minor}"`), `${p}/project.godot: features must say Godot ${major}.${minor} (tools/versions.json)`);
  ok(has("tests/run_tests.tscn") && has("tests/run_tests.gd"), `${p}: needs tests/run_tests.tscn and tests/run_tests.gd`);
  ok(list(`${p}/tests`).some((f) => /^test_.*\.gd$/.test(f)), `${p}: needs at least one tests/test_*.gd`);
  const presets = has("export_presets.cfg") ? read(`${p}/export_presets.cfg`) : "";
  ok(/name="Windows Desktop"/.test(presets) && /binary_format\/embed_pck=true/.test(presets), `${p}/export_presets.cfg: needs the "Windows Desktop" preset with embed_pck=true (one .exe per game)`);
  ok(/exclude_filter="[^"]*tests\/\*/.test(presets), `${p}/export_presets.cfg: must exclude tests/* from the release`);
  ok(setting("config/custom_user_dir_name")?.startsWith("BinaryBlender/") && project.includes("config/use_custom_user_dir=true"), `${p}/project.godot: saves must live under %APPDATA%\\BinaryBlender\\ (config/custom_user_dir_name="BinaryBlender/<Name>")`);
  if (p === "launcher") {
    const version = setting("config/version") ?? "";
    ok(SEMVER.test(version), "launcher/project.godot: config/version must be MAJOR.MINOR.PATCH");
    for (const key of ["file_version", "product_version"]) ok(presets.includes(`application/${key}="${version}"`), `launcher/export_presets.cfg: application/${key} must be "${version}" (project.godot)`);
    ok(has("CHANGELOG.md") && read("launcher/CHANGELOG.md").includes(`\n## ${version}\n`), `launcher/CHANGELOG.md: needs a "## ${version}" entry`);
    continue;
  }

  // Games and templates: the manifest, versions that agree, docs and a changelog.
  const isTemplate = p.startsWith("templates/");
  ok(has("game.json"), `${p}: needs game.json`);
  if (!has("game.json")) continue;
  let game = {};
  try { game = JSON.parse(read(`${p}/game.json`)); } catch (e) { ok(false, `${p}/game.json: not valid JSON (${e.message})`); continue; }
  for (const key of ["id", "title", "tagline", "description", "developer", "version", "cover", "exe", "accent"]) ok(typeof game[key] === "string", `${p}/game.json: needs "${key}" (a string)`);
  for (const key of ["id", "title", "version", "exe"]) ok(game[key] !== "", `${p}/game.json: "${key}" can't be empty`);
  if (!isTemplate) {
    ok(game.id === p.split("/")[1], `${p}/game.json: id must be "${p.split("/")[1]}" (its folder name)`);
    ok(/^[a-z0-9]+(-[a-z0-9]+)*$/.test(game.id ?? ""), `${p}/game.json: id must be lowercase words joined by dashes`);
    ok(/^[A-Za-z0-9]+\.exe$/.test(game.exe ?? ""), `${p}/game.json: exe must be like "RustBelt.exe"`);
    ok(/^#[0-9a-fA-F]{6}$/.test(game.accent ?? ""), `${p}/game.json: accent must be a #rrggbb colour`);
    ok(SEMVER.test(game.version ?? ""), `${p}/game.json: version must be MAJOR.MINOR.PATCH`);
    for (const f of tracked.filter((f) => f.startsWith(`${p}/`) && textFile(f))) {
      ok(!/__(ID|TITLE|TAGLINE|EXE_NAME)__/.test(read(f)), `${f}: still has a template placeholder (__ID__, __TITLE__...)`);
    }
    ok(setting("config/custom_user_dir_name") === `BinaryBlender/${(game.exe ?? "").replace(/\.exe$/, "")}`, `${p}/project.godot: custom_user_dir_name must be "BinaryBlender/${(game.exe ?? "").replace(/\.exe$/, "")}" (matches game.json exe)`);
  }
  ok(game.cover === "" || has(game.cover), `${p}/game.json: cover "${game.cover}" doesn't exist`);
  ok(setting("config/version") === game.version, `${p}/project.godot: config/version must equal game.json version ${game.version}`);
  for (const key of ["file_version", "product_version"]) {
    ok(presets.includes(`application/${key}="${game.version}"`), `${p}/export_presets.cfg: application/${key} must be "${game.version}" (game.json version)`);
  }
  for (const doc of ["design.md", "architecture.md"]) ok(has(`docs/${doc}`), `${p}: needs docs/${doc}`);
  ok(has("CHANGELOG.md") && read(`${p}/CHANGELOG.md`).includes(`\n## ${game.version}\n`), `${p}/CHANGELOG.md: needs a "## ${game.version}" entry for the current version`);
  for (const f of tracked.filter((f) => f.startsWith(`${p}/art/`) && f.endsWith(".png.import"))) {
    ok(read(f).includes("compress/mode=1"), `${f}: art imports as lossy WebP (compress/mode=1) unless stack/04 says otherwise`);
  }
}

// --- 1f. The store's catalog: every installed Arcade reads this file (stack/02) ---------------

const RELEASES = "https://github.com/Binary-Blender/game-studio/releases/download/";
let catalog = {};
try { catalog = JSON.parse(read("catalog.json")); } catch (e) { ok(false, `catalog.json: not valid JSON (${e.message})`); }
ok(catalog.format === 1 && Array.isArray(catalog.games), 'catalog.json: needs "format": 1 and a "games" list');
const entries = [...(catalog.arcade ? [{ id: "arcade", ...catalog.arcade }] : []), ...(catalog.games ?? [])];
ok(new Set(entries.map((e) => e.id)).size === entries.length, "catalog.json: an id is listed twice");
for (const e of entries) {
  ok(SEMVER.test(e.version ?? ""), `catalog.json: ${e.id} needs a MAJOR.MINOR.PATCH version`);
  ok(e.url?.startsWith(`${RELEASES}${e.id}/v${e.version}/`), `catalog.json: ${e.id} must download from this repo's ${e.id}/v${e.version} release`);
  ok(/^[0-9a-f]{64}$/.test(e.sha256 ?? "") && Number.isInteger(e.size) && e.size > 0, `catalog.json: ${e.id} needs its size and sha256`);
}

if (problems.length) {
  console.error(problems.join("\n"));
  console.error(`\n${problems.length} problem(s) in ${checks} checks.`);
  process.exit(1);
}
console.log(`Repo rules: ${checks} checks passed.`);
if (process.argv.includes("--rules")) process.exit(0);

// --- 2. Godot: import every project, then run its tests ---------------------------------------

const engine = join(ROOT, "tools", ".engine", pins.godot.version);
const godot = process.platform === "win32" ? join(engine, `Godot_v${pins.godot.version}_win64_console.exe`) : join(engine, `Godot_v${pins.godot.version}_linux.x86_64`);
if (!existsSync(godot)) {
  console.error(`No pinned Godot at ${relative(ROOT, godot)}. Install it: ${process.platform === "win32" ? "tools\\setup.ps1" : "node scripts/setup-linux.mjs"}`);
  process.exit(1);
}
const BAD = /SCRIPT ERROR|Parse Error|Failed to load script/;
const failed = [];
const run = (args, timeout = 0) => new Promise((done) => {
  execFile(godot, ["--headless", ...args], { encoding: "utf8", maxBuffer: 256 * 1024 * 1024, timeout }, (error, stdout, stderr) => done({ ok: !error, why: error?.code ?? error?.signal, out: stdout + stderr }));
});
async function checkProject(p) {
  const dir = join(ROOT, p);
  const imp = await run(["--path", dir, "--import"]);
  if (BAD.test(imp.out)) {
    failed.push(`${p} (import)`);
    return imp.out.split("\n").filter((l) => BAD.test(l) || /at: /.test(l)).slice(0, 30);
  }
  // The runner has its own 15-minute watchdog; this one is a backstop.
  const tests = await run(["--path", dir, "res://tests/run_tests.tscn"], 30 * 60 * 1000);
  // No result line means the tests never finished: Godot crashed, was killed or is missing.
  if (!/^\d+ checks, /m.test(tests.out)) {
    failed.push(`${p} (tests didn't finish: ${tests.why ?? "no result"})`);
  } else if (!tests.ok || BAD.test(tests.out)) failed.push(`${p} (tests)`);
  return tests.out.split("\n").filter((l) => /\.gd: |checks, |FAIL|SCRIPT ERROR|NOTE/.test(l));
}
// Three at a time: projects share nothing (each has its own folder and user data), and
// this leaves a laptop, or CI's four cores, some room.
const waiting = [...projects];
await Promise.all([1, 2, 3].map(async () => {
  while (waiting.length) {
    const p = waiting.shift();
    const lines = await checkProject(p);
    console.log([`== ${p}`, ...lines].join("\n"));
  }
}));
if (failed.length) {
  console.error(`\nFAILED: ${failed.join(", ")}`);
  process.exit(1);
}
console.log(`\nAll ${projects.length} Godot projects OK.`);
