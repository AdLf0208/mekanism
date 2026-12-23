#!/usr/bin/env bash
# Bounded in-game leg for slice 58: the ejector route on the item factories
# (upstream TileComponentEjector on TileEntityFactory, which inherits the
# configurable machine's unconditional ejector tick). Slice 57 proved the
# route on the shared smelter/chamber/crusher core; this leg proves the same
# saved switch + face + 10-tick delay drains every process output slot of a
# factory into the inventory on its eject face.
#
# Setup: basic smelting factories at y=64 facing north (so their back/eject
# face is south, z+1), one iron ore in process 0's input slot and 30,000 FE -
# one 200-tick smelt leaves an iron ingot in process 0's output slot (slot 3
# at three processes: inputs 0-2, outputs 3-5).
#
# P1 (eject on): factory A with `eject on` and a chest at its back face
# parses the iron ingot in the chest after the eject delay, A's output slot
# is empty.
# P2 (control, eject off): factory B keeps the ingot in its output slot,
# its chest stays empty.
# P3 (control, no chest): factory C with `eject on` and no inventory on its
# eject face keeps the ingot (nothing to push into).
#
# SELFTEST=eject inverts P1 (expects the ingot to be KEPT): FAIL + EXIT:1
# naming what the chest took.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-factoryeject.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-factoryeject.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismFactoryEject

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

eject_once() { # eject_once ARGS...
    local before line="" n
    before=$(grep -acE '\[CHAT\] eject: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
    say "mekanism eject $*" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        n=$(grep -acE '\[CHAT\] eject: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        case "$before" in ''|*[!0-9]*) before=0 ;; esac
        if [ "$n" -gt "$before" ]; then
            line=$(grep -aE '\[CHAT\] eject: ' "$HORIZON_HOME/logs/latest.log" | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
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
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
slot_data() { # slot_data X Y Z SLOT -> the NBT path reply for one item slot
    ctl command "data get block $1 $2 $3 Items[{Slot:${4}b}]" | jq -r '.chat[0] // ""'
}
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
FACTORY=mekanism:basic_smelting_factory
OUT_SLOT=3 # process 0's output at three processes (inputs 0-2, outputs 3-5)

# One factory's setup: place it facing north, feed one ore into process 0 and
# 30,000 FE, and wait out one 200-tick smelt. $1 x, $2 y, $3 z.
setup_factory() {
    end "setblock $1 $2 $3 $FACTORY[facing=north]" >/dev/null
    ctl wait 10 >/dev/null
    expect_chat "Energy set to" "Energy set to 30000 FE." -- mekanism energy 30000 "$1" "$2" "$3"
    end "item replace block $1 $2 $3 container.0 with minecraft:iron_ore 1" >/dev/null
    wait_ticks 220
    expect_items "$1" "$2" "$3" iron_ingot
}

echo "== P1: eject on - every process output drains into the chest on the eject face =="
setup_factory 0 64 0
end "setblock 0 64 1 minecraft:chest" >/dev/null
expect_eject "eject: on" -- on 0 64 0
wait_ticks 40
out=$(slot_data 0 64 0 "$OUT_SLOT")
echo "  data(0,64,0).Items[{Slot:${OUT_SLOT}b}]: $out"
if [ "$SELFTEST" = "eject" ]; then
    case "$out" in
        *iron_ingot*) ;;
        *) fail "selftest: expected the eject to leave the smelted stack in the factory, but the output slot is empty (the chest took it)" ;;
    esac
fi
case "$out" in
    *iron_ingot*) fail "the eject left the smelted stack in the factory's output slot: '$out'" ;;
esac
expect_items 0 64 1 iron_ingot
echo "  chest parsed the ingot, factory output empty"
shot factory-eject-on

echo "== P2: control - eject off keeps the output in the factory, the chest empty =="
setup_factory 0 64 8
end "setblock 0 64 9 minecraft:chest" >/dev/null
expect_eject "eject: off" -- off 0 64 8
wait_ticks 40
expect_items 0 64 8 iron_ingot
refuse_items 0 64 9 iron_ingot
echo "  factory kept the ingot, chest empty"

echo "== P3: control - eject on with no chest on the face keeps the output =="
setup_factory 0 64 16
expect_eject "eject: on" -- on 0 64 16
wait_ticks 40
expect_items 0 64 16 iron_ingot
echo "  no target inventory: the ingot stays in the factory"

echo "PASS: the factory eject route moves every process output into the inventory on its eject face (chest parsed, output slot empty) while the eject-off and no-chest controls keep theirs"
