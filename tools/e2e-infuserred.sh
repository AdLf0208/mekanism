#!/usr/bin/env bash
# Bounded in-game leg for slice 50: redstone control modes on the
# Chemical Infuser (command fallback for upstream's GUI tab — the
# pin has no custom-screen surface, slice 43 gate verdict). The gate
# sits before the energy-slot drain, both neighbour side-tank pulls
# (infuser_draw), process_infuse_tick and the centre push, so a
# frozen infuser draws nothing: both side tanks and both neighbour
# tanks are part of the frozen proof.
#
# Setup mirrors the slice-37 energyinfuser leg: one row's gases in
# neighbour tanks (1 oxygen at -1,64,0, 2 sulfur_dioxide at 0,64,1)
# and exactly one operation's 200 FE in the buffer.
#
# R1 (high/no signal): the infuser HOLDS — two info windows 60
# ticks apart are byte-identical (200 FE, progress 0/1, both side
# tanks empty, centre empty), and both neighbour tanks still hold
# their gases parsed (nothing drawn while held).
# R2 (disabled/no signal): always-active runs the exact infusing
# row in its one tick (0 FE, both side tanks spent empty, centre
# sulfur_trioxide 2/10000, both neighbour tanks emptied parsed).
#
# SELFTEST=infuserred flips R1's frozen assertion (expects the
# operation to run): FAIL + EXIT:1 naming the observed window.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-infuserred.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-infuserred.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismInfuserRed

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
    if [ "$SELFTEST" = "infuserred" ]; then
        case "$l2" in
            *"output mekanism:sulfur_trioxide 2/10000"*) ;;
            *) fail "selftest: expected the infusing to run with no signal in high mode, but observed '$l2' (frozen: 200 FE, progress 0/1, both side tanks empty, centre empty)" ;;
        esac
    fi
    case "$l1" in
        *"$5"*) ;;
        *) fail "window1 missing '$5': '$l1'" ;;
    esac
    [ "$l1" = "$l2" ] || fail "operation not frozen: window1 '$l1' != window2 '$l2'"
}
INFUSER=mekanism:chemical_infuser
TANK=mekanism:basic_chemical_tank
OXYGEN=mekanism:oxygen
SO2=mekanism:sulfur_dioxide
SO3=mekanism:sulfur_trioxide

echo "== R1: infuser high mode with no signal holds frozen, both side tanks and neighbours untouched =="
end "setblock 0 64 0 $INFUSER" >/dev/null
end "setblock -1 64 0 $TANK" >/dev/null
end "setblock 0 64 1 $TANK" >/dev/null
ctl wait 10 >/dev/null
expect_chat "redstone: " "redstone: mode set to high" -- mekanism redstone high 0 64 0
expect_contains 0 64 0 "$INFUSER" "redstone high"
expect_chat "Energy set to" "Energy set to 200 FE." -- mekanism energy 200 0 64 0
expect_chem "inserted 1 $OXYGEN into $TANK (1/64000)" -- insert 1 $OXYGEN -1 64 0
expect_chem "inserted 2 $SO2 into $TANK (2/64000)" -- insert 2 $SO2 0 64 1
frozen_window 0 64 0 "$INFUSER" "200/80000 FE, progress 0/1, left empty 0/10000, right empty 0/10000, output empty 0/10000"
echo "  frozen windows byte-identical parsed (200 FE held, progress 0/1, both side tanks and centre empty — nothing drawn)"
expect_chem "holds $OXYGEN 1/64000 (answered by mekanism)" -- read -1 64 0
expect_chem "holds $SO2 2/64000 (answered by mekanism)" -- read 0 64 1
echo "  both neighbouring tanks still hold their gases parsed after the frozen windows (no side-tank pull while held)"

echo "== R2: disabled (always-active) runs the exact infusing row with no signal =="
expect_chat "redstone: " "redstone: mode set to disabled" -- mekanism redstone disabled 0 64 0
line=$(info_once 0 64 0 "$INFUSER")
echo "  info after disabling: $line"
case "$line" in
    *", redstone "*) fail "disabled mode still reported in info: '$line'" ;;
esac
wait_ticks 40
expect_contains 0 64 0 "$INFUSER" "0/80000 FE, progress 0/1, left empty 0/10000, right empty 0/10000, output $SO3 2/10000"
expect_saved 0 64 0 center_amount 2
expect_saved -1 64 0 amount 0
expect_saved 0 64 1 amount 0
echo "  always-active with no signal ran the exact infusing row in one tick (200 FE spent, 1 oxygen + 2 sulfur_dioxide drawn and spent, sulfur_trioxide 2/10000 in the centre tank, both neighbour tanks emptied saved-amount 0 parsed)"

echo "PASS: redstone modes gate the chemical infuser exactly (high holds frozen with no signal — energy, progress and both side-tank windows byte-identical and both neighbouring tanks untouched — and disabled always runs the exact infusing row, centre output and emptied neighbours parsed)"
