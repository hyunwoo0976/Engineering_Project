import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps

interface register_if(input logic clk);
    logic reset;
    logic valid;
    logic [1:0] op;
    logic [7:0] data;
    logic [7:0] value;
    logic done;
    logic error;

    modport DUT(
        input clk, reset, valid, op, data,
        output value, done, error
    );
endinterface

module register_dut(
    register_if.DUT bus
);
    logic [8:0] sum;
    logic carry_q;
    assign sum = {1'b0, bus.value} + {1'b0, bus.data} + {8'd0, carry_q};

    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.value <= 8'd0;
            bus.done <= 1'b0;
            bus.error <= 1'b0;
            carry_q <= 1'b0;
        end
        else begin
            bus.done <= bus.valid;
            bus.error <= 1'b0;
            if(bus.valid)begin
                case(bus.op)
                    2'b00:begin
                        bus.value <= bus.data;
                        bus.error <= 1'b0;
                        carry_q <= 1'b0;
                    end
                    2'b01:begin
                        carry_q <= sum[8];
                        if(sum > 9'd255)begin
                            bus.error <= 1'b1;
                        end
                        else begin
                            bus.value <= sum[7:0];
                            bus.error <= 1'b0;
                        end
                    end
                    2'b10:begin
                        bus.value <= bus.value ^ bus.data;
                        bus.error <= 1'b0;
                        carry_q <= 1'b0;
                    end
                    2'b11:begin
                        bus.error <= 1'b1;
                    end
                endcase
            end
        end
    end
endmodule

//====================[DV]================================

class my_item extends uvm_sequence_item;
    `uvm_object_utils_begin(my_item)
        `uvm_field_int(reset, UVM_ALL_ON)
        `uvm_field_int(valid, UVM_ALL_ON)
        `uvm_field_int(op, UVM_ALL_ON)
        `uvm_field_int(data, UVM_ALL_ON)
    `uvm_object_utils_end

    constraint c_rand{
        reset dist{1'b0 :/ 95, 1'b1 :/ 5};
        valid dist{1'b0 :/ 30, 1'b1 :/ 70};
        op dist{[2'b00:2'b10] :/ 96, 2'b11 := 4};
    }

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit reset;
    rand bit valid;
    rand bit [1:0]op;
    rand bit [7:0]data;
endclass

class my_sequence extends uvm_sequence#(my_item);
    `uvm_object_utils(my_sequence)

    rand int num = 200;
 
    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        my_item i;

        repeat(2)begin
            i = my_item::type_id::create("i");
            start_item(i);
            i.reset = 1'b1;
            i.valid = 1'b0;
            i.op = 2'b00;
            i.data = 8'd0;
            finish_item(i);
        end

        repeat(num)begin
            i = my_item::type_id::create("i");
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
    virtual register_if vir;
    my_item item;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual register_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("DRIVER", "FATAL: virtual interface error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(item);

            @(negedge vir.clk);
            vir.reset = item.reset;
            vir.valid = item.valid;
            vir.op = item.op;
            vir.data = item.data;

            `uvm_info("DRIVER", $sformatf("reset: %b | valid: %b | op: %b || data: %h", vir.reset, vir.valid, vir.op, vir.data),UVM_LOW);
            seq_item_port.item_done();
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
    logic [7:0]data;
    logic [7:0]value;
    logic done;
    logic error;
endclass

class my_monitor extends uvm_monitor;
    `uvm_component_utils(my_monitor)
    virtual register_if vir;
    uvm_analysis_port#(my_observation) ap;
    my_observation obs;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual register_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "FATAL: virtual interface error");
        end
        ap = new("ap", this);
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            @(posedge vir.clk);
            #1;
            obs = my_observation::type_id::create("obs");

            obs.reset = vir.reset;
            obs.valid = vir.valid;
            obs.op = vir.op;
            obs.data = vir.data;
            obs.value = vir.value;
            obs.done = vir.done;
            obs.error = vir.error;

            `uvm_info("MONITOR", $sformatf("INPUT || reset: %b | valid: %b | op: %b | data: %h", obs.reset, obs.valid, obs.op, obs.data),UVM_LOW);
            `uvm_info("MONITOR", $sformatf("OUTPUT || value: %h | done: %b | error: %b", obs.value, obs.done, obs.error),UVM_LOW);

            ap.write(obs);        
        end
    endtask
endclass

class my_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(my_scoreboard)
    uvm_analysis_imp#(my_observation, my_scoreboard)imp;
    logic [8:0]expected_v = 8'd0;
    logic expected_d = 1'b0;
    logic expected_e = 1'b0;
    int PASS = 0;
    logic v_pass = 0;
    logic d_pass = 0;
    logic e_pass = 0;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
    endfunction

    function void write(my_observation obs);
        if(obs.reset)begin
            expected_v = 8'd0;
            expected_d = 1'b0;
            expected_e = 1'b0; 
        end
        else begin
            if(!obs.valid)begin
                expected_d = 1'b0;
                expected_e = 1'b0;
            end
            else begin
                expected_d = 1'b1;
                case(obs.op)
                    2'b00:begin
                        expected_v = obs.data;
                        expected_e =1'b0;
                    end

                    2'b01:begin
                        if((expected_v + obs.data) <= 8'd255)begin
                            expected_v = expected_v + obs.data;
                            expected_e = 1'b0;
                        end
                        else begin
                            expected_e = 1'b1;
                        end
                    end

                    2'b10:begin
                        expected_v = expected_v ^ obs.data;
                        expected_e = 1'b0;
                    end

                    2'b11:begin
                        expected_e = 1'b1;
                    end
                endcase
            end
        end


        if(expected_v !== obs.value)begin
            v_pass = 1'b0;
            `uvm_info("SCOREBOARD", $sformatf("expected value: %h | actual value: %h", expected_v, obs.value),UVM_LOW);  
        end
        else begin
            v_pass = 1'b1;
        end
        if(expected_d !== obs.done)begin
            d_pass = 1'b0;
            `uvm_info("SCOREBOARD", $sformatf("expected done: %b | actual done: %b", expected_d, obs.done),UVM_LOW); 
        end
        else begin
            d_pass = 1'b1; 
        end
        if(expected_e !== obs.error)begin
            e_pass = 1'b0;
            `uvm_info("SCOREBOARD", $sformatf("expected error: %b | actual error: %b", expected_e, obs.error),UVM_LOW); 
        end
        else begin
            e_pass = 1'b1;
        end


        if(v_pass && d_pass && e_pass)begin
            PASS++;
            `uvm_info("SCOREBOARD", $sformatf("PASS || expected: value = %h, done = %b, error = %b | actual: value = %h, done = %b, error = %b",expected_v, expected_d, expected_e, obs.value, obs.done, obs.error),UVM_LOW);
        end
        else begin
            `uvm_fatal("SCOREBOARD", "FATAL!");
        end
    endfunction
endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    uvm_sequencer#(my_item) seqr;
    my_driver dri;
    my_monitor mon;
    my_scoreboard scr;
    my_sequence seq;

    virtual register_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        seqr = uvm_sequencer#(my_item)::type_id::create("seqr", this);

        dri = my_driver::type_id::create("DRIVER", this);
        mon = my_monitor::type_id::create("MONITOR", this);
        scr = my_scoreboard::type_id::create("SCOREBOARD", this);

        if(!uvm_config_db#(virtual register_if)::get(this, "","vif", vir))begin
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
        `uvm_info("TEST", "start", UVM_LOW);

        seq = my_sequence::type_id::create("seq");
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
    register_if bus(clk);

    register_dut dut(.bus(bus));

    initial begin
        uvm_config_db#(virtual register_if)::set(null, "uvm_test_top.DRIVER","vif", bus);
        uvm_config_db#(virtual register_if)::set(null, "uvm_test_top.MONITOR","vif", bus);
        uvm_config_db#(virtual register_if)::set(null, "uvm_test_top","vif", bus);

        bus.reset = 1;
        bus.valid = 0;
        bus.op = 0;
        bus.data = 0;

        run_test("my_test");
    end
endmodule


        

        


