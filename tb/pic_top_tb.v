`timescale 1ns/1ps

module pic_top_tb;
    localparam N_INTERRUPTS   = 16;
    localparam PRIORITY_WIDTH = 3;
    localparam ADDR_WIDTH     = 16;
    localparam DATA_WIDTH     = 32;
    localparam ID_WIDTH       = $clog2(N_INTERRUPTS);

    localparam [ADDR_WIDTH-1:0] ADDR_PENDING   = 16'h0000;
    localparam [ADDR_WIDTH-1:0] ADDR_ENABLE    = 16'h0004;
    localparam [ADDR_WIDTH-1:0] ADDR_CLEAR     = 16'h0008;
    localparam [ADDR_WIDTH-1:0] ADDR_PRIO_BASE = 16'h0100;
    localparam [ID_WIDTH-1:0] IRQ_ID_2 = 2;
    localparam [ID_WIDTH-1:0] IRQ_ID_3 = 3;
    localparam [ID_WIDTH-1:0] IRQ_ID_5 = 5;

    reg clk;
    reg rst_n;
    reg [N_INTERRUPTS-1:0] irq_in;
    reg irq_ack;

    wire irq_out;
    wire [ID_WIDTH-1:0] irq_id;
    wire irq_valid;

    reg bus_valid;
    reg bus_write;
    reg [ADDR_WIDTH-1:0] bus_addr;
    reg [DATA_WIDTH-1:0] bus_wdata;
    wire [DATA_WIDTH-1:0] bus_rdata;
    wire bus_ready;

    integer error_count;
    reg [DATA_WIDTH-1:0] rd_data;

    pic_top #(
        .N_INTERRUPTS(N_INTERRUPTS),
        .PRIORITY_WIDTH(PRIORITY_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .irq_in(irq_in),
        .irq_ack(irq_ack),
        .irq_out(irq_out),
        .irq_id(irq_id),
        .irq_valid(irq_valid),
        .bus_valid(bus_valid),
        .bus_write(bus_write),
        .bus_addr(bus_addr),
        .bus_wdata(bus_wdata),
        .bus_rdata(bus_rdata),
        .bus_ready(bus_ready)
    );

    // 100 MHz clock
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task write_reg;
        input [ADDR_WIDTH-1:0] addr;
        input [DATA_WIDTH-1:0] data;
        begin
            @(negedge clk);
            bus_valid = 1'b1;
            bus_write = 1'b1;
            bus_addr  = addr;
            bus_wdata = data;

            @(posedge clk);

            @(negedge clk);
            bus_valid = 1'b0;
            bus_write = 1'b0;
            bus_addr  = {ADDR_WIDTH{1'b0}};
            bus_wdata = {DATA_WIDTH{1'b0}};
        end
    endtask

    task read_reg;
        input  [ADDR_WIDTH-1:0] addr;
        output [DATA_WIDTH-1:0] data;
        begin
            @(negedge clk);
            bus_valid = 1'b1;
            bus_write = 1'b0;
            bus_addr  = addr;
            #1;
            data = bus_rdata;

            @(negedge clk);
            bus_valid = 1'b0;
            bus_addr  = {ADDR_WIDTH{1'b0}};
        end
    endtask

    task write_priority;
        input integer irq_idx;
        input [PRIORITY_WIDTH-1:0] prio;
        begin
            write_reg(ADDR_PRIO_BASE + (irq_idx * 4), {{(DATA_WIDTH-PRIORITY_WIDTH){1'b0}}, prio});
        end
    endtask

    task pulse_irq;
        input integer irq_idx;
        begin
            @(negedge clk);
            irq_in[irq_idx] = 1'b1;
            @(posedge clk);
            @(posedge clk);
            @(negedge clk);
            irq_in[irq_idx] = 1'b0;
        end
    endtask

    task check_eq;
        input [DATA_WIDTH-1:0] got;
        input [DATA_WIDTH-1:0] exp;
        input [256*8-1:0] msg;
        begin
            if (got !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | got=0x%0h exp=0x%0h @t=%0t", msg, got, exp, $time);
            end else begin
                $display("[PASS] %0s", msg);
            end
        end
    endtask

    task check_bit;
        input got;
        input exp;
        input [256*8-1:0] msg;
        begin
            if (got !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | got=%0b exp=%0b @t=%0t", msg, got, exp, $time);
            end else begin
                $display("[PASS] %0s", msg);
            end
        end
    endtask

    task check_id;
        input [ID_WIDTH-1:0] got;
        input [ID_WIDTH-1:0] exp;
        input [256*8-1:0] msg;
        begin
            if (got !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | got=%0d exp=%0d @t=%0t", msg, got, exp, $time);
            end else begin
                $display("[PASS] %0s", msg);
            end
        end
    endtask

    initial begin
        error_count = 0;

        rst_n     = 1'b0;
        irq_in    = {N_INTERRUPTS{1'b0}};
        irq_ack   = 1'b0;
        bus_valid = 1'b0;
        bus_write = 1'b0;
        bus_addr  = {ADDR_WIDTH{1'b0}};
        bus_wdata = {DATA_WIDTH{1'b0}};

        // Reset sequence
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        // 1) Reset defaults
        read_reg(ADDR_PENDING, rd_data);
        check_eq(rd_data[N_INTERRUPTS-1:0], {N_INTERRUPTS{1'b0}}, "pending reset value is zero");
        read_reg(ADDR_ENABLE, rd_data);
        check_eq(rd_data[N_INTERRUPTS-1:0], {N_INTERRUPTS{1'b0}}, "enable reset value is zero");
        check_bit(irq_valid, 1'b0, "irq_valid low after reset");
        check_bit(irq_out,   1'b0, "irq_out low after reset");

        // 2) Pending set but masked: irq does not propagate
        pulse_irq(3);
        repeat (3) @(posedge clk);
        read_reg(ADDR_PENDING, rd_data);
        check_bit(rd_data[3], 1'b1, "pending captures irq3");
        check_bit(irq_valid, 1'b0, "masked pending irq does not assert irq_valid");

        // 3) Enable irq3 and verify it propagates
        write_reg(ADDR_ENABLE, 32'h0000_0008);
        repeat (1) @(posedge clk);
        check_bit(irq_valid, 1'b1, "enabled pending irq asserts irq_valid");
        check_bit(irq_out,   1'b1, "enabled pending irq asserts irq_out");
        check_id(irq_id, IRQ_ID_3, "irq_id selects irq3");

        // 4) irq_ack should not clear pending; only CLEAR should
        @(negedge clk);
        irq_ack = 1'b1;
        @(posedge clk);
        @(negedge clk);
        irq_ack = 1'b0;
        check_bit(irq_valid, 1'b1, "irq_ack does not clear interrupt by itself");

        write_reg(ADDR_CLEAR, 32'h0000_0008);
        repeat (1) @(posedge clk);
        check_bit(irq_valid, 1'b0, "clear register clears pending irq3");

        // 5) Priority check: irq5(prio=6) beats irq2(prio=2)
        write_reg(ADDR_ENABLE, 32'h0000_0024);   // enable irq5 and irq2
        write_priority(2, 3'd2);
        write_priority(5, 3'd6);

        pulse_irq(2);
        pulse_irq(5);
        repeat (3) @(posedge clk);

        check_bit(irq_valid, 1'b1, "two enabled pending interrupts produce valid irq");
        check_id(irq_id, IRQ_ID_5, "higher priority irq5 selected over irq2");

        // 6) Tie-break check: equal priority -> lower ID wins (irq2 over irq5)
        write_reg(ADDR_CLEAR, 32'h0000_0024);
        repeat (1) @(posedge clk);
        write_priority(2, 3'd4);
        write_priority(5, 3'd4);

        pulse_irq(5);
        pulse_irq(2);
        repeat (3) @(posedge clk);

        check_bit(irq_valid, 1'b1, "equal-priority candidates still assert valid irq");
        check_id(irq_id, IRQ_ID_2, "tie-break chooses lower interrupt ID (irq2)");

        // 7) Final cleanup and pass/fail summary
        write_reg(ADDR_CLEAR, 32'h0000_0024);
        repeat (1) @(posedge clk);
        check_bit(irq_valid, 1'b0, "all tested pending bits cleared");

        if (error_count == 0) begin
            $display("\nALL TESTS PASSED\n");
            $finish;
        end else begin
            $display("\nTEST FAILED: %0d checks failed\n", error_count);
            $fatal(1);
        end
    end

endmodule
