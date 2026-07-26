`timescale 1ns / 1ps
`include "itch_types.sv"
module parser_core (
    input logic clk,
    input logic reset_n,

    input logic [63:0] tdata;
    input logic tvalid;
    
    output logic tready;
    output logic full_ready;
    output logic trade_trigger;
    output itch_add_order parsed_data;
);

logic [319:0] shifter;
logic [2:0] counter;



endmodule

