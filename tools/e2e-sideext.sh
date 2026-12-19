#!/usr/bin/env bash
# Bounded in-game leg for slice 44: side configuration extended per
# Part — the Chemical Crystallizer's chemical faces FIRST, then the
# Electrolytic Separator's and rotary Condensentrator's gas faces
# (command fallback for upstream's GUI side buttons — the pin has no
# custom-screen surface, slice 43 gate verdict).
#
# C (crystallizer): unconfigured east insert lands 1,000 clean copper;
# blocked east insert moves exactly 0 (held unchanged parsed) while
# open west lands 500; reopened east lands 250.
# S (separator): one charged operation makes 2 hydrogen in its left
# tank (no neighbours to push to); a blocked east face drains exactly
# 0 into the dropper (tank unchanged parsed) while open west drains 2.
# G (condensentrator): in gas-to-fluid mode a blocked east face
# inserts 0 water vapour while open west lands 500; back in
# fluid-to-gas mode the blocked east face drains 0 while open west
# drains exactly 250 into the dropper.
#
# SELFTEST=side-config flips C's blocked assertion (expects the
# blocked insert to land): FAIL + EXIT:1 naming the observed transfer.
#
# Uses the env block `launcher-game.sh env mekanism` exports (GAME,
# CTL, SOCK, E2E_TMP, RES) — under gh-slice.sh the workflow export.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-sideext.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-sideext.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismSideext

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
expect_fluid() { expect_chat "fluid: " "$1" -- mekanism fluid "${@:3}"; }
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
CRYSTAL=mekanism:chemical_crystallizer
SEPARATOR=mekanism:electrolytic_separator
COND=mekanism:rotary_condensentrator
DROPPER=mekanism:gauge_dropper
CLEAN=mekanism:clean_copper
VAPOUR=mekanism:water_vapor

echo "== C1: unconfigured crystallizer takes chemical through the east face =="
end "setblock 0 64 0 $CRYSTAL" >/dev/null
ctl wait 10 >/dev/null
expect_side "side: chemical blocked []" -- list 0 64 0
expect_chem "inserted 1000 $CLEAN into $CRYSTAL (1000/10000)" -- insert-side east 1000 $CLEAN 0 64 0
echo "  east-face insert landed parsed with no saved config"

echo "== C2: blocked east face moves nothing; open west face moves exactly 500 =="
expect_side "side: chemical east blocked (1 blocked: [east])" -- chemical east blocked 0 64 0
expect_side "side: chemical blocked [east]" -- list 0 64 0
expect_contains 0 64 0 "$CRYSTAL" "side-chemical blocked [east]"
blocked_line=$(chat_once "chemical: " -- mekanism chemical insert-side east 500 $CLEAN 0 64 0)
echo "  chemical insert-side east 500: $blocked_line"
if [ "$SELFTEST" = "side-config" ]; then
    # Flipped on purpose: the blocked face must NOT move chemical, so
    # expecting the insert to land fails naming the observed transfer.
    case "$blocked_line" in
        *"inserted 500 $CLEAN"*) ;;
        *) fail "selftest: expected the blocked east-face crystallizer insert to land 500 units, but observed '$blocked_line' (held unchanged)" ;;
    esac
fi
case "$blocked_line" in
    *"inserted 0 $CLEAN into $CRYSTAL (1000/10000)"*) ;;
    *) fail "expected the blocked east-face insert to move exactly nothing, got '$blocked_line'" ;;
esac
expect_chem "inserted 500 $CLEAN into $CRYSTAL (1500/10000)" -- insert-side west 500 $CLEAN 0 64 0
echo "  blocked east moved exactly 0 parsed (held 1000/10000); open west landed exactly 500 (1500/10000)"

echo "== C3: reopening east lets its inserts land again =="
expect_side "side: chemical east input (0 blocked: [])" -- chemical east input 0 64 0
expect_side "side: chemical blocked []" -- list 0 64 0
expect_chem "inserted 250 $CLEAN into $CRYSTAL (1750/10000)" -- insert-side east 250 $CLEAN 0 64 0
echo "  east reopened parsed; east insert landed 250 (1750/10000); blocked list empty parsed"

