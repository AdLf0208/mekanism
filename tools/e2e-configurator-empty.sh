#!/usr/bin/env bash
# Bounded in-game leg for slice 64: the Configurator's EMPTY mode on the
# shipped machines (upstream ItemConfigurator.useOn's EMPTY branch: every
# non-empty slot of a machine inventory is dropped at the clicked side and set
# empty; the mode is saved on the held stack's `mekanism:configurator_mode`
# component, set here through `/mekanism configurator mode <mode>` - the
# harness stand-in for upstream's radial menu this port has no screen for).
#
# Setup: a smelter at 0,64,0 facing north, a basic chemical tank at 4,64,0
# (a mod block entity with no item inventory - the control), a hopper under
# the click drop cell (0,63,1) as the drop oracle (only item entities can
# enter it), and the player working around the smelter with a
# mekanism:configurator in hand. The click is made from 4.5 blocks out so the
# player's pickup area (its box inflated by 1) cannot reach the drops.
#
# E0: `/mekanism configurator mode empty` answers "configurator: mode empty".
# E1: one ore in the smelter, no energy: an empty-mode click drops it and the
#     hopper parses exactly one iron ore; the machine's Items are gone.
# E2: one smelted ingot (10,000 FE + one ore, waited out): an empty-mode click
#     drops it and the hopper's second slot parses exactly one iron ingot.
# E3: one ore and one ingot at once: the click drops both and the hopper's two
#     stacks parse two of each - every non-empty slot, not one.
# E4 (control, items mode): the refilled machine clicked in items mode keeps
#     both stacks and the hopper gains nothing.
# E5 (control, no inventory): the same empty click on the chemical tank
#     changes nothing and drops nothing.
#
# SELFTEST=empty inverts E1's hopper read (it expects the hopper to stay
# empty) and fails with EXIT:1 when the click really dropped the ore - the
# inverted assertion fails exactly because the feature works.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-configurator-empty.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-configurator-empty.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismConfiguratorEmpty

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
end "tp @s 0.5 64 4.5 180 15" >/dev/null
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
wait_ticks() { local n=$1; while [ "$n" -gt 0 ]; do ctl wait 10 >/dev/null; n=$((n - 10)); done; }
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
# One /mekanism command whose chat answer is waited for by its prefix.
chat_once() { # chat_once PREFIX -- FULL_COMMAND_AFTER_SLASH...
    local prefix=$1
    shift 2
    local before after line=""
    before=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "$*" >/dev/null
    for _ in $(seq 1 200); do
        ctl wait 4 >/dev/null
        after=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$after" in ''|*[!0-9]*) after=0 ;; esac
        if [ "$after" -gt "$before" ]; then
            sleep 0.2
            line=$(grep -aE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_chat() { # expect_chat PREFIX TEXT -- CMD...
    local prefix=$1 want=$2 line
    shift 3
    line=$(chat_once "$prefix" -- "$@")
    echo "  $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /$* to say '$want', got '$line'" ;;
    esac
}
# The port's own /mekanism info readout of a machine, waited for by prefix.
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
mode_once() { # mode_once MODE - set the held configurator's mode, echo its answer
    local before after line="" tag="configurator: "
    before=$(grep -acF "[CHAT] $tag" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "mekanism configurator mode $1" >/dev/null
    for _ in $(seq 1 40); do
        ctl wait 4 >/dev/null
        after=$(grep -acF "[CHAT] $tag" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$after" in ''|*[!0-9]*) after=0 ;; esac
        if [ "$after" -gt "$before" ]; then
            sleep 0.2
            line=$(grep -aF "[CHAT] $tag" "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
# Click one face: echo the ctl reply, then let the interaction settle. The
# End's win screen blocks every interact until dismissed (slice 63).
click() { # click X Y Z FACE [--sneak]
    local reply
    ctl close >/dev/null 2>&1 || true
    reply=$(ctl interact "$@" 2>&1 | head -c 400 || true)
    echo "  interact $*: $reply"
    ctl wait 5 >/dev/null
}
# The hopper under the drop cell: one slot's parsed NBT.
hopper_slot() { block_data 0 63 1 "Items[{Slot:${1}b}]"; }
# Wait up to 100 ticks for the hopper slot to contain NEEDLE.
expect_hopper() { # expect_hopper SLOT NEEDLE
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(hopper_slot "$1")
        case "$line" in
            *"$2"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  hopper Items[{Slot:${1}b}]: $line"
    [ "$ok" = 1 ] || fail "expected the hopper slot $1 to hold $2, got '$line'"
}
# Wait up to 100 ticks for slot SLOT to hold COUNT of NEEDLE: the dropped
# stacks land in the hopper a few ticks after the click and merge into the
# stack already there, so an immediate read races the item entity (run
# 50724819659 read the ingot at count 1 and failed).
expect_hopper_count() { # expect_hopper_count SLOT NEEDLE COUNT
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(hopper_slot "$1")
        if printf '%s' "$line" | grep -Eq "count: $3, Slot: [0-9]+b, id: \"[^\"]*$2\""; then
            ok=1; break
        fi
        ctl wait 5 >/dev/null
    done
    echo "  hopper Items[{Slot:${1}b}]: $line"
    [ "$ok" = 1 ] || fail "expected the hopper slot $1 to hold $3 of $2, got '$line'"
}
# A dropped stack is not guaranteed to stay above the hopper: `Block.popResource`
# spawns it with random motion, and the hopper only sucks inside its own block
# column (`Hopper.SUCK_AABB` + the pin's ItemColumns::may_reach), so a stack can
# bounce into a neighbouring column and never be collected - the second E3 stack
# was lost that way in runs 50835136276 and 50931521464 while the machine had
# really been emptied. Count the hopper plus every dropped item entity within 8
# blocks instead, so the oracle proves the drop happened wherever it landed.
hopper_count() { # hopper_count NEEDLE
    block_data 0 63 1 Items | grep -o '{[^}]*}' | grep -F "$1" \
        | sed -E 's/.*count: ([0-9]+).*/\1/' | awk '{s += $1} END {print s + 0}' || true
}
item_entity_count() { # item_entity_count NEEDLE
    local json='{"entities": []}'
    json=$(ctl entities 8 minecraft:item 2>/dev/null) || json='{"entities": []}'
    printf '%s' "$json" \
        | jq --arg n "$1" '[.entities[]? | select(.kind == "item" and .item.item == $n) | .item.count] | add // 0' \
        || echo 0
}
dropped_count() { # dropped_count NEEDLE - hopper total + dropped item entities
    local in_hopper in_world
    in_hopper=$(hopper_count "$1")
    in_world=$(item_entity_count "$1")
    echo $((in_hopper + in_world))
}
expect_dropped_at_least() { # expect_dropped_at_least NEEDLE COUNT
    local needle=$1 want=$2 have=0
    for _ in $(seq 1 40); do
        have=$(dropped_count "$needle")
        [ "$have" -ge "$want" ] && break
        ctl wait 5 >/dev/null
    done
    echo "  $needle dropped (hopper + item entities): $have (want >= $want)"
    [ "$have" -ge "$want" ] \
        || fail "expected at least $want of $needle dropped (hopper + item entities), got $have"
}
# Wait up to 60 ticks for the machine's slots to parse empty.
expect_cleared() { # expect_cleared X Y Z
    local line="" ok=0
    for _ in $(seq 1 12); do
        line=$(block_data "$1" "$2" "$3" Items)
        case "$line" in
            *minecraft:*) ;;
            *) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).Items: $line"
    [ "$ok" = 1 ] || fail "expected the machine at $1,$2,$3 to be emptied, got '$line'"
}
expect_machine() { # expect_machine X Y Z NEEDLE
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
TANK=mekanism:basic_chemical_tank

echo "== E-setup: the smelter, the tank, the drop hopper and the held configurator =="
end "setblock 0 64 0 $SMELTER[facing=north]" >/dev/null
end "setblock 4 64 0 $TANK" >/dev/null
# The hopper under the drop cell is the oracle: only item entities can enter it.
end "setblock 0 63 1 minecraft:hopper" >/dev/null
# The End podium's wall torches sit around the exit portal at 0,64,0; clear the
# lines of sight and the drop cell the clicks need (south = 0,64,1).
end "setblock 1 64 0 minecraft:air" >/dev/null
end "setblock 0 64 1 minecraft:air" >/dev/null
end "setblock 4 64 1 minecraft:air" >/dev/null
ctl wait 5 >/dev/null
end "tp @s 0.5 64 4.5 180 15" >/dev/null
ctl wait 5 >/dev/null
ctl command "clear @s" >/dev/null
ctl command "item replace entity @s hotbar.0 with mekanism:configurator" >/dev/null
ctl wait 5 >/dev/null
ctl select 1 >/dev/null || fail "selecting the configurator in hotbar slot 1 failed"
ctl wait 5 >/dev/null
held=$(ctl inventory | jq -c '.held // empty' 2>/dev/null || true)
echo "  held: $held"

echo "== E0: the saved mode on the stack is set to empty =="
answer=$(mode_once empty)
echo "  /mekanism configurator mode empty: $answer"
case "$answer" in
    *"configurator: mode empty"*) ;;
    *) fail "expected the mode command to answer 'configurator: mode empty', got '$answer'" ;;
esac

echo "== E1: one ore, no energy - the empty click drops it into the hopper =="
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 0 64 0
expect_machine 0 64 0 iron_ore
click 0 64 0 south
expect_cleared 0 64 0
if [ "$SELFTEST" = "empty" ]; then
    # The inverted read must settle first: an empty hopper right after the
    # click is not evidence, an empty hopper after 100 ticks is.
    line=""
    for _ in $(seq 1 20); do
        line=$(hopper_slot 0)
        case "$line" in
            *iron_ore*) break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  hopper Items[{Slot:0b}] (inverted read): $line"
    case "$line" in
        *iron_ore*) fail "selftest: the inverted read expected the smelter to keep its ore and the hopper to stay empty, but the hopper caught it - the EMPTY mode works, so the inverted assertion fails as required" ;;
    esac
    echo "  selftest: the hopper stayed empty - the inverted assertion would pass"
    exit 0
