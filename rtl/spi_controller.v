//==============================================================================
// Module:      spi_controller
// Project:     Automotive Safety Monitoring SoC
// Description: Full-duplex SPI Master controller (Mode 0: CPOL=0, CPHA=0)
//              with programmable clock divider and 8-bit MSB-first transfers.
//              SCLK half-period = (clk_div + 1) system clock cycles.
//              Generates active-low chip select (spi_cs_n), busy, and done
//              status flags.
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module spi_controller #(
    parameter DATA_WIDTH = 8,
    parameter DIV_WIDTH  = 8
)(
    input  wire                  clk,
    input  wire                  rst_n,

    input  wire                  spi_en,
    input  wire                  spi_start,
    input  wire [DIV_WIDTH-1:0]  clk_div,
    input  wire [DATA_WIDTH-1:0] tx_data,

    output reg  [DATA_WIDTH-1:0] rx_data,
    output reg                   spi_busy,
    output reg                   spi_done,

    // External SPI pins
    output reg                   spi_sclk,
    output reg                   spi_mosi,
    input  wire                  spi_miso,
    output reg                   spi_cs_n
);

    localparam [1:0] ST_IDLE     = 2'b00;
    localparam [1:0] ST_TRANSFER = 2'b01;
    localparam [1:0] ST_FINISH   = 2'b10;

    reg [1:0]            state;
    reg [DIV_WIDTH-1:0]  div_cnt;
    reg [DATA_WIDTH-1:0] tx_shift;
    reg [DATA_WIDTH-1:0] rx_shift;
    reg [3:0]            bit_idx; // Counts 0..DATA_WIDTH-1

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= ST_IDLE;
            div_cnt  <= {DIV_WIDTH{1'b0}};
            tx_shift <= {DATA_WIDTH{1'b0}};
            rx_shift <= {DATA_WIDTH{1'b0}};
            bit_idx  <= 4'd0;
            rx_data  <= {DATA_WIDTH{1'b0}};
            spi_busy <= 1'b0;
            spi_done <= 1'b0;
            spi_sclk <= 1'b0;
            spi_mosi <= 1'b0;
            spi_cs_n <= 1'b1;
        end else if (!spi_en) begin
            state    <= ST_IDLE;
            div_cnt  <= {DIV_WIDTH{1'b0}};
            bit_idx  <= 4'd0;
            spi_busy <= 1'b0;
            spi_done <= 1'b0;
            spi_sclk <= 1'b0;
            spi_mosi <= 1'b0;
            spi_cs_n <= 1'b1;
        end else begin
            case (state)
                ST_IDLE: begin
                    spi_sclk <= 1'b0;
                    spi_cs_n <= 1'b1;
                    spi_busy <= 1'b0;
                    if (spi_start) begin
                        tx_shift <= tx_data;
                        rx_shift <= {DATA_WIDTH{1'b0}};
                        bit_idx  <= DATA_WIDTH - 1;
                        div_cnt  <= {DIV_WIDTH{1'b0}};
                        spi_mosi <= tx_data[DATA_WIDTH-1]; // MSB presented before 1st rising edge
                        spi_cs_n <= 1'b0;
                        spi_busy <= 1'b1;
                        spi_done <= 1'b0;
                        state    <= ST_TRANSFER;
                    end
                end

                ST_TRANSFER: begin
                    if (div_cnt >= clk_div) begin
                        div_cnt <= {DIV_WIDTH{1'b0}};
                        if (spi_sclk == 1'b0) begin
                            // Rising edge (CPHA=0): sample MISO
                            spi_sclk <= 1'b1;
                            rx_shift <= {rx_shift[DATA_WIDTH-2:0], spi_miso};
                        end else begin
                            // Falling edge: shift out next MOSI bit or finish
                            spi_sclk <= 1'b0;
                            if (bit_idx == 4'd0) begin
                                state <= ST_FINISH;
                            end else begin
                                bit_idx  <= bit_idx - 4'd1;
                                tx_shift <= {tx_shift[DATA_WIDTH-2:0], 1'b0};
                                spi_mosi <= tx_shift[DATA_WIDTH-2];
                            end
                        end
                    end else begin
                        div_cnt <= div_cnt + {{(DIV_WIDTH-1){1'b0}}, 1'b1};
                    end
                end

                ST_FINISH: begin
                    if (div_cnt >= clk_div) begin
                        div_cnt  <= {DIV_WIDTH{1'b0}};
                        rx_data  <= rx_shift;
                        spi_cs_n <= 1'b1;
                        spi_sclk <= 1'b0;
                        spi_mosi <= 1'b0;
                        spi_busy <= 1'b0;
                        spi_done <= 1'b1;
                        state    <= ST_IDLE;
                    end else begin
                        div_cnt <= div_cnt + {{(DIV_WIDTH-1){1'b0}}, 1'b1};
                    end
                end

                default: begin
                    state <= ST_IDLE;
                end
            endcase
        end
    end

endmodule
