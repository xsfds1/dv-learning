`timescale 1ns/1ps

module fifo (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       wr_en,
    input  logic       rd_en,
    input  logic [7:0] wdata,
    output logic [7:0] rdata,
    output logic       empty,
    output logic       full
);

    logic [7:0] mem [0:3];

    logic [1:0] wr_ptr;
    logic [1:0] rd_ptr;

    logic [2:0] count;

    logic write_do;
    logic read_do;

    assign empty = (count == 3'd0);
    assign full  = (count == 3'd4);

    assign write_do = wr_en && !full;
    assign read_do  = rd_en && !empty;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 2'd0;
            rd_ptr <= 2'd0;
            count  <= 3'd0;
            rdata  <= 8'd0;
        end
        else begin
            if (write_do) begin
                mem[wr_ptr] <= wdata;
                wr_ptr <= wr_ptr + 2'd1;
            end

            if (read_do) begin
                rdata <= mem[rd_ptr];
                rd_ptr <= rd_ptr + 2'd1;
            end

            case ({write_do, read_do})
                2'b10: count <= count + 3'd1;
                2'b01: count <= count - 3'd1;
                default: count <= count;
            endcase
        end
    end

endmodule