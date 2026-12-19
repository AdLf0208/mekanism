#!/usr/bin/env bash
# Bounded in-game leg for slice 31: the energy-slot tablet drain on the gas
# machines and the Metallurgic Infuser.
#
# S1 (charge): tablets in six machines' energy slots (container.1) stand
# beside charged advanced cubes: A injection 80,000 FE, C purification
# 40,000 FE, D infuser 10,000 FE, F injection (no-gas control) 10,000 FE,
# all parsed through `tablet read`; B injection and E infuser tablets stay
# empty (0). Every cube is then removed (`minecraft:air` read back): no
# cube, no cable beside any machine from here on.
# S2 (gas): each machine's own chemical tank is filled through
# `mekanism:chemical` and read back parsed (A/B 200 hydrogen chloride, C
# 200 oxygen, D/E 10 redstone); F gets none.
# S3 (injection): raw iron x3 in A with its gas in the tank and the tablet
# alone as its energy source: 8 shards out over one 80,000 FE operation,
# the tablet falls exactly 80,000 (80,000 -> 0 parsed), the gas tank ends
# empty and the saved buffer 0.
# S4 (purification, the same GasPart): one iron ore becomes 3 clumps for
# 40,000 FE; the tablet falls exactly 40,000 -> 0, the oxygen ends 0.
# S5 (infuser): one copper ingot + its 10 redstone in the tank becomes one
# infused alloy for 10,000 FE; the tablet falls exactly 10,000 -> 0 and
# the tank ends empty (spent at the finish).
# S6 (empty injection tablet): ore + gas present, empty tablet: nothing
# moves (ore untouched parsed, gas still 200 parsed, buffer saved 0).
# S7 (empty infuser tablet): ingot + chemical present: nothing moves
# (ingot untouched parsed, chemical still 10 parsed, buffer saved 0).
# S8 (no gas): a charged tablet with ore but no gas anywhere drains
# nothing over 60 ticks (still 10,000 parsed, buffer 0, ore untouched) -
# the drain runs only when the operation could spend this tick.
#
# SELFTEST=energy-slot-gas flips S6's assertion (expects the empty tablet
# to inject): FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-energyslotgas.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-energyslotgas.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEnergyslotgas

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

