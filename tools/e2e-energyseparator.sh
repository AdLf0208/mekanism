#!/usr/bin/env bash
# Bounded in-game leg for slice 38: the energy-slot tablet drain on the
# Electrolytic Separator (the brief's minimum; the condensentrator keeps
# its recorded deviation).
#
# S1 (charge): a tablet in separator A's energy slot (container.0, the
# port's only drawn slot; upstream index 3 after its fluid-fill slot and
# its two chemical-drain slots) stands beside a charged advanced cube:
# charged to a parsed 400 FE, exactly one separating operation
# (400 FE/t x 1 tick, 2 x hydrogenEnergyDensity x the CachedRecipe
# one-tick default). The cube is then removed (`minecraft:air` read
# back): no cube, no cable beside either separator from here on.
# S2 (one operation): A's water tank holds a parsed 1,000 mB, the tablet
# alone as the energy source: 2 mB of water spent and 2 hydrogen + 1
# oxygen pushed into the two neighbour tanks parsed in one tick, the
# tablet falls exactly 400 FE (the buffer's whole lack from 0), saved
# buffer 0. Which neighbour gets which gas is the game's face order, so
# the pair {(hydrogen,2),(oxygen,1)} is asserted across both tanks.
# S3 (empty tablet): separator B with its own water tank filled parsed,
# an empty tablet beside it makes nothing (both neighbour tanks
# untouched parsed, water untouched parsed, buffer saved 0).
#
# SELFTEST=energy-slot-separator flips S3's assertion (expects the empty
# tablet to separate): FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-energyseparator.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-energyseparator.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEnergyseparator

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

# One `tablet: ` / `chemical: ` / `fluid: ` answer line, sent once and
# waited on by log-line count (a moving command must never be retried).
tablet_lines() { grep -acE '\[CHAT\] tablet: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0; }
tablet_once() { # tablet_once ARGS...
    local before line="" n
    before=$(tablet_lines)
    say "mekanism tablet $*" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        n=$(tablet_lines)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        case "$before" in ''|*[!0-9]*) before=0 ;; esac
        if [ "$n" -gt "$before" ]; then
            line=$(grep -aE '\[CHAT\] tablet: ' "$HORIZON_HOME/logs/latest.log" | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_tablet() { # expect_tablet TEXT -- ARGS...
    local want="$1" line
    shift 2
    line=$(tablet_once "$@")
    echo "  tablet $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism tablet $* to say '$want', got '$line'" ;;
    esac
}
chem_lines() { grep -acE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
chem_last() { grep -aE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
chem_once() { # chem_once ARGS...
    local ask=("$@") before
    before=$(chem_lines)
    say "mekanism chemical ${ask[*]}" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        if [ "$(chem_lines)" -gt "$before" ]; then
            sleep 0.2
            chem_last
            return
        fi
    done
    fail "no new chemical answer after /mekanism chemical ${ask[*]} (last: $(chem_last))"
}
expect_chem() { # expect_chem TEXT -- ARGS...
    local want=$1 line
    shift 2
    line=$(chem_once "$@")
    echo "  chemical $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism chemical $* to say '$want', got '$line'" ;;
    esac
}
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
block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }

# The newest `/mekanism info` line for a block id, freshness-guarded by log
# line count (the slice-28 stale-line guard copied from tools/e2e.sh).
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
SEP=mekanism:electrolytic_separator
CUBE=mekanism:advanced_energy_cube
TANK=mekanism:basic_chemical_tank

echo "== S1: charge A's energy-slot tablet parsed to 400 FE, then take the cube away =="
end "setblock 0 64 0 $SEP" >/dev/null
end "setblock 1 64 0 $CUBE" >/dev/null
end "setblock 6 64 0 $SEP" >/dev/null
# A's two neighbour gas tanks and B's, all empty for now: no gate can
# drain a tablet while no water is in either separator.
end "setblock -1 64 0 $TANK" >/dev/null
end "setblock 0 64 1 $TANK" >/dev/null
end "setblock 5 64 0 $TANK" >/dev/null
end "setblock 6 64 1 $TANK" >/dev/null
ctl wait 10 >/dev/null
# The separator energy slot is container.0, the port's only drawn slot
# (upstream index 3, after its fluid-fill and chemical-drain slots).
end "item replace block 0 64 0 container.0 with mekanism:energy_tablet 1" >/dev/null
end "item replace block 6 64 0 container.0 with mekanism:energy_tablet 1" >/dev/null
ctl wait 10 >/dev/null
# A: exactly 400 FE, one operation's spend, from a 20,000 FE cube.
say "mekanism energy 20000 1 64 0" >/dev/null
expect_saved 1 64 0 energy 20000
expect_tablet "charged 400 FE into the energy_tablet (tablet 400/1000000, mekanism:advanced_energy_cube 19600/16000000)" -- charge 400 0 64 0
expect_tablet "energy_tablet holds 400/1000000 FE" -- read 0 64 0
# B's tablet stays empty.
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 6 64 0
# The cube goes: no cube, no cable beside either separator from here on.
end "setblock 1 64 0 minecraft:air" >/dev/null
ctl wait 4 >/dev/null
echo "  block(1,64,0) after removing its cube: $(block_name 1 64 0)"
[ "$(block_name 1 64 0)" = "minecraft:air" ] || fail "the charging cube at 1,64,0 is still there"
echo "  tablets parsed before any operation: A 400, B 0 FE"

echo "== S2: the tablet alone runs one separating operation, falling exactly 400 FE =="
# A's water tank filled parsed; the one-tick operation may already run
# during the next harness wait (the insert reply's own "(1000/24000)" is
# its parsed proof).
expect_fluid "inserted 1000 minecraft:water into mekanism:electrolytic_separator (1000/24000)" -- insert 1000 0 64 0
ctl wait 40 >/dev/null
expect_contains 0 64 0 "$SEP" "0/160000 FE, progress 0/1, water 998/24000 mB, left empty 0/2400, right empty 0/2400"
expect_saved 0 64 0 energy 0
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 0 64 0
west_line=$(chem_once read -1 64 0)
echo "  chemical read -1 64 0: $west_line"
south_line=$(chem_once read 0 64 1)
echo "  chemical read 0 64 1: $south_line"
if case "$west_line" in *"holds mekanism:hydrogen 2/64000"*) case "$south_line" in *"holds mekanism:oxygen 1/64000"*) true;; *) false;; esac;; *) false;; esac; then
    expect_saved -1 64 0 amount 2
    expect_saved 0 64 1 amount 1
    echo "  neighbour gases parsed: hydrogen 2/64000 west, oxygen 1/64000 south (saved amounts 2 and 1)"
