`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"

interface apb_if(input logic pclk);
    logic        presetn;
    logic        psel;
    logic        penable;
    logic        pwrite;
    logic [7:0]  paddr;
    logic [31:0] pwdata;
    logic [31:0] prdata;
    logic        pready;
    logic        pslverr;
    modport dut(
        input pclk,
        input presetn,
        input psel,
        input penable,
        input pwrite,
        input paddr,
        input pwdata,
        output prdata,
        output pready,
        output pslverr
    );
    modport tb(
        input pclk,
        input prdata,
        input pready,
        input pslverr,
        output presetn,
        output psel,
        output penable,
        output pwrite,
        output paddr,
        output pwdata
    );
    modport mon(
        input pclk,
        input presetn,
        input psel,
        input penable,
        input pwrite,
        input paddr,
        input pwdata,
        input prdata,
        input pready,
        input pslverr
    );
endinterface

class apb_data_reg extends uvm_reg;
    `uvm_object_utils(apb_data_reg)
    uvm_reg_field data;

    function new(string name = "apb_data_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        data = uvm_reg_field::type_id::create("data");
        data.configure(this, 32, 0, "RW", 0, 32'h00000000, 1, 1, 1);
    endfunction
endclass

class apb_id_reg extends uvm_reg;
    `uvm_object_utils(apb_id_reg)
    uvm_reg_field data;

    function new(string name = "apb_id_reg");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        data = uvm_reg_field::type_id::create("data");
        data.configure(this, 32, 0, "RO", 0, 32'h12345678, 1, 0, 1);
    endfunction
endclass

class apb_reg_block extends uvm_reg_block;
    `uvm_object_utils(apb_reg_block)
    apb_data_reg data0;
    apb_data_reg data1;
    apb_id_reg id_reg;

    function new(string name = "apb_reg_block");
        super.new(name, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        data0 = apb_data_reg::type_id::create("data0");
        data0.configure(this);
        data0.build();
        data1 = apb_data_reg::type_id::create("data1");
        data1.configure(this);
        data1.build();
        id_reg = apb_id_reg::type_id::create("id_reg");
        id_reg.configure(this);
        id_reg.build();
        default_map = create_map("default_map", 0, 4, UVM_LITTLE_ENDIAN, 1);
        default_map.add_reg(data0, 'h00, "RW");
        default_map.add_reg(data1, 'h04, "RW");
        default_map.add_reg(id_reg, 'h08, "RO");
        data0.add_hdl_path_slice("data0", 0, 32);
        data1.add_hdl_path_slice("data1", 0, 32);
        lock_model();
    endfunction
endclass

class apb_item extends uvm_sequence_item;
    `uvm_object_utils(apb_item)
    logic presetn;
    logic psel;
    logic penable;
    rand logic pwrite;
    rand logic [7:0] paddr;
    rand logic [31:0] pwdata;
    logic [31:0] prdata;
    logic pready;
    logic pslverr;
    bit keep_selected = 1'b0;

    function new(string name = "apb_item");
        super.new(name);
    endfunction

    constraint paddr_inside{
        paddr inside{8'h00, 8'h04, 8'h08, 8'h0C};
    }
endclass

class apb_reg_adapter extends uvm_reg_adapter;
    `uvm_object_utils(apb_reg_adapter)

    function new(string name = "apb_reg_adapter");
        super.new(name);
        supports_byte_enable = 0;
        provides_responses   = 0;
    endfunction

    virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
        apb_item tr;
        tr = apb_item::type_id::create("tr");
        if (rw.kind == UVM_WRITE) begin
            tr.pwrite = 1'b1;
        end else begin
            tr.pwrite = 1'b0;
        end

        tr.paddr = rw.addr;
        tr.pwdata = rw.data;
        tr.keep_selected = 1'b0;
        return tr;
    endfunction

    virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
        apb_item tr;
        if (!$cast(tr, bus_item)) begin
            `uvm_fatal("ADAPTER", "bus_item is not an apb_item")
        end
        if(tr.pwrite == 1'b1) begin
            rw.kind = UVM_WRITE;
            rw.data = tr.pwdata;
        end
        else begin
            rw.kind = UVM_READ;
            rw.data = tr.prdata;
        end
        rw.addr = tr.paddr;
        if(tr.pslverr === 1'b0)
            rw.status = UVM_IS_OK;
        else rw.status = UVM_NOT_OK;
    endfunction
endclass

class apb_sequence extends uvm_sequence #(apb_item);
    `uvm_object_utils(apb_sequence)
    
    function new(string name = "apb_sequence");
        super.new(name);
    endfunction

    task send_one(bit pwrite, bit [7:0] paddr, logic [31:0] pwdata, bit keep_selected = 1'b0);
        apb_item tr;
        tr = apb_item::type_id::create("tr");
        start_item(tr);
        tr.pwrite = pwrite;
        tr.paddr = paddr;
        tr.pwdata = pwdata;
        tr.keep_selected = keep_selected;
        finish_item(tr);
    endtask

    virtual task body();
        logic [7:0] addr_list[2] = '{8'h00, 8'h04};
        logic [31:0] patterns[4] = '{
            32'h00000000,
            32'hFFFFFFFF,
            32'hAAAAAAAA,
            32'h55555555
        };
        send_one(1'b0, 8'h00,32'h00);
        send_one(1'b0, 8'h04,32'h00);
        send_one(1'b0, 8'h08,32'h00);
        send_one(1'b1, 8'h00,32'hA1);
        send_one(1'b1, 8'h04,32'hA2);
        send_one(1'b0, 8'h00,32'h00);
        send_one(1'b0, 8'h04,32'h00);
        send_one(1'b1, 8'h00,32'hB1);
        repeat (3) send_one(1'b0, 8'h00,32'h00);
        send_one(1'b1, 8'h08,32'h00);
        send_one(1'b0, 8'h08,32'h00);
        send_one(1'b1, 8'h0C,32'hC1); 
        send_one(1'b0, 8'h0C,32'h00);
        send_one(1'b0, 8'h00,32'h00);
        send_one(1'b0, 8'h04,32'h00);

        foreach (addr_list[i]) begin
            foreach (patterns[j]) begin
                send_one(1'b1, addr_list[i], patterns[j]);
                send_one(1'b0, 8'h00, 32'h00);
                send_one(1'b0, 8'h04, 32'h00);
            end
        end
        send_one(1'b1, 8'h00, 32'hA3, 1'b1);
        send_one(1'b1, 8'h04, 32'hA4, 1'b1);
        send_one(1'b0, 8'h00, 32'h00, 1'b1);
        send_one(1'b0, 8'h04, 32'h00, 1'b0);
    endtask
endclass

class apb_post_reset_sequence extends apb_sequence;
    `uvm_object_utils(apb_post_reset_sequence)
    
    function new(string name = "apb_post_reset_sequence");
        super.new(name);
    endfunction

    virtual task body();
        send_one(1'b0, 8'h00, 32'h00);
        send_one(1'b0, 8'h04, 32'h00);
        send_one(1'b0, 8'h08, 32'h00);
        send_one(1'b1, 8'h00, 32'hD1);
        send_one(1'b1, 8'h04, 32'hD2);
        send_one(1'b0, 8'h00, 32'h00);
        send_one(1'b0, 8'h04, 32'h00);
    endtask
endclass

class apb_random_sequence extends apb_sequence;
    `uvm_object_utils(apb_random_sequence)
    int unsigned op_count[2];

    function new(string name = "apb_random_sequence");
        super.new(name);
    endfunction

    virtual task body();
        apb_item tr;
        op_count[0] = 0;
        op_count[1] = 0;
        repeat (100) begin
            tr = apb_item::type_id::create("tr");
            start_item(tr);
            if(!tr.randomize())
                $fatal(1, "[RAND] randomize error");
            op_count[tr.pwrite] ++;
            finish_item(tr);
        end
        if((op_count[0] + op_count[1])== 100)
            $display("[RAND],read=%0d write=%0d", op_count[0], op_count[1]);
        else $fatal(1, "count is error");
        send_one(1'b0, 8'h00, 32'h00);
        send_one(1'b0, 8'h04, 32'h00);
        send_one(1'b0, 8'h08, 32'h00);
    endtask
endclass

class apb_direct_write_sequence extends apb_sequence;
    `uvm_object_utils(apb_direct_write_sequence)
    logic [31:0] write_data = 32'hE1;

    function new(string name = "apb_direct_write_sequence");
        super.new(name);
    endfunction

    virtual task body();
        send_one(1'b1, 8'h00, write_data);
    endtask
endclass

class apb_sequencer extends uvm_sequencer #(apb_item);
    `uvm_component_utils(apb_sequencer)

    function new(string name = "apb_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass

class apb_virtual_sequence extends uvm_sequence;
    `uvm_object_utils(apb_virtual_sequence)
    apb_sequencer sqr;
    apb_reg_block regmodel;
    logic [31:0] initial_data = 32'hA1;
    logic [31:0] write_data = 32'hE1;

    function new(string name = "apb_virtual_sequence");
        super.new(name);
    endfunction

    function void check_status(uvm_status_e status, string op_name);
        if (status !== UVM_IS_OK)
            $fatal(1, "[RAL] %s failed: status=%s", op_name, status.name());
    endfunction

    function void check_read(uvm_status_e status, uvm_reg_data_t actual,
    uvm_reg_data_t expected, string op_name);
        check_status(status, op_name);
        if (actual !== expected)
            $fatal(1, "[RAL] %s mismatch: actual=%h expected=%h",
            op_name, actual, expected);
    endfunction

    virtual task body();
        apb_direct_write_sequence write_seq;
        uvm_status_e status;
        uvm_reg_data_t read_data;

        regmodel.data0.write(status, initial_data, UVM_FRONTDOOR);
        check_status(status, "VIRTUAL DATA0 write");
        write_seq = apb_direct_write_sequence::type_id::create("write_seq");
        write_seq.write_data = write_data;
        write_seq.start(sqr);
        regmodel.data0.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, write_data, "VIRTUAL DATA0 read");
        $display("[VIR] VIRTUAL PASS: initial=%h write=%h",
        initial_data, write_data);
    endtask
endclass

class apb_driver extends uvm_driver #(apb_item);
    `uvm_component_utils(apb_driver)
    virtual apb_if vif;

    function new(string name = "apb_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual apb_if)::get(this,"", "vif", vif))
            $fatal(1, "driver cannot get vif");
    endfunction

    task check_write_during_reset(input logic [7:0] paddr, input logic [31:0] pwdata);
        @(negedge vif. pclk);
        vif.pwrite = 1'b1;
        vif.paddr = paddr;
        vif.pwdata = pwdata;
        vif.psel = 1'b1;
        vif.penable = 1'b0;
        @(negedge vif.pclk);
        vif.penable = 1'b1;
        @(posedge vif.pclk);
        #1ns;
        if(vif.prdata !== 32'h00)
            $fatal(1, "[drv] reset during can not write");
        endtask
      
    virtual task reset_dut();
            vif.psel = 1'b0;
            vif.penable = 1'b0;
            @(negedge vif.pclk);
            #2ns;
            vif.presetn = 1'b0;
            vif.paddr = 8'h00;
            #1ns;
            if(vif.prdata !== 32'h00)
                $fatal(1, "[drv] reset fail: data0 error");
            vif.paddr = 8'h04;
            #1ns;
            if(vif.prdata !== 32'h00)
                $fatal(1, "[drv] reset fail: data1 error");
            $display("[drv] reset pass");
            repeat (3) @(posedge vif.pclk);

            check_write_during_reset(8'h00, 32'hE1);
            check_write_during_reset(8'h04, 32'hE2);
            @(negedge vif.pclk);
            vif.psel = 1'b0;
            vif.paddr = 8'h00;
            vif.penable = 1'b0;
            @(negedge vif.pclk);
            vif.presetn = 1'b1;
    endtask

    virtual task run_phase(uvm_phase phase);
        apb_item tr;
        wait(vif.presetn == 1'b1);
        forever begin
            seq_item_port.get_next_item(tr);
            @(negedge vif.pclk);
            vif.pwrite = tr.pwrite;
            vif.paddr = tr.paddr;
            vif.pwdata = tr.pwdata;
            vif.psel = 1'b1;
            vif.penable =1'b0;
            @(negedge vif.pclk);
            vif.penable = 1'b1;
            @(posedge vif.pclk);
            while (vif.pready !== 1'b1) begin
                @(posedge vif.pclk);
            end
            $display("[drv], pwrite=%b, pwdata=%h, paddr=%h", vif.pwrite, vif.pwdata, vif.paddr);
            tr.prdata = vif.prdata;
            tr.pslverr = vif.pslverr;
            if (!tr.keep_selected) begin
                @(negedge vif.pclk);
                vif.penable = 1'b0;
                vif.psel    = 1'b0;
            end
            seq_item_port.item_done();
        end
    endtask
endclass

class apb_monitor extends uvm_monitor;
    `uvm_component_utils(apb_monitor)
    uvm_analysis_port #(apb_item) ap;
    uvm_analysis_port #(apb_item) predict_ap;
    virtual apb_if vif;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual apb_if)::get(this,"", "vif", vif))   
            $fatal(1,"monitor can not get vif");
    endfunction    

    function new(string name = "apb_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
        predict_ap = new("predict_ap", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        apb_item tr;
        forever begin
            @(posedge vif.pclk);
            if(vif.presetn == 1'b0) begin
                tr = apb_item::type_id::create("tr");
                $display("[MON] apb is reset");
                tr.presetn = vif.presetn;
                ap.write(tr);
            end
            if(vif.presetn == 1'b1 && vif.penable == 1'b1 && vif.psel == 1'b1 && vif.pready == 1'b1) begin
                tr = apb_item::type_id::create("tr");
                tr.paddr = vif.paddr;
                tr.pwrite = vif.pwrite;
                tr.pwdata =vif.pwdata;
                tr.presetn = vif.presetn;
                tr.penable = vif.penable;
                tr.psel = vif.psel;
                tr.pready = vif.pready;
                tr.prdata = vif.prdata;
                tr.pslverr = vif.pslverr;
                $display("[MON]paddr=%h, pwrite=%h, pwdata=%h, presetn=%b, penable=%b, psel=%b, pready=%b, prdata=%h, pslverr=%b",
                tr.paddr, tr.pwrite, tr.pwdata, tr.presetn, tr.penable, tr.psel, tr.pready, tr.prdata, tr.pslverr);
                ap.write(tr);
                if(tr.pslverr === 1'b0)
                    predict_ap.write(tr);
            end
        end
    endtask
endclass

class apb_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(apb_scoreboard)
    logic [31:0] expected_data0 = 32'h00;
    logic [31:0] expected_data1 = 32'h00;
    logic [31:0] expected_data2 = 32'h12345678;
    uvm_analysis_imp #(apb_item, apb_scoreboard) imp;

    function new(string name = "apb_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        imp = new("imp", this);
        apb_cg = new();
    endfunction

    covergroup apb_cg with function sample(bit op, bit [7:0] paddr, bit pslverr);
        option.per_instance = 1;
        cp_op: coverpoint op{
            bins write = {1'b1};
            bins read = {1'b0};
        }
        cp_paddr: coverpoint paddr{
            bins data0 = {8'h00};
            bins data1 = {8'h04};
            bins data2 = {8'h08};
            bins invalid_0c = {8'h0C};
        }
        cp_pslverr: coverpoint pslverr{
            bins normal = {1'b0};
            bins error = {1'b1};
        }
        x_op_paddr:cross cp_op, cp_paddr;
    endgroup

    virtual function void write(apb_item tr);
        if(tr.presetn == 1'b0) begin
            expected_data0 = 32'h00;
            expected_data1 = 32'h00;
            expected_data2 = 32'h12345678;
        end
        if(tr.presetn == 1'b1 && tr.penable == 1'b1 && tr.psel == 1'b1 && tr.pready == 1'b1) begin
            case (tr.paddr)
                8'h00: begin
                    if (tr.pslverr !== 1'b0)
                        $fatal(1, "[scb] DATA0 response error");

                    if (tr.pwrite == 1'b1)
                        expected_data0 = tr.pwdata;
                    else if (tr.pwrite == 1'b0) begin
                        if (tr.prdata !== expected_data0)
                            $fatal(1, "[scb] DATA0 read mismatch");
                    end
                end
                8'h04: begin
                    if (tr.pslverr !== 1'b0)
                        $fatal(1, "[scb] DATA1 response error");

                    if (tr.pwrite == 1'b1)
                        expected_data1 = tr.pwdata;
                    else if (tr.pwrite == 1'b0) begin
                        if (tr.prdata !== expected_data1)
                            $fatal(1, "[scb] DATA1 read mismatch");
                    end
                end
                8'h08: begin
                    if (tr.pwrite == 1'b1) begin
                        if (tr.pslverr == 1'b1)
                            $display("[scb] paddr can not write");
                        else $fatal(1, "[scb] DATA2 response error");
                    end
                    if (tr.pwrite == 1'b0) begin
                        if (tr.pslverr == 1'b0) begin
                            if (tr.prdata !== expected_data2)
                         $fatal(1, "[scb] DATA2 read mismatch");
                        end else $fatal(1, "[scb] DATA2 response error");
                    end
                end
                default: begin
                    if(tr.pslverr == 1'b1) begin
                        if( tr.pwrite == 1'b1)
                            $display("[scb] EXPECTED ERROR PASS");
                        if(tr.pwrite == 1'b0) begin
                            if(tr.prdata == 32'h00)
                                $display("[scb] EXPECTED ERROR PASS");
                            else $fatal(1, "[scb] INVALID READ FAIL but prdata not be 0");
                        end
                    end else $fatal(1, "[scb] response error");
                end
             endcase
             apb_cg.sample(tr.pwrite, tr.paddr, tr.pslverr);
        end
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        $display("APB coverage = %0.2f%%", apb_cg.get_inst_coverage());
    endfunction
endclass

class apb_agent extends uvm_agent;
    `uvm_component_utils(apb_agent)
    apb_sequencer sqr;
    apb_driver drv;
    apb_monitor mon;

    function new(string name = "apb_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sqr = apb_sequencer::type_id::create("sqr", this);
        drv = apb_driver::type_id::create("drv", this);
        mon = apb_monitor::type_id::create("mon", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
endclass

class apb_env extends uvm_env;
    `uvm_component_utils(apb_env)
    apb_agent agt;
    apb_scoreboard scb;
    apb_reg_block regmodel;
    apb_reg_adapter adapter;
    uvm_reg_predictor #(apb_item) predictor;

    function new(string name = "apb_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = apb_agent::type_id::create("agt", this);
        scb = apb_scoreboard::type_id::create("scb", this);
        regmodel = apb_reg_block::type_id::create("regmodel", this);
        adapter = apb_reg_adapter::type_id::create("adapter", this);
        predictor = uvm_reg_predictor #(apb_item)::type_id::create("predictor", this);
        regmodel.build();
        regmodel.set_hdl_path_root("tb_uvm_apb.dut");
    endfunction

     virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);
        predictor.map = regmodel.default_map;
        predictor.adapter = adapter;
        agt.mon.predict_ap.connect(predictor.bus_in);
        regmodel.default_map.set_sequencer(agt.sqr, adapter);
        regmodel.default_map.set_auto_predict(0);
    endfunction
endclass

class apb_test extends uvm_test;
    `uvm_component_utils(apb_test)
    apb_sequence seq;
    apb_env env;
    apb_post_reset_sequence reset_seq;
    apb_random_sequence random_seq;
    apb_direct_write_sequence direct_write_seq;
    apb_virtual_sequence vseq;

    function new(string name ="apb_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = apb_env::type_id::create("env", this);
        seq = apb_sequence::type_id::create("seq", this);
        reset_seq = apb_post_reset_sequence::type_id::create("reset_seq", this);
        random_seq = apb_random_sequence::type_id::create("random_seq", this);
        direct_write_seq = apb_direct_write_sequence::type_id::create("direct_write_seq", this);
        vseq = apb_virtual_sequence::type_id::create("vseq", this);
    endfunction

    function void check_status(uvm_status_e status, string op_name);
        if (status !== UVM_IS_OK)
            $fatal(1, "[RAL] %s failed: status=%s", op_name, status.name());
    endfunction

    function void check_read(uvm_status_e status, uvm_reg_data_t actual,
    uvm_reg_data_t expected, string op_name);
        check_status(status, op_name);
        if (actual !== expected)
            $fatal(1, "[RAL] %s mismatch: actual=%h expected=%h",
            op_name, actual, expected);
    endfunction

    function void check_mirror(uvm_reg_data_t actual, uvm_reg_data_t expected,
    string op_name);
        if (actual !== expected)
            $fatal(1, "[RAL] %s mirror value mismatch: actual=%h expected=%h",
            op_name, actual, expected);
    endfunction

    function void check_mirror_desired(uvm_reg_data_t actual1, uvm_reg_data_t expected1,
    uvm_reg_data_t actual2, uvm_reg_data_t expected2, string op_name);
        if (actual1 !== expected1 || actual2 !== expected2)
            $fatal(1, "[RAL] %s mismatch: mirror=%h expected_mirror=%h desired=%h expected_desired=%h",
            op_name, actual1, expected1, actual2, expected2);
    endfunction

    task ral_smoke_test();
        uvm_status_e status;
        uvm_reg_data_t read_data;

        env.regmodel.data0.write(status, 32'h000000A1, UVM_FRONTDOOR);
        check_status(status, "SMOKE DATA0 write");
        env.regmodel.data1.write(status, 32'h000000A2, UVM_FRONTDOOR);
        check_status(status, "SMOKE DATA1 write");
        env.regmodel.data0.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, 32'hA1, "SMOKE DATA0 read");
        env.regmodel.data1.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, 32'hA2, "SMOKE DATA1 read");
        env.regmodel.id_reg.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, 32'h12345678, "SMOKE ID_REG read");
        $display("[RAL] SMOKE PASS");
    endtask

    task ral_mirror_test();
        uvm_status_e status;
        uvm_reg_data_t mirror_data;

        env.regmodel.data0.write(status, 32'h000000B1, UVM_FRONTDOOR);
        check_status(status, "MIRROR DATA0 write");
        mirror_data = env.regmodel.data0.get_mirrored_value();
        check_mirror(mirror_data, 32'hB1, "MIRROR DATA0 value check");
        env.regmodel.data0.mirror(status, UVM_CHECK, UVM_FRONTDOOR);
        check_status(status, "MIRROR DATA0 mirror(UVM_CHECK)");
        $display("[RAL] MIRROR PASS");
    endtask

    task ral_update_test();
        uvm_status_e status;
        uvm_reg_data_t read_data;
        uvm_reg_data_t desired_data;
        uvm_reg_data_t mirror_data;

        env.regmodel.data0.write(status, 32'h000000B1, UVM_FRONTDOOR);
        check_status(status, "UPDATE DATA0 initial write");
        env.regmodel.data0.set(32'h000000C1);
        desired_data = env.regmodel.data0.get();
        if(desired_data === 32'h000000C1)
            $display("[RAL] UPDATE DATA0 after set: desired=%h", desired_data);
        else $fatal(1, "[RAL] UPDATE DATA0 after set desired mismatch: actual=%h expected=000000C1", desired_data);
        mirror_data = env.regmodel.data0.get_mirrored_value();
        check_mirror(mirror_data, 32'hB1, "UPDATE DATA0 mirror before update");
        env.regmodel.data0.update(status, UVM_FRONTDOOR);
        desired_data = env.regmodel.data0.get();
        mirror_data = env.regmodel.data0.get_mirrored_value();
        check_status(status, "UPDATE DATA0 update");
        check_mirror_desired(mirror_data, 32'hC1, desired_data, 32'hC1, "UPDATE DATA0 after update");
        env.regmodel.data0.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, 32'hC1, "UPDATE DATA0 readback");
        $display("[RAL] UPDATE PASS");
    endtask

    task ral_reset_test();
        uvm_status_e status;
        uvm_reg_data_t read_data;
        uvm_reg_data_t desired_data;
        uvm_reg_data_t mirror_data;

        env.regmodel.data0.write(status, 32'h000000D1, UVM_FRONTDOOR);
        check_status(status, "RESET DATA0 initial write");
        env.regmodel.data1.write(status, 32'h000000D2, UVM_FRONTDOOR);
        check_status(status, "RESET DATA1 initial write");
        env.agt.drv.reset_dut();
        mirror_data = env.regmodel.data0.get_mirrored_value();
        check_mirror(mirror_data, 32'hD1, "RESET DATA0 after DUT reset");
        mirror_data = env.regmodel.data1.get_mirrored_value();
        check_mirror(mirror_data, 32'hD2, "RESET DATA1 after DUT reset");
        env.regmodel.reset();
        desired_data = env.regmodel.data0.get();
        mirror_data = env.regmodel.data0.get_mirrored_value();
        check_mirror_desired(mirror_data, 32'h00, desired_data, 32'h00, "RESET DATA0 after model reset");
        desired_data = env.regmodel.data1.get();
        mirror_data = env.regmodel.data1.get_mirrored_value();
        check_mirror_desired(mirror_data, 32'h00, desired_data, 32'h00, "RESET DATA1 after model reset");
        desired_data = env.regmodel.id_reg.get();
        mirror_data = env.regmodel.id_reg.get_mirrored_value();
        check_mirror_desired(mirror_data, 32'h12345678, desired_data, 32'h12345678, "RESET ID_REG after model reset");
        env.regmodel.data0.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, 32'h00, "RESET DATA0 readback");
        env.regmodel.data1.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, 32'h00, "RESET DATA1 readback");
        env.regmodel.id_reg.read(status, read_data, UVM_FRONTDOOR);
        check_read(status, read_data, 32'h12345678, "RESET ID_REG readback");
        $display("[RAL] RESET PASS");
    endtask

    task ral_predict_test();
        uvm_status_e status;
        uvm_reg_data_t read_data;
        uvm_reg_data_t mirror_data;

        env.regmodel.data0.write(status, 32'h000000D1, UVM_FRONTDOOR);
        check_status(status, "PREDICT DATA0 initial write");
        direct_write_seq.start(env.agt.sqr);
        mirror_data = env.regmodel.data0.get_mirrored_value();
        check_mirror(mirror_data, 32'hE1, "PREDICT DATA0 mirror after direct write");
        env.regmodel.data0.read(status, read_data, UVM_FRONTDOOR);
       check_read(status, read_data, 32'hE1, "PREDICT DATA0 readback");
        mirror_data = env.regmodel.data0.get_mirrored_value();
        check_mirror(mirror_data, 32'hE1, "PREDICT DATA0 mirror after read");
        $display("[RAL] PREDICT PASS");
    endtask

    task ral_backdoor_test();
        uvm_status_e status;
        uvm_reg_data_t read_data;

        env.regmodel.data0.write(status, 32'hF1, UVM_FRONTDOOR);
        check_status(status, "BACKDOOR DATA0 frontdoor write");
        env.regmodel.data0.peek(status, read_data);
        check_read(status, read_data, 32'hF1, "BACKDOOR DATA0 peek");
        env.regmodel.data1.write(status, 32'hF2, UVM_FRONTDOOR);
        check_status(status, "BACKDOOR DATA1 frontdoor write");
        env.regmodel.data1.peek(status, read_data);
        check_read(status, read_data, 32'hF2, "BACKDOOR DATA1 peek");
        $display("[RAL] BACKDOOR PASS");
    endtask

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        uvm_top.print_topology();
        seq.start(env.agt.sqr);
        env.agt.drv.reset_dut();
        reset_seq.start(env.agt.sqr);
        random_seq.start(env.agt.sqr);
        ral_smoke_test();
        ral_mirror_test();
        ral_update_test();
        ral_reset_test();
        ral_predict_test();
        ral_backdoor_test();
        vseq.sqr = env.agt.sqr;
        vseq.regmodel = env.regmodel;
        vseq.initial_data = 32'hA1;
        vseq.write_data   = 32'hE1;
        vseq.start(null);
        vseq.initial_data = 32'hA2;
        vseq.write_data   = 32'hE2;
        vseq.start(null);

        repeat (2) @(posedge env.agt.drv.vif.pclk);
        #1ns;
        phase.drop_objection(this);
    endtask
endclass

module tb_uvm_apb;
    logic pclk;
    apb_if bus(pclk);
    apb dut(
        .pclk (bus.pclk),
        .presetn (bus.presetn),
        .psel (bus.psel),
        .penable (bus.penable),
        .pwrite (bus.pwrite),
        .paddr (bus.paddr),
        .pwdata (bus.pwdata),
        .prdata (bus.prdata),
        .pready (bus.pready),
        .pslverr (bus.pslverr)
    );

    initial begin
        pclk = 1'b0;
        forever #5 pclk = ~pclk;
    end 

    initial begin
        uvm_config_db#(virtual apb_if)::set(
            null, "uvm_test_top.env.agt.drv", "vif", bus);
        uvm_config_db#(virtual apb_if)::set(
            null, "uvm_test_top.env.agt.mon", "vif", bus);
        run_test("apb_test");
    end 

    a_setup_access: assert property(
        @(posedge bus.pclk) disable iff (!bus.presetn)
        (bus.psel && !bus.penable) |=> (bus.psel && bus.penable)
    ) 
    else $error("[SVA] setup  not enter access");
    a_stable_consistent: assert property(
        @(posedge bus.pclk) disable iff (!bus.presetn)
        (bus.psel && !bus.penable) |=> $stable({bus.pwrite, bus.paddr}) && (!bus.pwrite || $stable(bus.pwdata))   
    )
    else $error("[SVA] stable  not  consistent");
    a_access_consistent: assert property(
        @(posedge bus.pclk) disable iff (!bus.presetn)
        (bus.psel && bus.penable && !bus.pready) |=> (bus.psel && bus.penable) && $stable({bus.pwrite, bus.paddr}) && (!bus.pwrite || $stable(bus.pwdata))
    )
    else $error("[SVA] access not consistent");
    a_access_quit: assert property(
        @(posedge bus.pclk) disable iff (!bus.presetn)
        (bus.psel && bus.penable && bus.pready) |=> !bus.penable
    )
    else $error("[SVA] access not step out after finish");

    initial begin
        bus.presetn = 1'b0;
        bus.psel = 1'b0;
        bus.penable = 1'b0;
        bus.pwrite = 1'b0;
        bus.paddr = 8'h00;
        bus.pwdata =32'h00;
        repeat (2) @(posedge bus.pclk);
        @(negedge bus.pclk);
        bus.presetn = 1'b1;
    end
endmodule
