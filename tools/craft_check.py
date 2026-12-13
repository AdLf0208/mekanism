#!/usr/bin/env python3
"""Craft every shaped recipe the package carries, in a real crafting table.

Called by `tools/e2e.sh` with the open game's control socket. The harness's
crafting table exposes the 3x3 grid as slots 100-108 (row-major) and the result
as 200 (`ctl screen`). For each recipe this:

1. resets the table and clears the inventory;
2. gives exactly the pattern's ingredients;
3. places them with right-clicks (one item per slot);
4. asserts the result's **id and count**;
5. shift-clicks the result into the inventory and asserts it arrived;
6. asserts the grid is empty and one distinctive ingredient was consumed.

Two deliberately wrong patterns must leave the result empty, so the check cannot
pass on a table that crafts whatever it is handed. Exits 1 on the first
mismatch, printing the observed result.

    python3 tools/craft_check.py SOCK CTL X Y Z
"""
import json
import os
import subprocess
import sys

# The crafting table's grid, row-major, and its result.
GRID = {
    "tl": 100, "tm": 101, "tr": 102,
    "ml": 103, "mm": 104, "mr": 105,
    "bl": 106, "bm": 107, "br": 108,
}
RESULT = 200


def main() -> int:
    sock, ctl, x, y, z = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]

    def run(*args):
        out = subprocess.run([ctl, "--socket", sock, *args], text=True, capture_output=True)
        try:
            return json.loads(out.stdout)
        except json.JSONDecodeError:
            raise SystemExit(f"ctl {' '.join(args)}: {out.stdout}{out.stderr}")

    def wait(ticks=4):
        run("wait", str(ticks))

    def slots():
        screen = run("screen")
        if "slots" not in screen:
            raise SystemExit(f"no menu is open: {screen}")
        return screen["slots"]

    def find(item):
        for slot in slots():
            if slot.get("item") == item:
                return slot["slot"]
        raise SystemExit(f"missing ingredient {item} in the inventory")

    def result():
        stack = [s for s in slots() if s["slot"] == RESULT]
        if not stack or not stack[0].get("item"):
            return None
        return stack[0]

    def grid_is_empty():
        return all(not s.get("item") for s in slots() if 100 <= s["slot"] <= 108)

    def count(item):
        return run("inventory").get("counts", {}).get(item, 0)

    def place(item, targets):
        # One pickup per target: a max-stack-1 ingredient cannot fill two slots
        # from one held stack, while a stack of four can.
        for target in targets:
            slot = find(item)
            run("click-slot", str(slot))
            wait(1)
            run("click-slot", str(target), "right")
            wait(1)
            run("click-slot", str(slot))
            wait(1)

    def setup(ingredients):
        try:
            run("close")
        except SystemExit:
            pass
        wait(4)
        # Replace the table so its block entity, and therefore the grid, is fresh.
        run("setblock", x, y, z, "minecraft:air")
        run("setblock", x, y, z, "minecraft:crafting_table")
        wait(2)
        run("command", f"tp @s {float(x) - 0.5} {y} {float(z) + 0.5}")
        wait(3)
        run("command", "clear @s")
        for item, n in ingredients:
            run("give", item, str(n))
        wait(3)
        # Poll (read-only) until every given stack actually landed, for the
        # same give-lag reason as craft_family.load (slice 23 full attempt
        # 3). find() still fails if a stack never lands.
        for _ in range(100):
            if all(count(item) >= n for item, n in ingredients):
                break
            wait(2)
        run("interact", x, y, z)
        wait(5)

    failures = []
    recipes = [0]

    def check(label, ingredients, placements, want_item, want_count, consumed_item):
        recipes[0] += 1
        setup(ingredients)
        for item, targets in placements:
            place(item, targets)
        got = result()
        print(f"  {label} -> {json.dumps(got)}")
        if not got or got.get("item") != want_item or got.get("count") != want_count:
            grid = [s for s in slots() if 100 <= s["slot"] <= 108]
            print(f"    grid: {json.dumps(grid)}")
            failures.append(f"{label}: expected {want_count} {want_item}, got {got}")
            return
        run("click-slot", str(RESULT), "shift")
        wait(4)
        made = count(want_item)
        if made < want_count:
            failures.append(f"{label}: the crafted stack reached the inventory as {made}")
        if not grid_is_empty():
            failures.append(f"{label}: the grid still holds ingredients after the craft")
        left = count(consumed_item)
        if left != 0:
            failures.append(f"{label}: {consumed_item} was not consumed ({left} left)")
        run("command", "clear @s")
        wait(2)

    def empty_control(label, ingredients, placements):
        setup(ingredients)
        for item, targets in placements:
            place(item, targets)
        got = result()
        print(f"  {label} -> {json.dumps(got)}")
        if got is not None:
            failures.append(f"{label}: the control crafted {got['item']} x{got['count']}")

    def every(*slots):
        return list(slots)

    # --- the five blocks of slices 1-3 ------------------------------------
    check(
        "energized smelter: 4 iron + 2 redstone + 2 glass + iron block",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:glass", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:glass", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:energized_smelter", 1, "minecraft:glass",
    )
    check(
        "enrichment chamber: 4 iron + 2 redstone + 2 gold + iron block",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:gold_ingot", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:gold_ingot", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:enrichment_chamber", 1, "minecraft:gold_ingot",
    )
    check(
        "crusher: 4 redstone + 2 copper + 2 magma + iron block",
        [
            ("minecraft:redstone", 4),
            ("minecraft:copper_ingot", 2),
            ("minecraft:magma_block", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:redstone", every(100, 102, 106, 108)),
            ("minecraft:copper_ingot", every(101, 107)),
            ("minecraft:magma_block", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:crusher", 1, "minecraft:magma_block",
    )
    check(
        "basic energy cube: 4 iron + 2 redstone blocks + 2 copper + iron block",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:redstone_block", 2),
            ("minecraft:copper_ingot", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone_block", every(101, 107)),
            ("minecraft:copper_ingot", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:basic_energy_cube", 1, "minecraft:redstone_block",
    )
    check(
        "basic chemical tank: 4 iron + 4 glass",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:glass", 4),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:glass", every(101, 107, 103, 105)),
        ],
        "mekanism:basic_chemical_tank", 1, "minecraft:glass",
    )
    check(
        "gauge dropper: iron + 5 glass panes",
        [
            ("minecraft:iron_ingot", 1),
            ("minecraft:glass_pane", 5),
        ],
        [
            ("minecraft:iron_ingot", every(101)),
            ("minecraft:glass_pane", every(103, 105, 106, 107, 108)),
        ],
        "mekanism:gauge_dropper", 1, "minecraft:glass_pane",
    )
    check(
        "basic universal cable: 2 iron + redstone, eight at a time",
        [("minecraft:iron_ingot", 2), ("minecraft:redstone", 1)],
        [
            ("minecraft:iron_ingot", every(100, 102)),
            ("minecraft:redstone", every(101)),
        ],
        "mekanism:basic_universal_cable", 8, "minecraft:redstone",
    )
    check(
        "chemical injection chamber: 4 gold + 3 iron + iron block + copper block",
        [
            ("minecraft:gold_ingot", 4),
            ("minecraft:iron_ingot", 3),
            ("minecraft:iron_block", 1),
            ("minecraft:copper_block", 1),
        ],
        [
            ("minecraft:gold_ingot", every(100, 102, 106, 108)),
            ("minecraft:iron_ingot", every(101, 103, 105)),
            ("minecraft:iron_block", every(104)),
            ("minecraft:copper_block", every(107)),
        ],
        "mekanism:chemical_injection_chamber", 1, "minecraft:copper_block",
    )
    check(
        "purification chamber: 4 gold + 2 redstone + 2 copper + an enrichment chamber",
        [
            ("minecraft:gold_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:copper_ingot", 2),
            ("mekanism:enrichment_chamber", 1),
        ],
        [
            ("minecraft:gold_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:copper_ingot", every(103, 105)),
            ("mekanism:enrichment_chamber", every(104)),
        ],
        "mekanism:purification_chamber", 1, "mekanism:enrichment_chamber",
    )

    # --- slice 7: the five basic factories --------------------------------
    for factory, base in (
        ("smelting", "mekanism:energized_smelter"),
        ("enriching", "mekanism:enrichment_chamber"),
        ("crushing", "mekanism:crusher"),
        ("injecting", "mekanism:chemical_injection_chamber"),
        ("purifying", "mekanism:purification_chamber"),
    ):
        check(
            f"basic {factory} factory: 4 gold + 2 redstone + 2 iron + a {base}",
            [
                ("minecraft:gold_ingot", 4),
                ("minecraft:redstone", 2),
                ("minecraft:iron_ingot", 2),
                (base, 1),
            ],
            [
                ("minecraft:gold_ingot", every(100, 102, 106, 108)),
                ("minecraft:redstone", every(101, 107)),
                ("minecraft:iron_ingot", every(103, 105)),
                (base, every(104)),
            ],
            f"mekanism:basic_{factory}_factory", 1, base,
        )

    # --- slice 8: the Chemical Washer -------------------------------------
    check(
        "chemical washer: 4 iron + a bucket + 2 redstone + iron block + a chemical tank",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:bucket", 1),
            ("minecraft:redstone", 2),
            ("minecraft:iron_block", 1),
            ("mekanism:basic_chemical_tank", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:bucket", every(101)),
            ("minecraft:redstone", every(103, 105)),
            ("minecraft:iron_block", every(104)),
            ("mekanism:basic_chemical_tank", every(107)),
        ],
        "mekanism:chemical_washer", 1, "minecraft:bucket",
    )

    # --- slice 9: the Chemical Crystallizer -------------------------------
    # The jar's IAI/CXC/IAI around a steel casing, with this port's vanilla
    # stand-ins for the three tags it does not register: refined obsidian ->
    # obsidian, fluorite -> amethyst, ultimate circuit -> redstone.
    check(
        "chemical crystallizer: 4 obsidian + 4 amethyst + 2 redstone + iron block",
        [
            ("minecraft:obsidian", 4),
            ("minecraft:amethyst_shard", 4),
            ("minecraft:redstone", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:obsidian", every(100, 102, 106, 108)),
            ("minecraft:amethyst_shard", every(101, 107)),
            ("minecraft:redstone", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:chemical_crystallizer", 1, "minecraft:obsidian",
    )

    # --- slice 15: the Chemical Dissolution Chamber -----------------------
    # The jar's ITI/CXC/ITI around a steel casing, with the crystallizer's
    # vanilla stand-ins for the tags this port does not register: refined
    # obsidian -> obsidian, ultimate circuit -> redstone; the two chemical tanks
    # are this port's own.
    check(
        "chemical dissolution chamber: 4 obsidian + 2 chemical tanks + 2 redstone + iron block",
        [
            ("minecraft:obsidian", 4),
            ("mekanism:basic_chemical_tank", 2),
            ("minecraft:redstone", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:obsidian", every(100, 102, 106, 108)),
            ("mekanism:basic_chemical_tank", every(101, 107)),
            ("minecraft:redstone", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:chemical_dissolution_chamber", 1, "minecraft:obsidian",
    )
    check(
        "electrolytic separator: 4 iron + 2 redstone + 2 obsidian + iron block",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:obsidian", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:obsidian", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:electrolytic_separator", 1, "minecraft:obsidian",
    )

    # --- slice 19: the rotary Condensentrator ---------------------------
    # The jar's recipe needs an electrolytic core, a basic circuit, an energy
    # tablet, cheap glass and two fluid/chemical tanks, none of which this port
    # registers. The shaped grid uses the same vanilla stand-ins as the other
    # machines: iron block for the core, glass for the cheap glass, iron ingot
    # and redstone for the rest. IGI / R#R / IGI.
    check(
        "rotary condensentrator: 4 iron + 2 glass + 2 redstone + iron block",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:glass", 2),
            ("minecraft:redstone", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:glass", every(101, 107)),
            ("minecraft:redstone", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
        "mekanism:rotary_condensentrator", 1, "minecraft:glass",
    )

    # --- slice 24: the Metallurgic Infuser --------------------------------
    # The jar's own pattern and ingredients, all registered here: iron corners,
    # furnaces top and bottom centre, redstone mid-left and mid-right, osmium
    # ingot in the centre. IFI / ROR / IFI.
    check(
        "metallurgic infuser: 4 iron + 2 furnaces + 2 redstone + osmium",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:furnace", 2),
            ("minecraft:redstone", 2),
            ("mekanism:ingot_osmium", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:furnace", every(101, 107)),
            ("minecraft:redstone", every(103, 105)),
            ("mekanism:ingot_osmium", every(104)),
        ],
        "mekanism:metallurgic_infuser", 1, "mekanism:ingot_osmium",
    )

    # --- controls: a wrong ingredient leaves the result empty -------------
    empty_control(
        "smelter with a stick where the glass goes",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:stick", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:stick", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
    )
    empty_control(
        "chemical tank with a stick where the glass goes",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:stick", 4),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:stick", every(101, 107, 103, 105)),
        ],
    )
    empty_control(
        "gauge dropper with a dirt where the glass panes go",
        [
            ("minecraft:iron_ingot", 1),
            ("minecraft:dirt", 5),
        ],
        [
            ("minecraft:iron_ingot", every(101)),
            ("minecraft:dirt", every(103, 105, 106, 107, 108)),
        ],
    )
    empty_control(
        "crusher with a stick where the magma goes",
        [
            ("minecraft:redstone", 6),
            ("minecraft:copper_ingot", 2),
            ("minecraft:stick", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:redstone", every(100, 102, 106, 108)),
            ("minecraft:copper_ingot", every(101, 107)),
            ("minecraft:stick", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
    )
    empty_control(
        "purification chamber with a stick where the enrichment chamber goes",
        [
            ("minecraft:gold_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:copper_ingot", 2),
            ("minecraft:stick", 1),
        ],
        [
            ("minecraft:gold_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:copper_ingot", every(103, 105)),
            ("minecraft:stick", every(104)),
        ],
    )
    empty_control(
        "basic smelting factory with a stick where the energized smelter goes",
        [
            ("minecraft:gold_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:iron_ingot", 2),
            ("minecraft:stick", 1),
        ],
        [
            ("minecraft:gold_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:iron_ingot", every(103, 105)),
            ("minecraft:stick", every(104)),
        ],
    )
    empty_control(
        "chemical washer with a stick where the bucket goes",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:stick", 1),
            ("minecraft:redstone", 2),
            ("minecraft:iron_block", 1),
            ("mekanism:basic_chemical_tank", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:stick", every(101)),
            ("minecraft:redstone", every(103, 105)),
            ("minecraft:iron_block", every(104)),
            ("mekanism:basic_chemical_tank", every(107)),
        ],
    )
    empty_control(
        "chemical crystallizer with a stick where the amethyst goes",
        [
            ("minecraft:obsidian", 4),
            ("minecraft:amethyst_shard", 2),
            ("minecraft:stick", 2),
            ("minecraft:redstone", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:obsidian", every(100, 102, 106, 108)),
            ("minecraft:amethyst_shard", every(101)),
            ("minecraft:stick", every(107)),
            ("minecraft:redstone", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
    )
    empty_control(
        "electrolytic separator with a stick where the iron block goes",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:redstone", 2),
            ("minecraft:obsidian", 2),
            ("minecraft:stick", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:redstone", every(101, 107)),
            ("minecraft:obsidian", every(103, 105)),
            ("minecraft:stick", every(104)),
        ],
    )
    empty_control(
        "injection chamber with a stick where the iron block goes",
        [
            ("minecraft:gold_ingot", 4),
            ("minecraft:iron_ingot", 3),
            ("minecraft:stick", 1),
            ("minecraft:copper_block", 1),
        ],
        [
            ("minecraft:gold_ingot", every(100, 102, 106, 108)),
            ("minecraft:iron_ingot", every(101, 103, 105)),
            ("minecraft:stick", every(104)),
            ("minecraft:copper_block", every(107)),
        ],
    )
    empty_control(
        "rotary condensentrator with a stick where the glass goes",
        [
            ("minecraft:iron_ingot", 4),
            ("minecraft:stick", 2),
            ("minecraft:redstone", 2),
            ("minecraft:iron_block", 1),
        ],
        [
            ("minecraft:iron_ingot", every(100, 102, 106, 108)),
            ("minecraft:stick", every(101, 107)),
            ("minecraft:redstone", every(103, 105)),
            ("minecraft:iron_block", every(104)),
        ],
    )

    # --- slice 22: the two upgrade items (jar pattern, iron for the infused
    # alloy this port does not register; the dusts are the jar's own) -------
    check(
        "speed upgrade: 2 glass + 2 iron + osmium dust",
        [
            ("minecraft:glass", 2),
            ("minecraft:iron_ingot", 2),
            ("mekanism:dust_osmium", 1),
        ],
        [
            ("minecraft:glass", every(101, 107)),
            ("minecraft:iron_ingot", every(103, 105)),
            ("mekanism:dust_osmium", every(104)),
        ],
        "mekanism:upgrade_speed", 1, "mekanism:dust_osmium",
    )
    check(
        "energy upgrade: 2 glass + 2 iron + gold dust",
        [
            ("minecraft:glass", 2),
            ("minecraft:iron_ingot", 2),
            ("mekanism:dust_gold", 1),
        ],
        [
            ("minecraft:glass", every(101, 107)),
            ("minecraft:iron_ingot", every(103, 105)),
            ("mekanism:dust_gold", every(104)),
        ],
        "mekanism:upgrade_energy", 1, "mekanism:dust_gold",
    )
    empty_control(
        "speed upgrade with a stick where the osmium dust goes",
        [
            ("minecraft:glass", 2),
            ("minecraft:iron_ingot", 2),
            ("minecraft:stick", 1),
        ],
        [
            ("minecraft:glass", every(101, 107)),
            ("minecraft:iron_ingot", every(103, 105)),
            ("minecraft:stick", every(104)),
        ],
    )

    # --- slice 26: the tier crafting recipes -------------------------------
    # The jar's `factory/<tier>/<kind>.json` (advanced/elite/ultimate over the
    # five kinds this port ships) and its three shaped circuit recipes, as
    # generated by `tools/gen_tierrecipes.py`: ACA/IPI/ACA over the tier alloy
    # (corners), the tier circuit (top/bottom centre), the tier ingot or gem
    # (mid-left/right) and the previous tier's factory (centre); and ACA over
    # the tier alloy and the previous circuit. Every ingredient is registered
    # here (alloys and circuits since slices 24-25).
    # SELFTEST=tiercrafting puts a stick where the basic smelting factory goes
    # in the first tier recipe, so it must fail (the bounded leg's flip).
    tiercraft_selftest = os.environ.get("SELFTEST") == "tiercrafting"
    for tier, alloy, circuit, ingot, prev_tier in (
        ("advanced", "mekanism:alloy_infused", "mekanism:advanced_control_circuit",
         "mekanism:ingot_osmium", "basic"),
        ("elite", "mekanism:alloy_reinforced", "mekanism:elite_control_circuit",
         "minecraft:gold_ingot", "advanced"),
        ("ultimate", "mekanism:alloy_atomic", "mekanism:ultimate_control_circuit",
         "minecraft:diamond", "elite"),
    ):
        for kind in ("smelting", "enriching", "crushing", "injecting", "purifying"):
            prev = f"mekanism:{prev_tier}_{kind}_factory"
            centre = prev
            if tiercraft_selftest and tier == "advanced" and kind == "smelting":
                centre = "minecraft:stick"
            check(
                f"{tier} {kind} factory: 4 {alloy} + 2 {circuit} + 2 {ingot} + a {prev}",
                [
                    (alloy, 4),
                    (circuit, 2),
                    (ingot, 2),
                    (centre, 1),
                ],
                [
                    (alloy, every(100, 102, 106, 108)),
                    (circuit, every(101, 107)),
                    (ingot, every(103, 105)),
                    (centre, every(104)),
                ],
                f"mekanism:{tier}_{kind}_factory", 1, prev if centre == prev else centre,
            )

    # The three shaped circuit recipes: ACA over the tier alloy (ends) and
    # the previous circuit (centre), placed in the table's top row.
    for alloy, prev_circuit, tier in (
        ("mekanism:alloy_infused", "mekanism:basic_control_circuit", "advanced"),
        ("mekanism:alloy_reinforced", "mekanism:advanced_control_circuit", "elite"),
        ("mekanism:alloy_atomic", "mekanism:elite_control_circuit", "ultimate"),
    ):
        check(
            f"{tier} control circuit (shaped): 2 {alloy} + {prev_circuit}",
            [
                (alloy, 2),
                (prev_circuit, 1),
            ],
            [
                (alloy, every(100, 102)),
                (prev_circuit, every(101)),
            ],
            f"mekanism:{tier}_control_circuit", 1, prev_circuit,
        )

    # --- slice 28: the universal-cable tier recipes -------------------------
    # The jar's `transmitter/universal_cable/<tier>.json`: PPP/PAP/PPP over
    # eight of the previous tier's cable around the tier alloy, result count
    # 8, as generated by `tools/gen_cabletiers.py`. The energy-cube tier rows
    # beside them are slice 29's section below (unblocked by the tablet).
    # SELFTEST=cable-tiers puts a stick where the infused alloy goes in the
    # advanced cable recipe, so it must fail (the bounded leg's flip).
    cabletiers_selftest = os.environ.get("SELFTEST") == "cable-tiers"
    for tier, alloy, prev_tier in (
        ("advanced", "mekanism:alloy_infused", "basic"),
        ("elite", "mekanism:alloy_reinforced", "advanced"),
        ("ultimate", "mekanism:alloy_atomic", "elite"),
    ):
        prev = f"mekanism:{prev_tier}_universal_cable"
        centre = alloy
        if cabletiers_selftest and tier == "advanced":
            centre = "minecraft:stick"
        check(
            f"{tier} universal cable: 8 {prev} + {alloy}",
            [
                (prev, 8),
                (centre, 1),
            ],
            [
                (prev, every(100, 101, 102, 103, 105, 106, 107, 108)),
                (centre, every(104)),
            ],
            f"mekanism:{tier}_universal_cable", 8, prev if centre == alloy else centre,
        )

    # The wrong-grid control for the cable tiers: alloy where a cable goes
    # (top-left) leaves the result empty.
    empty_control(
        "advanced universal cable with alloy where a basic cable goes",
        [
            ("mekanism:alloy_infused", 2),
            ("mekanism:basic_universal_cable", 7),
        ],
        [
            ("mekanism:alloy_infused", every(100, 104)),
            ("mekanism:basic_universal_cable", every(101, 102, 103, 105, 106, 107, 108)),
        ],
    )

    # --- slice 29: the energy tablet and the energy-cube tier recipes -------
    # The jar's `recipe/energy_tablet.json`: RIR/AIA/RIR over redstone (R),
    # the infused alloy (A) and gold ingots (I), as generated by
    # `tools/gen_tablet.py`; and `recipe/energy_cube/<tier>.json`:
    # AEA/IPI/AEA over the tier alloy (A), two energy tablets (E), the tier
    # ingot or gem (I) and the previous tier's cube (P), as generated by
    # `tools/gen_cabletiers.py` (unblocked once the tablet registered).
    # SELFTEST=energy-tablet puts a stick where an energy tablet goes in the
    # advanced energy cube recipe, so it must fail (the bounded leg's flip).
    check(
        "energy tablet: 2 mekanism:alloy_infused + 3 minecraft:gold_ingot + 4 minecraft:redstone",
        [
            ("mekanism:alloy_infused", 2),
            ("minecraft:gold_ingot", 3),
            ("minecraft:redstone", 4),
        ],
        [
            ("mekanism:alloy_infused", every(103, 105)),
            ("minecraft:gold_ingot", every(101, 104, 107)),
            ("minecraft:redstone", every(100, 102, 106, 108)),
        ],
        "mekanism:energy_tablet", 1, "minecraft:redstone",
    )
    energytablet_selftest = os.environ.get("SELFTEST") == "energy-tablet"
    for tier, alloy, ingot, prev_tier in (
        ("advanced", "mekanism:alloy_infused", "mekanism:ingot_osmium", "basic"),
        ("elite", "mekanism:alloy_reinforced", "minecraft:gold_ingot", "advanced"),
        ("ultimate", "mekanism:alloy_atomic", "minecraft:diamond", "elite"),
    ):
        prev = f"mekanism:{prev_tier}_energy_cube"
        tablet_item = "mekanism:energy_tablet"
        if energytablet_selftest and tier == "advanced":
            tablet_item = "minecraft:stick"
        check(
            f"{tier} energy cube: 4 {alloy} + 2 energy_tablet + 2 {ingot} + a {prev}",
            [
                (alloy, 4),
                (tablet_item, 2),
                (ingot, 2),
                (prev, 1),
            ],
            [
                (alloy, every(100, 102, 106, 108)),
                (tablet_item, every(101, 107)),
                (ingot, every(103, 105)),
                (prev, every(104)),
            ],
            f"mekanism:{tier}_energy_cube", 1, prev if tablet_item == "mekanism:energy_tablet" else tablet_item,
        )

    # The wrong-grid control for the cube tiers: a stick where an energy
    # tablet goes (top centre) leaves the result empty.
    empty_control(
        "advanced energy cube with a stick where an energy tablet goes",
        [
            ("mekanism:alloy_infused", 4),
            ("minecraft:stick", 1),
            ("mekanism:energy_tablet", 1),
            ("mekanism:ingot_osmium", 2),
            ("mekanism:basic_energy_cube", 1),
        ],
        [
            ("mekanism:alloy_infused", every(100, 102, 106, 108)),
            ("minecraft:stick", every(101)),
            ("mekanism:energy_tablet", every(107)),
            ("mekanism:ingot_osmium", every(103, 105)),
            ("mekanism:basic_energy_cube", every(104)),
        ],
    )

    # The wrong-grid control: alloy where the circuit goes (AAA) leaves the
    # result empty, so the shaped circuit recipe cannot pass on any grid.
    empty_control(
        "advanced control circuit with alloy where the basic circuit goes",
        [
            ("mekanism:alloy_infused", 3),
        ],
        [
            ("mekanism:alloy_infused", every(100, 101, 102)),
        ],
    )

    run("close")
    wait(3)
    if failures:
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        return 1
    print(f"recipe PASS: all {recipes[0]} carried shaped recipes craft with their declared id and "
          "count, their ingredients are consumed, and every wrong-ingredient control leaves "
          "the result empty")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
