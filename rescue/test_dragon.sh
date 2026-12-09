#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d "${TMPDIR:-/tmp}/dragon-test.XXXXXX")
trap 'rm -f -- "$work/dragon.vvp"; rmdir -- "$work"' EXIT

for bench in dragon_tb dragon_io_tb dragon_pc_input_tb; do
    iverilog -g2012 -s "$bench" -o "$work/dragon.vvp" \
        dragon_tb.v dragon.v dragon_controls.v dragon_pc_input.v dragon_game.v dragon_video.v
    vvp "$work/dragon.vvp"
done
