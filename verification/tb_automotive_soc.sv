//==============================================================================
// Testbench:   tb_automotive_soc
// Project:     Automotive Safety Monitoring SoC
// Description: Full-chip integrated self-checking SystemVerilog testbench.
//              Covers all 17 verification scenarios:
//                1.  Reset functionality
//                2.  Normal temperature operation
//                3.  Overtemperature detection
//                4.  Normal battery voltage
//                5.  Low battery detection
//                6.  Normal vehicle speed
//                7.  Overspeed detection
//                8.  Sensor fault detection
//                9.  APB write transaction
//                10. APB read transaction
//                11. Invalid/unsupported register address handling (PSLVERR)
//                12. Watchdog refresh
//                13. Watchdog timeout & reset pulse
//                14. Interrupt generation
//                15. Interrupt clearing (W1C)
//                16. PWM duty-cycle operation
//                17. Full-duplex SPI master transfer with simulated SPI slave
//==============================================================================

`timescale 1ns/1ps

module tb_automotive_soc;

    localparam int ADDR_WIDTH = 8;
    localparam int DATA_WIDTH = 32;

    // Register offsets
    localparam logic [7:0] REG_CONTROL      = 8'h00;
    localparam logic [7:0] REG_TEMP_DATA    = 8'h04;
    localparam logic [7:0] REG_BATT_DATA    = 8'h08;
    localparam logic [7:0] REG_SPEED_DATA   = 8'h0C;
    localparam logic [7:0] REG_TEMP_THRESH  = 8'h10;
    localparam logic [7:0] REG_BATT_THRESH  = 8'h14;
    localparam logic [7:0] REG_SPEED_THRESH = 8'h18;
    localparam logic [7:0] REG_STATUS       = 8'h1C;
    localparam logic [7:0] REG_INT_ENABLE   = 8'h20;
    localparam logic [7:0] REG_INT_STATUS   = 8'h24;
    localparam logic [7:0] REG_WDT_CONTROL  = 8'h28;
    localparam logic [7:0] REG_WDT_REFRESH  = 8'h2C;
    localparam logic [7:0] REG_PWM_CONTROL  = 8'h30;
    localparam logic [7:0] REG_PWM_DUTY     = 8'h34;
    localparam logic [7:0] REG_SPI_CONTROL  = 8'h38;
    localparam logic [7:0] REG_SPI_DATA     = 8'h3C;

    // DUT signals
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

    logic [7:0]            engine_temp_in;
    logic [7:0]            battery_volt_in;
    logic [7:0]            vehicle_speed_in;
    logic [2:0]            sensor_fault_in;

    logic                  irq_out;
    logic                  wdt_reset_out;
    logic                  pwm_out;
    logic [2:0]            warning_out;

    logic                  spi_sclk;
    logic                  spi_mosi;
    logic                  spi_miso;
    logic                  spi_cs_n;

    // Behavioral SPI Mode-0 Slave model
    logic [7:0] slave_tx_byte = 8'h5C;
    logic [7:0] slave_rx_byte = 8'h00;
    logic [7:0] slave_tx_shift;
    logic [7:0] slave_rx_shift;
    int         slave_bit_cnt;

    int pass_count = 0;
    int fail_count = 0;

    automotive_soc_top dut (
        .pclk             (pclk),
        .presetn          (presetn),
        .psel             (psel),
        .penable          (penable),
        .pwrite           (pwrite),
        .paddr            (paddr),
        .pwdata           (pwdata),
        .prdata           (prdata),
        .pready           (pready),
        .pslverr          (pslverr),
        .engine_temp_in   (engine_temp_in),
        .battery_volt_in  (battery_volt_in),
        .vehicle_speed_in (vehicle_speed_in),
        .sensor_fault_in  (sensor_fault_in),
        .irq_out          (irq_out),
        .wdt_reset_out    (wdt_reset_out),
        .pwm_out          (pwm_out),
        .warning_out      (warning_out),
        .spi_sclk         (spi_sclk),
        .spi_mosi         (spi_mosi),
        .spi_miso         (spi_miso),
        .spi_cs_n         (spi_cs_n)
    );

    // 100 MHz system clock (10 ns period)
    initial pclk = 1'b0;
    always #5 pclk = ~pclk;

    // Simple SPI Mode-0 slave (drives MISO on falling edge / CS_n falling; samples MOSI on rising edge)
    always @(negedge spi_cs_n) begin
        slave_tx_shift = slave_tx_byte;
        slave_rx_shift = 8'h00;
        slave_bit_cnt  = 0;
        spi_miso       = slave_tx_shift[7];
    end

    always @(posedge spi_sclk) begin
        if (!spi_cs_n) begin
            slave_rx_shift = {slave_rx_shift[6:0], spi_mosi};
            slave_bit_cnt++;
            if (slave_bit_cnt == 8) begin
                slave_rx_byte = slave_rx_shift;
            end
        end
    end

    always @(negedge spi_sclk) begin
        if (!spi_cs_n) begin
            slave_tx_shift = {slave_tx_shift[6:0], 1'b0};
            spi_miso       = slave_tx_shift[7];
        end
    end

    // Helper tasks
    task automatic check_cond(input string name, input logic cond);
        if (cond) begin
            $display("[PASS] %s", name);
            pass_count++;
        end else begin
            $display("[FAIL] %s (time=%0t)", name, $time);
            fail_count++;
        end
    endtask

    task automatic apb_write(input logic [7:0] addr, input logic [31:0] data, output logic err);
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
        @(posedge pclk);
        @(negedge pclk);
        psel    = 1'b0;
        penable = 1'b0;
        pwrite  = 1'b0;
    endtask

    task automatic apb_read(input logic [7:0] addr, output logic [31:0] data, output logic err);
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
        @(posedge pclk);
        @(negedge pclk);
        psel    = 1'b0;
        penable = 1'b0;
    endtask

    // Allow 2-stage synchronizer + 1-cycle safety monitor pipeline to settle
    task automatic wait_sensor_sync();
        repeat (5) @(posedge pclk);
    endtask

    initial begin
        logic [31:0] rdata;
        logic        err;
        int          pwm_highs;
        int          wdt_pulses;
        int          spi_wait;

        $dumpfile("simulation/waveforms/tb_automotive_soc.vcd");
        $dumpvars(0, tb_automotive_soc);

        // Initialize inputs
        presetn          = 1'b0;
        psel             = 1'b0;
        penable          = 1'b0;
        pwrite           = 1'b0;
        paddr            = '0;
        pwdata           = '0;
        engine_temp_in   = 8'd85;   // Normal: 85 C
        battery_volt_in  = 8'd126;  // Normal: 12.6 V
        vehicle_speed_in = 8'd65;   // Normal: 65 km/h
        sensor_fault_in  = 3'b000;
        spi_miso         = 1'b0;

        // ------------------------------------------------------------------
        // Scenario 1: Reset functionality
        // ------------------------------------------------------------------
        repeat (4) @(posedge pclk);
        #1;
        check_cond("S01: Reset clears warnings, irq, wdt_reset, pwm, spi_cs_n",
            (warning_out === 3'b000) && (irq_out === 1'b0) &&
            (wdt_reset_out === 1'b0) && (pwm_out === 1'b0) && (spi_cs_n === 1'b1));

        presetn = 1'b1;
        wait_sensor_sync();

        // Check default registers via APB read (Scenario 10)
        apb_read(REG_CONTROL, rdata, err);
        check_cond("S10: APB read CONTROL reset value == 0x1F", (!err && rdata === 32'h0000_001F));
        apb_read(REG_TEMP_THRESH, rdata, err);
        check_cond("S01: Default TEMP_THRESHOLD == 105", (!err && rdata === 32'd105));
        apb_read(REG_BATT_THRESH, rdata, err);
        check_cond("S01: Default BATT_THRESHOLD == 110", (!err && rdata === 32'd110));
        apb_read(REG_SPEED_THRESH, rdata, err);
        check_cond("S01: Default SPEED_THRESHOLD == 120", (!err && rdata === 32'd120));

        // ------------------------------------------------------------------
        // Scenarios 2, 4, 6: Normal temperature, battery, speed
        // ------------------------------------------------------------------
        apb_read(REG_TEMP_DATA, rdata, err);
        check_cond("S02: Normal engine temperature sampled (85 C)", (!err && rdata === 32'd85));
        apb_read(REG_BATT_DATA, rdata, err);
        check_cond("S04: Normal battery voltage sampled (12.6 V)", (!err && rdata === 32'd126));
        apb_read(REG_SPEED_DATA, rdata, err);
        check_cond("S06: Normal vehicle speed sampled (65 km/h)", (!err && rdata === 32'd65));
        apb_read(REG_STATUS, rdata, err);
        check_cond("S02/04/06: Normal operation STATUS == 0", (!err && rdata === 32'h0));

        // ------------------------------------------------------------------
        // Scenario 9: APB write programmable thresholds & interrupt enable
        // ------------------------------------------------------------------
        apb_write(REG_TEMP_THRESH, 32'd100, err);
        check_cond("S09: APB write TEMP_THRESHOLD=100", !err);
        apb_read(REG_TEMP_THRESH, rdata, err);
        check_cond("S09/10: APB readback TEMP_THRESHOLD=100", (!err && rdata === 32'd100));

        apb_write(REG_BATT_THRESH, 32'd115, err);
        apb_write(REG_SPEED_THRESH, 32'd110, err);
        // Clear any startup latch caused by batt_sync resetting to 0 (< 110) before 2-FF sync settles
        apb_write(REG_INT_STATUS, 32'h0000_007F, err);
        apb_write(REG_INT_ENABLE, 32'h0000_007F, err); // Enable all 7 interrupts
        check_cond("S09: APB write INT_ENABLE=0x7F", !err);

        // ------------------------------------------------------------------
        // Scenario 11: Invalid register address handling (PSLVERR)
        // ------------------------------------------------------------------
        apb_write(8'h44, 32'h1234_5678, err);
        check_cond("S11: Out-of-range write 0x44 asserts PSLVERR", err === 1'b1);
        apb_read(8'h11, rdata, err);
        check_cond("S11: Unaligned read 0x11 asserts PSLVERR & returns 0", (err === 1'b1) && (rdata === 32'h0));

        // ------------------------------------------------------------------
        // Scenario 3 & 14: Overtemperature detection + Interrupt generation
        // ------------------------------------------------------------------
        engine_temp_in = 8'd118;
        wait_sensor_sync();
        apb_read(REG_STATUS, rdata, err);
        check_cond("S03: Overtemperature detected (warning_out[0]=1, STATUS[0]=1)",
            (warning_out[0] === 1'b1) && (rdata[0] === 1'b1));
        check_cond("S14: Interrupt asserted on overtemperature", irq_out === 1'b1);

        // ------------------------------------------------------------------
        // Scenario 15: Interrupt clearing (W1C)
        // ------------------------------------------------------------------
        apb_read(REG_INT_STATUS, rdata, err);
        check_cond("S14: INT_STATUS[0] latched", rdata[0] === 1'b1);
        engine_temp_in = 8'd85;
        wait_sensor_sync();
        apb_write(REG_INT_STATUS, 32'h0000_0001, err); // W1C bit 0
        apb_read(REG_INT_STATUS, rdata, err);
        check_cond("S15: W1C clears overtemp interrupt & deasserts irq_out",
            (rdata[0] === 1'b0) && (irq_out === 1'b0));

        // ------------------------------------------------------------------
        // Scenario 5: Low battery detection
        // ------------------------------------------------------------------
        battery_volt_in = 8'd102; // 10.2 V < 11.5 V
        wait_sensor_sync();
        apb_read(REG_STATUS, rdata, err);
        check_cond("S05: Low battery detected (warning_out[1]=1, STATUS[1]=1, irq=1)",
            (warning_out[1] === 1'b1) && (rdata[1] === 1'b1) && (irq_out === 1'b1));
        battery_volt_in = 8'd126;
        wait_sensor_sync();
        apb_write(REG_INT_STATUS, 32'h0000_0002, err);

        // ------------------------------------------------------------------
        // Scenario 7: Overspeed detection
        // ------------------------------------------------------------------
        vehicle_speed_in = 8'd145; // 145 km/h > 110 km/h
        wait_sensor_sync();
        apb_read(REG_STATUS, rdata, err);
        check_cond("S07: Overspeed detected (warning_out[2]=1, STATUS[2]=1, irq=1)",
            (warning_out[2] === 1'b1) && (rdata[2] === 1'b1) && (irq_out === 1'b1));
        vehicle_speed_in = 8'd65;
        wait_sensor_sync();
        apb_write(REG_INT_STATUS, 32'h0000_0004, err);

        // ------------------------------------------------------------------
        // Scenario 8: Sensor fault detection
        // ------------------------------------------------------------------
        sensor_fault_in = 3'b010; // Battery sensor fault
        wait_sensor_sync();
        apb_read(REG_STATUS, rdata, err);
        check_cond("S08: Sensor fault detected (STATUS[4]=1, irq=1)",
            (rdata[4] === 1'b1) && (irq_out === 1'b1));
        sensor_fault_in = 3'b000;
        wait_sensor_sync();
        apb_write(REG_INT_STATUS, 32'h0000_0010, err);

        // ------------------------------------------------------------------
        // Scenario 12 & 13: Watchdog refresh & timeout
        // ------------------------------------------------------------------
        // Load count = 20, enable = 1
        apb_write(REG_WDT_CONTROL, {16'd20, 15'b0, 1'b1}, err);
        repeat (10) @(posedge pclk);
        apb_write(REG_WDT_REFRESH, 32'h0000_00A5, err); // Kick watchdog
        repeat (10) @(posedge pclk);
        apb_read(REG_STATUS, rdata, err);
        check_cond("S12: Watchdog refresh prevents timeout", (rdata[6] === 1'b0) && (irq_out === 1'b0));

        // Now let it expire without refresh (20-cycle window checks strictly one reload period)
        wdt_pulses = 0;
        for (int i = 0; i < 20; i++) begin
            @(posedge pclk); #1;
            if (wdt_reset_out) wdt_pulses++;
        end
        apb_read(REG_STATUS, rdata, err);
        check_cond("S13: Watchdog timeout sets STATUS[6], irq_out, and wdt_reset_out pulse",
            (rdata[6] === 1'b1) && (irq_out === 1'b1) && (wdt_pulses == 1));
        // Disable watchdog & clear interrupt
        apb_write(REG_WDT_CONTROL, {16'd20, 15'b0, 1'b0}, err);
        apb_write(REG_WDT_REFRESH, 32'h0000_00A5, err);
        apb_write(REG_INT_STATUS, 32'h0000_0040, err);

        // ------------------------------------------------------------------
        // Scenario 16: PWM duty-cycle operation (50% = 128/256)
        // ------------------------------------------------------------------
        apb_write(REG_PWM_DUTY, 32'd128, err);
        apb_write(REG_PWM_CONTROL, 32'h0000_0001, err); // prescaler=0, en=1
        pwm_highs = 0;
        for (int i = 0; i < 256; i++) begin
            @(posedge pclk); #1;
            if (pwm_out) pwm_highs++;
        end
        check_cond($sformatf("S16: PWM 50%% duty cycle gives ~128/256 high cycles (got %0d)", pwm_highs),
            (pwm_highs >= 126) && (pwm_highs <= 130));
        apb_write(REG_PWM_CONTROL, 32'h0000_0000, err);

        // ------------------------------------------------------------------
        // Scenario 17: SPI full-duplex data transfer
        // ------------------------------------------------------------------
        apb_write(REG_SPI_DATA, 32'h0000_00A3, err);    // Master TX byte = 0xA3
        apb_write(REG_SPI_CONTROL, 32'h0000_0101, err); // clk_div=1, en=1
        apb_write(REG_SPI_CONTROL, 32'h0000_0103, err); // clk_div=1, start=1, en=1

        spi_wait = 0;
        rdata = 32'h0;
        while ((rdata[17] !== 1'b1) && (spi_wait < 100)) begin
            apb_read(REG_SPI_CONTROL, rdata, err);
            spi_wait++;
        end
        check_cond("S17: SPI transfer completed (spi_done=1)", rdata[17] === 1'b1);
        check_cond($sformatf("S17: SPI slave received MOSI byte 0xA3 (got 0x%02h)", slave_rx_byte),
            slave_rx_byte === 8'hA3);
        apb_read(REG_SPI_DATA, rdata, err);
        check_cond($sformatf("S17: SPI master received MISO byte 0x5C (got 0x%02h)", rdata[15:8]),
            rdata[15:8] === 8'h5C);

        $display("=============================================");
        $display("tb_automotive_soc SUMMARY: PASS=%0d FAIL=%0d", pass_count, fail_count);
        $display("=============================================");
        if (fail_count != 0) $fatal(1, "tb_automotive_soc FAILED");
        $finish;
    end

endmodule
