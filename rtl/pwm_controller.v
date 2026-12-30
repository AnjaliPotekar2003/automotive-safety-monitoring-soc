//==============================================================================
// Module:      pwm_controller
// Project:     Automotive Safety Monitoring SoC
// Description: Configurable automotive PWM controller with 8-bit clock
//              prescaler and 8-bit duty-cycle control (256-step period).
//              Double-buffers duty cycle at period boundaries when enabled
//              for glitch-free output updates.
//              Duty ratio = pwm_duty / 256 (0 -> 0%, 128 -> 50%, 255 -> 99.6%).
// Standard:    Synthesizable Verilog-2001
//==============================================================================

`timescale 1ns/1ps

module pwm_controller #(
    parameter PWM_WIDTH  = 8,
    parameter PRESC_BITS = 8
)(
    input  wire                  clk,
    input  wire                  rst_n,

    input  wire                  pwm_en,
    input  wire [PRESC_BITS-1:0] prescaler,
    input  wire [PWM_WIDTH-1:0]  duty_cycle,

    output reg                   pwm_out
);

    reg [PRESC_BITS-1:0] presc_cnt;
    reg [PWM_WIDTH-1:0]  pwm_cnt;
    reg [PWM_WIDTH-1:0]  duty_shadow;

    wire tick;
    assign tick = (presc_cnt >= prescaler);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            presc_cnt   <= {PRESC_BITS{1'b0}};
            pwm_cnt     <= {PWM_WIDTH{1'b0}};
            duty_shadow <= {PWM_WIDTH{1'b0}};
            pwm_out     <= 1'b0;
        end else if (!pwm_en) begin
            presc_cnt   <= {PRESC_BITS{1'b0}};
            pwm_cnt     <= {PWM_WIDTH{1'b0}};
            duty_shadow <= duty_cycle;
            pwm_out     <= 1'b0;
        end else begin
            // Prescaler tick generation
            if (tick) begin
                presc_cnt <= {PRESC_BITS{1'b0}};
                if (pwm_cnt == {PWM_WIDTH{1'b1}}) begin
                    pwm_cnt     <= {PWM_WIDTH{1'b0}};
                    duty_shadow <= duty_cycle;
                end else begin
                    pwm_cnt <= pwm_cnt + {{(PWM_WIDTH-1){1'b0}}, 1'b1};
                end
            end else begin
                presc_cnt <= presc_cnt + {{(PRESC_BITS-1){1'b0}}, 1'b1};
            end

            // Registered glitch-free PWM comparison output
            pwm_out <= (pwm_cnt < duty_shadow);
        end
    end

endmodule
