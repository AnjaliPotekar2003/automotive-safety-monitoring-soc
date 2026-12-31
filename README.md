# Automotive Safety Monitoring System-on-Chip (SoC)

[![RTL CI (Simulation, Lint & Synthesis)](https://github.com/AnjaliPotekar2003/automotive-safety-monitoring-soc/actions/workflows/ci.yml/badge.svg)](https://github.com/AnjaliPotekar2003/automotive-safety-monitoring-soc/actions/workflows/ci.yml)

A modular, synthesizable **Verilog-2001** digital RTL subsystem simulating an automotive Electronic Control Unit (ECU) safety supervisor, integrated behind an **AMBA APB3** slave interface with **SystemVerilog** self-checking testbenches, **Yosys** synthesis scripts, **Verilator** lint integration, and **GitHub Actions CI**.

---

## Project Overview & Motivation

Modern automotive ECUs require deterministic, low-latency hardware monitoring of engine thermal health, battery voltage, vehicle speed, sensor integrity, and processor liveness. This project was built as an industry-oriented RTL/VLSI portfolio project demonstrating:

- Synthesizable **Verilog-2001** IP block design (single synchronous clock domain, deterministic reset, zero latches)
- **AMBA APB3** bus protocol slave design with protocol FSM and `PSLVERR` error handling
- **Metastability-safe** 2-stage input synchronization for asynchronous automotive harness sensors
- Self-checking **SystemVerilog** unit & full-chip verification
- Automated **Yosys** synthesis and **Verilator** lint flows

## Automotive Application

The SoC supervises critical ECU safety domains:
- **Engine Temperature Monitoring**: Overtemperature alert when `temp > threshold` (default `105 °C`).
- **Battery Voltage Monitoring**: Low-voltage alert when `batt < threshold` (default `11.0 V`).
- **Vehicle Speed Monitoring**: Overspeed alert when `speed > threshold` (default `120 km/h`).
- **Sensor Fault Supervision**: Captures hardware open/short/plausibility fault lines (`[2:0]`).
- **Watchdog Supervision**: Magic-key (`0x0000_00A5`) protected 16-bit down-counter with reset pulse.
- **Actuation & Diagnostics**: Glitch-free 8-bit PWM controller and full-duplex SPI Mode-0 master.

## System Architecture

```mermaid
flowchart TB
    APB_M["AMBA APB3 Master (ECU MCU)"] <--> APB["apb_slave<br/>APB3 FSM + Addr Decode"]
    APB <--> REGS["register_bank<br/>16 x 32-bit Regs (0x00-0x3C)"]
    SENS["External Sensors<br/>(Temp, Batt, Speed, Faults)"] --> SYNC["sensor_interface<br/>2-Stage Synchronizer"]
    SYNC --> REGS
    SYNC --> MON["safety_monitor<br/>Threshold Comparators"]
    REGS --> MON
    MON --> WARN["warning_out[2:0]"]
    MON --> ICU["interrupt_controller<br/>7-Source Latch + W1C"]
    REGS <--> WDT["watchdog_timer<br/>16-bit Down Counter"]
    WDT --> ICU
    WDT --> RST["wdt_reset_out"]
    REGS <--> ICU
    ICU --> IRQ["irq_out"]
    REGS --> PWM["pwm_controller<br/>Prescaler + 8-bit Duty"]
    PWM --> PWMO["pwm_out"]
    REGS <--> SPI["spi_controller<br/>SPI Mode-0 Master"]
    SPI <--> SPIBUS["spi_sclk / mosi / miso / cs_n"]
```

Detailed architectural notes are in [docs/architecture.md](docs/architecture.md).

## RTL Modules (`rtl/`)

| Module | Description |
|---|---|
| `apb_slave.v` | AMBA APB3 slave (`ST_IDLE`, `ST_SETUP`, `ST_ACCESS`), word-aligned decode (`0x00`–`0x3C`), `PREADY`, `PSLVERR` |
| `sensor_interface.v` | 2-stage flip-flop synchronizer for sensor and fault inputs |
| `register_bank.v` | 16 memory-mapped 32-bit control, threshold, status, interrupt, watchdog, PWM, and SPI registers |
| `safety_monitor.v` | Registered threshold comparators with global & per-channel enables |
| `watchdog_timer.v` | Configurable 16-bit down-counter with magic-key refresh and single-cycle `wdt_reset_out` |
| `interrupt_controller.v` | 7-source rising-edge latch, enable mask, Write-1-to-Clear (`RW1C`), set-over-clear priority |
| `pwm_controller.v` | 8-bit prescaler, 256-step period, double-buffered glitch-free duty register |
| `spi_controller.v` | Full-duplex SPI Mode-0 master with configurable clock divider |
| `automotive_soc_top.v` | Top-level structural integration |

## AMBA APB3 Communication

Transactions execute in two phases on `pclk`:
1. **SETUP**: `PSEL=1`, `PENABLE=0` with valid `PADDR`, `PWRITE`, and `PWDATA` (for writes).
2. **ACCESS**: `PSEL=1`, `PENABLE=1`. Zero-wait-state `PREADY=1` completes the transfer. Unaligned (`PADDR[1:0] != 0`) or out-of-range (`PADDR > 0x3C`) accesses assert `PSLVERR=1` and return `32'h0000_0000`.

## Register Map Summary

| Offset | Name | Access | Reset |
|---|---|---|---|
| `0x00` | `CONTROL` | RW | `0x0000_001F` |
| `0x04` | `TEMPERATURE_DATA` | RO | `0x0000_0000` |
| `0x08` | `BATTERY_DATA` | RO | `0x0000_0000` |
| `0x0C` | `SPEED_DATA` | RO | `0x0000_0000` |
| `0x10` | `TEMPERATURE_THRESHOLD` | RW | `0x0000_0069` |
| `0x14` | `BATTERY_THRESHOLD` | RW | `0x0000_006E` |
| `0x18` | `SPEED_THRESHOLD` | RW | `0x0000_0078` |
| `0x1C` | `STATUS` | RO | `0x0000_0000` |
| `0x20` | `INTERRUPT_ENABLE` | RW | `0x0000_0000` |
| `0x24` | `INTERRUPT_STATUS` | RW1C | `0x0000_0000` |
| `0x28` | `WATCHDOG_CONTROL` | RW | `0x0100_0000` |
| `0x2C` | `WATCHDOG_REFRESH` | WO | `0x0000_0000` |
| `0x30` | `PWM_CONTROL` | RW | `0x0000_0000` |
| `0x34` | `PWM_DUTY` | RW | `0x0000_0000` |
| `0x38` | `SPI_CONTROL` | RW/RO | `0x0000_0100` |
| `0x3C` | `SPI_DATA` | RW/RO | `0x0000_0000` |

Full bit-field definitions are in [docs/register_map.md](docs/register_map.md).

## Verification, Synthesis & Physical Design Results

Verified automatically on Ubuntu CI (GitHub Actions run [`52981722219`](https://github.com/AnjaliPotekar2003/automotive-safety-monitoring-soc/actions/runs/52981722219), commit `9c14c16`):

| Flow | Tool & Version | Status | Verified Result |
|---|---|---|---|
| Static Port & Structure Audit | Python 3.11.9 | **PASS** | 9 RTL files + 6 testbenches, 100% port/param match |
| Simulation (6 testbenches, 17 SoC scenarios) | Icarus Verilog `12.0` (`-g2012`) | **PASS** | **75 / 75 checks PASS, 0 FAIL** (`simulation/logs/`) |
| RTL Linting | Verilator `5.032` (`-Wall`) | **PASS** | **0 warnings, 0 errors** (`synthesis/reports/verilator_lint.txt`) |
| Synthesis | Yosys `0.52` | **PASS** | **1,334 cells** (249 FFs, 1,085 comb), **0 problems** (`synthesis/netlist/automotive_soc_netlist.v`) |
| Physical Design | OpenROAD + PDK | **BLOCKED** | OpenROAD and standard-cell PDK not installed ([details](docs/physical_design_limitations.md)) |

> Full results are documented in [docs/verification_report.md](docs/verification_report.md), [docs/synthesis_report.md](docs/synthesis_report.md), [docs/environment_report.md](docs/environment_report.md), and [PROJECT_COMPLETION_REPORT.md](PROJECT_COMPLETION_REPORT.md). Local Windows execution of unsigned OSS CAD Suite binaries remains blocked by Windows Application Control; all committed reports come from the real Ubuntu CI run.

## Software Requirements & Installation

- **Icarus Verilog** (`iverilog`, `vvp`) — SystemVerilog simulation
- **GTKWave** — VCD waveform inspection
- **Yosys** — RTL synthesis
- **Verilator** — Static RTL linting
- **Optional (Physical Design)**: OpenROAD-flow-scripts + SKY130 PDK on Linux/WSL2

**Recommended on Windows 11** (avoids Smart App Control blocking unsigned Windows binaries):
```powershell
wsl --install
# After reboot inside Ubuntu:
sudo apt update && sudo apt install -y iverilog gtkwave yosys verilator
```

Alternatively, install the official [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build/releases) to `C:\tools\oss-cad-suite` (if your Application Control policy permits running it).

## How to Run

**Windows:**
```bat
scripts\run_all.bat
```
Individual stages: `scripts\run_simulation.bat`, `scripts\run_lint.bat`, `scripts\run_synthesis.bat`.

**Linux / WSL2:**
```bash
mkdir -p simulation/logs simulation/waveforms synthesis/netlist synthesis/reports
iverilog -g2012 -o simulation/tb_automotive_soc.vvp rtl/*.v verification/tb_automotive_soc.sv
vvp simulation/tb_automotive_soc.vvp | tee simulation/logs/tb_automotive_soc.log
verilator --lint-only -Wall --top-module automotive_soc_top rtl/*.v
yosys -l synthesis/reports/yosys_log.txt -s scripts/synth.ys
```

## Project Folder Structure

```text
Automotive-Safety-SoC/
├── .github/workflows/ci.yml
├── docs/
│   ├── architecture.md
│   ├── environment_report.md
│   ├── physical_design_limitations.md
│   ├── register_map.md
│   ├── synthesis_report.md
│   └── verification_report.md
├── rtl/
│   ├── apb_slave.v
│   ├── automotive_soc_top.v
│   ├── interrupt_controller.v
│   ├── pwm_controller.v
│   ├── register_bank.v
│   ├── safety_monitor.v
│   ├── sensor_interface.v
│   ├── spi_controller.v
│   └── watchdog_timer.v
├── scripts/
│   ├── run_all.bat
│   ├── run_lint.bat
│   ├── run_simulation.bat
│   ├── run_synthesis.bat
│   └── synth.ys
├── simulation/
│   ├── logs/
│   └── waveforms/
├── synthesis/
│   ├── netlist/
│   └── reports/
├── verification/
│   ├── tb_apb_slave.sv
│   ├── tb_automotive_soc.sv
│   ├── tb_interrupt_controller.sv
│   ├── tb_pwm.sv
│   ├── tb_safety_monitor.sv
│   └── tb_watchdog.sv
├── .gitignore
├── LICENSE
├── PROJECT_COMPLETION_REPORT.md
└── README.md
```

## Future Improvements

- Add ISO 26262-inspired **dual-modular redundancy (DMR)** / lockstep comparator and **CRC-protected** SPI diagnostic frames
- Implement **hysteresis** on temperature, battery, and speed thresholds to prevent alert chattering
- Add **functional coverage** and constrained-random verification using **cocotb** or **UVM** (commercial/Verilator flow)
- Run full RTL-to-GDSII flow on **OpenROAD + SKY130** under WSL2/Docker with constrained SDC timing

## License

Licensed under the [MIT License](LICENSE).
