import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps

interface quota_if(input logic clk);
    logic reset, valid;
    logic [1:0] op;
    logic [7:0] amount;
    logic [7:0] used, limit;
    logic done, error;
    modport DUT(input clk, reset, valid, op, amount,
                output used, limit, done, error);
endinterface

module quota_dut(quota_if.DUT bus);
    logic [7:0] candidate;
    always_comb begin
        candidate = bus.used + bus.amount;
    end

    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.used <= 0;
            bus.limit <= 8'd200;
            bus.done <= 0;
            bus.error <= 0;
        end
        else begin
            bus.done <= bus.valid;
            bus.error <= 0;
            if(bus.valid)begin
                case(bus.op)
                    2'b00:begin
                        if(bus.amount < bus.used) bus.error <= 1;
                        else bus.limit <= bus.amount;
                    end
                    2'b01:begin
                        if(candidate > bus.limit) bus.error <= 1;
                        else bus.used <= candidate;
                    end
                    2'b10:begin
                        if(bus.amount > bus.used) bus.error <= 1;
                        else bus.used <= bus.used - bus.amount;
                    end
                    2'b11:begin
                        bus.used <= bus.used;
                    end
                endcase
            end
        end
    end
endmodule

//=============================================================================================

class my_item extends uvm_sequence_item;
    `uvm_object_utils_begin(my_item)
        `uvm_field_int(reset, UVM_ALL_ON)
        `uvm_field_int(valid, UVM_ALL_ON)
        `uvm_field_int(op, UVM_ALL_ON)
        `uvm_field_int(amount, UVM_ALL_ON)
    `uvm_object_utils_end
    
    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit reset;
    rand bit valid;
    rand bit [1:0]op;
    rand bit [7:0]amount;

    constraint u_rand{
        reset dist{1'b0 := 95, 1'b1 := 5};
        valid dist{1'b0 := 70, 1'b1 := 30};
        op dist{[2'b00 : 2'b10] :/ 90, 2'b11 := 10};
    }
endclass

class my_sequence extends uvm_sequence#(my_item);
    `uvm_object_utils(my_sequence)
    my_item i;
    int num = 800;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        repeat(2)begin
            i = my_item::type_id::create("item");
            start_item(i);
            i.reset = 1'b1;
            i.valid = 1'b0;
            i.op = 2'b00;
            i.amount = 8'd0;
            finish_item(i);
        end

        repeat(num)begin
            i = my_item::type_id::create("item");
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
    virtual quota_if vir;
    my_item item;
    
    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual quota_if)::get(this, "", "vif", vir))begin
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
            vir.amount = item.amount;

            seq_item_port.item_done();

            @(posedge vir.clk);
            #1;
            `uvm_info("CASE", "=============================================================================================", UVM_LOW);
            `uvm_info("DRIVER", $sformatf("reset: %b, valid: %b, op: %b, amount: %h", vir.reset, vir.valid, vir.op, vir.amount),UVM_LOW);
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
    logic [7:0]amount;
    logic [7:0]used;
    logic [7:0]limit;
    logic done;
    logic error;
endclass


class my_monitor extends uvm_monitor;
    `uvm_component_utils(my_monitor)
    my_observation obs;
    virtual quota_if vir;
    uvm_analysis_port#(my_observation)ap;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual quota_if)::get(this, "", "vif", vir))begin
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
            obs.op = vir.op;
            obs.amount = vir.amount;
            obs.limit = vir.limit;
            obs.used = vir.used;
            obs.done = vir.done;
            obs.error = vir.error;

            ap.write(obs);
        end
    endtask
endclass

class my_coverage extends uvm_subscriber#(my_observation);
    `uvm_component_utils(my_coverage)
    int received_count = 0;
    int sampled_count = 0;

    function new(string name = "COVERAGE", uvm_component parent = null);
        super.new(name, parent);
        cg_request = new();
    endfunction

    covergroup cg_request with function sample(
        logic [1:0]sampled_op
    );
        cp_op :coverpoint sampled_op{
            bins set_op = {2'b00};
            bins add_op = {2'b01};
            bins trans_op = {2'b10};
            bins sear_op = {2'b11};
        }
    endgroup

    function void write(my_observation t);
        received_count++;
        if(t.valid)begin
            cg_request.sample(t.op);
            sampled_count++;
        end
    endfunction

    function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if(received_count != 6)begin
            `uvm_error("CHECK", "ERROR: received_count error");
        end

        if(sampled_count != 5)begin
            `uvm_error("CHECK", "ERROR: sampled_count error");
        end
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("REPORT", $sformatf("name = %s, received_count = %0d, sampled_count = %0d, coverage = %0.1f%%", get_full_name(), received_count, sampled_count, cg_request.get_inst_coverage()),UVM_LOW);
    endfunction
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
            dri = my_driver::type_id::create("DRIVER", this);
            seqr = uvm_sequencer#(my_item)::type_id::create("seqr", this);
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

class my_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(my_scoreboard)

    uvm_analysis_imp#(my_observation, my_scoreboard)imp;
    logic [7:0]e_used;
    logic [7:0]e_limit;
    logic e_done;
    logic e_error;
    logic u_pass;
    logic l_pass;
    logic d_pass;
    logic e_pass;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
    endfunction

    function void write(my_observation obs);
        if(obs.reset)begin
            e_used = 8'd0;
            e_limit = 8'd200;
            e_done = 1'b0;
            e_error = 1'b0;
        end
        else begin
            if(!obs.valid)begin
                e_done = 1'b0;
                e_error = 1'b0;
            end
            else begin
                e_done = 1'b1;
                case(obs.op)
                    2'b00:begin
                        if(obs.amount >= e_used)begin
                            e_limit = obs.amount;
                            e_error = 1'b0;
                        end
                        else begin
                            e_error = 1'b1;
                        end
                    end

                    2'b01:begin
                        if(({1'b0, obs.amount} + {1'b0, e_used}) <= {1'b0, e_limit})begin
                            e_used = e_used + obs.amount;
                            e_error = 1'b0;
                        end
                        else begin
                            e_error = 1'b1;
                        end
                    end
                    2'b10:begin
                        if(obs.amount <= e_used)begin
                            e_used = e_used - obs.amount;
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
        
        {u_pass, l_pass, d_pass, e_pass} = 4'b0000;

        if(e_used !== obs.used)begin
            u_pass = 1'b0;
        end
        else begin
            u_pass = 1'b1;
        end
        
        if(e_limit !== obs.limit)begin
            l_pass = 1'b0;
        end
        else begin
            l_pass = 1'b1;
        end

        if(e_done !== obs.done)begin
            d_pass = 1'b0;
        end
        else begin
            d_pass = 1'b1;
        end

        if(e_error !== obs.error)begin
            e_pass = 1'b0;
        end
        else begin
            e_pass = 1'b1;
        end


        if(u_pass && l_pass && d_pass && e_pass)begin
            `uvm_info("SCOREBOARD", "---------------------------------------------PASS---------------------------------------------", UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("expected: used = %h, limit = %h, done = %b, error = %b", e_used, e_limit, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: used = %h, limit = %h, done = %b, error = %b", obs.used, obs.limit, obs.done, obs.error),UVM_LOW);
        end
        else begin
            `uvm_info("SCOREBOARD", "---------------------------------------------FAIL---------------------------------------------", UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("expected: used = %h, limit = %h, done = %b, error = %b", e_used, e_limit, e_done, e_error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("actual: used = %h, limit = %h, done = %b, error = %b", obs.used, obs.limit, obs.done, obs.error),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: incorrect!");
        end
    endfunction
endclass

class my_env extends uvm_env;
    `uvm_component_utils(my_env)
    my_agent PASSIVE;
    my_agent ACTIVE;
    my_scoreboard scr;
    my_coverage cov;

    function new(string name = "ENV", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        PASSIVE = my_agent::type_id::create("audit", this);
        ACTIVE = my_agent::type_id::create("source", this);
        scr = my_scoreboard::type_id::create("scr", this);
        cov = my_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        PASSIVE.mon.ap.connect(scr.imp);
        PASSIVE.mon.ap.connect(cov.analysis_export);
    endfunction
endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    my_env env;
    my_sequence seq;
    virtual quota_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = my_env::type_id::create("WORK", this);
        if(!uvm_config_db#(virtual quota_if)::get(this, "", "vif",vir))begin
            `uvm_fatal("ENV", "FATAL:virtual interface error");
        end

        uvm_config_db#(uvm_bitstream_t)::set(this, "WORK.source", "is_active", UVM_ACTIVE);
        uvm_config_db#(uvm_bitstream_t)::set(this, "WORK.audit", "is_active", UVM_PASSIVE);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "====================================================[ START ]====================================================",UVM_LOW);

        seq = my_sequence::type_id::create("seq", this);
        seq.start(env.ACTIVE.seqr);

        @(posedge vir.clk);
        @(posedge vir.clk);
        #1;

        `uvm_info("TEST", "=====================================================[ END ]=====================================================",UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass

module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    quota_if bus(clk);
    quota_dut dut(.bus(bus));

    initial begin
        uvm_config_db#(virtual quota_if)::set(null, "uvm_test_top", "vif", bus);
        uvm_config_db#(virtual quota_if)::set(null, "uvm_test_top.WORK.source.DRIVER", "vif", bus);
        uvm_config_db#(virtual quota_if)::set(null, "uvm_test_top.WORK.source.MONITOR", "vif", bus);
        uvm_config_db#(virtual quota_if)::set(null, "uvm_test_top.WORK.audit.MONITOR", "vif", bus);

        bus.reset = 1'b1;
        bus.valid = 1'b0;
        bus.op = 2'b00;
        bus.amount = 8'd0;

        run_test("my_test");
    end
endmodule