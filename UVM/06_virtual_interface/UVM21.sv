import uvm_pkg::*;
`include "uvm_macros.svh"

interface calc_if(input logic clk);
    logic valid;
    logic op;
    logic [7:0]a;
    logic [7:0]b;
    logic [8:0]result;
    
    modport DUT_calc (
        input valid,op,a,b,clk,
        output result
    );

    assert property(
        @(posedge clk)
        !valid |=> (result == 9'd0)
    )
    else $error("ASSERT ERROR");

    assert property(
        @(posedge clk)
        valid && (op == 1'b0) |=> (result == $past(a) + $past(b))
    )
    else $error("ASSERT ERROR");

    assert property(
        @(posedge clk)
        valid && (op == 1'b1) |=> (result == ($past(a) ^ $past(b)))
    )
    else $error("ASSERT ERROR");
endinterface

module calc(
    calc_if.DUT_calc bus
);
    always_ff @(posedge bus.clk ) begin
        if(bus.valid)begin
            if(bus.op)begin
                bus.result <= bus.a ^ bus.b;
            end
            else begin
                bus.result <= bus.a + bus.b;
            end
        end 
        else begin
            bus.result <= 9'd0;
        end
    end
endmodule

//==========================================================

class calc_item extends uvm_sequence_item;
    `uvm_object_utils(calc_item)
    rand bit valid;
    rand bit op;
    rand bit [7:0]a;
    rand bit [7:0]b;

    function new(string name = "item");
        super.new(name);
    endfunction
endclass

class calc_sequence extends uvm_sequence#(calc_item);
    `uvm_object_utils(calc_sequence)
    calc_item i1;
    calc_item i2;
    calc_item i3;
    calc_item i4;

    function new(string name = "SEQ");
        super.new(name);
    endfunction

    task body();
        i1 = calc_item::type_id::create("item1");
        i2 = calc_item::type_id::create("item2");
        i3 = calc_item::type_id::create("item3");
        i4 = calc_item::type_id::create("item4");

        start_item(i1);
        i1.valid = 1'b1;
        i1.op = 1'b0;
        i1.a = 8'hFE;
        i1.b = 8'h03;
        finish_item(i1);

        start_item(i2);
        i2.valid = 1'b1;
        i2.op = 1'b1;
        i2.a = 8'hA5;
        i2.b = 8'h3C;
        finish_item(i2);

        start_item(i3);
        i3.valid = 1'b0;
        i3.op = 1'b0;
        i3.a = 8'hFF;
        i3.b = 8'hFF;
        finish_item(i3);

        start_item(i4);
        i4.valid = 1'b0;
        i4.op = 1'b0;
        i4.a = 8'h00;
        i4.b = 8'h00;
        finish_item(i4);
    endtask
endclass

class calc_driver extends uvm_driver#(calc_item);
    `uvm_component_utils(calc_driver)
    calc_item item;
    virtual calc_if vir;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("DRIVER", "virtual interface error");
        end
    endfunction


    task run_phase(uvm_phase phase);
        forever begin
        seq_item_port.get_next_item(item);
        @(negedge vir.clk);

        vir.valid = item.valid;
        vir.op = item.op;
        vir.a = item.a;
        vir.b = item.b;

        @(posedge vir.clk);
        #1;

        `uvm_info("DRIVER", $sformatf("valid: %b | op: %b || a: %h | b: %h", vir.valid, vir.op, vir.a, vir.b), UVM_LOW);
        seq_item_port.item_done();
        end
    endtask
endclass

class calc_observation extends uvm_sequence_item;
    `uvm_object_utils(calc_observation)

    function new(string name = "OBSERVATION");
        super.new(name);
    endfunction

    logic valid;
    logic op;
    logic [7:0]a;
    logic [7:0]b;
    logic [8:0]result;
endclass

class calc_monitor extends uvm_monitor;
    `uvm_component_utils(calc_monitor)
    virtual calc_if vir;
    calc_observation obs;

    uvm_analysis_port #(calc_observation) ap;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);

        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "virtual interface error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            obs = calc_observation::type_id::create("obs");
            @(posedge vir.clk);
            #1;

            obs.valid = vir.valid;
            obs.op = vir.op;
            obs.a = vir.a;
            obs.b = vir.b;
            obs.result = vir.result;

            ap.write(obs);
        end
    endtask
endclass

class calc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(calc_scoreboard)
    int PASS = 0;

    uvm_analysis_imp#(calc_observation, calc_scoreboard) imp;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
    endfunction

    function void write(calc_observation obs);
        logic [8:0]expected;

        expected = (!obs.valid) ? 9'd0 : (obs.op) ? ({1'b0, obs.a} ^ {1'b0, obs.b}) : ({1'b0, obs.a} + {1'b0, obs.b});

        if(expected !== obs.result)begin
            `uvm_info("SCOREBOARD", $sformatf("valid: %b | op: %b || a: %h | b: %h  ||  expected result: %h | actual_result: %h", obs.valid, obs.op, obs.a, obs.b, expected, obs.result),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "incorrect");
        end
        else begin
            PASS++;
            `uvm_info("SCOREBOARD", "pass!!",UVM_LOW);
        end
    endfunction
endclass

class calc_test extends uvm_test;
    `uvm_component_utils(calc_test)
    calc_driver dri;
    calc_monitor mon;
    calc_scoreboard scr;

    uvm_sequencer #(calc_item) seqr;
    calc_sequence seq;
    virtual calc_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent); 
    endfunction

    function void build_phase(uvm_phase phase);
        dri = calc_driver::type_id::create("DRIVER", this);
        mon = calc_monitor::type_id::create("MONITOR", this);
        scr = calc_scoreboard::type_id::create("SCOREBOARD", this);

        seqr = uvm_sequencer#(calc_item)::type_id::create("seqr", this);

        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("TEST", "virtual interface error");
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        dri.seq_item_port.connect(seqr.seq_item_export);
        mon.ap.connect(scr.imp);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "start", UVM_LOW);

        seq = calc_sequence::type_id::create("seq");
        seq.start(seqr);

        @(posedge vir.clk);
        #1;
        `uvm_info("TEST", "end", UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass

module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    calc_if bus(clk);

    calc u_calc(.bus(bus));

    initial begin
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top.DRIVER", "vif", bus);
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top.MONITOR", "vif", bus);
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top", "vif", bus);

        bus.valid = 0;
        bus.op = 0;
        bus.a = 0;
        bus.b = 0;

        run_test("calc_test");
    end
endmodule




