#!/usr/bin/env python3
"""Carry the Metallurgic Infuser's and the alloys' art from the jar, reproducibly.

The carried files are the jar's own bytes:

- the three alloy items' models and textures (plus the atomic alloy's
  animation `.mcmeta`);
- the infuser's block model (its element shapes over `block/cube_all`, the
  jar's model compacted like every other carried model here), its item model
  (which parents the block model), its two block textures and the
  `steel_casing` texture its particle face names.

The block and item declarations, the blockstate (the barrel template's
`facing` x `open` over the one model — upstream's own blockstate is `facing`
only, over the same model), the loot table, the crafting recipe, the lang
lines and the creative-tab entries are authored in the port, not carried: the
tier numbers and template choice are this port's, as they are for every block
here (see `notes.md` slice 24).

The licence is MIT, read from the jar's `META-INF/neoforge.mods.toml`, so the
bytes travel unchanged in the package.

Usage:
  python3 tools/carry_infuser.py [--jar PATH] [--check]

`--check` re-derives every file and fails when the committed bytes differ.
"""
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
ASSETS = ROOT / "assets" / "mekanism"

# The alloy tiers this slice registers (`mekanism:alloy_<tier>`): the jar's
# three alloy items. There is no basic alloy item — `mekanism:alloys/basic`
# is the tag holding redstone itself.
ALLOYS = ["infused", "reinforced", "atomic"]

# The infuser's art: its block and item models, the two textures its elements
# face and the casing texture its particle face names.
BLOCK_FILES = [
    "models/block/metallurgic_infuser.json",
    "models/item/metallurgic_infuser.json",
    "textures/block/models/metallurgic_infuser.png",
    "textures/block/models/metallurgic_infuser_elements.png",
    "textures/block/steel_casing.png",
]


def compact(value) -> str:
    return json.dumps(value, separators=(",", ":"), sort_keys=True) + "\n"


def derive(jar: zipfile.ZipFile) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for tier in ALLOYS:
        out[f"textures/item/alloy_{tier}.png"] = jar.read(
            f"assets/mekanism/textures/item/alloy_{tier}.png"
        )
        model = f"models/item/alloy_{tier}.json"
        out[model] = compact(json.loads(jar.read(f"assets/mekanism/{model}"))).encode()
    out["textures/item/alloy_atomic.png.mcmeta"] = jar.read(
        "assets/mekanism/textures/item/alloy_atomic.png.mcmeta"
    )
    for name in BLOCK_FILES:
        if name.endswith(".json"):
            out[name] = compact(json.loads(jar.read(f"assets/mekanism/{name}"))).encode()
        else:
            out[name] = jar.read(f"assets/mekanism/{name}")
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
