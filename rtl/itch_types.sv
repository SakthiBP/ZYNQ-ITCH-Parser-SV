`ifndef ITCH_TYPES_SV
`define ITCH_TYPES_SV

// ITCH 5.0 Add Order Message (Type 'A') - 36 Bytes (288 bits) Total
typedef struct packed {
    logic [7:0]   msg_type;       // 1 Byte  (Value should be 0x41 for 'A')
    logic [15:0]  stock_locate;   // 2 Bytes
    logic [15:0]  tracking_num;   // 2 Bytes
    logic [47:0]  timestamp;      // 6 Bytes
    logic [63:0]  order_ref;      // 8 Bytes
    logic [7:0]   buy_sell_ind;   // 1 Byte  ('B' or 'S')
    logic [31:0]  shares;         // 4 Bytes
    logic [63:0]  stock_ticker;   // 8 Bytes (ASCII String)
    logic [31:0]  price;          // 4 Bytes
} itch_add_order_t;

`endif
