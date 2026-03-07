## Programmable Interrupt Controller (PIC)

This repository contains a configurable Verilog **Programmable Interrupt Controller**.

The PIC:
- accepts multiple interrupt sources,
- synchronizes asynchronous interrupt inputs,
- latches pending requests,
- masks/unmasks requests through software,
- supports per-interrupt programmable priority,
- selects one winning interrupt using deterministic arbitration.

---

## Key Features

- Parameterizable interrupt count (`N_INTERRUPTS`)
- Parameterizable priority width (`PRIORITY_WIDTH`)
- Sticky pending bits with software clear (`W1C`)
- Programmable enable mask
- Per-interrupt priority registers
- Deterministic tie-break policy (lower IRQ ID wins on equal priority)
- Simple memory-mapped bus interface

---

## Top-Level Behavior

Top module: `rtl/pic_top.v`

Data flow:
1. `irq_in` is synchronized by `pic_sync`.
2. Synchronized IRQs set bits in `pic_pending`.
3. Software-configured mask from `pic_enable` filters candidates.
4. Per-IRQ priority values from `pic_priority` rank candidates.
5. `pic_arbiter` outputs `irq_valid` and winning `irq_id`.
6. `irq_out` asserts whenever a valid interrupt exists.

Note: In this implementation, `irq_ack` does **not** clear pending bits. Pending bits are cleared via the `CLEAR` register only.

---

## Register Map

- `0x0000` `PENDING` (RO): pending status bits
- `0x0004` `ENABLE`  (RW): interrupt enable mask
- `0x0008` `CLEAR`   (W1C): write 1 to clear corresponding pending bit
- `0x0100 + i*4` `PRIORITY[i]` (RW): per-interrupt priority value

`W1C` means **Write-One-To-Clear**:
- bit written as `1` clears,
- bit written as `0` remains unchanged.

---

## Repository Structure

- `docs/`    : documentation
- `rtl/`     : synthesizable RTL modules
- `tb/`      : simulation testbench
- `scripts/` : simulation + synthesis automation
- `results/` : generated outputs (ignored in git except placeholders)

RTL files:
- `rtl/pic_sync.v`
- `rtl/pic_pending.v`
- `rtl/pic_enable.v`
- `rtl/pic_priority.v`
- `rtl/pic_arbiter.v`
- `rtl/pic_top.v`

---

## Prerequisites

- `iverilog` and `vvp` for simulation
- `yosys` for synthesis
- Bash shell environment (Linux/macOS/WSL)

---

## Run Simulation

```bash
./scripts/run_tb.sh
```

What it does:
- compiles RTL + testbench using Icarus Verilog,
- runs directed test scenarios,
- prints pass/fail checks in terminal.

---

## Run Synthesis

```bash
./scripts/run_yosys.sh
```

What it does:
- executes `scripts/pic_synth.ys` in Yosys,
- writes synthesis log to `results/yosys.log`,
- generates synthesized netlist at `results/pic_top_synth.v`.

---

## Verification Coverage (Current Testbench)

Testbench: `tb/pic_top_tb.v`

Directed scenarios currently include:
- reset default checks,
- pending capture while masked,
- enable + propagation to `irq_valid/irq_out`,
- `irq_ack` behavior (no clear),
- software clear behavior (`W1C`),
- priority winner selection,
- tie-break validation (lower ID wins when priorities are equal).

---

## Quick Start

```bash
# 1) Run simulation tests
./scripts/run_tb.sh

# 2) Run synthesis
./scripts/run_yosys.sh
```

