#!/usr/bin/env bash
# Bounded in-game leg for slice 22's speed/energy upgrades: install from the
# hand, the jar's tick/FE formulas under a frozen game stepped tick by tick
# (one Speed Upgrade smelts in 149 ticks at 89 FE/t against the plain
# differential's 200 ticks at 50 FE/t, both measured in this run), the Energy
# Upgrade's multiplied buffer clamp through the energy capability itself,
# the eight cap, removal restoring the baseline, a save/quit/relaunch
# round trip, and every carried shaped recipe (the two new upgrade recipes
# in `tools/craft_check.py`) in a real table.
#
# SELFTEST=upgrades inverts the tick-149 expectation (the upgraded smelter
# must still be working then), so the leg fails there: FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-upgrades.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-upgrades.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismUpgrades

SMELTER=mekanism:energized_smelter
ADV_CUBE=mekanism:advanced_energy_cube
ADV_CABLE=mekanism:advanced_universal_cable
SPEED_UP=mekanism:upgrade_speed
ENERGY_UP=mekanism:upgrade_energy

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
input_ore() { end "item replace block $1 $2 $3 container.0 with minecraft:iron_ore 1" >/dev/null; ctl wait 2 >/dev/null; }
info_once() {
    say "mekanism info $1 $2 $3" >/dev/null
    ctl wait 4 >/dev/null
    sleep 0.5
    grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true
}
expect_contains() {
    local line="" ok=0
    for _ in $(seq 1 30); do
        line=$(info_once "$1" "$2" "$3" "$4")
        case "$line" in *"$5"*) ok=1; break ;; esac
    done
    echo "  info($1,$2,$3): $line"
    [ "$ok" = 1 ] || fail "expected /mekanism info at $1,$2,$3 to say '$5', got '$line'"
}
# One `/mekanism upgrade ...` answer: sent once (it mutates), then the log is
# polled for a newer `upgrade: ` line, as the chemical family does.
upgrade_lines() { grep -acE "\[CHAT\] upgrade: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
upgrade_last() { grep -aE "\[CHAT\] upgrade: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
upgrade_once() { # upgrade_once speed|energy|speed remove|energy remove X Y Z
    local before
    before=$(upgrade_lines)
    say "mekanism upgrade $*" >/dev/null
    for _ in $(seq 1 30); do
        ctl wait 4 >/dev/null
        if [ "$(upgrade_lines)" -gt "$before" ]; then
            sleep 0.2
            printf '%s' "$(upgrade_last)"
            return
        fi
    done
    echo "FAIL: no new upgrade answer after /mekanism upgrade $* (last: $(upgrade_last))" >&2
    return 1
}
expect_upgrade() { # expect_upgrade TEXT -- ARGS...
    local want=$1 line
    shift 2
    line=$(upgrade_once "$@") || fail "the upgrade command $* produced no answer (see FAIL above)"
    echo "  upgrade $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism upgrade $* to say '$want', got '$line'" ;;
    esac
}
# Saved ints at a position, read with no wait, so a frozen tick step is
# measured exactly (the cubes leg's readers).
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
progress_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 progress" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
items_at() { ctl command "data get block $1 $2 $3 Items" | jq -r '.chat[0] // ""'; }
# Step $1 ticks one at a time: `tick step N` does not step N here (measured:
# the count is refused and nothing steps), and each single step is exact.
tick_steps() {
    local i
    for ((i = 0; i < $1; i++)); do end "tick step 1" >/dev/null; done
    ctl wait 3 >/dev/null
}

launch() {
    rm -f "$SOCK"
    cd "$SCRATCH"
    local args=(--game "$GAME" --world "$WORLD_NOW" --seed 20261105 --creative --offscreen --wait)
    if [ -n "$RES" ]; then args+=(--resources "$RES"); fi
    "$CTL" --socket "$SOCK" launch "${args[@]}" >/dev/null
    ctl wait-ready 120 >/dev/null
    ctl wait 40 >/dev/null
}
stop_game() {
    ctl quit >/dev/null 2>&1 || true
    local lock="$HORIZON_HOME/saves/$WORLD_NOW/session.lock"
    for _ in $(seq 1 40); do
        [ -e "$lock" ] || break
        sleep 1
    done
    sleep 2
}

cd "$SCRATCH"
launch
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

echo "== U0: both upgrade items are give-able =="
for item in "$SPEED_UP" "$ENERGY_UP"; do
    ctl command "clear @s" >/dev/null
    ctl give "$item" 1 >/dev/null || fail "give $item failed"
    ctl wait 3 >/dev/null
    [ "$(inventory_count "$item")" -ge 1 ] || fail "$item is not in the inventory after give"
done
ctl command "clear @s" >/dev/null
echo "  upgrade_speed and upgrade_energy are give-able"

# A (upgraded) at 0, B (plain differential) at 4, C (energy upgrade) at 8 with
# an advanced cable at 9 and cube at 10, F (the cap) at 14.
place 0 64 0 "$SMELTER"
place 4 64 0 "$SMELTER"
place 8 64 0 "$SMELTER"
place 9 64 0 "$ADV_CABLE"
place 10 64 0 "$ADV_CUBE"
place 14 64 0 "$SMELTER"
input_ore 0 64 0
input_ore 4 64 0
ctl wait 10 >/dev/null

echo "== U1: one Speed Upgrade installs from the hand and is consumed =="
ctl command "clear @s" >/dev/null
ctl give "$SPEED_UP" 1 >/dev/null
ctl wait 3 >/dev/null
ctl select "$SPEED_UP" >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
expect_upgrade "installed 1 speed upgrade at 0 64 0 (speed 1/8, energy 0/8)" -- speed 0 64 0
[ "$(inventory_count "$SPEED_UP")" = 0 ] \
    || fail "the speed upgrade was not consumed from the hand ($(inventory_count "$SPEED_UP") left)"
echo "  the hand's speed upgrade was consumed (none left)"
# And with the hand empty the install is refused by name.
expect_upgrade "no mekanism:upgrade_speed in the main hand" -- speed 0 64 0
ctl command "gamemode creative @s" >/dev/null
ctl wait 3 >/dev/null

echo "== U2: one Energy Upgrade installs into C =="
ctl command "clear @s" >/dev/null
ctl give "$ENERGY_UP" 1 >/dev/null
ctl wait 3 >/dev/null
ctl select "$ENERGY_UP" >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
expect_upgrade "installed 1 energy upgrade at 8 64 0 (speed 0/8, energy 1/8)" -- energy 8 64 0
[ "$(inventory_count "$ENERGY_UP")" = 0 ] \
    || fail "the energy upgrade was not consumed from the hand"
ctl command "gamemode creative @s" >/dev/null
ctl wait 3 >/dev/null
expect_contains 8 64 0 "$SMELTER" "0/26670 FE, progress 0/200"
expect_contains 8 64 0 "$SMELTER" "speed 0/8, energy 1/8"

echo "== U3: the cap is eight, and the ninth is refused =="
ctl command "clear @s" >/dev/null
ctl give "$SPEED_UP" 9 >/dev/null
ctl wait 3 >/dev/null
ctl select "$SPEED_UP" >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
for i in 1 2 3 4 5 6 7 8; do
    expect_upgrade "installed 1 speed upgrade at 14 64 0 (speed $i/8, energy 0/8)" -- speed 14 64 0
done
expect_upgrade "already holds the maximum of 8 speed upgrades" -- speed 14 64 0
[ "$(inventory_count "$SPEED_UP")" = 1 ] \
    || fail "expected the ninth upgrade still in hand, found $(inventory_count "$SPEED_UP")"
expect_contains 14 64 0 "$SMELTER" "speed 8/8, energy 0/8"
expect_contains 14 64 0 "$SMELTER" "progress 0/20"
ctl command "gamemode creative @s" >/dev/null
ctl wait 3 >/dev/null

echo "== U4: the jar's ticks and FE, stepped exactly (149 at 89 FE/t vs 200 at 50 FE/t) =="
# Freeze first, then charge: a charge made while unfrozen spends ticks before
# the freeze lands (measured on attempt 2: 4-6 ticks leaked).
end "tick freeze" >/dev/null
say "mekanism energy 13261 0 64 0"
say "mekanism energy 10000 4 64 0"
ctl wait 4 >/dev/null
tick_steps 148
echo "  after 148 ticks: A progress $(progress_at 0 64 0), FE $(fe_at 0 64 0); B progress $(progress_at 4 64 0), FE $(fe_at 4 64 0)"
[ "$(progress_at 0 64 0)" = 148 ] || fail "the upgraded smelter is not at progress 148 after 148 ticks"
[ "$(fe_at 0 64 0)" = 89 ] || fail "the upgraded smelter spent the wrong FE in 148 ticks (89 left of 13,261 = 148 x 89 spent)"
[ "$(progress_at 4 64 0)" = 148 ] || fail "the plain smelter is not at progress 148 after 148 ticks"
[ "$(fe_at 4 64 0)" = 2600 ] || fail "the plain smelter spent the wrong FE in 148 ticks (2,600 left of 10,000 = 148 x 50 spent)"
tick_steps 1
A_ITEMS=$(items_at 0 64 0)
echo "  after 149 ticks: A items $A_ITEMS"
case "$A_ITEMS" in
    *iron_ingot*) ;;
    *) fail "the upgraded smelter did not produce at its 149th tick: $A_ITEMS" ;;
