#!/usr/bin/env bash
# Bounded in-game leg for slice 33: the energy-slot tablet drain on the
# Chemical Washer, the port's first fluid machine (the brief's minimum;
# the other fluid machines keep their recorded deviation).
#
# S1 (charge): a tablet in washer A's energy slot (container.0, the one
# slot this port draws for the washer) stands beside a charged advanced
# cube: charged to a parsed 40,000 FE, exactly one washing operation
# (200 FE/t x 200 ticks, UsageConfig.chemicalWasher x the port operation).
# The cube is then removed (`minecraft:air` read back): no cube, no cable
# beside either washer from here on.
# S2 (one operation): A's water tank filled parsed through horizon:fluids
# (10,000 mB) and a neighbour tank holding 1,000 units of dirty_iron
# through mekanism:chemical, the tablet alone as its energy source: one
# unit of clean_iron out over 200 ticks, 5 mB of water spent, the neighbour
# tank short exactly one unit, the tablet falls exactly 40,000 FE (the
# buffer's whole lack from 0), the saved buffer ends 0.
# S3 (empty tablet): washer B, water and dirty_iron filled the same way,
# an empty tablet beside it makes nothing (dirty untouched parsed in the
# neighbour tank, water untouched parsed, buffer saved 0, tablet still 0).
#
# SELFTEST=energy-slot-fluid flips S3's assertion (expects the empty
# tablet to wash): FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-energyfluid.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-energyfluid.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEnergyfluid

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
WASHER=mekanism:chemical_washer
TANK=mekanism:basic_chemical_tank
CUBE=mekanism:advanced_energy_cube

echo "== S1: charge A's energy-slot tablet parsed to 40,000 FE, then take the cube away =="
end "setblock 0 64 0 $WASHER" >/dev/null
end "setblock 1 64 0 $CUBE" >/dev/null
end "setblock 4 64 0 $WASHER" >/dev/null
ctl wait 10 >/dev/null
# The washer energy slot is container.0: the one slot this port draws.
end "item replace block 0 64 0 container.0 with mekanism:energy_tablet 1" >/dev/null
end "item replace block 4 64 0 container.0 with mekanism:energy_tablet 1" >/dev/null
ctl wait 10 >/dev/null
# A: 40,000 FE at 5,000 a call from an 80,000 FE cube. No water and no dirty
# slurry beside either washer yet, so neither gate can drain its tablet here.
say "mekanism energy 80000 1 64 0" >/dev/null
expect_saved 1 64 0 energy 80000
for n in $(seq 1 8); do
    t=$((n * 5000)); c=$((80000 - t))
    expect_tablet "charged 5000 FE into the energy_tablet (tablet $t/1000000, mekanism:advanced_energy_cube $c/16000000)" -- charge 10000 0 64 0
done
expect_tablet "energy_tablet holds 40000/1000000 FE" -- read 0 64 0
# B's tablet stays empty.
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
# The cube goes: no cube, no cable beside either washer from here on.
end "setblock 1 64 0 minecraft:air" >/dev/null
ctl wait 4 >/dev/null
echo "  block(1,64,0) after removing its cube: $(block_name 1 64 0)"
[ "$(block_name 1 64 0)" = "minecraft:air" ] || fail "the charging cube at 1,64,0 is still there"
echo "  tablets parsed before any operation: A 40000, B 0 FE"

echo "== S2: the tablet alone runs one washing operation, falling exactly 40,000 FE =="
end "setblock -1 64 0 $TANK" >/dev/null
end "setblock 3 64 0 $TANK" >/dev/null
ctl wait 6 >/dev/null
expect_chem "inserted 1000 mekanism:dirty_iron into mekanism:basic_chemical_tank (1000/64000)" \
    -- insert 1000 mekanism:dirty_iron -1 64 0
expect_fluid "inserted 10000 minecraft:water into mekanism:chemical_washer (10000/10000)" \
    -- insert 10000 0 64 0
expect_saved 0 64 0 fluids[0].Amount 10000
expect_contains 0 64 0 "$WASHER" "water 10000/10000 mB"
ctl wait 260 >/dev/null
expect_contains 0 64 0 "$WASHER" "water 9995/10000 mB, input empty x0, output mekanism:clean_iron x1"
expect_saved 0 64 0 fluids[0].Amount 9995
expect_saved 0 64 0 output_chemical '"mekanism:clean_iron"'
expect_saved 0 64 0 output_amount 1
expect_saved 0 64 0 energy 0
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 0 64 0
expect_chem "holds mekanism:dirty_iron 999/64000 (answered by mekanism)" -- read -1 64 0
expect_chem "holds nothing 0/10000 (answered by mekanism)" -- read 0 64 0
echo "  tablet parsed 40000 -> 0 FE over one operation (200 ticks x 200 FE), clean_iron x1 out, water 10000 -> 9995, neighbour dirty 1000 -> 999, saved buffer 0"

echo "== S3: an empty tablet beside a second washer makes nothing =="
expect_chem "inserted 1000 mekanism:dirty_iron into mekanism:basic_chemical_tank (1000/64000)" \
    -- insert 1000 mekanism:dirty_iron 3 64 0
expect_fluid "inserted 1000 minecraft:water into mekanism:chemical_washer (1000/10000)" \
    -- insert 1000 4 64 0
ctl wait 230 >/dev/null
if [ "$SELFTEST" = "energy-slot-fluid" ]; then
    # Flipped on purpose: the empty tablet must NOT wash, so this fails.
    expect_contains 4 64 0 "$WASHER" "output mekanism:clean_iron x1"
fi
expect_contains 4 64 0 "$WASHER" "0/80000 FE, progress 0/200, water 1000/10000 mB, input empty x0, output empty x0"
expect_saved 4 64 0 fluids[0].Amount 1000
expect_saved 4 64 0 energy 0
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
expect_chem "holds mekanism:dirty_iron 1000/64000 (answered by mekanism)" -- read 3 64 0
echo "  the dirty slurry is untouched parsed in its neighbour tank, the water tank untouched parsed, the buffer saved 0 and the tablet still 0"

echo "PASS: a tablet parsed in a Chemical Washer's energy slot falls exactly the 40,000 FE one washing operation lacks (40000 -> 0, 200 ticks x 200 FE) with no cube or cable beside it, one unit of clean_iron out for 5 mB of water and one unit of dirty_iron; an empty tablet beside a second filled washer makes nothing (dirty untouched parsed, buffer 0)"