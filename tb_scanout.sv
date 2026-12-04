`timescale 1ns/1ps
module tb_scanout;
  localparam W=1280,H=720,HT=1650,VT=750,N=W*H/4,F=HT*VT;
  reg clk=0,reset=1;
  always #5 clk=~clk;
  integer wr=0,rd=0,tick=0,scenario=0;
  integer x=0,y=720,frame=-1,good=0,pixels=0,source_frame=0;
  integer stall_start,stall_end,expected_good;
  wire empty=wr==rd;
  wire pop,de,hs,vs;
  wire [7:0] r,g,b;
  function automatic [15:0] pixel(input integer source,input integer index);
    pixel=16'h8000 | ((source*7919+index*37)&16'h7fff);
  endfunction
  function automatic [23:0] rgb(input [15:0] p);
    rgb={p[15:11],p[15:13],p[10:5],p[10:9],p[4:0],p[4:2]};
  endfunction
  wire [64:0] head={(rd%N)==0,pixel(rd/N,(rd%N)*4+3),pixel(rd/N,(rd%N)*4+2),pixel(rd/N,(rd%N)*4+1),pixel(rd/N,(rd%N)*4)};
  k7_scanout dut(.clk(clk),.reset(reset),.head(head),.empty(empty),.pop(pop),.r(r),.g(g),.b(b),.de(de),.hs(hs),.vs(vs));
  always @(posedge clk) begin
    if(reset) begin wr<=0;rd<=0;tick<=0;x=0;y=720;frame=-1;good=0;pixels=0;source_frame=0;end
    else begin
      if((tick<stall_start || tick>=stall_end) && tick%3!=2 && wr-rd<1024) wr<=wr+1;
      if(pop) begin if(empty) $fatal(1,"empty FIFO pop");rd<=rd+1;end
      if(de!==(x<W && y<H) || hs!==(x>=1390&&x<1430) || vs!==(y>=725&&y<730)) $fatal(1,"timing mismatch %d %d",x,y);
      if(x==0&&y==0) begin frame=frame+1;pixels=0;source_frame=rd/N;end
      if(de && {r,g,b}!==24'h0) begin
        if({r,g,b}!==rgb(pixel(source_frame,y*W+x))) $fatal(1,"pixel mismatch frame=%d x=%d y=%d",frame,x,y);
        pixels=pixels+1;
      end
      if(!de && {r,g,b}!==24'h0) $fatal(1,"nonblack blanking");
      if(x==W-1&&y==H-1&&pixels==W*H) good=good+1;
      if(x==HT-1) begin x=0;if(y==VT-1)y=0;else y=y+1;end else x=x+1;
      tick<=tick+1;
    end
  end
  task automatic run(input integer start,input integer duration,input integer minimum);
    begin
      @(negedge clk);reset=1;stall_start=start;stall_end=start+duration;expected_good=minimum;
      repeat(4) @(negedge clk);reset=0;
      repeat(10*F+30*HT) @(negedge clk);
      if(good<expected_good) $fatal(1,"recovery failed case=%d good=%d",scenario,good);
      $display("PASS scanout scenario=%d good=%d",scenario,good);scenario=scenario+1;
    end
  endtask
  initial begin
    run(0,0,10);
    run(30*HT+2*F+100*HT+200,20000,9);
    run(30*HT+2*F-2000,18000,9);
    run(30*HT+2*F+700*HT,100000,8);
    run(30*HT+2*F+10*HT,2*F+150000,7);
    $display("PASS actual scanout RTL");$finish;
  end
endmodule
