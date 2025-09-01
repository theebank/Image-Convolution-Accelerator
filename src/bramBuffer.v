`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/30/2025 04:16:19 PM
// Design Name: 
// Module Name: bramBuffer
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module bramBuffer #(
    parameter PIXEL_WIDTH = 8,
    parameter ROW_LENGTH = 512
    )
    (
    input wire clk,
    input wire reset,
    input wire i_valid,
    input wire i_ready,
    input wire i_startupready,
    
    input wire [PIXEL_WIDTH-1:0] i_x,
    input wire [ROW_LENGTH-1:0] i_col_idx,
    input wire [ROW_LENGTH-1:0] i_row_idx,
    
    output wire [(PIXEL_WIDTH*9)-1:0] o_window,
    output wire o_ready,
    output reg o_valid
    );
    
    reg [ROW_LENGTH-1:0] i_col_read_idx_wire;
    
    wire [PIXEL_WIDTH-1:0] row0_p, row1_p, row2_p;
    
    wire new_row_start = (i_col_idx == 0 && i_valid);
    reg [ROW_LENGTH:0] copy_idx;
    reg copying;
    wire [ROW_LENGTH:0] re_addr = copying ? copy_idx : i_col_read_idx_wire;
    wire [ROW_LENGTH:0] wr_addr = copying ? copy_idx : i_col_idx;
    wire [ROW_LENGTH:0] re_addr_line2 = copying ? copy_idx : i_col_read_idx_wire;
    wire re_en_line2 = copying ? copying : i_ready && i_row_idx >= 2;
    
    reg rtcflag, rtcflagprev;
    reg readyForData;
    
    reg doneReading;
    reg doneReadingprop;
    
    reg wrFlag;
    reg doneWriting;
    
    reg [3:0] curr, next;
    localparam [3:0] IDLE = 4'd0;
    localparam [3:0] WRITING = 4'd1;
    localparam [3:0] COPYING = 4'd2;
    localparam [3:0] READING = 4'd3;
    
    initial begin
        curr = IDLE;
        wrFlag = 0;
        doneWriting = 0;
    end
    
    always @(*) begin
        case(curr)
            IDLE:
                begin
                    next = WRITING;     
                end
            WRITING:
                begin
                    copying = 0;
                    wrFlag = 1;
                    if(i_col_idx == ROW_LENGTH-1) begin
                        if(i_row_idx <2) next = COPYING;
                        else next = READING; 
                    end else next = WRITING;
                end
            COPYING:
                begin
                    copying = 1;
                    if(copy_idx == ROW_LENGTH-1) next = WRITING;
                    else next = COPYING;
                end
            READING:
                begin
                    copying = 0;
                    if(i_col_read_idx_wire == ROW_LENGTH-1)next = COPYING;
                    else next = READING;
                end
        endcase
    end
    
    always @(posedge clk) begin
        case(curr)
            IDLE:
                begin
                    i_col_read_idx_wire <= 0;
                    rtcflag <= 0;
                    rtcflagprev <= 0;
                    doneReading <= 0;
                    copy_idx <= 0;
//                    copying <= 0;
                    readyForData <= 0;
                    o_valid <= 0;
                    
                end
            WRITING:
                begin
                    if(i_col_idx == ROW_LENGTH-1) begin
                        copy_idx <= 0;
                    end
                end
            COPYING:
                begin
                    o_valid <= 0;
                    if(copy_idx == ROW_LENGTH-1) begin
                        for(i = 0;i<3;i= i+1) begin
                            row2_shift[i] <= 0;
                            row1_shift[i] <= 0;
                            row0_shift[i] <= 0;
                        end
//                        copying <= 0;
                        copy_idx <= 0;
                    end else begin
                        copy_idx <= copy_idx + 1;
                    end   
                end
            READING:
                begin
                    if(i_ready && i_row_idx >= 2) begin
                        if(i_col_read_idx_wire == ROW_LENGTH-1) begin
                            i_col_read_idx_wire <= 0;
                            rtcflag <= 1;
                            doneReading <= 1;
                        end else if (i_col_read_idx_wire == 0) begin
                            rtcflag <= 1;
                            i_col_read_idx_wire <= i_col_read_idx_wire + 1;
                            doneReading <= 0;
                        end else begin
                            o_valid <= i_col_read_idx_wire >= 2;
                            rtcflag <= 0;
                            i_col_read_idx_wire <= i_col_read_idx_wire + 1;
                            doneReading <= 0;
                        end
                         row0_shift[0] <= row0_shift[1];
                        row0_shift[1] <= row0_shift[2];
                        row0_shift[2] <= row0_p;
                        
                        row1_shift[0] <= row1_shift[1];
                        row1_shift[1] <= row1_shift[2];
                        row1_shift[2] <= row1_p;
                        
                        row2_shift[0] <= row2_shift[1];
                        row2_shift[1] <= row2_shift[2];
                        row2_shift[2] <= row2_p;
                        
//                        o_valid <= (i_row_idx >= 2 && i_col_read_idx_wire >= 2);
                    end //else o_valid <= 0;
                    
                end         
        endcase
        curr <= next;
    end
//    assign o_valid = i_col_read_idx_wire >= 2 && i_col_read_idx_wire < ROW_LENGTH && i_ready && i_row_idx >= 2;
    
//    always @(posedge clk) begin
//        if(reset) begin
//            i_col_read_idx_wire <= 0;
//            rtcflag <= 0;
//            rtcflagprev <= 0;
//            doneReading <= 0;
//        end else begin
//             if(!copying && i_ready && i_row_idx >= 2) begin
//                if(i_col_read_idx_wire == ROW_LENGTH-1) begin
//                    i_col_read_idx_wire <= 0;
//                    rtcflag <= 1;
//                    doneReading <= 1;
//                end else if (i_col_read_idx_wire == 0) begin
//                    rtcflag <= 1;
//                    i_col_read_idx_wire <= i_col_read_idx_wire + 1;
//                    doneReading <= 0;
//                end else begin
//                    rtcflag <= 0;
//                    i_col_read_idx_wire <= i_col_read_idx_wire + 1;
//                    doneReading <= 0;
//                end
//            end else begin
//                if(i_col_read_idx_wire == ROW_LENGTH-1) doneReading <= 1;
//            end
//            doneReadingprop <= doneReading;
//            rtcflagprev <= rtcflag;
//        end
//    end
    
//    always @(posedge clk) begin
//        if(reset) begin
//            copy_idx <= 0;
//            copying <= 0;
//        end else begin
//                if (copying) begin
//                    if(copy_idx == ROW_LENGTH-1) begin
//                        copying <= 0;
//                    end else begin
//                        copy_idx <= copy_idx + 1;
//                    end                   
//                end else begin
//                    if(i_col_idx == ROW_LENGTH-1) begin
//                        copying <= 1;
//                        copy_idx <= 0;
//                    end
//                end
//        end
//    end
    
//    always @(posedge clk) begin
//        if(reset) begin
//            readyForData <= 0;
//        end else begin
//            if(i_row_idx >= 2) begin
//                if(copying) begin
//                    readyForData <= 1;
//                end else begin
//                    if(readyForData && (rtcflag&&!rtcflagprev)) begin
//                        readyForData <= 0;
//                    end
//                end
//            end
//        end
//    end

    
    linebufferBRAM #(.PIXEL_WIDTH(PIXEL_WIDTH), .ROW_LENGTH(ROW_LENGTH)) line0 (
        .clk(clk),
        .reset(reset),
        .we_a(copying),
        .addr_a(copy_idx),
        .din_a(row1_p),
        .re_b((i_valid && i_row_idx>=2) || copying),
        .addr_b(re_addr),
        .dout_b(row0_p)
       );
       
    linebufferBRAM #(.PIXEL_WIDTH(PIXEL_WIDTH), .ROW_LENGTH(ROW_LENGTH)) line1 (
        .clk(clk),
        .reset(reset),
        .we_a(copying),
        .addr_a(wr_addr),
        .din_a(row2_p),
        .re_b((i_valid && i_row_idx >= 2) || copying),
        .addr_b(re_addr),
        .dout_b(row1_p)
    );
    
    linebufferBRAM #(.PIXEL_WIDTH(PIXEL_WIDTH), .ROW_LENGTH(ROW_LENGTH)) line2 (
        .clk(clk),
        .reset(reset),
        .we_a(i_valid && !copying),
        .addr_a(wr_addr),
        .din_a(i_x),
        .re_b(re_en_line2),
        .addr_b(re_addr),
        .dout_b(row2_p)
    );
    
    reg [PIXEL_WIDTH-1:0] row2_shift [2:0];
    reg [PIXEL_WIDTH-1:0] row1_shift [2:0];
    reg [PIXEL_WIDTH-1:0] row0_shift [2:0];
    
    integer i;
    always @(posedge clk) begin

        if(reset) begin
            for(i = 0;i<3;i= i+1) begin
                row2_shift[i] <= 0;
                row1_shift[i] <= 0;
                row0_shift[i] <= 0;
            end
//            o_valid <= 0;
        end else begin
//            if(!copying && i_ready) begin
//                row0_shift[2] <= row0_shift[1];
//                row0_shift[1] <= row0_shift[0];
//                row0_shift[0] <= row0_p;
                
//                row1_shift[2] <= row1_shift[1];
//                row1_shift[1] <= row1_shift[0];
//                row1_shift[0] <= row1_p;
                
//                row2_shift[2] <= row2_shift[1];
//                row2_shift[1] <= row2_shift[0];
//                row2_shift[0] <= row2_p;
                
//                o_valid <= (i_row_idx >= 2 && i_col_read_idx_wire >= 2);
//            end else begin
//                o_valid <= 0;
//            end
        end 
    end
//    assign o_valid = (i_row_idx >= 2 && i_col_read_idx_wire >= 3) && (i_ready);   
    
    assign o_window = { row0_shift[0],row0_shift[1],row0_shift[2],
                        row1_shift[0],row1_shift[1],row1_shift[2],
                        row2_shift[0],row2_shift[1],row2_shift[2]};                 
//    assign o_ready = !copying ? !readyForData : !copying;   
    assign o_ready = curr==WRITING;
            
   
endmodule