elif case "$west_line" in *"holds mekanism:oxygen 1/64000"*) case "$south_line" in *"holds mekanism:hydrogen 2/64000"*) true;; *) false;; esac;; *) false;; esac; then
    expect_saved -1 64 0 amount 1
    expect_saved 0 64 1 amount 2
    echo "  neighbour gases parsed: oxygen 1/64000 west, hydrogen 2/64000 south (saved amounts 1 and 2)"
else
    fail "neighbour tanks do not hold exactly hydrogen 2 + oxygen 1 parsed (west '$west_line', south '$south_line')"
fi
echo "  tablet parsed 400 -> 0 FE over one operation (1 tick x 400 FE), 2 mB of water spent (1000 -> 998 parsed), both gases pushed to neighbour tanks parsed, saved buffer 0"

echo "== S3: an empty tablet beside a second separator makes nothing =="
expect_fluid "inserted 1000 minecraft:water into mekanism:electrolytic_separator (1000/24000)" -- insert 1000 6 64 0
ctl wait 40 >/dev/null
if [ "$SELFTEST" = "energy-slot-separator" ]; then
    # Flipped on purpose: the empty tablet must NOT separate, so this fails.
    expect_contains 6 64 0 "$SEP" "water 998/24000 mB"
fi
expect_contains 6 64 0 "$SEP" "0/160000 FE, progress 0/1, water 1000/24000 mB, left empty 0/2400, right empty 0/2400"
# The idle separator's first tick answers Unchanged (no resize needed: the
# declared container already sized its payload), so its saved compound may
# carry no `energy` key at all — absent reads as the 0 the info line shows.
# Accept exactly those two spellings of the same zero.
saved_b_energy=$(block_data 6 64 0 energy)
echo "  data(6,64,0).energy: $saved_b_energy"
case "$saved_b_energy" in
    *"block data: 0"|*"Found no elements matching energy"*) ;;
    *) fail "expected saved energy absent-or-0 at 6,64,0, got '$saved_b_energy'" ;;
esac
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 6 64 0
expect_chem "holds nothing 0/64000 (answered by mekanism)" -- read 5 64 0
expect_chem "holds nothing 0/64000 (answered by mekanism)" -- read 6 64 1
echo "  both neighbour tanks are untouched parsed (holds nothing 0/64000), the water tank untouched parsed (1000/24000), the buffer saved 0 and the tablet still 0"

echo "PASS: a tablet parsed in an Electrolytic Separator's energy slot falls exactly the 400 FE one separating operation lacks (400 -> 0, 1 tick x 400 FE) with no cube or cable beside it, 2 hydrogen and 1 oxygen out parsed in the neighbour tanks and 2 mB of water spent; an empty tablet beside a second separator makes nothing (neighbour tanks untouched parsed, water untouched parsed, buffer 0)"
