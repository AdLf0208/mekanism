#!/usr/bin/env python3
"""The smelting rows: what ships, and the oracle the in-game sweep drives.

Slice 27 (PR #1829 review item 4): the bundled vanilla smelting TABLE is
gone from the package. The Energized Smelter and the smelting factories read
every `minecraft:smelting` recipe from the live game registry at runtime
(`Host::recipes_of_type("minecraft:smelting")` in `src/support.rs`), exactly
as upstream adds them to its own smelting type
(`MekanismRecipeType.getRecipesUncached`). Only the jar's own seven dust ->
ingot rows (`MEKANISM_ROWS` in `src/runtime.rs`) ship, and they are the
authored rows this tool verifies. Vanilla recipe data must never be written
into the package again: this generator's write mode no longer exists, and
`--check` fails if a vanilla row ever reappears in the shipped module.

Usage:
  python3 tools/gen_smelting.py [--resources DIR] [--check]
  python3 tools/gen_smelting.py --rows            # the 163 vanilla rows as JSON (oracle only, not shipped)
  python3 tools/gen_smelting.py --mekanism-rows   # the jar's own dust rows as JSON

`--check` reads `MEKANISM_ROWS` back out of `src/runtime.rs` and fails if it
differs from the jar's rows, or if any shipped smelting tuple names a
vanilla (`minecraft:`) input. `--rows` reads the prepared 26.3 resources and
prints the vanilla rows the in-game sweep (`tools/smelt_sweep.py`, e2e phase
T) drives real smelters with: the scenario's oracle, deliberately not the
package's table, so the two cannot drift apart unnoticed — the sweep fails
if the runtime registry ever stops answering a row the data declares.
"""
import argparse
import json
import os
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_RESOURCES = Path(os.environ.get("HORIZON_RES", str(Path.home() / ".local/horizon-client/26.3")))
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
OUT = ROOT / "src" / "runtime.rs"


def tag_members(resources: Path, tag: str, seen: set[str]) -> list[str]:
    if tag in seen:
        return []
    seen.add(tag)
    namespace, path = tag.split(":", 1)
    file = resources / "data" / namespace / "tags" / "item" / f"{path}.json"
    if not file.is_file():
        return []
    data = json.loads(file.read_text())
    out: list[str] = []
    for value in data.get("values", []):
        name = value if isinstance(value, str) else value.get("id", "")
        if not name:
            continue
        if name.startswith("#"):
            out.extend(tag_members(resources, name[1:], seen))
        else:
            out.append(name if ":" in name else "minecraft:" + name)
    return out


def ingredient_items(resources: Path, ingredient) -> list[str]:
    entries = ingredient if isinstance(ingredient, list) else [ingredient]
    out: list[str] = []
    for entry in entries:
        if isinstance(entry, str):
            if entry.startswith("#"):
                out.extend(tag_members(resources, entry[1:], set()))
            else:
                out.append(entry if ":" in entry else "minecraft:" + entry)
    return out


def rows(resources: Path) -> list[tuple[str, str, int]]:
    recipe_dir = resources / "data" / "minecraft" / "recipe"
    table: dict[tuple[str, str], int] = {}
    count = 0
    for path in sorted(recipe_dir.glob("*.json")):
        data = json.loads(path.read_text())
        if data.get("type") != "minecraft:smelting":
            continue
        count += 1
        result = data["result"]
        output = result["id"]
        amount = int(result.get("count", 1))
        for item in ingredient_items(resources, data["ingredient"]):
            key = (item, output)
            # A tag can name the same item twice; the larger count wins, as a
            # later recipe of the same pair would in the manager.
            table[key] = max(table.get(key, 0), amount)
    return sorted((item, output, amount) for (item, output), amount in table.items()), count


def registered_items() -> set[str]:
    """The non-vanilla items this port registers: one file per id under `horizon/item/`."""
    item_dir = ROOT / "data" / "mekanism" / "horizon" / "item"
    return {f"mekanism:{path.stem}" for path in item_dir.glob("*.json")}


