module psram(
  input sck,
  input ce_n,
  inout [3:0] dio
);
  import "DPI-C" function int unsigned psram_read(input int unsigned addr);
  import "DPI-C" function void psram_write(input int unsigned addr, input byte unsigned data);

  localparam [7:0] CMD_READ = 8'heb, CMD_WRITE = 8'h38;
  typedef enum [2:0] { cmd_t, addr_t, dummy_t, read_t, write_t, done_t } state_t;
  state_t    state;
  reg [2:0]  counter;
  reg [7:0]  cmd;
  reg [23:0] addr;
  reg [3:0]  wdata_hi;
  reg [31:0] dout;
  reg        douten;

  // Fetch on the last dummy rising edge.
  wire ren = !ce_n && state == dummy_t && counter == 3'd5;
  wire wen = !ce_n && state == write_t && counter[0];
  reg [31:0] rdata;

  always @(posedge sck) begin
    if (ren) rdata <= psram_read({8'b0, addr});
    if (wen) psram_write({8'b0, addr}, {wdata_hi, dio});
  end

  always @(posedge sck or posedge ce_n) begin
    if (ce_n) state <= cmd_t;
    else begin
      case (state)
        cmd_t: if (counter == 3'd7) state <= addr_t;
        addr_t: if (counter == 3'd5) begin
          case (cmd)
            CMD_READ:  state <= dummy_t;
            CMD_WRITE: state <= write_t;
            default:   $fatal(1, "Unsupported PSRAM command: %02x", cmd);
          endcase
        end
        dummy_t: if (counter == 3'd5) state <= read_t;
        read_t, write_t: if (counter == 3'd7) state <= done_t;
        default: state <= done_t;
      endcase
    end
  end
   
  always @(posedge sck or posedge ce_n) begin
    if (ce_n) counter <= 3'd0;
    else begin
      case (state)
        cmd_t, read_t, write_t: counter <= (counter == 3'd7) ? 3'd0 : counter + 3'd1;
        addr_t, dummy_t:        counter <= (counter == 3'd5) ? 3'd0 : counter + 3'd1;
        default:                counter <= 3'd0;
      endcase
    end
  end

  // CMD: 1 bit per SCK cycle on dio[0], 8 cycles total.
  always @(posedge sck or posedge ce_n) begin
    if (ce_n) cmd <= 8'd0;
    else if (state == cmd_t) cmd <= {cmd[6:0], dio[0]};
  end

  always @(posedge sck or posedge ce_n) begin
    if (ce_n) addr <= 24'd0;
    else if (state == addr_t) addr <= {addr[19:0], dio};
    else if (wen) addr <= addr + 24'd1;
  end

  always @(posedge sck) begin
    if (!ce_n && state == write_t && !counter[0]) wdata_hi <= dio;
  end

  wire [31:0] data_bswap = {rdata[7:0], rdata[15:8], rdata[23:16], rdata[31:24]}; // Low-address byte first
  always @(negedge sck or posedge ce_n) begin
    if (ce_n) douten <= 1'b0; 
    else begin
      douten <= (state == read_t);
      if (state == read_t)
        dout <= (counter == 3'd0) ? data_bswap : (dout << 4); // shit register
    end
  end

  assign dio = douten ? dout[31:28] : 4'bz; 
endmodule
