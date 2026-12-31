// support  CL=2 BL=1 or 2.

module sdram_32MB_16bit #(
  parameter bit WIDE    = 1'b0,
  parameter bit CHIP_ID = 1'b0,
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
  input [ 1:0] dqm,
  inout [15:0] dq
);
  import "DPI-C" function shortint unsigned sdram_read(input int unsigned addr);
  import "DPI-C" function void sdram_write(input int unsigned addr, input shortint unsigned data, input byte unsigned dqm);

  localparam CMD_LOAD_MODE = 4'b0000;
  localparam CMD_ACTIVE    = 4'b0011;
  localparam CMD_READ      = 4'b0101;
  localparam CMD_WRITE     = 4'b0100;
  localparam CL = 2;
  reg [12:0] mode_reg;
  wire [1:0] BL = 2'd1 << mode_reg[2:0];

  typedef enum [1:0] { s_idle, s_read, s_write } state_t;
  state_t state;
  reg [1:0]  counter;
  reg [12:0] active_row_q [0:3];
  reg [1:0]  bank_q;
  reg [8:0]  col_q;
  reg [15:0] dout;
  reg        douten;

  wire [3:0] cmd = {cs, ras, cas, we};
  // Accept the next READ while returning the last beat.
  wire read_accept = cmd == CMD_READ &&
                     (state == s_idle || (state == s_read && counter == CL + BL - 1));
  reg [31:0] addr, addr_q;

  always @(*) begin
    if (WIDE) begin
      addr   = {5'b0, RANK_ID, active_row_q[ba],     ba,     a[8:0], CHIP_ID, 1'b0};
      addr_q = {5'b0, RANK_ID, active_row_q[bank_q], bank_q, col_q,  CHIP_ID, 1'b0};
    end else begin
      addr   = {7'b0, active_row_q[ba],     ba,     a[8:0], 1'b0};
      addr_q = {7'b0, active_row_q[bank_q], bank_q, col_q,  1'b0};
    end

    if (state == s_write || (state == s_read && counter > CL)) begin
      if (WIDE) addr_q[2] = ~col_q[0];
      else      addr_q[1] = ~col_q[0];
    end
  end

  always @(posedge clk) begin
    if (cke && cmd == CMD_LOAD_MODE) mode_reg <= a;
    if (cke && cmd == CMD_ACTIVE)    active_row_q[ba] <= a;
    if (cke && (read_accept || (state == s_idle && cmd == CMD_WRITE))) begin
      bank_q <= ba;
      col_q  <= a[8:0];
    end
  end

  always @(posedge clk) begin
    if (!cke) state <= s_idle;
    else begin
      case (state)
        s_idle: case (cmd)
          CMD_READ:  state <= s_read;
          CMD_WRITE: if (BL == 2) state <= s_write;
          default:   state <= s_idle;
        endcase
        s_read:  if (counter == CL + BL - 1 && !read_accept) state <= s_idle;
        s_write: state <= s_idle;
        default: state <= s_idle;
      endcase
    end
  end

  always @(posedge clk) begin
    if (!cke) counter <= '0;
    else if (read_accept) counter <= 2'd1;
    else if (state == s_idle && cmd == CMD_WRITE && BL == 2) counter <= 2'd1;
    else if (state == s_read && counter < CL + BL - 1) counter <= counter + 1'b1;
    else counter <= '0;
  end

  // BL=2
  // CLK      T0      T1      T2      T3      T4
  // CMD      READ    NOP     NOP     NOP     NOP
  // state    s_idle  s_read  s_read  s_read  s_idle
  // counter  0       1       2       3       0
  // DQ       Z       Z       D0      D1      Z
  always @(posedge clk) begin
    if (cke && state == s_read && counter >= CL) dout <= sdram_read(addr_q);
  end

  // BL=2
  // CLK        T0      T1      T2
  // CMD        WRITE   NOP     NOP
  // state      s_idle  s_write s_idle
  // counter    0       1       0
  // DQ         D0      D1      Z
  always @(posedge clk) begin
    if (cke && state == s_idle && cmd == CMD_WRITE) sdram_write(addr, dq, {6'b0, dqm});
    else if (cke && state == s_write)               sdram_write(addr_q, dq, {6'b0, dqm});
  end

  always @(posedge clk) begin
    douten <= cke && state == s_read && counter >= CL;
  end

  assign dq = douten ? dout : 16'bz;

endmodule
