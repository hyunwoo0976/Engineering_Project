import uvm_pkg::*;
`include "uvm_macros.svh"

class my_item extends uvm_sequence_item;
    `uvm_object_utils(my_item)
    rand bit [7:0]a;
    rand bit [7:0]b;

    function new(string name = "item");
        super.new(name);
    endfunction
endclass

class my_sequence extends uvm_sequence #(my_item);
    `uvm_object_utils(my_sequence)
    my_item i1;
    my_item i2;
    my_item i3;
    my_item i4;

    function new(string name = "SEQ");
        super.new(name);
    endfunction

    task body();
        i1 = my_item::type_id::create("item1");
        i2 = my_item::type_id::create("item2");
        i3 = my_item::type_id::create("item3");
        i4 = my_item::type_id::create("item4");

        start_item(i1);
        i1.a = 8'h03;
        i1.b = 8'h05;
        finish_item(i1);

        start_item(i2);
        i2.a = 8'h05;
        i2.b = 8'h03;
        finish_item(i2);

        start_item(i3);
        i3.a = 8'hFF;
        i3.b = 8'h01;
        finish_item(i3);


        start_item(i4);
        i4.a = 8'h00;
        i4.b = 8'hA7;
        finish_item(i4);
    endtask
endclass

class my_driver extends uvm_driver #(my_item);
    `uvm_component_utils(my_driver)
    my_item handle;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);

        forever begin
            seq_item_port.get_next_item(handle);
            `uvm_info("DRIVER", $sformatf("a = %h | b = %h", handle.a, handle.b), UVM_LOW);
            seq_item_port.item_done();
        end
    endtask
endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    uvm_sequencer #(my_item) seqr;
    my_sequence seq;
    my_driver dri;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        dri.seq_item_port.connect(seqr.seq_item_export);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        seqr = uvm_sequencer#(my_item)::type_id::create("seqr", this);
        dri = my_driver::type_id::create("dri",this);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "start", UVM_LOW);

        seq = my_sequence::type_id::create("seq");
        seq.start(seqr);
        `uvm_info("TEST", "end", UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass

module Top;
    initial begin
        run_test("my_test");
    end
endmodule




