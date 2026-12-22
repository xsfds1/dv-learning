class ram_monitor extends uvm_monitor;
    `uvm_component_utils(ram_monitor)
    virtual ram_if vif;
    uvm_analysis_port #(ram_item) ap;

    function new(string name = "ram_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual ram_if)::get(this, "", "vif", vif))
            $fatal(1, "[MON]monitor can not get vif");
    endfunction

    virtual task run_phase(uvm_phase phase);
        ram_item tr;

        forever begin
            tr = ram_item::type_id::create("tr");
            @(posedge vif.clk);
            tr.cs = vif.cs;
            tr.rwe = vif.rwe;
            tr.bwe = vif.bwe;
            tr.addr = vif.addr;
            tr.wdata = vif.wdata;
            tr.sample_time = $time;
            #1ns;
            tr.rdata = vif.rdata;
            ap.write(tr);
        end
    endtask
endclass

    

