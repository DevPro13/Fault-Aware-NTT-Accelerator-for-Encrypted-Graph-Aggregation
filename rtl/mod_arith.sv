// Combinational modular add, subtract and Barrett multiply. Inputs must be < Q.
module mod_add import he_gnn_pkg::*; (input logic [W-1:0] a, b, output logic [W-1:0] y);
  logic [W:0] s, d;
  assign s = {1'b0, a} + {1'b0, b};
  assign d = s - {1'b0, Q};
  assign y = (s >= {1'b0, Q}) ? d[W-1:0] : s[W-1:0];
endmodule

module mod_sub import he_gnn_pkg::*; (input logic [W-1:0] a, b, output logic [W-1:0] y);
  assign y = (a >= b) ? (a - b) : (a + Q - b);
endmodule

module mod_mul import he_gnn_pkg::*; (input logic [W-1:0] a, b, output logic [W-1:0] y);
  logic [59:0] x;
  logic [61:0] p;
  logic [30:0] t;
  logic [59:0] r0, r1, r2;
  assign x  = a * b;
  assign p  = x[59:29] * MU;          // quotient estimate
  assign t  = p[61:31];
  assign r0 = x - t * Q;
  assign r1 = (r0 >= Q) ? r0 - Q : r0;
  assign r2 = (r1 >= Q) ? r1 - Q : r1;
  assign y  = r2[W-1:0];
endmodule