def mekanism_rows(jar: Path) -> list[tuple[str, str, int]]:
    """The jar's own `minecraft:smelting` recipes whose both ends this port has.

    `data/mekanism/recipe/processing/<material>/ingot/from_dust_smelting.json` is
    a vanilla-type recipe (one dust, 200 ticks) that Mekanism adds to its own
    smelting type, so the Energized Smelter smelts it. A row whose ingredient or
    result the port does not register is dropped, exactly as `gen_crushing.py`
    does; bronze, for instance, has no dust or ingot here.
    """
    known = registered_items()
    table: dict[str, tuple[str, int]] = {}
    with zipfile.ZipFile(jar) as archive:
        for name in sorted(archive.namelist()):
            if not name.startswith("data/mekanism/recipe/processing/"):
                continue
            if not name.endswith("/ingot/from_dust_smelting.json"):
                continue
            data = json.loads(archive.read(name))
            if data.get("type") != "minecraft:smelting":
                continue
            item = data["ingredient"].get("item", "")
            result = data["result"]
            output = result["id"]
            if item not in known:
                continue
            if not output.startswith("minecraft:") and output not in known:
                continue
            table[item] = (output, int(result.get("count", 1)))
    return sorted((item, output, count) for item, (output, count) in table.items())


def smelting_region(text: str) -> str:
    """The shipped `smelting` module: from its declaration to the next table."""
    start = text.index("pub mod smelting {")
    end = text.index("/// The Enrichment Chamber's recipe table", start)
    return text[start:end]


def shipped_tuples(region: str) -> list[tuple[str, str, int]]:
    """Every `(input, output, count)` tuple literal the module ships."""
    return [
        (item, output, int(count))
        for item, output, count in re.findall(
            r'"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*(\d+)\s*\)?\s*,', region
        )
    ]


def check(jar: Path) -> int:
    region = smelting_region(OUT.read_text())
    shipped = shipped_tuples(region)
    vanilla = [row for row in shipped if row[0].startswith("minecraft:")]
    if vanilla:
        print(
            f"{OUT}: {len(vanilla)} vanilla smelting rows ship in the package; "
            "vanilla smelting is read from the live registry at runtime "
            "(slice 27) and must not be bundled"
        )
        return 1
    block = region[region.index("static MEKANISM_ROWS") :]
    block = block[: block.index("];") + 2]
    authored = sorted(
        (item, output, int(count))
        for item, output, count in re.findall(
            r'"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*(\d+)\s*\)?\s*,', block
        )
    )
    expected = mekanism_rows(jar)
    if authored != expected:
        print(f"{OUT}: MEKANISM_ROWS is stale: {len(authored)} rows shipped, {len(expected)} in the jar")
        print(f"  shipped: {authored}")
        print(f"  jar:     {expected}")
        return 1
    print(
        f"{OUT} ships only the jar's {len(expected)} authored dust rows; "
        "no vanilla smelting row is bundled (read at runtime via recipes_of_type)"
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--resources", type=Path, default=DEFAULT_RESOURCES)
    parser.add_argument("--jar", type=Path, default=DEFAULT_JAR)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--rows", action="store_true", help="print the vanilla rows as JSON (oracle only)")
    parser.add_argument(
        "--mekanism-rows", action="store_true", help="print the jar's own dust rows as JSON"
    )
    args = parser.parse_args()
    if args.rows or args.mekanism_rows:
        if args.mekanism_rows:
            table = mekanism_rows(args.jar)
        else:
            table, _ = rows(args.resources)
        print(json.dumps(
            [{"input": i, "output": o, "count": c} for i, o, c in table],
            indent=1,
        ))
        return 0
    if args.check:
        return check(args.jar)
    print(
        "gen_smelting.py no longer writes the package: vanilla smelting is "
        "read from the live registry at runtime (slice 27). Use --rows for "
        "the sweep oracle and --mekanism-rows/--check for the authored rows."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