fi
expect_hopper 0 iron_ore
shot configurator-empty

echo "== E2: one smelted ingot - the empty click drops it into the hopper =="
expect_chat "Energy set to" "Energy set to 10000 FE." -- mekanism energy 10000 0 64 0
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 0 64 0
wait_ticks 240
expect_machine 0 64 0 iron_ingot
click 0 64 0 south
expect_cleared 0 64 0
expect_hopper 1 iron_ingot

echo "== E3: one ore and one ingot at once - every non-empty slot is dropped =="
expect_chat "Energy set to" "Energy set to 10000 FE." -- mekanism energy 10000 0 64 0
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 0 64 0
wait_ticks 240
expect_machine 0 64 0 iron_ingot
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 0 64 0
expect_machine 0 64 0 iron_ore
info=$(info_once 0 64 0 "$SMELTER")
echo "  info(0,64,0): $info"
case "$info" in
    *"input minecraft:iron_ore"*) ;;
    *) fail "expected /mekanism info to read the iron ore in the input, got '$info'" ;;
esac
case "$info" in
    *"output minecraft:iron_ingot"*) ;;
    *) fail "expected /mekanism info to read the iron ingot in the output, got '$info'" ;;
esac
ore_before=$(dropped_count minecraft:iron_ore)
ingot_before=$(dropped_count minecraft:iron_ingot)
echo "  dropped before the click: iron_ore=$ore_before iron_ingot=$ingot_before"
click 0 64 0 south
expect_cleared 0 64 0
info=$(info_once 0 64 0 "$SMELTER")
echo "  info(0,64,0): $info"
case "$info" in
    *"input empty x0"*) ;;
    *) fail "expected /mekanism info to read the input empty, got '$info'" ;;
