# System Architecture — Automotive Safety Monitoring SoC

## 1. Overview

The **Automotive Safety Monitoring System-on-Chip (SoC)** is a modular, single-clock-domain digital RTL subsystem designed in synthesizable **Verilog-2001** for automotive Electronic Control Unit (ECU) safety supervision. It continuously monitors critical vehicle operating parameters, detects threshold violations and sensor hardware faults, supervises firmware liveness with a hardware watchdog timer, raises maskable latched interrupts, drives a configurable PWM actuator output, and communicates with external diagnostic/sensor ICs over a full-duplex SPI Mode-0 master interface.

## 2. Top-Level Block Diagram

```mermaid
flowchart TB
    subgraph HOST["External Host / ECU Microcontroller"]
        APB_M["AMBA APB3 Master"]
    end

    subgraph SENSORS["Automotive Sensors"]
        S_TEMP["Engine Temp (8-bit)"]
        S_BATT["Battery Volt (8-bit)"]
        S_SPD["Vehicle Speed (8-bit)"]
        S_FLT["Sensor Faults (3-bit)"]
    end

    subgraph SOC["automotive_soc_top (Single Clock: pclk, Active-Low Reset: presetn)"]
        APB["apb_slave<br/>APB3 FSM + Addr Decode"]
        REGS["register_bank<br/>16 x 32-bit Regs (0x00-0x3C)"]
        SYNC["sensor_interface<br/>2-Stage Synchronizer"]
        MON["safety_monitor<br/>Threshold Comparators"]
        WDT["watchdog_timer<br/>16-bit Down Counter"]
        ICU["interrupt_controller<br/>7-Source Edge Latch + W1C"]
        PWM["pwm_controller<br/>Prescaler + 8-bit Duty"]
        SPI["spi_controller<br/>SPI Mode-0 Master"]
    end

    subgraph IO["External Actuators & Peripherals"]
        WARN["warning_out[2:0]"]
        IRQ["irq_out"]
        RST["wdt_reset_out"]
        PWMO["pwm_out"]
        SPI_BUS["spi_sclk / mosi / miso / cs_n"]
    end

    APB_M <-->|"PSEL, PENABLE, PWRITE,<br/>PADDR, PWDATA, PRDATA,<br/>PREADY, PSLVERR"| APB
    APB <-->|"reg_wr_en, reg_rd_en,<br/>reg_addr, reg_wdata, reg_rdata"| REGS

    S_TEMP --> SYNC
    S_BATT --> SYNC
    S_SPD --> SYNC
    S_FLT --> SYNC

    SYNC -->|"temp_sync, batt_sync,<br/>speed_sync"| REGS
    SYNC -->|"temp_sync, batt_sync,<br/>speed_sync, fault_sync"| MON

    REGS -->|"enables & thresholds"| MON
    MON -->|"warnings[2:0], faults[2:0]"| ICU
    MON -->|"warnings[2:0]"| WARN
    MON -->|"status_bus"| REGS

    REGS -->|"wdt_en, wdt_load_val,<br/>wdt_refresh_pulse"| WDT
    WDT -->|"wdt_timeout"| ICU
    WDT -->|"wdt_timeout"| REGS
    WDT -->|"wdt_reset_out"| RST

    REGS -->|"int_enable, int_clear"| ICU
    ICU -->|"int_status"| REGS
    ICU -->|"irq_out"| IRQ

    REGS -->|"pwm_en, pwm_prescaler,<br/>pwm_duty"| PWM
    PWM -->|"pwm_out"| PWMO

    REGS <-->|"spi_en, start, clk_div,<br/>tx_data, rx_data, status"| SPI
    SPI <--> SPI_BUS
```

## 3. Clocking and Reset Strategy

- **Single Synchronous Clock Domain (`pclk`)**: All sequential elements across all 8 IP blocks operate on the rising edge of `pclk`. No internally gated or divided clocks drive flip-flop clock pins; both the PWM prescaler and SPI clock generator use synchronous counters/tick enables to prevent clock-domain-crossing (CDC) hazards and ease static timing analysis.
- **Deterministic Reset (`presetn`)**: Active-low asynchronous reset initializes every register, FSM, counter, and output to a known safe state (`warning_out=0`, `irq_out=0`, `wdt_reset_out=0`, `pwm_out=0`, `spi_cs_n=1`).
- **Metastability Mitigation**: External asynchronous sensor and fault inputs pass through a 2-stage flip-flop synchronizer in `sensor_interface.v` before feeding internal comparators or APB status readbacks.

## 4. Module Descriptions

