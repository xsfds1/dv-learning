class ram_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(ram_scoreboard)
    uvm_tlm_analysis_fifo #(ram_item) fifo_a;
    uvm_tlm_analysis_fifo #(ram_item) fifo_b;
    bit prev_a_write;
    bit prev_b_write;
    bit [7:0] prev_a_addr;
    bit [7:0] prev_b_addr;

    function int get_bwe_type(bit [31:0] bwe);
        if (bwe == 32'hFFFFFFFF)
            return 0;
        else if (bwe == 32'h00000000)
            return 1;
        else if (bwe == 32'hAAAAAAAA)
            return 2;
        else if (bwe == 32'h55555555)
            return 3;
        else if ($countones(bwe) == 1)
            return 4;
        else
            return 5;
    endfunction

    covergroup ram_cg with function sample(bit a_cs, bit a_rwe, bit [31:0] a_bwe,
        bit [7:0] a_addr, bit b_cs, bit b_rwe, bit [31:0] b_bwe, bit [7:0] b_addr);
        option.per_instance = 1;
        
        cp_a_op: coverpoint {a_cs, a_rwe} {
            bins idle  = {2'b00, 2'b01};
            bins read  = {2'b10};
            bins write = {2'b11};
        }
        cp_b_op: coverpoint {b_cs, b_rwe}{
            bins idle  = {2'b00, 2'b01};
            bins read  = {2'b10};
            bins write = {2'b11};
        }
        x_op:cross cp_a_op, cp_b_op;
        cp_addr_relation: coverpoint (a_addr == b_addr)
            iff (a_cs && b_cs) {
            bins same_addr   = {1};
            bins differ_addr = {0};
        }
        cp_a_addr: coverpoint a_addr iff (a_cs) {
            bins first       = {8'h00};
            bins first_next  = {8'h01};
            bins middle      = {[8'h02:8'hFD]};
            bins last_before = {8'hFE};
            bins last        = {8'hFF};
        }
        cp_b_addr: coverpoint b_addr iff (b_cs) {
            bins first       = {8'h00};
            bins first_next  = {8'h01};
            bins middle      = {[8'h02:8'hFD]};
            bins last_before = {8'hFE};
            bins last        = {8'hFF};
        }
        cp_a_bwe: coverpoint get_bwe_type(a_bwe)
            iff (a_cs && a_rwe) {
            bins all_write      = {0};
            bins non_write      = {1};
            bins checkerboard_0 = {2};
            bins checkerboard_1 = {3};
            bins single_bit     = {4};
            bins other_write    = {5};
        }
        cp_b_bwe: coverpoint get_bwe_type(b_bwe)
            iff (b_cs && b_rwe) {
            bins all_write      = {0};
            bins non_write      = {1};
            bins checkerboard_0 = {2};
            bins checkerboard_1 = {3};
            bins single_bit     = {4};
            bins other_write    = {5};
        }
        cp_a_write_b_read: coverpoint
            (prev_a_write && b_cs && !b_rwe && prev_a_addr == b_addr) {
            bins hit = {1};
        }
        cp_b_write_a_read: coverpoint
            (prev_b_write && a_cs && !a_rwe && prev_b_addr == a_addr) {
            bins hit = {1};
        }
    endgroup

    function new(string name = "ram_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        fifo_a = new("fifo_a", this);
        fifo_b = new("fifo_b", this);
        ram_cg = new();
    endfunction
 
    virtual task run_phase(uvm_phase phase);
        ram_item tr_a;
        ram_item tr_b;
        logic [31:0] expected_rdata_a;
        logic [31:0] expected_rdata_b;
        logic [31:0] ref_mem [0:255];
        int count = 0;

        forever begin
            fifo_a.get(tr_a);
            fifo_b.get(tr_b);
            if(tr_a.sample_time !== tr_b.sample_time)
                $fatal(1,"[SCB] sample time mismatch a_sample_time=%0t b_sample_time=%0t",
                tr_a.sample_time, tr_b.sample_time);
            if (tr_a.cs && tr_a.rwe && tr_b.cs && tr_b.rwe &&
                tr_a.addr == tr_b.addr && (tr_a.bwe & tr_b.bwe) != 32'h0)
                $fatal(1, "[SCB] same address write conflict");
            if (tr_a.cs && !tr_a.rwe)
                expected_rdata_a = ref_mem[tr_a.addr];
            if (tr_b.cs && !tr_b.rwe)
                expected_rdata_b = ref_mem[tr_b.addr];
            if (tr_a.cs && tr_a.rwe) begin
                for (int i = 0; i < 32; i++) begin
                    if (tr_a.bwe[i])
                        ref_mem[tr_a.addr][i] = tr_a.wdata[i];
                end
            end
            if (tr_b.cs && tr_b.rwe) begin
                for (int i = 0; i < 32; i++) begin
                    if (tr_b.bwe[i])
                        ref_mem[tr_b.addr][i] = tr_b.wdata[i];
                end
            end
            if(tr_a.rdata !== expected_rdata_a) 
                $fatal(1, "[SCB] A read mismatch");
            else $display("[SCB] a_addr=%h, a_rdata=%h, a_expected=%h",
            tr_a.addr, tr_a.rdata, expected_rdata_a);
            if(tr_b.rdata !== expected_rdata_b) 
                $fatal(1, "[SCB] B read mismatch");
            else $display("[SCB] b_addr=%h, b_rdata=%h, b_expected=%h",
            tr_b.addr, tr_b.rdata, expected_rdata_b);
            count++;
            $display("[SCB] compare count = %0d", count);

            ram_cg.sample(tr_a.cs, tr_a.rwe, tr_a.bwe, tr_a.addr,
                tr_b.cs, tr_b.rwe, tr_b.bwe, tr_b.addr);
            prev_a_write = tr_a.cs && tr_a.rwe && (tr_a.bwe != 0);
            prev_b_write = tr_b.cs && tr_b.rwe && (tr_b.bwe != 0);
            prev_a_addr = tr_a.addr;
            prev_b_addr = tr_b.addr;
        end
    endtask

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        $display("[SCB] RAM coverage = %0.2f%%", ram_cg.get_inst_coverage());
    endfunction
endclass
         