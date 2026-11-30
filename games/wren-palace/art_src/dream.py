"""Makes candidate scene plates with the studio's Flux endpoint (docs/art.md).

    python3 art_src/dream.py [count] [id ...]

Reads the admin key from the DREAM_KEY environment variable (never printed or saved).
Writes builds/art/wren-palace/<id>_<n>.png and skips candidates that already exist, so
re-running only fills gaps. Asking for more candidates (count 5) adds new ones.
"""
import base64, json, os, pathlib, sys, time, urllib.error, urllib.request

URL = "https://algorithmic-arts-community.chrisbender999.workers.dev/api/dream"
HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parents[2] / "builds" / "art" / "wren-palace"


def dream(prompt, size, out):
    key = os.environ["DREAM_KEY"].strip()
    for _ in range(8):
        req = urllib.request.Request(URL, data=json.dumps({"prompt": prompt, "size": size}).encode(),
            headers={"Content-Type": "application/json", "X-Dream-Key": key, "User-Agent": "studio-art-build"}, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=240) as r:
                d = json.load(r)
            out.write_bytes(base64.b64decode(d["b64_json"]))
            return True
        except urllib.error.HTTPError as e:
            body = json.loads(e.read() or b"{}")
            print("  http", e.code, {k: v for k, v in body.items() if k != "b64_json"}, flush=True)
            time.sleep(15 if body.get("waking") else 5)
        except Exception as e:  # timeouts, resets
            print("  error", type(e).__name__, flush=True)
            time.sleep(10)
    return False


def main():
    args = sys.argv[1:]
    count = int(args.pop(0)) if args and args[0].isdigit() else 3
    spec = json.loads((HERE / "scenes.json").read_text())
    ids = args or list(spec["scenes"])
    OUT.mkdir(parents=True, exist_ok=True)
    for sid in ids:
        scene = spec["scenes"][sid]
        prompt = scene["prompt"] + ", " + spec["style"]
        for n in range(1, count + 1):
            out = OUT / f"{sid}_{n}.png"
            if out.exists():
                continue
            ok = dream(prompt, scene["size"], out)
            print(sid, n, "ok" if ok else "FAILED", flush=True)


if __name__ == "__main__":
    main()