esac
case "$info" in
    *"output empty x0"*) ;;
    *) fail "expected /mekanism info to read the output empty, got '$info'" ;;
esac
# Slice 69: a dropped stack can bounce off the drop cell and never be
# collected - the second E3 stack was lost that way in runs 50835136276 and
# 50931521464 while the machine had really been emptied. Park every dropped
# item on the hopper's mouth so its pull is deterministic, and print the
# hopper/entities split for the record.
end "tp @e[type=minecraft:item] 0.5 64.5 1.5" >/dev/null
wait_ticks 40
echo "  dropped after the click: iron_ore hopper=$(hopper_count minecraft:iron_ore) entities=$(item_entity_count minecraft:iron_ore); iron_ingot hopper=$(hopper_count minecraft:iron_ingot) entities=$(item_entity_count minecraft:iron_ingot)"
expect_dropped_at_least minecraft:iron_ore $((ore_before + 1))
expect_dropped_at_least minecraft:iron_ingot $((ingot_before + 1))

echo "== E4: control - an items-mode click leaves the refilled slots untouched =="
expect_chat "Energy set to" "Energy set to 10000 FE." -- mekanism energy 10000 0 64 0
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 0 64 0
wait_ticks 240
expect_machine 0 64 0 iron_ingot
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 0 64 0
answer=$(mode_once items)
echo "  /mekanism configurator mode items: $answer"
click 0 64 0 south
kept=$(block_data 0 64 0 Items)
echo "  data(0,64,0).Items after the items click: $kept"
case "$kept" in
    *iron_ore*) ;;
    *) fail "the items-mode click emptied the input ore: '$kept'" ;;
esac
case "$kept" in
    *iron_ingot*) ;;
    *) fail "the items-mode click emptied the output ingot: '$kept'" ;;
esac
line=$(hopper_slot 0)
echo "  hopper Items[{Slot:0b}] after the items click: $line"
case "$line" in
    *"count: 2"*) ;;
    *) fail "the items-mode click changed the hopper's ore stack: '$line'" ;;
esac

echo "== E5: control - the same empty click on a block with no item inventory does nothing =="
answer=$(mode_once empty)
end "tp @s 4.5 64 4.5 180 15" >/dev/null
ctl wait 5 >/dev/null
tank_before=$(ctl block 4 64 0 | jq -c '.state // empty' 2>/dev/null || true)
ctl close >/dev/null 2>&1 || true
reply=$(ctl interact 4 64 0 south 2>&1 | head -c 400 || true)
echo "  interact 4 64 0 south: $reply"
ctl wait 10 >/dev/null
tank_after=$(ctl block 4 64 0 | jq -c '.state // empty' 2>/dev/null || true)
[ "$tank_before" = "$tank_after" ] || fail "the tank's state changed: '$tank_before' -> '$tank_after'"
line=$(hopper_slot 0)
echo "  hopper Items[{Slot:0b}] after the tank click: $line"
case "$line" in
    *"count: 2"*) ;;
    *) fail "the empty click on the tank changed the hopper: '$line'" ;;
esac

echo "PASS: the Configurator's saved empty mode drops every non-empty machine slot at the clicked side (the hopper under the drop cell plus the dropped item entities parse each stack, one slot at a time and two at once) and the slots parse empty, while the items mode leaves the same slots untouched and a block with no item inventory is untouched"
