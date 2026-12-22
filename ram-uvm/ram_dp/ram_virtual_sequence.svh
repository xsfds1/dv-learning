class ram_virtual_sequence extends uvm_sequence;
    `uvm_object_utils(ram_virtual_sequence)
    ram_sequencer sqr_a;
    ram_sequencer sqr_b;

    function new(string name = "ram_virtual_sequence");
        super.new(name);
    endfunction

    // 同一拍并行发送 A、B 两路请求，每路参数依次为 cs、rwe、bwe、addr、data。
    task send_pair(bit cs_a, bit rwe_a, bit [31:0] bwe_a,
        bit [7:0] addr_a, bit [31:0] data_a, bit cs_b, bit rwe_b,
        bit [31:0] bwe_b, bit [7:0] addr_b, bit [31:0] data_b
    );
        ram_sequence seq_a;
        ram_sequence seq_b;
        seq_a = ram_sequence::type_id::create("seq_a");
        seq_b = ram_sequence::type_id::create("seq_b");
        seq_a.cs = cs_a;
        seq_a.rwe = rwe_a;
        seq_a.bwe = bwe_a;
        seq_a.addr = addr_a;
        seq_a.data = data_a;
        seq_b.cs = cs_b;
        seq_b.rwe = rwe_b;
        seq_b.bwe = bwe_b;
        seq_b.addr = addr_b;
        seq_b.data = data_b;
        fork
            seq_a.start(sqr_a);
            seq_b.start(sqr_b);
        join
    endtask

    virtual task body();
        // T01: 两端口同时写入不同地址，再各自读回 A1 和 B1。
        send_pair(1, 1, '1, 8'h01, 32'hA1, 1, 1, '1, 8'h02, 32'hB1);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);

        // T02: 交换读地址，确认 A 能读到 B1，B 能读到 A1。
        send_pair(1, 0, '0, 8'h02, '0, 1, 0, '0, 8'h01, '0);

        // T03: 两端口轮流写入，另一端口同时读不同地址，写端口保持上次读值。
        send_pair(1, 1, '1, 8'h01, 32'hC1, 1, 0, '0, 8'h02, '0);
        send_pair(1, 0, '0, 8'h01, '0, 1, 1, '1, 8'h02, 32'hC2);
        // 同址双读（兼测 T10），两口均应读到刚写入 02 的 C2。
        send_pair(1, 0, '0, 8'h02, '0, 1, 0, '0, 8'h02, '0);

        // T04: 连续覆盖同一地址，再连续切换读地址，检查最后写入的 D3 和 E3。
        send_pair(1, 1, '1, 8'h01, 32'hD1, 1, 1, '1, 8'h02, 32'hE1);
        send_pair(1, 1, '1, 8'h01, 32'hD2, 1, 1, '1, 8'h02, 32'hE2);
        send_pair(1, 1, '1, 8'h01, 32'hD3, 1, 1, '1, 8'h02, 32'hE3);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        send_pair(1, 0, '0, 8'h02, '0, 1, 0, '0, 8'h01, '0);
        repeat (3) send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        // 连续写入六个不同地址，再交换端口逐一读回，检查中间各拍有无漏写。
        send_pair(1, 1, '1, 8'h10, 32'hD4, 1, 1, '1, 8'h20, 32'hE4);
        send_pair(1, 1, '1, 8'h11, 32'hD5, 1, 1, '1, 8'h21, 32'hE5);
        send_pair(1, 1, '1, 8'h12, 32'hD6, 1, 1, '1, 8'h22, 32'hE6);
        send_pair(1, 0, '0, 8'h20, '0, 1, 0, '0, 8'h10, '0);
        send_pair(1, 0, '0, 8'h21, '0, 1, 0, '0, 8'h11, '0);
        send_pair(1, 0, '0, 8'h22, '0, 1, 0, '0, 8'h12, '0);

        // T05: 先全写，再依次更新低字节、禁止全部位写入、更新高字节。
        send_pair(1, 1, '1, 8'h01, 32'hAAAA, 1, 1, '1, 8'h02, 32'hBBBB);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        send_pair(1, 1, 32'hFF, 8'h01, 32'hCCCC, 1, 1, 32'hFF, 8'h02, 32'hDDDD);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        send_pair(1, 1, '0, 8'h01, '0, 1, 1, '0, 8'h02, '0);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        send_pair(1, 1, 32'hFF000000, 8'h01, 32'h12000000, 1, 1, 32'hFF000000, 8'h02, 32'h34000000);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        // 读时改变 bwe 和 wdata，两口读值应保持为 1200AACC 和 3400BBDD。
        send_pair(1, 0, '1, 8'h01, '0, 1, 0, '1, 8'h02, '0);
        send_pair(1, 0, '0, 8'h01, '1, 1, 0, '0, 8'h02, '1);
        send_pair(1, 0, '1, 8'h01, '1, 1, 0, '1, 8'h02, '1);

        // T06: 清零后用互补掩码分两次写满，再按交替位清零，每轮都跨端口读回。
        send_pair(1, 1, '1, 8'h03, '0, 1, 1, '1, 8'h04, '0);
        send_pair(1, 1, 32'hAAAAAAAA, 8'h03, '1, 1, 1, 32'h55555555, 8'h04, '1);
        send_pair(1, 0, '0, 8'h03, '0, 1, 0, '0, 8'h04, '0);
        send_pair(1, 0, '0, 8'h04, '0, 1, 0, '0, 8'h03, '0);
        send_pair(1, 1, 32'h55555555, 8'h03, '1, 1, 1, 32'hAAAAAAAA, 8'h04, '1);
        send_pair(1, 0, '0, 8'h03, '0, 1, 0, '0, 8'h04, '0);
        send_pair(1, 0, '0, 8'h04, '0, 1, 0, '0, 8'h03, '0);
        send_pair(1, 1, 32'hAAAAAAAA, 8'h03, '0, 1, 1, 32'h55555555, 8'h04, '0);
        send_pair(1, 0, '0, 8'h03, '0, 1, 0, '0, 8'h04, '0);
        send_pair(1, 0, '0, 8'h04, '0, 1, 0, '0, 8'h03, '0);
        // 只清除 03 的 bit 0 和 04 的 bit 31，预期分别读回 55555554 和 2AAAAAAA。
        send_pair(1, 1, 32'h01, 8'h03, '0, 1, 1, 32'h80000000, 8'h04, '0);
        send_pair(1, 0, '0, 8'h03, '0, 1, 0, '0, 8'h04, '0);

        // T07: 写入首尾地址 00、FF 及相邻地址 01、FE，交换端口读回。
        send_pair(1, 1, '1, 8'h00, 32'h11111111, 1, 1, '1, 8'hFF, '1);
        send_pair(1, 1, '1, 8'h01, 32'h22222222, 1, 1, '1, 8'hFE, 32'hEEEEEEEE);
        send_pair(1, 0, '0, 8'hFF, '0, 1, 0, '0, 8'h00, '0);
        send_pair(1, 0, '0, 8'hFE, '0, 1, 0, '0, 8'h01, '0);
        // 从另一端口改写首尾地址，检查相邻地址的内容是否保持。
        send_pair(1, 1, '1, 8'hFF, 32'hABCD1234, 1, 1, '1, 8'h00, 32'h56789ABC);
        send_pair(1, 0, '0, 8'h00, '0, 1, 0, '0, 8'hFF, '0);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'hFE, '0);

        // T08: 片选关闭与端口独立控制。先读出 AACC 和 BBDD 作为保持值。
        send_pair(1, 1, '1, 8'h01, 32'hAACC, 1, 1, '1, 8'h02, 32'hBBDD);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        // 同时禁用两口，尝试写入并交换地址读，恢复片选后确认原数据未变。
        send_pair(0, 1, '1, 8'h01, 32'hA1, 0, 1, '1, 8'h02, 32'hB1);
        send_pair(0, 0, '1, 8'h02, '0, 0, 0, '1, 8'h01, '0);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        // 仅使能 A，检查 B 的输出保持且 B2 未写入。
        send_pair(1, 1, '1, 8'h01, 32'hA2, 0, 1, '1, 8'h02, 32'hB2);
        send_pair(1, 0, '0, 8'h01, '0, 0, 0, '0, 8'h01, '0);
        send_pair(1, 0, '0, 8'h02, '0, 1, 0, '0, 8'h01, '0);
        // 仅使能 B，检查 A 的输出保持且 A3 未写入。
        send_pair(0, 1, '1, 8'h01, 32'hA3, 1, 1, '1, 8'h02, 32'hB3);
        send_pair(0, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h02, '0);

        // T09: 分两拍写同一地址，先 A 后 B，两口应读回 B5。
        send_pair(1, 1, '1, 8'h01, 32'hA5, 0, 0, '0, 8'h01, '0);
        send_pair(0, 0, '0, 8'h01, '0, 1, 1, '1, 8'h01, 32'hB5);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h01, '0);
        // 交换写入顺序，先 B 后 A，两口应读回 D5。
        send_pair(0, 0, '0, 8'h01, '0, 1, 1, '1, 8'h01, 32'hC5);
        send_pair(1, 1, '1, 8'h01, 32'hD5, 0, 0, '0, 8'h01, '0);
        send_pair(1, 0, '0, 8'h01, '0, 1, 0, '0, 8'h01, '0);

        // T10: 同拍同址读写。A 写入 22 时 B 读到旧值 11，下一拍两口读到 22。
        send_pair(1, 1, '1, 8'h05, 32'h11, 0, 0, '0, 8'h05, '0);
        send_pair(1, 1, '1, 8'h05, 32'h22, 1, 0, '0, 8'h05, '0);
        send_pair(1, 0, '0, 8'h05, '0, 1, 0, '0, 8'h05, '0);
        // 交换端口，B 写入 44 时 A 读到旧值 33，下一拍两口读到 44。
        send_pair(0, 0, '0, 8'h05, '0, 1, 1, '1, 8'h05, 32'h33);
        send_pair(1, 0, '0, 8'h05, '0, 1, 1, '1, 8'h05, 32'h44);
        send_pair(1, 0, '0, 8'h05, '0, 1, 0, '0, 8'h05, '0);
        // 先由 A 清零 06，再同拍分别写高、低 16 位，合并后两口应读回 AAAA5555。
        send_pair(1, 1, '1, 8'h06, '0, 0, 0, '0, 8'h06, '0);
        send_pair(1, 1, 32'hFFFF0000, 8'h06, 32'hAAAA0000, 1, 1, 32'hFFFF, 8'h06, 32'h5555);
        send_pair(1, 0, '0, 8'h06, '0, 1, 0, '0, 8'h06, '0);
        random_test();
    endtask

    virtual task random_test();
        ram_item tr_a;
        ram_item tr_b;

        for (int i = 0; i < 256; i += 2) begin
            send_pair(1, 1, '1, i, '0, 1, 1, '1, i+1, '0);
        end

        repeat (200) begin
            tr_a = ram_item::type_id::create("tr_a");
            tr_b = ram_item::type_id::create("tr_b");

            if(!tr_a.randomize())
                $fatal(1, "[VSEQ] A_randomize error");
            if(!tr_b.randomize())
                $fatal(1, "[VSEQ] B_randomize error");
            while(tr_a.cs && tr_a.rwe && tr_b.cs && tr_b.rwe &&
                tr_a.addr == tr_b.addr && (tr_a.bwe & tr_b.bwe) != 32'h0) begin
                if(!tr_a.randomize())
                    $fatal(1, "[VSEQ] A_randomize error");
            end
            send_pair(tr_a.cs, tr_a.rwe, tr_a.bwe, tr_a.addr, tr_a.wdata,
                tr_b.cs, tr_b.rwe, tr_b.bwe, tr_b.addr, tr_b.wdata);
        end

        for (int i = 0; i < 256; i += 2) begin
            send_pair(1, 0, '0, i, '0, 1, 0, '0, i+1, '0);
        end
    endtask
endclass