module bram (
    input logic clk,
    input logic wena,
    input logic [15:0] address,
    input logic [31:0]din,

    output logic [31:0] dout
);

logic [31:0] bram_array [0: 65535];

always_ff@(posedge clk) begin
    if(wena) bram_array [address] <= din;
    dout <= bram_array [address];
end


endmodule