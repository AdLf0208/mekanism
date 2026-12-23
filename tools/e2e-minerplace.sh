#!/usr/bin/env bash
# Bounded in-game leg for slice 55: the Digital Miner's replacement
# placement and eject route (command fallback for upstream's GUI tabs -
# the pin has no custom-screen surface, slice 43 gate verdict).
#
# Setup mirrors the slice-42/54 digital-miner legs: miners at y=64 with
# radius 2, a one-id whitelist (minecraft:iron_ore), 5,000 FE in the
# buffer and one whitelisted iron ore inside the radius.
#
# P1 (replacement): miner A has `miner replace minecraft:cobblestone` and
# two cobblestone in its main slots; after it mines the ore, the world
# parses minecraft:cobblestone where the ore stood, its output slots parse
# the raw_iron drop plus one remaining cobblestone (one was spent) and its
# buffer dropped by exactly 1,000 FE.
# P2 (control, no replacement stack): miner B has the same replacement
# target but no matching stack: the ore stands and no FE is spent
# (upstream's requiresReplacement refusal).
# P3 (eject): miner C (facing north) has `miner eject on`: after it mines
# its ore the back chest at pos.z+1 parses the raw_iron stack after the
# eject delay, the front chest at pos.z-1 stays empty and C's output is
# empty.
# P4 (control, eject off): miner D keeps the drop in its slots and its
# back chest stays empty.
# P5/P6 (slice 69, survival): a torch replacement is placed on the solid
# floor at 10,64,0 but refused over air at 10,66,8 (LevelRef::can_survive).
#
# SELFTEST=minerplace flips P1's assertion (expects the ore to have been
# left standing): FAIL + EXIT:1 naming the observed block.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-minerplace.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-minerplace.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismMinerPlace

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
end "tp @s 0.5 64 3.5 180 15" >/dev/null
for _ in $(seq 1 120); do
    ctl wait 5 >/dev/null
    [ "$(ctl block 0 63 8 | jq -r '.loaded // false')" = true ] && break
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
            printf '%s' "$line"
            return
        fi
    done
    fail "no new '$prefix' answer after /$*"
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
miner_once() { # miner_once ARGS...
    local before line="" n
    before=$(grep -acE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
    say "mekanism miner $*" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        n=$(grep -acE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        case "$before" in ''|*[!0-9]*) before=0 ;; esac
        if [ "$n" -gt "$before" ]; then
            line=$(grep -aE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_miner() { # expect_miner TEXT -- ARGS...
    local want="$1" line
    shift 2
    line=$(miner_once "$@")
    echo "  miner $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism miner $* to say '$want', got '$line'" ;;
    esac
}
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
info_once() { # info_once X Y Z BLOCK_ID
    local before after line=""
    before=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "mekanism info $1 $2 $3" >/dev/null
    ctl wait 4 >/dev/null
    sleep 0.5
    after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$after" in ''|*[!0-9]*) after=0 ;; esac
    if [ "$after" -gt "$before" ]; then
        line=$(grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
    fi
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
refuse_items() { # refuse_items X Y Z NEEDLE
    local line
    line=$(block_data "$1" "$2" "$3" Items)
    echo "  data($1,$2,$3).Items: $line"
    case "$line" in
        *"$4"*) fail "expected Items at $1,$2,$3 NOT to contain $4, got '$line'" ;;
    esac
}
MINER=mekanism:digital_miner

# One miner's setup: place, radius, whitelist, energy. $1 x, $2 y, $3 z.
setup_miner() {
    end "setblock $1 $2 $3 $MINER[facing=north]" >/dev/null
    ctl wait 10 >/dev/null
    expect_miner "miner: radius set to 2" -- radius 2 "$1" "$2" "$3"
    expect_miner "miner: whitelist add minecraft:iron_ore (1 entries: minecraft:iron_ore)" -- whitelist add minecraft:iron_ore "$1" "$2" "$3"
    expect_chat "Energy set to" "Energy set to 5000 FE." -- mekanism energy 5000 "$1" "$2" "$3"
}

echo "== P1: replacement - a miner with the target and its stack places the block, keeps the drop =="
setup_miner 0 64 0
expect_miner "miner: replacement set to minecraft:cobblestone" -- replace minecraft:cobblestone 0 64 0
ctl command "data merge block 0 64 0 {Items:[{Slot:0b,id:\"minecraft:cobblestone\",count:2}]}" >/dev/null
end "setblock 2 64 0 minecraft:iron_ore" >/dev/null
wait_ticks 240
placed=$(block_name 2 64 0)
echo "  block(2,64,0): $placed"
if [ "$SELFTEST" = "minerplace" ]; then
    [ "$placed" = "minecraft:iron_ore" ] || fail "selftest: expected the replacement to leave the ore standing, but observed '$placed' at 2,64,0"
fi
[ "$placed" = "minecraft:cobblestone" ] || fail "the replacement was not placed at 2,64,0 (parsed '$placed')"
[ "$(fe_at 0 64 0)" = 4000 ] || fail "the miner did not spend exactly 1000 FE for one block (buffer $(fe_at 0 64 0) of 5000)"
expect_items 0 64 0 raw_iron
expect_items 0 64 0 cobblestone
info_line=$(info_once 0 64 0 "$MINER")
echo "  info(0,64,0): $info_line"
case "$info_line" in
    *", replace minecraft:cobblestone"*) ;;
    *) fail "the info line does not report the replacement target: '$info_line'" ;;
esac
echo "  mined ore replaced by cobblestone in the world, drop + remaining stack in slots, 5000 -> 4000 FE"
shot minerplace-placed

echo "== P2: control - a replacement target without its stack leaves the ore standing, spends nothing =="
setup_miner 0 64 8
expect_miner "miner: replacement set to minecraft:cobblestone" -- replace minecraft:cobblestone 0 64 8
end "setblock 2 64 8 minecraft:iron_ore" >/dev/null
wait_ticks 240
[ "$(block_name 2 64 8)" = "minecraft:iron_ore" ] || fail "the ore at 2,64,8 was mined with no replacement stack (now $(block_name 2 64 8))"
[ "$(fe_at 0 64 8)" = 5000 ] || fail "the miner spent FE without a replacement stack (buffer $(fe_at 0 64 8))"
refuse_items 0 64 8 raw_iron
echo "  ore standing, buffer still 5000, no drop in slots (the requiresReplacement refusal)"

echo "== P3: eject - the back chest takes the mined stack after the eject delay =="
setup_miner 0 64 16
expect_miner "miner: eject on" -- eject on 0 64 16
end "setblock 0 64 17 minecraft:chest" >/dev/null
end "setblock 0 64 15 minecraft:chest" >/dev/null
end "setblock 2 64 16 minecraft:iron_ore" >/dev/null
wait_ticks 260
expect_items 0 64 17 raw_iron
refuse_items 0 64 15 raw_iron
refuse_items 0 64 16 raw_iron
echo "  back chest parsed the drop, front chest empty, miner output empty"
shot miner-ejected

echo "== P4: control - eject off keeps the drop in the miner slots, the chest empty =="
setup_miner 0 64 24
expect_miner "miner: eject off" -- eject off 0 64 24
end "setblock 0 64 25 minecraft:chest" >/dev/null
end "setblock 2 64 24 minecraft:iron_ore" >/dev/null
wait_ticks 240
expect_items 0 64 24 raw_iron
refuse_items 0 64 25 raw_iron
echo "  drop kept in the miner slots, back chest empty"

echo "== P5: survival - the torch replacement is placed on the solid floor =="
setup_miner 8 64 0
expect_miner "miner: replacement set to minecraft:torch" -- replace minecraft:torch 8 64 0
ctl command "data merge block 8 64 0 {Items:[{Slot:0b,id:\"minecraft:torch\",count:2}]}" >/dev/null
end "setblock 10 64 0 minecraft:iron_ore" >/dev/null
wait_ticks 240
placed=$(block_name 10 64 0)
echo "  block(10,64,0): $placed"
[ "$placed" = "minecraft:torch" ] || fail "the torch replacement was not placed on the solid floor (parsed '$placed')"
expect_items 8 64 0 raw_iron
echo "  torch placed over the stone floor, drop kept in the slots"

echo "== P6: survival control - a torch replacement over air is refused =="
setup_miner 8 64 8
expect_miner "miner: replacement set to minecraft:torch" -- replace minecraft:torch 8 64 8
ctl command "data merge block 8 64 8 {Items:[{Slot:0b,id:\"minecraft:torch\",count:2}]}" >/dev/null
end "setblock 10 66 8 minecraft:iron_ore" >/dev/null
wait_ticks 240
placed=$(block_name 10 66 8)
echo "  block(10,66,8): $placed"
[ "$placed" = "minecraft:air" ] || fail "the torch replacement was placed where it cannot survive (parsed '$placed')"
expect_items 8 64 8 raw_iron
echo "  no torch over air, drop kept in the slots"

echo "PASS: replacement placement and the eject route run exactly (replacement placed with one stack spent and the drop kept, the no-stack control refusing to mine or spend, the eject chest taking the drop after the delay with the front chest and output empty, the eject-off control keeping it, the torch replacement placed only where it survives)"
