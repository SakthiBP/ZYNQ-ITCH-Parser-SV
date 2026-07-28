`timescale 1ns / 1ps
`include "itch_types.sv"

module parser_core (
    input logic clk,
    input logic reset_n,

    input logic [63:0] tdata,
    input logic tvalid,
    input logic out_tready,
    
    output logic tready,
    output logic full_ready,
    output logic trade_trigger,
    output itch_add_order_t parsed_data,
    output logic [63:0] out_tdata,
    output logic out_tvalid

);

assign tready = 1'b1;
logic [319:0] shifter;
logic [2:0] counter;
logic [15:0] stock_id;

typedef enum {IDLE, READ, DONE} my_state;
my_state current_state, next_state;

always_ff@(posedge clk) begin
    if(~reset_n) begin
        current_state <= IDLE;
        counter <= 3'b0;
        shifter <= 320'd0;
    end
    else begin
         current_state <= next_state;

         case(current_state)
            IDLE: begin
                if((tdata[63:56] == 8'h41) & tvalid) begin
                    counter <= 3'b1;
                    shifter <= {256'd0, tdata};
                    stock_id <= tdata[55:40];
                end 
                else counter <= 3'd0;
            end
            READ: if(tvalid & counter <= 4) begin
                shifter <= {shifter[255:0], tdata};
                counter <= counter + 1'b1;
            end
            DONE: counter <= 3'd0;
         endcase
    end
end

always_comb begin
    next_state = current_state;
    case(current_state)
        IDLE: if((tdata[63:56] == 8'h41) & tvalid) next_state = READ;
        READ: if(tvalid & counter == 3'd4) next_state = DONE;
        DONE: next_state = IDLE;
        default: next_state = IDLE;
    endcase
end

assign full_ready = (current_state == DONE);

assign parsed_data = itch_add_order_t'(shifter[319:32]);

logic [31:0] target_price;

assign trade_trigger = full_ready & (parsed_data.price <= target_price);

bram bram_block (
    .clk(clk),
    .wena(1'b0),            
    .address(stock_id),      
    .din(32'd0),      
    .dout(target_price) 
);

assign out_tdata = {16'd0, stock_id, parsed_data.price};

assign out_tvalid = trade_trigger;

endmodule
