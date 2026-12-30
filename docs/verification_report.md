# Verification Report — Automotive Safety Monitoring SoC

## 1. Verification Status Summary

| Stage | Tool | Status | Notes |
|---|---|---|---|
| Structural & Port Audit | Python static parser | **PASS** | 9/9 RTL modules parsed; 100% port & parameter match across `automotive_soc_top` and all 6 testbenches; balanced `module`/`endmodule`, `begin`/`end`, `case`/`endcase`. |
| RTL Simulation | Icarus Verilog (`iverilog -g2012` / `vvp`) | **BLOCKED** | Binary installed in `C:\tools\oss-cad-suite\bin\`, blocked by Windows Application Control policy (`NotSigned`). |
| Waveform Viewing | GTKWave | **BLOCKED** | Same Windows Application Control policy block. |
| RTL Linting | Verilator | **BLOCKED** | Same Windows Application Control policy block. |

> **Integrity Note:** No simulation testbench is marked `PASS` because `iverilog`/`vvp` execution is currently blocked on this host. Full execution scripts (`scripts/run_simulation.bat`) and an automated Ubuntu CI workflow (`.github/workflows/ci.yml`) are ready to execute all testbenches verbatim.

## 2. Testbench Inventory

| Testbench | DUT | Target Coverage | Execution Status |
|---|---|---|---|
| `verification/tb_apb_slave.sv` | `apb_slave` | Reset, APB3 write/read, `PREADY`, max valid addr `0x3C`, unaligned/out-of-range `PSLVERR`, back-to-back transfers | **NOT RUN (BLOCKED)** |
| `verification/tb_safety_monitor.sv` | `safety_monitor` | Reset, normal state, boundary equality, overtemp, low battery, overspeed, sensor faults, global/channel disable | **NOT RUN (BLOCKED)** |
| `verification/tb_watchdog.sv` | `watchdog_timer` | Reset, initial load, refresh reload preventing timeout, single-cycle timeout reset pulse, sticky timeout clear on refresh | **NOT RUN (BLOCKED)** |
| `verification/tb_interrupt_controller.sv` | `interrupt_controller` | Reset, rising-edge latching, enable masking, W1C clearing, set-over-clear priority, partial clearing | **NOT RUN (BLOCKED)** |
| `verification/tb_pwm.sv` | `pwm_controller` | Reset, 0/256, 64/256 (25%), 128/256 (50%), 192/256 (75%) duty cycle counts, disable state | **NOT RUN (BLOCKED)** |
| `verification/tb_automotive_soc.sv` | `automotive_soc_top` | All 17 integrated full-chip scenarios including behavioral SPI Mode-0 slave model | **NOT RUN (BLOCKED)** |

## 3. Scenario Coverage Matrix (`tb_automotive_soc.sv`)

| # | Scenario | Status |
|---|---|---|
| 1 | Reset functionality & default thresholds | NOT RUN (BLOCKED) |
| 2 | Normal engine temperature operation | NOT RUN (BLOCKED) |
| 3 | Overtemperature detection | NOT RUN (BLOCKED) |
| 4 | Normal battery voltage operation | NOT RUN (BLOCKED) |
| 5 | Low-battery detection | NOT RUN (BLOCKED) |
| 6 | Normal vehicle speed operation | NOT RUN (BLOCKED) |
| 7 | Overspeed detection | NOT RUN (BLOCKED) |
| 8 | Sensor fault detection | NOT RUN (BLOCKED) |
| 9 | APB write transaction | NOT RUN (BLOCKED) |
| 10 | APB read transaction | NOT RUN (BLOCKED) |
| 11 | Invalid / unaligned register address (`PSLVERR`) | NOT RUN (BLOCKED) |
| 12 | Watchdog refresh (`0x0000_00A5`) | NOT RUN (BLOCKED) |
| 13 | Watchdog timeout & reset pulse | NOT RUN (BLOCKED) |
| 14 | Interrupt generation | NOT RUN (BLOCKED) |
| 15 | Interrupt clearing (W1C) | NOT RUN (BLOCKED) |
| 16 | PWM duty-cycle operation (50%) | NOT RUN (BLOCKED) |
| 17 | Full-duplex SPI master transfer (`0xA3` / `0x5C`) | NOT RUN (BLOCKED) |

## 4. Python Static Structural Audit Results (Executed)

Actually executed via Python 3.11.9 on 2026-12-30:

- `apb_slave.v` (15 ports, 3 params) — OK
- `sensor_interface.v` (10 ports, 2 params) — OK
- `register_bank.v` (35 ports, 7 params) — OK
- `safety_monitor.v` (18 ports, 0 params) — OK
- `watchdog_timer.v` (8 ports, 1 param) — OK
- `interrupt_controller.v` (7 ports, 1 param) — OK
- `pwm_controller.v` (6 ports, 2 params) — OK
- `spi_controller.v` (13 ports, 2 params) — OK
- `automotive_soc_top.v` (22 ports, 10 params) — OK
- All 8 submodule instantiations in `automotive_soc_top.v` matched 100% of ports & parameters.
- All 6 testbench DUT instantiations matched 100% of ports & parameters.

## 5. Pre-Simulation Code Review Fix Applied

During manual timing review, the watchdog timeout wait window in `verification/tb_automotive_soc.sv` Scenario 13 was tightened from 30 cycles to 20 cycles so that strictly one reload period is sampled (preventing a false count of `wdt_pulses == 2` on the `20`-cycle reload period).

## 6. How to Execute Regression (WSL2 / Linux / Unlocked Host)

```bash
# Windows (when OSS CAD Suite execution is permitted):
scripts\run_simulation.bat

# Linux / WSL2:
mkdir -p simulation/logs simulation/waveforms
iverilog -g2012 -o simulation/tb_automotive_soc.vvp rtl/*.v verification/tb_automotive_soc.sv
vvp simulation/tb_automotive_soc.vvp | tee simulation/logs/tb_automotive_soc.log
```
