`timescale 1ns / 1ps

module bram (
    input logic clk_a,
    input logic wena_a,
    input logic [15:0] addr_a,
    input logic [31:0] din_a,
    output logic [31:0] dout_a,
    
    input logic bram_portb_clk,
    input logic bram_portb_en,
    input logic bram_portb_we,
    input logic [15:0] bram_portb_addr,
    input logic [31:0] bram_portb_din,
    output logic [31:0] bram_portb_dout
);

logic [31:0] bram_array [0: 65535];

always_ff @(posedge clk_a) begin
    if (wena_a) bram_array[addr_a] <= din_a;
    dout_a <= bram_array[addr_a];
end

always_ff @(posedge bram_portb_clk) begin
    if (bram_portb_en) begin
        if (bram_portb_we) bram_array[bram_portb_addr] <= bram_portb_din;
        bram_portb_dout <= bram_array[bram_portb_addr];
    end
end

endmodule