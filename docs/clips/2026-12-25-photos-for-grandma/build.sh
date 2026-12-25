#!/bin/sh
# Builds the film "Photos for Grandma" in both formats: 1920x1080 and 1080x1080, 60 fps.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
LIB=${LIB:-$HOME/lemo-opuscar}
export LIB
export LEMO_COLOR=bt709
[ -f "$LIB/core/render/video.mjs" ] || { echo "set LIB to the Lemo-Opuscar library folder"; exit 1; }
PY="$LIB/.venv/bin/python"
NAME=photos-for-grandma
WORKERS=${WORKERS:-4}
OUT="$HERE/out"
mkdir -p "$OUT/app" "$HERE/stills"
cd "$LIB"

# 1. Voice (made once with Kokoro, offline) checked with speech-to-text
"$PY" core/tts/asr_check.py "$HERE/voice/lines.json" "$HERE/voice" --lang en

# 2. Frames of the real app, from the simulator recording
[ -f "$OUT/app/121.jpg" ] || ffmpeg -v error -y -i "$HERE/assets/app-recording.mp4" -q:v 2 "$OUT/app/%03d.jpg"

# 3. Sound events, mix, subtitles
node core/render/events.mjs "$HERE"
"$PY" "$HERE/mix.py"
"$PY" "$HERE/tools/srt.py"

# 4. Pictures
node core/render/video.mjs "$HERE" --fps 60 --workers "$WORKERS" --out "$OUT/wide.mp4"
node core/render/video.mjs "$HERE" --fps 60 --workers "$WORKERS" --size 1080x1080 --q fmt=square --out "$OUT/square.mp4"
sh core/render/mux.sh "$OUT/wide.mp4" "$OUT/mix.wav" "$OUT/wide-master.mp4" 60 0
sh core/render/mux.sh "$OUT/square.mp4" "$OUT/mix.wav" "$OUT/square-master.mp4" 60 0

# 5. Files to publish, without any metadata. The picture comes from the first render: converting it here
#    in one step to standard BT.709 keeps the paper colour. The sound comes from the mastered file.
CLEAN="-map_metadata -1 -map_chapters -1 -fflags +bitexact -flags:v +bitexact -flags:a +bitexact"
TAGS="-color_range tv -colorspace bt709 -color_primaries bt709 -color_trc bt709"
VF="format=gbrp,scale=out_range=tv:out_color_matrix=bt709:flags=accurate_rnd+full_chroma_int,format=yuv420p,setparams=range=tv:colorspace=bt709:color_primaries=bt709:color_trc=bt709"
X264="-c:v libx264 -profile:v high -preset slow -movflags +faststart"
ffmpeg -v error -y -i "$OUT/wide.mp4" -i "$OUT/wide-master.mp4" -map 0:v -map 1:a -vf "$VF" $X264 -crf 22 -maxrate 6M -bufsize 12M $TAGS -c:a copy $CLEAN "$HERE/$NAME.mp4"
ffmpeg -v error -y -i "$OUT/square.mp4" -i "$OUT/square-master.mp4" -map 0:v -map 1:a -vf "$VF" $X264 -crf 18 -maxrate 9M -bufsize 12M $TAGS -c:a copy $CLEAN "$HERE/$NAME-x.mp4"
ffmpeg -v error -y -i "$OUT/wide.mp4" -i "$OUT/wide-master.mp4" -map 0:v -map 1:a -vf "$VF" -c:v libvpx-vp9 -crf 36 -b:v 0 -row-mt 1 -deadline good -cpu-used 2 $TAGS -c:a libopus -b:a 112k $CLEAN "$HERE/$NAME.webm"
ffmpeg -v error -y -i "$OUT/wide.mp4" -an -filter_complex "fps=10,scale=640:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" $CLEAN "$HERE/$NAME.gif"

# 6. Poster
ffmpeg -v error -y -ss 37 -i "$OUT/wide.mp4" -frames:v 1 -q:v 2 -map_metadata -1 "$HERE/poster.jpg"
node core/render/readcheck.mjs "$HERE" > "$OUT/readcheck.txt" || { grep '^BAD' "$OUT/readcheck.txt"; exit 1; }
echo "readcheck ok"
echo "done"
