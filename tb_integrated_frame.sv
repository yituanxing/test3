`timescale 1ns/1ps
module tb_integrated;
reg aclk=0,pclk=0,reset=1;
always #10 aclk=~aclk;
always #6.737 pclk=~pclk;
wire [31:0] araddr;
wire arvalid,rready,push,pop;
wire [64:0] din;
wire [7:0] red,green,blue;
wire de,hs,vs;
reg arready=0,rvalid=0,rlast=0;
reg [63:0] rdata=0;
wire empty,prog_full,full;
reg [64:0] fifo[0:2047];
integer wp=0,rp=0;
assign empty=wp==rp;
assign full=(wp-rp)>=2048;
assign prog_full=(wp-rp)>=1024;
wire [64:0] head=empty?65'b0:fifo[rp%2048];
k7_fb_reader reader(
 .clk(aclk),.reset(reset),.fifo_full(full),.fifo_prog_full(prog_full),.fifo_busy(reset),
 .fifo_push(push),.fifo_din(din),.araddr(araddr),.arvalid(arvalid),.arready(arready),
 .rdata(rdata),.rvalid(rvalid),.rready(rready),.rresp(2'b00),.rlast(rlast));
k7_scanout scan(
 .clk(pclk),.reset(reset),.head(head),.empty(empty),.pop(pop),
 .r(red),.g(green),.b(blue),.de(de),.hs(hs),.vs(vs));
always @(posedge aclk or posedge reset)
 if(reset) wp<=0;
 else if(push && !full) begin fifo[wp%2048]<=din;wp<=wp+1;end
 else if(push && full) $fatal(1,"FIFO overflow");
always @(posedge pclk or posedge reset)
 if(reset) rp<=0;
 else if(pop && !empty) rp<=rp+1;
 else if(pop && empty) $fatal(1,"FIFO underflow");
localparam [31:0] BASE=32'hbfe00000;
integer cycles=0,bursts=0,beats=0,beat=0;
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
 arready=(!reset && !pending && cycles%7!=0);
 rvalid=(!reset && pending && cycles%13!=0);
 rlast=pending && beat==31;
 rdata=memword(hold_addr+beat*8);
end
always @(posedge aclk) begin
 if(reset) begin pending<=0;beat<=0;cycles<=0;end
 else begin
  cycles<=cycles+1;
  if(arvalid && arready) begin
   if(pending) $fatal(1,"AXI overlap");
   if(araddr!=BASE+((bursts%7200)*256)) $fatal(1,"burst address mismatch %h #%0d",araddr,bursts);
   if(araddr[11:0]>12'hf00) $fatal(1,"AXI crosses 4KB");
   pending<=1;beat<=0;hold_addr<=araddr;
   bursts<=bursts+1;
  end
  if(rvalid && rready) begin
   beats<=beats+1;
   if(rlast) begin pending<=0;beat<=0;end else beat<=beat+1;
  end
 end
end
reg in_frame=0;
integer pixels=0,frames=0;
reg [15:0] pix;
reg [23:0] actual,expected;
always @(posedge pclk) begin
 if(reset) in_frame<=0;
 else begin
  if(scan.x==0 && scan.y==0) in_frame<=scan.valid;
  if(de && (in_frame || (scan.x==0 && scan.y==0 && scan.valid))) begin
   pix=color(scan.x);
   expected={{pix[15:11],pix[15:13]},{pix[10:5],pix[10:9]},{pix[4:0],pix[4:2]}};
   actual={red,green,blue};
   if(actual !== expected) $fatal(1,"bad pixel x=%0d y=%0d got=%h expected=%h",scan.x,scan.y,actual,expected);
   pixels<=pixels+1;
   if(scan.x==1279 && scan.y==719) begin
    frames<=frames+1;
    $display("PASS full 720p frame #%0d, pixels=%0d, bursts=%0d",frames+1,pixels+1,bursts);
    if(frames+1==2) begin
     if(pixels+1!=1843200) $fatal(1,"pixel count");
     if(bursts<14400) $fatal(1,"short DMA reads");
     $display("PASS two complete frames, exact shipped RTL, 14400+ AXI bursts and 1843200 RGB565 pixels");
     $finish;
    end
   end
  end else if(de && in_frame) $fatal(1,"video underflow x=%0d y=%0d",scan.x,scan.y);
 end
end
initial begin #200;reset=0;#65000000;$fatal(1,"TIMEOUT: no 2 full frames");end
endmodule
