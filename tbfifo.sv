`timescale 1ns/1ps

module tb_async_fifo;

    localparam DATA_WIDTH = 8;
    localparam ADDR_WIDTH = 3;
    localparam DEPTH = 1 << ADDR_WIDTH;

    logic                  wclk;
    logic                  wrst_n;
    logic                  w_en;
    logic [DATA_WIDTH-1:0] w_data;
    logic                  full;

    logic                  rclk;
    logic                  rrst_n;
    logic                  r_en;
    logic [DATA_WIDTH-1:0] r_data;
    logic                  empty;

    integer error_count;
    integer write_count;
    integer read_count;
    integer i;

    logic [DATA_WIDTH-1:0] expected_data;
    logic [DATA_WIDTH-1:0] random_data;

    mailbox #(logic [DATA_WIDTH-1:0]) scoreboard = new();

    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) dut (
        .wclk   (wclk),
        .wrst_n (wrst_n),
        .w_en   (w_en),
        .w_data (w_data),
        .full   (full),
        .rclk   (rclk),
        .rrst_n (rrst_n),
        .r_en   (r_en),
        .r_data (r_data),
        .empty  (empty)
    );

    initial begin
        wclk = 1'b0;
        forever #5 wclk = ~wclk;
    end

    initial begin
        rclk = 1'b0;
        forever #7 rclk = ~rclk;
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_async_fifo);
    end

    covergroup write_coverage @(posedge wclk);
        option.per_instance = 1;

        write_request_cp:
            coverpoint w_en iff (wrst_n) {
                bins inactive = {1'b0};
                bins active   = {1'b1};
            }

        full_cp:
            coverpoint full iff (wrst_n) {
                bins not_full = {1'b0};
                bins is_full  = {1'b1};
            }

        write_data_cp:
            coverpoint w_data iff (wrst_n && w_en && !full) {
                bins zero = {8'h00};
                bins low  = {[8'h01:8'h7F]};
                bins high = {[8'h80:8'hFE]};
                bins max  = {8'hFF};
            }

        write_full_cross:
            cross write_request_cp, full_cp;
    endgroup

    covergroup read_coverage @(posedge rclk);
        option.per_instance = 1;

        read_request_cp:
            coverpoint r_en iff (rrst_n) {
                bins inactive = {1'b0};
                bins active   = {1'b1};
            }

        empty_cp:
            coverpoint empty iff (rrst_n) {
                bins not_empty = {1'b0};
                bins is_empty  = {1'b1};
            }

        read_empty_cross:
            cross read_request_cp, empty_cp;
    endgroup

    write_coverage write_cov = new();
    read_coverage read_cov = new();

    known_write_status:
        assert property (
            @(posedge wclk)
            disable iff (!wrst_n)
            !$isunknown({w_en, full})
        )
        else begin
            error_count++;
            $error("WRITE CONTROL CONTAINS X OR Z");
        end

    known_read_status:
        assert property (
            @(posedge rclk)
            disable iff (!rrst_n)
            !$isunknown({r_en, empty})
        )
        else begin
            error_count++;
            $error("READ CONTROL CONTAINS X OR Z");
        end

    blocked_write_keeps_pointer:
        assert property (
            @(posedge wclk)
            disable iff (!wrst_n)
            (w_en && full) |=> $stable(dut.wptr_bin)
        )
        else begin
            error_count++;
            $error("WRITE POINTER MOVED WHILE FIFO WAS FULL");
        end

    blocked_read_keeps_pointer:
        assert property (
            @(posedge rclk)
            disable iff (!rrst_n)
            (r_en && empty) |=> $stable(dut.rptr_bin)
        )
        else begin
            error_count++;
            $error("READ POINTER MOVED WHILE FIFO WAS EMPTY");
        end

    write_gray_one_bit_change:
        assert property (
            @(posedge wclk)
            disable iff (!wrst_n)
            $changed(dut.wptr_gray) |->
            $onehot(dut.wptr_gray ^ $past(dut.wptr_gray))
        )
        else begin
            error_count++;
            $error("WRITE GRAY POINTER CHANGED MORE THAN ONE BIT");
        end

    read_gray_one_bit_change:
        assert property (
            @(posedge rclk)
            disable iff (!rrst_n)
            $changed(dut.rptr_gray) |->
            $onehot(dut.rptr_gray ^ $past(dut.rptr_gray))
        )
        else begin
            error_count++;
            $error("READ GRAY POINTER CHANGED MORE THAN ONE BIT");
        end

    always @(posedge wclk) begin
        if (wrst_n && w_en && !full) begin
            scoreboard.put(w_data);
            write_count++;
            $display("[%0t] WRITE ACCEPTED data=0x%02h", $time, w_data);
        end
    end

    always @(posedge rclk) begin
        if (rrst_n && r_en && !empty) begin
            #1;
            read_count++;

            if (!scoreboard.try_get(expected_data)) begin
                error_count++;
                $error("SCOREBOARD UNDERFLOW data=0x%02h", r_data);
            end else if (r_data !== expected_data) begin
                error_count++;
                $error(
                    "READ MISMATCH expected=0x%02h actual=0x%02h",
                    expected_data,
                    r_data
                );
            end else begin
                $display("[%0t] READ PASS data=0x%02h", $time, r_data);
            end
        end
    end

    task automatic write_word(input logic [DATA_WIDTH-1:0] value);
        begin
            @(negedge wclk);

            while (full)
                @(negedge wclk);

            w_data = value;
            w_en   = 1'b1;

            @(posedge wclk);
            @(negedge wclk);

            w_en = 1'b0;
        end
    endtask

    task automatic read_word;
        begin
            @(negedge rclk);

            while (empty)
                @(negedge rclk);

            r_en = 1'b1;

            @(posedge rclk);
            @(negedge rclk);

            r_en = 1'b0;
        end
    endtask

    initial begin
        wrst_n = 1'b0;
        rrst_n = 1'b0;
        w_en   = 1'b0;
        r_en   = 1'b0;
        w_data = '0;

        error_count = 0;
        write_count = 0;
        read_count  = 0;

        $display("\n===== ASYNCHRONOUS FIFO VERIFICATION =====");
        $display("Write clock period: 10 ns");
        $display("Read clock period : 14 ns");

        repeat (4)
            @(posedge wclk);

        @(negedge wclk);
        wrst_n = 1'b1;

        @(negedge rclk);
        rrst_n = 1'b1;

        repeat (3)
            @(posedge rclk);

        if (full !== 1'b0 || empty !== 1'b1) begin
            error_count++;
            $error("RESET TEST FAILED full=%0b empty=%0b", full, empty);
        end else begin
            $display("RESET TEST PASSED");
        end

        $display("\n===== FILL FIFO TEST =====");

        for (i = 0; i < DEPTH; i++)
            write_word(8'h10 + i);

        #1;

        if (full !== 1'b1) begin
            error_count++;
            $error("FULL FLAG WAS NOT ASSERTED");
        end else begin
            $display("FULL FLAG TEST PASSED");
        end

        @(negedge wclk);
        w_data = 8'hAA;
        w_en   = 1'b1;

        repeat (2)
            @(posedge wclk);

        @(negedge wclk);
        w_en = 1'b0;

        $display("\n===== EMPTY FIFO TEST =====");

        for (i = 0; i < DEPTH; i++)
            read_word();

        #1;

        if (empty !== 1'b1) begin
            error_count++;
            $error("EMPTY FLAG WAS NOT ASSERTED");
        end else begin
            $display("EMPTY FLAG TEST PASSED");
        end

        @(negedge rclk);
        r_en = 1'b1;

        repeat (2)
            @(posedge rclk);

        @(negedge rclk);
        r_en = 1'b0;

        $display("\n===== BOUNDARY DATA TEST =====");

        write_word(8'h00);
        write_word(8'hFF);
        read_word();
        read_word();

        $display("\n===== CONCURRENT RANDOM TEST =====");

        fork
            begin
                repeat (50) begin
                    repeat ($urandom_range(0, 2))
                        @(negedge wclk);

                    random_data = $urandom_range(0, 255);
                    write_word(random_data);
                end
            end

            begin
                repeat (50) begin
                    repeat ($urandom_range(0, 3))
                        @(negedge rclk);

                    read_word();
                end
            end
        join

        repeat (4)
            @(posedge rclk);

        if (scoreboard.num() != 0) begin
            error_count++;
            $error("SCOREBOARD STILL CONTAINS %0d ITEMS", scoreboard.num());
        end

        $display("\n========================================");
        $display("ASYNCHRONOUS FIFO VERIFICATION REPORT");
        $display("Accepted writes     : %0d", write_count);
        $display("Checked reads       : %0d", read_count);
        $display("Total errors        : %0d", error_count);
        $display(
            "Write coverage      : %0.2f%%",
            write_cov.get_inst_coverage()
        );
        $display(
            "Read coverage       : %0.2f%%",
            read_cov.get_inst_coverage()
        );

        if (error_count == 0)
            $display("FINAL RESULT        : TEST PASSED");
        else
            $display("FINAL RESULT        : TEST FAILED");

        $display("========================================\n");

        $finish;
    end

    initial begin
        #200000;
        $fatal(1, "TEST TIMEOUT");
    end

endmodule
