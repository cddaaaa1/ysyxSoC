module gpio_top_apb(
  input         clock,
  input         reset,
  input  [31:0] in_paddr,
  input         in_psel,
  input         in_penable,
  input  [2:0]  in_pprot,
  input         in_pwrite,
  input  [31:0] in_pwdata,
  input  [3:0]  in_pstrb,
  output        in_pready,
  output [31:0] in_prdata,
  output        in_pslverr,

  output [15:0] gpio_out,     // LD15 ~ LD0
  input  [15:0] gpio_in,      // SW15 ~ SW0
  output [7:0]  gpio_seg_0,   // segment 0
  output [7:0]  gpio_seg_1,
  output [7:0]  gpio_seg_2,
  output [7:0]  gpio_seg_3,
  output [7:0]  gpio_seg_4,
  output [7:0]  gpio_seg_5,
  output [7:0]  gpio_seg_6,
  output [7:0]  gpio_seg_7
);
  // gpio_regs[0] LED
  // gpio_regs[1] SW 
  // gpio_regs[2] segment 
  // gpio_regs[3] not used 
  reg [31:0] gpio_regs [3:0];  

  wire wen;
  wire ren;

  assign wen = in_psel && in_penable && in_pwrite;
  assign ren = in_psel && in_penable && !in_pwrite;
  wire [1:0]  reg_idx = in_paddr[3:2];

  always @(posedge clock) begin
    if (reset) begin
      gpio_regs[0] <= 32'b0;
      gpio_regs[1] <= 32'b0;
      gpio_regs[2] <= 32'b0;
      gpio_regs[3] <= 32'b0;
    end else if (wen) begin
      if (in_pstrb[0]) gpio_regs[reg_idx][7:0]   <= in_pwdata[7:0];
      if (in_pstrb[1]) gpio_regs[reg_idx][15:8]  <= in_pwdata[15:8];
      if (in_pstrb[2]) gpio_regs[reg_idx][23:16] <= in_pwdata[23:16];
      if (in_pstrb[3]) gpio_regs[reg_idx][31:24] <= in_pwdata[31:24];
    end
  end

  wire [31:0] rdata = (reg_idx == 2'd1) ? {16'b0, gpio_in} : gpio_regs[reg_idx];

  assign gpio_out = gpio_regs[0][15:0];
  assign in_prdata  = ren ? rdata : 32'b0;
  assign in_pready =  in_psel && in_penable;
  assign in_pslverr = 1'b0;

  assign gpio_seg_0 = ~seg(gpio_regs[2][3:0]);
  assign gpio_seg_1 = ~seg(gpio_regs[2][7:4]);
  assign gpio_seg_2 = ~seg(gpio_regs[2][11:8]);
  assign gpio_seg_3 = ~seg(gpio_regs[2][15:12]);
  assign gpio_seg_4 = ~seg(gpio_regs[2][19:16]);
  assign gpio_seg_5 = ~seg(gpio_regs[2][23:20]);
  assign gpio_seg_6 = ~seg(gpio_regs[2][27:24]);
  assign gpio_seg_7 = ~seg(gpio_regs[2][31:28]);


  function [7:0] seg(input [3:0] num);
    case (num)
      4'h0: seg = 8'b1111_1100;
      4'h1: seg = 8'b0110_0000;
      4'h2: seg = 8'b1101_1010;
      4'h3: seg = 8'b1111_0010;
      4'h4: seg = 8'b0110_0110;
      4'h5: seg = 8'b1011_0110;
      4'h6: seg = 8'b1011_1110;
      4'h7: seg = 8'b1110_0000;
      4'h8: seg = 8'b1111_1110;
      4'h9: seg = 8'b1111_0110;
      4'hA: seg = 8'b1110_1110;
      4'hB: seg = 8'b0011_1110;
      4'hC: seg = 8'b1001_1100;
      4'hD: seg = 8'b0111_1010;
      4'hE: seg = 8'b1001_1110;
      4'hF: seg = 8'b1000_1110;
    endcase
  endfunction

endmodule
