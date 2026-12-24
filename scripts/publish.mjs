#!/usr/bin/env node
// Puts a release in Arcade's store, for everyone (stack/10-release.md), from WSL:
//
//   npm run store -- games/<id>       the version in game.json
//   npm run store -- launcher         Arcade itself
//       --dry-run                     check everything and show the catalog entry; send nothing
//       --package=<file>              the package, if it isn't in builds/releases
//
// PUBLIC and lasting: get the owner's yes first. It uploads the package that
// `npm run release` made to the tag's GitHub release, downloads it back without signing
// in, and only if that copy is right points catalog.json at it and pushes main.
//
// It signs in with the token git already uses for this repo and never prints it.

import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { basename, dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const REPO = "Binary-Blender/game-studio";
const API = `https://api.github.com/repos/${REPO}`;
const args = process.argv.slice(2);
const project = args.find((a) => !a.startsWith("--"))?.replace(/\\/g, "/").replace(/\/$/, "");
const dryRun = args.includes("--dry-run");
const stop = (why) => {
  console.error(`Not publishing: ${why}`);
  process.exit(1);
};
const git = (...a) => execFileSync("git", a, { cwd: ROOT, encoding: "utf8", stdio: ["pipe", "pipe", "ignore"] }).trim();
const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");

const isArcade = project === "launcher";
if (!isArcade && !/^games\/[a-z0-9-]+$/.test(project ?? "")) stop("say what: npm run store -- games/<id>, or npm run store -- launcher");

// --- What we're publishing, read from the tag rather than the working tree ----------------------
const here = isArcade ? {} : JSON.parse(readFileSync(join(ROOT, project, "game.json"), "utf8"));
const id = isArcade ? "arcade" : here.id;
const version = isArcade ? readFileSync(join(ROOT, "launcher/project.godot"), "utf8").match(/^config\/version="([^"]+)"/m)[1] : here.version;
const tag = `${id}/v${version}`;
if (!git("tag", "--list", tag)) stop(`there's no tag ${tag}; run npm run release first`);
const commit = git("rev-parse", `${tag}^{commit}`);
const shared = git("ls-remote", "--tags", "origin", `refs/tags/${tag}`).split(/\s/)[0];
if (shared !== git("rev-parse", tag)) {
  if (!dryRun) stop(`${tag} isn't on GitHub yet: git push origin ${tag}`);
  console.log(`(${tag} would need pushing first)`);
}

const pack = args.find((a) => a.startsWith("--package="))?.slice(10) ?? join(ROOT, "builds/releases", isArcade ? `ArcadeSetup-${version}.exe` : `${id}-${version}-win64.zip`);
if (!existsSync(pack)) stop(`${pack} doesn't exist`);
const bytes = readFileSync(pack);
const sha = sha256(bytes);
if (!existsSync(`${pack}.sha256`) || readFileSync(`${pack}.sha256`, "utf8").split(/\s/)[0] !== sha) stop(`${basename(pack)} doesn't match its .sha256`);

const entry = { version, url: `https://github.com/${REPO}/releases/download/${tag}/${basename(pack)}`, sha256: sha, size: bytes.length };
if (!isArcade) {
  const look = `import json, sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); top = sys.argv[2] + "/"
print(json.dumps({"names": z.namelist(), "unpacked": sum(i.file_size for i in z.infolist()), "info": json.loads(z.read(top + "build-info.json")), "game": json.loads(z.read(top + "game.json"))}))`;
  const inside = JSON.parse(execFileSync("python3", ["-I", "-c", look, pack, id], { encoding: "utf8" }));
  if (inside.info.commit !== commit || inside.info.version !== version) stop(`${basename(pack)} was built from ${inside.info.version} ${inside.info.commit.slice(0, 7)}, not ${tag} (${commit.slice(0, 7)})`);
  const game = inside.game;
  if (!inside.names.includes(`${id}/${game.exe}`)) stop(`${basename(pack)} has no ${game.exe}`);
  const { title, tagline, description, developer, exe, accent, shelf } = game;
  const cover = game.cover?.endsWith(".png") ? `https://raw.githubusercontent.com/${REPO}/${commit}/${project}/${game.cover}` : "";
  Object.assign(entry, { unpacked: inside.unpacked, id, title, tagline, description, developer, exe, accent, ...(shelf ? { shelf } : {}), cover_url: cover });
}
console.log(JSON.stringify(entry, null, 2));
if (dryRun) process.exit(0);

