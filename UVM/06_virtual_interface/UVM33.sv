import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps

interface uvm33_req_if(input logic clk, reset);
    logic valid;
    logic [1:0] op;
    logic [7:0] a, b;
    logic [3:0] tag;

    modport DUT(input clk, reset, valid, op, a, b, tag);
endinterface

interface uvm33_rsp_if(input logic clk, reset);
    logic valid, error;
    logic [7:0] data;
    logic [3:0] tag;

    modport DUT(input clk, reset, output valid, error, data, tag);
endinterface

module uvm33_alu(uvm33_req_if.DUT req, uvm33_rsp_if.DUT rsp);
    typedef struct packed {
        logic valid;
        logic error;
        logic [7:0] data;
        logic [3:0] tag;
    } response_t;

    response_t decoded, stage0, stage1;
    logic [8:0] sum;

    always_comb begin
        sum = {1'b0, req.a} + {1'b0, req.b};
        decoded = '0;
        if(req.valid)begin
            decoded.valid = 1'b1;
            decoded.tag = req.tag;
            case(req.op)
                2'b00:begin
                    decoded.error = sum[8];
                    decoded.data = sum[8] ? 8'hff : sum[7:0];
                end
                2'b01:begin
                    decoded.error = req.a < req.b;
                    decoded.data = decoded.error ? 8'h00 : req.a - req.b;
                end
                2'b10: decoded.data = req.a ^ req.b;
                default: decoded.error = 1'b1;
            endcase
        end
    end

    always_ff @(posedge req.clk)begin
        if(req.reset)begin
            stage0 <= '0;
            stage1 <= '0;
            {rsp.valid, rsp.error, rsp.data, rsp.tag} <= '0;
        end
        else begin
            stage0 <= decoded;
            stage1 <= stage0;
            {rsp.valid, rsp.error, rsp.data, rsp.tag} <= stage1;
        end
    end
endmodule

//=================================================================================

