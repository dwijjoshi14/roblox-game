#!/usr/bin/env bash
# Thin wrapper around the project-local Blender (Linux cloud VM).
# On Windows, call Blender directly; see docs/blender-pipeline.md.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Local X11/GL libraries extracted from .deb packages, only needed on the cloud VM.
export LD_LIBRARY_PATH="$ROOT/tools/blender-deps/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
exec "$ROOT/tools/blender/blender" "$@"
