`timescale 1ns/1ps
// Exact top-level logic from K7BaseC HDMI v1.2 soc_addon/rtl/k7_hdmi.v.
// k7_fb_reader and k7_scanout are compiled from separately verified rtl.v.
module k7_hdmi #(
    parameter TEST_PATTERN = 0
)(
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK", X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aclk, ASSOCIATED_BUSIF M_AXI, ASSOCIATED_RESET aresetn, FREQ_HZ 50000000" *)
    input wire aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 aresetn RST", X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aresetn, POLARITY ACTIVE_LOW" *)
    input wire aresetn,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARADDR", X_INTERFACE_PARAMETER = "XIL_INTERFACENAME M_AXI, PROTOCOL AXI4, DATA_WIDTH 64, ADDR_WIDTH 32, ID_WIDTH 1, READ_WRITE_MODE READ_ONLY, HAS_BURST 1, NUM_READ_OUTSTANDING 1, MAX_BURST_LENGTH 32, SUPPORTS_NARROW_BURST 0, FREQ_HZ 50000000" *)
    output wire [31:0] m_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARID" *) output wire [0:0] m_axi_arid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARLEN" *) output wire [7:0] m_axi_arlen,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARSIZE" *) output wire [2:0] m_axi_arsize,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARBURST" *) output wire [1:0] m_axi_arburst,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARLOCK" *) output wire m_axi_arlock,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARCACHE" *) output wire [3:0] m_axi_arcache,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARPROT" *) output wire [2:0] m_axi_arprot,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARQOS" *) output wire [3:0] m_axi_arqos,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARVALID" *) output wire m_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARREADY" *) input wire m_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RDATA" *) input wire [63:0] m_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RID" *) input wire [0:0] m_axi_rid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RRESP" *) input wire [1:0] m_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RLAST" *) input wire m_axi_rlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RVALID" *) input wire m_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RREADY" *) output wire m_axi_rready,
    output wire [2:0] hdmi_data_p, hdmi_data_n,
    output wire hdmi_clk_p, hdmi_clk_n,
    output wire hdmi_out_en
);
    wire pclk, sclk, locked;
    k7_video_clock clocks(.clk50(aclk), .reset(~aresetn), .pclk(pclk), .sclk(sclk), .locked(locked));
    wire pixel_domain_ready = locked && aresetn;
    (* ASYNC_REG="TRUE" *) reg [3:0] prst = 4'hf;
    always @(posedge pclk or negedge pixel_domain_ready) begin
        if (!pixel_domain_ready) prst <= 4'hf;
        else prst <= {prst[2:0],1'b0};
    end
    wire pixel_reset = prst[3];
    (* ASYNC_REG="TRUE" *) reg [2:0] lock_axi = 0;
    always @(posedge aclk or negedge aresetn) begin
        if (!aresetn) lock_axi <= 0;
        else lock_axi <= {lock_axi[1:0], locked};
    end
    wire fifo_reset = !aresetn || !lock_axi[2];
    assign hdmi_out_en = locked && aresetn;
    wire [64:0] head;
    wire empty, full, prog_full, wr_busy, rd_busy;
    wire fifo_pop, fifo_push;
    wire [64:0] fifo_din;
    k7_fb_reader #(.TEST_PATTERN(TEST_PATTERN)) reader(
        .clk(aclk), .reset(!aresetn), .fifo_full(full), .fifo_prog_full(prog_full), .fifo_busy(wr_busy || fifo_reset),
        .fifo_push(fifo_push), .fifo_din(fifo_din), .araddr(m_axi_araddr), .arvalid(m_axi_arvalid),
        .arready(m_axi_arready), .rdata(m_axi_rdata), .rvalid(m_axi_rvalid), .rready(m_axi_rready),
        .rresp(m_axi_rresp), .rlast(m_axi_rlast));
    assign m_axi_arid=0; assign m_axi_arlen=8'd31; assign m_axi_arsize=3'd3;
    assign m_axi_arburst=2'b01; assign m_axi_arlock=0; assign m_axi_arcache=4'b0011;
    assign m_axi_arprot=0; assign m_axi_arqos=0;
    xpm_fifo_async #(.FIFO_MEMORY_TYPE("block"), .FIFO_WRITE_DEPTH(2048),
        .WRITE_DATA_WIDTH(65), .READ_DATA_WIDTH(65), .READ_MODE("fwft"),
        .FIFO_READ_LATENCY(0), .CDC_SYNC_STAGES(2), .PROG_FULL_THRESH(1024),
        .PROG_EMPTY_THRESH(16), .WR_DATA_COUNT_WIDTH(12), .RD_DATA_COUNT_WIDTH(12),
        .USE_ADV_FEATURES("0002"), .DOUT_RESET_VALUE("0"), .ECC_MODE("no_ecc"),
        .RELATED_CLOCKS(0)) fifo(
        .rst(fifo_reset), .wr_clk(aclk), .rd_clk(pclk), .din(fifo_din),
        .wr_en(fifo_push), .rd_en(fifo_pop), .dout(head), .empty(empty), .full(full),
        .prog_full(prog_full), .wr_rst_busy(wr_busy), .rd_rst_busy(rd_busy),
        .sleep(1'b0), .injectsbiterr(1'b0), .injectdbiterr(1'b0));
    wire [7:0] red, green, blue;
    wire de, hs, vs;
    k7_scanout #(.TEST_PATTERN(TEST_PATTERN)) scan(.clk(pclk), .reset(pixel_reset),
        .head(head), .empty(empty || rd_busy), .pop(fifo_pop), .r(red), .g(green), .b(blue), .de(de), .hs(hs), .vs(vs));
    k7_vendor_dvi hdmi_phy (
        .tmds_clk_p(hdmi_clk_p),
        .tmds_clk_n(hdmi_clk_n),
        .tmds_data_p(hdmi_data_p),
        .tmds_data_n(hdmi_data_n),
        .reset(pixel_reset),
        .data_rbg({red,blue,green}),
        .active_video(de),
        .hsync(hs),
        .vsync(vs),
        .pixel_clk(pclk),
        .serial_clk(sclk)
    );
endmodule