class my_item extends uvm_sequence_item;
    `uvm_object_utils_begin(my_item)
        `uvm_field_int(reset,UVM_ALL_ON)
        `uvm_field_int(valid,UVM_ALL_ON)
        `uvm_field_int(op, UVM_ALL_ON)
        `uvm_field_int(a,UVM_ALL_ON)
        `uvm_field_int(b,UVM_ALL_ON)
        `uvm_field_int(tag,UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit reset;
    rand bit valid;
    rand bit [1:0]op;
    rand bit [7:0]a;
    rand bit [7:0]b;
    rand bit [3:0]tag;

    constraint u_rand{
        reset dist {1'b0 := 96, 1'b1 := 4};
        valid dist {1'b0 := 30, 1'b1 := 70};
        op dist {[2'b00 : 2'b10] :/ 90, 2'b11 := 10};
    }
endclass

class my_sequence extends uvm_sequence#(my_item);
    `uvm_object_utils(my_sequence)
    my_item i;
    int num = 400;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        repeat(2)begin
            i = my_item::type_id::create("ITEM");
            start_item(i);
            i.valid = 1'b0;
            i.op = 2'b00;
            i.a = 8'd0;
            i.b = 8'd0;
            i.tag = 4'b0000;
            finish_item(i);
        end

        repeat(num)begin
            i = my_item::type_id::create("ITEM");
            start_item(i);
            if(i.randomize() == 0)begin
                `uvm_fatal("SEQUENCE", "FATAL:randomize error");
            end
            finish_item(i);
        end
    endtask
endclass

class my_driver extends uvm_driver#(my_item);
    `uvm_component_utils(my_driver)
    my_item item;
    virtual uvm33_req_if vir;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual uvm33_req_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("DRIVER", "FATAL:virtual interface error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(item);

            @(negedge vir.clk);
            #1;
            vir.valid = item.valid;
            vir.op = item.op;
            vir.a = item.a;
            vir.b = item.b;
            vir.tag = item.tag;

            seq_item_port.item_done();

            @(posedge vir.clk);
            #1;
            `uvm_info("CASE", "====================================",UVM_LOW);
            `uvm_info("DRIVER", $sformatf("reset: %b, valid: %b, op: %b, a: %h, b: %h, tag: %b",vir.reset, vir.valid, vir.op, vir.a, vir.b, vir.tag),UVM_LOW);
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
    logic [7:0]a;
    logic [7:0]b;
    logic [3:0]tag;
    
    logic out_reset;
    logic out_valid;
    logic [7:0]out_data;
    logic out_error;
    logic [3:0]out_tag;
endclass


class my_monitor extends uvm_monitor;
    `uvm_component_utils(my_monitor)
    virtual uvm33_req_if vir_in;
    virtual uvm33_rsp_if vir_out;
    my_observation obs;
    uvm_analysis_port#(my_observation)ap;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual uvm33_req_if)::get(this, "", "vif", vir_in))begin
            `uvm_fatal("MONITOR", "FATAL:virtual interface error");
        end

        if(!uvm_config_db#(virtual uvm33_rsp_if)::get(this, "", "vif", vir_out))begin
            `uvm_fatal("MONITOR", "FATAL:virtual interface error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            obs = my_observation::type_id::create("obs");
            @(posedge vir_in.clk);
            #1;

            obs.reset = vir_in.reset;
            obs.valid = vir_in.valid;
            obs.op = vir_in.op;
            obs.a = vir_in.a;
            obs.b = vir_in.b;
            obs.tag = vir_in.tag;

            @(posedge vir_in.clk);
            obs.out_valid = vir_out.valid;
            obs.out_data = vir_out.data;
            obs.out_error = vir_out.error;
            obs.out_tag = vir_out.tag;

            ap.write(obs);
        end
    endtask
endclass

class my_coverage extends uvm_subscriber#(my_observation);
    `uvm_component_utils(my_coverage)
    int received_count = 0;
    int sampled_count = 0;

    covergroup cg_request with function sample(
        logic [1:0]sampled_op
    );
        cp_op : coverpoint sampled_op{
            bins add_op = {2'b00};
            bins sub_op = {2'b01};
            bins xor_op = {2'b10};
            bins none_op = {2'b11};
        }
    endgroup

    function new(string name = "COVERAGE", uvm_component parent = null);
        super.new(name, parent);
        cg_request = new();
    endfunction

    function void write(my_observation t);
        received_count++;
        if(!t.reset && t.valid)begin
            cg_request.sample(t.op);
            sampled_count++;
        end
    endfunction

    function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if(received_count > 400)begin
            `uvm_error("COVERAGE", "ERROR: over receive");
        end

        if(received_count < sampled_count)begin
            `uvm_error("COVERAGE", "ERROR: something wrong");
        end
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COVERAGE", $sformatf("REPORT: coverage = %0.1f%%", cg_request.get_inst_coverage),UVM_LOW);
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
    logic [7:0]e_data;
    logic e_error;
    logic [3:0]e_tag;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
        imp = new("imp", this);
    endfunction
    
    function void write(my_observation obs);
        if(obs.reset)begin
            e_data = 8'd0;
            e_error = 1'b0;
            e_tag = 4'b0;
        end
        else begin
            if(!obs.valid)begin
                e_tag = 0;
                e_error = 0;
                e_data = 0;
            end
            else begin
                e_tag = obs.tag;
                case(obs.op)
                    2'b00:begin
                        if({1'b0, obs.a} + {1'b0,obs.b} > 9'd255)begin
                            e_data = 8'd255;
                            e_error = 1'b1;
                        end
                        else begin
                            e_data = obs.a + obs.b;
                            e_error = 1'b0;
                        end
                    end 

                    2'b01:begin
                        if(obs.a < obs.b)begin
                            e_data = 8'd0;
                            e_error = 1'b1;
                        end
                        else begin
                            e_data = obs.a - obs.b;
                            e_error = 1'b0;
                        end
                    end

                    2'b10:begin
                        e_data = obs.a ^ obs.b;
                        e_error = 1'b0;
                    end

                    2'b11:begin
                        e_error = 1'b1;
                    end
                endcase
            end
        end
        `uvm_info("SCOREBOARD", $sformatf("reset :%b, valid: %b",obs.reset, obs.valid),UVM_LOW);
        `uvm_info("SCOREBOARD", $sformatf("expected: error = %b, tag = %b, data = %h", e_error, e_tag, e_data),UVM_LOW);
        `uvm_info("SCOREBOARD", $sformatf("actual: error = %b, tag = %b, data = %h", obs.out_error, obs.out_tag, obs.out_data),UVM_LOW);


        if(obs.valid !== obs.out_valid)begin
            `uvm_fatal("SCOREBOARD", "FATAL:valid incorrect");
        end

        if(obs.out_data !== e_data)begin
            `uvm_fatal("SCOREBOARD", "FATAL:data incorrect");
        end

        if(obs.out_error !== e_error)begin
            `uvm_fatal("SCOREBOARD", "FATAL:error incorrect");
        end

        if(obs.out_tag != obs.tag)begin
            `uvm_fatal("SCOREBOARD", "FATAL:tag incorrect");
        end
    endfunction
endclass

class my_env extends uvm_env;
    `uvm_component_utils(my_env)
    my_scoreboard scr;
    my_coverage cov;
    my_agent PASSIVE;
    my_agent ACTIVE;


    function new(string name = "ENV", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        scr = my_scoreboard::type_id::create("SCOREBOARD", this);
        cov = my_coverage::type_id::create("COVERAGE", this);
        PASSIVE = my_agent::type_id::create("response", this);
        ACTIVE = my_agent::type_id::create("request", this);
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
    virtual uvm33_req_if vir;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = my_env::type_id::create("ENV",this);
        if(!uvm_config_db#(virtual uvm33_req_if)::get(this, "","vif", vir))begin
            `uvm_fatal("TEST", "FATAL:virtual interface error");
        end

        uvm_config_db#(uvm_bitstream_t)::set(this, "ENV.request", "is_active", UVM_ACTIVE);
        uvm_config_db#(uvm_bitstream_t)::set(this, "ENV.response", "is_active", UVM_PASSIVE);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "===========================[ start ]===========================",UVM_LOW);
        
        seq = my_sequence::type_id::create("seq");
        seq.start(env.ACTIVE.seqr);

        @(posedge vir.clk);
        @(posedge vir.clk);
        #1;
        
        
        `uvm_info("TEST", "============================[ end ]============================",UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass


module Top;
    logic clk = 0;
    logic reset = 1;
    always #5 clk = ~clk;

    uvm33_req_if bus_in(clk, reset);
    uvm33_rsp_if bus_out(clk, reset);
    uvm33_alu dut(.req(bus_in), .rsp(bus_out));

    initial begin
        uvm_config_db#(virtual uvm33_req_if)::set(null, "uvm_test_top", "vif", bus_in);
        uvm_config_db#(virtual uvm33_req_if)::set(null, "uvm_test_top.ENV.request.DRIVER", "vif", bus_in);
        uvm_config_db#(virtual uvm33_req_if)::set(null, "uvm_test_top.ENV.response.MONITOR", "vif", bus_in);
        uvm_config_db#(virtual uvm33_rsp_if)::set(null, "uvm_test_top.ENV.response.MONITOR", "vif", bus_out);
        uvm_config_db#(virtual uvm33_req_if)::set(null, "uvm_test_top.ENV.request.MONITOR", "vif", bus_in);
        uvm_config_db#(virtual uvm33_rsp_if)::set(null, "uvm_test_top.ENV.request.MONITOR", "vif", bus_out);

        bus_in.valid = 1'b0;
        bus_in.op = 2'b00;
        bus_in.a = 8'd0;
        bus_in.b = 8'd0;
        bus_in.tag = 4'b0;

        run_test("my_test");
    end
endmodule

        


        


