module simple_gnn_accelerator(
    input  logic clk,
    input  logic rst,
    input  logic start,
    input  logic [7:0]  node1_feature,//neighbor node 1
    input  logic [7:0]  node2_feature,//neighbor node 2
    input  logic [7:0]  weight,
    output logic [15:0] result,
    output logic        done
);

    logic [15:0] aggregation;
    logic [15:0] multiplication;

    typedef enum logic [1:0] {
        IDLE,
        AGGREGATE,
        MULTIPLY,
        OUTPUT
    } state_t;
    state_t state;
    always_ff @(posedge clk or posedge rst) begin
        //Look for rst flag 
        if (rst) begin
            state <= IDLE;
            result <= 0;
            done <= 0;
            aggregation <= 0;
            multiplication <= 0;
        end
        else begin
            //Look for state
            case (state)
                IDLE: begin
                    done <= 0;
                    if (start)
                        state <= AGGREGATE;
                end
                AGGREGATE: begin
                    // Neighbor aggregation
                    aggregation <= node1_feature + node2_feature;
                    state <= MULTIPLY;
                end
                MULTIPLY: begin
                    // Linear transformation
                    multiplication <= aggregation * weight;
                    state <= OUTPUT;
                end
                OUTPUT: begin
                    // ReLU
                    if (multiplication > 0)
                        result <= multiplication;
                    else
                        result <= 0;
                    done <= 1;
                    state <= IDLE;
                end
            endcase
        end
    end
endmodule