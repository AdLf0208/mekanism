#!/usr/bin/env python3
"""Carry the speed/energy upgrade items' art from the jar, reproducibly.

An upgrade item is one item texture and one item model, both the jar's own
bytes:

- `assets/mekanism/textures/item/upgrade_<kind>.png`;
- `assets/mekanism/models/item/upgrade_<kind>.json` (the jar's
  `minecraft:item/generated` model, which names the texture above).

The item declarations (`data/mekanism/horizon/item/upgrade_<kind>.json`) are
authored, not carried: the jar's upgrade is a plain `ItemUpgrade` on the same
`minecraft:gunpowder` template the port uses for every item it registers.

The licence is MIT, read from the jar's `META-INF/neoforge.mods.toml`, so the
bytes travel unchanged in the package.

Usage:
  python3 tools/carry_upgrades.py [--jar PATH] [--check]

`--check` re-derives every file and fails when the committed bytes differ.
"""
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
ASSETS = ROOT / "assets" / "mekanism"

# The two upgrade kinds this slice registers (`mekanism:upgrade_speed`,
# `mekanism:upgrade_energy`): the jar's other four upgrade items (filter,
# chemical, muffling, anchor, stone generator) change no behaviour this port
# has, so they are not carried.
KINDS = ["speed", "energy"]


def compact(value) -> str:
    return json.dumps(value, separators=(",", ":"), sort_keys=True) + "\n"


def derive(jar: zipfile.ZipFile) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for kind in KINDS:
        out[f"textures/item/upgrade_{kind}.png"] = jar.read(
            f"assets/mekanism/textures/item/upgrade_{kind}.png"
        )
        model = f"models/item/upgrade_{kind}.json"
        out[model] = compact(json.loads(jar.read(f"assets/mekanism/{model}"))).encode()
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jar", type=Path, default=DEFAULT_JAR)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    with zipfile.ZipFile(args.jar) as jar:
        files = derive(jar)
    stale = []
    for name, data in sorted(files.items()):
        target = ASSETS / name
        if args.check:
            if not target.exists() or target.read_bytes() != data:
                stale.append(name)
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    if args.check:
        if stale:
            print(f"{len(stale)} carried file(s) differ from the jar: {', '.join(stale)}")
            return 1
        print(f"{len(files)} carried files match the jar")
        return 0
    print(f"carried {len(files)} files from {args.jar.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
