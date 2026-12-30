# Register Map — Automotive Safety Monitoring SoC

All registers are **32-bit**, **word-aligned** (4-byte spacing), and accessed via the AMBA APB3 slave interface (`0x00`–`0x3C`). Unaligned addresses (`paddr[1:0] != 2'b00`) or addresses above `0x3C` assert `PSLVERR = 1` and return `0x0000_0000` on reads.

**Access types:**
- `RW`: Read/Write
- `RO`: Read-Only (writes ignored)
- `WO`: Write-Only (reads return `0x0000_0000`)
- `RW1C`: Read / Write-1-to-Clear

## Summary Table

| Offset | Register Name | Access | Reset Value | Description |
|---|---|---|---|---|
| `0x00` | `CONTROL` | RW | `0x0000_001F` | Global and per-channel monitor enables |
| `0x04` | `TEMPERATURE_DATA` | RO | `0x0000_0000` | Synchronized engine temperature reading |
| `0x08` | `BATTERY_DATA` | RO | `0x0000_0000` | Synchronized battery voltage reading |
| `0x0C` | `SPEED_DATA` | RO | `0x0000_0000` | Synchronized vehicle speed reading |
| `0x10` | `TEMPERATURE_THRESHOLD` | RW | `0x0000_0069` | Overtemperature limit (`105` °C) |
| `0x14` | `BATTERY_THRESHOLD` | RW | `0x0000_006E` | Low-battery limit (`110` = 11.0 V) |
| `0x18` | `SPEED_THRESHOLD` | RW | `0x0000_0078` | Overspeed limit (`120` km/h) |
| `0x1C` | `STATUS` | RO | `0x0000_0000` | Live warnings, faults, watchdog, SPI, IRQ status |
| `0x20` | `INTERRUPT_ENABLE` | RW | `0x0000_0000` | Per-source interrupt enable mask |
| `0x24` | `INTERRUPT_STATUS` | RW1C | `0x0000_0000` | Latched pending interrupt flags |
| `0x28` | `WATCHDOG_CONTROL` | RW | `0x0100_0000` | Watchdog enable and 16-bit load value |
| `0x2C` | `WATCHDOG_REFRESH` | WO | `0x0000_0000` | Write `0x0000_00A5` to refresh watchdog |
| `0x30` | `PWM_CONTROL` | RW | `0x0000_0000` | PWM enable and 8-bit prescaler |
| `0x34` | `PWM_DUTY` | RW | `0x0000_0000` | PWM duty cycle (`0..255` over 256 steps) |
| `0x38` | `SPI_CONTROL` | RW/RO | `0x0000_0100` | SPI enable, start strobe, clock divider, status |
| `0x3C` | `SPI_DATA` | RW/RO | `0x0000_0000` | SPI TX byte (`[7:0]`) and RX byte (`[15:8]`) |

---

## Detailed Bit-Field Definitions

### `0x00` — `CONTROL` (RW, Reset: `0x0000_001F`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[31:5]` | Reserved | RO | `0` | Read as 0 |
| `[4]` | `fault_mon_en` | RW | `1` | Enable hardware sensor fault monitoring |
| `[3]` | `speed_mon_en` | RW | `1` | Enable overspeed monitoring |
| `[2]` | `batt_mon_en` | RW | `1` | Enable low-battery monitoring |
| `[1]` | `temp_mon_en` | RW | `1` | Enable overtemperature monitoring |
| `[0]` | `soc_en` | RW | `1` | Global safety monitor enable |

### `0x04` — `TEMPERATURE_DATA` (RO, Reset: `0x0000_0000`)
| Bits | Name | Access | Description |
|---|---|---|---|
| `[31:8]` | Reserved | RO | Read as 0 |
| `[7:0]` | `temp_data` | RO | 2-stage synchronized `engine_temp_in` (1 °C/LSB) |

### `0x08` — `BATTERY_DATA` (RO, Reset: `0x0000_0000`)
| Bits | Name | Access | Description |
|---|---|---|---|
| `[31:8]` | Reserved | RO | Read as 0 |
| `[7:0]` | `batt_data` | RO | 2-stage synchronized `battery_volt_in` (0.1 V/LSB) |

### `0x0C` — `SPEED_DATA` (RO, Reset: `0x0000_0000`)
| Bits | Name | Access | Description |
|---|---|---|---|
| `[31:8]` | Reserved | RO | Read as 0 |
| `[7:0]` | `speed_data` | RO | 2-stage synchronized `vehicle_speed_in` (1 km/h/LSB) |

### `0x10` — `TEMPERATURE_THRESHOLD` (RW, Reset: `0x0000_0069`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[7:0]` | `temp_threshold` | RW | `8'd105` | Triggers `overtemp_warn` when `temp_data > temp_threshold` |

