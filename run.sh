#!/bin/sh
# Usage: ./run.sh [butterflies: 1, 2 or 4]     Add +vcd to the vvp line for waveforms.
set -e
B=${1:-1}
python3 scripts/gen_data.py
iverilog -g2012 -Ptb_he_gnn_top.BFLY=$B -o sim.vvp rtl/he_gnn_pkg.sv rtl/mod_arith.sv \
  rtl/ntt_core.sv rtl/fault_checker.sv rtl/he_gnn_top.sv tb/tb_he_gnn_top.sv
vvp sim.vvp
python3 scripts/decrypt_verify.py
