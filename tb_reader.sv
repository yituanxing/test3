`timescale 1ns/1ps
module tb_reader;
 reg clk=0,reset=1; always #5 clk=~clk;
 reg full=0,prog=0,busy=0,arready=0,rvalid=0,rlast=0;
 reg [63:0] rdata=0; reg [1:0] rresp=0;
 wire push,arvalid,rready; wire [64:0] din; wire [31:0] addr;
 k7_fb_reader dut(clk,reset,full,prog,busy,push,din,addr,arvalid,arready,rdata,rvalid,rready,rresp,rlast);
 localparam N=230400; integer bursts=0,beats=0,inburst=0,tick=0;
 reg pending=0,held_ar=0; reg [31:0] oldaddr;
 always @(negedge clk) begin
  if(!reset) begin
   full=(tick%17==0);prog=(tick%19==0);busy=(tick%113==0);
   arready=(tick%7!=0)&&!pending;
   if(!rvalid && pending && tick%5!=0) begin
    rvalid=1;rdata=64'h0123456700000000+beats;rlast=(inburst==31);rresp=(beats%997==0)?2'b10:0;
   end
  end
 end
 always @(posedge clk) if(!reset) begin
  tick=tick+1;
  if(held_ar && (!arvalid || addr!==oldaddr)) $fatal(1,"AR changed while stalled");
  held_ar=arvalid&&!arready;oldaddr=addr;
  if(arvalid&&arready) begin
   if(pending || addr!==32'hbfe00000+(bursts%7200)*256 || addr[11:0]>3840) $fatal(1,"bad AR %h",addr);
   pending=1;bursts=bursts+1;inburst=0;
  end
  if(push!==(rvalid&&rready) || (rready&&(full||busy))) $fatal(1,"FIFO handshake");
  if(rvalid&&rready) begin
   if(!pending || din[64]!==((beats%N)==0) || din[63:0]!==(rresp==0?rdata:64'b0)) $fatal(1,"FIFO data/marker %d",beats);
   if(rlast!==(inburst==31)) $fatal(1,"RLAST mismatch");
   beats=beats+1;inburst=inburst+1;
   if(rlast) pending=0;
   rvalid<=0;
  end
  if(beats==2*N) begin
   if(bursts!=14400) $fatal(1,"burst count");
   $display("PASS tb_reader bursts=%0d beats=%0d",bursts,beats); $finish;
  end
  if(tick>2000000) $fatal(1,"timeout");
 end
 initial begin repeat(4) @(negedge clk);#1;reset=0; end
endmodule
