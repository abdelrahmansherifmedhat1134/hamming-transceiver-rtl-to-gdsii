// =====================================================================
//  tb_rx.v : self-checking testbench for the Hamming (15,11) RX block
//  DUT     : rx_limit2.v  (module rx)
//
//  Checking method
//    The expected outputs come from the stimulus itself (ground truth),
//    not from a copy of the RTL: every word the TB sends is tagged with
//    what the RX must do in that cycle (valid / error / data). The RX
//    outputs are Mealy (combinational), so they are sampled 4 ns after
//    the word is applied, i.e. before the next rising edge.
//
//  Test groups
//    T1  directed spec cases (Part II list + corner cases)
//    T2  exhaustive payload sweep: all 2048 payloads, back-to-back
//    T3  exhaustive 1-bit errors: every position in header and payload
//    T4  exhaustive 2-bit errors: every pair in header and payload
//    T5  exhaustive idle noise (1 and 2 bits) followed by a header
//    T6  reset in the middle of a packet
//    T7  constrained-random traffic (gaps 0-3, <=2 bit errors anywhere)
//    T8  out-of-model (3-bit header error): documents known behaviour
// =====================================================================
`timescale 1ns/1ps
module tb_rx;

  reg         clk = 1'b0, rst_n = 1'b0;
  reg  [14:0] Rx_link_in = 15'h0000;
  wire [10:0] Rx_data;
  wire        Rx_valid, Rx_error;

  rx dut (.clk(clk), .rst_n(rst_n), .Rx_link_in(Rx_link_in),
          .Rx_data(Rx_data), .Rx_valid(Rx_valid), .Rx_error(Rx_error));

  always #5 clk = ~clk;                         // 100 MHz

  localparam [10:0] HDR = 11'h7EB;

  integer seed    = 32'd2026;
  integer n_chk   = 0, n_fail = 0, grp_fail = 0, grp_chk = 0;
  integer cycle   = 0;
  integer vec_fd, trace_fd;
  integer i, j, n, gap;

  // ---------------- reference encoder (spec equations) ----------------
  function [14:0] enc (input [10:0] D);
    reg [3:0] p;
    begin
      p[3] = D[0]^D[1]^D[2]^D[4]^D[6]^D[7]^D[10];
      p[2] = D[2]^D[3]^D[4]^D[5]^D[7]^D[9]^D[10];
      p[1] = D[1]^D[2]^D[3]^D[4]^D[6]^D[8]^D[9];
      p[0] = D[0]^D[1]^D[2]^D[3]^D[5]^D[7]^D[8];
      enc  = {D, p};
    end
  endfunction

  // flip nb distinct random bit positions of w
  function [14:0] flip_rand (input [14:0] w, input integer nb);
    reg [14:0] m; integer pos;
    begin
      m = 15'h0000;
      while (nb > 0) begin
        pos = {$random(seed)} % 15;
        if (!m[pos]) begin m[pos] = 1'b1; nb = nb - 1; end
      end
      flip_rand = w ^ m;
    end
  endfunction

  // ---------------- drive one word and check it ----------------
  // ev/ee : expected Rx_valid / Rx_error in this cycle
  // ed    : expected Rx_data (checked only when chkd = 1)
  task send (input [14:0] w, input ev, input ee, input [10:0] ed, input chkd);
    begin
      @(negedge clk);
      Rx_link_in = w;
      #4;
      cycle   = cycle + 1;
      n_chk   = n_chk + 1;  grp_chk = grp_chk + 1;
      $fdisplay(vec_fd, "%04h %0d %0d %03h", w, Rx_valid, Rx_error, Rx_data);
      if (cycle <= 60)
        $fdisplay(trace_fd, "%0d %04h %0d %0d %03h", cycle, w, Rx_valid, Rx_error, Rx_data);
      if (Rx_valid !== ev || Rx_error !== ee || (chkd && Rx_data !== ed)) begin
        n_fail = n_fail + 1;  grp_fail = grp_fail + 1;
        if (grp_fail <= 5)
          $display("  MISMATCH @cycle %0d link=%04h : valid=%b(exp %b) error=%b(exp %b) data=%03h(exp %03h)",
                   cycle, w, Rx_valid, ev, Rx_error, ee, Rx_data, ed);
      end
    end
  endtask

  task idle (input integer k);
    integer t; begin for (t = 0; t < k; t = t + 1) send(15'h0000, 0, 0, 0, 0); end
  endtask

  // idle word hit by a given error mask -> must raise error, nothing else
  task idle_noise (input [14:0] mask);
    begin send(mask, 0, 1, 0, 0); end
  endtask

  // one packet; hm / pm are error masks for header / payload (<=2 bits)
  task packet (input [10:0] pay, input [14:0] hm, input [14:0] pm);
    begin
      if (hm == 0) begin
        send(enc(HDR), 1, 0, 0, 0);                          // header accepted
        if (pm == 0) send(enc(pay),      1, 0, pay, 1);       // payload delivered
        else         send(enc(pay) ^ pm, 0, 1, 0,   0);       // payload error
      end else begin
        send(enc(HDR) ^ hm, 0, 1, 0, 0);                      // header error
        send(enc(pay) ^ pm, 0, 0, 0, 0);                      // payload discarded
      end
    end
  endtask

  task group_start (input [8*48-1:0] name);
    begin grp_fail = 0; grp_chk = 0; $display("%0s", name); end
  endtask
  task group_end;
    begin $display("  -> %0d checks, %0d failures : %s", grp_chk, grp_fail, grp_fail ? "FAIL" : "PASS"); end
  endtask

  // =====================================================================
  initial begin
    vec_fd   = $fopen("rx_vectors.txt", "w");   // for MATLAB comparison
    trace_fd = $fopen("rx_trace.txt",   "w");   // first 60 cycles, for waveforms
    $dumpfile("tb_rx.vcd"); $dumpvars(0, tb_rx);

    #12 rst_n = 1'b1;
    idle(2);

    // ---------------- T1: directed ----------------
    group_start("T1 directed spec cases");
    packet(11'h155, 0, 0);                         idle(1);   // clean packet
    packet(11'h155, 15'h0100, 0);                  idle(1);   // 1-bit error, header data
    packet(11'h155, 15'h0002, 0);                  idle(1);   // 1-bit error, header parity
    packet(11'h155, 0, 15'h0400);                  idle(1);   // 1-bit error, payload
    packet(11'h155, 15'h0011, 0);                  idle(1);   // 2-bit error, header
    packet(11'h155, 0, 15'h4001);                  idle(1);   // 2-bit error, payload
    packet(HDR, 0, 0);                             idle(1);   // payload == header
    packet(HDR, 15'h0100, 0);                      idle(1);   // bad header + payload == header
    packet(11'h000, 0, 0);                         idle(1);   // payload 0 (all-zero codeword)
    packet(11'h7FF, 0, 0);                         idle(1);   // payload all ones
    packet(11'h0AB, 0, 0); packet(11'h3CD, 0, 0);  idle(1);   // back-to-back
    idle_noise(15'h0100); packet(11'h155, 0, 0);   idle(1);   // idle noise then header
    group_end;

    // ---------------- T2: all payloads ----------------
    group_start("T2 all 2048 payloads, back-to-back");
    for (i = 0; i < 2048; i = i + 1) packet(i[10:0], 0, 0);
    idle(1);
    group_end;

    // ---------------- T3: every single-bit error ----------------
    group_start("T3 every 1-bit error position (header, payload)");
    for (i = 0; i < 15; i = i + 1) begin packet(11'h2C6, 15'h1 << i, 0); idle(1); end
    for (i = 0; i < 15; i = i + 1) begin packet(11'h2C6, 0, 15'h1 << i); idle(1); end
    group_end;

    // ---------------- T4: every 2-bit error ----------------
    group_start("T4 every 2-bit error pair (header, payload)");
    for (i = 0; i < 15; i = i + 1)
      for (j = i + 1; j < 15; j = j + 1) begin
        packet(11'h539, (15'h1 << i) | (15'h1 << j), 0); idle(1);
        packet(11'h539, 0, (15'h1 << i) | (15'h1 << j)); idle(1);
      end
    group_end;

    // ---------------- T5: idle noise then header ----------------
    group_start("T5 every 1/2-bit idle noise, header next cycle");
    for (i = 0; i < 15; i = i + 1) begin
      idle_noise(15'h1 << i); packet(11'h4A1, 0, 0); idle(1);
      for (j = i + 1; j < 15; j = j + 1) begin
        idle_noise((15'h1 << i) | (15'h1 << j)); packet(11'h4A1, 0, 0); idle(1);
      end
    end
    group_end;

    // ---------------- T6: reset mid-packet ----------------
    group_start("T6 reset in the middle of a packet");
    send(enc(HDR), 1, 0, 0, 0);                    // header accepted, FSM -> RX
    @(negedge clk); Rx_link_in = 15'h0000; rst_n = 1'b0;
    @(negedge clk); rst_n = 1'b1;
    idle(1);
    packet(11'h1E3, 0, 0);                         // must work normally after reset
    idle(1);
    group_end;

    // ---------------- T7: constrained random ----------------
    group_start("T7 constrained-random traffic (3000 packets)");
    for (n = 0; n < 3000; n = n + 1) begin
      gap = {$random(seed)} % 4;                   // 0 = back-to-back
      for (i = 0; i < gap; i = i + 1)
        if ({$random(seed)} % 10 == 0) idle_noise(flip_rand(15'h0, 1 + {$random(seed)} % 2));
        else                           idle(1);
      case ({$random(seed)} % 6)
        0:       packet($random(seed), flip_rand(15'h0, 1 + {$random(seed)} % 2), 0);
        1:       packet($random(seed), 0, flip_rand(15'h0, 1 + {$random(seed)} % 2));
        2:       packet(HDR, ({$random(seed)} % 2) ? flip_rand(15'h0, 1 + {$random(seed)} % 2) : 15'h0, 0);
        default: packet($random(seed), 0, 0);
      endcase
    end
    idle(1);
    group_end;

    // ---------------- T8: out of model ----------------
    group_start("T8 3-bit header error (outside guarantee)");
    // documented behaviour: header -> error, payload examined as header -> error
    send(enc(HDR) ^ 15'h0111, 0, 1, 0, 0);
    send(enc(11'h155),        0, 1, 0, 0);
    idle(1);
    group_end;

    $display("==================================================");
    $display(" TOTAL: %0d checks, %0d failures  =>  %s", n_chk, n_fail, n_fail ? "TEST FAILED" : "ALL TESTS PASSED");
    $display("==================================================");
    $fclose(vec_fd); $fclose(trace_fd);
    $finish;
  end

endmodule
