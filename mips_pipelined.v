module mips(
    input         clk,
    input         reset,
    input  [31:0] instrF,
    input  [31:0] readdataM,
    output [31:0] pcF,
    output [31:0] aluoutM,
    output [31:0] writedataM,
    output        memwriteM
);
    datapath dp(
        .clk        (clk),
        .reset      (reset),
        .pcF        (pcF),
        .instrF     (instrF),
        .aluoutM    (aluoutM),
        .writedataM (writedataM),
        .readdataM  (readdataM),
        .memwriteM  (memwriteM)
    );
endmodule
module controller(
    input      [5:0] op,
    input      [5:0] funct,
    output           regwrite,
    output           regdst,
    output           alusrc,
    output           branch,
    output           memwrite,
    output           memtoreg,
    output     [2:0] alucontrol
);
    wire [1:0] aluop;
    maindec md(
        .op       (op),
        .regwrite (regwrite),
        .regdst   (regdst),
        .alusrc   (alusrc),
        .branch   (branch),
        .memwrite (memwrite),
        .memtoreg (memtoreg),
        .aluop    (aluop)
    );
    aludec ad(
        .aluop      (aluop),
        .funct      (funct),
        .alucontrol (alucontrol)
    );
endmodule
module maindec(
    input      [5:0] op,
    output reg       regwrite,
    output reg       regdst,
    output reg       alusrc,
    output reg       branch,
    output reg       memwrite,
    output reg       memtoreg,
    output reg [1:0] aluop
);
    always @(*) begin
        case (op)
            6'b000000: begin regwrite=1'b1; regdst=1'b1; alusrc=1'b0; branch=1'b0; memwrite=1'b0;
      memtoreg=1'b0; aluop=2'b10; end
            6'b100011: begin regwrite=1'b1; regdst=1'b0; alusrc=1'b1; branch=1'b0; memwrite=1'b0;
      memtoreg=1'b1; aluop=2'b00; end
            6'b101011: begin regwrite=1'b0; regdst=1'b0; alusrc=1'b1; branch=1'b0; memwrite=1'b1;
      memtoreg=1'b0; aluop=2'b00; end
            6'b000100: begin regwrite=1'b0; regdst=1'b0; alusrc=1'b0; branch=1'b1; memwrite=1'b0;
      memtoreg=1'b0; aluop=2'b01; end
            default:   begin regwrite=1'b0; regdst=1'b0; alusrc=1'b0; branch=1'b0; memwrite=1'b0;
      memtoreg=1'b0; aluop=2'b00; end
        endcase
    end
endmodule
module aludec(
    input      [1:0] aluop,
    input      [5:0] funct,
    output reg [2:0] alucontrol
);
    always @(*) begin
        case (aluop)
            2'b00: alucontrol = 3'b010;
            2'b01: alucontrol = 3'b110;
            default: begin
                case (funct)
                    6'b100000: alucontrol = 3'b010;
                    6'b100010: alucontrol = 3'b110;
                    6'b100100: alucontrol = 3'b000;
                    6'b100101: alucontrol = 3'b001;
                    6'b101010: alucontrol = 3'b111;
                    default:   alucontrol = 3'b010;
                endcase
            end
        endcase
    end
