`timescale 1ns / 1ps

module parser_wrapper (
    input  wire        clk,
    input  wire        reset_n,

    input  wire [63:0] s_axis_tdata,
    input  wire        s_axis_tvalid,
    output wire        s_axis_tready,

    output wire [63:0] m_axis_tdata,
    output wire        m_axis_tvalid,
    input  wire        m_axis_tready,
    output wire        m_axis_tlast,

    input  wire        bram_portb_clk,
    input  wire        bram_portb_en,
    input  wire        bram_portb_we,
    input  wire [15:0] bram_portb_addr,
    input  wire [31:0] bram_portb_din,
    output wire [31:0] bram_portb_dout
);

    parser_core core (
        .clk             (clk),
        .reset_n         (reset_n),
        .s_axis_tdata    (s_axis_tdata),
        .s_axis_tvalid   (s_axis_tvalid),
        .s_axis_tready   (s_axis_tready),
        .full_ready      (),
        .trade_trigger   (),
        .parsed_data     (),
        .m_axis_tdata    (m_axis_tdata),
        .m_axis_tvalid   (m_axis_tvalid),
        .m_axis_tready   (m_axis_tready),
        .m_axis_tlast    (m_axis_tlast),
        .bram_portb_clk  (bram_portb_clk),
        .bram_portb_en   (bram_portb_en),
        .bram_portb_we   (bram_portb_we),
        .bram_portb_addr (bram_portb_addr),
        .bram_portb_din  (bram_portb_din),
        .bram_portb_dout (bram_portb_dout)
    );

endmodule