module pic_priority #(
    parameter N_INTERRUPTS = 32,
    parameter PRIORITY_WIDTH = 3
) (
    // Clock and synchronous active-low reset.
    input clk,
    input rst_n,

    // Write strobe and index for selecting interrupt priority register.
    input wr_en_i,
    input [$clog2(N_INTERRUPTS)-1:0] wr_idx_i,

    // New priority value written for interrupt index wr_idx_i.
    input [PRIORITY_WIDTH-1:0] wr_prio_i,

    // Flattened priority array: slot i is
    // priority_o[i*PRIORITY_WIDTH +: PRIORITY_WIDTH].
    output reg [N_INTERRUPTS*PRIORITY_WIDTH-1:0] priority_o
);

    integer idx;

    // Priority bank behavior:
    // - Reset initializes all priorities to zero.
    // - Write updates only one selected interrupt priority.
    always @(posedge clk) begin
        if (!rst_n) begin
            for (idx = 0; idx < N_INTERRUPTS; idx = idx + 1) begin
                priority_o[idx*PRIORITY_WIDTH +: PRIORITY_WIDTH] <= {PRIORITY_WIDTH{1'b0}};
            end
        end else if (wr_en_i) begin
            priority_o[wr_idx_i*PRIORITY_WIDTH +: PRIORITY_WIDTH] <= wr_prio_i;
        end
    end

endmodule
