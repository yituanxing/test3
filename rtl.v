`timescale 1ns/1ps
module k7_fb_reader #(parameter TEST_PATTERN=0)(
    input wire clk, reset, fifo_full, fifo_prog_full, fifo_busy,
    output wire fifo_push, output wire [64:0] fifo_din,
    output reg [31:0] araddr, output wire arvalid, input wire arready,
    input wire [63:0] rdata, input wire rvalid, output wire rready,
    input wire [1:0] rresp, input wire rlast);
    localparam [31:0] BASE=32'hbfe00000, LAST=32'hbffc1f00;
    localparam IDLE=0, ADDR=1, DATA=2;
    reg [1:0] state;
    reg first;
    assign arvalid = state==ADDR && !reset;
    assign rready = state==DATA && !reset && !fifo_full && !fifo_busy;
    assign fifo_push = rvalid && rready;
    assign fifo_din = {first, (rresp==2'b00 ? rdata : 64'b0)};
    always @(posedge clk) begin
        if (reset) begin state<=IDLE; araddr<=BASE; first<=1; end
        else case(state)
            IDLE: if (!TEST_PATTERN && !fifo_busy && !fifo_prog_full && !fifo_full) state<=ADDR;
            ADDR: if (arready) state<=DATA;
            DATA: if (rvalid && rready) begin
                first<=0;
                if (rlast) begin
                    state<=IDLE;
                    if (araddr==LAST) begin araddr<=BASE; first<=1; end
                    else araddr<=araddr+32'd256;
                end
            end
            default: state<=IDLE;
        endcase
    end
endmodule

module k7_scanout #(parameter TEST_PATTERN=0)(
    input wire clk,reset, input wire [64:0] head, input wire empty,
    output wire pop, output reg [7:0] r,g,b, output wire de,hs,vs);
    reg [10:0] x,y;
    reg frame_ok;
    assign de = (x<1280 && y<720);
    assign hs = (x>=1390 && x<1430);
    assign vs = (y>=725 && y<730);
    wire first_pixel = x==0 && y==0;
    wire first_group = y==0 && x<4;
    wire valid = !empty && (first_group || !head[64]) && (first_pixel ? head[64] : frame_ok);
    wire drain_stale = !head[64] && (y>=720 || !frame_ok || (first_pixel && !valid));
    wire consume_group = de && valid && x[1:0]==2'b11;
    assign pop = !TEST_PATTERN && !reset && !empty && (drain_stale || consume_group);
    reg [15:0] pix;
    always @* begin
        case(x[1:0])
            0:pix=head[15:0]; 1:pix=head[31:16]; 2:pix=head[47:32]; default:pix=head[63:48];
        endcase
        r=0;g=0;b=0;
        if(de) begin
            if(TEST_PATTERN) begin
                r=(x<320 || (x>=640 && x<960))?8'hff:0;
                g=(x<640)?8'hff:0;
                b=(x<160 || (x>=320 && x<480) || (x>=640 && x<800) || (x>=960 && x<1120))?8'hff:0;
            end else if(valid) begin
                r={pix[15:11],pix[15:13]}; g={pix[10:5],pix[10:9]}; b={pix[4:0],pix[4:2]};
            end
        end
    end
    always @(posedge clk) begin
        if(reset) begin x<=0;y<=720;frame_ok<=0; end
        else begin
            if(x==1649) begin x<=0; if(y==749) y<=0; else y<=y+1'b1; end
            else x<=x+1'b1;
            if(first_pixel) frame_ok<=!empty && head[64];
            else if(de && !valid) frame_ok<=0;
        end
    end
endmodule

module k7_tmds(input wire clk,reset,input wire [7:0] d,input wire de,input wire [1:0] c,output reg [9:0] q);
    reg signed [5:0] disparity;
    function [8:0] encode_qm;
        input [7:0] data;
        integer i, ones;
        reg [8:0] m;
        begin
            ones=0;
            for(i=0;i<8;i=i+1) ones=ones+data[i];
            m[0]=data[0];
            m[8]=!(ones>4 || (ones==4 && !data[0]));
            for(i=1;i<8;i=i+1) m[i]=m[8] ? (m[i-1]^data[i]) : ~(m[i-1]^data[i]);
            encode_qm=m;
        end
    endfunction
    function signed [5:0] qm_balance;
        input [7:0] data;
        integer i, ones;
        begin
            ones=0;
            for(i=0;i<8;i=i+1) ones=ones+data[i];
            qm_balance=2*ones-8;
        end
    endfunction
    wire [8:0] qm = encode_qm(d);
    wire signed [5:0] balance = qm_balance(qm[7:0]);
    always @(posedge clk) begin
        if(reset) begin q<=10'b1101010100; disparity<=0; end
        else if(!de) begin
            disparity<=0;
            case(c)
                0:q<=10'b1101010100; 1:q<=10'b0010101011; 2:q<=10'b0101010100; 3:q<=10'b1010101011;
            endcase
        end else if(disparity==0 || balance==0) begin
            q<={~qm[8],qm[8],(qm[8]?qm[7:0]:~qm[7:0])};
            disparity<=qm[8] ? disparity+balance : disparity-balance;
        end else if((disparity>0 && balance>0)||(disparity<0 && balance<0)) begin
            q<={1'b1,qm[8],~qm[7:0]}; disparity<=disparity-balance+(qm[8]?6'sd2:6'sd0);
        end else begin
            q<={1'b0,qm[8],qm[7:0]}; disparity<=disparity+balance-(qm[8]?6'sd0:6'sd2);
        end
    end
endmodule
