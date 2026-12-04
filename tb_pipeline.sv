`timescale 1ns/1ps
module tb_pipeline;
 localparam N=230400, DEPTH=2048, F=1650*750;
 reg aclk=0,pclk=0,reset=1;
 always #10 aclk=~aclk;
 always #6.736 pclk=~pclk;
 integer wr=0,rd=0,atick=0,ptick=0,bursts=0,beat=0;
 reg [64:0] mem[0:DEPTH-1];
 wire full=(wr-rd>=DEPTH), prog=(wr-rd>=1024), empty=(wr==rd);
 wire [64:0] head=mem[rd%DEPTH];
 wire [64:0] din;
 wire push,pop,arvalid,rready,de,hs,vs;
 wire [31:0] addr;
 wire [7:0] r,g,b;
 reg pending=0,arready=0,rvalid=0,rlast=0;
 reg [63:0] rdata=0;reg [31:0] req=0;
 integer x=0,y=720,frame=-1,pixels=0,good=0,late_good=0;
 function automatic [15:0] pixel(input integer index);
  pixel=16'h8000 | ((index*37)&16'h7fff);
 endfunction
 function automatic [23:0] rgb(input [15:0] p);
  rgb={p[15:11],p[15:13],p[10:5],p[10:9],p[4:0],p[4:2]};
 endfunction
 function automatic [63:0] word_at(input integer offset);
  word_at={pixel(offset+3),pixel(offset+2),pixel(offset+1),pixel(offset)};
 endfunction
 k7_fb_reader reader(aclk,reset,full,prog,1'b0,push,din,addr,arvalid,arready,rdata,rvalid,rready,2'b00,rlast);
 k7_scanout scan(pclk,reset,head,empty,pop,r,g,b,de,hs,vs);
 always @(negedge aclk) if(!reset) begin
  arready=!pending && atick%7!=0;
  if(!rvalid && pending && atick%5!=0 && !(ptick>=30*1650+2*F+10000 && ptick<30*1650+2*F+50000)) begin
   rvalid=1; rdata=word_at((req-32'hbfe00000)/2+beat*4); rlast=(beat==31);
  end
 end
 always @(posedge aclk) begin
  if(reset) begin wr<=0;atick=0;bursts=0;beat=0;pending=0;req=0;rvalid<=0;end
  else begin
   atick=atick+1;
   if(arvalid&&arready) begin
    if(pending||addr!==32'hbfe00000+(bursts%7200)*256) $fatal(1,"address mismatch %h",addr);
    req=addr;pending=1;beat=0;bursts=bursts+1;
   end
   if(push) begin
    if(full||!pending||!rvalid||!rready) $fatal(1,"FIFO push violation");
    if(din[64]!==((wr%N)==0)||din[63:0]!==word_at((wr%N)*4)) $fatal(1,"reader stream mismatch %d",wr);
    mem[wr%DEPTH]<=din;wr<=wr+1;
   end
   if(rvalid&&rready) begin
    if(!push||!pending) $fatal(1,"response lost");
    if(rlast) pending=0;
    beat=beat+1;rvalid<=0;
   end
  end
 end
 always @(posedge pclk) begin
  if(reset) begin rd<=0;ptick=0;x=0;y=720;frame=-1;pixels=0;good=0;late_good=0;end
  else begin
   if(pop) begin if(empty) $fatal(1,"empty pop");rd<=rd+1;end
   if(de!==(x<1280&&y<720)||hs!==(x>=1390&&x<1430)||vs!==(y>=725&&y<730)) $fatal(1,"timing");
   if(x==0&&y==0) begin frame=frame+1;pixels=0;end
   if(de&&{r,g,b}!==24'b0) begin
    if({r,g,b}!==rgb(pixel(y*1280+x))) $fatal(1,"pixel mismatch frame=%d x=%d y=%d",frame,x,y);
    pixels=pixels+1;
   end
   if(!de&&{r,g,b}!==24'b0) $fatal(1,"blanking");
   if(x==1279&&y==719) begin
    $display("pipeline frame=%d pixels=%d",frame,pixels);
    if(pixels==1280*720)begin good=good+1;if(frame>2)late_good=late_good+1;end
    if(frame==2&&pixels==1280*720) $fatal(1,"forced stall failed to induce underflow");
   end
   if(x==1649)begin x=0;if(y==749)y=0;else y=y+1;end else x=x+1;
   ptick=ptick+1;
  end
 end
 initial begin
  #101;reset=0;
  repeat(30*1650+6*F) @(negedge pclk);
  if(good<4||late_good<2) $fatal(1,"pipeline recovery good=%d late=%d",good,late_good);
  $display("PASS tb_pipeline good=%d late_good=%d bursts=%d",good,late_good,bursts);$finish;
 end
endmodule
