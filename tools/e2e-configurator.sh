#!/usr/bin/env bash
# Bounded in-game leg for slice 62: the Configurator item's side-config
# cycling on the shipped machines (upstream ItemConfigurator.useOn's
# side-config branch, bound to slice 61's saved per-side eject map through the
# block use_item_on route; the sneak click binds the eject switch on the item
# use_on route, which vanilla's isSecondaryUseActive gate leaves to the item).
#
# Setup: a smelter at 0,64,0 facing north, a basic chemical tank at 4,64,0 (a
# real mod block entity with no ejector), a crafting table at 8,64,0, and the
# player working from the south side with a mekanism:configurator in hand.
#
# K0 (the recipe): the carried configurator recipe (2 iron + osmium + redstone)
#    crafts in a real table with its declared id and count, the grid empties,
#    the redstone is consumed; a dirt-for-osmium control leaves the result
#    empty.
# K1 (plain click): `ctl interact 0 64 0 south` on the smelter - the saved map
#    parses `south: "output"`.
# K2 (second click): the map parses `south: "none"`.
# K3 (sneak click): `ctl interact 0 64 0 south --sneak` - `machine_eject` is on
#    and `/mekanism info` names the eject.
# K4 (the route binds): a third plain click (south output again), a chest on
#    the south face, one iron ore and 20,000 FE: the chest parses the smelted
#    ingot and the machine's output slot is empty.
# K5 (control, no ejector): the same clicks on the chemical tank write no
#    machine_eject/machine_eject_sides.
#
# SELFTEST=configurator inverts K1's read (expects none after the first click)
# and fails with EXIT:1 when the click really set output - the inverted
# assertion fails exactly because the feature works.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-configurator.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-configurator.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismConfigurator

ctl() { "$CTL" --socket "$SOCK" "$@"; }
end() { ctl command "execute in minecraft:the_end run $1"; }
say() { ctl chat "/$1" >/dev/null; }
fail() { echo "FAIL: $*"; exit 1; }
cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    echo "EXIT:$status"
}
trap cleanup EXIT

cd "$SCRATCH"
rm -f "$SOCK"
args=(--game "$GAME" --world "$WORLD_NOW" --seed 20261105 --creative --offscreen --wait)
if [ -n "$RES" ]; then args+=(--resources "$RES"); fi
"$CTL" --socket "$SOCK" launch "${args[@]}" >/dev/null
ctl wait-ready 120 >/dev/null
ctl wait 40 >/dev/null
end "tp @s 0.5 64 2.5 180 15" >/dev/null
for _ in $(seq 1 120); do
    ctl wait 5 >/dev/null
    [ "$(ctl block 0 63 0 | jq -r '.loaded // false')" = true ] && break
