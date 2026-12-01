#!/usr/bin/env bash
# Mashhad: a 4 s test clip, a picture and sound with a speech-like tone under steady hiss.
set -eu
out=${1:?output file}
ffmpeg -y -loglevel error \
  -f lavfi -i "testsrc2=size=1280x720:rate=30:duration=4" \
  -f lavfi -i "aevalsrc='0.35*sin(2*PI*220*t)*(0.6+0.4*sin(2*PI*3*t))+0.12*sin(2*PI*660*t)':s=48000:d=4" \
  -f lavfi -i "anoisesrc=color=white:amplitude=0.05:sample_rate=48000:duration=4" \
  -filter_complex "[1:a][2:a]amix=inputs=2:normalize=0[a]" -map 0:v -map "[a]" \
  -c:v libx264 -pix_fmt yuv420p -c:a pcm_s16le -ar 48000 "$out"
