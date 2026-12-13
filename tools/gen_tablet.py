#!/usr/bin/env python3
"""Generate the Energy Tablet's own crafting recipe (slice 29) from the jar.

The jar carries one row, `recipe/energy_tablet.json`: pattern `RIR/AIA/RIR`
over the infused-alloy tag (`A`), a gold ingot tag (`I`) and a redstone dust
tag (`R`), typed `minecraft:crafting_shaped`, result one
`mekanism:energy_tablet`.

A tag resolves through `TAG_MEMBERS` below to the one member this game has
(the jar's own chain: `mekanism:alloys/infused` -> `#c:alloys/advanced` ->
`mekanism:alloy_infused`; `c:ingots/gold` -> vanilla gold; `c:dusts/redstone`
-> vanilla redstone). The row is carried only when its result and every
resolved ingredient are registered in this port (a
`data/mekanism/horizon/{block,item}/<id>.json` declaration, or a vanilla id);
otherwise it is printed as blocked with its reason, the slice-28 precedent.

Emitted recipes are 26.3 `minecraft:crafting_shaped` with bare item ids, the
port's established shape for its shaped recipes.

Usage:
  python3 tools/gen_tablet.py [--jar PATH] [--check] [--rows]
"""
import argparse
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
RECIPE_ROOT = ROOT / "data" / "mekanism" / "recipe"
JAR_NAME = "data/mekanism/recipe/energy_tablet.json"

TAG_MEMBERS: dict[str, list[str]] = {
    "mekanism:alloys/infused": ["mekanism:alloy_infused"],
    "c:ingots/gold": ["minecraft:gold_ingot"],
    "c:dusts/redstone": ["minecraft:redstone"],
}


def registered_ids() -> set[str]:
    ids: set[str] = set()
    for folder in ("block", "item"):
        decls = ROOT / "data" / "mekanism" / "horizon" / folder
        ids.update(f"mekanism:{p.stem}" for p in decls.glob("*.json"))
    return ids


def is_registered(item: str, registered: set[str]) -> bool:
    return item.startswith("minecraft:") or item in registered


def census(jar: Path) -> tuple[dict[str, bytes], list[dict]]:
    registered = registered_ids()
    files: dict[str, bytes] = {}
    rows: list[dict] = []
    with zipfile.ZipFile(jar) as archive:
        data = json.loads(archive.read(JAR_NAME))
    result = data["result"]["id"]
    row: dict = {"jar": JAR_NAME, "result": result}
    reasons: list[str] = []
    if not is_registered(result, registered):
        reasons.append(f"result {result} is not registered in this port")
    key: dict[str, str] = {}
    for char, ingredient in sorted(data["key"].items()):
        if "item" in ingredient:
            item = ingredient["item"]
            if is_registered(item, registered):
                key[char] = item
            else:
                reasons.append(f"{char}: ingredient {item} is not registered in this port")
            continue
        tag = ingredient.get("tag", "")
        members = TAG_MEMBERS.get(tag)
        if members is None or len(members) != 1:
            reasons.append(f"{char}: tag {tag} has no single registered member in this port")
        elif not is_registered(members[0], registered):
            reasons.append(f"{char}: tag {tag} member {members[0]} is not registered in this port")
        else:
            key[char] = members[0]
    if reasons:
        row["blocked"] = "; ".join(reasons)
        rows.append(row)
        return files, rows
    emitted = {
        "type": "minecraft:crafting_shaped",
        "category": data.get("category", "misc"),
        "key": key,
        "pattern": data["pattern"],
        "result": {"count": int(data["result"].get("count", 1)), "id": result},
    }
    rel = "energy_tablet.json"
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
            print(f"{len(stale)} tablet recipe file(s) differ from the jar or are missing: " + ", ".join(stale))
            return 1
        print(f"{len(files)} tablet recipe file(s) match the jar ({len(carried)} carried of {len(rows)} jar rows, {len(blocked)} blocked)")
        for row in blocked:
            print(f"  blocked {row['jar']}: {row['blocked']}")
        return 0
    for rel, data in sorted(files.items()):
        target = RECIPE_ROOT / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    print(f"carried {len(files)} tablet recipe(s) from {args.jar.name} ({len(rows)} jar rows scanned)")
    for row in rows:
        if "carried" in row:
            print(f"  carried {row['jar']} -> {row['carried']}")
        else:
            print(f"  blocked {row['jar']}: {row['blocked']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
