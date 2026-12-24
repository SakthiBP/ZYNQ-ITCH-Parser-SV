`timescale 1ns / 1ps
`include "itch_types.sv"

module parser_core (
    input logic clk,
    input logic reset_n,

    input logic [63:0] s_axis_tdata,
    input logic s_axis_tvalid,
    output logic s_axis_tready,
    
    output logic full_ready,
    output logic trade_trigger,
    output itch_add_order_t parsed_data,
    
    output logic [63:0] m_axis_tdata,
    output logic m_axis_tvalid,
    input logic m_axis_tready,
    output logic m_axis_tlast,

    input logic bram_portb_clk,
    input logic bram_portb_en,
    input logic bram_portb_we,
    input logic [15:0] bram_portb_addr,
    input logic [31:0] bram_portb_din,
    output logic [31:0] bram_portb_dout
);

typedef enum {IDLE, READ, DONE} my_state;
my_state current_state, next_state;

assign s_axis_tready = (current_state != DONE);
logic [319:0] shifter;
logic [2:0] counter;
logic [15:0] stock_id;

always_ff@(posedge clk) begin
    if(~reset_n) begin
        current_state <= IDLE;
        counter <= 3'b0;
        shifter <= 320'd0;
        stock_id <= 16'b0;
    end
    else begin
         current_state <= next_state;

         case(current_state)
            IDLE: begin
                if((s_axis_tdata[63:56] == 8'h41) & s_axis_tvalid) begin
                    counter <= 3'b1;
                    shifter <= {256'd0, s_axis_tdata};
                    stock_id <= s_axis_tdata[55:40];
                end 
                else counter <= 3'd0;
            end
            READ: if(s_axis_tvalid & counter <= 4) begin
                shifter <= {shifter[255:0], s_axis_tdata};
                counter <= counter + 1'b1;
            end
            DONE: if(m_axis_tready || !trade_trigger) counter <= 3'd0;
         endcase
    end
end

always_comb begin
    next_state = current_state;
    case(current_state)
        IDLE: if((s_axis_tdata[63:56] == 8'h41) & s_axis_tvalid) next_state = READ;
        READ: if(s_axis_tvalid & counter == 3'd4) next_state = DONE;
        DONE: if(m_axis_tready || !trade_trigger) next_state = IDLE;
        default: next_state = IDLE;
    endcase
end

assign full_ready = (current_state == DONE);

assign parsed_data = itch_add_order_t'(shifter[319:32]);

logic [31:0] target_price;

assign trade_trigger = full_ready && (parsed_data.price <= target_price) && (parsed_data.buy_sell_ind == 8'h53);

bram bram_block (
    .clk_a(clk),
    .wena_a(1'b0),            
    .addr_a(stock_id),      
    .din_a(32'd0),      
    .dout_a(target_price),
    
    .bram_portb_clk(bram_portb_clk),
    .bram_portb_en(bram_portb_en),
    .bram_portb_we(bram_portb_we),
    .bram_portb_addr(bram_portb_addr),
    .bram_portb_din(bram_portb_din),
    .bram_portb_dout(bram_portb_dout)
);

assign m_axis_tdata = {16'd0, stock_id, parsed_data.price};

// Send data only when a trade triggers and the DMA is ready to receive
assign m_axis_tvalid = trade_trigger;
assign m_axis_tlast = trade_trigger;

endmodule
