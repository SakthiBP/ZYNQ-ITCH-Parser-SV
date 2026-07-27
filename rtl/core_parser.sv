`timescale 1ns / 1ps
`include "itch_types.sv"
module parser_core (
    input logic clk,
    input logic reset_n,

    input logic [63:0] tdata,
    input logic tvalid,
    
    output logic tready,
    output logic full_ready,
    output logic trade_trigger,
    output itch_add_order_t parsed_data
);

assign tready = 1'b1;
logic [319:0] shifter;
logic [2:0] counter;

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

assign trade_trigger = full_ready & (parsed_data.stock_ticker == 64'h4141504C20202020) &(parsed_data.price < 32'd1500000);

endmodule
