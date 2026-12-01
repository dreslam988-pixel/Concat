#!/usr/bin/env bash
# Mashhad: a 6 s test clip, a test picture and real speech (a public-domain LibriVox
# reading, src/crates/concat-speech/voices) under steady hiss 15 dB below it.
# The clean speech goes next to it as <output>.clean.wav, to measure against.
set -eu
out=${1:?output file}
secs=${2:-6}
voice=${VOICE:-src/crates/concat-speech/voices/elizabeth-klett.flac}
ffmpeg -y -loglevel error -i "$voice" -t "$secs" -ac 1 -ar 48000 "$out.clean.wav"
ffmpeg -y -loglevel error \
  -f lavfi -i "testsrc2=size=1280x720:rate=30:duration=$secs" \
  -i "$out.clean.wav" \
  -f lavfi -i "anoisesrc=color=white:amplitude=0.031:sample_rate=48000:duration=$secs" \
  -filter_complex "[1:a][2:a]amix=inputs=2:normalize=0[a]" -map 0:v -map "[a]" \
  -c:v libx264 -pix_fmt yuv420p -c:a pcm_s16le -ar 48000 "$out"
