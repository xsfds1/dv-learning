class ram_driver extends uvm_driver #(ram_item);
    `uvm_component_utils(ram_driver)
    virtual ram_if vif;

    function new(string name = "ram_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual ram_if):: get(this, "", "vif", vif))
            $fatal(1, "[drv] driver cannot get vif");
    endfunction

    virtual task run_phase(uvm_phase phase);
        ram_item tr;

        vif.cs = 1'b0;
        vif.rwe = 1'b0;
        vif.bwe = 32'h00;
        vif.addr = 8'h00;
        vif.wdata = 32'h00;

        forever begin
            seq_item_port.get_next_item(tr);
            @(negedge vif.clk);
            vif.cs = tr.cs;
            vif.rwe = tr.rwe;
            vif.bwe = tr.bwe;
            vif.addr = tr.addr;
            vif.wdata = tr.wdata;
            @(posedge vif.clk);
            #1ns;
            vif.cs = 1'b0;
            seq_item_port.item_done();
        end
    endtask
endclass

