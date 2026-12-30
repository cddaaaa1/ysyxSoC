// Currently assume CL=2 BL=2 

module sdram(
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

  localparam CMD_ACTIVE = 4'b0011;
  localparam CMD_READ   = 4'b0101;
  localparam CMD_WRITE  = 4'b0100;
  localparam CL = 2;
  localparam BL = 2;

  typedef enum [1:0] { s_idle, s_read, s_write } state_t;
  state_t state;
  reg [1:0]  counter;
  reg [12:0] active_row_q [0:3];
  reg [1:0]  bank_q;
  reg [8:0]  col_q;
  reg [15:0] dout;
  reg        douten;

  wire [3:0]  cmd       = {cs, ras, cas, we};
  wire [31:0] addr      = {7'b0, active_row_q[ba],     ba,     a[8:0], 1'b0};
  wire [31:0] addr_q    = {7'b0, active_row_q[bank_q], bank_q, col_q,  1'b0};

  always @(posedge clk) begin
    if (cke && cmd == CMD_ACTIVE) active_row_q[ba] <= a;
    if (cke && state == s_idle && (cmd == CMD_READ || cmd == CMD_WRITE)) begin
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
          CMD_WRITE: state <= s_write;
          default:   state <= s_idle;
        endcase
        s_read:  if (counter == CL + BL - 1) state <= s_idle;
        s_write: state <= s_idle;
        default: state <= s_idle;
      endcase
    end
  end

  always @(posedge clk) begin
    if (!cke) counter <= '0;
    else if (state == s_idle && cmd == CMD_READ) counter <= counter + 1'b1;
    else if (state == s_read && counter < CL + BL - 1) counter <= counter + 1'b1;
    else counter <= '0;
  end

  // CLK      T0      T1      T2      T3      T4
  // CMD      READ    NOP     NOP     NOP     NOP
  // state    s_idle  s_read  s_read  s_read  s_idle
  // counter  0       1       2       3       0
  // DQ       Z       Z       D0      D1      Z
  always @(posedge clk) begin
    if (cke && state == s_read) begin
      if (counter == CL) dout <= sdram_read(addr_q);
      else if (counter == CL + 1) dout <= sdram_read(addr_q + 32'd2);
    end
  end

  always @(posedge clk) begin
    if (!cke) douten <= 1'b0;
    else if (state == s_read && counter >= CL) douten <= 1'b1;
    else douten <= 1'b0;
  end

  // CLK        T0      T1      T2
  // CMD        WRITE   NOP     NOP
  // state      s_idle s_write  s_idle
  // DQ         D0      D1      Z
  always @(posedge clk) begin
    if (cke && state == s_idle && cmd == CMD_WRITE)  sdram_write(addr, dq, {6'b0, dqm});
    else if (cke && state == s_write)                sdram_write(addr_q + 32'd2, dq, {6'b0, dqm});
  end

  assign dq = douten ? dout : 16'bz;
endmodule
