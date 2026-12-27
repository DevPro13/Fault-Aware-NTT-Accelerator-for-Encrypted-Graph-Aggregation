// Encrypted graph aggregation:
//   1. y[v] = w * (sum of ciphertexts of edges with destination v)   (NTT domain mult)
//   2. out[e] = y[dst(e)] - y[src(e)]
module he_gnn_top
  import he_gnn_pkg::*;
#(parameter int BFLY = 1)
(
  input  logic         clk, rst,
  // host write port: sel 0=ciphertext 1=NTT(weights) 2=check r 3=check s 4=src 5=dst
  input  logic         wr_en,
  input  logic [2:0]   wr_sel,
  input  logic [10:0]  wr_addr,
  input  logic [W-1:0] wr_data,
  input  logic         start,
  output logic         done, fault_error,
  input  logic [10:0]  rd_addr,          // {edge, poly, coefficient}
  output logic [W-1:0] rd_data
);
  logic [W-1:0] ct_mem   [0:NE*2*N-1];
  logic [W-1:0] node_mem [0:NV*2*N-1];
  logic [W-1:0] out_mem  [0:NE*2*N-1];
  logic [W-1:0] w_mem    [0:N-1];
  logic [W-1:0] r_mem    [0:N-1];
  logic [W-1:0] s_mem    [0:N-1];
  logic [1:0]   src_mem  [0:NE-1];
  logic [1:0]   dst_mem  [0:NE-1];

  assign rd_data = out_mem[rd_addr];

  typedef enum logic [3:0] {
    IDLE, AGG, NTT_GO, NTT_WAIT, PW, CHECK, INTT_GO, INTT_WAIT, STORE, SUB, FINISH
  } state_t;
  state_t state;

  int v, p, k, e;                        // node, polynomial, coefficient, edge
  logic [W-1:0] acc;

  // edge aggregation adder
  wire [W-1:0] agg_term = (dst_mem[e] == v) ? ct_mem[(e*2 + p)*N + k] : '0;
  wire [W-1:0] agg_sum;
  mod_add u_agg (.a(acc), .b(agg_term), .y(agg_sum));
  wire agg_last = (state == AGG) && (e == NE-1);

  // NTT core and pointwise multiplier
  wire         core_busy, core_done;
  wire [W-1:0] core_rd, pw_prod;
  wire         core_wr   = agg_last || (state == PW);
  wire [W-1:0] core_din  = (state == PW) ? pw_prod : agg_sum;
  mod_mul u_pw (.a(core_rd), .b(w_mem[k]), .y(pw_prod));

  ntt_core #(.BFLY(BFLY)) u_ntt (
    .clk, .rst,
    .wr_en(core_wr), .wr_addr(LOGN'(k)), .wr_data(core_din),
    .rd_addr(LOGN'(k)), .rd_data(core_rd),
    .start(state == NTT_GO || state == INTT_GO),
    .inverse(state == INTT_GO),
    .busy(core_busy), .done(core_done));

  // fault checker taps the NTT input and output streams
  fault_checker u_chk (
    .clk, .rst,
    .clear(state == AGG && k == 0 && e == 0),
    .in_valid(agg_last), .out_valid(state == PW),
    .coeff(state == PW ? r_mem[k] : s_mem[k]),
    .data (state == PW ? core_rd  : agg_sum),
    .check(state == CHECK),
    .error(fault_error));

  // node -> edge subtractor
  wire [W-1:0] sub_y;
  mod_sub u_nsub (.a(node_mem[(dst_mem[e]*2 + p)*N + k]),
                  .b(node_mem[(src_mem[e]*2 + p)*N + k]), .y(sub_y));

  always_ff @(posedge clk) begin
    if (wr_en && state == IDLE) begin
      case (wr_sel)
        3'd0: ct_mem[wr_addr]       <= wr_data;
        3'd1: w_mem[wr_addr[7:0]]   <= wr_data;
        3'd2: r_mem[wr_addr[7:0]]   <= wr_data;
        3'd3: s_mem[wr_addr[7:0]]   <= wr_data;
        3'd4: src_mem[wr_addr[1:0]] <= wr_data[1:0];
        3'd5: dst_mem[wr_addr[1:0]] <= wr_data[1:0];
        default: ;
      endcase
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      state <= IDLE; done <= 1'b0; v <= 0; p <= 0; k <= 0; e <= 0; acc <= '0;
    end else begin
      done <= 1'b0;
      case (state)
        IDLE: if (start) begin
          v <= 0; p <= 0; k <= 0; e <= 0; acc <= '0; state <= AGG;
        end
        AGG: if (e == NE-1) begin
          e <= 0; acc <= '0;
          if (k == N-1) begin k <= 0; state <= NTT_GO; end
          else k <= k + 1;
        end else begin
          e <= e + 1; acc <= agg_sum;
        end
        NTT_GO:   state <= NTT_WAIT;
        NTT_WAIT: if (core_done) state <= PW;
        PW: if (k == N-1) begin k <= 0; state <= CHECK; end else k <= k + 1;
        CHECK:     state <= INTT_GO;
        INTT_GO:   state <= INTT_WAIT;
        INTT_WAIT: if (core_done) state <= STORE;
        STORE: begin
          node_mem[(v*2 + p)*N + k] <= core_rd;
          if (k == N-1) begin
            k <= 0;
            if (p == 0)         begin p <= 1; state <= AGG; end
            else if (v != NV-1) begin p <= 0; v <= v + 1; state <= AGG; end
            else                begin p <= 0; e <= 0; state <= SUB; end
          end else k <= k + 1;
        end
        SUB: begin
          out_mem[(e*2 + p)*N + k] <= sub_y;
          if (k == N-1) begin
            k <= 0;
            if (p == 0)         p <= 1;
            else if (e != NE-1) begin p <= 0; e <= e + 1; end
            else                state <= FINISH;
          end else k <= k + 1;
        end
        FINISH: begin done <= 1'b1; state <= IDLE; end
        default: state <= IDLE;
      endcase
    end
  end
endmodule
