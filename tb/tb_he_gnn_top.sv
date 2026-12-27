`timescale 1ns/1ps
module tb_he_gnn_top;
  import he_gnn_pkg::*;
  parameter int BFLY = 1;

  logic clk = 0, rst = 1, wr_en = 0, start = 0;
  logic [2:0] wr_sel;  logic [10:0] wr_addr, rd_addr;
  logic [W-1:0] wr_data, rd_data;
  logic done, fault_error;
  always #5 clk = ~clk;

  he_gnn_top #(.BFLY(BFLY)) dut (.*);

  logic [W-1:0] ct [0:NE*2*N-1], wt [0:N-1], r [0:N-1], s [0:N-1],
                src [0:NE-1], dst [0:NE-1], exp_o [0:NE*2*N-1];
  int cycles, errors, fd;

  task automatic write_word(input int sel, input int addr, input logic [W-1:0] d);
    @(negedge clk); wr_en = 1; wr_sel = 3'(sel); wr_addr = 11'(addr); wr_data = d;
  endtask

  task automatic reset_and_load;
    rst = 1; repeat (3) @(negedge clk); rst = 0;
    for (int i = 0; i < NE*2*N; i++) write_word(0, i, ct[i]);
    for (int i = 0; i < N; i++) begin
      write_word(1, i, wt[i]); write_word(2, i, r[i]); write_word(3, i, s[i]);
    end
    for (int i = 0; i < NE; i++) begin write_word(4, i, src[i]); write_word(5, i, dst[i]); end
    @(negedge clk); wr_en = 0;
  endtask

  task automatic run;
    @(negedge clk); start = 1; @(negedge clk); start = 0;
    cycles = 0;
    while (!done) begin @(negedge clk); cycles++; end
  endtask

  // Flip one bit of NTT memory while the core runs (inv: during the inverse NTT).
  task automatic inject(input bit inv, input int delay, input int addr, input int bitpos);
    do @(posedge clk); while (!(dut.u_ntt.busy && dut.u_ntt.inv_q == inv));
    repeat (delay) @(posedge clk);
    @(negedge clk);
    dut.u_ntt.mem[addr] = dut.u_ntt.mem[addr] ^ (30'd1 << bitpos);
  endtask

  task automatic count_mismatches;
    errors = 0;
    for (int i = 0; i < NE*2*N; i++) begin
      rd_addr = 11'(i); #1;
      if (rd_data !== exp_o[i]) errors++;
    end
  endtask

  int detected, trials, lat;
  initial begin
    $readmemh("data/input_ct.hex", ct);      $readmemh("data/weights_ntt.hex", wt);
    $readmemh("data/check_r.hex", r);        $readmemh("data/check_s.hex", s);
    $readmemh("data/edge_src.hex", src);     $readmemh("data/edge_dst.hex", dst);
    $readmemh("data/expected_ct.hex", exp_o);
    if ($test$plusargs("vcd")) begin $dumpfile("waves.vcd"); $dumpvars(1, dut, dut.u_ntt, dut.u_chk); end

    // Test 1: fault-free run against the golden model
    reset_and_load(); run(); count_mismatches();
    $display("BFLY=%0d cycles=%0d mismatches=%0d fault_flag=%0b", BFLY, cycles, errors, fault_error);
    fd = $fopen("data/rtl_output_ct.hex", "w");
    for (int i = 0; i < NE*2*N; i++) begin rd_addr = 11'(i); #1; $fdisplay(fd, "%08h", rd_data); end
    $fclose(fd);
    if (errors != 0 || fault_error) begin $display("TEST FAILED"); $fatal(1); end

    // Test 2: random single-bit faults during the forward NTT (should be caught)
    trials = 50; detected = 0; lat = (N/2/BFLY)*LOGN;
    for (int n = 0; n < trials; n++) begin
      reset_and_load();
      fork
        inject(0, $urandom_range(0, lat-2), $urandom_range(0, N-1), $urandom_range(0, 28));
        run();
      join
      if (fault_error) detected++;
    end
    $display("Forward NTT faults: %0d/%0d detected", detected, trials);

    // Test 3: a fault during the inverse NTT is outside the checker's coverage
    reset_and_load();
    fork inject(1, 10, 5, 20); run(); join
    count_mismatches();
    $display("Inverse NTT fault: mismatches=%0d fault_flag=%0b (not covered)", errors, fault_error);
    $finish;
  end
endmodule
