`timescale 1ns / 1ps
`include "../rtl/itch_types.sv"

module tb_parser;

    logic clk;
    logic reset_n;
    logic [63:0] tdata;
    logic tvalid;

    logic tready;
    logic full_ready;
    logic trade_trigger;
    itch_add_order_t parsed_data;
    
    logic [63:0] m_axis_tdata;
    logic m_axis_tvalid;
    logic m_axis_tready;

    logic [15:0] bram_portb_addr;
    logic [31:0] bram_portb_din;
    logic [31:0] bram_portb_dout;
    logic bram_portb_en;
    logic bram_portb_we;

    parser_core DUT (
        .clk(clk),
        .reset_n(reset_n),
        .s_axis_tdata(tdata),
        .s_axis_tvalid(tvalid),
        .s_axis_tready(tready),
        .full_ready(full_ready),
        .trade_trigger(trade_trigger),
        .parsed_data(parsed_data),
        .m_axis_tready(1'b1), // Always ready to receive in sim
        .m_axis_tdata(m_axis_tdata),
        .m_axis_tvalid(m_axis_tvalid),
        .bram_portb_clk(clk),
        .bram_portb_en(bram_portb_en),
        .bram_portb_we(bram_portb_we),
        .bram_portb_addr(bram_portb_addr),
        .bram_portb_din(bram_portb_din),
        .bram_portb_dout(bram_portb_dout)
    );
    always begin
        #5 clk = ~clk;
    end

    initial begin
        clk = 0;
        reset_n = 0; 
        tdata = '0;
        tvalid = 0;
        bram_portb_en = 0;
        bram_portb_we = 0;
        bram_portb_addr = '0;
        bram_portb_din = '0;

        #20 reset_n = 1;
        #10;

        // Step 1: Simulate ARM CPU writing target price into BRAM Port B
        // Target price = $150.00 (1500000 = 0x0016E360) for Stock Locate 1
        @(posedge clk);
        bram_portb_en = 1;
        bram_portb_we = 1;
        bram_portb_addr = 16'd1;
        bram_portb_din = 32'h0016_E360; 
        @(posedge clk);
        bram_portb_en = 0;
        bram_portb_we = 0;
        $display("[TESTBENCH] Initialized BRAM[Stock 1] = Target Price $150.00 (1500000)");

        #20;

        // Step 2: Feed properly packed 36-byte ITCH Add Order (Price = $140.00, Stock ID = 1)
        $display("[TESTBENCH] Streaming 36-byte ITCH Add Order (Stock 1, Price = $140.00)...");
        @(posedge clk);
        tvalid = 1;
        tdata = 64'h4100_0100_0200_0012; // Word 0: 'A', locate=1, tracking=2, time(top)
        @(posedge clk);
        tdata = 64'h3456_7800_0000_0000; // Word 1: time(bot), order_ref(top)
        @(posedge clk);
        tdata = 64'h0001_0042_0000_0100; // Word 2: order_ref(bot), B/S='B', shares=256
        @(posedge clk);
        tdata = 64'h4141_504C_2020_2020; // Word 3: AAPL padded (stock_ticker)
        @(posedge clk);
        tdata = 64'h0015_5CC0_0000_0000; // Word 4: Price = $140.00 (1400000 = 0x00155CC0)

        // Wait for parser to reach DONE state
        wait(full_ready == 1'b1);
        #1;
        tvalid = 0;
        tdata = '0;

        $display("--------------------------------------------------");
        $display("[TEST 1 RESULTS: Price $140 <= Target $150]");
        $display("  State: full_ready = %b", full_ready);
        $display("  Parsed Stock ID: %d", parsed_data.stock_locate);
        $display("  Parsed Stock Ticker: %s", string'(parsed_data.stock_ticker));
        $display("  Parsed Order Price: %d ($%0.2f)", parsed_data.price, real'(parsed_data.price) / 10000.0);
        $display("  Trade Trigger: %b (Expected: 1)", trade_trigger);
        $display("  AXI-Stream Out Valid: %b", m_axis_tvalid);
        $display("  AXI-Stream Out Data:  0x%016h", m_axis_tdata);
        $display("--------------------------------------------------");

        if (trade_trigger == 1'b1 && m_axis_tvalid == 1'b1 && full_ready == 1'b1) begin
            $display(">>> TEST 1 PASSED: Hardware triggered trade as expected! <<<");
        end else begin
            $display(">>> TEST 1 FAILED: Trade did not trigger! <<<");
        end

        #30;

        // Step 4: Test Case 2: Price above target (Price = $160.00 > Target $150.00)
        $display("\n[TESTBENCH] Streaming Order with Price = $160.00 > Target $150.00 (Should NOT Trigger)...");
        @(posedge clk);
        tvalid = 1;
        tdata = 64'h4100_0100_0200_0012; // Word 0: 'A', locate=1
        @(posedge clk);
        tdata = 64'h3456_7800_0000_0000; // Word 1
        @(posedge clk);
        tdata = 64'h0001_0042_0000_0100; // Word 2
        @(posedge clk);
        tdata = 64'h4141_504C_2020_2020; // Word 3: AAPL
        @(posedge clk);
        tdata = 64'h0018_6A00_0000_0000; // Word 4: Price = $160.00 (1600000 = 0x00186A00)

        // Wait for parser to reach DONE state
        wait(full_ready == 1'b1);
        #1;
        tvalid = 0;
        tdata = '0;

        $display("--------------------------------------------------");
        $display("[TEST 2 RESULTS: Price $160 > Target $150]");
        $display("  State: full_ready = %b", full_ready);
        $display("  Parsed Stock ID: %d", parsed_data.stock_locate);
        $display("  Parsed Stock Ticker: %s", string'(parsed_data.stock_ticker));
        $display("  Parsed Order Price: %d ($%0.2f)", parsed_data.price, real'(parsed_data.price) / 10000.0);
        $display("  Trade Trigger: %b (Expected: 0)", trade_trigger);
        $display("  AXI-Stream Out Valid: %b", m_axis_tvalid);
        $display("--------------------------------------------------");

        if (trade_trigger == 1'b0 && full_ready == 1'b1) begin
            $display(">>> TEST 2 PASSED: Trade correctly filtered out (no false trigger)! <<<");
        end else begin
            $display(">>> TEST 2 FAILED: Unexpected trade trigger! <<<");
        end

        #50;
        $stop;
    end

endmodule