if (git("status", "--porcelain")) stop("the working tree has changes; commit or stash them first");
git("fetch", "--quiet", "origin", "main");
if (git("branch", "--show-current") !== "main" || git("rev-parse", "HEAD") !== git("rev-parse", "origin/main")) stop("be on main, level with origin/main: the catalog is committed there");

// --- Upload ------------------------------------------------------------------------------------
const credential = execFileSync("git", ["credential", "fill"], { cwd: ROOT, encoding: "utf8", input: "protocol=https\nhost=github.com\npath=" + REPO + ".git\n\n" });
const token = credential.match(/^password=(.+)$/m)?.[1];
if (!token) stop("git has no GitHub sign-in for this repo");
const call = async (url, options = {}) => {
  const res = await fetch(url, { ...options, headers: { Accept: "application/vnd.github+json", Authorization: `Bearer ${token}`, "User-Agent": "game-studio-publish", ...options.headers } });
  if (res.status === 404 && !options.method) return null;
  if (!res.ok) stop(`GitHub said ${res.status} to ${options.method ?? "GET"} ${new URL(url).pathname}: ${(await res.text()).slice(0, 300)}`);
  return res.json();
};
const log = git("show", `${tag}:${project}/CHANGELOG.md`);
const notes = log.split(`\n## ${version}\n`)[1]?.split("\n## ")[0].trim() ?? "";
let release = await call(`${API}/releases/tags/${encodeURIComponent(tag)}`);
release ??= await call(`${API}/releases`, {
  method: "POST",
  // "Latest" is always Arcade, so releases/latest is the page to send people to.
  body: JSON.stringify({ tag_name: tag, name: `${isArcade ? "Arcade" : here.title} ${version}`, body: notes, make_latest: isArcade ? "true" : "false" }),
});
const there = release.assets.find((a) => a.name === basename(pack));
if (there && there.size !== bytes.length) stop(`${tag} already has a different ${basename(pack)}; release a new version instead`);
if (!there) {
  console.log(`Uploading ${basename(pack)} (${(bytes.length / 1e6).toFixed(0)} MB)...`);
  const upload = () => call(`${release.upload_url.split("{")[0]}?name=${encodeURIComponent(basename(pack))}`, { method: "POST", body: bytes, headers: { "Content-Type": "application/octet-stream" } });
  // GitHub often drops the first try at a big file. fetch() throws for that; a refusal stops above.
  for (let left = 3; ; left--) {
    try {
      await upload();
      break;
    } catch (error) {
      if (left <= 1) stop(`the upload kept dropping (${error.cause?.code ?? error.message}); run this again`);
      console.log(`The upload dropped (${error.cause?.code ?? error.message}); trying again...`);
      await new Promise((done) => setTimeout(done, 10000));
    }
  }
}

// --- Fetch it back as a player would ------------------------------------------------------------
const back = await fetch(entry.url);
if (!back.ok || sha256(Buffer.from(await back.arrayBuffer())) !== sha) stop(`the copy at ${entry.url} isn't right (${back.status}); the catalog hasn't changed`);
if (entry.cover_url && !(await fetch(entry.cover_url)).ok) stop(`the cover isn't at ${entry.cover_url}; the catalog hasn't changed`);
console.log("Downloaded it back without signing in: it matches.");

// --- Tell every Arcade ---------------------------------------------------------------------------
const catalogPath = join(ROOT, "catalog.json");
const catalog = JSON.parse(readFileSync(catalogPath, "utf8"));
if (isArcade) catalog.arcade = entry;
else catalog.games = [...catalog.games.filter((g) => g.id !== id), entry].sort((a, b) => (a.id < b.id ? -1 : 1));
writeFileSync(catalogPath, JSON.stringify(catalog, null, 2) + "\n");
if (git("status", "--porcelain")) {
  git("add", "catalog.json");
  git("commit", "-q", "-m", `Store: ${isArcade ? "Arcade" : here.title} ${version}`);
  git("push", "-q", "origin", "main");
}
console.log(`Published ${tag}. Arcades will see it within the hour.`);
