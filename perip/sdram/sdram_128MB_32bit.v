module sdram_128MB_32bit(
  input        clk,
  input        cke,
  input [ 1:0] cs,
  input        ras,
  input        cas,
  input        we,
  input [12:0] a,
  input [ 1:0] ba,
  input [ 3:0] dqm,
  inout [31:0] dq
);

  sdram_64MB_32bit #(.RANK_ID(1'b0)) rank0 (
    .clk (clk),
    .cke (cke),
    .cs  (cs[0]),
    .ras (ras),
    .cas (cas),
    .we  (we),
    .a   (a),
    .ba  (ba),
    .dqm (dqm),
    .dq  (dq)
  );

  sdram_64MB_32bit #(.RANK_ID(1'b1)) rank1 (
    .clk (clk),
    .cke (cke),
    .cs  (cs[1]),
    .ras (ras),
    .cas (cas),
    .we  (we),
    .a   (a),
    .ba  (ba),
    .dqm (dqm),
    .dq  (dq)
  );

endmodule
