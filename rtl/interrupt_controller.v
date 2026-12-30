//==============================================================================
// Module:      interrupt_controller
// Project:     Automotive Safety Monitoring SoC
// Description: Multi-source automotive safety interrupt controller.
//              Detects rising edges on 7 fault/event sources, latches pending
//              flags in int_status, supports Write-1-to-Clear (W1C) clearing,
//              masks with int_enable, and drives active-high irq_out.
//              Event mapping:
//                [0] overtemp_warn
//                [1] low_batt_warn
//                [2] overspeed_warn
//                [3] temp_sensor_fault
//                [4] batt_sensor_fault
//                [5] speed_sensor_fault
//                [6] wdt_timeout
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module interrupt_controller #(
    parameter NUM_IRQS = 7
)(
    input  wire                clk,
    input  wire                rst_n,

    input  wire [NUM_IRQS-1:0] irq_sources,
    input  wire [NUM_IRQS-1:0] int_enable,
    input  wire [NUM_IRQS-1:0] int_clear,

    output reg  [NUM_IRQS-1:0] int_status,
    output wire                irq_out
);

    reg  [NUM_IRQS-1:0] irq_sources_prev;
    wire [NUM_IRQS-1:0] irq_rising_edge;

    assign irq_rising_edge = irq_sources & ~irq_sources_prev;
    assign irq_out         = |(int_status & int_enable);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            irq_sources_prev <= {NUM_IRQS{1'b0}};
            int_status       <= {NUM_IRQS{1'b0}};
        end else begin
            irq_sources_prev <= irq_sources;
            // New rising-edge events take priority over simultaneous clear
            int_status       <= (int_status & ~int_clear) | irq_rising_edge;
        end
    end

endmodule
