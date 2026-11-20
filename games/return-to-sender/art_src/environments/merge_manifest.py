"""Fold builds/manifest_parts/*.json into art/environments/manifest.json.
Entries already in the manifest stay unless a fresh render replaces them;
entries whose PNG no longer exists are dropped."""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAME = HERE.parent.parent
REPO = GAME.parent.parent
art = GAME / "art" / "environments"
path = art / "manifest.json"
manifest = json.loads(path.read_text()) if path.exists() else {}
for part in sorted((REPO / "builds" / "manifest_parts").glob("*.json")):
    manifest.update(json.loads(part.read_text()))
manifest = {k: v for k, v in sorted(manifest.items()) if (art / Path(v["file"]).name).exists()}
path.write_text(json.dumps(manifest, indent=1) + "\n")
print(f"{len(manifest)} entries -> {path}")
