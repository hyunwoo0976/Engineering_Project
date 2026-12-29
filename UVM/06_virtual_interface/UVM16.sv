import uvm_pkg::*;
`include "uvm_macros.svh"

class my_item extends uvm_sequence_item;
    `uvm_object_utils(my_item)

    rand bit[7:0]a;
    rand bit[7:0]b;

    function new(string name = "item");
        super.new(name);
    endfunction
endclass

class my_sequence extends uvm_sequence #(my_item);
    `uvm_object_utils(my_sequence)

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        my_item i;
        i = my_item::type_id::create("seq");

        start_item(i);
        i.a = 8'h04;
        i.b = 8'h01;
        finish_item(i);
    endtask
endclass

class my_driver extends uvm_driver #(my_item);
    `uvm_component_utils(my_driver)

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        my_item req;

        forever begin
            seq_item_port.get_next_item(req);
            `uvm_info("DRIVER", $sformatf("a=%h | b=%h", req.a, req.b),UVM_LOW);
            seq_item_port.item_done();
        end
    endtask

endclass



class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    uvm_sequencer #(my_item) seqr;
    my_sequence seq;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        seqr = uvm_sequencer#(my_item)::type_id::create("seqr", this);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "start", UVM_LOW);

        seq = my_sequence::type_id::create("seq");
        seq.start(seqr);
        `uvm_info("TEST", "END", UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass

module Top;
    initial begin
        run_test("my_test");
    end
endmodule
