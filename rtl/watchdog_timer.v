//==============================================================================
// Module:      watchdog_timer
// Project:     Automotive Safety Monitoring SoC
// Description: Configurable automotive watchdog down-counter timer.
//              Decrements every clock cycle while enabled. Writing the refresh
//              magic key asserts wdt_refresh, reloading load_val and clearing
//              any latched timeout flag. When counter reaches zero, generates
//              a single-cycle wdt_reset_out pulse and sets wdt_timeout sticky.
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module watchdog_timer #(
    parameter WDT_WIDTH = 16
)(
    input  wire                 clk,
    input  wire                 rst_n,

    input  wire                 wdt_en,
    input  wire [WDT_WIDTH-1:0] wdt_load_val,
    input  wire                 wdt_refresh,

    output reg                  wdt_timeout,
    output reg                  wdt_reset_out,
    output wire [WDT_WIDTH-1:0] wdt_count_out
);

    reg [WDT_WIDTH-1:0] counter;
    reg                 wdt_en_prev;

    assign wdt_count_out = counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter       <= {WDT_WIDTH{1'b0}};
            wdt_en_prev   <= 1'b0;
            wdt_timeout   <= 1'b0;
            wdt_reset_out <= 1'b0;
        end else begin
            wdt_en_prev   <= wdt_en;
            wdt_reset_out <= 1'b0;

            if (!wdt_en) begin
                counter <= wdt_load_val;
                if (wdt_refresh) begin
                    wdt_timeout <= 1'b0;
                end
            end else if (!wdt_en_prev) begin
                // Reload cleanly on rising edge of enable
                counter     <= wdt_load_val;
                wdt_timeout <= 1'b0;
            end else if (wdt_refresh) begin
                counter     <= wdt_load_val;
                wdt_timeout <= 1'b0;
            end else if (counter == {WDT_WIDTH{1'b0}}) begin
                // Counter expired: issue reset pulse, latch timeout, reload
                wdt_timeout   <= 1'b1;
                wdt_reset_out <= 1'b1;
                counter       <= wdt_load_val;
            end else begin
                counter <= counter - {{(WDT_WIDTH-1){1'b0}}, 1'b1};
            end
        end
    end

endmodule