endmodule
module hazard_unit(
    input      [4:0] rsD, rtD,
    input      [4:0] rsE, rtE,
    input      [4:0] writeregE, writeregM, writeregW,
    input            branchD,
    input            memtoregE, memtoregM,
    input            regwriteE, regwriteM, regwriteW,
    output reg [1:0] forwardAE, forwardBE,
    output           forwardAD, forwardBD,
    output           stallF, stallD, flushE
);
    wire lwstall, branchstall;
    always @(*) begin
        if ((rsE != 5'b0) && (rsE == writeregM) && regwriteM)
            forwardAE = 2'b10;
        else if ((rsE != 5'b0) && (rsE == writeregW) && regwriteW)
            forwardAE = 2'b01;
        else
            forwardAE = 2'b00;
        if ((rtE != 5'b0) && (rtE == writeregM) && regwriteM)
            forwardBE = 2'b10;
        else if ((rtE != 5'b0) && (rtE == writeregW) && regwriteW)
            forwardBE = 2'b01;
        else
            forwardBE = 2'b00;
    end
    assign forwardAD = (rsD != 5'b0) && (rsD == writeregM) && regwriteM;
    assign forwardBD = (rtD != 5'b0) && (rtD == writeregM) && regwriteM;
    assign lwstall = ((rsD == rtE) || (rtD == rtE)) && memtoregE;
    assign branchstall = (branchD && regwriteE && (writeregE == rsD || writeregE == rtD)) ||
                          (branchD && memtoregM && (writeregM == rsD || writeregM == rtD));
    assign stallF = lwstall || branchstall;
    assign stallD = lwstall || branchstall;
    assign flushE = lwstall || branchstall;
endmodule
module datapath(
    input         clk,
    input         reset,
    output [31:0] pcF,
    input  [31:0] instrF,
    output [31:0] aluoutM,
    output [31:0] writedataM,
    input  [31:0] readdataM,
    output        memwriteM
);
    wire [5:0] opD, functD;
    wire       regwriteD, regdstD, alusrcD, branchD, memwriteD, memtoregD;
    wire [2:0] alucontrolD;
    assign opD    = instrD[31:26];
    assign functD = instrD[5:0];
    controller c(
        .op         (opD),
        .funct      (functD),
        .regwrite   (regwriteD),
        .regdst     (regdstD),
        .alusrc     (alusrcD),
        .branch     (branchD),
        .memwrite   (memwriteD),
        .memtoreg   (memtoregD),
        .alucontrol (alucontrolD)
    );
    wire [1:0] forwardAE, forwardBE;
    wire       forwardAD, forwardBD;
    wire       stallF, stallD, flushE;
    hazard_unit hu(
        .rsD        (instrD[25:21]),
        .rtD        (instrD[20:16]),
        .rsE        (rsE),
        .rtE        (rtE),
        .writeregE  (writeregE),
        .writeregM  (writeregM),
        .writeregW  (writeregW),
        .branchD    (branchD),
        .memtoregE  (memtoregE),
        .memtoregM  (memtoregM),
        .regwriteE  (regwriteE),
        .regwriteM  (regwriteM),
        .regwriteW  (regwriteW),
        .forwardAE  (forwardAE),
        .forwardBE  (forwardBE),
        .forwardAD  (forwardAD),
        .forwardBD  (forwardBD),
        .stallF     (stallF),
        .stallD     (stallD),
        .flushE     (flushE)
    );
    wire [31:0] pcnext, pcplus4F;
    mux2 #(32) pcmux(.d0(pcplus4F), .d1(pcbranchD), .s(pcsrcD), .y(pcnext));
    flopenr #(32) pcreg(.clk(clk), .reset(reset), .en(~stallF), .d(pcnext), .q(pcF));
    assign pcplus4F = pcF + 32'd4;
    wire [31:0] instrD, pcplus4D;
    wire [63:0] fd_d, fd_q;
    assign fd_d = {pcplus4F, instrF};
    flopenrc #(64) fd_reg(.clk(clk), .reset(reset), .en(~stallD), .clear(pcsrcD), .d(fd_d), .q(fd_q));
    assign {pcplus4D, instrD} = fd_q;
    wire [31:0] rd1D, rd2D;
    wire [31:0] signimmD, signimmshD;
    wire [31:0] srcAD, srcBD;
    wire [31:0] pcbranchD;
    wire        equalD, pcsrcD;
    reg_file rf(
        .clk     (clk),
        .w_en3   (regwriteW),
        .addr_1  (instrD[25:21]),
        .addr_2  (instrD[20:16]),
        .addr_3  (writeregW),
        .w_data3 (resultW),
        .r_data1 (rd1D),
        .r_data2 (rd2D)
    );
    sign_extension se(.a(instrD[15:0]), .y(signimmD));
    assign signimmshD = {signimmD[29:0], 2'b00};
    assign pcbranchD  = pcplus4D + signimmshD;
    mux2 #(32) fwdamux(.d0(rd1D), .d1(aluoutM), .s(forwardAD), .y(srcAD));
    mux2 #(32) fwdbmux(.d0(rd2D), .d1(aluoutM), .s(forwardBD), .y(srcBD));
    assign equalD = (srcAD == srcBD);
    assign pcsrcD = branchD & equalD;
    wire [119:0] de_d, de_q;
    assign de_d = {regwriteD, memtoregD, memwriteD, alusrcD, regdstD, branchD,
                    alucontrolD, rd1D, rd2D, signimmD,
                    instrD[25:21], instrD[20:16], instrD[15:11]};
    flopr_clr #(120) de_reg(.clk(clk), .reset(reset), .clear(flushE), .d(de_d), .q(de_q));
    wire       regwriteE, memtoregE, memwriteE, alusrcE, regdstE, branchE_unused;
    wire [2:0] alucontrolE;
    wire [31:0] rd1E, rd2E, signimmE;
    wire [4:0]  rsE, rtE, rdE;
    assign {regwriteE, memtoregE, memwriteE, alusrcE, regdstE, branchE_unused,
            alucontrolE, rd1E, rd2E, signimmE,
            rsE, rtE, rdE} = de_q;
    wire [31:0] srcAE, srcBE, aluoutE, writedataE;
    wire [4:0]  writeregE;
    mux3 #(32) fwdaemux(.d0(rd1E), .d1(resultW), .d2(aluoutM), .s(forwardAE), .y(srcAE));
    mux3 #(32) fwdbemux(.d0(rd2E), .d1(resultW), .d2(aluoutM), .s(forwardBE), .y(writedataE));
    mux2 #(32) srcbmux(.d0(writedataE), .d1(signimmE), .s(alusrcE), .y(srcBE));
    alu alu_inst(.a(srcAE), .b(srcBE), .alucontrol(alucontrolE), .result(aluoutE), .zero());
    mux2 #(5) writeregmux(.d0(rtE), .d1(rdE), .s(regdstE), .y(writeregE));
    wire [71:0] em_d, em_q;
    assign em_d = {regwriteE, memtoregE, memwriteE, aluoutE, writedataE, writeregE};
    flopr #(72) em_reg(.clk(clk), .reset(reset), .d(em_d), .q(em_q));
    wire        regwriteM, memtoregM;
    wire [4:0]  writeregM;
    assign {regwriteM, memtoregM, memwriteM, aluoutM, writedataM, writeregM} = em_q;
    wire [70:0] mw_d, mw_q;
    assign mw_d = {regwriteM, memtoregM, aluoutM, readdataM, writeregM};
    flopr #(71) mw_reg(.clk(clk), .reset(reset), .d(mw_d), .q(mw_q));
    wire        regwriteW, memtoregW;
    wire [31:0] aluoutW, readdataW;
    wire [4:0]  writeregW;
    assign {regwriteW, memtoregW, aluoutW, readdataW, writeregW} = mw_q;
    wire [31:0] resultW;
    mux2 #(32) resmux(.d0(aluoutW), .d1(readdataW), .s(memtoregW), .y(resultW));
endmodule
module reg_file(
    input         clk,
    input         w_en3,
    input  [4:0]  addr_1,
    input  [4:0]  addr_2,
    input  [4:0]  addr_3,
    input  [31:0] w_data3,
    output [31:0] r_data1,
    output [31:0] r_data2
);
    reg [31:0] rf[31:0];
    always @(negedge clk) begin
        if (w_en3)
            rf[addr_3] <= w_data3;
    end
    assign r_data1 = (addr_1 == 5'b0) ? 32'b0 : rf[addr_1];
    assign r_data2 = (addr_2 == 5'b0) ? 32'b0 : rf[addr_2];
endmodule
module alu(
    input [31:0] a,
    input [31:0] b,
    input [2:0]alucontrol,
    output reg [31:0]result,
    output zero
    );
    assign zero = (result == 32'b0);
    always@(*)begin
    case(alucontrol)
    3'b000:result=a&b;
    3'b001:result=a|b;
    3'b010:result=a+b;
    3'b110:result=a-b;
    3'b111:result=($signed(a)<$signed(b))? 32'd1:32'd0;
    default: result = 32'b0;
    endcase
    end
endmodule
 module sign_extension(
    input [15:0] a,
    output [31:0] y
    );
   assign y = {{16{a[15]}}, a};
endmodule
module mux3 #(parameter WIDTH = 32) (
    input      [WIDTH-1:0] d0,
    input      [WIDTH-1:0] d1,
    input      [WIDTH-1:0] d2,
    input      [1:0]       s,
    output reg [WIDTH-1:0] y
);
    always @(*) begin
        case (s)
            2'b00: y = d0;
            2'b01: y = d1;
            2'b10: y = d2;
            default: y = d0;
        endcase
    end
endmodule
module flopenr #(parameter WIDTH = 32) (
    input                   clk,
    input                   reset,
    input                   en,
    input      [WIDTH-1:0]  d,
    output reg [WIDTH-1:0]  q
);
    always @(posedge clk) begin
        if (reset)
            q <= {WIDTH{1'b0}};
        else if (en)
            q <= d;
    end
endmodule
module mux2 #(parameter WIDTH = 8) (
    input  wire [WIDTH-1:0] d0,
    input  wire [WIDTH-1:0] d1,
    input  wire             s,
    output wire [WIDTH-1:0] y
);
    assign y = s ? d1 : d0;
endmodule
module flopr#(parameter width=32)(
    input clk,
    input reset,
    input wire [width-1:0]d,
    output reg [width-1:0]q
    );
    always@(posedge clk)begin
       if (reset)begin
           q <=  {width{1'b0}};
       end else begin
       q<=d;
       end
    end   
endmodule
module flopenrc #(parameter WIDTH = 32) (
    input                   clk,
    input                   reset,
    input                   en,
    input                   clear,
    input      [WIDTH-1:0]  d,
    output reg [WIDTH-1:0]  q
);
    always @(posedge clk) begin
        if (reset)
            q <= {WIDTH{1'b0}};
        else if (clear)
            q <= {WIDTH{1'b0}};
        else if (en)
            q <= d;
    end
endmodule
module flopr_clr #(parameter WIDTH = 32) (
    input                   clk,
    input                   reset,
    input                   clear,
    input      [WIDTH-1:0]  d,
    output reg [WIDTH-1:0]  q
);
    always @(posedge clk) begin
        if (reset)
            q <= {WIDTH{1'b0}};
        else if (clear)
            q <= {WIDTH{1'b0}};
        else
            q <= d;
    end
endmodule
