#!/usr/bin/env node
// Makes a versioned release of one game, or of Arcade (stack/10-release.md), from WSL:
//
//   npm run release -- games/<id>              build, package, tag (locally)
//   npm run release -- games/<id> --install    ...and install it into Arcade on this PC
//   npm run release -- games/<id> --install-only
//       install the build already released for this version (when the install step
//       was refused, e.g. the game was running); refuses unless builds/<id> is that
//       version, built from the commit its tag points at
//
// It refuses unless: the working tree is clean, HEAD is what's on origin/main, the
// version in game.json has a CHANGELOG entry, no tag exists for it yet, and the full
// `npm run check` passes. Then it exports with the pinned Windows Godot
// (tools\export.ps1), runs the exported exe headless for 300 frames (no errors
// allowed), writes build-info.json beside the exe, zips the build into
// builds/releases/<id>-<version>-win64.zip with a .sha256, and tags <id>/v<version>.
// Pushing the tag is a separate, deliberate step: git push origin <id>/v<version>.
//
//   npm run release -- launcher
//       the same for Arcade, packaged as builds/releases/ArcadeSetup-<version>.exe
//
// Nothing here leaves this PC. Putting a release in Arcade's store, for everyone, is
// scripts/publish.mjs.

import { execFileSync, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const args = process.argv.slice(2);
const project = args.find((a) => !a.startsWith("--"))?.replace(/\\/g, "/").replace(/\/$/, "");
const install = args.includes("--install");
const installOnly = args.includes("--install-only");
const stop = (why) => {
  console.error(`Not releasing: ${why}`);
  process.exit(1);
};
const git = (...a) => execFileSync("git", a, { cwd: ROOT, encoding: "utf8" }).trim();
const winPath = (p) => execFileSync("wslpath", ["-w", p], { encoding: "utf8" }).trim();

const isArcade = project === "launcher";
if (!isArcade && !/^games\/[a-z0-9-]+$/.test(project ?? "")) stop("say what: npm run release -- games/<id> [--install], or npm run release -- launcher");
if (isArcade && (install || installOnly)) stop("Arcade installs with its own installer: release it, then run builds/releases/ArcadeSetup-<version>.exe");
if (process.platform === "win32") stop("run it from WSL (it uses git, python3 and wslpath)");
const dir = join(ROOT, project);
if (!isArcade && !existsSync(join(dir, "game.json"))) stop(`${project}/game.json doesn't exist`);
const game = isArcade
  ? { id: "arcade", title: "Arcade", exe: "Arcade.exe", version: readFileSync(join(dir, "project.godot"), "utf8").match(/^config\/version="([^"]+)"/m)[1] }
  : JSON.parse(readFileSync(join(dir, "game.json"), "utf8"));
const { id, version, title } = game;
const tag = `${id}/v${version}`;

if (installOnly) {
  const out = join(ROOT, "builds", id);
  const infoPath = join(out, "build-info.json");
  if (!existsSync(infoPath)) stop(`builds/${id} has no build-info.json; release it first`);
  const info = JSON.parse(readFileSync(infoPath, "utf8"));
  if (!git("tag", "--list", tag)) stop(`tag ${tag} doesn't exist; release it first`);
  const tagged = git("rev-parse", `${tag}^{commit}`);
  if (info.version !== version || info.commit !== tagged) stop(`builds/${id} is ${info.version} from ${String(info.commit).slice(0, 7)}, not ${tag} (${tagged.slice(0, 7)})`);
  installInto(game, out);
  process.exit(0);
}

// --- Preflight --------------------------------------------------------------------------------
if (git("status", "--porcelain")) stop("the working tree has changes; commit or stash them first");
git("fetch", "--quiet", "origin", "main");
if (git("rev-parse", "HEAD") !== git("rev-parse", "origin/main")) stop("HEAD isn't origin/main; push (or pull) first so the release matches what's shared");
if (!readFileSync(join(dir, "CHANGELOG.md"), "utf8").includes(`\n## ${version}\n`)) stop(`${project}/CHANGELOG.md has no "## ${version}" entry`);
if (git("tag", "--list", tag)) stop(`tag ${tag} already exists; bump the version in game.json (stack/10-release.md)`);
if (git("ls-remote", "--tags", "origin", `refs/tags/${tag}`)) stop(`tag ${tag} already exists on origin`);
const commit = git("rev-parse", "HEAD");

console.log(`Releasing ${title} ${version} (${commit.slice(0, 7)})\n`);
const check = spawnSync(process.execPath, [join(ROOT, "scripts", "check.mjs")], { cwd: ROOT, stdio: "inherit" });
if (check.status !== 0) stop("npm run check failed");

// --- Build -------------------------------------------------------------------------------------
const exported = spawnSync("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", winPath(join(ROOT, "tools", "export.ps1")), winPath(dir)], { stdio: "inherit" });
const out = join(ROOT, "builds", id);
if (exported.status !== 0 || !existsSync(join(out, game.exe))) stop("the export failed (tools\\export.ps1)");

