//==============================================================================
// Module:      register_bank
// Project:     Automotive Safety Monitoring SoC
// Description: Memory-mapped 32-bit control, threshold, status, interrupt,
//              watchdog, PWM, and SPI register bank.
//              Address range: 0x00 to 0x3C (16 word-aligned 32-bit registers).
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module register_bank #(
    parameter ADDR_WIDTH      = 8,
    parameter DATA_WIDTH      = 32,
    parameter DEFAULT_TEMP_TH = 8'd105, // 105 deg C (0x69)
    parameter DEFAULT_BATT_TH = 8'd110, // 11.0 V in 0.1 V units (0x6E)
    parameter DEFAULT_SPD_TH  = 8'd120, // 120 km/h (0x78)
    parameter DEFAULT_WDT_VAL = 16'h0100,
    parameter WDT_REFRESH_KEY = 32'h0000_00A5
)(
    input  wire                  clk,
    input  wire                  rst_n,

    // Register-bus interface from apb_slave
    input  wire                  wr_en,
    input  wire                  rd_en,
    input  wire [ADDR_WIDTH-1:0] addr,
    input  wire [DATA_WIDTH-1:0] wdata,
    output reg  [DATA_WIDTH-1:0] rdata,

    // Synchronized sensor data inputs (RO)
    input  wire [7:0]            temp_data,
    input  wire [7:0]            batt_data,
    input  wire [7:0]            speed_data,

    // Status and interrupt inputs (RO / W1C)
    input  wire [9:0]            status_in,
    input  wire [6:0]            int_status_in,
    output reg  [6:0]            int_enable,
    output wire [6:0]            int_clear,

    // Control and threshold outputs to safety_monitor
    output wire                  soc_en,
    output wire                  temp_mon_en,
    output wire                  batt_mon_en,
    output wire                  speed_mon_en,
    output wire                  fault_mon_en,
    output reg  [7:0]            temp_threshold,
    output reg  [7:0]            batt_threshold,
    output reg  [7:0]            speed_threshold,

    // Watchdog control outputs
    output reg                   wdt_en,
    output reg  [15:0]           wdt_load_val,
    output wire                  wdt_refresh_pulse,

    // PWM control outputs
    output reg                   pwm_en,
    output reg  [7:0]            pwm_prescaler,
    output reg  [7:0]            pwm_duty,

    // SPI control and data interface
    output reg                   spi_en,
    output wire                  spi_start_pulse,
    output reg  [7:0]            spi_clk_div,
    output reg  [7:0]            spi_tx_data,
    input  wire [7:0]            spi_rx_data,
    input  wire                  spi_busy,
    input  wire                  spi_done
);

    // Byte-addressed register offsets
    localparam [ADDR_WIDTH-1:0] ADDR_CONTROL      = 8'h00;
    localparam [ADDR_WIDTH-1:0] ADDR_TEMP_DATA    = 8'h04;
    localparam [ADDR_WIDTH-1:0] ADDR_BATT_DATA    = 8'h08;
    localparam [ADDR_WIDTH-1:0] ADDR_SPEED_DATA   = 8'h0C;
    localparam [ADDR_WIDTH-1:0] ADDR_TEMP_THRESH  = 8'h10;
    localparam [ADDR_WIDTH-1:0] ADDR_BATT_THRESH  = 8'h14;
    localparam [ADDR_WIDTH-1:0] ADDR_SPEED_THRESH = 8'h18;
    localparam [ADDR_WIDTH-1:0] ADDR_STATUS       = 8'h1C;
    localparam [ADDR_WIDTH-1:0] ADDR_INT_ENABLE   = 8'h20;
    localparam [ADDR_WIDTH-1:0] ADDR_INT_STATUS   = 8'h24;
    localparam [ADDR_WIDTH-1:0] ADDR_WDT_CONTROL  = 8'h28;
    localparam [ADDR_WIDTH-1:0] ADDR_WDT_REFRESH  = 8'h2C;
    localparam [ADDR_WIDTH-1:0] ADDR_PWM_CONTROL  = 8'h30;
    localparam [ADDR_WIDTH-1:0] ADDR_PWM_DUTY     = 8'h34;
    localparam [ADDR_WIDTH-1:0] ADDR_SPI_CONTROL  = 8'h38;
    localparam [ADDR_WIDTH-1:0] ADDR_SPI_DATA     = 8'h3C;

    // Control register (all monitoring channels enabled out of reset)
    reg [4:0] ctrl_reg;

    assign soc_en       = ctrl_reg[0];
    assign temp_mon_en  = ctrl_reg[1];
    assign batt_mon_en  = ctrl_reg[2];
    assign speed_mon_en = ctrl_reg[3];
    assign fault_mon_en = ctrl_reg[4];

    // Single-cycle action strobes (not retained across clock cycles)
    assign int_clear = (wr_en && (addr == ADDR_INT_STATUS)) ? wdata[6:0] : 7'b0;

    assign wdt_refresh_pulse = wr_en &&
                               (addr == ADDR_WDT_REFRESH) &&
                               (wdata == WDT_REFRESH_KEY);

    assign spi_start_pulse = wr_en &&
                             (addr == ADDR_SPI_CONTROL) &&
                             wdata[1] &&
                             spi_en;

    // Sequential write logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ctrl_reg        <= 5'b1_1111; // 0x1F: global + all monitors enabled
            temp_threshold  <= DEFAULT_TEMP_TH;
            batt_threshold  <= DEFAULT_BATT_TH;
            speed_threshold <= DEFAULT_SPD_TH;
            int_enable      <= 7'b0;
            wdt_en          <= 1'b0;
            wdt_load_val    <= DEFAULT_WDT_VAL;
            pwm_en          <= 1'b0;
            pwm_prescaler   <= 8'd0;
            pwm_duty        <= 8'd0;
            spi_en          <= 1'b0;
            spi_clk_div     <= 8'd1;
            spi_tx_data     <= 8'd0;
        end else if (wr_en) begin
            case (addr)
                ADDR_CONTROL:      ctrl_reg        <= wdata[4:0];
                ADDR_TEMP_THRESH:  temp_threshold  <= wdata[7:0];
                ADDR_BATT_THRESH:  batt_threshold  <= wdata[7:0];
                ADDR_SPEED_THRESH: speed_threshold <= wdata[7:0];
                ADDR_INT_ENABLE:   int_enable      <= wdata[6:0];
                ADDR_WDT_CONTROL: begin
                    wdt_en       <= wdata[0];
                    wdt_load_val <= wdata[31:16];
                end
                ADDR_PWM_CONTROL: begin
                    pwm_en        <= wdata[0];
                    pwm_prescaler <= wdata[15:8];
                end
                ADDR_PWM_DUTY:     pwm_duty        <= wdata[7:0];
                ADDR_SPI_CONTROL: begin
                    spi_en      <= wdata[0];
                    spi_clk_div <= wdata[15:8];
                end
                ADDR_SPI_DATA:     spi_tx_data     <= wdata[7:0];
                default: begin
                    // Read-only or action-only registers handled via strobes
                end
            endcase
        end
    end

    // Combinational read multiplexer
    always @(*) begin
        rdata = {DATA_WIDTH{1'b0}};
        if (rd_en) begin
            case (addr)
                ADDR_CONTROL:      rdata = {27'b0, ctrl_reg};
                ADDR_TEMP_DATA:    rdata = {24'b0, temp_data};
                ADDR_BATT_DATA:    rdata = {24'b0, batt_data};
                ADDR_SPEED_DATA:   rdata = {24'b0, speed_data};
                ADDR_TEMP_THRESH:  rdata = {24'b0, temp_threshold};
                ADDR_BATT_THRESH:  rdata = {24'b0, batt_threshold};
                ADDR_SPEED_THRESH: rdata = {24'b0, speed_threshold};
                ADDR_STATUS:       rdata = {22'b0, status_in};
                ADDR_INT_ENABLE:   rdata = {25'b0, int_enable};
                ADDR_INT_STATUS:   rdata = {25'b0, int_status_in};
                ADDR_WDT_CONTROL:  rdata = {wdt_load_val, 15'b0, wdt_en};
                ADDR_WDT_REFRESH:  rdata = 32'h0000_0000;
                ADDR_PWM_CONTROL:  rdata = {16'b0, pwm_prescaler, 7'b0, pwm_en};
                ADDR_PWM_DUTY:     rdata = {24'b0, pwm_duty};
                ADDR_SPI_CONTROL:  rdata = {14'b0, spi_done, spi_busy, spi_clk_div, 7'b0, spi_en};
                ADDR_SPI_DATA:     rdata = {16'b0, spi_rx_data, spi_tx_data};
                default:           rdata = {DATA_WIDTH{1'b0}};
            endcase
        end
    end

endmodule
