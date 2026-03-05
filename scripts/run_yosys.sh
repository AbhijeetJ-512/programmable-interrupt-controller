#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p results

if ! command -v yosys >/dev/null 2>&1; then
    echo "Error: yosys not found in PATH"
    echo "Install Yosys, then rerun this script."
    exit 1
fi

echo "[Yosys] Running synthesis and Verilog conversion for pic_top..."
yosys -s scripts/pic_synth.ys | tee results/yosys.log
echo "[Yosys] Done. Generated: results/pic_top_synth.v"