### `0x14` — `BATTERY_THRESHOLD` (RW, Reset: `0x0000_006E`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[7:0]` | `batt_threshold` | RW | `8'd110` | Triggers `low_batt_warn` when `batt_data < batt_threshold` |

### `0x18` — `SPEED_THRESHOLD` (RW, Reset: `0x0000_0078`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[7:0]` | `speed_threshold` | RW | `8'd120` | Triggers `overspeed_warn` when `speed_data > speed_threshold` |

### `0x1C` — `STATUS` (RO, Reset: `0x0000_0000`)
| Bit | Name | Description |
|---|---|---|
| `[31:10]` | Reserved | Read as 0 |
| `[9]` | `irq_active` | Reflects `irq_out` |
| `[8]` | `spi_done` | SPI transfer completed flag |
| `[7]` | `spi_busy` | SPI transfer currently in progress |
| `[6]` | `wdt_timeout` | Sticky watchdog timeout flag |
| `[5]` | `speed_sensor_fault` | Synchronized `sensor_fault_in[2]` (when enabled) |
| `[4]` | `batt_sensor_fault` | Synchronized `sensor_fault_in[1]` (when enabled) |
| `[3]` | `temp_sensor_fault` | Synchronized `sensor_fault_in[0]` (when enabled) |
| `[2]` | `overspeed_warn` | Speed exceeds `SPEED_THRESHOLD` |
| `[1]` | `low_batt_warn` | Battery voltage below `BATTERY_THRESHOLD` |
| `[0]` | `overtemp_warn` | Temperature exceeds `TEMPERATURE_THRESHOLD` |

### `0x20` — `INTERRUPT_ENABLE` (RW, Reset: `0x0000_0000`)
Bits `[6:0]` enable the corresponding latched interrupt sources:
- `[0]` overtemperature warning
- `[1]` low-battery warning
- `[2]` overspeed warning
- `[3]` temperature sensor fault
- `[4]` battery sensor fault
- `[5]` speed sensor fault
- `[6]` watchdog timeout

### `0x24` — `INTERRUPT_STATUS` (RW1C, Reset: `0x0000_0000`)
Bits `[6:0]` match `INTERRUPT_ENABLE`. Latch on rising edge of each event source. Writing `1` to a bit clears that latched flag unless a new rising edge occurs on the same clock cycle.

### `0x28` — `WATCHDOG_CONTROL` (RW, Reset: `0x0100_0000`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[31:16]` | `wdt_load_val` | RW | `16'h0100` | Down-counter reload value (256 cycles default) |
| `[15:1]` | Reserved | RO | `0` | Read as 0 |
| `[0]` | `wdt_en` | RW | `0` | Watchdog enable (1 = running) |

### `0x2C` — `WATCHDOG_REFRESH` (WO, Reset: `0x0000_0000`)
Writing the exact 32-bit magic key `0x0000_00A5` generates a single-cycle `wdt_refresh_pulse` that reloads the counter to `wdt_load_val` and clears `wdt_timeout`. Other write values are ignored. Reads return `0x0000_0000`.

### `0x30` — `PWM_CONTROL` (RW, Reset: `0x0000_0000`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[31:16]` | Reserved | RO | `0` | Read as 0 |
| `[15:8]` | `pwm_prescaler` | RW | `8'd0` | Tick divider (`period_tick = (pwm_prescaler + 1) * T_pclk`) |
| `[7:1]` | Reserved | RO | `0` | Read as 0 |
| `[0]` | `pwm_en` | RW | `0` | PWM output enable |

### `0x34` — `PWM_DUTY` (RW, Reset: `0x0000_0000`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[7:0]` | `pwm_duty` | RW | `8'd0` | Duty cycle out of 256 (`0` = 0%, `128` = 50%, `255` = 99.6%) |

### `0x38` — `SPI_CONTROL` (RW/RO, Reset: `0x0000_0100`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[17]` | `spi_done` | RO | `0` | Transfer finished (cleared on next start or disable) |
| `[16]` | `spi_busy` | RO | `0` | Transfer in progress |
| `[15:8]` | `spi_clk_div` | RW | `8'd1` | `SCLK` half-period = `(spi_clk_div + 1) * T_pclk` |
| `[7:2]` | Reserved | RO | `0` | Read as 0 |
| `[1]` | `spi_start` | WO | `0` | Self-clearing strobe; write `1` (with `spi_en=1`) to start 8-bit transfer |
| `[0]` | `spi_en` | RW | `0` | SPI controller enable |

### `0x3C` — `SPI_DATA` (RW/RO, Reset: `0x0000_0000`)
| Bits | Name | Access | Reset | Description |
|---|---|---|---|---|
| `[15:8]` | `spi_rx_data` | RO | `8'd0` | Last received byte from `spi_miso` |
| `[7:0]` | `spi_tx_data` | RW | `8'd0` | Byte to transmit on `spi_mosi` |
