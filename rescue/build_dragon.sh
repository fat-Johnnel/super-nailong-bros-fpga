#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
toolchain=${1:-}
part=xc7a100tcsg324-1
if [[ -n "$toolchain" ]]; then
    ubuntu="$toolchain/ubuntu/unpacked/usr"
    xc7="$toolchain/xc7"
    export PATH="$ubuntu/bin:$xc7/bin:$PATH"
    export LD_LIBRARY_PATH="$ubuntu/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    db=${XRAY_DATABASE:-"$xc7/share/nextpnr/external/prjxray-db/artix7"}
else
    db=${XRAY_DATABASE:-}
fi
if [[ ! -f "$db/$part/part.yaml" ]]; then
    printf 'Set XRAY_DATABASE to the Project X-Ray artix7 database directory (%s/part.yaml).\n' "$part" >&2
    exit 1
fi
for program in yosys nextpnr-xilinx fasm2frames xc7frames2bit; do
    if ! command -v "$program" >/dev/null; then
        printf 'Required FPGA tool is missing from PATH: %s\n' "$program" >&2
        exit 1
    fi
done
work=$(mktemp -d "${TMPDIR:-/tmp}/dragon-build.XXXXXX")
printf 'Build logs: %s\n' "$work"

yosys -Q -q -l "$work/synth.log" -p "
    read_verilog -sv dragon.v dragon_controls.v dragon_pc_input.v dragon_game.v dragon_video.v
    synth_xilinx -arch xc7 -flatten -top dragon
    check -assert
    write_json \"$work/dragon.json\"
"
nextpnr-xilinx --device "$part" --freq 25 --sdc dragon.sdc --json "$work/dragon.json" \
    -o xdc=dragon.xdc -o "fasm=$work/dragon.fasm" --report "$work/timing.json" \
    >"$work/route.log" 2>&1 || { tail -60 "$work/route.log"; exit 1; }
sed -n '/Max frequency/p' "$work/route.log" | tail -4
fasm2frames --db-root "$db" --part "$part" "$work/dragon.fasm" >"$work/dragon.frames"
xc7frames2bit --part_file "$db/$part/part.yaml" --part_name "$part" \
    --frm_file "$work/dragon.frames" --output_file "$work/dragon.bit"
cp "$work/dragon.bit" dragon.bit
