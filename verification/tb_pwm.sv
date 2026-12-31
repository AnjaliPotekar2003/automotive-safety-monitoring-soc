//==============================================================================
// Testbench:   tb_pwm
// Project:     Automotive Safety Monitoring SoC
// Description: Self-checking SystemVerilog testbench for pwm_controller.
//              Measures high-cycle counts over full 256-step periods for
//              0%, 25%, 50%, and ~75% duty cycles, and verifies disable state.
//              Drives stimulus on negedge clk to avoid delta-cycle races.
//==============================================================================

`timescale 1ns/1ps

module tb_pwm;

    logic       clk;
    logic       rst_n;
    logic       pwm_en;
    logic [7:0] prescaler;
    logic [7:0] duty_cycle;
    logic       pwm_out;

    int pass_count = 0;
    int fail_count = 0;

    pwm_controller #(
        .PWM_WIDTH (8),
        .PRESC_BITS(8)
    ) dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .pwm_en     (pwm_en),
        .prescaler  (prescaler),
        .duty_cycle (duty_cycle),
        .pwm_out    (pwm_out)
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

    task automatic measure_duty(input logic [7:0] duty, output int high_cycles);
        // Disable cleanly on negedge so shadow register latches on next posedge
        @(negedge clk);
        pwm_en     = 1'b0;
        duty_cycle = duty;
        @(posedge clk);
        @(negedge clk);
        pwm_en     = 1'b1;

        high_cycles = 0;
        for (int i = 0; i < 256; i++) begin
            @(posedge clk); #1;
            if (pwm_out) high_cycles++;
        end
    endtask

    initial begin
        int highs;

        $dumpfile("simulation/waveforms/tb_pwm.vcd");
        $dumpvars(0, tb_pwm);

        rst_n      = 1'b0;
        pwm_en     = 1'b0;
        prescaler  = 8'd0;
        duty_cycle = 8'd0;

        repeat (2) @(posedge clk);
        #1;
        check_cond("Reset drives pwm_out low", pwm_out === 1'b0);

        @(negedge clk);
        rst_n = 1'b1;

        measure_duty(8'd0, highs);
        check_cond($sformatf("Duty 0/256 gives 0 high cycles (got %0d)", highs), highs == 0);

        measure_duty(8'd64, highs);
        check_cond($sformatf("Duty 64/256 (~25%%) gives 64 high cycles (got %0d)", highs), highs == 64);

        measure_duty(8'd128, highs);
        check_cond($sformatf("Duty 128/256 (50%%) gives 128 high cycles (got %0d)", highs), highs == 128);

        measure_duty(8'd192, highs);
        check_cond($sformatf("Duty 192/256 (75%%) gives 192 high cycles (got %0d)", highs), highs == 192);

        // Verify disable forces output low
        @(negedge clk);
        pwm_en = 1'b0;
        @(posedge clk); #1;
        check_cond("Disabling PWM forces output low", pwm_out === 1'b0);

        $display("=============================================");
        $display("tb_pwm SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
        $display("=============================================");
        if (fail_count != 0) $fatal(1, "tb_pwm FAILED");
        $finish;
    end

endmodule
