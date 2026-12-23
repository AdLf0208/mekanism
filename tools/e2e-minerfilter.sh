#!/usr/bin/env bash
# Bounded in-game leg for slice 56: the Digital Miner's tag and inverse
# whitelist filters (upstream's MinerTagFilter + the miner's inverse mode;
# the port's whitelist was exact ids only).
#
# Setup mirrors the slice-42/54/55 digital-miner legs: miners at y=64 with
# radius 2, 5,000 FE (or 1,000 for the one-block inverse check) and one
# whitelisted ore inside the radius.
#
# F1 (tag filter): miner A has `/mekanism miner whitelist tag c:ores/iron`.
# After it mines, the tagged iron ore at 2,64,0 is gone, the untagged
# gold ore at 1,64,1 (same volume, not whitelisted) still stands, the
# output slots parse the raw_iron drop and the buffer dropped by exactly
# 1,000 FE.
# F2 (inverse mode): miner B has `inverse on` and one listed id
# (minecraft:gold_ore) plus the terrain ids it walks over (stone, end_stone,
# bedrock, obsidian) so the scan reaches the ores. The listed gold ore at
# 1,64,8 stands, the unlisted iron ore at 2,64,8 is mined, one block's FE
# is spent and the drop is in the slots.
#
# SELFTEST=minerfilter flips F2's assertion (expects the listed ore to have
# been mined): FAIL + EXIT:1 naming the standing ore.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-minerfilter.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-minerfilter.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismMinerFilter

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
end "tp @s 0.5 64 3.5 180 15" >/dev/null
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
miner_once() { # miner_once ARGS...
    local before line="" n
    before=$(grep -acE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
    say "mekanism miner $*" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        n=$(grep -acE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        case "$before" in ''|*[!0-9]*) before=0 ;; esac
        if [ "$n" -gt "$before" ]; then
            line=$(grep -aE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_miner() { # expect_miner TEXT -- ARGS...
    local want="$1" line
    shift 2
    line=$(miner_once "$@")
    echo "  miner $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism miner $* to say '$want', got '$line'" ;;
    esac
}
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
info_once() { # info_once X Y Z BLOCK_ID
    local before after line=""
    before=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "mekanism info $1 $2 $3" >/dev/null
    ctl wait 4 >/dev/null
    sleep 0.5
    after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$after" in ''|*[!0-9]*) after=0 ;; esac
    if [ "$after" -gt "$before" ]; then
        line=$(grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
    fi
    printf '%s' "$line"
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
MINER=mekanism:digital_miner

# One miner's setup: place, radius, energy. $1 x, $2 y, $3 z.
setup_miner() {
    end "setblock $1 $2 $3 $MINER[facing=north]" >/dev/null
    ctl wait 10 >/dev/null
    expect_miner "miner: radius set to 2" -- radius 2 "$1" "$2" "$3"
    expect_chat "Energy set to" "Energy set to $4 FE." -- mekanism energy "$4" "$1" "$2" "$3"
}

echo "== F1: tag filter - the tagged iron ore is mined, the untagged gold ore stands =="
setup_miner 0 64 0 5000
expect_miner "miner: whitelist add #c:ores/iron" -- whitelist tag c:ores/iron 0 64 0
end "setblock 2 64 0 minecraft:iron_ore" >/dev/null
end "setblock 1 64 1 minecraft:gold_ore" >/dev/null
wait_ticks 240
iron=$(block_name 2 64 0)
gold=$(block_name 1 64 1)
echo "  block(2,64,0): $iron"
echo "  block(1,64,1): $gold"
[ "$iron" != "minecraft:iron_ore" ] || fail "the tag-filtered iron ore at 2,64,0 was not mined (still standing)"
[ "$gold" = "minecraft:gold_ore" ] || fail "the untagged gold ore at 1,64,1 was disturbed (now '$gold')"
expect_items 0 64 0 raw_iron
[ "$(fe_at 0 64 0)" = 4000 ] || fail "the miner did not spend exactly 1000 FE for one block (buffer $(fe_at 0 64 0) of 5000)"
echo "  tagged ore mined, untagged ore standing, drop in slots, 5000 -> 4000 FE"
shot minerfilter-tag

echo "== F2: inverse mode - everything is mined except the listed id =="
setup_miner 0 64 8 1000
expect_miner "miner: whitelist add minecraft:gold_ore" -- whitelist add minecraft:gold_ore 0 64 8
for terrain in minecraft:stone minecraft:end_stone minecraft:bedrock minecraft:obsidian; do
    expect_miner "miner: whitelist add $terrain" -- whitelist add "$terrain" 0 64 8
done
expect_miner "miner: inverse on" -- inverse on 0 64 8
end "setblock 1 64 8 minecraft:gold_ore" >/dev/null
end "setblock 2 64 8 minecraft:iron_ore" >/dev/null
wait_ticks 240
listed=$(block_name 1 64 8)
unlisted=$(block_name 2 64 8)
echo "  block(1,64,8) listed gold: $listed"
echo "  block(2,64,8) unlisted iron: $unlisted"
if [ "$SELFTEST" = "minerfilter" ]; then
    [ "$listed" != "minecraft:gold_ore" ] || fail "selftest: expected the inverse filter to mine the listed ore, but it stands: minecraft:gold_ore at 1,64,8"
fi
[ "$listed" = "minecraft:gold_ore" ] || fail "the inverse filter mined the listed id (now '$listed' at 1,64,8)"
[ "$unlisted" != "minecraft:iron_ore" ] || fail "the inverse filter did not mine the unlisted iron ore at 2,64,8"
expect_items 0 64 8 raw_iron
[ "$(fe_at 0 64 8)" = 0 ] || fail "the miner did not spend exactly 1000 FE for one block (buffer $(fe_at 0 64 8) of 1000)"
info_line=$(info_once 0 64 8 "$MINER")
echo "  info(0,64,8): $info_line"
case "$info_line" in
    *", inverse"*) ;;
    *) fail "the info line does not report the inverse mode: '$info_line'" ;;
esac
echo "  listed ore standing, unlisted ore mined, drop in slots, 1000 -> 0 FE"
shot minerfilter-inverse

echo "PASS: the tag filter mined the tagged ore while the untagged ore stood, and inverse mode mined everything except the listed id"
