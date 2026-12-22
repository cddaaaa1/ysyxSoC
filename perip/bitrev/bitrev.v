// SPI mode 1:TX_NEG=0, RX_NEG=1,  transmit on posedge, sample on negedge.
module bitrev (
  input  sck,
  input  ss,
  input  mosi,
  output miso
);
  reg [3:0] counter;
  reg [7:0] shift_reg;
  reg       miso_reg;

  always @(negedge sck or posedge ss) begin
    if (ss) begin
      counter <= 4'b0;
    end else begin
      counter <= counter + 1'b1;
    end
  end

  always @(negedge sck or posedge ss) begin
    if (ss) begin
      shift_reg <= 8'b0;
    end else if (!counter[3]) begin  // counter < 8 
      shift_reg <= {shift_reg[6:0], mosi};  
    end else begin
      shift_reg <= shift_reg >> 1;
    end
  end

  always @(posedge sck or posedge ss) begin
    if (ss) begin
      miso_reg <= 1'b1;
    end else begin
      miso_reg <= counter[3] ? shift_reg[0] : 1'b1;
    end
  end

  assign miso = miso_reg;
endmodule