# One `tablet: ` answer line, sent once and waited on by log-line count (a
# moving command must never be retried: the chemical-drain lesson).
tablet_lines() { grep -acE '\[CHAT\] tablet: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0; }
tablet_once() { # tablet_once ARGS...
    local before line="" n
    before=$(tablet_lines)
    say "mekanism tablet $*" >/dev/null
    for _ in $(seq 1 30); do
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

# One `/mekanism chemical ...` answer line, sent once (the helpers of
# tools/e2e.sh): a command that moves a chemical must never be re-sent.
chem_lines() { grep -acE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
chem_last() { grep -aE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
chem_once() { # chem_once ARGS...
    local ask=("$@") before
    before=$(chem_lines)
    say "mekanism chemical ${ask[*]}" >/dev/null
    for _ in $(seq 1 30); do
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

block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
expect_energy() { # expect_energy X Y Z VALUE (the saved `energy` int)
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(block_data "$1" "$2" "$3" energy)
        case "$line" in
            *"block data: $4"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).energy: $line"
    [ "$ok" = 1 ] || fail "expected saved energy $4 at $1,$2,$3, got '$line'"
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
INJ=mekanism:chemical_injection_chamber
PUR=mekanism:purification_chamber
INF=mekanism:metallurgic_infuser
CUBE=mekanism:advanced_energy_cube

echo "== S1: charge the slot tablets parsed, then take every cube away =="
end "setblock 0 64 0 $INJ" >/dev/null
end "setblock 1 64 0 $CUBE" >/dev/null
end "setblock 4 64 0 $INJ" >/dev/null
end "setblock 8 64 0 $PUR" >/dev/null
end "setblock 9 64 0 $CUBE" >/dev/null
end "setblock 12 64 0 $INF" >/dev/null
end "setblock 13 64 0 $CUBE" >/dev/null
end "setblock 16 64 0 $INF" >/dev/null
end "setblock 20 64 0 $INJ" >/dev/null
end "setblock 21 64 0 $CUBE" >/dev/null
ctl wait 10 >/dev/null
for x in 0 4 8 12 16 20; do
    end "item replace block $x 64 0 container.1 with mekanism:energy_tablet 1" >/dev/null
done
ctl wait 10 >/dev/null
# A: 80,000 FE at 5,000 a call from a 160,000 FE cube.
say "mekanism energy 160000 1 64 0" >/dev/null
expect_energy 1 64 0 160000
for n in $(seq 1 16); do
    t=$((n * 5000)); c=$((160000 - t))
    expect_tablet "charged 5000 FE into the energy_tablet (tablet $t/1000000, mekanism:advanced_energy_cube $c/16000000)" -- charge 10000 0 64 0
done
expect_tablet "energy_tablet holds 80000/1000000 FE" -- read 0 64 0
# C: 40,000 FE from an 80,000 FE cube.
say "mekanism energy 80000 9 64 0" >/dev/null
expect_energy 9 64 0 80000
for n in $(seq 1 8); do
    t=$((n * 5000)); c=$((80000 - t))
    expect_tablet "charged 5000 FE into the energy_tablet (tablet $t/1000000, mekanism:advanced_energy_cube $c/16000000)" -- charge 10000 8 64 0
done
expect_tablet "energy_tablet holds 40000/1000000 FE" -- read 8 64 0
# D and F: 10,000 FE each from 20,000 FE cubes.
say "mekanism energy 20000 13 64 0" >/dev/null
expect_energy 13 64 0 20000
expect_tablet "charged 5000 FE into the energy_tablet (tablet 5000/1000000, mekanism:advanced_energy_cube 15000/16000000)" -- charge 10000 12 64 0
expect_tablet "charged 5000 FE into the energy_tablet (tablet 10000/1000000, mekanism:advanced_energy_cube 10000/16000000)" -- charge 10000 12 64 0
expect_tablet "energy_tablet holds 10000/1000000 FE" -- read 12 64 0
say "mekanism energy 20000 21 64 0" >/dev/null
expect_energy 21 64 0 20000
expect_tablet "charged 5000 FE into the energy_tablet (tablet 5000/1000000, mekanism:advanced_energy_cube 15000/16000000)" -- charge 10000 20 64 0
expect_tablet "charged 5000 FE into the energy_tablet (tablet 10000/1000000, mekanism:advanced_energy_cube 10000/16000000)" -- charge 10000 20 64 0
expect_tablet "energy_tablet holds 10000/1000000 FE" -- read 20 64 0
# The empty tablets read 0.
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 16 64 0
# Every cube goes: no cube, no cable beside any machine from here on.
for x in 1 9 13 21; do
    end "setblock $x 64 0 minecraft:air" >/dev/null
done
ctl wait 4 >/dev/null
for x in 1 9 13 21; do
    echo "  block($x,64,0) after removing its cube: $(block_name "$x" 64 0)"
    [ "$(block_name "$x" 64 0)" = "minecraft:air" ] || fail "the charging cube at $x,64,0 is still there"
done
echo "  tablets parsed before any operation or gas: A 80000, C 40000, D 10000, F 10000, B and E 0 FE"

echo "== S2: fill each machine's own chemical tank, read back parsed =="
expect_chem "inserted 200 mekanism:hydrogen_chloride into mekanism:chemical_injection_chamber (200/210)" \
    -- insert 200 mekanism:hydrogen_chloride 0 64 0
expect_chem "inserted 200 mekanism:hydrogen_chloride into mekanism:chemical_injection_chamber (200/210)" \
    -- insert 200 mekanism:hydrogen_chloride 4 64 0
expect_chem "inserted 200 mekanism:oxygen into mekanism:purification_chamber (200/210)" \
    -- insert 200 mekanism:oxygen 8 64 0
expect_chem "inserted 10 mekanism:redstone into mekanism:metallurgic_infuser (10/1000)" \
    -- insert 10 mekanism:redstone 12 64 0
expect_chem "inserted 10 mekanism:redstone into mekanism:metallurgic_infuser (10/1000)" \
    -- insert 10 mekanism:redstone 16 64 0
expect_chem "holds mekanism:hydrogen_chloride 200/210 (answered by mekanism)" -- read 0 64 0

echo "== S3: the tablet alone injects one operation, falling exactly 80,000 FE =="
end "item replace block 0 64 0 container.0 with minecraft:raw_iron 3" >/dev/null
ctl wait 260 >/dev/null
expect_contains 0 64 0 "$INJ" "input empty x0, output mekanism:shard_iron x8"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 0 64 0
expect_energy 0 64 0 0
expect_chem "holds nothing 0/210 (answered by mekanism)" -- read 0 64 0
echo "  tablet parsed 80000 -> 0 FE over one 80,000 FE operation, 200 hydrogen chloride spent, saved buffer 0"

echo "== S4: the same GasPart purifies one ore, the tablet falling exactly 40,000 FE =="
end "item replace block 8 64 0 container.0 with minecraft:iron_ore 1" >/dev/null
ctl wait 260 >/dev/null
expect_contains 8 64 0 "$PUR" "input empty x0, output mekanism:clump_iron x3"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 8 64 0
expect_energy 8 64 0 0
expect_chem "holds nothing 0/210 (answered by mekanism)" -- read 8 64 0
echo "  tablet parsed 40000 -> 0 FE over one 40,000 FE operation, 200 oxygen spent, saved buffer 0"

echo "== S5: the infuser's tablet falls exactly the operation's 10,000 FE =="
end "item replace block 12 64 0 container.0 with minecraft:copper_ingot 1" >/dev/null
ctl wait 260 >/dev/null
expect_contains 12 64 0 "$INF" "output mekanism:alloy_infused x1"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 12 64 0
expect_energy 12 64 0 0
expect_chem "holds nothing 0/1000 (answered by mekanism)" -- read 12 64 0
echo "  tablet parsed 10000 -> 0 FE over one 10,000 FE operation, the 10 redstone spent at the finish, saved buffer 0"

echo "== S6: an empty tablet beside ore and gas injects nothing =="
end "item replace block 4 64 0 container.0 with minecraft:raw_iron 3" >/dev/null
ctl wait 230 >/dev/null
if [ "$SELFTEST" = "energy-slot-gas" ]; then
    # Flipped on purpose: the empty tablet must NOT inject, so this fails.
    expect_contains 4 64 0 "$INJ" "output mekanism:shard_iron x8"
fi
expect_contains 4 64 0 "$INJ" "0/160000 FE, progress 0/200, input minecraft:raw_iron x3, output empty x0"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
expect_energy 4 64 0 0
expect_chem "holds mekanism:hydrogen_chloride 200/210 (answered by mekanism)" -- read 4 64 0
echo "  the ore is untouched parsed, the gas still 200 parsed, the buffer saved 0 and the tablet still 0"

echo "== S7: an empty tablet beside an ingot and its chemical infuses nothing =="
end "item replace block 16 64 0 container.0 with minecraft:copper_ingot 1" >/dev/null
ctl wait 230 >/dev/null
expect_contains 16 64 0 "$INF" "0/20000 FE, progress 0/200, input minecraft:copper_ingot x1"
expect_contains 16 64 0 "$INF" "output empty x0"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 16 64 0
expect_energy 16 64 0 0
expect_chem "holds mekanism:redstone 10/1000 (answered by mekanism)" -- read 16 64 0
echo "  the ingot is untouched parsed, the chemical still 10 parsed, the buffer saved 0 and the tablet still 0"

echo "== S8: a charged tablet with ore but no gas anywhere drains nothing =="
end "item replace block 20 64 0 container.0 with minecraft:raw_iron 3" >/dev/null
ctl wait 60 >/dev/null
expect_tablet "energy_tablet holds 10000/1000000 FE" -- read 20 64 0
expect_contains 20 64 0 "$INJ" "0/160000 FE, progress 0/200, input minecraft:raw_iron x3, output empty x0"
expect_energy 20 64 0 0
echo "  tablet still parsed 10000 FE after 60 ticks, ore untouched, saved buffer 0 - no gas, no drain"

echo "PASS: tablets parsed in the gas machines' and the infuser's energy slots fall exactly their operations' FE (injection 80000 -> 0 for 8 shards and 200 hydrogen chloride, purification 40000 -> 0 for 3 clumps and 200 oxygen, infuser 10000 -> 0 for one infused alloy and its 10 redstone) with no cube or cable beside any of them; empty tablets make nothing (ore/ingot and gas/chemical untouched parsed, buffers 0); a charged tablet with no gas drains nothing"
