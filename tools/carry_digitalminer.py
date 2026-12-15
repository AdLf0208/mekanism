#!/usr/bin/env python3
"""Carry the Digital Miner's art from the jar.

Carried byte for byte from `Mekanism-1.21.1-10.7.19.85.jar` (JSON re-serialised
compactly): the miner's own three textures, its block and item models. The
blockstate is **authored**: the jar's machine has `facing` x `active`, while
this port's barrel template has `facing` x `open`, so it gets the same twelve
variants the other machines' blockstates have, over the idle model only (the
`active` model/textures are not carried — the machines' recorded deviation).
The remaining model textures (`ports`, `ports_led`, `leds`) are already
carried by earlier slices and referenced by their existing ids.

MIT: the jar's own bytes, with the licence notices the package already ships.

Usage:
  python3 tools/carry_digitalminer.py [--jar PATH] [--check]
"""
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
ASSETS = ROOT / "assets" / "mekanism"

TEXTURES = [
    "textures/block/models/digital_miner.png",
    "textures/block/models/digital_miner_elements1.png",
    "textures/block/models/digital_miner_elements2.png",
]
MODELS = [
    "models/block/digital_miner.json",
    "models/item/digital_miner.json",
]


def compact(value) -> str:
    return json.dumps(value, separators=(",", ":"), sort_keys=True) + "\n"


def blockstate() -> str:
    """The barrel template's facing x open variants, as the other machines use."""
    variants = {}
    for facing, rot in [
        ("north", None),
        ("south", 180),
        ("east", 90),
        ("west", -90),
        ("up", None),
        ("down", None),
    ]:
        for open_state in ("false", "true"):
            model = {"model": "mekanism:block/digital_miner"}
            if facing == "up":
                model["x"] = -90
            elif facing == "down":
                model["x"] = 90
            elif rot is not None:
                model["y"] = rot
            variants[f"facing={facing},open={open_state}"] = model
    return json.dumps({"variants": variants}, indent=2, sort_keys=True) + "\n"


def carried(jar: zipfile.ZipFile) -> dict[Path, bytes]:
    out = {}
    for name in TEXTURES + MODELS:
        raw = jar.read(f"assets/mekanism/{name}")
        data = compact(json.loads(raw)).encode() if name.endswith(".json") else raw
        out[ASSETS / name] = data
    out[ASSETS / "blockstates" / "digital_miner.json"] = blockstate().encode()
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--jar", type=Path, default=DEFAULT_JAR)
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    with zipfile.ZipFile(args.jar) as jar:
        files = carried(jar)
    bad = []
    for path, data in sorted(files.items()):
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                bad.append(str(path.relative_to(ROOT)))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
    if args.check:
        if bad:
            raise SystemExit(f"stale carried files: {bad}")
        print(f"{len(files)} carried files match the jar")
    else:
        print(f"carried {len(files)} files")


if __name__ == "__main__":
    main()
