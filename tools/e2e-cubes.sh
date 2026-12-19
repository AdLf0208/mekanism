#!/usr/bin/env bash
# Bounded in-game leg for slice 21's energy cube/cable tiers (phase X of
# tools/e2e.sh, run alone): tier capacities through `/mekanism info`, an
# overcharge clamp, and one-tick transfers stepped under `/tick freeze`
# (cube-rate-limited full path, then each cable's own buffer in a single
# tick, a no-cable control). SELFTEST=cubes (or 1) omits the advanced cable
# at X3, so the first step assertion fails: FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES). The agent died on the first full-leg attempt at X4
# (06:48): an unfrozen shell read spans several ticks, so this leg freezes
# the game and steps it, which makes every read exact.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-cubes.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-cubes.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"

ADV_CUBE=mekanism:advanced_energy_cube
ELITE_CUBE=mekanism:elite_energy_cube
ULT_CUBE=mekanism:ultimate_energy_cube
ADV_CABLE=mekanism:advanced_universal_cable
ELITE_CABLE=mekanism:elite_universal_cable
ULT_CABLE=mekanism:ultimate_universal_cable
CUBE=mekanism:basic_energy_cube
CABLE=mekanism:basic_universal_cable
INJECTION=mekanism:chemical_injection_chamber

ctl() { "$CTL" --socket "$SOCK" "$@"; }
say() { ctl chat "/$1" >/dev/null; }
end() { ctl command "execute in minecraft:the_end run $1"; }
fail() { echo "FAIL: $*"; exit 1; }
cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    echo "EXIT:$status"
}
trap cleanup EXIT

block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
inventory_count() { ctl inventory | jq -r --arg item "$1" '.counts[$item] // 0'; }
place() {
    end "setblock $1 $2 $3 $4" >/dev/null
    ctl wait 2 >/dev/null
    [ "$(block_name "$1" "$2" "$3")" = "$4" ] \
        || fail "expected $4 at $1,$2,$3, got '$(block_name "$1" "$2" "$3")'"
}
info_once() {
    say "mekanism info $1 $2 $3" >/dev/null
    ctl wait 4 >/dev/null
    sleep 0.5
    grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true
}
energy_once() { info_once "$1" "$2" "$3" "$4" | sed -n 's/.*: \([0-9]\{1,\}\)\/[0-9]\{1,\} FE.*/\1/p'; }
expect_contains() {
    local line="" ok=0
    for _ in 1 2 3 4 5; do
        line=$(info_once "$1" "$2" "$3" "$4")
        case "$line" in *"$5"*) ok=1; break ;; esac
    done
    echo "  info($1,$2,$3): $line"
    [ "$ok" = 1 ] || fail "expected /mekanism info at $1,$2,$3 to say '$5', got '$line'"
}
expect_energy() {
    local got="" ok=0
    for _ in 1 2 3 4 5; do
        got=$(energy_once "$1" "$2" "$3" "$4")
        [ -n "$got" ] || continue
        case "$5" in
            eq) [ "$got" -eq "$6" ] && ok=1 ;;
            gt) [ "$got" -gt "$6" ] && ok=1 ;;
            lt) [ "$got" -lt "$6" ] && ok=1 ;;
        esac
        [ "$ok" = 1 ] && break
    done
    echo "  energy($1,$2,$3): ${got:-none}"
    [ "$ok" = 1 ] || fail "expected $5 $6 FE at $1,$2,$3, got '${got:-nothing}'"
}
# The saved energy int at a position (an absent key is a fresh 0 buffer);
# read with no wait, so a frozen tick step is measured exactly.
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
tick_step() { end "tick step 1" >/dev/null; ctl wait 2 >/dev/null; }

cd "$SCRATCH"
LAUNCH=(--game "$GAME" --world MekanismCubes --seed 20261105 --creative --offscreen --wait)
if [ -n "$RES" ]; then LAUNCH+=(--resources "$RES"); fi
"$CTL" --socket "$SOCK" launch "${LAUNCH[@]}" >/dev/null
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
ctl wait 20 >/dev/null

echo "== X0: every higher tier block item is give-able =="
for tier_id in "$ADV_CUBE" "$ELITE_CUBE" "$ULT_CUBE" "$ADV_CABLE" "$ELITE_CABLE" "$ULT_CABLE"; do
    ctl command "clear @s" >/dev/null
    ctl give "$tier_id" 1 >/dev/null || fail "give $tier_id failed"
    ctl wait 3 >/dev/null
    [ "$(inventory_count "$tier_id")" -ge 1 ] || fail "$tier_id is not in the inventory after give"
done
ctl command "clear @s" >/dev/null
echo "  six tier block items are give-able"

