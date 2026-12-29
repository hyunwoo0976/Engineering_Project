import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps

interface mask_if(input logic clk);
    logic reset;
    logic valid;
    logic [1:0] mask;
    logic [15:0] data;
    logic [15:0] value;
    logic done;

    modport DUT(input clk, reset, valid, mask, data,
                output value, done);
endinterface

module mask_dut(mask_if.DUT bus);
    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.value <= 16'd0;
            bus.done <= 1'b0;
        end
        else begin
            bus.done <= bus.valid;
            if(bus.valid)begin
                if(bus.mask[0]) bus.value[7:0] <= bus.data[7:0];
                if(bus.mask[1]) bus.value[15:8] <= bus.data[15:8];
            end
        end
    end
endmodule

// 

class my_item extends uvm_sequence_item;
    `uvm_object_utils_begin(my_item)
        `uvm_field_int(reset, UVM_ALL_ON)
        `uvm_field_int(valid, UVM_ALL_ON)
        `uvm_field_int(mask, UVM_ALL_ON)
        `uvm_field_int(data, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit reset;
    rand bit valid;
    rand bit [1:0]mask;
    rand bit [15:0]data;

    constraint u_rand{
        reset dist{1'b0 := 95, 1'b1 := 5};
        valid dist{1'b0 := 30, 1'b1 := 70};
        mask dist {2'b00 := 20, 2'b11 := 20, [2'b01 : 2'b10] :/ 60};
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
            i.mask = 2'b00;
            i.data = 16'd0;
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
    `uvm_component_utils(my_driver)
    virtual mask_if vir;
    my_item item;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual mask_if)::get(this, "", "vif", vir))begin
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
            vir.mask = item.mask;
            vir.data = item.data;

            seq_item_port.item_done();

            @(posedge vir.clk);
            #1;
            `uvm_info("CASE", "=========================================================================",UVM_LOW);
            `uvm_info("DRIVER", $sformatf("reset: %b, valid: %b, mask: %b, data: %h", vir.reset, vir.valid, vir.mask, vir.data),UVM_LOW);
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
    logic [1:0]mask;
    logic [15:0]data;
    logic [15:0]value;
    logic done;
endclass

class my_monitor extends uvm_monitor;
    `uvm_component_utils(my_monitor)
    virtual mask_if vir;
    my_observation obs;
    uvm_analysis_port#(my_observation)ap;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual mask_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "FATAL: virtual interface error");
        end
        ap = new("ap", this);
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            obs = my_observation::type_id::create("obs");
            @(posedge vir.clk);
            #1;

            obs.reset = vir.reset;
            obs.valid = vir.valid;
            obs.mask = vir.mask;
            obs.data = vir.data;
            obs.value = vir.value;
            obs.done = vir.done;

            ap.write(obs);
        end
    endtask
endclass

class my_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(my_scoreboard)
    uvm_analysis_imp#(my_observation, my_scoreboard)imp;

    logic [15:0]e_value;
    logic e_done;
    logic d_pass = 0;
    logic v_pass = 0;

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
        end
        else begin
            if(!obs.valid)begin
                e_done = 0;
            end
            else begin
                e_done = 1;
                case(obs.mask)
                    2'b00:begin
                        e_value = e_value;
                    end 

                    2'b01:begin
                        e_value = {e_value[15:8], obs.data[7:0]};
                    end

                    2'b10:begin
                        e_value = {obs.data[15:8], e_value[7:0]};
                    end

                    2'b11:begin
                        e_value = obs.data;
                    end
                endcase
            end
        end

        if(obs.value !== e_value)begin
            v_pass = 1'b0;
            `uvm_info("SCOREBOARD", $sformatf("expected: value = %h, done = %b",e_value, e_done),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: value = %h, done = %b",obs.value, obs.done),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: value incorrect");
        end
        else begin
            v_pass = 1'b1;
        end

        if(obs.done !== e_done)begin
            d_pass = 1'b0;
            `uvm_info("SCOREBOARD", $sformatf("expected: value = %h, done = %b",e_value, e_done),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: value = %h, done = %b",obs.value, obs.done),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: done incorrect");
        end
        else begin
            d_pass = 1'b1;
        end

        if(v_pass && d_pass)begin
            `uvm_info("SCOREBOARD", $sformatf("expected: value = %h, done = %b",e_value, e_done),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: value = %h, done = %b",obs.value, obs.done),UVM_LOW);
            `uvm_info("SCOREBOARD", "---------------------------------------PASS---------------------------------------",UVM_LOW);
            {v_pass, d_pass} = 2'b00;
        end
    endfunction
endclass

class my_agent extends uvm_agent;
    `uvm_component_utils(my_agent)
    uvm_sequencer#(my_item) seqr;
    my_driver dri;
    my_monitor mon;

    function new(string name = "AGENT", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(get_is_active() == UVM_ACTIVE)begin
            dri = my_driver::type_id::create("DRIVER", this);
            seqr = uvm_sequencer#(my_item)::type_id::create("seqr",this);
        end
        mon = my_monitor::type_id::create("MONITOR", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if(get_is_active() == UVM_ACTIVE)begin
            dri.seq_item_port.connect(seqr.seq_item_export);
        end
    endfunction
endclass

class my_env extends uvm_env;
    `uvm_component_utils(my_env)
    my_agent passive_agent;
    my_agent active_agent;
    my_scoreboard scr;

    function new(string name = "ENV", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        passive_agent = my_agent::type_id::create("PASSIVE_AGENT", this);
        active_agent = my_agent::type_id::create("ACTIVE_AGENT", this);
        scr = my_scoreboard::type_id::create("SCOREBOARD", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        passive_agent.mon.ap.connect(scr.imp);
    endfunction
endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    my_env env;
    my_sequence seq;
    virtual mask_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = my_env::type_id::create("ENV",this);

        if(!uvm_config_db#(virtual mask_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("TEST", "FATAL: virtual interface error");
        end

        uvm_config_db#(uvm_bitstream_t)::set(this, "ENV.ACTIVE_AGENT", "is_active", UVM_ACTIVE);
        uvm_config_db#(uvm_bitstream_t)::set(this, "ENV.PASSIVE_AGENT", "is_active", UVM_PASSIVE);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "======================================= [ START ] =======================================",UVM_LOW);

        seq = my_sequence::type_id::create("seq");
        seq.start(env.active_agent.seqr);

        @(posedge vir.clk);
        @(posedge vir.clk);
        #1;
        `uvm_info("TEST", "======================================= [ END ] =======================================",UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass

module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    mask_if bus(clk);
    mask_dut dut(.bus(bus));

    initial begin
        uvm_config_db#(virtual mask_if)::set(null, "uvm_test_top", "vif", bus);
        uvm_config_db#(virtual mask_if)::set(null, "uvm_test_top.ENV.ACTIVE_AGENT.DRIVER", "vif", bus);
        uvm_config_db#(virtual mask_if)::set(null, "uvm_test_top.ENV.PASSIVE_AGENT.MONITOR", "vif", bus);
        uvm_config_db#(virtual mask_if)::set(null, "uvm_test_top.ENV.ACTIVE_AGENT.MONITOR", "vif", bus);

        bus.reset = 1'b1;
        bus.valid = 1'b0;
        bus.mask = 2'b00;
        bus.data = 16'd0;

        run_test("my_test");
    end
endmodule