done
end "fill -8 63 -8 26 84 30 minecraft:stone" >/dev/null
end "fill -8 64 -8 26 84 30 minecraft:air" >/dev/null
end "kill @e[type=!player]" >/dev/null
end "difficulty peaceful" >/dev/null
end "gamerule doMobSpawning false" >/dev/null
ctl wait 20 >/dev/null
wait_ticks() { local n=$1; while [ "$n" -gt 0 ]; do ctl wait 10 >/dev/null; n=$((n - 10)); done; }
# Screenshots are part of this same leg (owner ruling 2026-12-16): the
# hosted workflow exports SHOT_DIR and mirrors the frames for read-open.
shot() { # shot NAME
    [ -n "${SHOT_DIR:-}" ] || return 0
    mkdir -p "$SHOT_DIR"
    if ctl screenshot "$SHOT_DIR/$1.png" >/dev/null 2>&1; then
        echo "  screenshot: $SHOT_DIR/$1.png"
    else
        echo "  screenshot $1 failed (no frame)"
    fi
}
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
info_once() { # info_once X Y Z BLOCK_ID
    local before after line=""
    before=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "mekanism info $1 $2 $3" >/dev/null
    for _ in $(seq 1 40); do
        ctl wait 4 >/dev/null
        after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$after" in ''|*[!0-9]*) after=0 ;; esac
        if [ "$after" -gt "$before" ]; then
            sleep 0.2
            line=$(grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_items() { # expect_items X Y Z NEEDLE
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(block_data "$1" "$2" "$3" Items)
        case "$line" in
            *"$4"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).Items: $line"
    [ "$ok" = 1 ] || fail "expected Items at $1,$2,$3 to contain $4, got '$line'"
}
SMELTER=mekanism:energized_smelter
CHEST=minecraft:chest
TANK=mekanism:basic_chemical_tank
TABLE_X=8
TABLE_Y=64
TABLE_Z=0

# Click one face: echo the ctl reply, then let the interaction settle.
click() { # click X Y Z FACE [--sneak]
    local reply
    reply=$(ctl interact "$@" 2>&1 | head -c 400 || true)
    echo "  interact $*: $reply"
    ctl wait 5 >/dev/null
}

# --- the crafting table helpers (the craft_check.py shape) ----------------
table_slots() { ctl screen | jq -c '.slots'; }
find_slot() { table_slots | jq -r --arg item "$1" '[.[] | select(.item == $item)][0].slot'; }
place_in() { # place_in ITEM TARGET_SLOT
    local slot
    slot=$(find_slot "$1")
    [ -n "$slot" ] && [ "$slot" != "null" ] || fail "no $1 in the open table"
    ctl click-slot "$slot" >/dev/null; ctl wait 1 >/dev/null
    ctl click-slot "$2" right >/dev/null; ctl wait 1 >/dev/null
    ctl click-slot "$slot" >/dev/null; ctl wait 1 >/dev/null
}
result_slot() { table_slots | jq -c '[.[] | select(.slot == 200)][0]'; }
grid_is_empty() {
    table_slots | jq -e '[.[] | select(.slot >= 100 and .slot <= 108) | select(.item != null)] | length == 0' >/dev/null
}
setup_table() { # setup_table INGREDIENTS("item n" ...)
    ctl close >/dev/null 2>&1 || true
    ctl wait 4 >/dev/null
    ctl command "execute in minecraft:the_end run setblock $TABLE_X $TABLE_Y $TABLE_Z minecraft:air" >/dev/null
    ctl command "execute in minecraft:the_end run setblock $TABLE_X $TABLE_Y $TABLE_Z minecraft:crafting_table" >/dev/null
    ctl wait 2 >/dev/null
    ctl command "tp @s $((TABLE_X - 1)).5 $TABLE_Y $((TABLE_Z)).5" >/dev/null
    ctl wait 3 >/dev/null
    ctl command "clear @s" >/dev/null
    local pair item n
    for pair in "$@"; do
        item=${pair% *}; n=${pair#* }
        ctl give "$item" "$n" >/dev/null
    done
    ctl wait 3 >/dev/null
    ctl interact "$TABLE_X" "$TABLE_Y" "$TABLE_Z" >/dev/null
    ctl wait 5 >/dev/null
}

echo "== K0: the carried Configurator recipe crafts in a real table =="
setup_table "minecraft:iron_ingot 2" "mekanism:ingot_osmium 1" "minecraft:redstone 1"
place_in minecraft:iron_ingot 100
place_in minecraft:iron_ingot 101
place_in mekanism:ingot_osmium 104
place_in minecraft:redstone 107
got=$(result_slot)
echo "  configurator -> $got"
[ "$(printf '%s' "$got" | jq -r '.item // empty')" = "mekanism:configurator" ] || fail "the configurator recipe left $got"
ctl click-slot 200 shift >/dev/null
ctl wait 4 >/dev/null
grid_is_empty || fail "the crafting grid still holds ingredients after the configurator craft"
ctl close >/dev/null 2>&1 || true
ctl wait 3 >/dev/null
left=$(ctl inventory | jq -r '.counts["minecraft:redstone"] // 0')
[ "$left" = 0 ] || fail "the redstone was not consumed ($left left)"
made=$(ctl inventory | jq -r '.counts["mekanism:configurator"] // 0')
[ "$made" -ge 1 ] || fail "the crafted configurator did not reach the inventory"
echo "  crafted 1 mekanism:configurator, grid empty, redstone consumed"
setup_table "minecraft:iron_ingot 2" "minecraft:dirt 1" "minecraft:redstone 1"
place_in minecraft:iron_ingot 100
place_in minecraft:iron_ingot 101
place_in minecraft:dirt 104
place_in minecraft:redstone 107
got=$(result_slot)
echo "  dirt-for-osmium control -> $got"
[ "$(printf '%s' "$got" | jq -r '.item // empty')" = "" ] || fail "the wrong-ingredient control crafted $got"
ctl close >/dev/null 2>&1 || true
ctl wait 3 >/dev/null

echo "== K-setup: the smelter, the tank and the held configurator =="
end "setblock 0 64 0 $SMELTER[facing=north]" >/dev/null
end "setblock 4 64 0 $TANK" >/dev/null
# The End podium's wall torches sit around the exit portal at 0,64,0; clear the
# line of sight the click needs (the arena fill leaves some podium blocks).
echo "  block 0,64,1 before the clear: $(ctl block 0 64 1 | jq -c '.block.block // .block // empty' 2>/dev/null || true)"
end "setblock 0 64 1 minecraft:air" >/dev/null
end "setblock 0 64 -1 minecraft:air" >/dev/null
end "setblock 4 64 1 minecraft:air" >/dev/null
ctl wait 5 >/dev/null
end "tp @s 0.5 64 2.5 180 15" >/dev/null
ctl wait 5 >/dev/null
ctl command "clear @s" >/dev/null
ctl command "item replace entity @s hotbar.0 with mekanism:configurator" >/dev/null
ctl wait 5 >/dev/null
ctl select 1 >/dev/null || fail "selecting the configurator in hotbar slot 1 failed"
ctl wait 5 >/dev/null
held=$(ctl inventory | jq -c '.held // empty' 2>/dev/null || true)
echo "  held: $held"

echo "== K1: a plain Configurator click sets the clicked side output =="
click 0 64 0 south
map=$(block_data 0 64 0 machine_eject_sides)
echo "  data(0,64,0).machine_eject_sides: $map"
if [ "$SELFTEST" = "configurator" ]; then
    case "$map" in
        *'south: "none"'*) echo "  selftest: the first read is none - the inverted assertion would pass"; exit 0 ;;
    esac
    fail "selftest: the inverted read expected south none after the first click, but it read '$map' - the configurator works, so the inverted assertion fails as required"
fi
case "$map" in
    *'south: "output"'*) ;;
    *) fail "expected the saved map to hold south: \"output\", got '$map'" ;;
