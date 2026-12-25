package ysyx

import chisel3._
import chisel3.util._

import freechips.rocketchip.amba.apb._
import org.chipsalliance.cde.config.Parameters
import freechips.rocketchip.diplomacy._
import freechips.rocketchip.util._

class SPIIO(val ssWidth: Int = 8) extends Bundle {
  val sck = Output(Bool())
  val ss = Output(UInt(ssWidth.W))
  val mosi = Output(Bool())
  val miso = Input(Bool())
}

class spi_top_apb extends BlackBox {
  val io = IO(new Bundle {
    val clock = Input(Clock())
    val reset = Input(Reset())
    val in = Flipped(new APBBundle(APBBundleParameters(addrBits = 32, dataBits = 32)))
    val spi = new SPIIO
    val spi_irq_out = Output(Bool())
  })
}

class flash extends BlackBox {
  val io = IO(Flipped(new SPIIO(1)))
}

class APBSPI(address: Seq[AddressSet])(implicit p: Parameters) extends LazyModule {
  val node = APBSlaveNode(Seq(APBSlavePortParameters(
    Seq(APBSlaveParameters(
      address       = address,
      executable    = true,
      supportsRead  = true,
      supportsWrite = true)),
    beatBytes  = 4)))

  lazy val module = new Impl
  class Impl extends LazyModuleImp(this) {
    val (in, _) = node.in(0)
    val spi_bundle = IO(new SPIIO)

    val mspi = Module(new spi_top_apb)
    mspi.io.clock := clock
    mspi.io.reset := reset
    spi_bundle <> mspi.io.spi

    val is_spi       = in.psel && in.paddr >= "h10001000".U && in.paddr <= "h10001fff".U
    val is_flash_xip = in.psel && in.paddr >= "h30000000".U && in.paddr <= "h3fffffff".U

    val flash_xip_in = Wire(chiselTypeOf(in))
    flash_xip_in := 0.U.asTypeOf(chiselTypeOf(in))

    // Connect only the APB request signals.
    mspi.io.in :<= 0.U.asTypeOf(chiselTypeOf(in))
    when (is_spi) {
      mspi.io.in :<= in
    }.elsewhen (is_flash_xip) {
      mspi.io.in :<= flash_xip_in
    }

    val s_idle :: s_tx0 :: s_tx1 :: s_ctrl :: s_divider :: s_ss :: s_start :: s_wait :: s_rx :: Nil = Enum(9)

    val state   = RegInit(s_idle)
    val penable = RegInit(false.B)
    val ctrl    = "b1_1_0_1_0_0_0_1000000".U
    val go      = 8

    flash_xip_in.psel    := state =/= s_idle
    flash_xip_in.penable := penable
    flash_xip_in.pwrite  := state =/= s_idle && state =/= s_wait && state =/= s_rx
    flash_xip_in.pstrb   := Mux(flash_xip_in.pwrite, "b1111".U, 0.U)
    val fire = flash_xip_in.psel && flash_xip_in.penable && mspi.io.in.pready
    penable := flash_xip_in.psel && !fire

    switch(state) {
      is(s_idle) {
        state := Mux(is_flash_xip && in.penable && !in.pwrite, s_tx0, s_idle)
      }
      is(s_tx0) {
        flash_xip_in.paddr  := "h00".U
        flash_xip_in.pwdata := 0.U
        state := Mux(fire, s_tx1, s_tx0)
      }
      is(s_tx1) {
        flash_xip_in.paddr  := "h04".U
        flash_xip_in.pwdata := Cat("h03".U(8.W), in.paddr(23, 2), 0.U(2.W))
        state := Mux(fire, s_ctrl, s_tx1)
      }
      is(s_ctrl) {
        flash_xip_in.paddr  := "h10".U
        flash_xip_in.pwdata := "b1_1_0_1_0_0_0_1000000".U
        state := Mux(fire, s_divider, s_ctrl)
      }
      is(s_divider) {
        flash_xip_in.paddr  := "h14".U
        flash_xip_in.pwdata := 1.U
        state := Mux(fire, s_ss, s_divider)
      }
      is(s_ss) {
        flash_xip_in.paddr  := "h18".U
        flash_xip_in.pwdata := 1.U
        state := Mux(fire, s_start, s_ss)
      }
      is(s_start) {
        flash_xip_in.paddr  := "h10".U
        flash_xip_in.pwdata := "b1_1_0_1_0_1_0_1000000".U
        state := Mux(fire, s_wait, s_start)
      }
      is(s_wait) {
        flash_xip_in.paddr := "h10".U
        state := Mux(fire && !mspi.io.in.prdata(go), s_rx, s_wait)
      }
      is(s_rx) {
        flash_xip_in.paddr := "h00".U
        state := Mux(fire, s_idle, s_rx)
      }
    }

    val rx = mspi.io.in.prdata
    val xip_data = Cat(rx(7, 0), rx(15, 8), rx(23, 16), rx(31, 24))
    val xip_ready = state === s_rx && fire
    val xip_error = is_flash_xip && in.penable && in.pwrite
    in.pready  := Mux(is_spi, mspi.io.in.pready,  xip_ready || xip_error)
    in.pslverr := Mux(is_spi, mspi.io.in.pslverr, xip_error)
    in.prdata  := Mux(is_spi, mspi.io.in.prdata,  xip_data)
  }
}
