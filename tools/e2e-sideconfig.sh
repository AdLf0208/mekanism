#!/usr/bin/env bash
# Bounded in-game leg for slice 43: the Chemical Washer's per-face
# fluid side configuration (command fallback for upstream's GUI side
# buttons — the pin has no custom-screen surface, gate verdict).
#
# S1: with no saved config, an external fluid insert through the east
# face lands parsed (1,000 mB).
# S2: after `side fluid east blocked` (read back parsed), the same
# east-face insert moves exactly nothing (inserted 0, held unchanged)
# while a west-face insert lands exactly 500 mB — the configured face
# transfers, the blocked face does not.
# S3: reopening east (`side fluid east input`) lets the east insert
# land again (250 mB), and the blocked list reads empty.
#
# SELFTEST=side-config flips S2's blocked assertion (expects the east
# insert to land): FAIL + EXIT:1 naming the observed transfer.
#
# Uses the env block `launcher-game.sh env mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-sideconfig.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-sideconfig.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismSideconfig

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

# One `fluid: ` / `side: ` answer line, sent once and waited on by
# log-line count (a moving command must never be retried).
fluid_lines() { grep -acE "\[CHAT\] fluid: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
fluid_last() { grep -aE "\[CHAT\] fluid: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
fluid_once() { # fluid_once ARGS...
    local ask=("$@") before
    before=$(fluid_lines)
    say "mekanism fluid ${ask[*]}" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        if [ "$(fluid_lines)" -gt "$before" ]; then
            sleep 0.2
            fluid_last
            return
        fi
    done
    fail "no new fluid answer after /mekanism fluid ${ask[*]} (last: $(fluid_last))"
}
expect_fluid() { # expect_fluid TEXT -- ARGS...
    local want=$1 line
    shift 2
    line=$(fluid_once "$@")
    echo "  fluid $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism fluid $* to say '$want', got '$line'" ;;
    esac
}
side_lines() { grep -acE "\[CHAT\] side: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
side_last() { grep -aE "\[CHAT\] side: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
side_once() { # side_once ARGS...
    local ask=("$@") before
    before=$(side_lines)
    say "mekanism side ${ask[*]}" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        if [ "$(side_lines)" -gt "$before" ]; then
            sleep 0.2
            side_last
            return
        fi
    done
    fail "no new side answer after /mekanism side ${ask[*]} (last: $(side_last))"
}
expect_side() { # expect_side TEXT -- ARGS...
    local want=$1 line
    shift 2
    line=$(side_once "$@")
    echo "  side $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism side $* to say '$want', got '$line'" ;;
    esac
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
WASHER=mekanism:chemical_washer

echo "== S1: unconfigured washer takes fluid through the east face =="
end "setblock 0 64 0 $WASHER" >/dev/null
ctl wait 10 >/dev/null
expect_side "side: fluid blocked []" -- list 0 64 0
expect_fluid "inserted 1000 minecraft:water into mekanism:chemical_washer (1000/10000)" -- insert-side east 1000 0 64 0
echo "  east-face insert landed parsed with no saved config"

echo "== S2: blocked east face moves nothing; open west face moves exactly 500 =="
expect_side "side: fluid east blocked (1 blocked: [east])" -- fluid east blocked 0 64 0
expect_side "side: fluid blocked [east]" -- list 0 64 0
expect_contains 0 64 0 "$WASHER" "side-fluid blocked [east]"
blocked_line=$(fluid_once insert-side east 500 0 64 0)
echo "  fluid insert-side east 500 0 64 0: $blocked_line"
if [ "$SELFTEST" = "side-config" ]; then
    # Flipped on purpose: the blocked face must NOT move fluid, so
    # expecting the insert to land fails naming the observed transfer.
    case "$blocked_line" in
        *"inserted 500 minecraft:water"*) ;;
        *) fail "selftest: expected the east-face insert to land 500 mB, but observed '$blocked_line' (held unchanged)" ;;
    esac
fi
case "$blocked_line" in
    *"inserted 0 minecraft:water into mekanism:chemical_washer (1000/10000)"*) ;;
    *) fail "expected the blocked east-face insert to move exactly nothing, got '$blocked_line'" ;;
esac
expect_fluid "inserted 500 minecraft:water into mekanism:chemical_washer (1500/10000)" -- insert-side west 500 0 64 0
echo "  blocked east moved exactly 0 parsed (held 1000/10000); open west landed exactly 500 (1500/10000)"

echo "== S3: reopening east lets its inserts land again =="
expect_side "side: fluid east input (0 blocked: [])" -- fluid east input 0 64 0
expect_side "side: fluid blocked []" -- list 0 64 0
expect_fluid "inserted 250 minecraft:water into mekanism:chemical_washer (1750/10000)" -- insert-side east 250 0 64 0
echo "  east reopened parsed; east insert landed 250 (1750/10000); blocked list empty parsed"

echo "PASS: a Chemical Washer's per-face fluid config gates external inserts exactly — unconfigured east lands 1000, blocked east moves 0 while open west lands 500, reopened east lands 250 (all parsed through the fluid capability at a real side)"
