module sdram_64MB_32bit #(
  parameter bit RANK_ID = 1'b0
) (
  input        clk,
  input        cke,
  input        cs,
  input        ras,
  input        cas,
  input        we,
  input [12:0] a,
  input [ 1:0] ba,
  input [ 3:0] dqm,
  inout [31:0] dq
);

  sdram_32MB_16bit #(.WIDE(1'b1), .RANK_ID(RANK_ID), .CHIP_ID(1'b0)) chip1 (
    .clk (clk),
    .cke (cke),
    .cs  (cs),
    .ras (ras),
    .cas (cas),
    .we  (we),
    .a   (a),
    .ba  (ba),
    .dqm (dqm[1:0]),
    .dq  (dq[15:0])
  );

  sdram_32MB_16bit #(.WIDE(1'b1), .RANK_ID(RANK_ID), .CHIP_ID(1'b1)) chip2 (
    .clk (clk),
    .cke (cke),
    .cs  (cs),
    .ras (ras),
    .cas (cas),
    .we  (we),
    .a   (a),
    .ba  (ba),
    .dqm (dqm[3:2]),
    .dq  (dq[31:16])
  );

endmodule
