`timescale 1ns/1ps

module async_fifo #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 3
) (
    input  logic                  wclk,
    input  logic                  wrst_n,
    input  logic                  w_en,
    input  logic [DATA_WIDTH-1:0] w_data,
    output logic                  full,
    input  logic                  rclk,
    input  logic                  rrst_n,
    input  logic                  r_en,
    output logic [DATA_WIDTH-1:0] r_data,
    output logic                  empty
);

    localparam DEPTH = 1 << ADDR_WIDTH;
    localparam PTR_WIDTH = ADDR_WIDTH + 1;

    logic [DATA_WIDTH-1:0] memory [0:DEPTH-1];

    logic [PTR_WIDTH-1:0] wptr_bin;
    logic [PTR_WIDTH-1:0] wptr_gray;
    logic [PTR_WIDTH-1:0] wptr_bin_next;
    logic [PTR_WIDTH-1:0] wptr_gray_next;

    logic [PTR_WIDTH-1:0] rptr_bin;
    logic [PTR_WIDTH-1:0] rptr_gray;
    logic [PTR_WIDTH-1:0] rptr_bin_next;
    logic [PTR_WIDTH-1:0] rptr_gray_next;

    logic [PTR_WIDTH-1:0] rptr_gray_wsync1;
    logic [PTR_WIDTH-1:0] rptr_gray_wsync2;
    logic [PTR_WIDTH-1:0] wptr_gray_rsync1;
    logic [PTR_WIDTH-1:0] wptr_gray_rsync2;

    logic full_next;
    logic empty_next;

    always_comb begin
        wptr_bin_next = wptr_bin + ((w_en && !full) ? 1'b1 : 1'b0);
        wptr_gray_next = (wptr_bin_next >> 1) ^ wptr_bin_next;
        full_next = wptr_gray_next == {
            ~rptr_gray_wsync2[PTR_WIDTH-1:PTR_WIDTH-2],
            rptr_gray_wsync2[PTR_WIDTH-3:0]
        };
    end

    always_comb begin
        rptr_bin_next = rptr_bin + ((r_en && !empty) ? 1'b1 : 1'b0);
        rptr_gray_next = (rptr_bin_next >> 1) ^ rptr_bin_next;
        empty_next = rptr_gray_next == wptr_gray_rsync2;
    end

    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            wptr_bin  <= '0;
            wptr_gray <= '0;
            full      <= 1'b0;
        end else begin
            wptr_bin  <= wptr_bin_next;
            wptr_gray <= wptr_gray_next;
            full      <= full_next;
        end
    end

    always_ff @(posedge wclk) begin
        if (wrst_n && w_en && !full)
            memory[wptr_bin[ADDR_WIDTH-1:0]] <= w_data;
    end

    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            rptr_bin  <= '0;
            rptr_gray <= '0;
            r_data    <= '0;
            empty     <= 1'b1;
        end else begin
            rptr_bin  <= rptr_bin_next;
            rptr_gray <= rptr_gray_next;
            empty     <= empty_next;

            if (r_en && !empty)
                r_data <= memory[rptr_bin[ADDR_WIDTH-1:0]];
        end
    end

    always_ff @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin
            rptr_gray_wsync1 <= '0;
            rptr_gray_wsync2 <= '0;
        end else begin
            rptr_gray_wsync1 <= rptr_gray;
            rptr_gray_wsync2 <= rptr_gray_wsync1;
        end
    end

    always_ff @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin
            wptr_gray_rsync1 <= '0;
            wptr_gray_rsync2 <= '0;
        end else begin
            wptr_gray_rsync1 <= wptr_gray;
            wptr_gray_rsync2 <= wptr_gray_rsync1;
        end
    end

endmodule
