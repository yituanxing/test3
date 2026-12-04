`timescale 1ns/1ps
module tb_pattern;
 reg clk=0,reset=1; always #5 clk=~clk;
 wire [7:0] r,g,b; wire de,hs,vs,pop; wire [9:0] q0,q1,q2;
 k7_scanout #(.TEST_PATTERN(1)) scan(clk,reset,65'b0,1'b1,pop,r,g,b,de,hs,vs);
 k7_tmds e0(clk,reset,b,de,{vs,hs},q0);
 k7_tmds e1(clk,reset,g,de,2'b00,q1);
 k7_tmds e2(clk,reset,r,de,2'b00,q2);
 function automatic [7:0] decode(input [9:0] q);
  reg [7:0] m; integer i;
  begin m=q[9]?~q[7:0]:q[7:0];decode[0]=m[0];
   for(i=1;i<8;i=i+1) decode[i]=(m[i]^m[i-1])^(!q[8]); end
 endfunction
 function automatic [9:0] ctrl(input [1:0] c);
  case(c) 0:ctrl=10'b1101010100; 1:ctrl=10'b0010101011;
   2:ctrl=10'b0101010100; 3:ctrl=10'b1010101011;endcase
 endfunction
 function automatic [23:0] bar(input integer x);
  case(x/160) 0:bar=24'hffffff;1:bar=24'hffff00;2:bar=24'h00ffff;3:bar=24'h00ff00;
    4:bar=24'hff00ff;5:bar=24'hff0000;6:bar=24'h0000ff;default:bar=24'h000000;endcase
 endfunction
 integer x=0,y=720,frames=0,active=0,blank=0;
 reg ade,ahs,avs; reg [23:0] expect_rgb;
 initial begin
  repeat(4) @(negedge clk);reset=0;
  repeat(30*1650+2*1650*750) begin
   @(posedge clk);
   ade=(x<1280&&y<720);ahs=(x>=1390&&x<1430);avs=(y>=725&&y<730);
   expect_rgb=ade?bar(x):24'b0;
   if({de,hs,vs}!=={ade,ahs,avs} || {r,g,b}!==expect_rgb || pop!==1'b0)
    $fatal(1,"pattern mismatch %d %d",x,y);
   #1;
   if(ade) begin
    if((^{q0,q1,q2}===1'bx)||{decode(q2),decode(q1),decode(q0)}!==expect_rgb)
     $fatal(1,"encoded pattern mismatch %d %d",x,y);
    active=active+1;
   end else begin
    if(q0!==ctrl({avs,ahs})||q1!==ctrl(0)||q2!==ctrl(0)) $fatal(1,"blank code mismatch");
    blank=blank+1;
   end
   if(x==1649) begin x=0;if(y==749)begin y=0;frames=frames+1;end else y=y+1;end else x=x+1;
  end
  if(active!=2*1280*720 || blank!=30*1650+2*(1650*750-1280*720)) $fatal(1,"counts");
  $display("PASS tb_pattern active=%0d blank=%0d",active,blank);$finish;
 end
endmodule
