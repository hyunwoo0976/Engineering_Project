import uvm_pkg::*;
`include "uvm_macros.svh"

interface simple_if(input logic clk);
    logic valid;
    logic [7:0]a;
    logic [7:0]b;
    logic [8:0]result;

    assert property(
        @(posedge clk)
        !valid |=> (result ==9'd0) 
    )
    else $error("ASSERT ERROR");

    assert property(
        @(posedge clk)
        valid |=> (result == $past(a) + $past(b)) 
    )
    else $error("ASSERT ERROR");

endinterface

module calc(
    simple_if bus
);
    always_ff @( posedge bus.clk ) begin
        if(bus.valid)begin
            bus.result <= bus.a + bus.b;
        end
        else begin
            bus.result <= 9'b0;
        end
    end
endmodule

//==============================================================

class my_item extends uvm_sequence_item;
    `uvm_object_utils(my_item)

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit valid;
    rand bit [7:0]a;
    rand bit [7:0]b;
endclass

class my_sequence extends uvm_sequence #(my_item);
    `uvm_object_utils(my_sequence)
    my_item i1;
    my_item i2;
    my_item i3;
    my_item i4;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        i1 = my_item::type_id::create("item1");
        i2 = my_item::type_id::create("item2");
        i3 = my_item::type_id::create("item3");
        i4 = my_item::type_id::create("item4");

        start_item(i1);
        i1.valid = 1'b1;
        i1.a = 8'hFE;
        i1.b = 8'h03;
        finish_item(i1);

        start_item(i2);
        i2.valid = 1'b0;
        i2.a = 8'hFF;
        i2.b = 8'hFF;
        finish_item(i2);

        start_item(i3);
        i3.valid = 1'b1;
        i3.a = 8'h09;
        i3.b = 8'h07;
        finish_item(i3);

        start_item(i4);
        i4.valid = 1'b0;
        i4.a = 8'h00;
        i4.b = 8'h00;
        finish_item(i4);

    endtask
endclass

class my_driver extends uvm_driver#(my_item);
    `uvm_component_utils(my_driver)
    virtual simple_if vir;
    my_item item;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        if(!uvm_config_db#(virtual simple_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("DRIVER ERROR", "virtual error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(item);
            @(negedge vir.clk);
            vir.a = item.a;
            vir.b = item.b;
            vir.valid = item.valid;

            `uvm_info("DRIVER", $sformatf("valid: %b || a: %h | b: %h", vir.valid, vir.a, vir.b), UVM_LOW);

            @(posedge vir.clk);
            #1;
            `uvm_info("DRIVER", $sformatf("result: %b", vir.result),UVM_LOW);
            seq_item_port.item_done();
        end
    endtask

endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    uvm_sequencer #(my_item)seqr;
    my_sequence seq;
    my_driver dri;
    virtual simple_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        dri = my_driver::type_id::create("DRIVER", this);
        seqr = uvm_sequencer#(my_item)::type_id::create("seqr", this);
        if(!uvm_config_db#(virtual simple_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("TEST ERROR", "interface error");
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        dri.seq_item_port.connect(seqr.seq_item_export);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "start", UVM_LOW);

        seq = my_sequence::type_id::create("seq");
        seq.start(seqr);
        @(posedge vir.clk);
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
        uvm_config_db#(virtual simple_if)::set(null, "uvm_test_top.DRIVER", "vif", bus);
        uvm_config_db#(virtual simple_if)::set(null, "uvm_test_top", "vif", bus);

        run_test("my_test");
    end
endmodule



