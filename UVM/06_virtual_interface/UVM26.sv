import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps
interface word_if(input logic clk);
    logic reset, valid;
    logic [1:0] op, mask;
    logic [15:0] data, value;
    logic done, error;

    modport DUT(
        input clk, reset, valid, op, mask, data,
        output value, done, error
    );

    assert property(
        @(posedge clk)
        reset |=> ((value == 16'd0) && (done == 1'b0) && (error == 1'b0) == 1'b1) 
    )
    else $error("ASSERT ERROR: reset");

    assert property(
        @(posedge clk)
        !reset && !valid |=> ($stable(value) && (done == 1'b0) && (error == 1'b0) == 1'b1)
    )
    else $error("ASSERT ERROR: stable");

    assert property(
        @(posedge clk)
        !reset && valid |=> (done == 1'b1)
    )
    else $error("ASSERT ERROR: run");
endinterface

module word_dut(
    word_if.DUT bus
);
    logic [15:0] operand, changed;
    logic [16:0] sum;
    always_comb begin
        operand = {bus.mask[1] ? bus.data[15:8] : 8'd0,
                   bus.mask[0] ? bus.data[7:0] : 8'd0};
        sum = {1'b0, bus.value} + {1'b0, operand};
        changed = bus.value;
        if(bus.mask[0]) changed[7:0] = bus.data[7:0];
        if(bus.mask[1]) changed[15:8] = bus.data[15:8];
    end
    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.value <= 0;
            bus.done <= 0;
            bus.error <= 0;
        end
        else begin
            bus.done <= bus.valid;
            bus.error <= 0;
            if(bus.valid)begin
                case(bus.op)
                    2'b00: bus.value <= changed;
                    2'b01: bus.value <= bus.value ^ operand;
                    2'b10:begin
                        if(sum[16]) bus.error <= 1;
                        else begin
                            bus.value <= sum[15:0];
                        end
                    end
                    2'b11: bus.error <= 1;
                endcase
            end
        end
    end
endmodule

//==================================================================

class my_item extends uvm_sequence_item;
    `uvm_object_utils_begin(my_item)
        `uvm_field_int(reset, UVM_ALL_ON)
        `uvm_field_int(valid, UVM_ALL_ON)
        `uvm_field_int(op, UVM_ALL_ON)
        `uvm_field_int(mask, UVM_ALL_ON)
        `uvm_field_int(data, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit reset;
    rand bit valid;
    rand bit [1:0]op;
    rand bit [1:0]mask;
    rand bit [15:0]data;

    constraint u_rand{
        reset dist {1'b0 := 95, 1'b1 := 5};
        valid dist {1'b0 := 30, 1'b1 := 70};
        op dist {[2'b00:2'b10] :/ 96, 2'b11 := 4};
        mask dist{2'b00 := 10, 2'b01 := 40, 2'b10 := 40, 2'b11 := 10};
    }
endclass

class my_sequence extends uvm_sequence#(my_item);
    `uvm_object_utils(my_sequence)
    int num = 600;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        my_item i;
        repeat(2)begin
            i = my_item::type_id::create("ITEM");
            start_item(i);
            i.reset = 1'b1;
            i.valid = 1'b0;
            i.op = 2'b00;
            i.mask = 2'b00;
            i.data = 15'd0;
            finish_item(i);
        end

        repeat(num)begin
            i = my_item::type_id::create("ITEM");
            start_item(i);
            if(!i.randomize())begin
                `uvm_fatal("SEQUENCE", "FATAL:randomize error");
            end
            finish_item(i);
        end
    endtask
endclass

class my_driver extends uvm_driver#(my_item);
    `uvm_component_utils(my_driver)
    virtual word_if vir;
    my_item item;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual word_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("DRIVER", "FATAL: virtual interface error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(item);

            @(negedge vir.clk);
            #1;

            vir.reset = item.reset;
            vir.valid = item.valid;
            vir.op = item.op;
            vir.mask = item.mask;
            vir.data = item.data;

            seq_item_port.item_done();

            @(posedge vir.clk);
            #1;
            `uvm_info("CASE", "------------------------------------------------------------------------------------",UVM_LOW);
            `uvm_info("DRIVER", $sformatf("reset: %b, valid: %b, op: %b, mask: %b, data: %h", vir.reset, vir.valid, vir.op, vir.mask, vir.data),UVM_LOW)        
        end
    endtask
endclass

class my_observation extends uvm_sequence_item;
    `uvm_object_utils(my_observation)

    function new(string name = "OBSERVATION");
        super.new(name);
    endfunction

    logic reset;
    logic valid;
    logic [1:0]op;
    logic [1:0]mask;
    logic [15:0]data;
    logic [15:0]value;
    logic done;
    logic error;
endclass

class my_monitor extends uvm_monitor;
    `uvm_component_utils(my_monitor);
    virtual word_if vir;
    my_observation obs;
    uvm_analysis_port#(my_observation)ap;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
        cg_request = new();
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual word_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "FATAL: virtual interface error");
        end
        ap = new("ap", this);
    endfunction

    covergroup cg_request with function sample(
        logic [1:0]sampled_op,
        logic [1:0]sampled_mask
    );
        cp_op: coverpoint sampled_op{
            bins write_cmd = {2'b00};
            bins xor_cmd = {2'b01};
            bins add_cmd = {2'b10};
            bins illegal_cmd = {2'b11};
        }

        cp_mask: coverpoint sampled_mask{
            bins stable_cmd = {2'b00};
            bins down_cmd = {2'b01};
            bins up_cmd = {2'b10};
            bins both_cmd = {2'b11};
        }

        op_mask: cross cp_op, cp_mask;
    endgroup
        

    task run_phase(uvm_phase phase);
        forever begin
            obs = my_observation::type_id::create("obs");

            @(posedge vir.clk);
            #1;

            obs.reset = vir.reset;
            obs.valid = vir.valid;
            obs.op = vir.op;
            obs.mask = vir.mask;
            obs.data = vir.data;
            obs.value = vir.value;
            obs.done = vir.done;
            obs.error = vir.error;

            if(!obs.reset && obs.valid)begin
                cg_request.sample(obs.op, obs.mask);
            end
            `uvm_info("COVERAGE", $sformatf("coverage: %0.1f%%", cg_request.get_inst_coverage()),UVM_LOW);
            `uvm_info("CROSS_COVERAGE", $sformatf("op x mask: %0.1f%%", cg_request.op_mask.get_inst_coverage()), UVM_LOW)

            ap.write(obs);
        end
    endtask
endclass

class my_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(my_scoreboard)
    uvm_analysis_imp#(my_observation, my_scoreboard) imp;
    logic [15:0]M;
    logic [15:0]e_value;
    logic e_done;
    logic e_error;
    logic v_pass = 0;
    logic d_pass = 0;
    logic e_pass = 0;
    int PASS = 0;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
    endfunction

    function void write(my_observation obs);
        if(obs.reset)begin
            e_value = 0;
            e_done = 0;
            e_error = 0;
        end
        else begin
            if(!obs.valid)begin
                e_done = 0;
                e_error = 0;
            end
            else begin
                case(obs.mask)
                    2'b00:begin
                        if((obs.op == 2'b01) || (obs.op == 2'b10))begin
                            M = 16'h0000;
                        end
                        else begin
                            M = e_value;
                        end
                    end

                    2'b01:begin
                        if(obs.op == 2'b00)begin
                            M = {e_value[15:8], obs.data[7:0]};
                        end
                        else if((obs.op == 2'b01) || (obs.op == 2'b10))begin
                            M = {8'h00, obs.data[7:0]};
                        end
                    end

                    2'b10:begin
                        if(obs.op == 2'b00)begin
                            M = {obs.data[15:8], e_value[7:0]};
                        end
                        else if((obs.op == 2'b01) || (obs.op == 2'b10))begin
                            M = {obs.data[15:8], 8'h00};
                        end
                    end

                    2'b11:begin
                        M = obs.data;
                    end
                endcase
                e_done = 1'b1;

                case(obs.op)
                    2'b00:begin
                        e_value = M;
                        e_error = 1'b0;
                    end

                    2'b01:begin
                        e_value = e_value ^ M;
                        e_error = 1'b0;
                    end

                    2'b10:begin
                        if((e_value + M) <= 17'd65535)begin
                            e_value = e_value + M;
                            e_error = 1'b0;
                        end
                        else begin
                            e_error = 1'b1;
                        end
                    end

                    2'b11:begin
                        e_error = 1'b1;
                    end
                endcase
            end
        end
        if(obs.value !== e_value)begin
            v_pass = 1'b0;
            `uvm_info("SCOREBOARD", "value incorrect!",UVM_LOW);
        end
        else begin
            v_pass = 1'b1;
        end
        if(obs.done !== e_done)begin
            d_pass = 1'b0;
            `uvm_info("SCOREBOARD", "done incorrect!",UVM_LOW);
        end
        else begin
            d_pass = 1'b1;
        end
        if(obs.error !== e_error)begin
            e_pass = 1'b0;
            `uvm_info("SCOREBOARD", "error incorrect!",UVM_LOW);
        end
        else begin
            e_pass = 1'b1;
        end

        if(v_pass && e_pass && d_pass)begin
            PASS++;
            `uvm_info("SCOREBOARD", "==================PASS!!=====================",UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("M: %h", M),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("expected: value: %h, done: %b, error: %b",e_value, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: value: %h, done: %b, error: %b",obs.value, obs.done, obs.error),UVM_LOW);
            {v_pass, e_pass, d_pass} = 3'b000;
        end
        else begin
            `uvm_info("SCOREBOARD", "==================!!FAIL!!=====================",UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("M: %h", M),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("expected: value: %h, done: %b, error: %b",e_value, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: value: %h, done: %b, error: %b",obs.value, obs.done, obs.error),UVM_LOW);
            {v_pass, e_pass, d_pass} = 3'b000;
            `uvm_fatal("SCOREBOARD", "FATAL: incorrect");
        end
        `uvm_info("CASE", "------------------------------------------------------------------------------------",UVM_LOW);
    endfunction
endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    my_driver dri;
    my_monitor mon;
    my_scoreboard scr;
    my_sequence seq;
    uvm_sequencer#(my_item)seqr;

    virtual word_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        dri = my_driver::type_id::create("DRIVER", this);
        mon = my_monitor::type_id::create("MONITOR", this);
        scr = my_scoreboard::type_id::create("SCOREBOARD", this);

        seqr = uvm_sequencer#(my_item)::type_id::create("SEQUENCER", this);
        if(!uvm_config_db#(virtual word_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("TEST", "FATAL: virtual interface error");
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        dri.seq_item_port.connect(seqr.seq_item_export);
        mon.ap.connect(scr.imp);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "=====================================[ START ]=====================================",UVM_LOW);

        seq = my_sequence::type_id::create("seq");
        seq.start(seqr);

        @(posedge vir.clk);
        @(posedge vir.clk);
        #1;

        `uvm_info("TEST", "======================================[ END ]======================================",UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass

module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    word_if bus(clk);
    word_dut dut(.bus(bus));

    initial begin
        uvm_config_db#(virtual word_if)::set(null, "uvm_test_top", "vif", bus);
        uvm_config_db#(virtual word_if)::set(null, "uvm_test_top.DRIVER", "vif", bus);
        uvm_config_db#(virtual word_if)::set(null, "uvm_test_top.MONITOR", "vif", bus);

        bus.reset = 1'b1;
        bus.valid = 1'b0;
        bus.op = 2'b00;
        bus.mask = 2'b00;
        bus.data = 16'd0;

        run_test("my_test");
    end
endmodule

/*
UVM26.sv(145) @ 46000: uvm_test_top.DRIVER [CASE] ---------------------------------------------
UVM26.sv(146) @ 46000: uvm_test_top.DRIVER [DRIVER] reset: 0, valid: 1, op: 10, mask: 11, data: ab21
UVM26.sv(319) @ 46000: uvm_test_top.SCOREBOARD [SCOREBOARD] ==================PASS!!=====================
UVM26.sv(320) @ 46000: uvm_test_top.SCOREBOARD [SCOREBOARD] M: ab21
UVM26.sv(321) @ 46000: uvm_test_top.SCOREBOARD [SCOREBOARD] expected: value: abfc, done: 1, error: 0
UVM26.sv(322) @ 46000: uvm_test_top.SCOREBOARD [SCOREBOARD] actual: value: abfc, done: 1, error: 0
UVM26.sv(335) @ 46000: uvm_test_top.SCOREBOARD [CASE] ---------------------------------------------
UVM26.sv(145) @ 56000: uvm_test_top.DRIVER [CASE] ---------------------------------------------
UVM26.sv(146) @ 56000: uvm_test_top.DRIVER [DRIVER] reset: 0, valid: 1, op: 10, mask: 01, data: 6743
UVM26.sv(297) @ 56000: uvm_test_top.SCOREBOARD [SCOREBOARD] value incorrect!
UVM26.sv(326) @ 56000: uvm_test_top.SCOREBOARD [SCOREBOARD] ==================!!FAIL!!=====================
UVM26.sv(327) @ 56000: uvm_test_top.SCOREBOARD [SCOREBOARD] M: 0043
UVM26.sv(328) @ 56000: uvm_test_top.SCOREBOARD [SCOREBOARD] expected: value: ac3f, done: 1, error: 0
UVM26.sv(329) @ 56000: uvm_test_top.SCOREBOARD [SCOREBOARD] actual: value: ab3f, done: 1, error: 0
UVM26.sv(331) @ 56000: uvm_test_top.SCOREBOARD [SCOREBOARD] FATAL: incorrect

DUT 계산오류.
M: 0043
V: abfc
M + C = AC3F
DUT에서는 AB3F나옴

--MODIFIED--
*/
