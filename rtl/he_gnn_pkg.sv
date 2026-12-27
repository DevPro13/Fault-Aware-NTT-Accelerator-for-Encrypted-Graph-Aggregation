// Shared parameters. TOY parameters for learning only: NOT secure.
package he_gnn_pkg;
  localparam int N    = 256;          // polynomial degree
  localparam int LOGN = 8;
  localparam int W    = 30;           // coefficient width
  localparam int NE   = 4;            // edges (transactions)
  localparam int NV   = 3;            // nodes (accounts)
  localparam logic [W-1:0] Q     = 30'd998244353;
  localparam logic [30:0]  MU    = 31'((64'd1 << 60) / 64'd998244353);
  localparam logic [W-1:0] N_INV = 30'd994344961;   // 256^-1 mod Q
endpackage
