module pic_sync #(
    parameter N_INTERRUPTS = 32
) (
    // Clock and synchronous active-low reset.
    input clk,
    input rst_n,

    // Asynchronous or unrelated interrupt request inputs.
    input [N_INTERRUPTS-1:0] irq_in,

    // Synchronized interrupt requests in clk domain.
    output reg [N_INTERRUPTS-1:0] irq_sync
);

    // First stage of 2-flop synchronizer.
    reg [N_INTERRUPTS-1:0] irq_meta;

    // Two-stage synchronizer to reduce metastability risk from irq_in.
    // Reset clears both pipeline stages.
    always @(posedge clk) begin
        if (!rst_n) begin
            irq_meta <= {N_INTERRUPTS{1'b0}};
            irq_sync <= {N_INTERRUPTS{1'b0}};
        end else begin
            irq_meta <= irq_in;
            irq_sync <= irq_meta;
        end
    end

endmodule
