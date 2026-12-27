// Random linear check of the forward NTT:  sum r_k*A_k == sum s_j*a_j (mod Q),
// where s = transpose(NTT) * r is precomputed. r must be secret in a real design.
module fault_checker
  import he_gnn_pkg::*;
(
  input  logic         clk, rst,
  input  logic         clear,                  // start of a new polynomial
  input  logic         in_valid,  out_valid,   // never high together
  input  logic [W-1:0] coeff,     data,        // weight (s_j or r_k) and value
  input  logic         check,
  output logic         error                   // sticky
);
  logic [W-1:0] acc_in, acc_out, prod, sum;
  mod_mul u_mul (.a(coeff), .b(data), .y(prod));
  mod_add u_add (.a(in_valid ? acc_in : acc_out), .b(prod), .y(sum));

  always_ff @(posedge clk) begin
    if (rst) begin
      acc_in <= '0; acc_out <= '0; error <= 1'b0;
    end else begin
      if (clear) begin acc_in <= '0; acc_out <= '0; end
      else if (in_valid)  acc_in  <= sum;
      else if (out_valid) acc_out <= sum;
      if (check && (acc_in != acc_out)) error <= 1'b1;
    end
  end
endmodule
