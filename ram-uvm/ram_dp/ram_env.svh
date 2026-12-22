class ram_env extends uvm_env;
    `uvm_component_utils(ram_env)
    ram_agent agt_a;
    ram_agent agt_b;
    ram_scoreboard scb;

    function new(string name = "ram_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt_a = ram_agent::type_id::create("agt_a", this);
        agt_b = ram_agent::type_id::create("agt_b", this);
        scb = ram_scoreboard::type_id::create("scb", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt_a.mon.ap.connect(scb.fifo_a.analysis_export);
        agt_b.mon.ap.connect(scb.fifo_b.analysis_export);
    endfunction
endclass