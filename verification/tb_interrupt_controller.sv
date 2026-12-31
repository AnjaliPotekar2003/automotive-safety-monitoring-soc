//==============================================================================
// Testbench:   tb_interrupt_controller
// Project:     Automotive Safety Monitoring SoC
// Description: Self-checking SystemVerilog testbench for interrupt_controller.
//              Verifies reset, rising-edge latching, enable masking, W1C
//              clearing, and simultaneous set-over-clear priority.
//              Drives stimulus on negedge clk to avoid delta-cycle races.
//==============================================================================

`timescale 1ns/1ps

module tb_interrupt_controller;

    localparam int NUM_IRQS = 7;

    logic                clk;
    logic                rst_n;
    logic [NUM_IRQS-1:0] irq_sources;
    logic [NUM_IRQS-1:0] int_enable;
    logic [NUM_IRQS-1:0] int_clear;
    logic [NUM_IRQS-1:0] int_status;
    logic                irq_out;

    int pass_count = 0;
    int fail_count = 0;

    interrupt_controller #(
        .NUM_IRQS(NUM_IRQS)
    ) dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .irq_sources (irq_sources),
        .int_enable  (int_enable),
        .int_clear   (int_clear),
        .int_status  (int_status),
        .irq_out     (irq_out)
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
        $dumpfile("simulation/waveforms/tb_interrupt_controller.vcd");
        $dumpvars(0, tb_interrupt_controller);

        rst_n       = 1'b0;
        irq_sources = '0;
        int_enable  = '0;
        int_clear   = '0;

        repeat (2) @(posedge clk);
        #1;
        check_cond("Reset clears status and irq_out", (int_status == '0) && (irq_out == 1'b0));

        // Drive inputs on negedge clk for clean setup time
        @(negedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        // Trigger source 0 while masked
        @(negedge clk);
        irq_sources = 7'b000_0001;
        @(posedge clk); #1;
        check_cond("Rising edge latches status bit 0", int_status === 7'b000_0001);
        check_cond("Masked interrupt keeps irq_out low", irq_out === 1'b0);

        // Enable bit 0
        int_enable = 7'b000_0001;
        #1;
        check_cond("Enabling latched bit asserts irq_out", irq_out === 1'b1);

        // Clear bit 0 via W1C while source stays high (should stay cleared until new rising edge)
        @(negedge clk);
        int_clear = 7'b000_0001;
        @(posedge clk); #1;
        check_cond("W1C clears status bit 0 and deasserts irq_out",
            (int_status === 7'b000_0000) && (irq_out === 1'b0));
        @(negedge clk);
        int_clear = 7'b000_0000;

        // Multiple sources + simultaneous clear/new-edge priority
        irq_sources = 7'b000_0000;
        int_enable  = 7'b100_0100;
        @(posedge clk);

        @(negedge clk);
        irq_sources = 7'b100_0100; // Rising edges on bits 6 and 2
        int_clear   = 7'b100_0000; // Simultaneous clear on bit 6
        @(posedge clk); #1;
        check_cond("New rising edge wins over simultaneous W1C",
            (int_status === 7'b100_0100) && (irq_out === 1'b1));
        @(negedge clk);
        int_clear   = 7'b000_0000;

        // Clear only bit 2 -> bit 6 keeps irq_out high
        int_clear = 7'b000_0100;
        @(posedge clk); #1;
        check_cond("Partial W1C leaves bit 6 pending and irq_out high",
            (int_status === 7'b100_0000) && (irq_out === 1'b1));
        @(negedge clk);
        int_clear = 7'b000_0000;

        // Clear bit 6
        int_clear = 7'b100_0000;
        @(posedge clk); #1;
        check_cond("Clearing last active bit deasserts irq_out",
            (int_status === 7'b000_0000) && (irq_out === 1'b0));
        @(negedge clk);
        int_clear = 7'b000_0000;

        $display("=============================================");
        $display("tb_interrupt_controller SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
        $display("=============================================");
        if (fail_count != 0) $fatal(1, "tb_interrupt_controller FAILED");
        $finish;
    end

endmodule