echo "== X1: every cube and cable tier reports its own capacity =="
place 4 64 0 "$ADV_CUBE"
place 5 64 0 "$ELITE_CUBE"
place 6 64 0 "$ULT_CUBE"
place 4 64 2 "$ADV_CABLE"
place 5 64 2 "$ELITE_CABLE"
place 6 64 2 "$ULT_CABLE"
ctl wait 10 >/dev/null
expect_contains 4 64 0 "$ADV_CUBE" "0/16000000 FE"
expect_contains 5 64 0 "$ELITE_CUBE" "0/64000000 FE"
expect_contains 6 64 0 "$ULT_CUBE" "0/256000000 FE"
expect_contains 4 64 2 "$ADV_CABLE" "0/128000 FE"
expect_contains 5 64 2 "$ELITE_CABLE" "0/1024000 FE"
expect_contains 6 64 2 "$ULT_CABLE" "0/8192000 FE"

echo "== X2: an overcharge clamps to the tier's own capacity =="
say "mekanism energy 20000000 4 64 0"
ctl wait 6 >/dev/null
expect_energy 4 64 0 "$ADV_CUBE" eq 16000000
say "mekanism energy 300000000 6 64 0"
ctl wait 6 >/dev/null
expect_energy 6 64 0 "$ULT_CUBE" eq 256000000
say "mekanism energy 0 4 64 0"
say "mekanism energy 0 6 64 0"
ctl wait 4 >/dev/null

echo "== X3: an advanced cube feeds an uncharged consumer through its cable, one tick at a time =="
place 6 64 4 "$ADV_CUBE"
place 4 64 4 "$INJECTION"
if [ "$SELFTEST" = 1 ] || [ "$SELFTEST" = cubes ]; then
    echo "  (selftest: the cable is left out, so nothing moves)"
else
    place 5 64 4 "$ADV_CABLE"
fi
expect_energy 4 64 4 "$INJECTION" eq 0
end "tick freeze" >/dev/null
say "mekanism energy 128000 6 64 4"
for i in 1 2 3 4 5 6 7 8; do
    tick_step
    got=$(fe_at 4 64 4); want=$((i * 16000))
    echo "  step $i: consumer $got FE (want $want)"
    [ "$got" = "$want" ] \
        || fail "advanced cube->cable step $i delivered $got FE in total, expected $want (16000 FE a tick, the advanced cube rate)"
done
[ "$(fe_at 6 64 4)" = 0 ] || fail "the advanced cube did not empty into the cable"
echo "== X3b: the advanced cable's own 128,000 FE buffer leaves in one tick =="
say "mekanism energy 0 4 64 4"
say "mekanism energy 128000 5 64 4"
tick_step
got=$(fe_at 4 64 4)
[ "$got" = 128000 ] \
    || fail "the advanced cable delivered $got FE in one tick, expected exactly its 128,000 buffer"
[ "$(fe_at 5 64 4)" = 0 ] || fail "the advanced cable still holds energy after its one-tick delivery"
echo "  one tick: cable 128,000 -> 0, consumer 0 -> 128,000"
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null

echo "== X4: the basic differential =="
place 6 64 8 "$CUBE"
place 4 64 8 "$INJECTION"
place 5 64 8 "$CABLE"
expect_energy 4 64 8 "$INJECTION" eq 0
end "tick freeze" >/dev/null
say "mekanism energy 24000 6 64 8"
for i in 1 2 3 4 5 6; do
    tick_step
    got=$(fe_at 4 64 8); want=$((i * 4000))
    echo "  step $i: consumer $got FE (want $want)"
    [ "$got" = "$want" ] \
        || fail "basic cube->cable step $i delivered $got FE in total, expected $want (4000 FE a tick, the basic cube rate, under the cable's 8000 buffer)"
done
[ "$(fe_at 6 64 8)" = 0 ] || fail "the basic cube did not empty into the cable"
echo "== X4b: the basic cable's buffer is exactly 8,000 FE in one tick =="
say "mekanism energy 0 4 64 8"
say "mekanism energy 24000 5 64 8"
tick_step
got=$(fe_at 4 64 8)
[ "$got" = 8000 ] \
    || fail "the basic cable delivered $got FE in one tick, expected exactly its 8,000 buffer (the advanced cable delivered 128,000)"
[ "$(fe_at 5 64 8)" = 0 ] || fail "the basic cable still holds energy after its one-tick delivery"
echo "  one tick: basic cable (charged 24,000, clamped to its buffer) -> consumer exactly 8,000 FE"
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null

echo "== X5: a no-cable control moves nothing =="
place 6 64 12 "$ADV_CUBE"
place 4 64 12 "$INJECTION"
expect_energy 4 64 12 "$INJECTION" eq 0
end "tick freeze" >/dev/null
say "mekanism energy 128000 6 64 12"
tick_step; tick_step; tick_step
got=$(fe_at 4 64 12)
[ "$got" = 0 ] || fail "a cube with no cable between it and the consumer moved $got FE"
[ "$(fe_at 6 64 12)" = 128000 ] || fail "the uncabled advanced cube lost its charge"
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null
echo "  three ticks, no cable: consumer 0 FE, cube still 128,000 FE"

echo "PASS: the cube and cable tiers report 16,000,000/128,000, 64,000,000/1,024,000 and 256,000,000/8,192,000 FE, clamp overcharges, feed a consumer 16,000 FE a tick from an advanced cube (4,000 from a basic one) under stepped ticks, deliver exactly one buffer in one tick (128,000 advanced, 8,000 basic), and move nothing without a cable"
