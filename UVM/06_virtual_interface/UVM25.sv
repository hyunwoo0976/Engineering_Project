import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps

interface dual_if(input logic clk);
    logic reset, valid, select;
    logic [1:0] op;
    logic [7:0] data;
    logic [7:0] value0, value1;
    logic done, error;
    modport DUT(
        input clk, reset, valid, select, op, data,
        output value0, value1, done, error
    );
endinterface

module dual_dut(
    dual_if.DUT bus
);
    logic [7:0] source_value, target_value;
    logic [8:0] source_sum, target_sum;
    always_comb begin
        source_value = bus.select ? bus.value1 : bus.value0;
        target_value = bus.select ? bus.value0 : bus.value1;
        source_sum = {1'b0, source_value} + {1'b0, bus.data};
        target_sum = {1'b0, target_value} + {1'b0, bus.data};
    end

    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.value0 <= 0;
            bus.value1 <= 0;
            bus.done <= 0;
            bus.error <= 0;
        end
        else begin
            bus.done <= bus.valid;
            bus.error <= 0;
            if(bus.valid)begin
                case(bus.op)
                    2'b00:begin
                        if(bus.select) bus.value1 <= bus.data;
                        else bus.value0 <= bus.data;
                    end
                    2'b01:begin
                        if(source_sum > 255) bus.error <= 1;
                        else if(bus.select) bus.value1 <= source_sum[7:0];
                        else bus.value0 <= source_sum[7:0];
                    end
                    2'b10:begin
                        if((source_value < bus.data) || (target_sum > 9'd255)) bus.error <= 1;
                        else begin
                            if(bus.select) bus.value1 <= source_value - bus.data;
                            else bus.value0 <= source_value - bus.data;
                            if(bus.select) bus.value0 <= target_sum[7:0];
                            else bus.value1 <= target_sum[7:0];
                        end
                    end
                    2'b11:begin
                        bus.error <= 0;
                    end
                endcase
            end
        end
    end
endmodule

// ==============================================================================

class my_item extends uvm_sequence_item;
    `uvm_object_utils_begin(my_item)
        `uvm_field_int(reset, UVM_ALL_ON)
        `uvm_field_int(valid,UVM_ALL_ON)
        `uvm_field_int(select,UVM_ALL_ON)
        `uvm_field_int(op,UVM_ALL_ON)
        `uvm_field_int(data,UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    constraint r_item{
        reset dist{1'b0 := 95, 1'b1:= 5};
        valid dist{1'b0 := 75, 1'b1 := 25};
        select dist{1'b0 := 5, 1'b1 := 5};
        op dist{[2'b00:2'b10] :/ 90, 2'b11 := 10};
    }

    rand bit reset;
    rand bit valid;
    rand bit select;
    rand bit [1:0]op;
    rand bit [7:0]data;
endclass

class my_sequence extends uvm_sequence#(my_item);
    `uvm_object_utils(my_sequence)
    int num = 500;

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
            i.select = 1'b0;
            i.op = 2'b00;
            i.data = 8'd0;
            finish_item(i);
        end

        repeat(num)begin
            i = my_item::type_id::create("ITEM");
            start_item(i);
            if(i.randomize() == 0)begin
                `uvm_fatal("SEQUENCE", "FATAL: randomize error");
            end
            finish_item(i);
        end
    endtask
endclass

class my_driver extends uvm_driver#(my_item);
    `uvm_component_utils(my_driver);
    virtual dual_if vir;
    my_item item;
    
    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual dual_if)::get(this, "", "vif", vir))begin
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
            vir.select = item.select;
            vir.op = item.op;
            vir.data = item.data;
            #1;
            seq_item_port.item_done();

            @(posedge vir.clk);
            #1;
            `uvm_info("CASE", "================================================================================",UVM_LOW);
            `uvm_info("DRIVER", $sformatf("reset: %b, valid: %b, select: %b, op: %b, data: %h", vir.reset, vir.valid, vir.select, vir.op, vir.data),UVM_LOW);
        end
    endtask
endclass

class my_observation extends uvm_sequence_item;
    `uvm_object_utils(my_observation);

    function new(string name = "OBSERVATION");
        super.new(name);
    endfunction

    logic reset;
    logic valid;
    logic select;
    logic [1:0]op;
    logic [7:0]data;
    logic [7:0]value0;
    logic [7:0]value1;
    logic done;
    logic error;
endclass

class my_monitor extends uvm_monitor;
    `uvm_component_utils(my_monitor)
    virtual dual_if vir;
    uvm_analysis_port#(my_observation)ap;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        if(!uvm_config_db#(virtual dual_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "FATAL: virtual interface error");
        end

        ap = new("ap", this);
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            my_observation obs;
            obs = my_observation::type_id::create("obs");

            @(posedge vir.clk);
            #1;

            obs.reset = vir.reset;
            obs.valid = vir.valid;
            obs.select = vir.select;
            obs.op = vir.op;
            obs.data = vir.data;
            obs.value0 = vir.value0;
            obs.value1 = vir.value1;
            obs.done = vir.done;
            obs.error = vir.error;

            ap.write(obs);
        end
    endtask
endclass

class my_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(my_scoreboard)
    uvm_analysis_imp #(my_observation, my_scoreboard)imp;
    logic [7:0]e_value0;
    logic [7:0]e_value1;
    logic e_done;
    logic e_error;
    int PASS = 0;
    logic v_pass = 0;
    logic d_pass = 0;
    logic e_pass = 0;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        imp = new("imp", this);
    endfunction

    function void write(my_observation obs);
        if(obs.reset)begin
            e_value0 = 0;
            e_value1 = 0;
            e_done = 0;
            e_error = 0;
        end
        else begin
            if(obs.valid)begin
                e_done = 1'b1;
                if(!obs.select)begin     //S = value0, T = value1
                    case(obs.op)
                        2'b00:begin
                            e_value0 = obs.data;
                            e_error = 0;
                        end

                        2'b01:begin
                            if((e_value0 + obs.data) <= 9'd255)begin
                                e_value0 = e_value0 + obs.data;
                                e_error = 0;
                            end
                            else begin
                                e_error = 1'b1;
                            end
                        end

                        2'b10:begin
                            if((obs.data <= e_value0) && ((obs.data + e_value1) <= 9'd255))begin
                                e_value0 = e_value0 - obs.data;
                                e_value1 = e_value1 + obs.data;
                                e_error = 1'b0;
                            end
                            else begin
                                e_error = 1'b1;
                            end
                        end

                        2'b11:begin
                            e_error = 1'b0;
                        end
                    endcase
                end
                else begin
                    case(obs.op)
                        2'b00:begin
                            e_value1 = obs.data;
                            e_error = 0;
                        end

                        2'b01:begin
                            if((e_value1 + obs.data) <= 9'd255)begin
                                e_value1 = e_value1 + obs.data;
                                e_error = 0;
                            end
                            else begin
                                e_error = 1'b1;
                            end
                        end

                        2'b10:begin
                            if((obs.data <= e_value1) && ((obs.data + e_value0) <= 9'd255))begin
                                e_value1 = e_value1 - obs.data;
                                e_value0 = e_value0 + obs.data;
                                e_error = 1'b0;
                            end
                            else begin
                                e_error = 1'b1;
                            end
                        end

                        2'b11:begin
                            e_error = 1'b0;
                        end
                    endcase
                end
            end
            else begin
                e_done = 1'b0;
                e_error = 1'b0;
            end
        end
        

        if((e_value0 !== obs.value0) || (e_value1 !== obs.value1))begin
            `uvm_info("SCOREBOAR", $sformatf("expected: value0 = %h, value1 = %h, done = %b, error = %b", e_value0, e_value1, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOAR", $sformatf("actual: value0 = %h, value1 = %h, done = %b, error = %b", obs.value0, obs.value1, obs.done, obs.error),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: incorrect data");
        end
        else begin
            v_pass = 1'b1;
        end

        if(e_done !== obs.done)begin
            `uvm_info("SCOREBOAR", $sformatf("expected: value0 = %h, value1 = %h, done = %b, error = %b", e_value0, e_value1, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOAR", $sformatf("actual: value0 = %h, value1 = %h, done = %b, error = %b", obs.value0, obs.value1, obs.done, obs.error),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: incorrect done");
        end
        else begin
            d_pass = 1'b1;
        end

        if(e_error !== obs.error)begin
            `uvm_info("SCOREBOAR", $sformatf("expected: value0 = %h, value1 = %h, done = %b, error = %b", e_value0, e_value1, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOAR", $sformatf("actual: value0 = %h, value1 = %h, done = %b, error = %b", obs.value0, obs.value1, obs.done, obs.error),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: incorrect done");
        end
        else begin
            e_pass = 1'b1;
        end

        if(v_pass && d_pass && e_pass)begin
            `uvm_info("SCOREBOARD", "--------------------PASS!!---------------------",UVM_LOW);
            `uvm_info("SCOREBOAR", $sformatf("expected: value0 = %h, value1 = %h, done = %b, error = %b", e_value0, e_value1, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOAR", $sformatf("actual: value0 = %h, value1 = %h, done = %b, error = %b", obs.value0, obs.value1, obs.done, obs.error),UVM_LOW);
            PASS++;
            v_pass = 1'b0;
            d_pass = 1'b0;
            e_pass = 1'b0;
        end

        `uvm_info("CASE", "================================================================================",UVM_LOW);
    endfunction
endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    my_driver dri;
    my_monitor mon;
    my_scoreboard scr;
    uvm_sequencer#(my_item) seqr;
    my_sequence seq;
    virtual dual_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        seqr = uvm_sequencer#(my_item)::type_id::create("seqr", this);
        dri = my_driver::type_id::create("DRIVER", this);
        mon = my_monitor::type_id::create("MONITOR", this);
        scr = my_scoreboard::type_id::create("SCOREBOARD", this);

        if(!uvm_config_db#(virtual dual_if)::get(this, "", "vif", vir))begin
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
        `uvm_info("TEST", "========================= [START] =========================", UVM_LOW);
        `uvm_info("TEST", "===========================================================",UVM_LOW);

        seq = my_sequence::type_id::create("seq");
        seq.start(seqr);
        #1;

        `uvm_info("TEST", "===========================================================",UVM_LOW);
        `uvm_info("TEST", "========================== [END] ==========================", UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass


module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    dual_if bus(clk);

    dual_dut u_dual(.bus(bus));

    initial begin
        uvm_config_db#(virtual dual_if)::set(null, "uvm_test_top", "vif", bus);
        uvm_config_db#(virtual dual_if)::set(null, "uvm_test_top.DRIVER", "vif", bus);
        uvm_config_db#(virtual dual_if)::set(null, "uvm_test_top.MONITOR", "vif", bus);

        bus.reset = 1'b1;
        bus.valid = 1'b0;
        bus.select = 1'b0;
        bus.op = 2'b00;
        bus.data = 8'd0;

        run_test("my_test");
    end
endmodule


/*
UVM25.sv(162) @ 1916000: uvm_test_top.DRIVER [CASE] ================================================================================
UVM25.sv(163) @ 1916000: uvm_test_top.DRIVER [DRIVER] reset: 0, valid: 1, select: 0, op: 01, data: e7
UVM25.sv(358) @ 1916000: uvm_test_top.SCOREBOARD [SCOREBOARD] --------------------PASS!!---------------------
UVM25.sv(359) @ 1916000: uvm_test_top.SCOREBOARD [SCOREBOAR] expected: value0 = f6, value1 = 22, done = 1, error = 1
UVM25.sv(360) @ 1916000: uvm_test_top.SCOREBOARD [SCOREBOAR] actual: value0 = f6, value1 = 22, done = 1, error = 1
UVM25.sv(367) @ 1916000: uvm_test_top.SCOREBOARD [CASE] ================================================================================
UVM25.sv(162) @ 1926000: uvm_test_top.DRIVER [CASE] ================================================================================
UVM25.sv(163) @ 1926000: uvm_test_top.DRIVER [DRIVER] reset: 0, valid: 1, select: 0, op: 10, data: de
UVM25.sv(331) @ 1926000: uvm_test_top.SCOREBOARD [SCOREBOAR] expected: value0 = f6, value1 = 22, done = 1, error = 1
UVM25.sv(332) @ 1926000: uvm_test_top.SCOREBOARD [SCOREBOAR] actual: value0 = 18, value1 = 22, done = 1, error = 1
UVM25.sv(333) @ 1926000: uvm_test_top.SCOREBOARD [SCOREBOARD] FATAL: incorrect data
===== UVM COUNTS =====

문제 상황: f6 - de, 22 + de 수행하는 객체. 
발견된 문제: 22 + de 는 8비트를 넘어가 오버플로우 발생으로 저장소 2개는 값을 유지하고 error를 내보내야함.
            DUT는 저장소0의 f6 - de는 수행하고, 22는 유지하엿음.
*/