esac
if [ "$SELFTEST" = 1 ] || [ "$SELFTEST" = upgrades ]; then
    fail "selftest: the upgraded smelter was expected to still be working at tick 149, but it produced (the jar finishes in 149 ticks)"
fi
[ "$(fe_at 0 64 0)" = 0 ] || fail "the upgraded smelter did not spend exactly 13,261 FE (149 x 89)"
[ "$(progress_at 4 64 0)" = 149 ] || fail "the plain smelter finished early (progress $(progress_at 4 64 0) at tick 149)"
case "$(items_at 4 64 0)" in
    *iron_ingot*) fail "the plain smelter produced before its 200th tick" ;;
    *) ;;
esac
tick_steps 51
echo "  after 200 ticks: B items $(items_at 4 64 0)"
case "$(items_at 4 64 0)" in
    *iron_ingot*) ;;
    *) fail "the plain smelter did not produce at its 200th tick" ;;
esac
[ "$(fe_at 4 64 0)" = 0 ] || fail "the plain smelter did not spend exactly 10,000 FE (200 x 50)"

echo "== U5: the Energy Upgrade's buffer clamps fills through the capability =="
say "mekanism energy 0 8 64 0"
say "mekanism energy 26670 10 64 0"
ctl wait 4 >/dev/null
tick_steps 1
echo "  tick 1: C $(fe_at 8 64 0) FE (want 16000, the advanced cube's rate through its cable)"
[ "$(fe_at 8 64 0)" = 16000 ] || fail "tick 1 delivered $(fe_at 8 64 0) FE to the energy-upgraded smelter, expected 16000"
tick_steps 1
[ "$(fe_at 8 64 0)" = 26670 ] || fail "tick 2 delivered $(fe_at 8 64 0) FE in total, expected the multiplied buffer 26,670"
tick_steps 1
[ "$(fe_at 8 64 0)" = 26670 ] || fail "tick 3 moved the buffer past its multiplied capacity: $(fe_at 8 64 0) FE"
[ "$(fe_at 10 64 0)" = 0 ] || fail "the advanced cube did not empty into the upgraded smelter"
echo "  C holds exactly 26,670 FE = 20,000 x 10^(1/8) truncated, and no tick pushes past it"
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null

