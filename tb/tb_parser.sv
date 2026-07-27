`timescale 1ns / 1ps
`include "itch_types.sv"

module tb_parser;

    logic clk;
    logic reset_n;
    logic [63:0] tdata;
    logic tvalid;

    logic tready;
    logic full_ready;
    logic trade_trigger;
    itch_add_order parsed_data;

    core_parser DUT (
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


endmodule