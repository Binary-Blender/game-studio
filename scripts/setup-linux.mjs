#!/usr/bin/env node
// The Linux twin of tools\setup.ps1, for WSL and GitHub Actions: installs the pinned
// Godot into tools/.engine/<version>/, checking the download against
// tools/versions.json. Needs python3 (for unzipping). `npm run check` uses it.
//
//   node scripts/setup-linux.mjs

import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { chmodSync, createReadStream, createWriteStream, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";
import { fileURLToPath } from "node:url";

// Unzips with Python's standard library: present on the CI runner and in WSL alike.
// members: only these entries, flattened into dir (null = everything, paths kept).
function unzip(zip, dir, members = null) {
  const code = `import sys, zipfile, os
z = zipfile.ZipFile(sys.argv[1]); d = sys.argv[2]; want = sys.argv[3:]
if not want:
    z.extractall(d)
for name in want:
    with z.open(name) as src, open(os.path.join(d, os.path.basename(name)), "wb") as dst:
        dst.write(src.read())`;
  execFileSync("python3", ["-c", code, zip, dir, ...(members ?? [])], { stdio: "inherit" });
}

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const { godot } = JSON.parse(readFileSync(join(ROOT, "tools", "versions.json"), "utf8"));
const engine = join(ROOT, "tools", ".engine", godot.version);
const bin = join(engine, `Godot_v${godot.version}_linux.x86_64`);

async function pinned(name, sha512) {
  const file = join(tmpdir(), name);
  if (!existsSync(file)) {
    const res = await fetch(`${godot.url}/${name}`);
    if (!res.ok) throw new Error(`${name}: download failed (${res.status})`);
    await pipeline(Readable.fromWeb(res.body), createWriteStream(file));
  }
  const hash = createHash("sha512");
  await pipeline(createReadStream(file), hash);
  const actual = hash.digest("hex");
  if (actual !== sha512) {
    rmSync(file);
    throw new Error(`${name}: checksum mismatch (expected ${sha512}, got ${actual}); not installing it`);
  }
  return file;
}

mkdirSync(engine, { recursive: true });
if (existsSync(bin)) {
  console.log(`Godot ${godot.version} already installed.`);
} else {
  console.log(`Downloading Godot ${godot.version} for Linux...`);
  const zip = await pinned(godot.linux_zip, godot.linux_sha512);
  unzip(zip, engine);
  chmodSync(bin, 0o755);
  rmSync(zip);
}
// An empty "._sc_" file next to the binary switches Godot to self-contained mode.
writeFileSync(join(engine, "._sc_"), "");

console.log(`Ready: ${bin}`);
