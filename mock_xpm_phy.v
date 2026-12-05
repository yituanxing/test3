`timescale 1ns/1ps
// Behavioral replacements only. These are NOT Xilinx gate-level/UNISIM models.
module k7_video_clock(input clk50,reset,output reg pclk=0,sclk=0,output reg locked=0);
 reg [7:0] n=0;
 always #6.737 pclk=~pclk;
 always #1.3474 sclk=~sclk;
 always @(posedge clk50 or posedge reset)
   if(reset) begin n<=0;locked<=0;end
   else if(n<20) begin n<=n+1'b1;locked<=0;end
   else locked<=1;
endmodule

module k7_vendor_dvi(
 input reset,pixel_clk,serial_clk,
 input [23:0] data_rbg,input active_video,hsync,vsync,
 output tmds_clk_p,tmds_clk_n,output [2:0] tmds_data_p,tmds_data_n);
 assign tmds_clk_p=0,tmds_clk_n=1;
 assign tmds_data_p=0,tmds_data_n=3'b111;
endmodule

module xpm_fifo_async #(
 parameter FIFO_MEMORY_TYPE="",FIFO_WRITE_DEPTH=2048,
 WRITE_DATA_WIDTH=65,READ_DATA_WIDTH=65,READ_MODE="",
 FIFO_READ_LATENCY=0,CDC_SYNC_STAGES=2,
 PROG_FULL_THRESH=1024,PROG_EMPTY_THRESH=16,
 WR_DATA_COUNT_WIDTH=12,RD_DATA_COUNT_WIDTH=12,
 USE_ADV_FEATURES="",DOUT_RESET_VALUE="",
 ECC_MODE="",RELATED_CLOCKS=0
)(
 input rst,wr_clk,rd_clk,wr_en,rd_en,
 input [WRITE_DATA_WIDTH-1:0] din,
 output [READ_DATA_WIDTH-1:0] dout,
 output empty,full,prog_full,wr_rst_busy,rd_rst_busy,
 input sleep,injectsbiterr,injectdbiterr
);
 reg [WRITE_DATA_WIDTH-1:0] mem [0:FIFO_WRITE_DEPTH-1];
 integer wp=0,rp=0;
 integer wc=0,rc=0;
 assign wr_rst_busy=rst || wc<7;
 assign rd_rst_busy=rst || rc<9;
 assign full=(wp-rp)>=FIFO_WRITE_DEPTH;
 assign prog_full=(wp-rp)>=PROG_FULL_THRESH;
 assign empty=(wp==rp);
 assign dout=empty?{READ_DATA_WIDTH{1'b0}}:mem[rp%FIFO_WRITE_DEPTH];
 always @(posedge wr_clk or posedge rst)
   if(rst) begin wp<=0;wc<=0;end
   else begin
     if(wc<7) wc<=wc+1;
     if(wr_en) begin
       if(full || wr_rst_busy) $fatal(1,"FIFO overflow/busy write");
       mem[wp%FIFO_WRITE_DEPTH]<=din;
       wp<=wp+1;
     end
   end
 always @(posedge rd_clk or posedge rst)
   if(rst) begin rp<=0;rc<=0;end
   else begin
     if(rc<9) rc<=rc+1;
     if(rd_en) begin
       if(empty || rd_rst_busy) $fatal(1,"FIFO underflow/busy read");
       rp<=rp+1;
     end
   end
endmodule
