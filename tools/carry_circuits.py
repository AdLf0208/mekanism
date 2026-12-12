#!/usr/bin/env python3
"""Carry the four control circuits' art from the jar, reproducibly.

The carried files are the jar's own bytes: each tier's `item/generated` model
and texture (`mekanism:<tier>_control_circuit` for basic, advanced, elite and
ultimate).

The item declarations, the lang lines, the creative-tab entries and the
`c:circuits/<tier>` item tags are authored in the port, not carried: the
template choice is this port's (see `notes.md` slice 25).

The licence is MIT, read from the jar's `META-INF/neoforge.mods.toml`, so the
bytes travel unchanged in the package.

Usage:
  python3 tools/carry_circuits.py [--jar PATH] [--check]

`--check` re-derives every file and fails when the committed bytes differ.
"""
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
ASSETS = ROOT / "assets" / "mekanism"

# The circuit tiers this slice registers (`mekanism:<tier>_control_circuit`).
CIRCUITS = ["basic", "advanced", "elite", "ultimate"]


def compact(value) -> str:
    return json.dumps(value, separators=(",", ":"), sort_keys=True) + "\n"


def derive(jar: zipfile.ZipFile) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for tier in CIRCUITS:
        out[f"textures/item/{tier}_control_circuit.png"] = jar.read(
            f"assets/mekanism/textures/item/{tier}_control_circuit.png"
        )
        model = f"models/item/{tier}_control_circuit.json"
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
