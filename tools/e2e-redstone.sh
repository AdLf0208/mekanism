#!/usr/bin/env bash
# Bounded in-game leg for slice 45: redstone control modes on the
# Chemical Crystallizer + per-face item side configuration on the
# Energized Smelter (command fallbacks for upstream's GUI tab/buttons
# — the pin has no custom-screen surface, slice 43 gate verdict).
#
# R1 (high/no signal): the operation HOLDS — two info windows 60
# ticks apart are byte-identical (80000 FE, progress 0/200, tank
# 1000). Placing a redstone block beside it lets exactly one charged
# operation run (energy 0, tank 800).
# R2 (disabled/no signal): always-active runs the same exact
# operation with no signal present (energy 0, tank 800 again).
# R3 (low/signal): with a redstone block beside it the operation
# holds frozen; removing the block lets the exact operation run
# (tank 1800 -> 1600).
# I (smelter items): unconfigured east insert lands 5 iron ore;
# blocked east insert moves 0 (slot unchanged parsed 5/64) while
# open west lands 5; reopened east lands 5 more (15/64).
#
# SELFTEST=redstone flips R1's frozen assertion and I's blocked
# assertion (each expects the transfer to happen): FAIL + EXIT:1
# naming the observed line.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-redstone.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-redstone.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismRedstone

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
end "tp @s 0.5 64 3.5" >/dev/null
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

# One `[CHAT] PREFIX` answer line, sent once and waited on by
# log-line count (a moving command must never be retried).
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
expect_chem() { expect_chat "chemical: " "$1" -- mekanism chemical "${@:3}"; }
expect_side() { expect_chat "side: " "$1" -- mekanism side "${@:3}"; }
info_once() { # info_once X Y Z BLOCK_ID
    local before_after
    before_after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    local before=${before_after:-0}
    say "mekanism info $1 $2 $3" >/dev/null
    ctl wait 4 >/dev/null
    sleep 0.5
    local line=""
    local after
    after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$after" in ''|*[!0-9]*) after=0 ;; esac
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    if [ "$after" -gt "$before" ]; then
        line=$(grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
    fi
    if [ -z "$line" ]; then
        line=$(ctl messages 2>/dev/null | jq -r --arg p "$4: " '.chat[]? | select(startswith($p))' 2>/dev/null | head -1 || true)
    fi
    printf '%s' "$line"
}
expect_contains() { # expect_contains X Y Z BLOCK_ID TEXT
    local line="" ok=0
    for _ in $(seq 1 30); do
        line=$(info_once "$1" "$2" "$3" "$4")
        case "$line" in
            *"$5"*) ok=1; break ;;
        esac
    done
    echo "  info($1,$2,$3): $line"
    [ "$ok" = 1 ] || fail "expected /mekanism info at $1,$2,$3 to say '$5', got '$line'"
}
# Two info windows 60 ticks apart must be byte-identical (held).
frozen_window() { # frozen_window X Y Z BLOCK_ID MUST_CONTAIN
    local l1 l2
    l1=$(info_once "$1" "$2" "$3" "$4")
    echo "  window1: $l1"
    ctl wait 60 >/dev/null
    l2=$(info_once "$1" "$2" "$3" "$4")
    echo "  window2: $l2"
    if [ "$SELFTEST" = "redstone" ]; then
        case "$l2" in
            *"progress 1/200"*) ;;
            *) fail "selftest: expected the operation to run with no signal in high mode, but observed '$l2' (frozen: 80000 FE, progress 0/200)" ;;
        esac
    fi
    case "$l1" in
        *"$5"*) ;;
        *) fail "window1 missing '$5': '$l1'" ;;
    esac
    [ "$l1" = "$l2" ] || fail "operation not frozen: window1 '$l1' != window2 '$l2'"
}
CRYSTAL=mekanism:chemical_crystallizer
SMELTER=mekanism:energized_smelter
CLEAN=mekanism:clean_copper
ORE=minecraft:iron_ore

echo "== R1: high mode with no signal holds the operation frozen; signal runs exactly one operation =="
end "setblock 0 64 0 $CRYSTAL" >/dev/null
ctl wait 10 >/dev/null
expect_chat "redstone: " "redstone: mode set to high" -- mekanism redstone high 0 64 0
expect_contains 0 64 0 "$CRYSTAL" "redstone high"
expect_chem "inserted 1000 $CLEAN into $CRYSTAL (1000/10000)" -- insert 1000 $CLEAN 0 64 0
expect_chat "Energy set to" "Energy set to 80000 FE." -- mekanism energy 80000 0 64 0
frozen_window 0 64 0 "$CRYSTAL" "80000/160000 FE, progress 0/200, input $CLEAN x1000"
echo "  frozen windows byte-identical parsed (80000 FE held, progress 0/200, tank 1000)"
end "setblock 1 64 0 minecraft:redstone_block" >/dev/null
wait_ticks 230
expect_contains 0 64 0 "$CRYSTAL" "0/160000 FE, progress 0/200, input $CLEAN x800"
echo "  with signal: exactly one 200-tick operation spent the charged 80000 FE and 200 units (tank 800 parsed)"

