#!/usr/bin/env python3
"""Carry the advanced/elite/ultimate factory tiers' content, reproducibly.

Fifteen blocks: the five kinds slice 7 registered at the basic tier
(smelting, enriching, crushing, injecting, purifying) at the jar's three
higher `FactoryTier`s. Per block, five files in the port's established shapes:

- `data/mekanism/horizon/block/<id>.json` — the basic factory's barrel
  declaration, byte for byte;
- `assets/mekanism/blockstates/<id>.json` — the basic kind's blockstate with
  the model name pointed at this tier's block model (the port's
  `facing` x `open` shape, upstream's `facing` x `active` being the recorded
  deviation of every machine here);
- `assets/mekanism/models/block/<id>.json` — the basic kind's block model
  (the jar's per-tier composite differs only in its front-LED colour, which
  the port's simplified machine model does not draw at any tier);
- `assets/mekanism/models/item/<id>.json` — the block model as its item;
- `data/mekanism/loot_table/blocks/<id>.json` — the basic kind's self-drop
  table with this block's name.

The lang names are the jar's own (`block.mekanism.<id>` in its
`assets/mekanism/lang/en_us.json`); the container and description lines
follow the basic factories' sentences at this tier's process count, buffer
and tank. The fifteen ids join `minecraft:mineable/pickaxe` after the basic
purifying factory, as every declared block here must.

No recipes ship for the higher tiers: the jar's `factory/<tier>/<kind>`
crating recipes (`ACA`/`IPI`/`ACA` over the tier's alloy and circuit tags,
the previous tier's factory in the centre) need the alloy and circuit tiers
this port does not register — slice 21's recorded reason for the higher
energy-cube and cable tiers, copied here. The blocks are give-placed.

Usage:
  python3 tools/carry_factories.py [--jar PATH] [--check]

`--check` re-derives every file and fails when the committed bytes differ.
"""
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"

# (tier id segment, processes, processes word) for the jar's higher tiers.
TIERS = [("advanced", 5, "five"), ("elite", 7, "seven"), ("ultimate", 9, "nine")]
KINDS = ["smelting", "enriching", "crushing", "injecting", "purifying"]
VERBS = {
    "smelting": "smelts",
    "enriching": "enriches",
    "crushing": "crushes",
    "injecting": "injects",
    "purifying": "purifies",
}
# The slice-7 buffer rule's per-process FE, from each base machine's storage
# half (10,000 / 80,000 / 40,000) — the numbers `runtime::factory_capacity`
# derives beside this script.
PER_PROCESS = {"injecting": 80_000, "purifying": 40_000}
ITEM_PER_PROCESS = 10_000
TANK_PER_PROCESS = 210


def dumps(value) -> bytes:
    return (json.dumps(value, indent=2, ensure_ascii=False) + "\n").encode()


def description(kind: str, processes: int, word: str) -> str:
    buffer = PER_PROCESS.get(kind, ITEM_PER_PROCESS) * processes
    if kind == "injecting":
        return (
            f"A factory that {VERBS[kind]} {word} operations at once: a "
            f"{buffer:,} FE buffer and one shared "
            f"{TANK_PER_PROCESS * processes:,}-unit tank of the gas its recipes take."
        )
    if kind == "purifying":
        return (
            f"A factory that {VERBS[kind]} {word} operations at once: a "
            f"{buffer:,} FE buffer and one shared "
            f"{TANK_PER_PROCESS * processes:,}-unit oxygen tank."
        )
    return (
        f"A factory that {VERBS[kind]} {word} operations at once: one input "
        f"and one output slot per process over one {buffer:,} FE buffer."
    )


def derive(jar: zipfile.ZipFile) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    jar_lang = json.loads(jar.read("assets/mekanism/lang/en_us.json"))
    lang_path = ROOT / "assets/mekanism/lang/en_us.json"
    lang = json.loads(lang_path.read_text())
    additions: dict[str, list[tuple[str, str]]] = {}
    for tier, processes, word in TIERS:
        for kind in KINDS:
            block_id = f"{tier}_{kind}_factory"
            basic_id = f"basic_{kind}_factory"
            name = jar_lang[f"block.mekanism.{block_id}"]
            declaration = (ROOT / f"data/mekanism/horizon/block/{basic_id}.json").read_bytes()
            out[f"data/mekanism/horizon/block/{block_id}.json"] = declaration
            blockstate = json.loads(
                (ROOT / f"assets/mekanism/blockstates/{basic_id}.json").read_text()
            )
            for variant in blockstate["variants"].values():
                variant["model"] = variant["model"].replace(basic_id, block_id)
            out[f"assets/mekanism/blockstates/{block_id}.json"] = dumps(blockstate)
            out[f"assets/mekanism/models/block/{block_id}.json"] = (
                ROOT / f"assets/mekanism/models/block/{basic_id}.json"
            ).read_bytes()
            out[f"assets/mekanism/models/item/{block_id}.json"] = dumps(
                {"parent": f"mekanism:block/{block_id}"}
            )
            loot = (ROOT / f"data/mekanism/loot_table/blocks/{basic_id}.json").read_text()
            out[f"data/mekanism/loot_table/blocks/{block_id}.json"] = loot.replace(
                basic_id, block_id
            ).encode()
            additions.setdefault(f"block.mekanism.{basic_id}", []).append(
                (f"block.mekanism.{block_id}", name)
            )
            additions.setdefault(f"container.mekanism.{basic_id}", []).append(
                (f"container.mekanism.{block_id}", name)
            )
            additions.setdefault(f"description.mekanism.{basic_id}", []).append(
                (f"description.mekanism.{block_id}", description(kind, processes, word))
            )
    merged: dict[str, str] = {}
    for key, value in lang.items():
        merged[key] = value
        for new_key, new_value in additions.get(key, []):
            merged[new_key] = new_value
    out["assets/mekanism/lang/en_us.json"] = dumps(merged)
    tag_path = ROOT / "data/minecraft/tags/block/mineable/pickaxe.json"
    tag = json.loads(tag_path.read_text())
    values: list[str] = []
    for value in tag["values"]:
        values.append(value)
        if value == "mekanism:basic_purifying_factory":
            for tier, _, _ in TIERS:
                for kind in KINDS:
                    block = f"mekanism:{tier}_{kind}_factory"
                    if block not in values and block not in tag["values"]:
                        values.append(block)
    out["data/minecraft/tags/block/mineable/pickaxe.json"] = dumps({"values": values})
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
        target = ROOT / name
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
