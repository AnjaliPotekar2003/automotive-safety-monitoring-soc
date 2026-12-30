//==============================================================================
// Module:      automotive_soc_top
// Project:     Automotive Safety Monitoring SoC
// Description: Top-level structural integration of the Automotive Safety
//              Monitoring SoC targeting ECU safety supervision applications.
//              Connects:
//                - AMBA APB3 slave interface (apb_slave)
//                - Sensor input synchronizer (sensor_interface)
//                - Memory-mapped register bank (register_bank)
//                - Threshold safety monitor (safety_monitor)
//                - Watchdog timer (watchdog_timer)
//                - Interrupt controller (interrupt_controller)
//                - PWM controller (pwm_controller)
//                - SPI Master controller (spi_controller)
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module automotive_soc_top #(
    parameter ADDR_WIDTH      = 8,
    parameter DATA_WIDTH      = 32,
    parameter WDT_WIDTH       = 16,
    parameter PWM_WIDTH       = 8,
    parameter SPI_DIV_WIDTH   = 8,
    parameter DEFAULT_TEMP_TH = 8'd105,
    parameter DEFAULT_BATT_TH = 8'd110,
    parameter DEFAULT_SPD_TH  = 8'd120,
    parameter DEFAULT_WDT_VAL = 16'h0100,
    parameter WDT_REFRESH_KEY = 32'h0000_00A5
)(
    // Single synchronous clock & active-low reset
    input  wire                  pclk,
    input  wire                  presetn,

    // AMBA APB3 Slave Bus Interface
    input  wire                  psel,
    input  wire                  penable,
    input  wire                  pwrite,
    input  wire [ADDR_WIDTH-1:0] paddr,
    input  wire [DATA_WIDTH-1:0] pwdata,
    output wire [DATA_WIDTH-1:0] prdata,
    output wire                  pready,
    output wire                  pslverr,

    // Automotive Sensor Inputs
    input  wire [7:0]            engine_temp_in,
    input  wire [7:0]            battery_volt_in,
    input  wire [7:0]            vehicle_speed_in,
    input  wire [2:0]            sensor_fault_in,  // [0]=temp, [1]=batt, [2]=speed

    // Safety, Watchdog & Actuator Outputs
    output wire                  irq_out,
    output wire                  wdt_reset_out,
    output wire                  pwm_out,
    output wire [2:0]            warning_out,      // [0]=overtemp, [1]=low_batt, [2]=overspeed

    // SPI Master Interface
    output wire                  spi_sclk,
    output wire                  spi_mosi,
    input  wire                  spi_miso,
    output wire                  spi_cs_n
);

    //--------------------------------------------------------------------------
    // Internal interconnects
    //--------------------------------------------------------------------------
    // APB <-> Register Bank
    wire                  reg_wr_en;
    wire                  reg_rd_en;
    wire [ADDR_WIDTH-1:0] reg_addr;
    wire [DATA_WIDTH-1:0] reg_wdata;
    wire [DATA_WIDTH-1:0] reg_rdata;

    // Synchronized sensors
    wire [7:0]            temp_sync;
    wire [7:0]            batt_sync;
    wire [7:0]            speed_sync;
    wire [2:0]            fault_sync;

    // Register Bank <-> Safety Monitor
    wire                  soc_en;
    wire                  temp_mon_en;
    wire                  batt_mon_en;
    wire                  speed_mon_en;
    wire                  fault_mon_en;
    wire [7:0]            temp_threshold;
    wire [7:0]            batt_threshold;
    wire [7:0]            speed_threshold;

    // Safety Monitor outputs
    wire                  overtemp_warn;
    wire                  low_batt_warn;
    wire                  overspeed_warn;
    wire [2:0]            sensor_fault_flag;

    // Watchdog signals
    wire                  wdt_en;
    wire [WDT_WIDTH-1:0]  wdt_load_val;
    wire                  wdt_refresh_pulse;
    wire                  wdt_timeout;
    wire [WDT_WIDTH-1:0]  wdt_count_unused;

    // Interrupt Controller signals
    wire [6:0]            irq_sources;
    wire [6:0]            int_enable;
    wire [6:0]            int_clear;
    wire [6:0]            int_status;

    // PWM signals
    wire                  pwm_en;
    wire [7:0]            pwm_prescaler;
    wire [PWM_WIDTH-1:0]  pwm_duty;

    // SPI signals
    wire                  spi_en;
    wire                  spi_start_pulse;
    wire [SPI_DIV_WIDTH-1:0] spi_clk_div;
    wire [7:0]            spi_tx_data;
    wire [7:0]            spi_rx_data;
    wire                  spi_busy;
    wire                  spi_done;

    // Aggregated status and warning buses
    wire [9:0]            status_bus;

    assign warning_out = {overspeed_warn, low_batt_warn, overtemp_warn};

    assign irq_sources = {
        wdt_timeout,
        sensor_fault_flag[2],
        sensor_fault_flag[1],
        sensor_fault_flag[0],
        overspeed_warn,
        low_batt_warn,
        overtemp_warn
    };

    assign status_bus = {
        irq_out,
        spi_done,
        spi_busy,
        wdt_timeout,
        sensor_fault_flag[2],
        sensor_fault_flag[1],
        sensor_fault_flag[0],
        overspeed_warn,
        low_batt_warn,
        overtemp_warn
    };

    //--------------------------------------------------------------------------
    // 1. AMBA APB3 Slave Interface
    //--------------------------------------------------------------------------
    apb_slave #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .MAX_ADDR   (8'h3C)
    ) u_apb_slave (
        .pclk      (pclk),
        .presetn   (presetn),
        .psel      (psel),
        .penable   (penable),
        .pwrite    (pwrite),
        .paddr     (paddr),
        .pwdata    (pwdata),
        .prdata    (prdata),
        .pready    (pready),
        .pslverr   (pslverr),
        .reg_wr_en (reg_wr_en),
        .reg_rd_en (reg_rd_en),
        .reg_addr  (reg_addr),
        .reg_wdata (reg_wdata),
        .reg_rdata (reg_rdata)
    );

    //--------------------------------------------------------------------------
    // 2. Sensor Synchronization Interface
    //--------------------------------------------------------------------------
    sensor_interface #(
        .SENSOR_WIDTH (8),
        .FAULT_WIDTH  (3)
    ) u_sensor_interface (
        .clk        (pclk),
        .rst_n      (presetn),
        .temp_in    (engine_temp_in),
        .batt_in    (battery_volt_in),
        .speed_in   (vehicle_speed_in),
        .fault_in   (sensor_fault_in),
        .temp_sync  (temp_sync),
        .batt_sync  (batt_sync),
        .speed_sync (speed_sync),
        .fault_sync (fault_sync)
    );

    //--------------------------------------------------------------------------
    // 3. Memory-Mapped Register Bank
    //--------------------------------------------------------------------------
    register_bank #(
        .ADDR_WIDTH      (ADDR_WIDTH),
        .DATA_WIDTH      (DATA_WIDTH),
        .DEFAULT_TEMP_TH (DEFAULT_TEMP_TH),
        .DEFAULT_BATT_TH (DEFAULT_BATT_TH),
        .DEFAULT_SPD_TH  (DEFAULT_SPD_TH),
        .DEFAULT_WDT_VAL (DEFAULT_WDT_VAL),
        .WDT_REFRESH_KEY (WDT_REFRESH_KEY)
    ) u_register_bank (
        .clk               (pclk),
        .rst_n             (presetn),
        .wr_en             (reg_wr_en),
        .rd_en             (reg_rd_en),
        .addr              (reg_addr),
        .wdata             (reg_wdata),
        .rdata             (reg_rdata),
        .temp_data         (temp_sync),
        .batt_data         (batt_sync),
        .speed_data        (speed_sync),
        .status_in         (status_bus),
        .int_status_in     (int_status),
        .int_enable        (int_enable),
        .int_clear         (int_clear),
        .soc_en            (soc_en),
        .temp_mon_en       (temp_mon_en),
        .batt_mon_en       (batt_mon_en),
        .speed_mon_en      (speed_mon_en),
        .fault_mon_en      (fault_mon_en),
        .temp_threshold    (temp_threshold),
        .batt_threshold    (batt_threshold),
        .speed_threshold   (speed_threshold),
        .wdt_en            (wdt_en),
        .wdt_load_val      (wdt_load_val),
        .wdt_refresh_pulse (wdt_refresh_pulse),
        .pwm_en            (pwm_en),
        .pwm_prescaler     (pwm_prescaler),
        .pwm_duty          (pwm_duty),
        .spi_en            (spi_en),
        .spi_start_pulse   (spi_start_pulse),
        .spi_clk_div       (spi_clk_div),
        .spi_tx_data       (spi_tx_data),
        .spi_rx_data       (spi_rx_data),
        .spi_busy          (spi_busy),
        .spi_done          (spi_done)
    );

    //--------------------------------------------------------------------------
    // 4. Safety Threshold Monitor
    //--------------------------------------------------------------------------
    safety_monitor u_safety_monitor (
        .clk               (pclk),
        .rst_n             (presetn),
        .soc_en            (soc_en),
        .temp_mon_en       (temp_mon_en),
        .batt_mon_en       (batt_mon_en),
        .speed_mon_en      (speed_mon_en),
        .fault_mon_en      (fault_mon_en),
        .temp_data         (temp_sync),
        .batt_data         (batt_sync),
        .speed_data        (speed_sync),
        .sensor_fault_in   (fault_sync),
        .temp_threshold    (temp_threshold),
        .batt_threshold    (batt_threshold),
        .speed_threshold   (speed_threshold),
        .overtemp_warn     (overtemp_warn),
        .low_batt_warn     (low_batt_warn),
        .overspeed_warn    (overspeed_warn),
        .sensor_fault_flag (sensor_fault_flag)
    );

    //--------------------------------------------------------------------------
    // 5. Watchdog Timer
    //--------------------------------------------------------------------------
    watchdog_timer #(
        .WDT_WIDTH (WDT_WIDTH)
    ) u_watchdog_timer (
        .clk           (pclk),
        .rst_n         (presetn),
        .wdt_en        (wdt_en),
        .wdt_load_val  (wdt_load_val),
        .wdt_refresh   (wdt_refresh_pulse),
        .wdt_timeout   (wdt_timeout),
        .wdt_reset_out (wdt_reset_out),
        .wdt_count_out (wdt_count_unused)
    );

    //--------------------------------------------------------------------------
    // 6. Interrupt Controller
    //--------------------------------------------------------------------------
    interrupt_controller #(
        .NUM_IRQS (7)
    ) u_interrupt_controller (
        .clk         (pclk),
        .rst_n       (presetn),
        .irq_sources (irq_sources),
        .int_enable  (int_enable),
        .int_clear   (int_clear),
        .int_status  (int_status),
        .irq_out     (irq_out)
    );

    //--------------------------------------------------------------------------
    // 7. PWM Controller
    //--------------------------------------------------------------------------
    pwm_controller #(
        .PWM_WIDTH  (PWM_WIDTH),
        .PRESC_BITS (8)
    ) u_pwm_controller (
        .clk        (pclk),
        .rst_n      (presetn),
        .pwm_en     (pwm_en),
        .prescaler  (pwm_prescaler),
        .duty_cycle (pwm_duty),
        .pwm_out    (pwm_out)
    );

    //--------------------------------------------------------------------------
    // 8. SPI Master Controller
    //--------------------------------------------------------------------------
    spi_controller #(
        .DATA_WIDTH (8),
        .DIV_WIDTH  (SPI_DIV_WIDTH)
    ) u_spi_controller (
        .clk      (pclk),
        .rst_n    (presetn),
        .spi_en   (spi_en),
        .spi_start(spi_start_pulse),
        .clk_div  (spi_clk_div),
        .tx_data  (spi_tx_data),
        .rx_data  (spi_rx_data),
        .spi_busy (spi_busy),
        .spi_done (spi_done),
        .spi_sclk (spi_sclk),
        .spi_mosi (spi_mosi),
        .spi_miso (spi_miso),
        .spi_cs_n (spi_cs_n)
    );

endmodule
