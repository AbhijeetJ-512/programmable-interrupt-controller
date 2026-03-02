module pic_pending #(
    parameter N_INTERRUPTS = 32
) (
    // Clock and synchronous active-low reset.
    input clk,
    input rst_n,

    // Set bits: incoming synchronized IRQ requests.
    input [N_INTERRUPTS-1:0] set_i,

    // Clear bits: software write-one-to-clear vector.
    input [N_INTERRUPTS-1:0] clear_i,

    // Pending state: latched interrupt requests awaiting service.
    output reg [N_INTERRUPTS-1:0] pending_o
);

    // Sticky pending behavior:
    // - Any asserted set_i bit sets/keeps pending bit high.
    // - clear_i bit clears the corresponding pending bit.
    // - If set and clear are both high in same cycle, clear wins because
    //   expression evaluates as (pending | set) & ~clear.
    always @(posedge clk) begin
        if (!rst_n) begin
            pending_o <= {N_INTERRUPTS{1'b0}};
        end else begin
            pending_o <= (pending_o | set_i) & ~clear_i;
        end
    end

endmodule
