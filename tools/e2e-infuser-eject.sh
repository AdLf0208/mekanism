#!/usr/bin/env bash
# Bounded in-game leg for slice 67: the Metallurgic Infuser's eject route.
# The route itself shipped in 0.2.59 (slice 60: `MetallurgicPart` runs the
# shared `eject_route_tick` on its alloy output slot, slot 2); this leg is its
# first in-game proof. Upstream `TileComponentEjector` on the infuser's ITEM
# transmission, the command is the fallback for upstream's GUI side config
# (the slice-43/54/55/60 precedent).
#
# Setup: infuser facing north, a Basic Chemical Tank one block west holding
# redstone (the infuse chemical the machine pulls through `mekanism:chemical`),
# the eject target (the chest) one block east.
#
# E1 (eject on): `/mekanism eject side east output` + `/mekanism eject on` on an
# infuser charged with one operation's energy, one copper ingot and the
# redstone tank beside it: after the 200-tick operation the alloy_infused is
# in the chest and the infuser's output slot (slot 2) is empty.
# E2 (control, eject off): infuser B keeps the alloy in its output slot, its
# chest empty.
# E3 (control, no chest): infuser C with eject on and no inventory on the face
# keeps the alloy.
#
# SELFTEST=eject inverts E1 (expects the alloy to be KEPT): FAIL + EXIT:1
# naming the chest.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-infusereject.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-infusereject.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismInfuserEject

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
end "tp @s 0.5 64 -5.5 0 15" >/dev/null
for _ in $(seq 1 120); do
    ctl wait 5 >/dev/null
    [ "$(ctl block 0 63 0 | jq -r '.loaded // false')" = true ] && break
done
end "fill -8 63 -8 26 84 30 minecraft:stone" >/dev/null
end "fill -8 64 -8 26 84 30 minecraft:air" >/dev/null
end "kill @e[type=!player]" >/dev/null
end "difficulty peaceful" >/dev/null
end "gamerule doMobSpawning false" >/dev/null
ctl wait 20 >/dev/null
wait_ticks() { local n=$1; while [ "$n" -gt 0 ]; do ctl wait 10 >/dev/null; n=$((n - 10)); done; }
# Screenshots are part of this same leg (owner ruling 2026-12-16): the
# hosted workflow exports SHOT_DIR and mirrors the frames for read-open.
shot() { # shot NAME
    [ -n "${SHOT_DIR:-}" ] || return 0
    mkdir -p "$SHOT_DIR"
    if ctl screenshot "$SHOT_DIR/$1.png" >/dev/null 2>&1; then
        echo "  screenshot: $SHOT_DIR/$1.png"
    else
        echo "  screenshot $1 failed (no frame)"
    fi
}

