class ram_sequence extends uvm_sequence #(ram_item);
    `uvm_object_utils(ram_sequence)
    logic cs;
    logic rwe;
    logic [31:0] bwe;
    logic [7:0] addr;
    logic [31:0] data;

    function new(string name = "ram_sequence");
        super.new(name);
    endfunction

    task send_one(bit cs, bit rwe, bit [31:0] bwe, bit[7:0] addr, bit[31:0] wdata);
        ram_item tr;
        tr = ram_item::type_id::create("tr");
        start_item(tr);
        tr.cs = cs;
        tr.rwe = rwe;
        tr.bwe = bwe;
        tr.addr = addr;
        tr.wdata = wdata;
        finish_item(tr);
    endtask

    virtual task body();
        send_one(cs, rwe, bwe, addr, data);
    endtask
endclass