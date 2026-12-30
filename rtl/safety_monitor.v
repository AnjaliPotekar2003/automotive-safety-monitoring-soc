//==============================================================================
// Module:      safety_monitor
// Project:     Automotive Safety Monitoring SoC
// Description: Automotive safety threshold comparator and fault detector.
//              Monitors engine temperature (> threshold), battery voltage
//              (< threshold), vehicle speed (> threshold), and hardware
//              sensor fault signals under global and per-channel enables.
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module safety_monitor (
    input  wire       clk,
    input  wire       rst_n,

    // Enable controls
    input  wire       soc_en,
    input  wire       temp_mon_en,
    input  wire       batt_mon_en,
    input  wire       speed_mon_en,
    input  wire       fault_mon_en,

    // Synchronized sensor measurements
    input  wire [7:0] temp_data,
    input  wire [7:0] batt_data,
    input  wire [7:0] speed_data,
    input  wire [2:0] sensor_fault_in, // [0]=temp, [1]=batt, [2]=speed

    // Programmable thresholds
    input  wire [7:0] temp_threshold,
    input  wire [7:0] batt_threshold,
    input  wire [7:0] speed_threshold,

    // Registered warning and fault outputs
    output reg        overtemp_warn,
    output reg        low_batt_warn,
    output reg        overspeed_warn,
    output reg  [2:0] sensor_fault_flag
);

    wire temp_cond;
    wire batt_cond;
    wire speed_cond;
    wire [2:0] fault_cond;

    assign temp_cond  = soc_en && temp_mon_en  && (temp_data  > temp_threshold);
    assign batt_cond  = soc_en && batt_mon_en  && (batt_data  < batt_threshold);
    assign speed_cond = soc_en && speed_mon_en && (speed_data > speed_threshold);
    assign fault_cond = (soc_en && fault_mon_en) ? sensor_fault_in : 3'b000;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            overtemp_warn     <= 1'b0;
            low_batt_warn     <= 1'b0;
            overspeed_warn    <= 1'b0;
            sensor_fault_flag <= 3'b000;
        end else begin
            overtemp_warn     <= temp_cond;
            low_batt_warn     <= batt_cond;
            overspeed_warn    <= speed_cond;
            sensor_fault_flag <= fault_cond;
        end
    end

endmodule
