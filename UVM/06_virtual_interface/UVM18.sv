import uvm_pkg::*;
`include "uvm_macros.svh"

interface calc_if(input logic clk);
    logic valid;
    logic [7:0]a;
    logic [7:0]b;
    
    logic [8:0]result;

    modport DUT_calc(
        input clk, valid, a, b,
        output result
    );

    assert property(
        @(posedge clk)
        !valid |=> (result == 9'd0)
    )
    else $error("ASSERT ERROR!");

    assert property(
        @(posedge clk)
        valid |=> (result == $past(a) + $past(b))
    )
    else $error("ASSERT ERROR!");
endinterface 

module calc(
    calc_if.DUT_calc bus
);
    always_ff @( posedge bus.clk ) begin
        if(bus.valid)begin
            bus.result <= bus.a + bus.b;
        end
        else begin
            bus.result <= 9'd0;
        end
    end
endmodule


class calc_item extends uvm_sequence_item;
    `uvm_object_utils(calc_item)
    rand bit valid;
    rand bit [7:0]a;
    rand bit [7:0]b;

    function new(string name = "ITEM1");
        super.new(name);
    endfunction
endclass

class calc_sequence extends uvm_sequence #(calc_item);
    `uvm_object_utils(calc_sequence)
    calc_item i1;
    calc_item i2;
    calc_item i3;
    calc_item i4;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        i1 = calc_item::type_id::create("item_1");
        i2 = calc_item::type_id::create("item_2");
        i3 = calc_item::type_id::create("item_3");
        i4 = calc_item::type_id::create("item_4");

        start_item(i1);
        i1.valid = 1'b1;
        i1.a = 8'h03;
        i1.b = 8'h05;
        finish_item(i1);

        start_item(i2);
        i2.valid = 1'b1;
        i2.a = 8'hFF;
        i2.b = 8'h01;
        finish_item(i2);

        start_item(i3);
        i3.valid = 1'b1;
        i3.a = 8'h00;
        i3.b = 8'hA7;
        finish_item(i3);

        start_item(i4);
        i4.valid = 1'b1;
        i4.a = 8'h80;
        i4.b = 8'h80;
        finish_item(i4);
    endtask
endclass

class calc_driver extends uvm_driver #(calc_item);
    `uvm_component_utils(calc_driver)
    calc_item item;
    virtual calc_if vir;

    function void build_phase(uvm_phase phase);
        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("VIR ERROR", "vir error");
        end
    endfunction

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(item);
                @(negedge vir.clk);
                vir.a = item.a;
                vir.b = item.b;
                vir.valid = item.valid;

                @(posedge vir.clk);
                #1;
                `uvm_info("DRIVER", $sformatf("a: %h | b: %h || result: %h", vir.a, vir.b, vir.result),UVM_LOW);

            seq_item_port.item_done();
        end
    endtask
endclass

class calc_test extends uvm_test;
    `uvm_component_utils(calc_test)
    uvm_sequencer #(calc_item) seqr;
    calc_sequence seq;
    calc_driver dri;

    function new(string name = "TEST", uvm_component parent);
        super.new(name, parent);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        dri.seq_item_port.connect(seqr.seq_item_export);
    endfunction

    function void build_phase(uvm_phase phase);
        seqr = uvm_sequencer#(calc_item)::type_id::create("seqr",this);
        dri = calc_driver::type_id::create("DRIVER", this);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "start", UVM_LOW);

        seq = calc_sequence::type_id::create("SEQ");
        seq.start(seqr);

        `uvm_info("TEST", "end", UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass

module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    simple_if bus(clk);

    calc u_calc(.bus(bus));

    initial begin
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top.DRIVER", "vif", bus);

        run_test("calc_test");
    end
endmodule

