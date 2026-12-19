#!/usr/bin/env bash
# Bounded in-game leg for slice 51: redstone control modes on the
# Electrolytic Separator (command fallback for upstream's GUI tab —
# the pin has no custom-screen surface, slice 43 gate verdict). The
# gate sits before the energy-slot drain, process_separate_tick
# (the fixed-usage spend) and both gas pushes, so a frozen
# separator spends nothing and pushes nothing: energy, progress,
# water and both gas tanks are part of the frozen proof, and both
# neighbour tanks are preloaded so "untouched" is parsed, not just
# empty.
#
# Setup mirrors the slice-38 energyseparator leg: exactly one
# operation's 400 FE in the buffer and 1000 mB of water; neighbour
# tanks hold 3 hydrogen (-1,64,0) and 6 oxygen (1,64,0).
#
# R1 (high/no signal): the separator HOLDS — two info windows 60
# ticks apart are byte-identical (400 FE, progress 0/1, water
# 1000/24000 mB, both gas tanks empty), and both neighbour tanks
# still hold their preloaded gases parsed (nothing pushed).
# R2 (disabled/no signal): always-active runs the exact splitting
# row in its one tick (0 FE, water 998/24000, both gas tanks pushed
# empty, hydrogen tank 3+2=5/64000, oxygen tank 6+1=7/64000).
#
# SELFTEST=separatorred flips R1's frozen assertion (expects the
# operation to run): FAIL + EXIT:1 naming the observed window.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-separatorred.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-separatorred.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismSeparatorRed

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
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
expect_saved() { # expect_saved X Y Z PATH VALUE
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(block_data "$1" "$2" "$3" "$4")
        case "$line" in
            *"block data: $5"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).$4: $line"
    [ "$ok" = 1 ] || fail "expected saved $4 $5 at $1,$2,$3, got '$line'"
}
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
    if [ "$SELFTEST" = "separatorred" ]; then
        case "$l2" in
            *"0/160000 FE, progress 0/1, water 998/24000 mB"*) ;;
            *) fail "selftest: expected the splitting to run with no signal in high mode, but observed '$l2' (frozen: 400 FE, progress 0/1, water 1000/24000 mB, both gas tanks empty)" ;;
        esac
    fi
    case "$l1" in
        *"$5"*) ;;
        *) fail "window1 missing '$5': '$l1'" ;;
    esac
    [ "$l1" = "$l2" ] || fail "operation not frozen: window1 '$l1' != window2 '$l2'"
}
SEPARATOR=mekanism:electrolytic_separator
TANK=mekanism:basic_chemical_tank
HYDROGEN=mekanism:hydrogen
OXYGEN=mekanism:oxygen

echo "== R1: separator high mode with no signal holds frozen, energy/progress/water/gas windows and neighbours untouched =="
end "setblock 0 64 0 $SEPARATOR" >/dev/null
end "setblock -1 64 0 $TANK" >/dev/null
end "setblock 1 64 0 $TANK" >/dev/null
ctl wait 10 >/dev/null
expect_chat "redstone: " "redstone: mode set to high" -- mekanism redstone high 0 64 0
expect_contains 0 64 0 "$SEPARATOR" "redstone high"
expect_chat "Energy set to" "Energy set to 400 FE." -- mekanism energy 400 0 64 0
expect_fluid "inserted 1000 minecraft:water into $SEPARATOR (1000/24000)" -- insert 1000 0 64 0
expect_chem "inserted 3 $HYDROGEN into $TANK (3/64000)" -- insert 3 $HYDROGEN -1 64 0
expect_chem "inserted 6 $OXYGEN into $TANK (6/64000)" -- insert 6 $OXYGEN 1 64 0
frozen_window 0 64 0 "$SEPARATOR" "400/160000 FE, progress 0/1, water 1000/24000 mB, left empty 0/2400, right empty 0/2400"
echo "  frozen windows byte-identical parsed (400 FE held, progress 0/1, water 1000/24000 mB spent nothing, both gas tanks empty — nothing made)"
expect_chem "holds $HYDROGEN 3/64000 (answered by mekanism)" -- read -1 64 0
expect_chem "holds $OXYGEN 6/64000 (answered by mekanism)" -- read 1 64 0
echo "  both neighbouring tanks still hold their preloaded gases parsed after the frozen windows (no push while held)"

echo "== R2: disabled (always-active) runs the exact splitting row with no signal =="
expect_chat "redstone: " "redstone: mode set to disabled" -- mekanism redstone disabled 0 64 0
line=$(info_once 0 64 0 "$SEPARATOR")
echo "  info after disabling: $line"
case "$line" in
    *", redstone "*) fail "disabled mode still reported in info: '$line'" ;;
esac
wait_ticks 40
expect_contains 0 64 0 "$SEPARATOR" "0/160000 FE, progress 0/1, water 998/24000 mB, left empty 0/2400, right empty 0/2400"
expect_chem "holds $HYDROGEN 5/64000 (answered by mekanism)" -- read -1 64 0
expect_chem "holds $OXYGEN 7/64000 (answered by mekanism)" -- read 1 64 0
expect_saved -1 64 0 amount 5
expect_saved 1 64 0 amount 7
echo "  always-active with no signal ran the exact splitting row in one tick (400 FE spent, 2 mB water spent, 2 hydrogen pushed onto the hydrogen tank (3+2=5) and 1 oxygen onto the oxygen tank (6+1=7), both gas tanks pushed empty parsed)"

echo "PASS: redstone modes gate the electrolytic separator exactly (high holds frozen with no signal — energy, progress, water and both gas windows byte-identical and both neighbouring tanks untouched — and disabled always runs the exact splitting row, spent buffers and pushed gases parsed)"
