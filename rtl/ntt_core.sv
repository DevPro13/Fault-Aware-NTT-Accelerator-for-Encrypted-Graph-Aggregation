// Iterative in-place negacyclic NTT / inverse NTT with BFLY butterflies per cycle.
// Forward: normal order in, bit-reversed out. Inverse: the opposite, scaled by N^-1.
// Memory is a multi-port register array (simple to read, large when synthesised).
module ntt_core
  import he_gnn_pkg::*;
#(parameter int BFLY = 1)             // 1, 2 or 4
(
  input  logic            clk, rst,
  input  logic            wr_en,      // only while idle
  input  logic [LOGN-1:0] wr_addr,
  input  logic [W-1:0]    wr_data,
  input  logic [LOGN-1:0] rd_addr,
  output logic [W-1:0]    rd_data,
  input  logic            start, inverse,
  output logic            busy, done
);
  logic [W-1:0] mem      [0:N-1];
  logic [W-1:0] psi_rom  [0:N-1];
  logic [W-1:0] ipsi_rom [0:N-1];
  initial begin
    $readmemh("data/psi.hex",  psi_rom);
    $readmemh("data/ipsi.hex", ipsi_rom);
  end

  typedef enum logic [1:0] {IDLE, BUTTERFLY, SCALE} state_t;
  state_t state;
  logic   inv_q;
  int     stage, cnt;

  assign rd_data = mem[rd_addr];
  assign busy    = (state != IDLE);

  wire [LOGN-1:0] addr_lo [BFLY];
  wire [LOGN-1:0] addr_hi [BFLY];
  wire [W-1:0]    new_lo  [BFLY];
  wire [W-1:0]    new_hi  [BFLY];

  for (genvar g = 0; g < BFLY; g++) begin : bf
    wire [31:0] b  = cnt + g;                               // butterfly in this stage
    wire [31:0] sh = inv_q ? stage : (LOGN - 1 - stage);    // log2(butterfly distance)
    wire [31:0] t  = 32'd1 << sh;
    wire [31:0] i  = b >> sh;                               // group number
    wire [31:0] j  = (i << (sh + 1)) | (b & (t - 1));
    wire [31:0] tw = (inv_q ? (32'(N) >> (stage + 1)) : (32'd1 << stage)) + i;
    wire [LOGN-1:0] tw_addr = tw[LOGN-1:0];
    assign addr_lo[g] = (state == SCALE) ? b[LOGN-1:0] : j[LOGN-1:0];
    assign addr_hi[g] = j[LOGN-1:0] + t[LOGN-1:0];

    wire [W-1:0] u = mem[addr_lo[g]];
    wire [W-1:0] v = mem[addr_hi[g]];
    wire [W-1:0] s = inv_q ? ipsi_rom[tw_addr] : psi_rom[tw_addr];
    wire [W-1:0] sum, diff, mul_a, mul_b, prod, ct_add, ct_sub;

    // One multiplier is shared by forward, inverse and final scaling.
    mod_add u_add (.a(u), .b(v), .y(sum));
    mod_sub u_sub (.a(u), .b(v), .y(diff));
    assign mul_a = (state == SCALE) ? u : (inv_q ? diff : v);
    assign mul_b = (state == SCALE) ? N_INV : s;
    mod_mul u_mul (.a(mul_a), .b(mul_b), .y(prod));
    mod_add u_cta (.a(u), .b(prod), .y(ct_add));
    mod_sub u_cts (.a(u), .b(prod), .y(ct_sub));

    assign new_lo[g] = (state == SCALE) ? prod : (inv_q ? sum : ct_add);
    assign new_hi[g] = inv_q ? prod : ct_sub;
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      state <= IDLE; done <= 1'b0; stage <= 0; cnt <= 0; inv_q <= 1'b0;
    end else begin
      done <= 1'b0;
      case (state)
        IDLE: begin
          if (wr_en) mem[wr_addr] <= wr_data;
          if (start) begin
            state <= BUTTERFLY; inv_q <= inverse; stage <= 0; cnt <= 0;
          end
        end
        BUTTERFLY: begin
          for (int g = 0; g < BFLY; g++) begin
            mem[addr_lo[g]] <= new_lo[g];
            mem[addr_hi[g]] <= new_hi[g];
          end
          if (cnt + BFLY >= N/2) begin
            cnt <= 0;
            if (stage == LOGN - 1) begin
              if (inv_q) state <= SCALE;
              else begin state <= IDLE; done <= 1'b1; end
            end else stage <= stage + 1;
          end else cnt <= cnt + BFLY;
        end
        SCALE: begin
          for (int g = 0; g < BFLY; g++) mem[addr_lo[g]] <= new_lo[g];
          if (cnt + BFLY >= N) begin
            cnt <= 0; state <= IDLE; done <= 1'b1;
          end else cnt <= cnt + BFLY;
        end
        default: state <= IDLE;
      endcase
    end
  end
endmodule
