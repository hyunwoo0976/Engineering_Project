import uvm_pkg::*;
`include "uvm_macros.svh"

interface calc_if(input logic clk);
    logic valid;
    logic [1:0]op;
    logic [7:0]a;
    logic [7:0]b;
    logic [8:0]result;

    modport DUT_calc(
        input valid, op, a, b, clk,
        output result
    );

    assert property(
        @(posedge clk)
        valid && (op == 2'b00) |=> (result == ($past(a) + $past(b))) 
    )
    else $error("ASSERT ERROR (OP == 00)");

    assert property(
        @(posedge clk)
        valid && (op == 2'b01) |=> (result == ($past(a) ^ $past(b))) 
    )
    else $error("ASSERT ERROR (OP == 01)");

    assert property(
        @(posedge clk)
        valid && (op == 2'b10) |=> (result == ($past(a) & $past(b))) 
    )
    else $error("ASSERT ERROR (OP == 10)");

    assert property(
        @(posedge clk)
        valid && (op == 2'b11) |=> (result == 9'd0) 
    )
    else $error("ASSERT ERROR (OP == 11)");

    assert property(
        @(posedge clk)
        !valid |=> (result == 9'd0) 
    )
    else $error("ASSERT ERROR (valid = 0)");
endinterface

module calc(
    calc_if.DUT_calc bus
);
    always_ff @(posedge bus.clk ) begin
        if(!bus.valid)begin
            bus.result <= 9'd0;
        end
        else begin
            case(bus.op)
                2'b00:begin
                    bus.result <= bus.a + bus.b;
                end

                2'b01:begin
                    bus.result <= bus.a ^ bus.b;
                end

                2'b10:begin
                    bus.result <= bus.a & bus.b;
                end

                2'b11:begin
                    bus.result <= 9'd0;
                end
            endcase
        end
    end
endmodule

//========================================================================

class calc_item extends uvm_sequence_item;
    `uvm_object_utils(calc_item)

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit valid;
    rand bit [1:0]op;
    rand bit [7:0]a;
    rand bit [7:0]b;
endclass

class calc_sequence extends uvm_sequence #(calc_item);
    `uvm_object_utils(calc_sequence)
    calc_item i1;
    calc_item i2;
    calc_item i3;
    calc_item i4;
    calc_item i5;
    calc_item i6;
    calc_item i7;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        i1 = calc_item::type_id::create("item1");
        i2 = calc_item::type_id::create("item2");
        i3 = calc_item::type_id::create("item3");
        i4 = calc_item::type_id::create("item4");
        i5 = calc_item::type_id::create("item5");
        i6 = calc_item::type_id::create("item6");
        i7 = calc_item::type_id::create("item7");

        start_item(i1);     //add: origin
        i1.valid = 1'b1;
        i1.op = 2'b00;
        i1.a = 8'hA5;
        i1.b = 8'h04;
        finish_item(i1);

        start_item(i2);     //add: overflow
        i2.valid = 1'b1;
        i2.op = 2'b00;
        i2.a = 8'hFF;
        i2.b = 8'h05;
        finish_item(i2);

        start_item(i3);     //XOR
        i3.valid = 1'b1;
        i3.op = 2'b01;
        i3.a = 8'hA2;
        i3.b = 8'hC1;
        finish_item(i3);

        start_item(i4);     //AND
        i4.valid = 1'b1;
        i4.op = 2'b10;
        i4.a = 8'hC3;
        i4.b = 8'h10;
        finish_item(i4);

        start_item(i5);     //ADD
        i5.valid = 1'b0;
        i5.op = 2'b00;
        i5.a = 8'hC2;
        i5.b = 8'h11;
        finish_item(i5);

        start_item(i6);     //ADD
        i6.valid = 1'b1;
        i6.op = 2'b00;
        i6.a = 8'hB4;
        i6.b = 8'h03;
        finish_item(i6);

        start_item(i7);     //stabilty
        i7.valid = 1'b0;
        i7.op = 2'b00;
        i7.a = 8'h00;
        i7.b = 8'h00;
        finish_item(i7);
    endtask
endclass

class calc_driver extends uvm_driver#(calc_item);
    `uvm_component_utils(calc_driver)
    virtual calc_if vir;
    calc_item item;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("DRIVER", "FATAL: virtual interface error");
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

            `uvm_info("DRIVER", $sformatf("valid: %b | op: %b || a: %h | b: %h", vir.valid, vir.op, vir.a, vir.b),UVM_LOW);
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
    logic [1:0]op;
    logic [7:0]a;
    logic [7:0]b;
    logic [8:0]result;
endclass

class calc_monitor extends uvm_monitor;
    `uvm_component_utils(calc_monitor)
    uvm_analysis_port#(calc_observation) ap;
    virtual calc_if vir;
    calc_observation obs;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap",this);

        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "FATAL: virtual interface error");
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
            `uvm_info("MONITOR", $sformatf("snached result: %h", obs.result),UVM_LOW);

            ap.write(obs);
        end
    endtask
endclass

class calc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(calc_scoreboard)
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
        int PASS = 0;

        if(obs.valid)begin
            case(obs.op)
                2'b00: expected = obs.a + obs.b;
                2'b01: expected = obs.a ^ obs.b;
                2'b10: expected = obs.a & obs.b;
                2'b11: expected = 9'd0;
            endcase
        end
        else begin
            expected = 9'd0;
        end

        if(expected !== obs.result)begin
            `uvm_info("SCOREBOARD", $sformatf("valid: %b | op: %b || a: %h | b: %h || actual result: %h | expected: %h", obs.valid, obs.op, obs.a, obs.b, obs.result, expected),UVM_LOW);
            `uvm_fatal("SCOREBOARD","incorrect!");
        end
        else begin
            PASS++;
            `uvm_info("SCOREBOARD", $sformatf("valid: %b | op: %b || a: %h | b: %h || actual result: %h | expected: %h", obs.valid, obs.op, obs.a, obs.b, obs.result, expected),UVM_LOW);
            `uvm_info("SCOREBOARD", "PASS", UVM_LOW);
        end
    endfunction
endclass

class calc_test extends uvm_test;
    `uvm_component_utils(calc_test)
    uvm_sequencer#(calc_item) seqr;
    calc_sequence seq;
    calc_driver dri;
    calc_monitor mon;
    calc_scoreboard scr;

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
        `uvm_info("TEST", "test start", UVM_LOW);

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
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top", "vif", bus);
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top.MONITOR", "vif", bus);
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top.DRIVER", "vif", bus);

        bus.valid = 0;
        bus.a = 0;
        bus.b = 0;
        bus.op = 0;

        run_test("calc_test");
    end
endmodule

        

