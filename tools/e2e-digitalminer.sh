#!/usr/bin/env bash
# Bounded in-game leg for slice 42: the Digital Miner's whitelist
# mining core.
#
# S1 (config): a miner at 0,64,0 has its radius set to a parsed 2 and
# its whitelist built by command (`minecraft:iron_ore`,
# `minecraft:gold_ore`), read back parsed (`miner: radius 2 whitelist
# 2 [minecraft:iron_ore, minecraft:gold_ore]`). The command miner B at
# 16,64,0 keeps an empty whitelist.
# S2 (mine): with 5,000 FE set parsed in each buffer, A breaks exactly
# its two whitelisted ores over its 80-tick attempts (iron at 2,64,0,
# gold at 0,64,2), spending exactly 1,000 FE per block (buffer
# 5,000 -> 3,000), drops landing in its output slots (raw_iron first,
# raw_gold second, saved Items read back). The non-whitelisted
# diamond ore at 1,64,1 and the stone at 0,64,-2 inside the radius
# stay standing, untouched.
# S3 (empty whitelist control): B breaks nothing (its iron ore at
# 18,64,0 still stands, buffer untouched at 5,000).
#
# SELFTEST=digital-miner flips S3 (expects B to have mined): FAIL +
# EXIT:1 naming the observed block and buffer.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-digitalminer.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-digitalminer.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismDigitalminer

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

# One `miner: ` answer line, sent once and waited on by log-line count
# (a mutating command must never be retried).
miner_lines() { grep -acE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0; }
miner_once() { # miner_once ARGS...
    local before line="" n
    before=$(miner_lines)
    say "mekanism miner $*" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        n=$(miner_lines)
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
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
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
MINER=mekanism:digital_miner

echo "== S1: config parsed — radius 2, whitelist iron+gold on A; B empty =="
end "setblock 0 64 0 $MINER" >/dev/null
end "setblock 16 64 0 $MINER" >/dev/null
ctl wait 10 >/dev/null
expect_miner "miner: radius set to 2" -- radius 2 0 64 0
expect_miner "miner: whitelist add minecraft:iron_ore (1 entries: minecraft:iron_ore)" -- whitelist add minecraft:iron_ore 0 64 0
expect_miner "miner: whitelist add minecraft:gold_ore (2 entries: minecraft:iron_ore, minecraft:gold_ore)" -- whitelist add minecraft:gold_ore 0 64 0
expect_miner "miner: radius 2 whitelist 2 [minecraft:iron_ore, minecraft:gold_ore]" -- whitelist list 0 64 0
expect_miner "miner: radius 10 whitelist 0 []" -- whitelist list 16 64 0
expect_contains 0 64 0 "$MINER" "radius 2, whitelist 2 [minecraft:iron_ore, minecraft:gold_ore]"
echo "  whitelist readback parsed on both miners (A configured, B empty at default radius 10)"

echo "== S2: A mines exactly its whitelisted ores at 1,000 FE each =="
end "setblock 2 64 0 minecraft:iron_ore" >/dev/null
end "setblock 0 64 2 minecraft:gold_ore" >/dev/null
end "setblock 1 64 1 minecraft:diamond_ore" >/dev/null
end "setblock 0 64 -2 minecraft:stone" >/dev/null
end "setblock 18 64 0 minecraft:iron_ore" >/dev/null
ctl wait 10 >/dev/null
say "mekanism energy 5000 0 64 0" >/dev/null
expect_saved 0 64 0 energy 5000
say "mekanism energy 5000 16 64 0" >/dev/null
expect_saved 16 64 0 energy 5000
ctl wait 500 >/dev/null
echo "  blocks after mining: iron(2,64,0)=$(block_name 2 64 0), gold(0,64,2)=$(block_name 0 64 2), diamond(1,64,1)=$(block_name 1 64 1), stone(0,64,-2)=$(block_name 0 64 -2)"
[ "$(block_name 2 64 0)" = "minecraft:air" ] || fail "the whitelisted iron ore at 2,64,0 was not mined (still $(block_name 2 64 0))"
[ "$(block_name 0 64 2)" = "minecraft:air" ] || fail "the whitelisted gold ore at 0,64,2 was not mined (still $(block_name 0 64 2))"
[ "$(block_name 1 64 1)" = "minecraft:diamond_ore" ] || fail "the non-whitelisted diamond ore at 1,64,1 was mined or moved (now $(block_name 1 64 1))"
[ "$(block_name 0 64 -2)" = "minecraft:stone" ] || fail "the non-whitelisted stone at 0,64,-2 was mined or moved (now $(block_name 0 64 -2))"
[ "$(fe_at 0 64 0)" = 3000 ] || fail "A did not spend exactly 2000 FE for two blocks (buffer $(fe_at 0 64 0) of 5000)"
expect_contains 0 64 0 "$MINER" "3000/50000 FE"
expect_contains 0 64 0 "$MINER" "output minecraft:raw_iron x1"
items_line=$(block_data 0 64 0 Items)
echo "  data(0,64,0).Items: $items_line"
case "$items_line" in
    *raw_iron*raw_gold*|*raw_gold*raw_iron*) ;;
    *) fail "A's saved output slots do not hold both drops parsed: $items_line" ;;
esac
echo "  A mined exactly the whitelisted ores: buffer 5000 -> 3000 parsed (2 x 1000 FE), drops in slots parsed, diamond ore and stone untouched"

echo "== S3: the empty-whitelist miner B makes nothing =="
if [ "$SELFTEST" = "digital-miner" ]; then
    # Flipped on purpose: B must NOT mine, so this fails naming the
    # observed block and buffer.
    [ "$(block_name 18 64 0)" = "minecraft:air" ] \
        || fail "selftest: B was expected to have mined the iron ore at 18,64,0, but it still stands (observed block $(block_name 18 64 0), buffer $(fe_at 16 64 0) of 5000)"
fi
[ "$(block_name 18 64 0)" = "minecraft:iron_ore" ] || fail "B mined without a whitelist (block now $(block_name 18 64 0))"
[ "$(fe_at 16 64 0)" = 5000 ] || fail "B spent FE without a whitelist (buffer $(fe_at 16 64 0) of 5000)"
expect_contains 16 64 0 "$MINER" "5000/50000 FE, progress"
expect_contains 16 64 0 "$MINER" "whitelist 0 []"
echo "  B's ore still stands parsed, buffer untouched at 5000, whitelist empty parsed"

echo "PASS: a placed Digital Miner with a parsed whitelist (iron+gold, radius 2) breaks exactly its whitelisted ores in its window spending exactly 1000 FE per block (5000 -> 3000) with drops in its output slots, non-whitelisted neighbours untouched; an empty-whitelist miner beside the same ore makes nothing (buffer untouched)"
