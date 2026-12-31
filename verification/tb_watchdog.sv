//==============================================================================
// Testbench:   tb_watchdog
// Project:     Automotive Safety Monitoring SoC
// Description: Self-checking SystemVerilog testbench for watchdog_timer.
//              Verifies reset, refresh reload preventing timeout, actual
//              timeout + reset pulse generation, and clearing on refresh.
//              Drives stimulus on negedge clk to avoid delta-cycle races.
//==============================================================================

`timescale 1ns/1ps

module tb_watchdog;

    localparam int WDT_WIDTH = 16;

    logic                 clk;
    logic                 rst_n;
    logic                 wdt_en;
    logic [WDT_WIDTH-1:0] wdt_load_val;
    logic                 wdt_refresh;
    logic                 wdt_timeout;
    logic                 wdt_reset_out;
    logic [WDT_WIDTH-1:0] wdt_count_out;

    int pass_count = 0;
    int fail_count = 0;

    watchdog_timer #(
        .WDT_WIDTH(WDT_WIDTH)
    ) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .wdt_en        (wdt_en),
        .wdt_load_val  (wdt_load_val),
        .wdt_refresh   (wdt_refresh),
        .wdt_timeout   (wdt_timeout),
        .wdt_reset_out (wdt_reset_out),
        .wdt_count_out (wdt_count_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic check_cond(input string name, input logic cond);
        if (cond) begin
            $display("[PASS] %s", name);
            pass_count++;
        end else begin
            $display("[FAIL] %s (time=%0t)", name, $time);
            fail_count++;
        end
    endtask

    initial begin
        int reset_pulses;

        $dumpfile("simulation/waveforms/tb_watchdog.vcd");
        $dumpvars(0, tb_watchdog);

        rst_n        = 1'b0;
        wdt_en       = 1'b0;
        wdt_load_val = 16'd10;
        wdt_refresh  = 1'b0;

        repeat (2) @(posedge clk);
        #1;
        check_cond("Reset clears timeout, reset_out, and counter",
            (!wdt_timeout && !wdt_reset_out && wdt_count_out == 16'd0));

        // Drive inputs on negedge clk for clean setup time
        @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        wdt_en = 1'b1;
        @(posedge clk); #1;
        check_cond("Enabling watchdog loads initial count", wdt_count_out == 16'd10);

        // Wait 6 cycles and refresh before expiration
        repeat (6) @(posedge clk);
        @(negedge clk);
        wdt_refresh = 1'b1;
        @(posedge clk); #1;
        @(negedge clk);
        wdt_refresh = 1'b0;
        check_cond("Watchdog refresh reloads counter and prevents timeout",
            (!wdt_timeout && !wdt_reset_out && wdt_count_out == 16'd10));

        // Let watchdog expire without refresh (15 cycles captures exactly 1 timeout)
        reset_pulses = 0;
        for (int i = 0; i < 15; i++) begin
            @(posedge clk); #1;
            if (wdt_reset_out) reset_pulses++;
        end
        check_cond("Watchdog timeout latched after expiration", wdt_timeout === 1'b1);
        check_cond("Watchdog emitted single-cycle reset pulse", reset_pulses == 1);

        // Refresh clears sticky timeout flag
        @(negedge clk);
        wdt_refresh = 1'b1;
        @(posedge clk); #1;
        @(negedge clk);
        wdt_refresh = 1'b0;
        check_cond("Refresh clears sticky timeout flag", wdt_timeout === 1'b0);

        $display("=============================================");
        $display("tb_watchdog SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
        $display("=============================================");
        if (fail_count != 0) $fatal(1, "tb_watchdog FAILED");
        $finish;
    end

endmodule