esac

echo "== K2: a second click cycles it to none =="
click 0 64 0 south
map=$(block_data 0 64 0 machine_eject_sides)
echo "  data(0,64,0).machine_eject_sides: $map"
case "$map" in
    *'south: "none"'*) ;;
    *) fail "expected the saved map to hold south: \"none\", got '$map'" ;;
esac

echo "== K3: a sneak click flips the eject switch, and info agrees =="
click 0 64 0 south --sneak
eject=$(block_data 0 64 0 machine_eject)
echo "  data(0,64,0).machine_eject: $eject"
case "$eject" in
    *1b*) ;;
    *) fail "expected the sneak click to turn machine_eject on, got '$eject'" ;;
esac
info=$(info_once 0 64 0 "$SMELTER")
echo "  info(0,64,0): $info"
case "$info" in
    *", eject"*) ;;
    *) fail "expected /mekanism info to name the eject, got '$info'" ;;
esac

echo "== K4: the configured output side carries the smelted ingot =="
click 0 64 0 south
map=$(block_data 0 64 0 machine_eject_sides)
echo "  data(0,64,0).machine_eject_sides: $map"
case "$map" in
    *'south: "output"'*) ;;
    *) fail "expected the third click to set south output again, got '$map'" ;;
esac
end "setblock 0 64 1 $CHEST" >/dev/null
ctl wait 5 >/dev/null
say "mekanism energy 20000 0 64 0" >/dev/null
ctl wait 5 >/dev/null
say "mekanism item insert-side up 1 minecraft:iron_ore 0 64 0" >/dev/null
wait_ticks 260
out=$(block_data 0 64 0 'Items[{Slot:2b}]')
echo "  data(0,64,0).Items[{Slot:2b}]: $out"
case "$out" in
    *iron_ingot*) fail "the eject left the smelted stack in the machine's output slot: '$out'" ;;
esac
expect_items 0 64 1 iron_ingot
echo "  the south chest parsed the ingot, the machine output empty"
shot configurator

echo "== K5: control - the same clicks on a non-ejector block write nothing =="
end "tp @s 4.5 64 2.5 180 15" >/dev/null
ctl wait 5 >/dev/null
click 4 64 0 south
click 4 64 0 south --sneak
tank=$(block_data 4 64 0 machine_eject_sides)
tank_eject=$(block_data 4 64 0 machine_eject)
echo "  data(4,64,0).machine_eject_sides: $tank"
echo "  data(4,64,0).machine_eject: $tank_eject"
case "$tank" in
    *output*|*none*|*input*) fail "a non-ejector block took a side map: '$tank'" ;;
esac
case "$tank_eject" in
    *1b*) fail "a non-ejector block took an eject switch: '$tank_eject'" ;;
esac

echo "PASS: the Configurator crafts, cycles a machine's eject side (output then none), a sneak click flips its eject switch with /mekanism info agreeing, the configured side carries the smelted ingot into the chest, and a non-ejector block takes neither setting"
