module pic_arbiter #(
    parameter N_INTERRUPTS = 32,
    parameter PRIORITY_WIDTH = 3
) (
    // Candidate interrupt state.
    input [N_INTERRUPTS-1:0] pending_i,
    input [N_INTERRUPTS-1:0] enable_i,

    // Flattened priority table from priority register block.
    input [N_INTERRUPTS*PRIORITY_WIDTH-1:0] priority_i,

    // Arbitration outputs.
    output reg irq_valid_o,
    output reg [$clog2(N_INTERRUPTS)-1:0] irq_id_o,
    output reg [PRIORITY_WIDTH-1:0] irq_prio_o
);

    // Only enabled+pending requests are eligible.
    reg [N_INTERRUPTS-1:0] eligible;

    // Running "best" candidate while scanning all interrupts.
    reg [$clog2(N_INTERRUPTS)-1:0] best_id;
    reg [PRIORITY_WIDTH-1:0] best_prio;
    reg found;
    integer i;

    // Utility function to extract one priority field from flattened bus.
    function [PRIORITY_WIDTH-1:0] get_prio;
        input [N_INTERRUPTS*PRIORITY_WIDTH-1:0] prio_bus;
        input integer idx;
        begin
            get_prio = prio_bus[idx*PRIORITY_WIDTH +: PRIORITY_WIDTH];
        end
    endfunction

    // Combinational priority selection:
    // 1) Mask by enable and pending.
    // 2) Choose highest priority value.
    // 3) Tie-break: lowest interrupt ID wins.
    // Tie-break behavior comes naturally from scan order because replacement
    // happens only when a strictly greater priority is seen.
    always @(*) begin
        eligible = pending_i & enable_i;
        best_id = {$clog2(N_INTERRUPTS){1'b0}};
        best_prio = {PRIORITY_WIDTH{1'b0}};
        found = 1'b0;

        for (i = 0; i < N_INTERRUPTS; i = i + 1) begin
            if (eligible[i]) begin
                if (!found) begin
                    found = 1'b1;
                    best_id = i[$clog2(N_INTERRUPTS)-1:0];
                    best_prio = get_prio(priority_i, i);
                end else if (get_prio(priority_i, i) > best_prio) begin
                    best_id = i[$clog2(N_INTERRUPTS)-1:0];
                    best_prio = get_prio(priority_i, i);
                end
            end
        end

        irq_valid_o = found;
        irq_id_o = best_id;
        irq_prio_o = best_prio;
    end

endmodule
