interface ram_if(input logic clk);  
    logic          cs;
    logic          rwe;
    logic [31:0]   bwe;
    logic [7:0]    addr;
    logic [31:0]   wdata;
    logic [31:0]   rdata;


    modport dut(
        input clk,
        input cs,
        input rwe,
        input bwe,
        input addr,
        input wdata,
        output rdata
    );
    modport tb(
        input clk,
        input rdata,
        output cs,
        output rwe,
        output bwe,
        output addr,
        output wdata    
    );
    modport mon(
        input clk,
        input cs,
        input rwe,
        input bwe,
        input addr,
        input wdata,
        input rdata
    );

    a_cs_hold: assert property(
        @(posedge clk) 
        !cs |=> $stable(rdata)
    ) 
    else $error("[SVA] rdata not remains stable when cs off");
    a_write_hold: assert property(
        @(posedge clk) 
        (cs && rwe) |=> $stable(rdata)
    ) 
    else $error("[SVA] rdata not remains stable when write");
    a_ctrl_known: assert property(
        @(posedge clk) 
        cs |-> !$isunknown({addr, rwe})
    ) 
    else $error("[SVA] addr and rwe contain X/Z when cs on");
    a_bwe_known: assert property(
        @(posedge clk)  
        (cs && rwe) |-> !$isunknown(bwe)
    ) 
    else $error("[SVA] bwe contains X/Z when write"); 
    a_wdata_known: assert property(
        @(posedge clk)
        (cs && rwe) |-> !$isunknown(wdata & bwe)
    )
    else $error("[SVA] enabled wdata bits contain X/Z");
    
endinterface
