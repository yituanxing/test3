`timescale 1ns/1ps
module tb_soc_reset;
 reg clk50=0,reset_n=0;
 always #10 clk50=~clk50;
 wire [31:0] araddr;
 wire arvalid,rready;
 wire [0:0] arid;
 wire [7:0] arlen;
 wire [2:0] arsize,arprot;
 wire [1:0] arburst;
 wire arlock;
 wire [3:0] arcache;
 wire [3:0] arqos;
 wire [2:0] data_p,data_n;
 wire clk_p,clk_n,out_en;
 reg arready=0,rvalid=0,rlast=0;
 reg [63:0] rdata=0;
 k7_hdmi dut(
 .aclk(clk50),.aresetn(reset_n),
 .m_axi_araddr(araddr),.m_axi_arid(arid),.m_axi_arlen(arlen),
 .m_axi_arsize(arsize),.m_axi_arburst(arburst),.m_axi_arlock(arlock),
 .m_axi_arcache(arcache),.m_axi_arprot(arprot),.m_axi_arqos(arqos),
 .m_axi_arvalid(arvalid),.m_axi_arready(arready),
 .m_axi_rdata(rdata),.m_axi_rid(1'b0),.m_axi_rresp(2'b00),
 .m_axi_rlast(rlast),.m_axi_rvalid(rvalid),.m_axi_rready(rready),
 .hdmi_data_p(data_p),.hdmi_data_n(data_n),.hdmi_clk_p(clk_p),
 .hdmi_clk_n(clk_n),.hdmi_out_en(out_en));
 localparam [31:0] BASE=32'hbfe00000;
 integer cycles=0,bursts=0,beat=0;
 reg pending=0;
 reg [31:0] hold_addr=BASE;
 function [15:0] color(input integer idx);
 begin
 case((idx%1280)/320)
   0:color=16'hf800;
   1:color=16'h07e0;
   2:color=16'h001f;
   default:color=16'hffff;
 endcase
 end
 endfunction
 function [63:0] memword(input [31:0] a);
 integer idx;
 begin
 idx=(a-BASE)/2;
 memword={color(idx+3),color(idx+2),color(idx+1),color(idx)};
 end
 endfunction
 always @* begin
 arready=reset_n && !pending && cycles%7!=0;
 rvalid=reset_n && pending && cycles%13!=0;
 rlast=pending && beat==31;
 rdata=memword(hold_addr+beat*8);
 end
 always @(posedge clk50) begin
   if(!reset_n) begin pending<=0;beat<=0;cycles<=0;bursts<=0;hold_addr<=BASE;end
   else begin
     cycles<=cycles+1;
     if(arvalid && arready) begin
       if(pending) $fatal(1,"AXI overlap");
       if(araddr!=BASE+((bursts%7200)*256)) $fatal(1,"burst address %h burst %0d",araddr,bursts);
       if(arlen!=31 || arsize!=3 || arburst!=1) $fatal(1,"AXI burst config mismatch");
       if(araddr[11:0]>12'hf00) $fatal(1,"crossed AXI 4KB");
       pending<=1;beat<=0;hold_addr<=araddr;bursts<=bursts+1;
     end
     if(rvalid && rready) begin
       if(rlast) begin pending<=0;beat<=0;end else beat<=beat+1;
     end
   end
 end
 integer frames=0,pixels=0;
 reg in_frame=0;
 reg [23:0] exp_rgb;
 reg [15:0] pix;
 always @(posedge dut.pclk) begin
  if(dut.pixel_reset) begin in_frame<=0;pixels<=0;end
  else begin
    if(dut.scan.x==0 && dut.scan.y==0) begin
      in_frame<=(!dut.empty && dut.head[64] && !dut.rd_busy);
      pixels<=0;
    end
    if(dut.de && (in_frame || (dut.scan.x==0 && dut.scan.y==0 && !dut.empty && dut.head[64] && !dut.rd_busy))) begin
      pix=color(dut.scan.x);
      exp_rgb={{pix[15:11],pix[15:13]},{pix[10:5],pix[10:9]},{pix[4:0],pix[4:2]}};
      if({dut.red,dut.green,dut.blue}!==exp_rgb) $fatal(1,"pixel mismatch x=%0d y=%0d got=%h want=%h",dut.scan.x,dut.scan.y,{dut.red,dut.green,dut.blue},exp_rgb);
      pixels<=pixels+1;
      if(dut.scan.x==1279 && dut.scan.y==719) begin
        if(pixels+1!=921600) $fatal(1,"wrong frame pixel count=%0d",pixels+1);
        if(!out_en) $fatal(1,"HDMI output unexpectedly disabled");
        frames<=frames+1;
        $display("PASS HDMI TOP full frame %0d pixels=%0d bursts=%0d",frames+1,pixels+1,bursts);
        if(frames==1) begin
          $display("PASS HDMI SoC top lost-lock recovery with two 720p frames, behavioral XPM/FIFO and PHY stubs");
          $finish;
        end
      end
    end
  end
 end
 initial begin
   #300;reset_n=1;
   wait(frames==1);
   wait(pending && beat==12);
   force dut.locked=1'b0;
   #600;
   if(out_en!==0) $fatal(1,"HDMI enable held during clock loss");
   release dut.locked;
   $display("PASS forced HDMI clock loss mid AXI burst; awaiting recovered complete frame");
 end
 initial begin #90000000;$fatal(1,"TIMEOUT: full frames or post-reset recovery did not finish");end
endmodule
