//1.input_register
`timescale 1ns/1ps

module input_register
#(
    parameter N = 8
)
(
    input                   clk,
    input                   rst_n,

    input      [N-1:0]      A,
    input      [N-1:0]      B,

    output reg [N-1:0]      A_reg,
    output reg [N-1:0]      B_reg
);

always @(posedge clk or negedge rst_n)
begin
    if(!rst_n)
    begin
        A_reg <= {N{1'b0}};
        B_reg <= {N{1'b0}};
    end
    else
    begin
        A_reg <= A;
        B_reg <= B;
    end
end
endmodule
//2.operand_splitter


module operand_splitter
#(
    parameter N = 8
)
(
    input      [N-1:0] A_reg,
    input      [N-1:0] B_reg,

    output     [N/2-1:0] AH,
    output     [N/2-1:0] AL,

    output     [N/2-1:0] BH,
    output     [N/2-1:0] BL
);

assign AH = A_reg[N-1:N/2];
assign AL = A_reg[(N/2)-1:0];

assign BH = B_reg[N-1:N/2];
assign BL = B_reg[(N/2)-1:0];

endmodule
//3.MUX2X1


module mux2x1
#(
    parameter W = 4
)
(
    input      [W-1:0] d0,
    input      [W-1:0] d1,

    input              sel,

    output reg [W-1:0] y
);

always @(*)
begin
    case(sel)
        1'b0: y = d0;
        1'b1: y = d1;
    endcase
end

endmodule
//4.INPUT_MUX_NETWORK


module input_mux_network
#(
    parameter N = 8
)
(
    input  [N/2-1:0] AH,
    input  [N/2-1:0] AL,
    input  [N/2-1:0] BH,
    input  [N/2-1:0] BL,

    input             S0,
    input             S1,
    input             S2,
    input             S3,

    output [N/2-1:0] M0_A,
    output [N/2-1:0] M0_B,

    output [N/2-1:0] M1_A,
    output [N/2-1:0] M1_B,

    output [N/2-1:0] M2_A,
    output [N/2-1:0] M2_B,

    output [N/2-1:0] M3_A,
    output [N/2-1:0] M3_B
);

localparam [N/2-1:0] ONE = {{(N/2-1){1'b0}},1'b1};

/*------------- Multiplier-0 -------------*/

mux2x1 #(N/2) U0 (.d0(AL), .d1(ONE), .sel(S0), .y(M0_A));
mux2x1 #(N/2) U1 (.d0(BL), .d1(ONE), .sel(S1), .y(M0_B));

/*------------- Multiplier-1 -------------*/

mux2x1 #(N/2) U2 (.d0(AH), .d1(ONE), .sel(S2), .y(M1_A));
mux2x1 #(N/2) U3 (.d0(BL), .d1(ONE), .sel(S3), .y(M1_B));

/*------------- Multiplier-2 -------------*/

mux2x1 #(N/2) U4 (.d0(AL), .d1(ONE), .sel(S0), .y(M2_A));
mux2x1 #(N/2) U5 (.d0(BH), .d1(ONE), .sel(S1), .y(M2_B));

/*------------- Multiplier-3 -------------*/

mux2x1 #(N/2) U6 (.d0(AH), .d1(ONE), .sel(S2), .y(M3_A));
mux2x1 #(N/2) U7 (.d0(BH), .d1(ONE), .sel(S3), .y(M3_B));

endmodule

//5.SUB_MULTIPLIER
	

module sub_multiplier
#(
    parameter W = 4
)
(
    input  [W-1:0] A,
    input  [W-1:0] B,
    output [(2*W)-1:0] PRODUCT
);
assign PRODUCT = A * B;
endmodule
//6.HSPM


module hspm
#(
    parameter N = 8
)
(
    input  [N/2-1:0] M0_A,
    input  [N/2-1:0] M0_B,

    input  [N/2-1:0] M1_A,
    input  [N/2-1:0] M1_B,

    input  [N/2-1:0] M2_A,
    input  [N/2-1:0] M2_B,

    input  [N/2-1:0] M3_A,
    input  [N/2-1:0] M3_B,

    output [N-1:0] P0,
    output [N-1:0] P1,
    output [N-1:0] P2,
    output [N-1:0] P3
);
sub_multiplier #(N/2) SM0
(
    .A(M0_A),
    .B(M0_B),
    .PRODUCT(P0)
);
sub_multiplier #(N/2) SM1
(
    .A(M1_A),
    .B(M1_B),
    .PRODUCT(P1)
);
sub_multiplier #(N/2) SM2
(
    .A(M2_A),
    .B(M2_B),
    .PRODUCT(P2)
);
sub_multiplier #(N/2) SM3
(
    .A(M3_A),
    .B(M3_B),
    .PRODUCT(P3)
);
endmodule
//7.PP_ALIGNMENT


module pp_alignment
#(
    parameter N = 8
)
(
    input  [N-1:0] P0,
    input  [N-1:0] P1,
    input  [N-1:0] P2,
    input  [N-1:0] P3,

    output [(2*N)-1:0] PP0,
    output [(2*N)-1:0] PP1,
    output [(2*N)-1:0] PP2,
    output [(2*N)-1:0] PP3
);

assign PP0 = {{N{1'b0}},P0};

assign PP1 = ({{N{1'b0}},P1}) << (N/2);

assign PP2 = ({{N{1'b0}},P2}) << (N/2);

assign PP3 = ({{N{1'b0}},P3}) << N;

endmodule

//8.OUTPUT_DEMUX_NETWORK


module output_demux_network
#(
    parameter N = 8
)
(
    input [(2*N)-1:0] PP0,
    input [(2*N)-1:0] PP1,
    input [(2*N)-1:0] PP2,
    input [(2*N)-1:0] PP3,

    input S1,
    input S2,

    output reg [(2*N)-1:0] OP0,
    output reg [(2*N)-1:0] OP1,
    output reg [(2*N)-1:0] OP2,
    output reg [(2*N)-1:0] OP3
);

always @(*)
begin

    OP0 = {(2*N){1'b0}};
    OP1 = {(2*N){1'b0}};
    OP2 = {(2*N){1'b0}};
    OP3 = {(2*N){1'b0}};

    case({S2,S1})

        // Multiplication
        2'b11:
        begin
            OP0 = PP0;
            OP1 = PP1;
            OP2 = PP2;
            OP3 = PP3;
        end

        // Addition
        2'b10:
        begin
            OP0 = PP0;
            OP1 = PP1;
        end

        // Subtraction
        2'b00:
        begin
            OP0 = PP0;
            OP1 = PP1;
            OP2 = PP2;
        end

        // Accumulation
        2'b01:
        begin
            OP0 = PP0;
            OP1 = PP1;
            OP2 = PP2;
            OP3 = PP3;
        end

    endcase

end
endmodule
//9.CARRT_POBAGATE_ADDER


module carry_propagate_adder
#(
    parameter W = 8
)
(
    input  [W-1:0] A,
    input  [W-1:0] B,
    input          Cin,

    output [W-1:0] SUM,
    output         Cout
);

assign {Cout,SUM} = A + B + Cin;

endmodule
//10.ACCUMULATOR


module accumulator
#(
    parameter N = 8
)
(
    input                  clk,
    input                  rst_n,
    input                  acc_en,

    input  [(2*N)-1:0]     DATA_IN,

    output reg [(2*N)-1:0] DATA_OUT
);

always @(posedge clk or negedge rst_n)
begin
    if(!rst_n)
        DATA_OUT <= {(2*N){1'b0}};
    else if(acc_en)
        DATA_OUT <= DATA_OUT + DATA_IN;
    else
        DATA_OUT <= DATA_IN;
end

endmodule
//11.OUTPUT_REGISTER


module output_register
#(
    parameter N = 8
)
(
    input                   clk,
    input                   rst_n,

    input  [(2*N)-1:0]      DATA_IN,

    output reg [(2*N)-1:0]  DATA_OUT
);

always @(posedge clk or negedge rst_n)
begin
    if(!rst_n)
        DATA_OUT <= {(2*N){1'b0}};
    else
        DATA_OUT <= DATA_IN;
end

endmodule
//12.CONTROL_UNIT


module control_unit
(
    input [1:0] opcode,

    output reg S0,
    output reg S1,
    output reg S2,
    output reg S3,

    output reg CIN,
    output reg ACC
);

always @(*)
begin

    S0  = 1'b0;
    S1  = 1'b0;
    S2  = 1'b0;
    S3  = 1'b0;
    CIN = 1'b0;
    ACC = 1'b0;

    case(opcode)

    // ADD

    2'b00:
    begin
        S0  = 1'b1;
        S1  = 1'b0;
        S2  = 1'b0;
        S3  = 1'b1;
        CIN = 1'b0;
        ACC = 1'b0;
    end

    // SUB

    2'b01:
    begin
        S0  = 1'b0;
        S1  = 1'b0;
        S2  = 1'b0;
        S3  = 1'b1;
        CIN = 1'b1;
        ACC = 1'b0;
    end

    // MULT

    2'b10:
    begin
        S0  = 1'b1;
        S1  = 1'b1;
        S2  = 1'b1;
        S3  = 1'b1;
        CIN = 1'b0;
        ACC = 1'b0;
    end

    // ACCUMULATION

    2'b11:
    begin
        S0  = 1'b1;
        S1  = 1'b1;
        S2  = 1'b1;
        S3  = 1'b1;
        CIN = 1'b0;
        ACC = 1'b1;
    end

    endcase

end

endmodule
//13.AU


module arithmetic_unit
#(
    parameter N = 8
)
(
    input                   clk,
    input                   rst_n,

    input       [1:0]       opcode,

    input       [N-1:0]     A,
    input       [N-1:0]     B,

    output      [(2*N)-1:0] RESULT
);

//====================================================
// Internal Signals
//====================================================

wire [N-1:0] A_reg;
wire [N-1:0] B_reg;

wire [N/2-1:0] AH;
wire [N/2-1:0] AL;
wire [N/2-1:0] BH;
wire [N/2-1:0] BL;

wire S0,S1,S2,S3;
wire CIN;
wire ACC;

//----------------------------------------

wire [N/2-1:0] M0_A;
wire [N/2-1:0] M0_B;

wire [N/2-1:0] M1_A;
wire [N/2-1:0] M1_B;

wire [N/2-1:0] M2_A;
wire [N/2-1:0] M2_B;

wire [N/2-1:0] M3_A;
wire [N/2-1:0] M3_B;

//----------------------------------------

wire [N-1:0] P0;
wire [N-1:0] P1;
wire [N-1:0] P2;
wire [N-1:0] P3;

wire [(2*N)-1:0] PP0;
wire [(2*N)-1:0] PP1;
wire [(2*N)-1:0] PP2;
wire [(2*N)-1:0] PP3;

//----------------------------------------

wire [(2*N)-1:0] MUL_RESULT;
wire Cout1,Cout2,Cout3;

wire [(2*N)-1:0] ACC_RESULT;

//====================================================
// Control Unit
//====================================================

control_unit CU
(
    .opcode(opcode),

    .S0(S0),
    .S1(S1),
    .S2(S2),
    .S3(S3),

    .CIN(CIN),
    .ACC(ACC)
);

//====================================================
// Input Register
//====================================================

input_register #(N) IR
(
    .clk(clk),
    .rst_n(rst_n),

    .A(A),
    .B(B),

    .A_reg(A_reg),
    .B_reg(B_reg)
);

//====================================================
// Operand Splitter
//====================================================

operand_splitter #(N) SPLIT
(
    .A_reg(A_reg),
    .B_reg(B_reg),

    .AH(AH),
    .AL(AL),

    .BH(BH),
    .BL(BL)
);

//====================================================
// Input MUX Network
//====================================================

input_mux_network #(N) IMUX
(
    .AH(AH),
    .AL(AL),
    .BH(BH),
    .BL(BL),

    .S0(S0),
    .S1(S1),
    .S2(S2),
    .S3(S3),

    .M0_A(M0_A),
    .M0_B(M0_B),

    .M1_A(M1_A),
    .M1_B(M1_B),

    .M2_A(M2_A),
    .M2_B(M2_B),

    .M3_A(M3_A),
    .M3_B(M3_B)
);

//====================================================
// HSPM
//====================================================

hspm #(N) HSPM
(
    .M0_A(M0_A),
    .M0_B(M0_B),

    .M1_A(M1_A),
    .M1_B(M1_B),

    .M2_A(M2_A),
    .M2_B(M2_B),

    .M3_A(M3_A),
    .M3_B(M3_B),

    .P0(P0),
    .P1(P1),
    .P2(P2),
    .P3(P3)
);

//====================================================
// Partial Product Alignment
//====================================================

pp_alignment #(N) ALIGN
(
    .P0(P0),
    .P1(P1),
    .P2(P2),
    .P3(P3),

    .PP0(PP0),
    .PP1(PP1),
    .PP2(PP2),
    .PP3(PP3)
);

//====================================================
// Multiplier Result
//====================================================

assign MUL_RESULT = PP0 + PP1 + PP2 + PP3;

//====================================================
// Accumulator
//====================================================

accumulator #(N) ACCU
(
    .clk(clk),
    .rst_n(rst_n),

    .acc_en(ACC),

    .DATA_IN(MUL_RESULT),

    .DATA_OUT(ACC_RESULT)
);

//====================================================
// Output Register
//====================================================

output_register #(N) OREG
(
    .clk(clk),
    .rst_n(rst_n),

    .DATA_IN(ACC_RESULT),

    .DATA_OUT(RESULT)
);

endmodule
//14.EAU
	

module enhanced_arithmetic_unit
#(
    parameter N = 8
)
(
    input                   clk,
    input                   rst_n,

    input       [1:0]       opcode,

    input       [N-1:0]     A,
    input       [N-1:0]     B,

    output      [(2*N)-1:0] RESULT
);

arithmetic_unit #(N) AU
(
    .clk(clk),
    .rst_n(rst_n),

    .opcode(opcode),

    .A(A),
    .B(B),

    .RESULT(RESULT)
);
endmodule
//15.FP_UNPACK


module fp_unpack
#(
    parameter EXP_WIDTH = 8,
    parameter MAN_WIDTH = 23,

    parameter FP_WIDTH = 1 + EXP_WIDTH + MAN_WIDTH
)
(
    input  [FP_WIDTH-1:0] fp_in,

    output                      sign,
    output [EXP_WIDTH-1:0]      exponent,
    output [MAN_WIDTH:0]        mantissa
);

assign sign = fp_in[FP_WIDTH-1];

assign exponent =
        fp_in[FP_WIDTH-2 : MAN_WIDTH];

assign mantissa =
        (exponent == 0) ?
        {1'b0,fp_in[MAN_WIDTH-1:0]} :
        {1'b1,fp_in[MAN_WIDTH-1:0]};

endmodule
//16.SIGN_UNIT


module sign_unit
(
    input signA,
    input signB,

    output sign_out
);

assign sign_out = signA ^ signB;
endmodule
//17.EXPONENT_ADDER


module exponent_adder
#(
    parameter EXP_WIDTH = 8
)
(
    input [EXP_WIDTH-1:0] exponentA,
    input [EXP_WIDTH-1:0] exponentB,

    output [EXP_WIDTH:0] exponent_sum
);

localparam BIAS = (1 << (EXP_WIDTH-1)) - 1;

assign exponent_sum =
       exponentA +
       exponentB -
       BIAS;

endmodule
//18.NORMALIZER


module normalizer
#(
    parameter EXP_WIDTH = 8,
    parameter MAN_WIDTH = 23
)
(
    input  [(2*(MAN_WIDTH+1))-1:0] mantissa_product,
    input  [EXP_WIDTH:0]           exponent_in,

    output reg [MAN_WIDTH:0]       mantissa_norm,
    output reg [EXP_WIDTH:0]       exponent_out
);

always @(*)
begin

    exponent_out = exponent_in;

    //------------------------------------------------
    // IEEE-754 Normalization
    //------------------------------------------------

    if(mantissa_product[(2*(MAN_WIDTH+1))-1])
    begin

        mantissa_norm =
        mantissa_product[(2*(MAN_WIDTH+1))-1:
                         (MAN_WIDTH+1)];

        exponent_out = exponent_in + 1'b1;

    end

    else

    begin

        mantissa_norm =
        mantissa_product[(2*(MAN_WIDTH+1))-2:
                         MAN_WIDTH];

        exponent_out = exponent_in;

    end

end

endmodule   
//19.ROUNDING 


module rounding
#(
    parameter MAN_WIDTH = 23
)
(
    input  [MAN_WIDTH:0] mantissa_in,

    output [MAN_WIDTH-1:0] mantissa_out
);

//-----------------------------------------------------
// Simple Truncation
// (Can later be upgraded to Round-to-Nearest-Even)
//-----------------------------------------------------

assign mantissa_out = mantissa_in[MAN_WIDTH-1:0];

endmodule
//20.FA_PACK


module fp_pack
#(
    parameter EXP_WIDTH = 8,
    parameter MAN_WIDTH = 23,

    parameter FP_WIDTH = 1 + EXP_WIDTH + MAN_WIDTH
)
(
    input sign,

    input [EXP_WIDTH-1:0] exponent,

    input [MAN_WIDTH-1:0] mantissa,

    output [FP_WIDTH-1:0] fp_out
);

assign fp_out =
{
    sign,
    exponent,
    mantissa
};

endmodule
//21.EXCEPTION_HANDLER


module exception_handler
#(
    parameter EXP_WIDTH = 8,
    parameter MAN_WIDTH = 23
)
(
    input [EXP_WIDTH-1:0] exponent,

    input [MAN_WIDTH:0] mantissa,

    output overflow,
    output underflow,
    output zero,
    output infinity,
    output nan
);

localparam MAX_EXP = (1<<EXP_WIDTH)-1;

assign overflow = (exponent == MAX_EXP);

assign underflow = (exponent == 0);

assign zero =
               (exponent == 0) &&
               (mantissa == 0);

assign infinity =
               (exponent == MAX_EXP) &&
               (mantissa == 0);

assign nan =
               (exponent == MAX_EXP) &&
               (mantissa != 0);

endmodule  
module mantissa_multiplier
(
    input  [23:0] mantissaA,
    input  [23:0] mantissaB,

    output [47:0] mantissa_product
);

assign mantissa_product = mantissaA * mantissaB;

endmodule
//22.FPPU_TOP


module fppu_top
#(
    parameter EXP_WIDTH = 8,
    parameter MAN_WIDTH = 23,
    parameter FP_WIDTH  = 1 + EXP_WIDTH + MAN_WIDTH
)
(
    input                           clk,
    input                           rst_n,

    input  [FP_WIDTH-1:0]           fp_a,
    input  [FP_WIDTH-1:0]           fp_b,

    output [FP_WIDTH-1:0]           fp_result,

    output                          overflow,
    output                          underflow,
    output                          zero,
    output                          infinity,
    output                          nan
);

//====================================================
// Internal Signals
//====================================================

wire signA;
wire signB;
wire sign_out;

wire [EXP_WIDTH-1:0] exponentA;
wire [EXP_WIDTH-1:0] exponentB;

wire [EXP_WIDTH:0] exponent_sum;
wire [EXP_WIDTH:0] exponent_norm;

wire [MAN_WIDTH:0] mantissaA;
wire [MAN_WIDTH:0] mantissaB;

wire [(2*(MAN_WIDTH+1))-1:0] mantissa_product;

wire [MAN_WIDTH:0] mantissa_norm;

wire [MAN_WIDTH-1:0] mantissa_round;

//====================================================
// Floating Point Unpack
//====================================================

fp_unpack
#(
    .EXP_WIDTH(EXP_WIDTH),
    .MAN_WIDTH(MAN_WIDTH)
)
UNPACK_A
(
    .fp_in(fp_a),
    .sign(signA),
    .exponent(exponentA),
    .mantissa(mantissaA)
);

fp_unpack
#(
    .EXP_WIDTH(EXP_WIDTH),
    .MAN_WIDTH(MAN_WIDTH)
)
UNPACK_B
(
    .fp_in(fp_b),
    .sign(signB),
    .exponent(exponentB),
    .mantissa(mantissaB)
);

//====================================================
// Sign Generation
//====================================================

sign_unit SIGN
(
    .signA(signA),
    .signB(signB),
    .sign_out(sign_out)
);

//====================================================
// Exponent Addition
//====================================================

exponent_adder
#(
    .EXP_WIDTH(EXP_WIDTH)
)
EXP_ADD
(
    .exponentA(exponentA),
    .exponentB(exponentB),
    .exponent_sum(exponent_sum)
);

//====================================================
// Mantissa Multiplier
//====================================================

mantissa_multiplier MANT_MUL
(
    .mantissaA(mantissaA),
    .mantissaB(mantissaB),
    .mantissa_product(mantissa_product)
);


//====================================================
// Normalization
//====================================================

normalizer
#(
    .EXP_WIDTH(EXP_WIDTH),
    .MAN_WIDTH(MAN_WIDTH)
)
NORM
(
    .mantissa_product(mantissa_product),
    .exponent_in(exponent_sum),

    .mantissa_norm(mantissa_norm),
    .exponent_out(exponent_norm)
);

//====================================================
// Rounding
//====================================================

rounding
#(
    .MAN_WIDTH(MAN_WIDTH)
)
ROUND
(
    .mantissa_in(mantissa_norm),
    .mantissa_out(mantissa_round)
);

//====================================================
// Exception Handler
//====================================================

exception_handler
#(
    .EXP_WIDTH(EXP_WIDTH),
    .MAN_WIDTH(MAN_WIDTH)
)
EXCEPTION
(
    .exponent(exponent_norm[EXP_WIDTH-1:0]),
    .mantissa(mantissa_norm),

    .overflow(overflow),
    .underflow(underflow),
    .zero(zero),
    .infinity(infinity),
    .nan(nan)
);

//====================================================
// Floating Point Pack
//====================================================

fp_pack
#(
    .EXP_WIDTH(EXP_WIDTH),
    .MAN_WIDTH(MAN_WIDTH)
)
PACK
(
    .sign(sign_out),
    .exponent(exponent_norm[EXP_WIDTH-1:0]),
    .mantissa(mantissa_round),
    .fp_out(fp_result)
);

endmodule