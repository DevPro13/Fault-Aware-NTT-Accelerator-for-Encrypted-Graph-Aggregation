// `include "src/GNN_accelerator_design.sv"
`timescale 1ns/1ps
module simple_gnn_tb;
logic clk, rst, start;
logic [7:0] node1_feature, node2_feature, weight; 
logic [15:0] result; 
logic done;
//Design Under test
simple_gnn_accelerator dut (
    .clk(clk),
    .rst(rst),
    .start(start),
    .node1_feature(node1_feature),
    .node2_feature(node2_feature),
    .weight(weight),
    .result(result),
    .done(done)
);
// Clock signal
always #5 clk = ~clk;
initial begin

        $dumpfile("gnn_accelerator.vcd");
        $dumpvars(0,simple_gnn_tb);

        clk = 0;
        rst = 1;
        start = 0;
        #10;
        rst = 0;

        // Node 0: 2 + 3, then × 2
        node1_feature = 2;
        node2_feature = 3;
        weight = 2;

        #10 start = 1;
        #10 start = 0;

        wait(done);

        $display("Output = %d", result);

        #10;
        $finish;
    end
endmodule