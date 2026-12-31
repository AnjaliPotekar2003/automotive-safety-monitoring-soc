# Synthesis Report — Automotive Safety Monitoring SoC

## Status: **PASS** (Yosys 0.52, Ubuntu CI Run `52981722219`)

Technology-independent logic synthesis of `automotive_soc_top` completed cleanly on **2026-12-31** via GitHub Actions Ubuntu CI (commit `9c14c16`).

- **Tool:** `Yosys 0.52 (git sha1 fee39a3284c90249e1d9684cf6944ffbbcbb8f90)`
- **Script:** `scripts/synth.ys`
- **Design Check (`check`):** `Found and reported 0 problems.` (all 3 passes)
- **Generated Netlist:** `synthesis/netlist/automotive_soc_netlist.v` (`100,147` bytes)
- **Full Statistics:** `synthesis/reports/synthesis_statistics.txt`
- **Synthesis Log:** `synthesis/reports/yosys_log.txt`

> No standard-cell technology mapping (`.lib`) was performed; cell counts below are Yosys generic technology-independent cells (`$_AND_`, `$_DFF_*`, etc.). No silicon area, power, or signoff timing numbers are fabricated.

## 1. Top-Level Summary (`automotive_soc_top`)

| Metric | Value |
|---|---|
| Total cells | **1,334** |
| Sequential elements (flip-flops) | **249** |
| Combinational cells (gates & muxes) | **1,085** |
| Memories / memory bits | **0 / 0** |
| Inferred latches | **0** |
| Wires / wire bits | 1,146 / 2,069 |
| Public wires / public wire bits | 193 / 1,070 |
| Module ports / port bits (sum across hierarchy) | 134 / 735 |
| Design check problems | **0** |

## 2. Per-Module Cell Breakdown

| Module | Total Cells | Wires | Wire Bits | Flip-Flops |
|---|---|---|---|---|
| `register_bank` | 497 | 404 | 592 | 87 (`$_DFFE_PN0N_`: 8, `$_DFFE_PN0P_`: 59, `$_DFFE_PN1N_`: 1, `$_DFFE_PN1P_`: 19) |
| `spi_controller` | 224 | 189 | 245 | 42 (`$_DFFE_PN0P_`: 41, `$_DFFE_PN1P_`: 1) |
| `pwm_controller` | 165 | 135 | 184 | 25 (`$_DFFE_PN0P_`: 16, `$_DFF_PN0_`: 9) |
| `watchdog_timer` | 151 | 126 | 171 | 19 (`$_DFFE_PN0P_`: 1, `$_DFF_PN0_`: 18) |
| `safety_monitor` | 125 | 135 | 183 | 6 (`$_DFF_PN0_`: 6) |
| `apb_slave` | 70 | 47 | 187 | 2 (`$_DFF_PN0_`: 2) |
| `sensor_interface` | 54 | 14 | 83 | 54 (`$_DFF_PN0_`: 54) |
| `interrupt_controller` | 48 | 35 | 71 | 14 (`$_DFF_PN0_`: 14) |
| **Total (`automotive_soc_top`)** | **1,334** | **1,146** | **2,069** | **249** |

## 3. Generic Cell Histogram (`automotive_soc_top`)

| Cell Type | Count | Category |
|---|---|---|
| `$_ANDNOT_` | 467 | Combinational |
| `$_OR_` | 251 | Combinational |
| `$_DFFE_PN0P_` | 117 | Flip-flop (async rst, enable) |
| `$_ORNOT_` | 104 | Combinational |
| `$_DFF_PN0_` | 103 | Flip-flop (async rst) |
| `$_MUX_` | 71 | Combinational |
| `$_XOR_` | 50 | Combinational |
| `$_AND_` | 35 | Combinational |
| `$_NAND_` | 35 | Combinational |
| `$_XNOR_` | 35 | Combinational |
| `$_NOR_` | 27 | Combinational |
| `$_DFFE_PN1P_` | 20 | Flip-flop (async set, enable) |
| `$_NOT_` | 10 | Combinational |
| `$_DFFE_PN0N_` | 8 | Flip-flop (async rst, active-low enable) |
| `$_DFFE_PN1N_` | 1 | Flip-flop (async set, active-low enable) |
