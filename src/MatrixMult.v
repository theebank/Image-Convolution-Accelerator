`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06/29/2025 03:44:27 PM
// Design Name: 
// Module Name: MatrixMult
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


module MatrixMult #(
        parameter PIXEL_DATAW=8, 
        parameter PIXEL_DATAFLATW = 72
    )(
        input wire clk,
        input wire reset,
        input wire signed [PIXEL_DATAFLATW-1:0] i_f,
        input wire [(PIXEL_DATAW*9)-1:0] i_img,
        input wire i_ready,
        input wire i_valid,
        output wire o_valid,
        output wire [PIXEL_DATAW-1:0] o_img
    );
    localparam PIXEL_ADDEDW = PIXEL_DATAW*2;
    localparam PIPELINE_DEPTH =6;
    
    reg signed [PIXEL_ADDEDW-1:0] multres [PIXEL_DATAW:0];
    reg signed [PIXEL_ADDEDW-1:0] addres0,addres1,addres2,addres3,addres4,addres5,addres6,addres7;
    reg signed [PIXEL_ADDEDW-1:0] tempresult;
    
    integer i;
    reg [PIPELINE_DEPTH-1:0] propagatingValid;
    reg [PIXEL_ADDEDW-1:0] pm8_1, pm8_2, pm8_3, pm8_4;
    
    function [PIXEL_ADDEDW-1:0] clamp(input signed [PIXEL_ADDEDW-1:0] value);
        if(value>255) begin
            clamp = 255;
        end else if (value <0)begin
            clamp = 0;
        end else begin
            clamp = value [PIXEL_DATAW:0];
        end
    endfunction
    
    
    always @(posedge clk) begin
        if(reset) begin
            for(i = 0;i<=PIXEL_DATAW;i=i+1) begin
                multres[i] = 0;                
            end
            propagatingValid = 0;
        end else begin
            if(i_ready) begin
                propagatingValid = {propagatingValid[PIPELINE_DEPTH-2:0],i_valid};
                 //pipelinestage1
                //divide i_f from PIXEL_DATAFLATW into PIXEL_DATAW
                if(i_valid) begin
                    (* use_dsp = "yes" *) 
                    multres[0] <= $signed({{8{i_f[7]}},  i_f[7:0]})   * $signed({8'b0, i_img[7:0]});
                    
                    (* use_dsp = "yes" *) 
                    multres[1] <= $signed({{8{i_f[15]}}, i_f[15:8]})  * $signed({8'b0, i_img[15:8]});
                    
                    (* use_dsp = "yes" *) 
                    multres[2] <= $signed({{8{i_f[23]}}, i_f[23:16]}) * $signed({8'b0, i_img[23:16]});
                    
                    (* use_dsp = "yes" *) 
                    multres[3] <= $signed({{8{i_f[31]}}, i_f[31:24]}) * $signed({8'b0, i_img[31:24]});
                    
                    (* use_dsp = "yes" *) 
                    multres[4] <= $signed({{8{i_f[39]}}, i_f[39:32]}) * $signed({8'b0, i_img[39:32]});
                    
                    (* use_dsp = "yes" *) 
                    multres[5] <= $signed({{8{i_f[47]}}, i_f[47:40]}) * $signed({8'b0, i_img[47:40]});
                    
                    (* use_dsp = "yes" *) 
                    multres[6] <= $signed({{8{i_f[55]}}, i_f[55:48]}) * $signed({8'b0, i_img[55:48]});
                    
                    (* use_dsp = "yes" *) 
                    multres[7] <= $signed({{8{i_f[63]}}, i_f[63:56]}) * $signed({8'b0, i_img[63:56]});
                    
                    (* use_dsp = "yes" *) 
                    multres[8] <= $signed({{8{i_f[71]}}, i_f[71:64]}) * $signed({8'b0, i_img[71:64]});
                end
                //pipelinestage2
                (* use_dsp = "yes" *) 
                addres0 <= multres[0] + multres[1];
                
                (* use_dsp = "yes" *) 
                addres1 <= multres[2] + multres[3];
                
                (* use_dsp = "yes" *) 
                addres2 <= multres[4] + multres[5];
                
                (* use_dsp = "yes" *) 
                addres3 <= multres[6] + multres[7];
                pm8_1 <= multres[8];
                //pipelinestage3
                (* use_dsp = "yes" *) 
                addres4 <= addres0 + addres1;
                
                (* use_dsp = "yes" *) 
                addres5 <= addres2 + addres3;
                pm8_2 <= pm8_1;
                //pipelinestage4
                (* use_dsp = "yes" *) 
                addres6 <= addres4 + addres5;
                pm8_3 <= pm8_2;
                //pipelinestage5
                (* use_dsp = "yes" *) 
                addres7 <= addres6 + pm8_3;
                //pipelinestage6
                tempresult <= clamp(addres7);
            end
        end
    end
    
    assign o_img = tempresult;
    assign o_valid = propagatingValid[PIPELINE_DEPTH-1]& i_ready;
endmodule
