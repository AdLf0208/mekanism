#!/usr/bin/env bash
# Bounded in-game leg: the Thermal Evaporation Tower's variable-height
# multiblock formation (the jar's 4x3x4..4x18x4 cuboid) with free port
# placement, matched through the pin's Pattern/Legend API from the controller
# position.
#
# The jar (`EvaporationValidator` at v1.21.1-10.7.19.85): MIN_CUBOID (4,3,4),
# MAX_CUBOID (4,18,4); `fetchCuboid` fixes the width and the depth at four and
# bounds the height; every cuboid edge is a frame, every wall face is a casing
# (frame/valve/controller), the top corners are ignored and the inside is air.
#
# P1 (survive readout): a torch's default state at 0,64,0 over the stone
# floor parses `true`; with the floor block removed it parses `false`.
# P2 (formed): a 4x5x4 tower at 0,64,0 with the controller on the WEST wall
# (0,65,1) and a valve on the EAST wall (3,65,1), asked at the controller,
# parses `evap: matched=1 origin=0,64,0 height=5`.
# P3 (broken casing): one top-layer casing removed -> `evap: matched=0`.
# P4 (stub): a 4x2x4 tower -> `evap: matched=0` (below the minimum height).
# P5 (controller rule): the tower restored without its controller ->
# `evap: matched=0 ... (casing rules)`.
#
# SELFTEST=tower inverts P3 (expects the broken tower to still match) and
# must FAIL with EXIT:1.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-tower.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-tower.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismTower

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
end "tp @s 0.5 64 12.5 180 15" >/dev/null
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

pattern_once() { # pattern_once X Y Z - ask at a tower block position
    chat_once "evap:" -- mekanism pattern evap "$1" "$2" "$3"
}

# The 4x5x4 tower at 0,64,0: the shell in tower casings, the controller on
# the west wall (0,65,1), a valve on the east wall (3,65,1), the inside air,
# the top corners left air (they are ignored).
build_tower() {
    end "fill 0 64 0 3 64 3 mekanism:thermal_evaporation_block" >/dev/null
    for y in 65 66 67; do
        end "fill 0 $y 0 3 $y 0 mekanism:thermal_evaporation_block" >/dev/null
        end "fill 0 $y 3 3 $y 3 mekanism:thermal_evaporation_block" >/dev/null
        end "fill 0 $y 0 0 $y 3 mekanism:thermal_evaporation_block" >/dev/null
        end "fill 3 $y 0 3 $y 3 mekanism:thermal_evaporation_block" >/dev/null
        end "fill 1 $y 1 2 $y 2 minecraft:air" >/dev/null
    done
    end "fill 0 68 0 3 68 0 mekanism:thermal_evaporation_block" >/dev/null
    end "fill 0 68 3 3 68 3 mekanism:thermal_evaporation_block" >/dev/null
    end "fill 0 68 0 0 68 3 mekanism:thermal_evaporation_block" >/dev/null
    end "fill 3 68 0 3 68 3 mekanism:thermal_evaporation_block" >/dev/null
    end "setblock 0 68 0 minecraft:air" >/dev/null
    end "setblock 3 68 0 minecraft:air" >/dev/null
    end "setblock 0 68 3 minecraft:air" >/dev/null
    end "setblock 3 68 3 minecraft:air" >/dev/null
    end "fill 1 68 1 2 68 2 minecraft:air" >/dev/null
    end "setblock 0 65 1 mekanism:thermal_evaporation_controller" >/dev/null
    end "setblock 3 65 1 mekanism:thermal_evaporation_valve" >/dev/null
}

echo "== P1: the survival query - a torch survives on the solid floor, not over air =="
line=$(chat_once "survive:" -- mekanism survive minecraft:torch 0 64 0)
echo "  survive minecraft:torch 0 64 0: $line"
case "$line" in
    *"true"*) ;;
    *) fail "expected the torch to survive on the stone floor, got '$line'" ;;
esac
end "setblock 0 63 0 minecraft:air" >/dev/null
line=$(chat_once "survive:" -- mekanism survive minecraft:torch 0 64 0)
echo "  survive minecraft:torch 0 64 0 (no floor): $line"
case "$line" in
    *"false"*) ;;
    *) fail "expected the torch not to survive over air, got '$line'" ;;
esac
end "setblock 0 63 0 minecraft:stone" >/dev/null

echo "== P2: the formed 4x5x4 tower matches from its controller, height 5 =="
build_tower
line=$(pattern_once 0 65 1)
echo "  pattern evap 0 65 1: $line"
case "$line" in
    *"matched=1 origin=0,64,0 height=5"*) ;;
    *) fail "expected the formed 4x5x4 tower to match at origin 0,64,0 with height 5, got '$line'" ;;
esac
shot tower-formed

echo "== P3: one missing top-layer casing breaks the match =="
end "setblock 1 68 0 minecraft:air" >/dev/null
line=$(pattern_once 0 65 1)
echo "  pattern evap 0 65 1 (missing top casing): $line"
if [ "$SELFTEST" = "tower" ]; then
    case "$line" in
        *"matched=1"*) ;;
        *) fail "selftest: expected the missing casing to still match, but got '$line'" ;;
    esac
fi
case "$line" in
    *"matched=0"*) ;;
    *) fail "the tower with a missing casing still matched: '$line'" ;;
esac
shot tower-broken

echo "== P4: a 4x2x4 stub is below the minimum height and does not match =="
end "fill 8 64 0 11 64 3 mekanism:thermal_evaporation_block" >/dev/null
end "fill 8 65 0 11 65 0 mekanism:thermal_evaporation_block" >/dev/null
end "fill 8 65 3 11 65 3 mekanism:thermal_evaporation_block" >/dev/null
end "fill 8 65 0 8 65 3 mekanism:thermal_evaporation_block" >/dev/null
end "fill 11 65 0 11 65 3 mekanism:thermal_evaporation_block" >/dev/null
end "setblock 8 65 1 mekanism:thermal_evaporation_controller" >/dev/null
line=$(pattern_once 8 65 1)
echo "  pattern evap 8 65 1 (4x2x4 stub): $line"
case "$line" in
    *"matched=0"*) ;;
    *) fail "a 4x2x4 stub matched: '$line'" ;;
esac
shot tower-stub

echo "== P5: a tower without its controller is refused by the casing rules =="
end "setblock 1 68 0 mekanism:thermal_evaporation_block" >/dev/null
end "setblock 0 65 1 mekanism:thermal_evaporation_block" >/dev/null
line=$(pattern_once 0 65 1)
echo "  pattern evap 0 65 1 (no controller): $line"
case "$line" in
    *"matched=0"*"casing rules"*) ;;
    *) fail "expected the controller-less tower to fail the casing rules, got '$line'" ;;
esac

echo "PASS: the tower formation follows the jar's cuboid - a 4x5x4 tower with the controller on the west wall parses matched=1 origin=0,64,0 height=5, one broken top-layer casing and a 4x2x4 stub parse matched=0, and a controller-less tower fails the casing rules"
