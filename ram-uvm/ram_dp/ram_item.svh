class ram_item extends uvm_sequence_item;
    `uvm_object_utils(ram_item)
    rand logic          cs;
    rand logic          rwe;
    rand logic [31:0]   bwe;
    rand logic [7:0]    addr;
    rand logic [31:0]   wdata;
    logic [31:0]   rdata;
    time sample_time;

    function new(string name = "ram_item");
        super.new(name);
    endfunction
endclass