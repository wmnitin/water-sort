#!/usr/bin/env bash
# Render portrait design-preview screenshots with Godot 4.7.
# Usage:
#   tools/capture_previews.sh
#   tools/capture_previews.sh --only=twilight-play
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT:-godot}"
if [[ ! -x "$GODOT_BIN" && -x "${HOME}/godot/Godot_v4.7-stable_linux.x86_64" ]]; then
	GODOT_BIN="${HOME}/godot/Godot_v4.7-stable_linux.x86_64"
fi
ARGS=(
	"$GODOT_BIN"
	--path "$ROOT"
	--rendering-method gl_compatibility
	--rendering-driver opengl3
	--audio-driver Dummy
	--
	--capture
	"$@"
)
if [[ -z "${DISPLAY:-}" ]]; then
	exec xvfb-run -a -s "-screen 0 1200x2100x24" "${ARGS[@]}"
else
	exec "${ARGS[@]}"
fi