// Smoke test the exported exe itself: a file left out of the export (a data JSON the
// include_filter missed) only fails here, never in the source tests.
const smoke = spawnSync(join(out, game.exe), ["--headless", "--quit-after", "300"], { encoding: "utf8", timeout: 5 * 60 * 1000 });
const smokeOut = (smoke.stdout ?? "") + (smoke.stderr ?? "");
if (smoke.status !== 0 || /SCRIPT ERROR|Parse Error|Failed to load|Cannot open file|ERROR:/.test(smokeOut)) {
  console.error(smokeOut.slice(-3000));
  stop("the exported exe logged errors in a 300-frame headless run");
}
console.log("Exported exe ran 300 frames headless with no errors.");

const pins = JSON.parse(readFileSync(join(ROOT, "tools", "versions.json"), "utf8"));
const info = { id, title, version, commit, godot: pins.godot.version, built_at: new Date().toISOString() };
writeFileSync(join(out, "build-info.json"), JSON.stringify(info, null, 2) + "\n");

// --- Package -----------------------------------------------------------------------------------
const releases = join(ROOT, "builds", "releases");
mkdirSync(releases, { recursive: true });
const pack = isArcade ? `ArcadeSetup-${version}.exe` : `${id}-${version}-win64.zip`;
const zip = join(releases, pack);
rmSync(zip, { force: true });
const zipper = `import os, sys, zipfile
src, dst, top = sys.argv[1], sys.argv[2], sys.argv[3]
with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as z:
    for name in sorted(os.listdir(src)):
        z.write(os.path.join(src, name), f"{top}/{name}")`;
if (isArcade) {
  const built = spawnSync("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", winPath(join(ROOT, "tools", "installer.ps1"))], { stdio: "inherit" });
  if (built.status !== 0 || !existsSync(zip)) stop("building the installer failed (tools\\installer.ps1)");
} else execFileSync("python3", ["-I", "-c", zipper, out, zip, id], { stdio: "inherit" });
const sha = createHash("sha256").update(readFileSync(zip)).digest("hex");
writeFileSync(`${zip}.sha256`, `${sha}  ${pack}\n`);

// --- Tag (locally) and install -----------------------------------------------------------------
git("tag", "-a", tag, "-m", `${title} ${version}`);
if (install) installInto(game, out);

console.log(`\nReleased ${title} ${version}`);
console.log(`  ${zip.replace(ROOT + "/", "")}  (sha256 ${sha.slice(0, 16)}...)`);
console.log(`  tag ${tag} (local). Share it with: git push origin ${tag}`);


// Installs the build into Arcade's library on this PC, then proves it: every file in the
// install folder must match the build byte for byte. A running copy of the game locks
// its exe, and once let a half-finished install (old exe, no game.json) report success.
function installInto(game, out) {
  const running = spawnSync("powershell.exe", ["-NoProfile", "-Command", `Get-Process -Name '${game.exe.replace(/\.exe$/, "")}' -ErrorAction SilentlyContinue | Measure-Object | ForEach-Object Count`], { encoding: "utf8" });
  if (parseInt((running.stdout || "0").trim(), 10) > 0) stop(`${game.exe} is running; close it (and anything playing it) and install it with: npm run release -- games/${game.id} --install-only. The release is packaged and tagged.`);
  const local = execFileSync("powershell.exe", ["-NoProfile", "-Command", "$env:LOCALAPPDATA"], { encoding: "utf8" }).trim();
  const dest = execFileSync("wslpath", ["-u", `${local}\\BinaryBlender\\Library\\${game.id}`], { encoding: "utf8" }).trim();
  rmSync(dest, { recursive: true, force: true });
  mkdirSync(dest, { recursive: true });
  for (const name of readdirSync(out)) copyFileSync(join(out, name), join(dest, name));
  for (const name of readdirSync(out)) {
    const same = existsSync(join(dest, name)) && createHash("sha256").update(readFileSync(join(dest, name))).digest("hex") === createHash("sha256").update(readFileSync(join(out, name))).digest("hex");
    if (!same) stop(`installing failed: ${name} in ${dest} doesn't match the build (is the game still running?)`);
  }
  console.log(`Installed to ${dest} (${readdirSync(out).length} files, checked)`);
}
