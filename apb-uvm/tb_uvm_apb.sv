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

class apb_sequencer extends uvm_sequencer #(apb_item);
    `uvm_component_utils(apb_sequencer)

    function new(string name = "apb_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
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
    virtual apb_if vif;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual apb_if)::get(this,"", "vif", vif))   
            $fatal(1,"monitor can not get vif");
    endfunction    

    function new(string name = "apb_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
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

    function new(string name = "apb_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = apb_agent::type_id::create("agt", this);
        scb = apb_scoreboard::type_id::create("scb", this);
    endfunction

     virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);
    endfunction
endclass

class apb_test extends uvm_test;
    `uvm_component_utils(apb_test)
    apb_sequence seq;
    apb_env env;
    apb_post_reset_sequence reset_seq;
    apb_random_sequence random_seq;

    function new(string name ="apb_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = apb_env::type_id::create("env", this);
        seq = apb_sequence::type_id::create("seq", this);
        reset_seq = apb_post_reset_sequence::type_id::create("reset_seq", this);
        random_seq = apb_random_sequence::type_id::create("random_seq", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        uvm_top.print_topology();
        seq.start(env.agt.sqr);
        env.agt.drv.reset_dut();
        reset_seq.start(env.agt.sqr);
        random_seq.start(env.agt.sqr);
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



