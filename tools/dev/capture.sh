#!/usr/bin/env bash
# Dev capture helper for stills and short clips of any mode.
#
#   tools/dev/capture.sh still <name> scene=campaign level=0 mode=0 stills=0.8,2.0 out=docs/media/campaign
#   tools/dev/capture.sh clip  <name> scene=arcade start=1 seconds=5 out=docs/media/clips
#   tools/dev/capture.sh still demo scene=arcade seconds=6 replay=record gif=1 webm=1
#   tools/dev/capture.sh still demo-replay scene=arcade seconds=6 replay=demo out=docs/media/replays
#
# Any key from tools/dev/capture.gd can be passed as key=value. Stills are PNG
# files (1280x720) saved straight from the game window; clips are H.264 MP4
# files encoded from Movie Maker frames with ffmpeg. `replay=record` saves the
# run's PlayerIntent tape (<name>.replay); `replay=<name|path>` plays a tape
# back; `gif=1` / `webm=1` export the captured run to <name>.gif / <name>.webm
# with ffmpeg. Tapes and clips go to <out>/replays unless replay_dir=<folder>
# is given. All of these need a display session and ffmpeg on PATH.
set -euo pipefail

KIND="${1:-still}"
NAME="${2:-capture}"
shift 2 || true

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GODOT="$ROOT/engines/godot-v4.8.exe"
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
    if ! "$GODOT" --path "$ROOT" --script res://tools/dev/capture.gd -- \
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
        --script res://tools/dev/capture.gd -- clip=1 name="$NAME" ${EXTRA[@]+"${EXTRA[@]}"} > "$TMP/log.txt" 2>&1; then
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
    echo "usage: tools/dev/capture.sh <still|clip> <name> key=value..." >&2
    exit 2
fi
