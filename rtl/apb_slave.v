//==============================================================================
// Module:      apb_slave
// Project:     Automotive Safety Monitoring SoC
// Description: AMBA APB3-compatible peripheral slave interface.
//              Implements IDLE -> SETUP -> ACCESS protocol tracking, 32-bit
//              word-aligned address validation (0x00 - 0x3C), zero-wait-state
//              PREADY, single-cycle register write/read strobes, and PSLVERR
//              generation on unaligned or out-of-range accesses.
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module apb_slave #(
    parameter ADDR_WIDTH = 8,
    parameter DATA_WIDTH = 32,
    parameter MAX_ADDR   = 8'h3C
)(
    input  wire                  pclk,
    input  wire                  presetn,

    // AMBA APB3 slave bus
    input  wire                  psel,
    input  wire                  penable,
    input  wire                  pwrite,
    input  wire [ADDR_WIDTH-1:0] paddr,
    input  wire [DATA_WIDTH-1:0] pwdata,
    output wire [DATA_WIDTH-1:0] prdata,
    output wire                  pready,
    output wire                  pslverr,

    // Internal register-bus interface
    output wire                  reg_wr_en,
    output wire                  reg_rd_en,
    output wire [ADDR_WIDTH-1:0] reg_addr,
    output wire [DATA_WIDTH-1:0] reg_wdata,
    input  wire [DATA_WIDTH-1:0] reg_rdata
);

    // APB protocol FSM states (informational protocol tracking)
    localparam [1:0] ST_IDLE   = 2'b00;
    localparam [1:0] ST_SETUP  = 2'b01;
    localparam [1:0] ST_ACCESS = 2'b10;

    reg [1:0] state;
    reg [1:0] next_state;

    // Address validity: 4-byte aligned and within mapped range [0x00, MAX_ADDR]
    wire addr_aligned;
    wire addr_in_range;
    wire addr_valid;

    assign addr_aligned  = (paddr[1:0] == 2'b00);
    assign addr_in_range = (paddr <= MAX_ADDR);
    assign addr_valid    = addr_aligned && addr_in_range;

    // Sequential state register with asynchronous active-low reset
    always @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            state <= ST_IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Next-state combinational logic
    always @(*) begin
        next_state = state;
        case (state)
            ST_IDLE: begin
                if (psel && !penable) begin
                    next_state = ST_SETUP;
                end else if (psel && penable) begin
                    // Supports masters presenting an already-active access phase
                    next_state = ST_ACCESS;
                end else begin
                    next_state = ST_IDLE;
                end
            end

            ST_SETUP: begin
                if (psel && penable) begin
                    next_state = ST_ACCESS;
                end else if (!psel) begin
                    next_state = ST_IDLE;
                end else begin
                    next_state = ST_SETUP;
                end
            end

            ST_ACCESS: begin
                if (psel && !penable) begin
                    // Back-to-back transfer: directly enter SETUP phase
                    next_state = ST_SETUP;
                end else begin
                    next_state = ST_IDLE;
                end
            end

            default: begin
                next_state = ST_IDLE;
            end
        endcase
    end

    // Zero-wait-state APB access phase detection
    wire access_phase;
    assign access_phase = psel && penable && (state == ST_SETUP || state == ST_ACCESS);

    assign pready    = access_phase;
    assign pslverr   = access_phase && !addr_valid;

    assign reg_wr_en = access_phase && pwrite  && addr_valid;
    assign reg_rd_en = access_phase && !pwrite && addr_valid;
    assign reg_addr  = paddr;
    assign reg_wdata = pwdata;

    // Return zero on invalid reads to prevent undefined bus data leakage
    assign prdata    = (access_phase && !pwrite && addr_valid) ? reg_rdata : {DATA_WIDTH{1'b0}};

endmodule
