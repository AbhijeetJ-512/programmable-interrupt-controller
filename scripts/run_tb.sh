#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

OUT_DIR="results"
SIM_OUT="$OUT_DIR/pic_tb.out"
VCD_OUT="$OUT_DIR/pic_tb.vcd"

mkdir -p "$OUT_DIR"

if ! command -v iverilog >/dev/null 2>&1; then
    echo "Error: iverilog not found in PATH"
    exit 1
fi

if ! command -v vvp >/dev/null 2>&1; then
    echo "Error: vvp not found in PATH"
    exit 1
fi

echo "[TB] Compiling testbench..."
iverilog -g2012 \
    -o "$SIM_OUT" \
    rtl/pic_sync.v \
    rtl/pic_pending.v \
    rtl/pic_enable.v \
    rtl/pic_priority.v \
    rtl/pic_arbiter.v \
    rtl/pic_top.v \
    tb/pic_top_tb.v

echo "[TB] Running simulation..."
vvp "$SIM_OUT"

if [[ -f "$VCD_OUT" ]]; then
    echo "[TB] Waveform generated: $VCD_OUT"
fi

echo "[TB] Done."
