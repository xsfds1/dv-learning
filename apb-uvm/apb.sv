`timescale 1ns/1ps

module apb (
    input      logic        pclk,
    input      logic        presetn,
    input      logic        psel,
    input      logic        penable,
    input      logic        pwrite,
    input      logic [7:0]  paddr,
    input      logic [31:0] pwdata,
    output     logic [31:0] prdata,
    output     logic        pready,
    output     logic        pslverr
);  

    logic [31:0] data0;
    logic [31:0] data1;
    logic [1:0] wait_count;

 
    always_ff @(posedge pclk or negedge presetn) begin
    if (!presetn)
        wait_count <= 2'd0;
    else if (!psel || !penable)
        wait_count <= 2'd0;
    else if (wait_count < 2'd2)
        wait_count <= wait_count + 2'd1;
end

assign pready = (wait_count == 2'd2);

    always_comb begin
        prdata = 32'h00000000;
        case (paddr)
            8'h00: prdata = data0;
            8'h04: prdata = data1;
            8'h08: prdata = 32'h12345678;
            default: prdata = 32'h00000000;
        endcase
    end


    always_comb begin
        pslverr = 1'b0;
        if (presetn && psel && penable && pready) begin
            case (paddr)
                8'h00, 8'h04: pslverr = 1'b0;
                8'h08:       pslverr = pwrite;
                default:     pslverr = 1'b1;
            endcase
        end
    end

    always_ff @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
        data0 <= 32'h00000000;
        data1 <= 32'h00000000;
    end
    else if (psel && penable && pready && pwrite && !pslverr) begin
        case (paddr)
            8'h00: data0 <= pwdata;
            8'h04: data1 <= pwdata;
            default: begin end
        endcase
    end
end

endmodule
