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

    parser_core DUT (
        .clk(clk),
        .reset_n(reset_n),
        .tdata(tdata),
        .tvalid(tvalid),
        .tready(tready),
        .full_ready(full_ready),
        .trade_trigger(trade_trigger),
        .parsed_data(parsed_data)
    );
    always begin
        #5 clk = ~clk;
    end

    initial begin
       clk = 0;
       reset_n = 0; 
       tdata = '0;
       tvalid = 0;

       #20 reset_n = 1;
       #20;

        // Feed properly packed 36-byte ITCH Add Order over 5 clock cycles
        tvalid = 1;
        tdata = 64'h4100_0100_0200_0012; // Word 0: 'A', locate, tracking, time(top)
        #10;
        tdata = 64'h3456_7800_0000_0000; // Word 1: time(bot), order_ref(top)
        #10;
        tdata = 64'h0001_0042_0000_0100; // Word 2: order_ref(bot), B/S, shares(top)
        #10;
        tdata = 64'h4141_504C_2020_2020; // Word 3: AAPL padded (stock_ticker)
        #10;
        tdata = 64'h0015_5CC0_0000_0000; // Word 4: Price (1400000), plus 4 bytes padding
        #10;

        tvalid = 0;
        tdata = '0;

        #50;
        $display("Simulation complete. trade_trigger was: %b", trade_trigger);
        $stop;
    end

endmodule