echo "== U6: removal returns the item and restores the plain baseline =="
ctl command "clear @s" >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
expect_upgrade "removed 1 speed upgrade at 0 64 0 (speed 0/8, energy 0/8)" -- speed remove 0 64 0
[ "$(inventory_count "$SPEED_UP")" = 1 ] \
    || fail "the removed speed upgrade did not come back to the player (found $(inventory_count "$SPEED_UP"))"
ctl command "gamemode creative @s" >/dev/null
ctl wait 3 >/dev/null
expect_contains 0 64 0 "$SMELTER" "progress 0/200, input empty x0, output minecraft:iron_ingot x1"
input_ore 0 64 0
end "tick freeze" >/dev/null
say "mekanism energy 10000 0 64 0"
ctl wait 4 >/dev/null
tick_steps 199
[ "$(progress_at 0 64 0)" = 199 ] || fail "after removal the smelter is not at progress 199 after 199 ticks (progress $(progress_at 0 64 0))"
tick_steps 1
case "$(items_at 0 64 0)" in
    *iron_ingot*) ;;
    *) fail "after removal the smelter did not finish at the plain 200th tick" ;;
esac
[ "$(fe_at 0 64 0)" = 0 ] || fail "after removal the operation did not spend the plain 10,000 FE"
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null
echo "  removed: the item is back, the line is plain 200-tick again, and the next operation took 200 ticks and 10,000 FE"

echo "== U7: the installed upgrades survive a save and relaunch =="
ctl save >/dev/null || true
stop_game
launch
end "tp @s 0.5 64 3.5" >/dev/null
ctl wait 40 >/dev/null
expect_contains 8 64 0 "$SMELTER" "26670/26670 FE"
expect_contains 8 64 0 "$SMELTER" "speed 0/8, energy 1/8"
SAVED=$(ctl command "data get block 8 64 0 upgrades" | jq -r '.chat[0] // ""')
echo "  data get block 8 64 0 upgrades: $SAVED"
case "$SAVED" in
    *"amount: 1"*type:\ 1*|*"type: 1"*amount:\ 1*) ;;
    *) fail "the saved upgrades list did not survive the relaunch: $SAVED" ;;
esac

echo "== U8: every carried shaped recipe in a real crafting table =="
place 0 64 8 minecraft:crafting_table
end "tp @s -0.5 64 8.5" >/dev/null
ctl wait 5 >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
python3 -u "$PORT/tools/craft_check.py" "$SOCK" "$CTL" 0 64 8 \
    || fail "the crafting-table recipe check failed"
ctl command "gamemode creative @s" >/dev/null
ctl wait 3 >/dev/null

echo "PASS: one Speed Upgrade smelts in 149 ticks at 89 FE/t (13,261 FE) against the plain differential's 200 ticks and 10,000 FE in the same run, one Energy Upgrade raises the accepted charge to exactly 26,670 FE through the energy capability and no tick pushes past it, the cap refuses a ninth upgrade, removal returns the item and restores the 200-tick/10,000-FE baseline, the installed upgrades survive a relaunch in the saved list, and every carried shaped recipe crafts"
