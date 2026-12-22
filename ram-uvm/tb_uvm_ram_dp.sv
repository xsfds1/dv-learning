`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"

`include "ram_dp/cbb_ram_dp.v"
`include "ram_dp/ram_if.sv"
`include "ram_dp/ram_item.svh"
`include "ram_dp/ram_sequence.svh"
`include "ram_dp/ram_sequencer.svh"
`include "ram_dp/ram_driver.svh"
`include "ram_dp/ram_monitor.svh"
`include "ram_dp/ram_agent.svh"
`include "ram_dp/ram_scoreboard.svh"
`include "ram_dp/ram_env.svh"
`include "ram_dp/ram_virtual_sequence.svh"
`include "ram_dp/ram_test.svh"

module tb_uvm_ram_dp;
    logic clk;

    ram_if bus_a(clk);
    ram_if bus_b(clk);
    CBB_RAM_DP dut(
        .mem_a_clk     (bus_a.clk),
        .mem_a_cs      (bus_a.cs),
        .mem_a_rwe     (bus_a.rwe),
        .mem_a_bwe     (bus_a.bwe),
        .mem_a_addr    (bus_a.addr),
        .mem_a_wdata   (bus_a.wdata),
        .mem_a_rdata   (bus_a.rdata),
        .mem_b_clk     (bus_b.clk),
        .mem_b_cs      (bus_b.cs),
        .mem_b_rwe     (bus_b.rwe),
        .mem_b_bwe     (bus_b.bwe),
        .mem_b_addr    (bus_b.addr),
        .mem_b_wdata   (bus_b.wdata),
        .mem_b_rdata   (bus_b.rdata)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end 

    initial begin
        uvm_config_db#(virtual ram_if)::set(
            null, "uvm_test_top.env.agt_a.*", "vif", bus_a);
        uvm_config_db#(virtual ram_if)::set(
            null, "uvm_test_top.env.agt_b.*", "vif", bus_b);
        run_test("ram_test");
    end 
endmodule