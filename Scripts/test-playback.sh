#!/usr/bin/env bash
# Plays small generated videos in the real app (debug build) and checks that each one opens, has the
# right picture size and tracks, and moves forward. Damaged files must fail without a crash.
# Runs in the background with an empty profile: no window comes forward, your library isn't touched.
# Needs ffmpeg (brew install ffmpeg) to make the videos.
# Usage: Scripts/test-playback.sh [metal|opengl]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RENDERER="${1:-metal}"
APP="$ROOT/.build/debug/Lumora"
command -v ffmpeg >/dev/null || { echo "error: ffmpeg is needed — brew install ffmpeg" >&2; exit 1; }
[[ -x "$APP" ]] || (cd "$ROOT" && swift build)

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
MEDIA="$WORK/media"
mkdir -p "$MEDIA"

printf '1\n00:00:00,000 --> 00:00:20,000\nHello\n' > "$WORK/s.srt"
VIDEO=(-f lavfi -i "testsrc2=size=640x360:rate=24:duration=12")
SOUND=(-f lavfi -i "sine=440:sample_rate=48000:duration=12")
make_video() { ffmpeg -v error -y "$@" </dev/null; }
make_video "${VIDEO[@]}" "${SOUND[@]}" -c:v libx264 -pix_fmt yuv420p -c:a aac "$MEDIA/h264.mp4"
make_video "${VIDEO[@]}" "${SOUND[@]}" "${SOUND[@]}" -i "$WORK/s.srt" -map 0 -map 1 -map 2 -map 3 \
    -c:v libx265 -x265-params log-level=error -pix_fmt yuv420p10le -c:a ac3 -c:s ass "$MEDIA/hevc10-tracks.mkv"
SVT_LOG=1 make_video "${VIDEO[@]}" "${SOUND[@]}" -c:v libsvtav1 -preset 12 -c:a libopus "$MEDIA/av1.mkv" 2>/dev/null
make_video "${VIDEO[@]}" "${SOUND[@]}" -c:v libvpx-vp9 -deadline realtime -cpu-used 8 -c:a libopus "$MEDIA/vp9.webm"
make_video "${VIDEO[@]}" "${SOUND[@]}" -c:v mpeg4 -c:a libmp3lame "$MEDIA/mpeg4.avi"
make_video "${SOUND[@]}" -c:a flac "$MEDIA/audio.flac"
head -c 120000 "$MEDIA/hevc10-tracks.mkv" > "$MEDIA/cut-off.mkv"
head -c 50000 /dev/urandom > "$MEDIA/garbage.mkv"

play() {
    local name="$1" out="$WORK/$1" status=0 pid
    mkdir -p "$out/home"
    CFFIXED_USER_HOME="$out/home" LUMORA_BACKGROUND=1 LUMORA_MUTE=1 LUMORA_RENDERER="$RENDERER" LUMORA_OPEN="$MEDIA/$name" \
        LUMORA_SNAPSHOT_DIR="$out" LUMORA_SNAPSHOT_STEPS=5 "$APP" > "$out/log" 2>&1 &
    pid=$!
    for _ in $(seq 1 40); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 1
    done
    if kill -0 "$pid" 2>/dev/null; then
        kill -9 "$pid"
        echo "did not quit" > "$out/status"
        return
    fi
    wait "$pid" || status=$?
    echo "$status" > "$out/status"
}

# check <file> <picture size or -> <audio tracks> <subtitle tracks>
FAILED=0
check() {
    local name="$1" size="$2" audio="$3" subs="$4" line problem=""
    if [[ "$(cat "$WORK/$name/status")" != 0 ]]; then
        problem="exit status $(cat "$WORK/$name/status")"
    elif [[ "$size" != refused ]]; then
        line="$(grep -m1 '^\[debug\] title=' "$WORK/$name/log" || true)"
        problem="$(LINE="$line" python3 - "$size" "$audio" "$subs" <<'PY'
import os, re, sys
line, (size, audio, subs) = os.environ["LINE"], sys.argv[1:]
def tracks(name):
    found = re.search(name + r"=\[(.*?)\] ", line)
    return len(re.findall(r'"(?:[^"\\]|\\.)*"', found.group(1))) if found else -1
seconds = float((re.search(r" t=([\d.]+)", line) or [0, 0])[1])
wrong = []
if "media=true" not in line: wrong.append("not opened")
if seconds < 1: wrong.append(f"stuck at {seconds} s")
if size != "-" and f"size=({size})" not in line: wrong.append("wrong picture size")
if tracks("audio") != int(audio): wrong.append(f"{tracks('audio')} audio tracks, expected {audio}")
if tracks("subs") != int(subs): wrong.append(f"{tracks('subs')} subtitle tracks, expected {subs}")
print(", ".join(wrong))
PY
)"
    fi
    if [[ -n "$problem" ]]; then
        echo "FAIL  $name: $problem"
        grep -m1 '^\[debug\] title=' "$WORK/$name/log" | cut -c1-300 || tail -5 "$WORK/$name/log"
        FAILED=1
    else
        echo "ok    $name"
    fi
}

FILES=(h264.mp4 hevc10-tracks.mkv av1.mkv vp9.webm mpeg4.avi audio.flac cut-off.mkv garbage.mkv)
# Three at a time: quick, without starving the players of CPU.
for ((i = 0; i < ${#FILES[@]}; i += 3)); do
    for name in "${FILES[@]:i:3}"; do play "$name" & done
    wait
done

echo "Renderer: $RENDERER"
check h264.mp4 "640.0, 360.0" 1 0
check hevc10-tracks.mkv "640.0, 360.0" 2 1
check av1.mkv "640.0, 360.0" 1 0
check vp9.webm "640.0, 360.0" 1 0
check mpeg4.avi "640.0, 360.0" 1 0
check audio.flac - 1 0
check cut-off.mkv refused 0 0
check garbage.mkv refused 0 0
(( FAILED == 0 )) && echo "Playback test passed." || { echo "Playback test failed." >&2; exit 1; }
