# Verification Report — Automotive Safety Monitoring SoC

## 1. Verification Status Summary

All **6 self-checking SystemVerilog testbenches** (**75 assertions total**), **Verilator 5.032 `-Wall` lint**, and **Yosys 0.52 synthesis** executed and **PASSED** on Ubuntu CI (GitHub Actions run [`52981722219`](https://github.com/AnjaliPotekar2003/automotive-safety-monitoring-soc/actions/runs/52981722219), commit `9c14c16`, `set -eo pipefail` enabled).

| Stage | Tool & Version | Environment | Status | Details |
|---|---|---|---|---|
| Structural & Port Audit | Python 3.11.9 | Local Windows | **PASS** | 9/9 RTL files, 6/6 testbenches, 100% port/param match |
| RTL Simulation (6 TBs) | Icarus Verilog `12.0` (`-g2012`) | Ubuntu CI | **PASS** | **75 / 75 checks PASS, 0 FAIL** |
| RTL Linting | Verilator `5.032` (`--lint-only -Wall`) | Ubuntu CI | **PASS** | **0 warnings, 0 errors** |
| Logic Synthesis | Yosys `0.52` | Ubuntu CI | **PASS** | 1,334 cells (249 FFs, 1,085 comb), 0 problems |
| Waveform Inspection | GTKWave | Local Windows | **BLOCKED** | VCD waveforms generated in CI; local GTKWave binary blocked by Windows Application Control (`NotSigned`) |

> Local Windows execution of OSS CAD Suite remains blocked by Windows Application Control (`NotSigned`); all verified logs, lint reports, synthesis statistics, and netlists in this repo come directly from the real Ubuntu CI run `52981722219`.

## 2. Testbench Regression Results (`simulation/logs/`)

| Testbench | DUT | Checks | Pass | Fail | Status | Log File |
|---|---|---|---|---|---|---|
| `tb_apb_slave.sv` | `apb_slave` | 19 | 19 | 0 | **PASS** | `simulation/logs/tb_apb_slave.log` |
| `tb_safety_monitor.sv` | `safety_monitor` | 9 | 9 | 0 | **PASS** | `simulation/logs/tb_safety_monitor.log` |
| `tb_watchdog.sv` | `watchdog_timer` | 6 | 6 | 0 | **PASS** | `simulation/logs/tb_watchdog.log` |
| `tb_interrupt_controller.sv` | `interrupt_controller` | 8 | 8 | 0 | **PASS** | `simulation/logs/tb_interrupt_controller.log` |
| `tb_pwm.sv` | `pwm_controller` | 6 | 6 | 0 | **PASS** | `simulation/logs/tb_pwm.log` |
| `tb_automotive_soc.sv` | `automotive_soc_top` | 27 | 27 | 0 | **PASS** | `simulation/logs/tb_automotive_soc.log` |
| **Total** | | **75** | **75** | **0** | **PASS** | |

## 3. Integrated Scenario Coverage (`tb_automotive_soc.sv`)

| # | Scenario | Status |
|---|---|---|
| 1 | Reset functionality & default thresholds (`105`, `110`, `120`) | **PASS** |
| 2 | Normal engine temperature sampling (`85 °C`) | **PASS** |
| 3 | Overtemperature detection (`118 °C > 100 °C`) | **PASS** |
| 4 | Normal battery voltage sampling (`12.6 V`) | **PASS** |
| 5 | Low-battery detection (`10.2 V < 11.5 V`) | **PASS** |
| 6 | Normal vehicle speed sampling (`65 km/h`) | **PASS** |
| 7 | Overspeed detection (`145 km/h > 110 km/h`) | **PASS** |
| 8 | Sensor fault detection (`sensor_fault_in[1]`) | **PASS** |
| 9 | APB3 write transactions & readback | **PASS** |
| 10 | APB3 read transactions | **PASS** |
| 11 | Invalid / unaligned register address (`PSLVERR=1`, `PRDATA=0`) | **PASS** |
| 12 | Watchdog refresh (`0x0000_00A5`) prevents timeout | **PASS** |
| 13 | Watchdog timeout sets `STATUS[6]`, `irq_out`, and single-cycle `wdt_reset_out` | **PASS** |
| 14 | Interrupt generation (`irq_out` + `INT_STATUS` latch) | **PASS** |
| 15 | Interrupt clearing (W1C) | **PASS** |
| 16 | PWM 50% duty-cycle operation (128 / 256 high cycles) | **PASS** |
| 17 | Full-duplex SPI Mode-0 transfer (MOSI `0xA3`, MISO `0x5C`, `spi_done=1`) | **PASS** |

## 4. Bugs Caught & Fixed During First CI Run

Inspecting the real VCD waveforms from the initial CI run (`52803379164`) uncovered two classic verification issues — zero RTL logic errors:

1. **Testbench `posedge clk` Delta-Cycle Races** (`tb_watchdog.sv`, `tb_interrupt_controller.sv`, `tb_pwm.sv`): Driving inputs immediately after `@(posedge clk)` caused delta-cycle races with the DUT's `always @(posedge clk)`. Fixed by driving stimulus on `@(negedge clk)` for clean half-cycle setup time.
2. **2-FF Synchronizer Startup Under-Voltage Latch** (`tb_automotive_soc.sv` Scenario 15): Because `sensor_interface` deterministically resets `batt_sync` to `0` (`< 110` default threshold), a legitimate `low_batt_warn` latched into `INT_STATUS[1]` during the 2-cycle synchronizer fill right after reset release. Fixed by matching real ECU firmware startup sequence: wait for initial sensor synchronization, clear startup `INT_STATUS` (`0x7F`), then enable `INT_ENABLE`.
3. **CI Pipeline Exit-Code Masking** (`.github/workflows/ci.yml`): Added `shell: bash` and `set -eo pipefail` so piped `| tee` commands never mask a failing `vvp` or `verilator` exit code.

## 5. Verilator Lint Report (`synthesis/reports/verilator_lint.txt`)

- Tool: `Verilator 5.032 2025-01-01 rev (Debian 5.032-1)`
- Command: `verilator --lint-only -Wall --top-module automotive_soc_top rtl/*.v`
- Result: **0 warnings, 0 errors** (walltime `0.014 s`).
