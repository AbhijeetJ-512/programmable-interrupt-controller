module pic_top #(
    // Number of interrupt sources and per-interrupt priority width.
    parameter N_INTERRUPTS = 32,
    parameter PRIORITY_WIDTH = 3,

    // Memory-mapped bus width parameters.
    parameter ADDR_WIDTH = 16,
    parameter DATA_WIDTH = 32
) (
    // Core clock/reset.
    input clk,
    input rst_n,

    // External interrupt interface.
    input [N_INTERRUPTS-1:0] irq_in,
    input irq_ack,

    // CPU-facing interrupt outputs.
    output reg irq_out,
    output [$clog2(N_INTERRUPTS)-1:0] irq_id,
    output irq_valid,

    // Simple single-cycle memory-mapped bus.
    // bus_valid + bus_write + bus_addr + bus_wdata define a request.
    input bus_valid,
    input bus_write,
    input [ADDR_WIDTH-1:0] bus_addr,
    input [DATA_WIDTH-1:0] bus_wdata,
    output reg [DATA_WIDTH-1:0] bus_rdata,
    output reg bus_ready
);

    // Encoded interrupt ID width.
    localparam ID_WIDTH = $clog2(N_INTERRUPTS);

    // Register map:
    // 0x0000 PENDING (RO)  : latched interrupt-pending bits
    // 0x0004 ENABLE  (RW)  : interrupt enable mask
    // 0x0008 CLEAR   (W1C) : write-one clears pending bits
    // 0x0100 + i*4 PRIORITY[i] (RW): per-interrupt priority value
    localparam [ADDR_WIDTH-1:0] ADDR_PENDING   = 16'h0000;
    localparam [ADDR_WIDTH-1:0] ADDR_ENABLE    = 16'h0004;
    localparam [ADDR_WIDTH-1:0] ADDR_CLEAR     = 16'h0008;
    localparam [ADDR_WIDTH-1:0] ADDR_PRIO_BASE = 16'h0100;

    // Interconnect signals between submodules.
    wire [N_INTERRUPTS-1:0] irq_sync;
    wire [N_INTERRUPTS-1:0] pending;
    wire [N_INTERRUPTS-1:0] enable;
    wire [N_INTERRUPTS*PRIORITY_WIDTH-1:0] prio_vec;

    // Bus-decoded control strobes/data.
    reg [N_INTERRUPTS-1:0] clear_sw;
    reg enable_wr_en;
    reg prio_wr_en;
    reg [ID_WIDTH-1:0] prio_wr_idx;
    reg [PRIORITY_WIDTH-1:0] prio_wr_data;

    // Selected priority from arbiter (available if needed by system).
    wire [PRIORITY_WIDTH-1:0] sel_prio;

    // Debug/analysis convenience signal (masked pending vector).
    wire [N_INTERRUPTS-1:0] eligible;

    // Priority register index derived from byte-addressed bus.
    wire [ID_WIDTH-1:0] prio_addr_idx;
    assign prio_addr_idx = (bus_addr - ADDR_PRIO_BASE) >> 2;

    // Helper to extract one priority field from flattened vector.
    function [PRIORITY_WIDTH-1:0] get_prio;
        input [N_INTERRUPTS*PRIORITY_WIDTH-1:0] prio_bus;
        input [ID_WIDTH-1:0] idx;
        begin
            get_prio = prio_bus[idx*PRIORITY_WIDTH +: PRIORITY_WIDTH];
        end
    endfunction

    // Synchronize interrupt inputs into local clock domain.
    pic_sync #(
        .N_INTERRUPTS(N_INTERRUPTS)
    ) u_pic_sync (
        .clk(clk),
        .rst_n(rst_n),
        .irq_in(irq_in),
        .irq_sync(irq_sync)
    );

    // Track pending interrupts until software clears them.
    pic_pending #(
        .N_INTERRUPTS(N_INTERRUPTS)
    ) u_pic_pending (
        .clk(clk),
        .rst_n(rst_n),
        .set_i(irq_sync),
        .clear_i(clear_sw),
        .pending_o(pending)
    );

    // Store software-programmable enable mask.
    pic_enable #(
        .N_INTERRUPTS(N_INTERRUPTS)
    ) u_pic_enable (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en_i(enable_wr_en),
        .wr_data_i(bus_wdata[N_INTERRUPTS-1:0]),
        .enable_o(enable)
    );

    // Store software-programmable priority per interrupt.
    pic_priority #(
        .N_INTERRUPTS(N_INTERRUPTS),
        .PRIORITY_WIDTH(PRIORITY_WIDTH)
    ) u_pic_priority (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en_i(prio_wr_en),
        .wr_idx_i(prio_wr_idx),
        .wr_prio_i(prio_wr_data),
        .priority_o(prio_vec)
    );

    // Select highest-priority eligible interrupt.
    pic_arbiter #(
        .N_INTERRUPTS(N_INTERRUPTS),
        .PRIORITY_WIDTH(PRIORITY_WIDTH)
    ) u_pic_arbiter (
        .pending_i(pending),
        .enable_i(enable),
        .priority_i(prio_vec),
        .irq_valid_o(irq_valid),
        .irq_id_o(irq_id),
        .irq_prio_o(sel_prio)
    );

    // Export masked-pending vector (currently internal use only).
    assign eligible = pending & enable;

    // Interrupt output is level-high whenever a valid interrupt exists.
    // irq_ack is accepted as a handshake input from CPU and can be used by
    // system-level logic; this PIC clears pending bits only through CLEAR W1C.
    always @(*) begin
        irq_out = irq_valid;
        if (irq_ack) begin
            irq_out = irq_valid;
        end
    end

    // Bus decode/read/write logic.
    // Defaults are assigned first to avoid inferred latches.
    // bus_ready is combinationally asserted with bus_valid (single-cycle model).
    always @(*) begin
        bus_ready = bus_valid;
        enable_wr_en = 1'b0;
        prio_wr_en = 1'b0;
        prio_wr_idx = {ID_WIDTH{1'b0}};
        prio_wr_data = {PRIORITY_WIDTH{1'b0}};
        clear_sw = {N_INTERRUPTS{1'b0}};
        bus_rdata = {DATA_WIDTH{1'b0}};

        if (bus_valid) begin
            if (bus_write) begin
                // Write transactions.
                case (bus_addr)
                    ADDR_ENABLE: begin
                        // Full overwrite of enable register.
                        enable_wr_en = 1'b1;
                    end

                    ADDR_CLEAR: begin
                        // W1C pending clear vector.
                        clear_sw = bus_wdata[N_INTERRUPTS-1:0];
                    end

                    default: begin
                        // PRIORITY array write region.
                        if ((bus_addr >= ADDR_PRIO_BASE) &&
                            (bus_addr < (ADDR_PRIO_BASE + (N_INTERRUPTS * 4)))) begin
                            prio_wr_en = 1'b1;
                            prio_wr_idx = prio_addr_idx;
                            prio_wr_data = bus_wdata[PRIORITY_WIDTH-1:0];
                        end
                    end
                endcase
            end else begin
                // Read transactions.
                case (bus_addr)
                    ADDR_PENDING: begin
                        bus_rdata[N_INTERRUPTS-1:0] = pending;
                    end

                    ADDR_ENABLE: begin
                        bus_rdata[N_INTERRUPTS-1:0] = enable;
                    end

                    ADDR_CLEAR: begin
                        bus_rdata = {DATA_WIDTH{1'b0}};
                    end

                    default: begin
                        // PRIORITY array read region.
                        if ((bus_addr >= ADDR_PRIO_BASE) &&
                            (bus_addr < (ADDR_PRIO_BASE + (N_INTERRUPTS * 4)))) begin
                            bus_rdata[PRIORITY_WIDTH-1:0] = get_prio(prio_vec, prio_addr_idx);
                        end
                    end
                endcase
            end
        end
    end

endmodule
