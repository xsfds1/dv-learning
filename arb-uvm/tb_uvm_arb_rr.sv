`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"

interface arb_if(input logic clk);
    logic          rst_n;
    logic [3:0]    req;      
    logic [3:0]    mask;
    logic [3:0]    lock;
    logic [3:0]    gnt;
    logic          granted;
    logic          locked;
    logic          parked;

    modport dut(
        input clk,
        input rst_n,
        input req,
        input mask,
        input lock,
        output gnt,
        output granted,
        output locked,
        output parked
    );
    modport tb(
        input clk,
        input gnt,
        input granted,
        input locked,
        input parked,
        output rst_n,
        output req,
        output mask,
        output lock
    );
    modport mon(
        input clk,
        input rst_n,
        input req,
        input mask,
        input lock,
        input gnt,
        input granted,
        input locked,
        input parked
    );
endinterface

class arb_item extends uvm_sequence_item;
    `uvm_object_utils(arb_item)
    logic rst_n;
    rand logic [3:0] req;
    rand logic [3:0] mask;
    rand logic [3:0] lock;
    logic [3:0] gnt;
    logic granted;
    logic locked;
    logic parked;

    function new(string name = "arb_item");
        super.new(name);
    endfunction
endclass

class arb_sequence extends uvm_sequence #(arb_item);
    `uvm_object_utils(arb_sequence)

    function new(string name = "arb_sequence");
        super.new(name);
    endfunction

    task send_one(bit [3:0] req, bit [3:0] mask, bit [3:0] lock);
        arb_item tr;
        tr = arb_item::type_id::create("tr");
        start_item(tr);
        tr.req = req;
        tr.mask = mask;
        tr.lock = lock;
        finish_item(tr);
    endtask

    virtual task body();
        send_one(4'b0000, 4'b0000, 4'b0000);
        send_one(4'b0001, 4'b0000, 4'b0000);
        send_one(4'b0010, 4'b0000, 4'b0000);
        send_one(4'b0100, 4'b0000, 4'b0000);
        send_one(4'b1000, 4'b0000, 4'b0000);
        send_one(4'b0000, 4'b0000, 4'b0000);
        repeat (12) send_one(4'b1111, 4'b0000, 4'b0000);
        repeat (8) send_one(4'b0101, 4'b0000, 4'b0000);
        send_one(4'b1001, 4'b1000, 4'b0000);
        repeat (4) send_one(4'b1001, 4'b0000, 4'b0000);
        send_one(4'b1111, 4'b1111, 4'b0000);
        send_one(4'b0000, 4'b0000, 4'b0000);

        send_one(4'b1000, 4'b0000, 4'b1000);
        repeat (3) send_one(4'b0001, 4'b0000, 4'b1000);
        send_one(4'b0000, 4'b1000, 4'b1000);
        repeat (2) send_one(4'b0001, 4'b0000, 4'b0000);
        repeat (2) send_one(4'b0001, 4'b0000, 4'b1000);
        send_one(4'b0000, 4'b0000, 4'b0000);

        for (int i = 1; i < 5; i++) begin
            send_one(4'b1000, 4'b0000, 4'b0000);
            repeat (i) send_one(4'b0000, 4'b0000, 4'b0000);
            send_one(4'b1111, 4'b0000, 4'b0000);
        end

        repeat (2) send_one(4'b1000, 4'b0000, 4'b1000);        
    endtask
endclass

class arb_random_sequence extends arb_sequence;
    `uvm_object_utils(arb_random_sequence)

    function new(string name = "arb_random_sequence");
        super.new(name);
    endfunction

    virtual task body();
        arb_item tr;

        repeat (2) send_one(4'b0000, 4'b0000, 4'b0000);
        repeat (100) begin
            tr = arb_item::type_id::create("tr");
            start_item(tr);
            if(!tr.randomize())
                $fatal(1, "[rand_seq] randomize error");
            finish_item(tr);
        end
        repeat (2) send_one(4'b0000, 4'b0000, 4'b0000);
    endtask
endclass


class arb_sequencer extends uvm_sequencer #(arb_item);
    `uvm_component_utils(arb_sequencer)

    function new(string name = "arb_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass

class arb_driver extends uvm_driver #(arb_item);
    `uvm_component_utils(arb_driver)
    virtual arb_if vif;

    function new(string name = "arb_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual arb_if)::get(this, "", "vif", vif))
        $fatal(1, "[drv] driver cannot get vif");
    endfunction

    virtual task reset_dut();
        @(negedge vif.clk);
        #2ns;
        vif.rst_n = 1'b0;
        vif.req = 4'b0000;
        vif.mask = 4'b0000;
        vif.lock = 4'b0000;
        #1ns;
        if(vif.gnt !== 4'b0000 || vif.granted !== 1'b0 || vif.locked !== 1'b0 || vif.parked !== 1'b0)
            $fatal(1, "[drv] reset fail");
        repeat (2) @(posedge vif.clk);
        @(negedge vif.clk);
        vif.rst_n = 1'b1;
    endtask

    virtual task run_phase(uvm_phase phase);
        arb_item tr;
        wait (vif.rst_n == 1'b1);
        forever begin
            seq_item_port.get_next_item(tr);
            @(negedge vif.clk);
            vif.req = tr.req;
            vif.mask = tr.mask;
            vif.lock = tr.lock;
            @(posedge vif.clk);
            #1ns;
            seq_item_port.item_done();
        end
    endtask
endclass

class arb_monitor extends uvm_monitor;
    `uvm_component_utils(arb_monitor)
    uvm_analysis_port #(arb_item) ap;
    virtual arb_if vif;

    function new(string name = "arb_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual arb_if)::get(this,"", "vif", vif))   
            $fatal(1, "[mon] monitor can not get vif");
    endfunction   

    virtual task run_phase(uvm_phase phase);
        arb_item tr;
        forever begin
            tr = arb_item::type_id::create("tr");
            @(posedge vif.clk);
            tr.rst_n = vif.rst_n;
            tr.req = vif.req;
            tr.mask = vif.mask;
            tr.lock = vif.lock;
            #1ns;
            tr.gnt = vif.gnt;
            tr.granted = vif.granted;
            tr.locked = vif.locked;
            tr.parked = vif.parked;
            ap.write(tr);
        end
    endtask
endclass

class arb_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(arb_scoreboard)
    uvm_analysis_imp #(arb_item, arb_scoreboard) imp;
    int token = 0;
    bit model_locked = 0;
    int locked_id = 0;
  
    function new(string name = "arb_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        imp = new("imp", this);
        arb_cg = new();
    endfunction

    covergroup arb_cg with function sample(bit [3:0] req, bit [3:0] mask, bit [3:0] lock,
        bit [3:0] gnt, bit [1:0] state);
            option.per_instance = 1;
            cp_req: coverpoint req{
                bins combinationas[] = {[0:15]};
            }
            cp_mask: coverpoint mask{
                bins combinationas[] = {[0:15]};
            } 
            cp_lock: coverpoint lock{
                bins combinationas[] = {[0:15]};
            }
            cp_gnt: coverpoint gnt{
                bins gnt_1 = {4'b0001};
                bins gnt_2 = {4'b0010};
                bins gnt_3 = {4'b0100};
                bins gnt_4 = {4'b1000};
            }
            cp_state: coverpoint state{
                bins normal = {2'b00};
                bins locked = {2'b10};
                bins parked = {2'b01};
            }
    endgroup

    virtual function void write(arb_item tr);
        int idx;
        int winner;
        int next_token;
        bit next_locked;
        int next_locked_id;
        logic [3:0] expected_gnt;
        logic expected_granted;
        logic expected_parked;
        logic expected_locked;

        winner = -1;
        next_token = token;
        expected_gnt = 4'b0000;
        expected_granted = 1'b0;
        expected_parked = 1'b0;
        next_locked = model_locked;
        next_locked_id = locked_id;
        expected_locked = 1'b0;

        if (tr.rst_n === 1'b0) begin
            next_token = 0;
            next_locked = 0;
            next_locked_id = 0;
        end
        else if (model_locked) begin
            expected_gnt[locked_id] = 1'b1;
            expected_granted = 1'b1;
            expected_locked = 1'b1;
            if (tr.lock[locked_id] == 1'b0) begin
                next_locked = 0;
                next_token = (locked_id + 1) % 4;
            end
        end
        else begin
            for (int i = 0; i < 4; i++) begin
                idx = (token + i) % 4;
                if (tr.req[idx] && !tr.mask[idx]) begin
                    winner = idx;
                    break;
                end
            end
            if (winner != -1) begin
                expected_gnt[winner] = 1'b1;
                expected_granted = 1'b1;
                if (tr.lock[winner]) begin
                    next_locked = 1;
                    next_locked_id = winner;
                    next_token = winner;
                end
                else begin
                    next_token = (winner + 1) % 4;
                end
            end
            else begin
                expected_gnt = 4'b0001;
                expected_granted = 1'b1;
                expected_parked = 1'b1;
                next_token = (token + 1) % 4;
            end
        end     

        if (tr.gnt !== expected_gnt)
            $fatal(1, "[scb] gnt mismatch: expected=%b actual=%b", expected_gnt, tr.gnt);
        if (tr.granted !== expected_granted || tr.parked !== expected_parked || tr.locked !== expected_locked)
            $fatal(1, "[scb] flags mismatch: granted exp=%b got=%b, parked exp=%b got=%b, locked exp=%b got=%b",
                expected_granted, tr.granted, expected_parked, tr.parked, expected_locked, tr.locked);
        token = next_token;
        model_locked = next_locked;
        locked_id = next_locked_id; 

        if (tr.rst_n === 1'b1)
            arb_cg.sample(tr.req, tr.mask, tr.lock, tr.gnt,{tr.locked, tr.parked});
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        $display("ARB_RR coverage = %0.2f%%", arb_cg.get_inst_coverage());
    endfunction
endclass            

class arb_agent extends uvm_agent;
    `uvm_component_utils(arb_agent);
    arb_driver drv;
    arb_monitor mon;
    arb_sequencer sqr;
    
    function new(string name = "arb_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        drv = arb_driver::type_id::create("drv", this);
        mon = arb_monitor::type_id::create("mon", this);
        sqr = arb_sequencer::type_id::create("sqr", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
endclass

class arb_env extends uvm_env;
    `uvm_component_utils(arb_env)
    arb_agent agt;
    arb_scoreboard scb;

    function new(string name = "arb_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = arb_agent::type_id::create("agt", this);
        scb = arb_scoreboard::type_id::create("scb", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);
    endfunction
endclass

class arb_test extends uvm_test;
    `uvm_component_utils(arb_test);
    arb_sequence seq;
    arb_env env;
    arb_random_sequence rand_seq;

    function new(string name = "arb_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        seq = arb_sequence::type_id::create("seq", this);
        env = arb_env::type_id::create("env", this);
        rand_seq = arb_random_sequence::type_id::create("rand_seq", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        uvm_top.print_topology();
        seq.start(env.agt.sqr);
        #1ns;
        env.agt.drv.reset_dut();
        seq.start(env.agt.sqr);
        rand_seq.start(env.agt.sqr);
        #1ns;
        phase.drop_objection(this);
    endtask
endclass

module tb_uvm_arb_rr;
    logic clk;
    arb_if bus(clk);
    CBB_ARB_RR #(
        .NUM_MASTERS(4),
        .OUTPUT_MODE(1),
        .PARK_MODE(1),
        .PARK_INDEX(0)
    ) dut(
        .clk (bus.clk),
        .rst_n (bus.rst_n),
        .req (bus.req),
        .mask (bus.mask),
        .lock (bus.lock),
        .gnt (bus.gnt),
        .granted (bus.granted),
        .locked (bus.locked),
        .parked (bus.parked)
    );

 initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end 

    initial begin
        uvm_config_db#(virtual arb_if)::set(
            null, "uvm_test_top.env.agt.drv", "vif", bus);
        uvm_config_db#(virtual arb_if)::set(
            null, "uvm_test_top.env.agt.mon", "vif", bus);
        run_test("arb_test");
    end 

    a_gnt_only: assert property(
        @(posedge bus.clk) disable iff (!bus.rst_n)
        $onehot0(bus.gnt)
    )
    else $error("[SVA] gnt can not authorize exceeds one device");
    a_gnt_consistent: assert property(
        @(posedge bus.clk) disable iff (!bus.rst_n)
        bus.granted == (bus.gnt != 4'b0000)
    )
    else $error("[SVA] gnt and granted must be consistent");
    a_lock_legal: assert property(
        @(posedge bus.clk) disable iff (!bus.rst_n)
        bus.locked == 1'b1 |-> (bus.granted && !bus.parked)
    )
    else $error("[SVA] locked must be granted and not be parked");
    a_park_right: assert property(
        @(posedge bus.clk) disable iff (!bus.rst_n)
        bus.parked == 1'b1 |-> (bus.gnt == 4'b0001 && bus.granted && !bus.locked)
    )
    else $error("[SVA] parked must be right goal");

    initial begin
        bus.rst_n = 1'b0;
        bus.req = 4'b0000;
        bus.mask = 4'b0000;
        bus.lock = 4'b0000;
        repeat (2) @(posedge bus.clk);
        @(negedge bus.clk);
        bus.rst_n = 1'b1;
    end
endmodule





        