echo "== S1: separator makes 2 hydrogen; blocked east face drains 0, open west drains 2 =="
end "setblock 4 64 0 $SEPARATOR" >/dev/null
ctl wait 10 >/dev/null
expect_fluid "inserted 1000 minecraft:water into $SEPARATOR (1000/24000)" -- insert 1000 4 64 0
expect_chat "Energy set to" "Energy set to 400 FE." -- mekanism energy 400 4 64 0
ctl wait 20 >/dev/null
expect_side "side: gas blocked []" -- list 4 64 0
expect_side "side: gas east blocked (1 blocked: [east])" -- gas east blocked 4 64 0
expect_side "side: gas blocked [east]" -- list 4 64 0
expect_contains 4 64 0 "$SEPARATOR" "side-gas blocked [east]"
ctl give "$DROPPER" 1 >/dev/null || fail "give $DROPPER failed"
ctl wait 3 >/dev/null
ctl select "$DROPPER" >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
expect_chem "drained 0 mekanism:hydrogen into the gauge dropper (tank 2/2400, dropper 0/16000)" -- drain-side east 250 4 64 0
expect_chem "drained 2 mekanism:hydrogen into the gauge dropper (tank 0/2400, dropper 2/16000)" -- drain-side west 250 4 64 0
echo "  blocked east drained exactly 0 parsed (tank held 2/2400); open west drained exactly 2 (tank 0/2400)"

echo "== G1: condensentrator gas faces gate inserts and drains exactly =="
end "setblock 8 64 0 $COND" >/dev/null
ctl wait 10 >/dev/null
expect_chat "Mode set to" "Mode set to condensentrating." -- mekanism mode 8 64 0
expect_chem "inserted 500 $VAPOUR into $COND (500/10000)" -- insert-side east 500 $VAPOUR 8 64 0
expect_side "side: gas east blocked (1 blocked: [east])" -- gas east blocked 8 64 0
expect_side "side: gas blocked [east]" -- list 8 64 0
expect_contains 8 64 0 "$COND" "side-gas blocked [east]"
expect_chem "inserted 0 $VAPOUR into $COND (500/10000)" -- insert-side east 500 $VAPOUR 8 64 0
expect_chem "inserted 500 $VAPOUR into $COND (1000/10000)" -- insert-side west 500 $VAPOUR 8 64 0
expect_chat "Mode set to" "Mode set to decondensentrating." -- mekanism mode 8 64 0
expect_chem "drained 0 $VAPOUR into the gauge dropper (tank 1000/10000, dropper 2/16000)" -- drain-side east 250 8 64 0
# The hand dropper still holds the separator's 2 hydrogen, so it must
# refuse the vapour without taking any (hosted run 49560148358 measured
# a 250-unit loss here before the drain pre-checked the dropper's room).
expect_chem "drained 0 $VAPOUR into the gauge dropper (tank 1000/10000, dropper 2/16000)" -- drain-side west 250 8 64 0
echo "  dropper holding a different chemical drained exactly 0 parsed (tank unchanged 1000/10000)"
ctl command "clear @s" >/dev/null
ctl give "$DROPPER" 1 >/dev/null || fail "give $DROPPER failed"
ctl wait 3 >/dev/null
ctl select "$DROPPER" >/dev/null
expect_chem "drained 250 $VAPOUR into the gauge dropper (tank 750/10000, dropper 250/16000)" -- drain-side west 250 8 64 0
echo "  blocked east inserted 0 and drained 0 parsed; open west inserted 500 and drained 250 exactly"
ctl command "gamemode creative @s" >/dev/null
ctl wait 2 >/dev/null

echo "PASS: per-face side configuration gates external chemical/gas transfers exactly — crystallizer blocked east moves 0 while open west lands 500, separator blocked east drains 0 while open west drains 2, condensentrator blocked east inserts/drains 0 while open west moves 500/250 (all parsed through the chemical capability at a real side)"
