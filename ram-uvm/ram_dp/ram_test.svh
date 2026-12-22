class ram_test extends uvm_test;
    `uvm_component_utils(ram_test)
    ram_virtual_sequence vseq;
    ram_env env;

    function new(string name = "ram_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        vseq = ram_virtual_sequence::type_id::create("vseq", this);
        env = ram_env::type_id::create("env", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        uvm_top.print_topology();
        $display("[TEST] test begin");
        vseq.sqr_a = env.agt_a.sqr;
        vseq.sqr_b = env.agt_b.sqr;
        vseq.start(null);
        repeat (2) @(posedge env.agt_a.drv.vif.clk);
        #1ns;
        $display("[TEST] test finish");
        phase.drop_objection(this);
    endtask
endclass