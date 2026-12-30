//==============================================================================
// Module:      sensor_interface
// Project:     Automotive Safety Monitoring SoC
// Description: Two-stage synchronizer and sampling interface for external
//              automotive sensor signals (engine temperature, battery voltage,
//              vehicle speed, and 3-bit hardware sensor fault inputs).
//              Mitigates metastability on asynchronous ECU harness inputs.
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module sensor_interface #(
    parameter SENSOR_WIDTH = 8,
    parameter FAULT_WIDTH  = 3
)(
    input  wire                    clk,
    input  wire                    rst_n,

    // Raw asynchronous external sensor inputs
    input  wire [SENSOR_WIDTH-1:0] temp_in,
    input  wire [SENSOR_WIDTH-1:0] batt_in,
    input  wire [SENSOR_WIDTH-1:0] speed_in,
    input  wire [FAULT_WIDTH-1:0]  fault_in,

    // Synchronized sensor outputs to internal SoC logic
    output reg  [SENSOR_WIDTH-1:0] temp_sync,
    output reg  [SENSOR_WIDTH-1:0] batt_sync,
    output reg  [SENSOR_WIDTH-1:0] speed_sync,
    output reg  [FAULT_WIDTH-1:0]  fault_sync
);

    // First-stage metastability capture flip-flops
    reg [SENSOR_WIDTH-1:0] temp_meta;
    reg [SENSOR_WIDTH-1:0] batt_meta;
    reg [SENSOR_WIDTH-1:0] speed_meta;
    reg [FAULT_WIDTH-1:0]  fault_meta;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            temp_meta  <= {SENSOR_WIDTH{1'b0}};
            batt_meta  <= {SENSOR_WIDTH{1'b0}};
            speed_meta <= {SENSOR_WIDTH{1'b0}};
            fault_meta <= {FAULT_WIDTH{1'b0}};

            temp_sync  <= {SENSOR_WIDTH{1'b0}};
            batt_sync  <= {SENSOR_WIDTH{1'b0}};
            speed_sync <= {SENSOR_WIDTH{1'b0}};
            fault_sync <= {FAULT_WIDTH{1'b0}};
        end else begin
            temp_meta  <= temp_in;
            batt_meta  <= batt_in;
            speed_meta <= speed_in;
            fault_meta <= fault_in;

            temp_sync  <= temp_meta;
            batt_sync  <= batt_meta;
            speed_sync <= speed_meta;
            fault_sync <= fault_meta;
        end
    end

endmodule
