#!/usr/bin/env python3
"""Generate the Metallurgic Infuser's recipe table in `src/runtime.rs`.

Mekanism's `mekanism:metallurgic_infusing` recipes are data: the alloy rows
under `recipe/metallurgic_infusing/alloy/`, the vanilla conversion rows beside
them, and rows elsewhere in the jar (control circuits, bronze, enriched iron,
steel, netherite dust) whose outputs this port does not register. A row is
`(input item, items consumed, infuse chemical, units consumed, output item,
output count)`:

- both inputs are consumed **when the operation finishes** — every row in the
  jar carries `per_tick_usage: false`, so `TileEntityMetallurgicInfuser` runs
  them through `TwoInputCachedRecipe`, not the constant-usage cache;
- the chemical side is an infuse type (`mekanism:redstone`, `mekanism:bio`,
  ...), written as a chemical tag that holds that one chemical;
- an item tag expands to the members 26.3 has (and this port registers), and a
  recipe whose output the port does not register is skipped and printed.

Usage:
  python3 tools/gen_metallurgic.py [--jar PATH] [--check] [--rows]

`--check` reads the committed rows back (whatever rustfmt did to their layout)
and fails when they no longer match the jar. `--rows` prints the table as JSON.
"""
import argparse
import json
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_JAR = ROOT.parent / "_shared" / "carry-work" / "mekanism" / "Mekanism-1.21.1-10.7.19.85.jar"
OUT = ROOT / "src" / "runtime.rs"
BEGIN = "    // BEGIN GENERATED METALLURGIC INFUSING TABLE (tools/gen_metallurgic.py)\n"
END = "    // END GENERATED METALLURGIC INFUSING TABLE\n"

# The item tags the jar's metallurgic_infusing recipes use, expanded to the
# members this port registers. `mekanism:alloys/infused` is the jar's tag whose
# 26.3 member is this slice's own `mekanism:alloy_infused` (via its
# `c:alloys/advanced` value), and likewise for reinforced.
ITEM_TAGS: dict[str, list[str]] = {
    "c:ingots/copper": ["minecraft:copper_ingot"],
    "c:ingots/osmium": ["mekanism:ingot_osmium"],
    "mekanism:alloys/infused": ["mekanism:alloy_infused"],
    "mekanism:alloys/reinforced": ["mekanism:alloy_reinforced"],
    "c:sands": ["minecraft:sand", "minecraft:red_sand"],
    "c:dusts/copper": ["mekanism:dust_copper"],
    "c:dusts/iron": ["mekanism:dust_iron"],
    "c:ingots/iron": ["minecraft:iron_ingot"],
    "c:dusts/obsidian": [],
    "c:circuits/basic": ["mekanism:basic_control_circuit"],
    "c:circuits/advanced": ["mekanism:advanced_control_circuit"],
    "c:circuits/elite": ["mekanism:elite_control_circuit"],
}

# The infuse chemicals the jar's rows name (`MekanismChemicals`): a chemical
# tag holds the one chemical of its name.
KNOWN_CHEMICALS = {
    "mekanism:bio",
    "mekanism:carbon",
    "mekanism:diamond",
    "mekanism:fungi",
    "mekanism:gold",
    "mekanism:redstone",
    "mekanism:refined_obsidian",
    "mekanism:tin",
}

# The non-vanilla outputs this port registers (`data/mekanism/horizon/item/
# <id>.json`): the alloy family and, since slice 25, the four control-circuit
# tiers (`<tier>_control_circuit`). Bronze, enriched iron, steel and netherite
# dust are not registered, so their rows are skipped.
REGISTERED = {
    "mekanism:advanced_control_circuit",
    "mekanism:alloy_atomic",
    "mekanism:alloy_infused",
    "mekanism:alloy_reinforced",
    "mekanism:basic_control_circuit",
    "mekanism:elite_control_circuit",
    "mekanism:ultimate_control_circuit",
}


def item_inputs(ingredient: dict) -> list[str]:
    if "item" in ingredient:
        return [ingredient["item"]]
    return ITEM_TAGS.get(ingredient.get("tag", ""), [])


def chemical_input(ingredient: dict) -> str | None:
    chemical = ingredient.get("chemical") or ingredient.get("tag")
    return chemical if chemical in KNOWN_CHEMICALS else None


