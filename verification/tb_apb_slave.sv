//==============================================================================
// Testbench:   tb_apb_slave
// Project:     Automotive Safety Monitoring SoC
// Description: Self-checking SystemVerilog testbench for apb_slave.
//              Verifies reset state, APB write/read phases, back-to-back
//              transfers, unaligned address PSLVERR, and out-of-range PSLVERR.
//==============================================================================

`timescale 1ns/1ps

module tb_apb_slave;

    localparam int ADDR_WIDTH = 8;
    localparam int DATA_WIDTH = 32;

    logic                  pclk;
    logic                  presetn;
    logic                  psel;
    logic                  penable;
    logic                  pwrite;
    logic [ADDR_WIDTH-1:0] paddr;
    logic [DATA_WIDTH-1:0] pwdata;
    logic [DATA_WIDTH-1:0] prdata;
    logic                  pready;
    logic                  pslverr;

    logic                  reg_wr_en;
    logic                  reg_rd_en;
    logic [ADDR_WIDTH-1:0] reg_addr;
    logic [DATA_WIDTH-1:0] reg_wdata;
    logic [DATA_WIDTH-1:0] reg_rdata;

    // Simple backing memory model for standalone apb_slave test
    logic [DATA_WIDTH-1:0] mem [0:15];

    int pass_count = 0;
    int fail_count = 0;

    apb_slave #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .MAX_ADDR  (8'h3C)
    ) dut (
        .pclk      (pclk),
        .presetn   (presetn),
        .psel      (psel),
        .penable   (penable),
        .pwrite    (pwrite),
        .paddr     (paddr),
        .pwdata    (pwdata),
        .prdata    (prdata),
        .pready    (pready),
        .pslverr   (pslverr),
        .reg_wr_en (reg_wr_en),
        .reg_rd_en (reg_rd_en),
        .reg_addr  (reg_addr),
        .reg_wdata (reg_wdata),
        .reg_rdata (reg_rdata)
    );

    initial pclk = 1'b0;
    always #5 pclk = ~pclk;

    always_ff @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            for (int i = 0; i < 16; i++) mem[i] <= '0;
        end else if (reg_wr_en) begin
            mem[reg_addr[5:2]] <= reg_wdata;
        end
    end

    assign reg_rdata = mem[reg_addr[5:2]];

    task automatic check_cond(input string name, input logic cond);
        if (cond) begin
            $display("[PASS] %s", name);
            pass_count++;
        end else begin
            $display("[FAIL] %s (time=%0t)", name, $time);
            fail_count++;
        end
    endtask

    task automatic apb_write(
        input  logic [ADDR_WIDTH-1:0] addr,
        input  logic [DATA_WIDTH-1:0] data,
        output logic                  err
    );
        @(negedge pclk);
        psel    = 1'b1;
        penable = 1'b0;
        pwrite  = 1'b1;
        paddr   = addr;
        pwdata  = data;

        @(negedge pclk);
        penable = 1'b1;

        #1;
        err = pslverr;
        check_cond($sformatf("APB write PREADY addr=0x%02h", addr), pready === 1'b1);

        @(posedge pclk);
        @(negedge pclk);
        psel    = 1'b0;
        penable = 1'b0;
        pwrite  = 1'b0;
    endtask

    task automatic apb_read(
        input  logic [ADDR_WIDTH-1:0] addr,
        output logic [DATA_WIDTH-1:0] data,
        output logic                  err
    );
        @(negedge pclk);
        psel    = 1'b1;
        penable = 1'b0;
        pwrite  = 1'b0;
        paddr   = addr;

        @(negedge pclk);
        penable = 1'b1;

        #1;
        data = prdata;
        err  = pslverr;
        check_cond($sformatf("APB read PREADY addr=0x%02h", addr), pready === 1'b1);

        @(posedge pclk);
        @(negedge pclk);
        psel    = 1'b0;
        penable = 1'b0;
    endtask

    initial begin
        logic [31:0] rdata;
        logic        err;

        $dumpfile("simulation/waveforms/tb_apb_slave.vcd");
        $dumpvars(0, tb_apb_slave);

        presetn = 1'b0;
        psel    = 1'b0;
        penable = 1'b0;
        pwrite  = 1'b0;
        paddr   = '0;
        pwdata  = '0;

        repeat (3) @(posedge pclk);
        #1;
        check_cond("Reset outputs inactive", (pready === 1'b0) && (pslverr === 1'b0) && (reg_wr_en === 1'b0));

        presetn = 1'b1;
        repeat (2) @(posedge pclk);

        // Valid write & read
        apb_write(8'h10, 32'h0000_00AA, err);
        check_cond("Valid write has no PSLVERR", err === 1'b0);

        apb_read(8'h10, rdata, err);
        check_cond("Valid read has no PSLVERR", err === 1'b0);
        check_cond("Readback matches written value (0xAA)", rdata === 32'h0000_00AA);

        // Another address boundary check (0x3C)
        apb_write(8'h3C, 32'hCAFE_BABE, err);
        check_cond("Max valid addr 0x3C write ok", err === 1'b0);
        apb_read(8'h3C, rdata, err);
        check_cond("Max valid addr 0x3C readback ok", (err === 1'b0) && (rdata === 32'hCAFE_BABE));

        // Unaligned address error
        apb_write(8'h12, 32'h1234_5678, err);
        check_cond("Unaligned write asserts PSLVERR", err === 1'b1);
        apb_read(8'h13, rdata, err);
        check_cond("Unaligned read asserts PSLVERR and returns 0", (err === 1'b1) && (rdata === 32'h0));

        // Out-of-range address error
        apb_write(8'h40, 32'h55AA_55AA, err);
        check_cond("Out-of-range write 0x40 asserts PSLVERR", err === 1'b1);
        apb_read(8'h80, rdata, err);
        check_cond("Out-of-range read 0x80 asserts PSLVERR and returns 0", (err === 1'b1) && (rdata === 32'h0));

        // Back-to-back write (0x14) -> read (0x14) without returning to IDLE
        @(negedge pclk);
        psel    = 1'b1;
        penable = 1'b0;
        pwrite  = 1'b1;
        paddr   = 8'h14;
        pwdata  = 32'hDEAD_C0DE;
        @(negedge pclk);
        penable = 1'b1;
        @(posedge pclk);
        @(negedge pclk);
        penable = 1'b0;
        pwrite  = 1'b0;
        paddr   = 8'h14;
        @(negedge pclk);
        penable = 1'b1;
        #1;
        check_cond("Back-to-back write->read data match", (pslverr === 1'b0) && (prdata === 32'hDEAD_C0DE));
        @(posedge pclk);
        @(negedge pclk);
        psel    = 1'b0;
        penable = 1'b0;

        $display("=============================================");
        $display("tb_apb_slave SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
        $display("=============================================");
        if (fail_count != 0) $fatal(1, "tb_apb_slave FAILED");
        $finish;
    end

endmodule