echo "== R2: disabled (always-active) runs the exact operation with no signal =="
end "setblock 1 64 0 minecraft:air" >/dev/null
ctl wait 5 >/dev/null
expect_chat "redstone: " "redstone: mode set to disabled" -- mekanism redstone disabled 0 64 0
line=$(info_once 0 64 0 "$CRYSTAL")
echo "  info after disabling: $line"
case "$line" in
    *", redstone "*) fail "disabled mode still reported in info: '$line'" ;;
esac
expect_chem "inserted 200 $CLEAN into $CRYSTAL (1000/10000)" -- insert 200 $CLEAN 0 64 0
expect_chat "Energy set to" "Energy set to 80000 FE." -- mekanism energy 80000 0 64 0
wait_ticks 230
expect_contains 0 64 0 "$CRYSTAL" "0/160000 FE, progress 0/200, input $CLEAN x800"
echo "  always-active with no signal ran the exact operation (80000 FE spent, tank 800 parsed)"

echo "== R3: low mode holds under signal, runs when the signal goes =="
end "setblock 1 64 0 minecraft:redstone_block" >/dev/null
ctl wait 5 >/dev/null
expect_chat "redstone: " "redstone: mode set to low" -- mekanism redstone low 0 64 0
expect_contains 0 64 0 "$CRYSTAL" "redstone low"
expect_chem "inserted 1000 $CLEAN into $CRYSTAL (1800/10000)" -- insert 1000 $CLEAN 0 64 0
expect_chat "Energy set to" "Energy set to 80000 FE." -- mekanism energy 80000 0 64 0
frozen_window 0 64 0 "$CRYSTAL" "80000/160000 FE, progress 0/200, input $CLEAN x1800"
echo "  frozen under signal in low mode (byte-identical windows parsed)"
end "setblock 1 64 0 minecraft:air" >/dev/null
wait_ticks 230
expect_contains 0 64 0 "$CRYSTAL" "0/160000 FE, progress 0/200, input $CLEAN x1600"
echo "  signal removed: low mode ran the exact operation (80000 FE spent, tank 1600 parsed)"

echo "== I: smelter per-face item config gates external slot inserts =="
end "setblock 4 64 0 $SMELTER" >/dev/null
ctl wait 10 >/dev/null
expect_chat "item: " "inserted 5 $ORE into $SMELTER (5/64)" -- mekanism item insert-side east 5 $ORE 4 64 0
expect_side "side: item east blocked (1 blocked: [east])" -- item east blocked 4 64 0
expect_side "side: item blocked [east]" -- list 4 64 0
blocked_line=$(chat_once "item: " -- mekanism item insert-side east 5 $ORE 4 64 0)
echo "  item insert-side east 5: $blocked_line"
if [ "$SELFTEST" = "redstone" ]; then
    case "$blocked_line" in
        *"inserted 5 $ORE"*) ;;
        *) fail "selftest: expected the blocked east-face smelter insert to land 5 ore, but observed '$blocked_line' (slot unchanged)" ;;
    esac
fi
case "$blocked_line" in
    *"inserted 0 $ORE into $SMELTER (5/64)"*) ;;
    *) fail "expected the blocked east-face insert to move exactly nothing, got '$blocked_line'" ;;
esac
expect_chat "item: " "inserted 5 $ORE into $SMELTER (10/64)" -- mekanism item insert-side west 5 $ORE 4 64 0
echo "  blocked east inserted exactly 0 parsed (slot held 5/64); open west landed exactly 5 (10/64)"
expect_side "side: item east input (0 blocked: [])" -- item east input 4 64 0
expect_side "side: item blocked []" -- list 4 64 0
expect_chat "item: " "inserted 5 $ORE into $SMELTER (15/64)" -- mekanism item insert-side east 5 $ORE 4 64 0
echo "  east reopened parsed; east insert landed 5 more (15/64); blocked list empty parsed"

echo "PASS: redstone modes gate the crystallizer exactly (high holds frozen with no signal and runs one exact operation with signal, disabled always runs, low holds under signal) and the smelter's blocked item face refuses inserts (0 moved, slot unchanged) while open faces land parsed amounts"
