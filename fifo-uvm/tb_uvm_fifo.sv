`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"

interface fifo_if(input logic clk);

    logic rst_n;
    logic wr_en;
    logic rd_en;
    logic [7:0] wdata;
    logic [7:0] rdata;
    logic empty;
    logic full;

    modport dut (
        input clk,
        input rst_n,
        input wr_en,
        input rd_en,
        input wdata,
        output rdata,
        output empty,
        output full
    );
    modport tb (
        input clk,
        input rdata,
        input empty,
        input full,
        output wdata,
        output rst_n,
        output wr_en,
        output rd_en
    );
    modport mon(
        input clk,
        input rdata,
        input empty,
        input full,
        input wdata,
        input rst_n,
        input wr_en,
        input rd_en
    );
endinterface

class fifo_item extends uvm_sequence_item;
    `uvm_object_utils(fifo_item)
    
    rand logic do_write;
    rand logic do_read;
    rand logic [7:0] data;
    logic [7:0]observed_rdata;
    logic observed_empty;
    logic observed_full;
    logic rst_n; 

    constraint op_dist{
        {do_write, do_read} dist{
            2'b00 := 1,
            2'b10 := 4,
            2'b01 := 3,
            2'b11 := 2
        };
    }

    function new(string name = "fifo_item");
        super.new(name);
    endfunction
endclass

