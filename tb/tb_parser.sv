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
    
    logic [63:0] m_axis_tdata;
    logic m_axis_tvalid;
    logic m_axis_tready;
    logic m_axis_tlast;

    logic bram_portb_clk;
    logic [15:0] bram_portb_addr;
    logic [31:0] bram_portb_din;
    logic [31:0] bram_portb_dout;
    logic bram_portb_en;
    logic bram_portb_we;

    localparam int NUM_CASES = 50;
    logic [63:0] in_mem [0:NUM_CASES*5 -1];
    logic exp_mem [0: NUM_CASES -1];
    int pass_count = 1'b0;
    int fail_count = 1'b0;
    int fails_prev = 1'b0;
    logic [63:0] saved_data;

    parser_core DUT (
        .clk(clk),
        .reset_n(reset_n),
        .s_axis_tdata(tdata),
        .s_axis_tvalid(tvalid),
        .s_axis_tready(tready),
        .full_ready(full_ready),
        .trade_trigger(trade_trigger),
        .parsed_data(parsed_data),
        .m_axis_tready(m_axis_tready),
        .m_axis_tdata(m_axis_tdata),
        .m_axis_tvalid(m_axis_tvalid),
        .m_axis_tlast(m_axis_tlast),
        .bram_portb_clk(bram_portb_clk),
        .bram_portb_en(bram_portb_en),
        .bram_portb_we(bram_portb_we),
        .bram_portb_addr(bram_portb_addr),
        .bram_portb_din(bram_portb_din),
        .bram_portb_dout(bram_portb_dout)
    );
    always begin
        #5 clk = ~clk;
    end
    always begin
        #7 bram_portb_clk = ~bram_portb_clk;
    end

    initial begin
        clk = 0;
        reset_n = 0; 
        tdata = '0;
        tvalid = 0;
        m_axis_tready = 1;
        bram_portb_clk = 0;
        bram_portb_en = 0;
        bram_portb_we = 0;
        bram_portb_addr = '0;
        bram_portb_din = '0;

        #20 reset_n = 1;
        #10;

        $readmemh("input_vectors.hex", in_mem);
        $readmemh("expected_vectors.hex", exp_mem);

        // Step 1: Simulate ARM CPU writing target price into BRAM Port B
        // Target price = $150.00 (1500000 = 0x0016E360) for Stock Locate 1
        @(posedge bram_portb_clk);
        bram_portb_en <= 1;
        bram_portb_we <= 1;
        bram_portb_addr <= 16'd1;
        bram_portb_din <= 32'h0016_E360; 
        @(posedge bram_portb_clk);
        bram_portb_en <= 0;
        bram_portb_we <= 0;
        $display("Initialized BRAM = Target Price $150.00 (1500000)");

        #20;

        for (int i = 0; i < NUM_CASES; i++) begin
            for(int j = 0; j < 5; j++) begin
                @(posedge clk);
                tvalid <= 1;
                tdata <= in_mem[i*5 + j];
            end
            wait(full_ready == 1'b1); #1;
            if({trade_trigger, m_axis_tvalid, m_axis_tlast} === {3{exp_mem[i]}}) begin
                pass_count++;
            end else begin
                fail_count++;
                $display("FAIL case %0d: exp=%b actual=%b%b%b", i, exp_mem[i], trade_trigger, m_axis_tvalid, m_axis_tlast);
            end
            tvalid = 0;
            tdata = '0;
            @(posedge clk);
        end
        $display("SUMMARY: %0d passed, %0d failed", pass_count, fail_count);
        

        fails_prev = fail_count;

        #20;
       
        m_axis_tready = 1'b0;
        for (int i = 0; i < 5; i++) begin
             @(posedge clk);
            tvalid <= 1'b1;
            tdata <= in_mem[i];
        end
        wait(full_ready == 1'b1);
        #1;
        tvalid = 0;
        tdata = '0;
        saved_data = m_axis_tdata;
        for(int j = 0; j < 3; j++) begin
            @(posedge clk);
            #1;
            if({m_axis_tvalid, m_axis_tlast} === 2'b11 && m_axis_tdata == saved_data && tready === 1'b0) begin
                pass_count++;
            end else begin
                fail_count++;
                $display("Backpressure Test FAIL");
            end
        end
        m_axis_tready = 1'b1;
        @(posedge clk); 
        #1;
        if(full_ready === 1'b0 && m_axis_tvalid === 1'b0 && fail_count == fails_prev) begin
            $display("Backpressure Test PASS");
        end else $display("Backpress Test FAIL");

        #10;

        for (int i = 0; i < 5; i++) begin
            @(posedge clk);
                tvalid <= 1;
                tdata <= in_mem[i];
                if (i == 2) begin
                    @(posedge clk);
                    tvalid <= 0;
                    repeat (2) @(posedge clk);
            end
        end
        wait(full_ready == 1'b1);
        #1;
        tvalid = 0;
        tdata = '0;
        if({trade_trigger, m_axis_tvalid, m_axis_tlast} === 3'b111) begin
            $display("Packet Drop Test PASS");
        end else $display("Packet Drop Test FAIL");


        #50;
        $stop;
    end

    property AXI_hold;
        @(posedge clk) disable iff (!reset_n)
        m_axis_tvalid && !m_axis_tready |=> (m_axis_tvalid && $stable(m_axis_tdata));
    endproperty

    assert property(AXI_hold) else $error("AXI Hold Test FAIL");

    property tlast;
        @(posedge clk) disable iff(!reset_n)
        m_axis_tvalid |-> m_axis_tlast === m_axis_tvalid;
    endproperty

    assert property (tlast) else $error("tlast == tvalid Test FAIL");

endmodule