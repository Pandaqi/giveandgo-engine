#!/usr/bin/env bash
# Shared dev capture helper for stills and short clips of any mode.
#
# Run from the game project root:
#   giveandgo-engine/tools/dev/capture.sh still <name> scene=teamshot out=docs/media/clips
#   giveandgo-engine/tools/dev/capture.sh clip  <name> scene=menu seconds=5 out=docs/media/clips
#   giveandgo-engine/tools/dev/capture.sh still demo scene=res://modules/foodball/foodball.tscn kitchen=1 out=docs/media
#
# Any key from giveandgo-engine/tools/dev/capture.gd can be passed as key=value.
# Still keys: name= scene= seconds= boot= stills=1.0,2.5 out=<folder> bot=1 assist=1
# players=N hires=1 sweep=1 tuning=1 settings=1 seed=N replay=record|<tape>
# gif=1 webm=1 (plus the game keys a game scene understands: ruleset= kitchen=
# arena= level= mode= ...). Clips: clip=1 seconds=N out=<folder>.
# Stills are PNG files (1280x720) saved straight from the game window; clips
# are H.264 MP4 files encoded from Movie Maker frames with ffmpeg. Tapes and
# clips go to <out>/replays unless replay_dir=<folder> is given. All of these
# need a display session and ffmpeg on PATH.
set -euo pipefail

KIND="${1:-still}"
NAME="${2:-capture}"
shift 2 || true

ENGINE="$(cd "$(dirname "$0")/../.." && pwd)"
ROOT="$(pwd)"
if [ -x "$ROOT/../engines/godot-v4.8.exe" ]; then
    GODOT="$ROOT/../engines/godot-v4.8.exe"
else
    GODOT="$ROOT/engines/godot-v4.8.exe"
fi
OUT_REL="docs/media"
EXTRA=()
for arg in "$@"; do
    case "$arg" in
        out=*) OUT_REL="${arg#out=}" ;;
        *) EXTRA+=("$arg") ;;
    esac
done
OUT_DIR="$ROOT/$OUT_REL"
mkdir -p "$OUT_DIR"
OUT_WIN="$(cygpath -m "$OUT_DIR")"

if [ "$KIND" = "still" ]; then
    LOG="$(mktemp)"
    if ! "$GODOT" --path "$ROOT" --script res://giveandgo-engine/tools/dev/capture.gd -- \
        name="$NAME" out="$OUT_WIN" ${EXTRA[@]+"${EXTRA[@]}"} > "$LOG" 2>&1; then
        cat "$LOG"
        rm -f "$LOG"
        exit 1
    fi
    grep -E "capture:|ERROR|SCRIPT" "$LOG" || true
    if grep -q "SCRIPT ERROR" "$LOG"; then
        cat "$LOG"
        rm -f "$LOG"
        exit 1
    fi
    rm -f "$LOG"
elif [ "$KIND" = "clip" ]; then
    TMP="$(mktemp -d)"
    trap 'rm -rf "$TMP"' EXIT
    if ! "$GODOT" --path "$ROOT" --write-movie "$(cygpath -m "$TMP/frame.png")" --fixed-fps 60 \
        --script res://giveandgo-engine/tools/dev/capture.gd -- clip=1 name="$NAME" ${EXTRA[@]+"${EXTRA[@]}"} > "$TMP/log.txt" 2>&1; then
        cat "$TMP/log.txt"
        exit 1
    fi
    grep -E "capture:|SCRIPT ERROR" "$TMP/log.txt" || true
    if ! ls "$TMP"/frame*.png >/dev/null 2>&1; then
        echo "clip: no frames were written" >&2
        cat "$TMP/log.txt" >&2
        exit 1
    fi
    ffmpeg -y -loglevel error -framerate 60 -i "$TMP/frame%08d.png" \
        -c:v libx264 -preset medium -crf 22 -pix_fmt yuv420p -movflags +faststart \
        "$OUT_WIN/$NAME.mp4"
    echo "clip: $OUT_REL/$NAME.mp4"
else
    echo "usage: giveandgo-engine/tools/dev/capture.sh <still|clip> <name> key=value..." >&2
    exit 2
fi
