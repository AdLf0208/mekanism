#!/usr/bin/env bash
# Bounded in-game leg for slice 39: the energy-slot tablet drain on the
# rotary Condensentrator, in BOTH directions (the machine's mode-aware
# can-work gate; this closes FINDINGS item 9).
#
# S1 (charge): tablets in A's and B's energy slots (container.0, the
# port's only drawn slot; upstream index 4 after its two mode-flipping
# gas slots and two fluid slots) stand beside charged advanced cubes:
# each charged to a parsed 50 FE, exactly one rotary operation
# (50 FE/t x 1 tick, UsageConfig.rotaryCondensentrator x the
# CachedRecipe one-tick default). The cubes are then removed
# (`minecraft:air` read back each): no cube, no cable beside any
# condensentrator from here on. B is toggled to condensentrating mode
# (saved `mode` byte 0 read back) before its charge, while its gas
# tank is still empty, so nothing can drain yet.
# S2 (fluid -> gas, A): A's water tank filled parsed (1,000 mB), the
# tablet alone: 1 mB spent and 1 unit of water vapour pushed into a
# neighbour tank parsed in one tick, the tablet falls exactly 50 FE
# (the buffer's whole lack from 0), saved buffer 0.
# S3 (gas -> fluid, B): 1 unit of water vapour inserted into B's own
# gas tank parsed through mekanism:chemical, the tablet alone:
# 1 mB of water made in its own fluid tank parsed (info, fluid read
# and saved fluids[0].Amount), the tablet falls exactly 50 FE.
# S4 (empty tablet, C): an empty tablet beside a refilled (default
# mode) condensentrator makes nothing (water untouched parsed, own
# gas tank empty, neighbour tanks untouched parsed, buffer saved
# absent-or-0).
#
# SELFTEST=energy-slot-condensentrator flips S4's assertion (expects
# the empty tablet to convert): FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-energycondensentrator.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-energycondensentrator.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEnergycondensentrator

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
COND=mekanism:rotary_condensentrator
CUBE=mekanism:advanced_energy_cube
TANK=mekanism:basic_chemical_tank

echo "== S1: charge A and B energy-slot tablets parsed to 50 FE each, then take the cubes away =="
end "setblock 0 64 0 $COND" >/dev/null
end "setblock 1 64 0 $CUBE" >/dev/null
end "setblock 6 64 0 $COND" >/dev/null
end "setblock 7 64 0 $CUBE" >/dev/null
end "setblock 12 64 0 $COND" >/dev/null
# A's two neighbour gas tanks and C's, all empty: no gate can drain a
# tablet while A's water tank and B's gas tank are both empty.
end "setblock -1 64 0 $TANK" >/dev/null
end "setblock 0 64 1 $TANK" >/dev/null
end "setblock 11 64 0 $TANK" >/dev/null
end "setblock 12 64 1 $TANK" >/dev/null
ctl wait 10 >/dev/null
# The condensentrator energy slot is container.0, the port's only drawn
# slot (upstream index 4, after its mode-flipping gas and fluid slots).
end "item replace block 0 64 0 container.0 with mekanism:energy_tablet 1" >/dev/null
end "item replace block 6 64 0 container.0 with mekanism:energy_tablet 1" >/dev/null
end "item replace block 12 64 0 container.0 with mekanism:energy_tablet 1" >/dev/null
ctl wait 10 >/dev/null
# B runs gas -> fluid: toggle its mode now (saved byte 0 read back),
# while its gas tank is empty so a charged tablet cannot drain yet.
say "mekanism mode 6 64 0" >/dev/null
ctl wait 20 >/dev/null
expect_saved 6 64 0 mode 0
# A and B: exactly 50 FE each, one operation's spend, from 20,000 FE cubes.
say "mekanism energy 20000 1 64 0" >/dev/null
expect_saved 1 64 0 energy 20000
expect_tablet "charged 50 FE into the energy_tablet (tablet 50/1000000, mekanism:advanced_energy_cube 19950/16000000)" -- charge 50 0 64 0
say "mekanism energy 20000 7 64 0" >/dev/null
expect_saved 7 64 0 energy 20000
expect_tablet "charged 50 FE into the energy_tablet (tablet 50/1000000, mekanism:advanced_energy_cube 19950/16000000)" -- charge 50 6 64 0
expect_tablet "energy_tablet holds 50/1000000 FE" -- read 0 64 0
expect_tablet "energy_tablet holds 50/1000000 FE" -- read 6 64 0
# C's tablet stays empty.
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 12 64 0
# The cubes go: no cube, no cable beside any condensentrator from here on.
end "setblock 1 64 0 minecraft:air" >/dev/null
end "setblock 7 64 0 minecraft:air" >/dev/null
ctl wait 4 >/dev/null
echo "  blocks after removing the cubes: $(block_name 1 64 0), $(block_name 7 64 0)"
[ "$(block_name 1 64 0)" = "minecraft:air" ] || fail "the charging cube at 1,64,0 is still there"
[ "$(block_name 7 64 0)" = "minecraft:air" ] || fail "the charging cube at 7,64,0 is still there"
echo "  tablets parsed before any operation: A 50, B 50, C 0 FE; B saved mode byte 0 (condensentrating)"

