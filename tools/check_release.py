#!/usr/bin/env python3
"""La Cue — release integrity check.

Checks that the build announced in https://lacue.app/version.json is the very same file
everywhere it can be downloaded, and (once updates are signed) that the signature is valid.

    python3 tools/check_release.py            # exit 0 = all good, 1 = problem
"""
import hashlib, json, sys, urllib.request, base64, pathlib

SITE = "https://lacue.app"
GH_LATEST = "https://github.com/marcolastella/la-cue/releases/latest/download/LaCue.dmg"
PUBKEY_FILE = pathlib.Path(__file__).parent / "signing" / "public_key.txt"

def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "LaCue-integrity-check"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()

def sha(b): return hashlib.sha256(b).hexdigest()

problems, lines = [], []
v = json.loads(get(SITE + "/version.json"))
build, want, size = v["build"], v["sha256"].lower(), v.get("size")
lines.append(f"version.json → build {build}, sha256 {want[:16]}…, size {size}")

for label, url in [("lacue.app DMG (updater)", v["url"]), ("GitHub latest (download button)", GH_LATEST)]:
    try:
        b = get(url)
        h = sha(b)
        ok = h == want and (size is None or len(b) == size)
        lines.append(f"{'OK ' if ok else 'BAD'} {label}: {h[:16]}… {len(b)} bytes")
        if not ok: problems.append(f"{label} does not match version.json")
    except Exception as e:
        problems.append(f"{label}: {e}")

if PUBKEY_FILE.exists():
    try:
        from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey
        key = Ed25519PublicKey.from_public_bytes(base64.b64decode(PUBKEY_FILE.read_text().strip()))
        sig = v.get("signature")
        if not sig:
            lines.append("--  version.json has no signature yet (fine until the first signed build; signed La Cue builds ignore unsigned updates)")
        else:
            key.verify(base64.b64decode(sig), f"LaCue|{build}|{want}".encode())
            lines.append("OK  signature valid")
    except ImportError:
        lines.append("--  signature not checked (pip install cryptography)")
    except Exception as e:
        problems.append(f"signature INVALID: {e}")
else:
    lines.append("--  updates not signed yet (no tools/signing/public_key.txt)")

print("\n".join(lines))
if problems:
    print("\nPROBLEMS:\n- " + "\n- ".join(problems))
    sys.exit(1)
print("\nAll good.")
