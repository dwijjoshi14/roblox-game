#!/usr/bin/env bash
# Re-create .agents/skills from upstream (not committed, because it is third-party content).
#   ./scripts/install-skills.sh
# Installs:
#   - 23 skills from EL4CTEO/roblox-skills (MIT) with its own installer
#   - 10 unique skills from TabooHarmony/roblox-brain
#   - 12 unique skills from nonlooped/roblox-suite
# Existing skill folders are kept (no overwrite).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

git clone --depth 1 https://github.com/EL4CTEO/roblox-skills.git "$TMP/roblox-skills"
"$TMP/roblox-skills/scripts/install.sh" --project "$ROOT"

git clone --depth 1 https://github.com/TabooHarmony/roblox-brain.git "$TMP/brain"
git clone --depth 1 https://github.com/nonlooped/roblox-suite.git "$TMP/suite"

DEST="$ROOT/.agents/skills"
for f in $(find "$TMP/brain/skills" -maxdepth 3 -name SKILL.md) $(find "$TMP/suite" -maxdepth 2 -name SKILL.md); do
	d="$(dirname "$f")"
	n="$(basename "$d")"
	if [ ! -e "$DEST/$n" ]; then
		cp -r "$d" "$DEST/$n"
		echo "added $n"
	fi
done
echo "Total skills: $(ls "$DEST" | wc -l)"