block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
place() {
    end "setblock $1 $2 $3 $4" >/dev/null
    ctl wait 2 >/dev/null
    [ "$(block_name "$1" "$2" "$3")" = "$4" ] \
        || fail "expected $4 at $1,$2,$3, got '$(block_name "$1" "$2" "$3")'"
}
input_item() { end "item replace block $1 $2 $3 container.$4 with $5 1" >/dev/null; ctl wait 2 >/dev/null; }
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
slot_data() { block_data "$1" "$2" "$3" "Items[{Slot:${4}b}]"; }
expect_items() { # expect_items X Y Z NEEDLE
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(block_data "$1" "$2" "$3" Items)
        case "$line" in
            *"$4"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).Items: $line"
    [ "$ok" = 1 ] || fail "expected Items at $1,$2,$3 to contain $4, got '$line'"
}
refuse_items() { # refuse_items X Y Z NEEDLE
    local line
    line=$(block_data "$1" "$2" "$3" Items)
    echo "  data($1,$2,$3).Items: $line"
    case "$line" in
        *"$4"*) fail "expected Items at $1,$2,$3 NOT to contain $4, got '$line'" ;;
    esac
}
# One answer line of a given chat prefix, sent once and waited on by log-line
# count (a moving command must never be retried).
answer_once() { # answer_once PREFIX -- FULL_COMMAND_AFTER_SLASH...
    local prefix=$1
    shift 2
    local before n line=""
    before=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "$*" >/dev/null
    for _ in $(seq 1 200); do
        ctl wait 4 >/dev/null
        n=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        if [ "$n" -gt "$before" ]; then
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
    line=$(answer_once "$prefix" -- "$@")
    echo "  $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /$* to say '$want', got '$line'" ;;
    esac
}
eject_once() { answer_once 'eject: ' -- mekanism eject "$@"; }
expect_eject() { # expect_eject TEXT -- ARGS...
    local want="$1" line
    shift 2
    line=$(eject_once "$@")
    echo "  eject $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism eject $* to say '$want', got '$line'" ;;
    esac
}
info_once() { # info_once X Y Z BLOCK_ID
    local before after line=""
    before=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "mekanism info $1 $2 $3" >/dev/null
    for _ in $(seq 1 40); do
        ctl wait 4 >/dev/null
        after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$after" in ''|*[!0-9]*) after=0 ;; esac
        if [ "$after" -gt "$before" ]; then
            sleep 0.2
            line=$(grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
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
chem_lines() { grep -acE '\[CHAT\] chemical: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
chem_last() { grep -aE '\[CHAT\] chemical: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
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

INFUSER=mekanism:metallurgic_infuser
TANK=mekanism:basic_chemical_tank

# An infuser at X,64,0 facing north with a redstone tank one block west, one
# copper ingot in its input slot and two operations of energy: one 200-tick
# operation makes one alloy_infused in output slot 2.
setup_infuser() { # setup_infuser X
    local x=$1
    end "setblock $((x - 1)) 64 0 $TANK" >/dev/null
    end "setblock $x 64 0 $INFUSER[facing=north]" >/dev/null
    ctl wait 10 >/dev/null
    input_item "$x" 64 0 0 minecraft:copper_ingot
    expect_chem "inserted 20 mekanism:redstone into mekanism:basic_chemical_tank (20/64000)" \
        -- insert 20 mekanism:redstone "$((x - 1))" 64 0
    expect_chat "Energy set to" "Energy set to 20000 FE." -- mekanism energy 20000 "$x" 64 0
}

echo "== E1: infuser eject on - the alloy moves into the chest on the eject face =="
setup_infuser 0
place 1 64 0 minecraft:chest
expect_eject "eject: side east output" -- side east output 0 64 0
expect_eject "eject: on" -- on 0 64 0
expect_contains 0 64 0 "$INFUSER" "eject east"
wait_ticks 240
out=$(slot_data 0 64 0 2)
echo "  data(0,64,0).Items[{Slot:2b}]: $out"
if [ "$SELFTEST" = "eject" ]; then
    case "$out" in
        *alloy_infused*) ;;
        *) fail "selftest: expected the eject to leave the alloy in the infuser, but the output slot is empty (the chest took it)" ;;
    esac
fi
case "$out" in
    *alloy_infused*) fail "the eject left the alloy in the infuser's output slot: '$out'" ;;
esac
expect_items 1 64 0 alloy_infused
echo "  chest parsed the alloy, infuser output empty"
shot infuser-eject

echo "== E2: control - eject off keeps the alloy in the machine, the chest empty =="
setup_infuser 4
place 5 64 0 minecraft:chest
expect_eject "eject: off" -- off 4 64 0
wait_ticks 240
expect_items 4 64 0 alloy_infused
refuse_items 5 64 0 alloy_infused
echo "  machine kept the alloy, chest empty"

echo "== E3: control - eject on with no chest on the face keeps the alloy =="
setup_infuser 8
expect_eject "eject: on" -- on 8 64 0
wait_ticks 240
expect_items 8 64 0 alloy_infused
echo "  no target inventory: the alloy stays in the machine"

echo "PASS: the Metallurgic Infuser's eject route moves its alloy output into the chest on the eject face (the chest parsed mekanism:alloy_infused while the infuser's slot 2 emptied) with the eject-off and no-target controls keeping theirs"
