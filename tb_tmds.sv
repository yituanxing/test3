`timescale 1ns/1ps
module tb_tmds;
 reg clk=0,reset=1,de=0; reg [7:0] d=0; reg [1:0] c=0;
 wire [9:0] q; always #5 clk=~clk;
 k7_tmds dut(clk,reset,d,de,c,q);
 integer disparity=0, count=0, i,j;
 function automatic [9:0] ctrl(input [1:0] v);
  case(v) 0:ctrl=10'b1101010100; 1:ctrl=10'b0010101011;
   2:ctrl=10'b0101010100; 3:ctrl=10'b1010101011; endcase
 endfunction
 task automatic blank(input [1:0] v);
  begin @(negedge clk); de=0;c=v; @(posedge clk);#1;
   if(q!==ctrl(v)) $fatal(1,"control symbol %d",v); disparity=0;
  end
 endtask
 task automatic data(input [7:0] v);
  reg [7:0] m,decoded; integer k,ones,t,encoded_ones;
  begin
   @(negedge clk); de=1;d=v; @(posedge clk);#1;
   if(^q===1'bx) $fatal(1,"unknown TMDS symbol");
   m=q[9]?~q[7:0]:q[7:0]; decoded[0]=m[0];
   for(k=1;k<8;k=k+1) decoded[k]=(m[k]^m[k-1])^(!q[8]);
   if(decoded!==v) $fatal(1,"round trip failed %h -> %h -> %h",v,q,decoded);
   ones=0;t=0;encoded_ones=0;
   for(k=0;k<8;k=k+1) ones=ones+v[k];
   for(k=1;k<8;k=k+1) t=t+(m[k]^m[k-1]);
   if(q[8]!==(!(ones>4 || (ones==4 && !v[0]))) || t>4) $fatal(1,"transition rule");
   for(k=0;k<10;k=k+1) encoded_ones=encoded_ones+q[k];
   disparity=disparity+2*encoded_ones-10;
   if(disparity>8 || disparity< -8 || $signed(dut.disparity)!==disparity) $fatal(1,"disparity mismatch %d",disparity);
   count=count+1;
  end
 endtask
 initial begin
  repeat(3) @(negedge clk);reset=0;
  for(i=0;i<4;i=i+1) blank(i);
  for(i=0;i<256;i=i+1) for(j=0;j<256;j=j+1) begin blank(0); data(i);data(j);end
  for(i=0;i<65536;i=i+1) data((i*73)^(i>>8));
  $display("PASS tb_tmds data_symbols=%0d",count); $finish;
 end
endmodule
