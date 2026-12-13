#!/usr/bin/env python3
"""Generate the universal-cable tier recipes (slice 28) from the jar, with a census.

The jar carries:

- `recipe/transmitter/universal_cable/<tier>.json` for tier in
  advanced/elite/ultimate: a shaped `PPP/PAP/PPP` over eight of the previous
  tier's cable around the tier alloy tag, result count 8, typed
  `minecraft:crafting_shaped`;
- `recipe/energy_cube/<tier>.json` for the same three tiers: a shaped
  `AEA/IPI/AEA` over the tier alloy tag, `mekanism:energy_tablet`, a tier
  ingot/gem tag and the previous tier's cube, typed `mekanism:mek_data`.

A row is carried only when its result and every resolved ingredient id are
registered in this port (a `data/mekanism/horizon/{block,item}/<id>.json`
declaration, or a vanilla `minecraft:` id). A tag resolves through
`TAG_MEMBERS` below to the one member this game has; a row naming anything
unregistered is left out and printed as blocked with its reason, the
slice-24/25/26 ledger precedent. The three cable tiers have every ingredient
registered (the previous-tier cables since slice 21, the alloys since slice
24). The three cube tiers blocked on `mekanism:energy_tablet` until slice 29
registered it; all six rows carry now.

The basic rows of both families are not scanned: this port ships its own
stand-in recipes for them (slice 1), and neither names a tier upgrade.

Emitted recipes are 26.3 `minecraft:crafting_shaped` with bare item ids, the
port's established shape for its shaped recipes.

Usage:
  python3 tools/gen_cabletiers.py [--jar PATH] [--check] [--rows]

`--check` re-derives every file and fails when the committed bytes differ or
a carried file is missing. `--rows` prints the census as JSON.
"""
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
RECIPE_ROOT = ROOT / "data" / "mekanism" / "recipe"
JAR_PREFIX = "data/mekanism/recipe/"

# The item tags the scanned jar recipes use, each resolving to the one member
# this game has, through the jar's own tag chain
# (`mekanism:alloys/<tier>` -> `#c:alloys/<advanced|elite|ultimate>` -> the
# alloy item; `c:ingots/osmium` -> this port's osmium ingot, declared since
# slice 12; gold and diamond are vanilla). The cube rows carry these so their
# only blocking reason is the unregistered energy tablet.
TAG_MEMBERS: dict[str, list[str]] = {
    "mekanism:alloys/infused": ["mekanism:alloy_infused"],
    "mekanism:alloys/reinforced": ["mekanism:alloy_reinforced"],
    "mekanism:alloys/atomic": ["mekanism:alloy_atomic"],
    "c:ingots/osmium": ["mekanism:ingot_osmium"],
    "c:ingots/gold": ["minecraft:gold_ingot"],
    "c:gems/diamond": ["minecraft:diamond"],
}

TIERS = ("advanced", "elite", "ultimate")


def registered_ids() -> set[str]:
    """The mekanism ids this port declares (blocks and plain items alike)."""
    ids: set[str] = set()
    for folder in ("block", "item"):
        decls = ROOT / "data" / "mekanism" / "horizon" / folder
        ids.update(f"mekanism:{p.stem}" for p in decls.glob("*.json"))
    return ids


def is_registered(item: str, registered: set[str]) -> bool:
    return item.startswith("minecraft:") or item in registered


def resolve(ingredient: dict, registered: set[str]) -> tuple[str | None, str | None]:
    """One jar ingredient -> (the bare id to write, None) or (None, the blocking reason)."""
    if "item" in ingredient:
        item = ingredient["item"]
        if not is_registered(item, registered):
            return None, f"ingredient {item} is not registered in this port"
        return item, None
    tag = ingredient.get("tag", "")
    members = TAG_MEMBERS.get(tag)
    if members is None:
        return None, f"tag {tag} has no registered member in this port"
    if len(members) != 1:
        return None, f"tag {tag} resolves to {len(members)} members, not one bare id"
    if not is_registered(members[0], registered):
        return None, f"tag {tag} member {members[0]} is not registered in this port"
    return members[0], None


def census(jar: Path) -> tuple[dict[str, bytes], list[dict]]:
    """The carried files by port-relative path, and one census row per jar row."""
    registered = registered_ids()
    files: dict[str, bytes] = {}
    rows: list[dict] = []
    wanted = {
        f"{JAR_PREFIX}transmitter/universal_cable/{tier}.json" for tier in TIERS
    } | {f"{JAR_PREFIX}energy_cube/{tier}.json" for tier in TIERS}
    with zipfile.ZipFile(jar) as archive:
        names = sorted(
            n for n in archive.namelist()
            if n.endswith(".json") and n in wanted
        )
        for name in names:
            data = json.loads(archive.read(name))
            result = data["result"]["id"]
            row: dict = {"jar": name, "result": result}
            reasons: list[str] = []
            if not is_registered(result, registered):
                reasons.append(f"result {result} is not registered in this port")
            key: dict[str, str] = {}
            for char, ingredient in sorted(data["key"].items()):
                item, reason = resolve(ingredient, registered)
                if reason is not None:
                    reasons.append(f"{char}: {reason}")
                else:
                    assert item is not None
                    key[char] = item
            if reasons:
                row["blocked"] = "; ".join(reasons)
                rows.append(row)
                continue
            emitted = {
                "type": "minecraft:crafting_shaped",
                "category": data.get("category", "misc"),
                "key": key,
                "pattern": data["pattern"],
                "result": {"count": int(data["result"].get("count", 1)), "id": result},
            }
            rel = name[len(JAR_PREFIX):]
            files[rel] = (json.dumps(emitted, indent=2, sort_keys=True) + "\n").encode()
            row["carried"] = rel
            row["key"] = key
            row["pattern"] = data["pattern"]
            rows.append(row)
    return files, rows


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jar", type=Path, default=DEFAULT_JAR)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--rows", action="store_true")
    args = parser.parse_args()
    files, rows = census(args.jar)
    carried = [r for r in rows if "carried" in r]
    blocked = [r for r in rows if "blocked" in r]
    if args.rows:
        print(json.dumps(rows, indent=1, sort_keys=True))
        return 0
    if args.check:
        stale = [
            rel for rel, data in sorted(files.items())
            if not (RECIPE_ROOT / rel).exists() or (RECIPE_ROOT / rel).read_bytes() != data
        ]
        if stale:
            print(
                f"{len(stale)} cable-tier recipe file(s) differ from the jar or are missing: "
                + ", ".join(stale)
            )
            return 1
        print(
            f"{len(files)} cable-tier recipe files match the jar "
            f"({len(carried)} carried of {len(rows)} jar rows, {len(blocked)} blocked)"
        )
        for row in blocked:
            print(f"  blocked {row['jar']}: {row['blocked']}")
        return 0
    for rel, data in sorted(files.items()):
        target = RECIPE_ROOT / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    print(f"carried {len(files)} cable-tier recipes from {args.jar.name} ({len(rows)} jar rows scanned)")
    for row in rows:
        if "carried" in row:
            print(f"  carried {row['jar']} -> {row['carried']}")
        else:
            print(f"  blocked {row['jar']}: {row['blocked']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
