#!/usr/bin/env bash
# Full local check for the scaffold. Needs Rokit tools on PATH:
#   export PATH="$HOME/.rokit/bin:$PATH"
set -uo pipefail
cd "$(dirname "$0")/.."

status=0
step() {
	echo ""
	echo "== $1"
	shift
	"$@" || status=1
}

step "format check (stylua)" stylua --check src tests
step "lint (selene)" selene src tests
step "sourcemap (rojo)" rojo sourcemap default.project.json -o sourcemap.json
DEFS="${LUAU_DEFS:-/tmp/globalTypes.d.luau}"
if [ ! -f "$DEFS" ]; then
	curl -sSL -o "$DEFS" https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
fi
step "types (luau-lsp analyze)" luau-lsp analyze --platform=roblox --definitions="$DEFS" --sourcemap=sourcemap.json src/
step "pure logic tests (lune)" lune run tests/settings.spec.luau
step "audio data tests (lune)" lune run tests/audio.spec.luau
step "profile flow tests (lune)" lune run tests/profile.spec.luau
step "cutscene data tests (lune)" lune run tests/cutscene.spec.luau
step "progress flow tests (lune)" lune run tests/progress.spec.luau
step "trial one tests (lune)" lune run tests/trial.spec.luau
step "baton chain combat tests (lune)" lune run tests/combat.spec.luau
step "counter and poise tests (lune)" lune run tests/round116.spec.luau
step "gamepad, key and glyph tests (lune)" lune run tests/round117.spec.luau
step "signal kit and HUD tests (lune)" lune run tests/round118.spec.luau
step "vfx kit and quality tests (lune)" lune run tests/round119.spec.luau
step "burning platform fire tests (lune)" lune run tests/round120.spec.luau
step "hub stats and save v6 tests (lune)" lune run tests/round121.spec.luau
step "charge, patrons and Lantern Ring tests (lune)" lune run tests/round122.spec.luau
step "all Patron gifts tests (lune)" lune run tests/round123.spec.luau
step "audio gaps, layers and mixer tests (lune)" lune run tests/round124.spec.luau
step "Pier Nine hub and fire flag tests (lune)" lune run tests/round125.spec.luau
step "Conductor boss tests (lune)" lune run tests/round126.spec.luau
step "Conductor mesh and frame tests (lune)" lune run tests/round127.spec.luau
step "round 128 QA gate tests (lune)" lune run tests/round128.spec.luau
step "dodge fatigue balance tests (lune)" lune run tests/round130.spec.luau
step "split module wiring tests (lune)" lune run tests/split.spec.luau
step "balance simulation (lune)" lune run tests/balance.spec.luau
step "hub memory tests (lune)" lune run tests/hub.spec.luau
step "reward aftermath tests (lune)" lune run tests/aftermath.spec.luau
step "dev hook tests (lune)" lune run tests/devhook.spec.luau
step "copy table tests (lune)" lune run tests/text.spec.luau
step "air and sky tests (lune)" lune run tests/air.spec.luau
step "menu and loading tests (lune)" lune run tests/menu.spec.luau
step "animation state and ease tests (lune)" lune run tests/anim.spec.luau
step "walk input tests (lune)" lune run tests/moveguard.spec.luau
step "server movement check tests (lune)" lune run tests/movecheck.spec.luau
step "enemy net interpolation tests (lune)" lune run tests/enemynet.spec.luau
step "grand carriage tests (lune)" lune run tests/train.spec.luau
step "craft pass 4 tests (lune)" lune run tests/craft.spec.luau
mkdir -p build
step "build place (rojo)" rojo build -o build/Place.rbxlx
step "performance budget tests (lune)" lune run tests/performance.spec.luau

echo ""
if [ "$status" -eq 0 ]; then
	echo "ALL CHECKS PASSED"
else
	echo "SOME CHECKS FAILED"
fi
exit "$status"
