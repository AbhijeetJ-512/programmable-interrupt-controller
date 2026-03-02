module pic_enable #(
    parameter N_INTERRUPTS = 32
) (
    // Clock and synchronous active-low reset.
    input clk,
    input rst_n,

    // Write strobe for interrupt enable register.
    input wr_en_i,

    // New enable mask value from bus interface.
    input [N_INTERRUPTS-1:0] wr_data_i,

    // Active enable mask; only enabled+pending interrupts are considered.
    output reg [N_INTERRUPTS-1:0] enable_o
);

    // Full-register write semantics:
    // software writes complete enable bitmap in a single transaction.
    always @(posedge clk) begin
        if (!rst_n) begin
            enable_o <= {N_INTERRUPTS{1'b0}};
        end else if (wr_en_i) begin
            enable_o <= wr_data_i;
        end
    end

endmodule