def rows(jar: Path) -> tuple[list[tuple[str, int, str, int, str, int]], int, list[str]]:
    """The table, how many metallurgic_infusing recipes the jar holds, and the skipped ones."""
    table: list[tuple[str, int, str, int, str, int]] = []
    recipes = 0
    skipped: list[str] = []
    with zipfile.ZipFile(jar) as archive:
        for name in sorted(archive.namelist()):
            if not name.startswith("data/mekanism/recipe/") or not name.endswith(".json"):
                continue
            data = json.loads(archive.read(name))
            if data.get("type") != "mekanism:metallurgic_infusing":
                continue
            recipes += 1
            if data.get("per_tick_usage"):
                skipped.append(f"{name}: per_tick_usage rows are not the infuser's at-finish shape")
                continue
            chemical = chemical_input(data["chemical_input"])
            if chemical is None:
                skipped.append(f"{name}: no infuse chemical this port knows in {data['chemical_input']}")
                continue
            inputs = item_inputs(data["item_input"])
            if not inputs:
                skipped.append(f"{name}: no 26.3 member of {data['item_input']}")
                continue
            if "item" in data["item_input"] and not data["item_input"]["item"].startswith(
                "minecraft:"
            ):
                skipped.append(f"{name}: input {data['item_input']['item']} is not registered")
                continue
            output = data["output"]["id"]
            if not output.startswith("minecraft:") and output not in REGISTERED:
                skipped.append(f"{name}: output {output} is not registered")
                continue
            for item in inputs:
                table.append(
                    (
                        item,
                        int(data["item_input"].get("count", 1)),
                        chemical,
                        int(data["chemical_input"]["amount"]),
                        output,
                        int(data["output"].get("count", 1)),
                    )
                )
    return (sorted(set(table)), recipes, skipped)


def render(jar: Path) -> str:
    table, recipes, skipped = rows(jar)
    header = (
        "    // Generated from the jar's `mekanism:metallurgic_infusing` recipes by\n"
        "    // `tools/gen_metallurgic.py`; do not edit by hand. Each row is\n"
        "    // `(input item, items consumed, infuse chemical, units consumed,\n"
        "    // output item, output count)`, the amounts one **operation** takes\n"
        "    // and makes (both inputs are consumed when it finishes, not per\n"
        "    // tick), and a recipe whose output the port does not register is\n"
        "    // left out.\n"
        f"    // Source recipes: {recipes}. Rows: {len(table)}. Skipped: {len(skipped)}.\n"
        "    static TABLE: &[Row] = &[\n"
    )
    body = "".join(
        f'        ("{item}", {consumed}, "{chemical}", {amount}, "{output}", {count}),\n'
        for item, consumed, chemical, amount, output, count in table
    )
    return header + body + "    ];\n"


def replace(text: str, block: str) -> str:
    start = text.index(BEGIN)
    end = text.index(END)
    return text[: start + len(BEGIN)] + block + text[end:]


def committed_rows(text: str) -> list[tuple[str, int, str, int, str, int]]:
    block = text[text.index(BEGIN) + len(BEGIN) : text.index(END)]
    # rustfmt lays a row out over one line or over several, so the separator is
    # any whitespace and a trailing comma is optional.
    return [
        (item, int(consumed), chemical, int(amount), output, int(count))
        for item, consumed, chemical, amount, output, count in re.findall(
            r'\(\s*"([^"]+)"\s*,\s*(\d+)\s*,\s*"([^"]+)"\s*,\s*(\d+)\s*,\s*"([^"]+)"\s*,\s*(\d+)\s*,?\s*\)',
            block,
            re.DOTALL,
        )
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jar", type=Path, default=DEFAULT_JAR)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--rows", action="store_true")
    args = parser.parse_args()
    table, recipes, skipped = rows(args.jar)
    if args.rows:
        print(
            json.dumps(
                [
                    {
                        "input": item,
                        "consumed": consumed,
                        "chemical": chemical,
                        "amount": amount,
                        "output": output,
                        "count": count,
                    }
                    for item, consumed, chemical, amount, output, count in table
                ],
                indent=1,
            )
        )
        return 0
    text = OUT.read_text()
    committed = committed_rows(text)
    if args.check:
        if committed != table:
            print(
                f"{OUT} is stale: {len(committed)} rows committed, {len(table)} "
                f"from the {recipes} metallurgic_infusing recipes"
            )
            return 1
        print(
            f"{OUT} is up to date ({len(table)} rows from {recipes} recipes, "
            f"{len(skipped)} skipped)"
        )
        return 0
    OUT.write_text(replace(text, render(args.jar)))
    print(f"updated {OUT}: {len(table)} rows from {recipes} recipes, {len(skipped)} skipped")
    for line in skipped:
        print(f"  skipped {line}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