| Module | File | Role |
|---|---|---|
| `apb_slave` | `rtl/apb_slave.v` | AMBA APB3 slave protocol FSM (`ST_IDLE`, `ST_SETUP`, `ST_ACCESS`), 4-byte alignment & range decoding (`0x00`–`0x3C`), zero-wait-state `pready`, and `pslverr` reporting on invalid accesses. |
| `sensor_interface` | `rtl/sensor_interface.v` | Two-stage input synchronizer for 8-bit temperature, battery voltage, speed, and 3-bit hardware fault signals. |
| `register_bank` | `rtl/register_bank.v` | 16 memory-mapped 32-bit registers providing software control, thresholds, status readback, W1C interrupt clearing, watchdog magic-key refresh, and PWM/SPI configuration. |
| `safety_monitor` | `rtl/safety_monitor.v` | Registered threshold comparators under global (`soc_en`) and per-channel enables (`temp_mon_en`, `batt_mon_en`, `speed_mon_en`, `fault_mon_en`). Conditions: `temp > threshold`, `batt < threshold`, `speed > threshold`. |
| `watchdog_timer` | `rtl/watchdog_timer.v` | Parameterized (`WDT_WIDTH=16`) down-counter. Magic-key (`0x0000_00A5`) refresh reloads the counter and clears sticky `wdt_timeout`. Expiration asserts a single-cycle `wdt_reset_out` pulse, latches `wdt_timeout`, and reloads. |
| `interrupt_controller` | `rtl/interrupt_controller.v` | 7-source rising-edge interrupt latch with independent enable mask (`int_enable`) and Write-1-to-Clear (`int_clear`). New rising edges take priority over simultaneous clear. |
| `pwm_controller` | `rtl/pwm_controller.v` | 8-bit prescaler and 8-bit free-running counter (256-step period) with double-buffered duty-cycle shadow register updated at period boundaries for glitch-free transitions. |
| `spi_controller` | `rtl/spi_controller.v` | Full-duplex SPI Mode-0 (`CPOL=0`, `CPHA=0`) MSB-first master with programmable clock divider (`SCLK half-period = (clk_div + 1) * T_pclk`), chip-select management, `spi_busy`, and `spi_done` status. |
| `automotive_soc_top` | `rtl/automotive_soc_top.v` | Structural top-level wrapper connecting all 8 IP blocks and exposing APB3, sensor, safety/actuator, and SPI ports. |

## 5. AMBA APB3 Bus Protocol

Transactions follow the standard two-phase AMBA APB3 handshake:

1. **SETUP Phase**: Master asserts `PSEL=1`, `PENABLE=0`, drives `PADDR`, `PWRITE`, and (for writes) `PWDATA`.
2. **ACCESS Phase**: Master asserts `PENABLE=1` on the next `pclk` edge.
   - `apb_slave` responds with zero wait states (`PREADY=1`).
   - Valid aligned addresses (`PADDR[1:0] == 2'b00` and `PADDR <= 8'h3C`) assert single-cycle `reg_wr_en` or `reg_rd_en` with `PSLVERR=0`.
   - Unaligned or out-of-range addresses suppress register side effects, drive `PSLVERR=1`, and return `PRDATA=32'h0000_0000` on reads.
3. **Back-to-Back Transfers**: From `ST_ACCESS`, if `PSEL=1 && PENABLE=0`, the FSM transitions directly to `ST_SETUP` without returning to `ST_IDLE`.

## 6. Top-Level Port Summary

| Port | Direction | Width | Description |
|---|---|---|---|
| `pclk` | Input | 1 | System clock |
| `presetn` | Input | 1 | Active-low asynchronous reset |
| `psel`, `penable`, `pwrite` | Input | 1 each | APB3 control signals |
| `paddr` | Input | 8 | APB3 byte address |
| `pwdata` | Input | 32 | APB3 write data |
| `prdata` | Output | 32 | APB3 read data |
| `pready`, `pslverr` | Output | 1 each | APB3 ready & error response |
| `engine_temp_in` | Input | 8 | Engine temperature sensor input (1 °C/LSB) |
| `battery_volt_in` | Input | 8 | Battery voltage input (0.1 V/LSB) |
| `vehicle_speed_in` | Input | 8 | Vehicle speed input (1 km/h/LSB) |
| `sensor_fault_in` | Input | 3 | Fault inputs: `[0]` temp, `[1]` batt, `[2]` speed |
| `warning_out` | Output | 3 | `[0]` overtemp, `[1]` low_batt, `[2]` overspeed |
| `irq_out` | Output | 1 | Active-high combined safety interrupt |
| `wdt_reset_out` | Output | 1 | Single-cycle watchdog timeout reset pulse |
| `pwm_out` | Output | 1 | Configurable PWM actuator output |
| `spi_sclk`, `spi_mosi`, `spi_cs_n` | Output | 1 each | SPI Mode-0 master outputs |
| `spi_miso` | Input | 1 | SPI master input |

## 7. Safety Design Highlights (Interview Notes)

- **Fail-safe defaults**: All threshold monitors are enabled at reset with realistic automotive limits (105 °C, 11.0 V, 120 km/h), while actuator outputs and interrupts stay safely inactive until configured.
- **Magic-key watchdog protection**: `WATCHDOG_REFRESH` requires writing `0x0000_00A5`, preventing runaway software loops from accidentally kicking the watchdog with random data.
- **Zero-leakage error response**: Invalid APB reads return `0x0000_0000` with `PSLVERR=1`.
- **Single-cycle action strobes**: `int_clear`, `wdt_refresh_pulse`, and `spi_start_pulse` are never latched, preventing duplicate unintended actions.
