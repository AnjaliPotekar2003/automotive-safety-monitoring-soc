//==============================================================================
// Testbench:   tb_safety_monitor
// Project:     Automotive Safety Monitoring SoC
// Description: Self-checking SystemVerilog testbench for safety_monitor.
//              Verifies reset, normal conditions, overtemperature, low battery,
//              overspeed, sensor faults, boundary equality, and channel disable.
//==============================================================================

`timescale 1ns/1ps

module tb_safety_monitor;

    logic       clk;
    logic       rst_n;
    logic       soc_en;
    logic       temp_mon_en;
    logic       batt_mon_en;
    logic       speed_mon_en;
    logic       fault_mon_en;
    logic [7:0] temp_data;
    logic [7:0] batt_data;
    logic [7:0] speed_data;
    logic [2:0] sensor_fault_in;
    logic [7:0] temp_threshold;
    logic [7:0] batt_threshold;
    logic [7:0] speed_threshold;

    logic       overtemp_warn;
    logic       low_batt_warn;
    logic       overspeed_warn;
    logic [2:0] sensor_fault_flag;

    int pass_count = 0;
    int fail_count = 0;

    safety_monitor dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .soc_en            (soc_en),
        .temp_mon_en       (temp_mon_en),
        .batt_mon_en       (batt_mon_en),
        .speed_mon_en      (speed_mon_en),
        .fault_mon_en      (fault_mon_en),
        .temp_data         (temp_data),
        .batt_data         (batt_data),
        .speed_data        (speed_data),
        .sensor_fault_in   (sensor_fault_in),
        .temp_threshold    (temp_threshold),
        .batt_threshold    (batt_threshold),
        .speed_threshold   (speed_threshold),
        .overtemp_warn     (overtemp_warn),
        .low_batt_warn     (low_batt_warn),
        .overspeed_warn    (overspeed_warn),
        .sensor_fault_flag (sensor_fault_flag)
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
        $dumpfile("simulation/waveforms/tb_safety_monitor.vcd");
        $dumpvars(0, tb_safety_monitor);

        rst_n           = 1'b0;
        soc_en          = 1'b1;
        temp_mon_en     = 1'b1;
        batt_mon_en     = 1'b1;
        speed_mon_en    = 1'b1;
        fault_mon_en    = 1'b1;
        temp_data       = 8'd85;
        batt_data       = 8'd126;
        speed_data      = 8'd60;
        sensor_fault_in = 3'b000;
        temp_threshold  = 8'd105;
        batt_threshold  = 8'd110;
        speed_threshold = 8'd120;

        repeat (2) @(posedge clk);
        #1;
        check_cond("Reset clears all warnings and faults",
            (!overtemp_warn && !low_batt_warn && !overspeed_warn && sensor_fault_flag == 3'b000));

        rst_n = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        check_cond("Normal operating conditions produce no warnings",
            (!overtemp_warn && !low_batt_warn && !overspeed_warn && sensor_fault_flag == 3'b000));

        // Boundary equality should NOT warn (strictly > or <)
        temp_data  = 8'd105;
        batt_data  = 8'd110;
        speed_data = 8'd120;
        @(posedge clk); #1;
        check_cond("Exact threshold boundary does not trigger warnings",
            (!overtemp_warn && !low_batt_warn && !overspeed_warn));

        // Overtemperature
        temp_data = 8'd106;
        @(posedge clk); #1;
        check_cond("Overtemperature detected (> threshold)",
            (overtemp_warn && !low_batt_warn && !overspeed_warn));

        // Low battery
        temp_data = 8'd90;
        batt_data = 8'd109;
        @(posedge clk); #1;
        check_cond("Low battery detected (< threshold)",
            (!overtemp_warn && low_batt_warn && !overspeed_warn));

        // Overspeed
        batt_data  = 8'd125;
        speed_data = 8'd135;
        @(posedge clk); #1;
        check_cond("Overspeed detected (> threshold)",
            (!overtemp_warn && !low_batt_warn && overspeed_warn));

        // Sensor faults
        speed_data      = 8'd80;
        sensor_fault_in = 3'b101;
        @(posedge clk); #1;
        check_cond("Sensor faults [2] and [0] captured", sensor_fault_flag === 3'b101);

        // Global disable suppresses all outputs
        temp_data  = 8'd150;
        batt_data  = 8'd80;
        speed_data = 8'd200;
        soc_en     = 1'b0;
        @(posedge clk); #1;
        check_cond("Global soc_en=0 suppresses all warnings and faults",
            (!overtemp_warn && !low_batt_warn && !overspeed_warn && sensor_fault_flag == 3'b000));

        // Re-enable global but disable temp channel only
        soc_en      = 1'b1;
        temp_mon_en = 1'b0;
        @(posedge clk); #1;
        check_cond("Channel disable suppresses overtemp only",
            (!overtemp_warn && low_batt_warn && overspeed_warn && sensor_fault_flag == 3'b101));

        $display("=============================================");
        $display("tb_safety_monitor SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
        $display("=============================================");
        if (fail_count != 0) $fatal(1, "tb_safety_monitor FAILED");
        $finish;
    end

endmodule
