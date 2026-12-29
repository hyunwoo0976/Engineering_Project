import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps
interface counter_if(input logic clk);
    logic reset, valid;
    logic [1:0] op;
    logic [7:0] data, count;
    logic done, error;
    modport DUT(
        input clk, reset, valid, op, data,
        output count, done, error
    );

    assert property(
        @(posedge clk)
        reset |=> ((count == 0) && (done == 0) && (error == 0) == 1'b1)
    )
    else $error("ASSERT ERROR: reset error");

    assert property(
        @(posedge clk)
        !reset && !valid |=> ($stable(count) && ((done == 0) && (error == 0) == 1'b1))
    )
    else $error("ASSERT ERROR: stable error");

    assert property(
        @(posedge clk)
        !reset && valid |=> done == 1'b1
    )
    else $error("ASSERT ERROR: run error");
endinterface

module counter_dut(counter_if.DUT bus);
    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.count <= 0;
            bus.done <= 0;
            bus.error <= 0;
        end
        else begin
            bus.done <= bus.valid;
            bus.error <= 0;
            if(bus.valid)begin
                case(bus.op)
                    2'b00: bus.count <= bus.data;
                    2'b01:begin
                        if(bus.count == 8'd255) bus.error <= 1;
                        else bus.count <= bus.count + 8'd1;
                    end
                    2'b10:begin
                        if(bus.count == 0) bus.error <= 1;
                        else bus.count <= bus.count - 8'd1;
                    end
                    2'b11: bus.count <= bus.count;
                endcase
            end
        end
    end
endmodule

//========================================================================================

class my_item extends uvm_sequence_item;
    `uvm_object_utils_begin(my_item)
        `uvm_field_int(reset, UVM_ALL_ON)
        `uvm_field_int(valid, UVM_ALL_ON)
        `uvm_field_int(op, UVM_ALL_ON)
        `uvm_field_int(data, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit reset;
    rand bit valid;
    rand bit [1:0]op;
    rand bit [7:0]data;

    constraint u_rand{
        reset dist{1'b0 := 95, 1'b1 := 5};
        valid dist{1'b0 := 30, 1'b1 := 70};
        op dist {2'b11 := 10, [2'b00 : 2'b10] :/ 90};
    }
endclass





class my_sequence extends uvm_sequence#(my_item);
    `uvm_object_utils(my_sequence)
    int num = 700;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        my_item i;

        repeat(2)begin
            i = my_item::type_id::create("ITEM");
            start_item(i);
            i.reset = 1'b1;
            i.valid = 1'b1;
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
    `uvm_component_utils(my_driver)
    virtual counter_if vir;
    my_item item;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual counter_if)::get(this, "", "vif", vir))begin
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
            vir.data = item.data;
            seq_item_port.item_done();

            @(posedge vir.clk);
            #1;
            `uvm_info("CASE", "==============================================================================",UVM_LOW);
            `uvm_info("DRIVER", $sformatf("reset: %b, valid: %b, op: %b, data: %h", vir.reset, vir.valid, vir.op, vir.data),UVM_LOW);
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
    logic [7:0]count;
    logic done;
    logic error;
endclass





class my_monitor extends uvm_monitor;
    `uvm_component_utils(my_monitor)
    virtual counter_if vir;
    uvm_analysis_port#(my_observation)ap;
    my_observation obs;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
        cg_request = new();
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual counter_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "FATAL: virtual interface error");
        end
        ap = new("ap", this);
    endfunction

    covergroup cg_request with function sample(
        logic [1:0]sampled_op
    );
        cp_op: coverpoint sampled_op{
            bins write_op = {2'b00};
            bins incre_op = {2'b01};
            bins decre_op = {2'b10};
            bins stay_op = {2'b11};
        }
    endgroup

    task run_phase(uvm_phase phase);
        forever begin
            obs = my_observation::type_id::create("obs");

            @(posedge vir.clk);
            #1;

            obs.reset = vir.reset;
            obs.valid = vir.valid;
            obs.op = vir.op;
            obs.data = vir.data;
            obs.count = vir.count;
            obs.done = vir.done;
            obs.error = vir.error;

            if(!obs.reset && obs.valid)begin
                cg_request.sample(obs.op);
            end

            `uvm_info("COVERAGE", $sformatf("coverage: %0.1f%%", cg_request.get_inst_coverage()),UVM_LOW);

            `uvm_info("MONITOR", $sformatf({"name = %s | input : reset = %b, valid = %b, op = %b, data = %h",
            " | output: count = %h, done = %b, error = %b"},
            get_full_name(), obs.reset, obs.valid, obs.op, obs.data, obs.count, obs.done, obs.error),
            UVM_LOW);
            ap.write(obs);
        end
    endtask
endclass




class my_agent extends uvm_agent;
    `uvm_component_utils(my_agent)
    my_driver dri;
    my_monitor mon;
    uvm_sequencer#(my_item)seqr;

    function new(string name = "AGENT", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(get_is_active() == UVM_ACTIVE)begin
            dri = my_driver::type_id::create("drive", this);
            seqr = uvm_sequencer#(my_item)::type_id::create("sqr", this);
        end
        mon = my_monitor::type_id::create("probe", this);

        `uvm_info("AGENT_LOG",
            $sformatf("name = %s | mode = %s | driver_null = %b | sequencer_null %b",
                get_full_name(),
                (get_is_active() == UVM_PASSIVE) ? "PASSIVE" : "ACTIVE",
                dri == null,
                seqr == null),
            UVM_LOW);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if(get_is_active() == UVM_ACTIVE)begin
            dri.seq_item_port.connect(seqr.seq_item_export);
        end
    endfunction
endclass





class my_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(my_scoreboard)
    uvm_analysis_imp#(my_observation, my_scoreboard)imp;
    logic [7:0]e_count;
    logic e_done;
    logic e_error;
    int PASS = 0;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp= new("imp", this);
    endfunction

    function void write(my_observation obs);
        if(obs.reset)begin
            e_count = 0;
            e_done = 0;
            e_error = 0;
        end
        else begin
            if(!obs.valid)begin
                e_error = 1'b0;
                e_done = 1'b0;
            end
            else begin
                e_done = 1'b1;
                case(obs.op)
                    2'b00:begin
                        e_count = obs.data;
                        e_error = 1'b0;
                    end 

                    2'b01:begin
                        if(e_count < 8'd255)begin
                            e_count = e_count + 1'b1;
                            e_error = 1'b0;
                        end
                        else begin
                            e_error = 1'b1;
                        end
                    end

                    2'b10:begin
                        if(e_count > 8'd0)begin
                            e_count = e_count - 1'b1;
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

        if(e_count !== obs.count)begin
            `uvm_info("SCOREBOARD", $sformatf("expected: count = %h, done = %b, error = %b",e_count, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: count = %h, done = %b, error = %b",obs.count, obs.done, obs.error),UVM_LOW);
            `uvm_info("SCOREBOARD", "---------------------------------[ FAIL ]---------------------------------",UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL:incorrect");
        end
        else begin
            if(e_done !== obs.done)begin
                `uvm_info("SCOREBOARD", $sformatf("expected: count = %h, done = %b, error = %b",e_count, e_done, e_error),UVM_LOW);
                `uvm_info("SCOREBOARD", $sformatf("actual: count = %h, done = %b, error = %b",obs.count, obs.done, obs.error),UVM_LOW);
                `uvm_info("SCOREBOARD", "---------------------------------[ FAIL ]---------------------------------",UVM_LOW);
                `uvm_fatal("SCOREBOARD", "FATAL:incorrect");
            end
            else begin
                if(e_error !== obs.error)begin
                    `uvm_info("SCOREBOARD", $sformatf("expected: count = %h, done = %b, error = %b",e_count, e_done, e_error),UVM_LOW);
                    `uvm_info("SCOREBOARD", $sformatf("actual: count = %h, done = %b, error = %b",obs.count, obs.done, obs.error),UVM_LOW);
                    `uvm_info("SCOREBOARD", "---------------------------------[ FAIL ]---------------------------------",UVM_LOW);
                    `uvm_fatal("SCOREBOARD", "FATAL:incorrect");
                end
                else begin
                    `uvm_info("SCOREBOARD", $sformatf("expected: count = %h, done = %b, error = %b",e_count, e_done, e_error),UVM_LOW);
                    `uvm_info("SCOREBOARD", $sformatf("actual: count = %h, done = %b, error = %b",obs.count, obs.done, obs.error),UVM_LOW);
                    `uvm_info("SCOREBOARD", "---------------------------------[ PASS ]---------------------------------",UVM_LOW);
                    PASS++;
                end
            end
        end

        `uvm_info("SCOREBOARD", $sformatf("PASS: %0d", PASS),UVM_LOW);
    endfunction
endclass






class my_env extends uvm_env;
    `uvm_component_utils(my_env)
    my_agent PASSIVE_AGENT;
    my_agent ACTIVE_AGENT;
    my_scoreboard scr;

    function new(string name = "ENV", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        PASSIVE_AGENT = my_agent::type_id::create("observer",this);
        ACTIVE_AGENT = my_agent::type_id::create("producer", this);
        scr = my_scoreboard::type_id::create("checker", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        PASSIVE_AGENT.mon.ap.connect(scr.imp);
    endfunction
endclass





class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    my_env env;
    my_sequence seq;
    virtual counter_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = my_env::type_id::create("LAB", this);

        if(!uvm_config_db#(virtual counter_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("TEST", "FATAL: virtual interface error");
        end

        uvm_config_db#(uvm_bitstream_t)::set(this, "LAB.producer", "is_active", UVM_ACTIVE);
        uvm_config_db#(uvm_bitstream_t)::set(this, "LAB.observer", "is_active", UVM_PASSIVE);
    endfunction


    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "====================================================[ START ]===================================================",UVM_LOW);

        seq = my_sequence::type_id::create("seq");
        seq.start(env.ACTIVE_AGENT.seqr);

        @(posedge vir.clk);
        @(posedge vir.clk);
        #1;

        `uvm_info("TEST", "=====================================================[ END ]====================================================",UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass




module Top;
    logic clk = 0;
    always #5clk = ~clk;
    counter_if bus(clk);
    counter_dut dut(.bus(bus));

    initial begin
        uvm_config_db#(virtual counter_if)::set(null, "uvm_test_top", "vif", bus);
        uvm_config_db#(virtual counter_if)::set(null, "uvm_test_top.LAB.producer.drive", "vif", bus);
        uvm_config_db#(virtual counter_if)::set(null, "uvm_test_top.LAB.observer.probe", "vif", bus);
        uvm_config_db#(virtual counter_if)::set(null, "uvm_test_top.LAB.producer.probe", "vif", bus);

        bus.reset = 1'b1;
        bus.valid = 1'b0;
        bus.op = 2'b00;
        bus.data = 8'd0;

        run_test("my_test");
    end
endmodule