class fifo_write_item extends fifo_item;
    `uvm_object_utils(fifo_write_item)

    constraint write_only{
        do_write == 1'b1; 
        do_read == 1'b0; 
    }

    function new(string name = "fifo_write_item");
        super.new(name);
    endfunction
endclass

class fifo_sequence extends uvm_sequence #(fifo_item);
    `uvm_object_utils(fifo_sequence)

    function new(string name = "fifo_sequence");
        super.new(name);
    endfunction
    task send_one(bit do_write, bit do_read, logic [7:0] data);
        fifo_item tr;
        tr = fifo_item::type_id::create("tr");
        start_item(tr);
        tr.do_write = do_write;
        tr.do_read = do_read;
        tr.data = data;
        finish_item(tr);
    endtask

    virtual task body();
        send_one(1'b1, 1'b0, 8'hA1);
        send_one(1'b0, 1'b1, 8'h00);
        repeat (2) send_one(1'b0, 1'b0, 8'h00);
        send_one(1'b1, 1'b0, 8'hB1);
        repeat (2) send_one(1'b0, 1'b0, 8'h00);
        send_one(1'b1, 1'b0, 8'hB2);
        send_one(1'b1, 1'b0, 8'hB3);
        send_one(1'b1, 1'b0, 8'hB4);
        repeat (2) send_one(1'b0, 1'b0, 8'h00);
        send_one(1'b1, 1'b0, 8'hFF);
        repeat (4) send_one(1'b0, 1'b1, 8'h00);
        send_one(1'b0, 1'b1, 8'h00);
        send_one(1'b1, 1'b1, 8'hC1);
        send_one(1'b1, 1'b1, 8'hC2);
        send_one(1'b1, 1'b0, 8'hC3);
        send_one(1'b1, 1'b0, 8'hC4);
        send_one(1'b1, 1'b0, 8'hC5);
        send_one(1'b1, 1'b1, 8'hFF);
        repeat (3) send_one(1'b0, 1'b1, 8'h00);
        send_one(1'b1, 1'b0, 8'hD1);
        send_one(1'b1, 1'b0, 8'hD2);
        send_one(1'b0, 1'b1, 8'h00);
    endtask
endclass

class fifo_post_reset_sequence extends fifo_sequence;
    `uvm_object_utils(fifo_post_reset_sequence)

    function new(string name = "fifo_post_reset_sequence");
        super.new(name);
    endfunction

    virtual task body();
        send_one(1'b0, 1'b1, 8'h00);
        send_one(1'b1, 1'b0, 8'h55);
        send_one(1'b0, 1'b1, 8'h00);
    endtask
endclass

class fifo_random_sequence extends fifo_sequence;
    `uvm_object_utils(fifo_random_sequence)
    int unsigned op_count[4];
    
    function new(string name = "fifo_random_sequence");
        super.new(name);
    endfunction

    virtual task body();
        fifo_item tr;
        op_count[0] = 0;
        op_count[1] = 0;
        op_count[2] = 0;
        op_count[3] = 0;
        repeat (100) begin
            tr = fifo_item::type_id::create("tr");
            start_item(tr);
            if(!tr.randomize())
                $fatal(1, "randomize error");
            op_count[{tr.do_write, tr.do_read}]++;
            finish_item(tr);
        end
        if((op_count[0] + op_count[1] + op_count[2] + op_count[3]) == 100)
            $display("[RAND], idle=%0d read=%0d write=%0d both=%0d",
            op_count[0], op_count[1], op_count[2], op_count[3]);
        else $fatal(1, "count is error");

        repeat (4) send_one(1'b0, 1'b1, 8'h00);
        send_one(1'b0, 1'b0, 8'h00);
    endtask
endclass

class fifo_driver extends uvm_driver #(fifo_item);
    `uvm_component_utils(fifo_driver)
    virtual fifo_if vif;

    function new(string name = "fifo_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual fifo_if)::get(this,"", "vif", vif))
        $fatal(1, "driver cannot get vif");
    endfunction

    virtual task reset_dut();
        @(negedge vif.clk);
        vif.wr_en = 1'b0;
        vif.rd_en = 1'b0;
        #2ns;
        vif.rst_n = 1'b0;
        #1ns;
        if(vif.rdata == 8'h00 && vif.empty == 1'b1 && vif.full == 1'b0)
            $display("[RESET]: ASYNC PASS");
        else 
            $fatal(1,"RESET ERROR");
        @(negedge vif.clk);
        vif.wr_en = 1'b1;
        vif.rd_en = 1'b0;
        vif.wdata = 8'hAA;
        @(posedge vif.clk);
        #1ns;
        @(negedge vif.clk);
        vif.wr_en = 1'b0;
        vif.rd_en = 1'b1;
        vif.wdata = 8'h00;
        @(posedge vif.clk);
        #1ns;
        @(negedge vif.clk);
        vif.wr_en = 1'b1;
        vif.rd_en = 1'b1;
        vif.wdata = 8'hBB;
        @(posedge vif.clk);
        #1ns;
        vif.wr_en = 1'b0;
        vif.rd_en = 1'b0;
        @(negedge vif.clk);
        vif.rst_n = 1'b1;
    endtask

    virtual task run_phase(uvm_phase phase);
        fifo_item tr;

        wait (vif.rst_n == 1'b1);
        forever begin
            seq_item_port.get_next_item(tr);
            `uvm_info("DRV", $sformatf("RECEIVED wr_en=%b rd_en=%b data=%h",
            tr.do_write, tr.do_read, tr.data), UVM_HIGH)
            @(negedge vif.clk);
            vif.wr_en = tr.do_write;
            vif.rd_en = tr.do_read;
            vif.wdata = tr.data;
            @(posedge vif.clk);
            #1ns;
            vif.wr_en = 1'b0;
            vif.rd_en = 1'b0;
            seq_item_port.item_done();
        end
    endtask 
endclass

class fifo_monitor extends uvm_monitor;
    `uvm_component_utils(fifo_monitor)

    uvm_analysis_port #(fifo_item) ap;
    virtual fifo_if vif;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual fifo_if)::get(this,"", "vif", vif))
        $fatal(1, "monitor cannot get vif");
    endfunction

    virtual task run_phase(uvm_phase phase);
        fifo_item tr;
        forever begin
            @(posedge vif.clk);
            tr = fifo_item::type_id::create("tr");
            tr.rst_n = vif.rst_n;
            tr.do_write = vif.wr_en;
            tr.do_read = vif.rd_en;
            tr.data = vif.wdata;
            #1;
            tr.observed_rdata = vif.rdata;
            tr.observed_empty = vif.empty;
            tr.observed_full = vif.full;
            $display("[MONITOR]rst_n=%b wr_en=%b rd_en=%b data=%h rdata=%h empty=%b full=%b",
            tr.rst_n, tr.do_write, tr.do_read, tr.data, tr.observed_rdata, tr.observed_empty, tr.observed_full);
            ap.write(tr);
        end
    endtask

    function new(string name = "fifo_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction
endclass

class fifo_sequencer extends uvm_sequencer #(fifo_item);
    `uvm_component_utils(fifo_sequencer)

    function new(string name = "fifo_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass

class fifo_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(fifo_scoreboard)
    logic [7:0] expected_q[$];
    logic [7:0] expected_rdata = 8'h00;
    
    covergroup fifo_cg with function sample(bit [1:0] op, int depth_before);
        option.per_instance = 1;
        cp_op: coverpoint op{
            bins idle = {2'b00};
            bins read_only = {2'b01}; 
            bins write_only = {2'b10};
            bins read_write = {2'b11};
        }
        cp_state: coverpoint depth_before{
            bins empty = {0};
            bins middle = {[1:3]};
            bins full = {4};
        }
        x_op_state: cross cp_op, cp_state;
    endgroup

    function new(string name = "fifo_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        fifo_cg = new();
    endfunction

    uvm_analysis_imp #(fifo_item, fifo_scoreboard) imp;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
    endfunction
    
    virtual function void write(fifo_item tr);
        int size_before;

        if(tr.rst_n == 1'b0) begin
            expected_q.delete();
            expected_rdata = 8'h00;
        end else begin
            size_before = expected_q.size();

            fifo_cg.sample({tr.do_write, tr.do_read}, size_before);

            if(tr.do_read == 1'b1) begin
                if(size_before > 0) begin
                    expected_rdata = expected_q[0];
                    expected_q.pop_front();
                end
            end
            if(tr.do_write == 1'b1) begin
                if(size_before < 4)
                    expected_q.push_back(tr.data);
            end
        end
        if(tr.observed_rdata !== expected_rdata)
            $fatal(1, "[SCB] DATA FAIL: expecte=%h actual=%h",
            expected_rdata, tr.observed_rdata);
        if(tr.observed_empty !== (expected_q.size() == 0))
            $fatal(1, "[SCB] EMPTY FAIL: expecte=%b actual=%b",
            (expected_q.size() == 0), tr.observed_empty);
        if(tr.observed_full !== (expected_q.size() == 4))
            $fatal(1, "[SCB] FULL FAIL: expecte=%b actual=%b",
            (expected_q.size() == 4), tr.observed_full);

        $display("[SCB PASS] wr_en=%b rd_en=%b data=%h rdata=%h empty=%b full=%b",
        tr.do_write, tr.do_read, tr.data, tr.observed_rdata, tr.observed_empty, tr.observed_full);
    endfunction

    virtual function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if(expected_q.size() == 0)
            $display("[SCB] DRAIN PASS");
        else
            $fatal(1,"[SCB] DRAIN ERROR: size=%d", expected_q.size());
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        $display("FIFO coverage = %0.2f%%", fifo_cg.get_inst_coverage());
    endfunction

endclass

class fifo_agent extends uvm_agent;
    `uvm_component_utils(fifo_agent)

    fifo_driver drv;
    fifo_monitor mon;
    fifo_sequencer sqr;

    function new(string name = "fifo_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        drv = fifo_driver::type_id::create("drv", this);
        mon = fifo_monitor::type_id::create("mon", this);
        sqr = fifo_sequencer::type_id::create("sqr", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction

endclass

class fifo_env extends uvm_env;
    `uvm_component_utils(fifo_env)

    fifo_scoreboard scb;
    fifo_agent agt;

    virtual function void build_phase (uvm_phase phase);
        super.build_phase(phase);
        agt = fifo_agent::type_id::create("agt", this);
        scb = fifo_scoreboard::type_id::create("scb", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.ap.connect(scb.imp);
    endfunction

    function new(string name = "fifo_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass


class fifo_test extends uvm_test;
    `uvm_component_utils(fifo_test)
    fifo_sequence seq;
    fifo_post_reset_sequence post_seq;
    fifo_random_sequence random_seq;

    function new(string name = "fifo_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    fifo_env env;

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = fifo_env::type_id::create("env", this); 
    endfunction 

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        
        uvm_top.print_topology();
        $display("FIFO UVM TEST STARTED");
        seq = fifo_sequence::type_id::create("seq", this);
        seq.start(env.agt.sqr);
        #1ns;
        env.agt.drv.reset_dut();
        post_seq = fifo_post_reset_sequence::type_id::create("post_seq", this);
        random_seq = fifo_random_sequence::type_id::create("random_seq", this);
        post_seq.start(env.agt.sqr);
        random_seq.start(env.agt.sqr);
        #1ns;
        phase.drop_objection(this);
    endtask
endclass

class fifo_smoke_test extends fifo_test;
    `uvm_component_utils(fifo_smoke_test)

    function new(string name = "fifo_smoke_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info ("SMOKE", "FIFO smoke test started", UVM_LOW)

        post_seq = fifo_post_reset_sequence::type_id::create("post_seq", this);
        post_seq.start(env.agt.sqr);
        #1ns;
        phase.drop_objection(this);
    endtask
endclass

class fifo_write_test extends fifo_test;
    `uvm_component_utils(fifo_write_test)

    function new(string name = "fifo_write_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        fifo_item::type_id::set_type_override(fifo_write_item::get_type());
        super.build_phase(phase);
    endfunction
endclass                              

module tb_uvm_fifo;
    logic clk;

    fifo_if bus(clk);
    fifo dut(
        .clk     (bus.clk),
        .rst_n   (bus.rst_n),
        .wr_en   (bus.wr_en),
        .rd_en   (bus.rd_en),
        .wdata   (bus.wdata),
        .rdata   (bus.rdata),
        .empty   (bus.empty),
        .full    (bus.full)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end 

    initial begin
        bus.rst_n = 1'b0;
        bus.wr_en = 1'b0;
        bus.rd_en = 1'b0; 
        bus.wdata = 8'h00;
        repeat (2) @(posedge clk);
        @(negedge clk);
        bus.rst_n = 1'b1;
    end

    initial begin
        uvm_config_db#(virtual fifo_if)::set(
            null, "uvm_test_top.env.agt.mon", "vif", bus);

        uvm_config_db#(virtual fifo_if)::set(
            null, "uvm_test_top.env.agt.drv", "vif", bus);

        run_test("fifo_test");
    end 
    a_no_both_flags: assert property(
        @(posedge bus.clk) disable iff (!bus.rst_n)
        !(bus.empty == 1'b1 && bus.full == 1'b1)
    ) 
    else $error("[SVA] empty and full can not be 1");
    a_empty_read_blocked: assert property(
        @(posedge bus.clk) disable iff (!bus.rst_n)
        (bus.empty && bus.rd_en && !bus.wr_en) |=> bus.empty
    )
    else $error("[SVA] empty can not read");
    a_full_write_blocked: assert property(
        @(posedge bus.clk) disable iff(!bus.rst_n)
        (bus.full && bus.wr_en && !bus.rd_en) |=> bus.full
    )
    else $error("[SVA] full can not write");
    a_empty_matches_count: assert property(
        @(posedge bus.clk) disable iff(!bus.rst_n)
        bus.empty == (dut.count == 3'd0)
    )
    else $error("[SVA] empty does not match count");
    a_full_matches_count: assert property(
        @(posedge bus.clk) disable iff(!bus.rst_n)
        bus.full == (dut.count == 3'd4)
    )
    else $error("[SVA] full does not match count");
endmodule