echo "== S2: the tablet alone runs one fluid -> gas operation, falling exactly 50 FE =="
# A's water tank filled parsed; the one-tick operation may already run
# during the next harness wait (the insert reply's own "(1000/10000)" is
# its parsed proof).
expect_fluid "inserted 1000 minecraft:water into mekanism:rotary_condensentrator (1000/10000)" -- insert 1000 0 64 0
ctl wait 40 >/dev/null
expect_contains 0 64 0 "$COND" "0/20000 FE, progress 0/1, water 999/10000 mB, gas empty 0/10000, mode decondensentrating"
expect_saved 0 64 0 energy 0
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 0 64 0
west_line=$(chem_once read -1 64 0)
echo "  chemical read -1 64 0: $west_line"
south_line=$(chem_once read 0 64 1)
echo "  chemical read 0 64 1: $south_line"
if case "$west_line" in *"holds mekanism:water_vapor 1/64000"*) case "$south_line" in *"holds nothing 0/64000"*) true;; *) false;; esac;; *) false;; esac; then
    expect_saved -1 64 0 amount 1
    echo "  neighbour vapour parsed: water_vapor 1/64000 west (saved amount 1), south tank untouched"
elif case "$south_line" in *"holds mekanism:water_vapor 1/64000"*) case "$west_line" in *"holds nothing 0/64000"*) true;; *) false;; esac;; *) false;; esac; then
    expect_saved 0 64 1 amount 1
    echo "  neighbour vapour parsed: water_vapor 1/64000 south (saved amount 1), west tank untouched"
else
    fail "neighbour tanks do not hold exactly one water_vapor 1 parsed (west '$west_line', south '$south_line')"
fi
echo "  tablet parsed 50 -> 0 FE over one operation (1 tick x 50 FE), 1 mB of water spent (1000 -> 999 parsed), vapour pushed to a neighbour tank parsed, saved buffer 0"

echo "== S3: the tablet alone runs one gas -> fluid operation, falling exactly 50 FE =="
# B's gas tank filled parsed through mekanism:chemical (the mode gate
# admits a rowed gas only in condensentrating mode).
expect_chem "inserted 1 mekanism:water_vapor into mekanism:rotary_condensentrator (1/10000)" -- insert 1 mekanism:water_vapor 6 64 0
ctl wait 40 >/dev/null
expect_contains 6 64 0 "$COND" "0/20000 FE, progress 0/1, water 1/10000 mB, gas empty 0/10000, mode condensentrating"
expect_saved 6 64 0 energy 0
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 6 64 0
expect_fluid "holds minecraft:water 1/10000" -- read 6 64 0
expect_saved 6 64 0 "fluids[0].Amount" 1
expect_saved 6 64 0 amount 0
echo "  tablet parsed 50 -> 0 FE over one operation (1 tick x 50 FE), 1 unit of vapour spent, 1 mB of water made in the fluid tank parsed (saved fluids[0].Amount 1, gas saved amount 0), saved buffer 0"

echo "== S4: an empty tablet beside a third condensentrator makes nothing =="
expect_fluid "inserted 1000 minecraft:water into mekanism:rotary_condensentrator (1000/10000)" -- insert 1000 12 64 0
ctl wait 40 >/dev/null
if [ "$SELFTEST" = "energy-slot-condensentrator" ]; then
    # Flipped on purpose: the empty tablet must NOT convert, so this fails.
    expect_contains 12 64 0 "$COND" "water 999/10000 mB"
fi
expect_contains 12 64 0 "$COND" "0/20000 FE, progress 0/1, water 1000/10000 mB, gas empty 0/10000, mode decondensentrating"
# The idle condensentrator's tick answers Unchanged (no resize needed:
# the declared container already sized its payload), so its saved
# compound may carry no `energy` key at all — absent reads as the 0 the
# info line shows. Accept exactly those two spellings of the same zero.
saved_c_energy=$(block_data 12 64 0 energy)
echo "  data(12,64,0).energy: $saved_c_energy"
case "$saved_c_energy" in
    *"block data: 0"|*"Found no elements matching energy"*) ;;
    *) fail "expected saved energy absent-or-0 at 12,64,0, got '$saved_c_energy'" ;;
esac
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 12 64 0
expect_chem "holds nothing 0/64000 (answered by mekanism)" -- read 11 64 0
expect_chem "holds nothing 0/64000 (answered by mekanism)" -- read 12 64 1
echo "  both neighbour tanks are untouched parsed (holds nothing 0/64000), the water tank untouched parsed (1000/10000), the buffer saved absent-or-0 and the tablet still 0"

echo "PASS: a tablet parsed in a rotary Condensentrator's energy slot falls exactly the 50 FE one rotary operation lacks (50 -> 0, 1 tick x 50 FE) with no cube or cable beside it in BOTH directions — fluid -> gas spends 1 mB of water for 1 parsed water vapour in a neighbour tank, gas -> fluid spends 1 parsed vapour for 1 mB of water in its own tank; an empty tablet beside a third refilled condensentrator makes nothing (neighbour tanks untouched parsed, water untouched parsed)"
