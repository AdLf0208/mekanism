#!/usr/bin/env bash
# Bounded in-game leg for slice 46: redstone control modes extended
# to the Chemical Washer and the shared machine core, and per-face
# item side configuration on the Enrichment Chamber (command
# fallbacks for upstream's GUI tab/buttons — the pin has no
# custom-screen surface, slice 43 gate verdict).
#
# W1 (high/no signal): the wash HOLDS — two info windows 60 ticks
# apart are byte-identical (40000 FE, progress 0/200, water
# 1000/10000, input empty: no neighbour pull while held).
# W2 (disabled/no signal): always-active runs the exact wash
# (0 FE, water 995, clean_iron x1, neighbour dirty 1000 -> 999).
# E (enrichment items): unconfigured east insert lands 5 iron ore;
# blocked east insert moves 0 (slot unchanged parsed 5/64) while
# open west lands 5; reopened east lands 5 more (15/64).
#
# SELFTEST=redstone-ext flips W1's frozen assertion and E's blocked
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
SOCK=${SOCK:-/tmp/opencode/mekanism-redstoneext.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-redstoneext.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismRedstoneExt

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
expect_fluid() { expect_chat "fluid: " "$1" -- mekanism fluid "${@:3}"; }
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
frozen_window() { # frozen_window X Y Z BLOCK_ID MUST_CONTAIN
    local l1 l2
    l1=$(info_once "$1" "$2" "$3" "$4")
    echo "  window1: $l1"
    ctl wait 60 >/dev/null
    l2=$(info_once "$1" "$2" "$3" "$4")
    echo "  window2: $l2"
    if [ "$SELFTEST" = "redstone-ext" ]; then
        case "$l2" in
            *"progress 1/200"*) ;;
            *) fail "selftest: expected the wash to run with no signal in high mode, but observed '$l2' (frozen: 40000 FE, progress 0/200)" ;;
        esac
    fi
    case "$l1" in
        *"$5"*) ;;
        *) fail "window1 missing '$5': '$l1'" ;;
    esac
    [ "$l1" = "$l2" ] || fail "wash not frozen: window1 '$l1' != window2 '$l2'"
}
WASHER=mekanism:chemical_washer
TANK=mekanism:basic_chemical_tank
CHAMBER=mekanism:enrichment_chamber
DIRTY=mekanism:dirty_iron
ORE=minecraft:iron_ore

echo "== W1: washer high mode with no signal holds the wash frozen =="
end "setblock 0 64 0 $WASHER" >/dev/null
end "setblock -1 64 0 $TANK" >/dev/null
ctl wait 10 >/dev/null
expect_chat "redstone: " "redstone: mode set to high" -- mekanism redstone high 0 64 0
expect_contains 0 64 0 "$WASHER" "redstone high"
expect_chem "inserted 1000 $DIRTY into $TANK (1000/64000)" -- insert 1000 $DIRTY -1 64 0
expect_fluid "inserted 1000 minecraft:water into $WASHER (1000/10000)" -- insert 1000 0 64 0
expect_chat "Energy set to" "Energy set to 40000 FE." -- mekanism energy 40000 0 64 0
frozen_window 0 64 0 "$WASHER" "40000/80000 FE, progress 0/200, water 1000/10000 mB, input empty x0, output empty x0"
echo "  frozen windows byte-identical parsed (40000 FE held, progress 0/200, no neighbour pull: input empty)"
expect_chem "holds $DIRTY 1000/64000 (answered by mekanism)" -- read -1 64 0
echo "  neighbour dirty untouched while held (1000/64000 parsed)"

echo "== W2: disabled (always-active) runs the exact wash with no signal =="
expect_chat "redstone: " "redstone: mode set to disabled" -- mekanism redstone disabled 0 64 0
line=$(info_once 0 64 0 "$WASHER")
echo "  info after disabling: $line"
case "$line" in
    *", redstone "*) fail "disabled mode still reported in info: '$line'" ;;
esac
wait_ticks 230
expect_contains 0 64 0 "$WASHER" "0/80000 FE, progress 0/200, water 995/10000 mB, input empty x0, output mekanism:clean_iron x1"
expect_chem "holds $DIRTY 999/64000 (answered by mekanism)" -- read -1 64 0
echo "  always-active with no signal ran the exact wash (40000 FE spent, water 1000 -> 995, dirty 1000 -> 999, clean_iron x1 parsed)"

echo "== E: enrichment chamber per-face item config gates external slot inserts =="
end "setblock 4 64 0 $CHAMBER" >/dev/null
ctl wait 10 >/dev/null
expect_chat "item: " "inserted 5 $ORE into $CHAMBER (5/64)" -- mekanism item insert-side east 5 $ORE 4 64 0
expect_side "side: item east blocked (1 blocked: [east])" -- item east blocked 4 64 0
expect_side "side: item blocked [east]" -- list 4 64 0
expect_contains 4 64 0 "$CHAMBER" "side-item blocked [east]"
blocked_line=$(chat_once "item: " -- mekanism item insert-side east 5 $ORE 4 64 0)
echo "  item insert-side east 5: $blocked_line"
if [ "$SELFTEST" = "redstone-ext" ]; then
    case "$blocked_line" in
        *"inserted 5 $ORE"*) ;;
        *) fail "selftest: expected the blocked east-face enrichment insert to land 5 ore, but observed '$blocked_line' (slot unchanged)" ;;
    esac
fi
case "$blocked_line" in
    *"inserted 0 $ORE into $CHAMBER (5/64)"*) ;;
    *) fail "expected the blocked east-face insert to move exactly nothing, got '$blocked_line'" ;;
esac
expect_chat "item: " "inserted 5 $ORE into $CHAMBER (10/64)" -- mekanism item insert-side west 5 $ORE 4 64 0
echo "  blocked east inserted exactly 0 parsed (slot held 5/64); open west landed exactly 5 (10/64)"
expect_side "side: item east input (0 blocked: [])" -- item east input 4 64 0
expect_side "side: item blocked []" -- list 4 64 0
expect_chat "item: " "inserted 5 $ORE into $CHAMBER (15/64)" -- mekanism item insert-side east 5 $ORE 4 64 0
echo "  east reopened parsed; east insert landed 5 more (15/64); blocked list empty parsed"

echo "PASS: redstone modes gate the washer exactly (high holds the wash frozen with no signal and no neighbour pull, disabled always runs the exact wash) and the enrichment chamber's blocked item face refuses inserts (0 moved, slot unchanged) while open faces land parsed amounts"
