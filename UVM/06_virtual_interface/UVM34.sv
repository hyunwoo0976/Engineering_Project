`timescale 1ns/1ps
`include "uvm_macros.svh"

interface alu34_req_if(input logic clk);
    logic reset, valid;
    logic [1:0] op;
    logic [7:0] a, b;
    logic [3:0] tag;
    modport DUT(input clk, reset, valid, op, a, b, tag);
endinterface

interface alu34_rsp_if(input logic clk, reset);
    logic valid, error;
    logic [7:0] data;
    logic [3:0] tag;
    modport DUT(input clk, output valid, error, data, tag);
    
    // SVA samples before the NBA update at each rising edge.
    a_reset: assert property (@(posedge clk)
        reset |=> ({valid, error, data, tag} === '0))
        else $error("Reset did not clear the response");
    a_idle: assert property (@(posedge clk)
        !valid |-> ({error, data, tag} === '0))
        else $error("Idle response has nonzero payload");
endinterface

module alu34_dut(alu34_req_if.DUT req, alu34_rsp_if.DUT rsp);
    logic [13:0] decoded, pipe0, pipe1;
    logic [8:0] sum;
    always_comb begin
        sum = {1'b0, req.a} + {1'b0, req.b};
        decoded = '0;
        if(req.valid) begin
            case(req.op)
                2'b00: decoded = {1'b1, sum[8], (sum[8] ? 8'hff : sum[7:0]), req.tag};
                2'b01: decoded = {1'b1, (req.a < req.b),
                                  ((req.a < req.b) ? 8'h00 : (req.a - req.b)), req.tag};
                2'b10: decoded = {1'b1, 1'b0, (req.a ^ req.b), req.tag};
                2'b11: decoded = {1'b1, 1'b1, 8'h00, req.tag};
            endcase
        end
    end
    always_ff @(posedge req.clk) begin
        if(req.reset) begin
            pipe0 <= '0;
            pipe1 <= '0;
            {rsp.valid, rsp.error, rsp.data, rsp.tag} <= '0;
        end
        else begin
            pipe0 <= decoded;
            pipe1 <= pipe0;
            {rsp.valid, rsp.error, rsp.data, rsp.tag} <= pipe1;
        end
    end
endmodule

package alu34_pkg;
    import uvm_pkg::*;

    // Stimulus is separate from the four-state observations.
    class alu34_item extends uvm_sequence_item;
        `uvm_object_utils(alu34_item)
        rand bit reset, valid;
        rand bit [1:0] op;
        rand bit [7:0] a, b;
        rand bit [3:0] tag;
        constraint no_random_reset { reset == 0; valid dist {1 := 4, 0 := 1}; }
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class alu34_request extends uvm_sequence_item;
        `uvm_object_utils(alu34_request)
        int unsigned cycle;
        logic reset, valid;
        logic [1:0] op;
        logic [7:0] a, b;
        logic [3:0] tag;
        function new(string name = "request_sample");
            super.new(name);
        endfunction
    endclass

    class alu34_response extends uvm_sequence_item;
        `uvm_object_utils(alu34_response)
        int unsigned cycle;
        logic valid, error;
        logic [7:0] data;
        logic [3:0] tag;
        function new(string name = "response_sample");
            super.new(name);
        endfunction
    endclass

    class alu34_config extends uvm_object;
        `uvm_object_utils(alu34_config)
        virtual alu34_req_if req;
        virtual alu34_rsp_if rsp;
        function new(string name = "cfg");
            super.new(name);
        endfunction
    endclass

    class alu34_driver extends uvm_driver #(alu34_item);
        `uvm_component_utils(alu34_driver)
        virtual alu34_req_if vif;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            alu34_item item;
            forever begin
                seq_item_port.get_next_item(item);
                @(negedge vif.clk);
                {vif.reset, vif.valid, vif.op, vif.a, vif.b, vif.tag} =
                    {item.reset, item.valid, item.op, item.a, item.b, item.tag};
                seq_item_port.item_done();
            end
        endtask
    endclass

    class alu34_req_monitor extends uvm_monitor;
        `uvm_component_utils(alu34_req_monitor)
        virtual alu34_req_if vif;
        uvm_analysis_port #(alu34_request) ap;
        function new(string name, uvm_component parent);
            super.new(name, parent);
            ap = new("ap", this);
        endfunction
        task run_phase(uvm_phase phase);
            alu34_request sample;
            int unsigned cycle = 0;
            forever begin
                @(posedge vif.clk);
                #1ns;
                sample = alu34_request::type_id::create("sample");
                sample.cycle = ++cycle;
                {sample.reset, sample.valid, sample.op, sample.a, sample.b, sample.tag} =
                    {vif.reset, vif.valid, vif.op, vif.a, vif.b, vif.tag};
                ap.write(sample);
            end
        endtask
    endclass

    class alu34_rsp_monitor extends uvm_monitor;
        `uvm_component_utils(alu34_rsp_monitor)
        virtual alu34_rsp_if vif;
        uvm_analysis_port #(alu34_response) ap;
        function new(string name, uvm_component parent);
            super.new(name, parent);
            ap = new("ap", this);
        endfunction
        task run_phase(uvm_phase phase);
            alu34_response sample;
            int unsigned cycle = 0;
            forever begin
                @(posedge vif.clk);
                #1ns;
                sample = alu34_response::type_id::create("sample");
                sample.cycle = ++cycle;
                {sample.valid, sample.error, sample.data, sample.tag} =
                    {vif.valid, vif.error, vif.data, vif.tag};
                ap.write(sample);
            end
        endtask
    endclass

    class alu34_request_agent extends uvm_agent;
        `uvm_component_utils(alu34_request_agent)
        virtual alu34_req_if vif;
        alu34_req_monitor mon;
        alu34_driver drv;
        uvm_sequencer #(alu34_item) seqr;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            mon = alu34_req_monitor::type_id::create("mon", this);
            mon.vif = vif;
            if(get_is_active() == UVM_ACTIVE) begin
                drv = alu34_driver::type_id::create("drv", this);
                drv.vif = vif;
                seqr = uvm_sequencer#(alu34_item)::type_id::create("seqr", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            if(get_is_active() == UVM_ACTIVE)
                drv.seq_item_port.connect(seqr.seq_item_export);
        endfunction
    endclass

    class alu34_response_agent extends uvm_agent;
        `uvm_component_utils(alu34_response_agent)
        virtual alu34_rsp_if vif;
        alu34_rsp_monitor mon;
        function new(string name, uvm_component parent);
            super.new(name, parent);
            is_active = UVM_PASSIVE;
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            mon = alu34_rsp_monitor::type_id::create("mon", this);
            mon.vif = vif;
        endfunction
    endclass

    class alu34_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(alu34_scoreboard)
        uvm_tlm_analysis_fifo #(alu34_request) req_fifo;
        uvm_tlm_analysis_fifo #(alu34_response) rsp_fifo;
        alu34_response pending[$];
        int unsigned checked_cycles, matched, accepted, cancelled;
        function new(string name, uvm_component parent);
            super.new(name, parent);
            req_fifo = new("req_fifo", this);
            rsp_fifo = new("rsp_fifo", this);
        endfunction

        function alu34_response predict(alu34_request req);
            alu34_response exp;
            int a, b, result;
            exp = alu34_response::type_id::create("expected");
            exp.cycle = req.cycle + 2;
            exp.valid = 1;
            exp.tag = req.tag;
            exp.error = 0;
            exp.data = 0;
            a = int'(req.a);
            b = int'(req.b);
            case(req.op)
                0: begin
                    result = a + b;
                    exp.error = result > 255;
                    exp.data = exp.error ? 8'hff : 8'(result);
                end
                1: begin
                    result = a - b;
                    exp.error = result < 0;
                    exp.data = exp.error ? 8'h00 : 8'(result);
                end
                2: exp.data = req.a ^ req.b;
                3: exp.error = 1;
            endcase
            return exp;
        endfunction

        task run_phase(uvm_phase phase);
            alu34_request req;
            alu34_response rsp, due;
            logic [13:0] expected;
            forever begin
                req_fifo.get(req);
                rsp_fifo.get(rsp);
                if(req.cycle != rsp.cycle)
                    `uvm_fatal("ALIGN", "Request and response observations are out of sync")

                expected = '0;
                if(req.reset) begin
                    cancelled += pending.size();
                    pending.delete();
                end
                else begin
                    if(pending.size() != 0) begin
                        if(pending[0].cycle == req.cycle) begin
                            due = pending.pop_front();
                            expected = {due.valid, due.error, due.data, due.tag};
                        end
                    end
                    if(req.valid) begin
                        pending.push_back(predict(req));
                        accepted++;
                    end
                end

                checked_cycles++;
                if({rsp.valid, rsp.error, rsp.data, rsp.tag} !== expected)
                    `uvm_error("MISMATCH", $sformatf(
                        "cycle=%0d expected=%h got=%h (valid/error/data/tag)",
                        req.cycle, expected, {rsp.valid, rsp.error, rsp.data, rsp.tag}))
                else if(expected[13])
                    matched++;
            end
        endtask

        function void check_phase(uvm_phase phase);
            super.check_phase(phase);
            if(pending.size() || req_fifo.used() || rsp_fifo.used() ||
               matched == 0 || matched + cancelled != accepted)
                `uvm_error("INCOMPLETE", "Missing comparisons or unconsumed observations")
        endfunction
        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            `uvm_info("SUMMARY", $sformatf(
                "cycles=%0d accepted=%0d matched=%0d cancelled=%0d",
                checked_cycles, accepted, matched, cancelled), UVM_LOW)
        endfunction
    endclass

    class alu34_coverage extends uvm_subscriber #(alu34_response);
        `uvm_component_utils(alu34_coverage)
        covergroup cg with function sample(logic error, logic [7:0] data);
            cp_error: coverpoint error;
            cp_data: coverpoint data {
                bins zero = {0};
                bins middle = {[1:254]};
                bins max_value = {255};
            }
        endgroup
        function new(string name, uvm_component parent);
            super.new(name, parent);
            cg = new();
        endfunction
        function void write(alu34_response t);
            if(t.valid === 1'b1)
                cg.sample(t.error, t.data);
        endfunction
        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            `uvm_info("COVERAGE", $sformatf("response coverage=%0.1f%%",
                     cg.get_inst_coverage()), UVM_LOW)
        endfunction
    endclass

    class alu34_env extends uvm_env;
        `uvm_component_utils(alu34_env)
        alu34_request_agent request;
        alu34_response_agent response;
        alu34_scoreboard scb;
        alu34_coverage cov;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            alu34_config cfg;
            super.build_phase(phase);
            if(!uvm_config_db#(alu34_config)::get(this, "", "cfg", cfg))
                `uvm_fatal("CFG", "ALU environment config is missing")
            if(cfg == null)
                `uvm_fatal("CFG", "ALU environment config is null")
            if(cfg.req == null || cfg.rsp == null)
                `uvm_fatal("CFG", "Request or response interface is missing")
            request = alu34_request_agent::type_id::create("request", this);
            request.vif = cfg.req;
            response = alu34_response_agent::type_id::create("response", this);
            response.vif = cfg.rsp;
            scb = alu34_scoreboard::type_id::create("scb", this);
            cov = alu34_coverage::type_id::create("cov", this);
        endfunction
        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            request.mon.ap.connect(scb.req_fifo.analysis_export);
            response.mon.ap.connect(scb.rsp_fifo.analysis_export);
            response.mon.ap.connect(cov.analysis_export);
        endfunction
    endclass

    class alu34_directed_seq extends uvm_sequence #(alu34_item);
        `uvm_object_utils(alu34_directed_seq)
        function new(string name = "directed");
            super.new(name);
        endfunction
        task send(bit reset = 0, bit valid = 0, bit [1:0] op = 0,
                  bit [7:0] a = 0, bit [7:0] b = 0, bit [3:0] tag = 0);
            alu34_item item = alu34_item::type_id::create("item");
            start_item(item);
            {item.reset, item.valid, item.op, item.a, item.b, item.tag} =
                {reset, valid, op, a, b, tag};
            finish_item(item);
        endtask
        virtual task exercise();
            send(0, 1, 0, 254, 1, 7);
            send(0, 1, 0, 255, 1, 7);
            send(0, 1, 1, 9, 9, 7);
            send();
            send(0, 1, 1, 2, 3, 1);
            send(0, 1, 2, 8'h55, 8'haa, 2);
            send(0, 1, 3, 0, 0, 3);
            repeat(2) send();
            send(0, 1, 0, 4, 5, 4);
            send();
            send(1, 1, 0, 0, 0, 5); // Reset on the due edge.
            send(0, 1, 2, 2, 3, 6);
        endtask
        task body();
            send(1);
            exercise();
            repeat(3) send(); // Let all accepted requests reach their due edges.
        endtask
    endclass

    class alu34_random_seq extends alu34_directed_seq;
        `uvm_object_utils(alu34_random_seq)
        function new(string name = "random_seq");
            super.new(name);
        endfunction
        task exercise();
            alu34_item item;
            super.exercise();
            repeat(100) begin
                item = alu34_item::type_id::create("random_item");
                start_item(item);
                if(!item.randomize())
                    `uvm_fatal("RAND", "ALU item randomization failed")
                finish_item(item);
            end
        endtask
    endclass

    class alu34_test extends uvm_test;
        `uvm_component_utils(alu34_test)
        alu34_env env;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = alu34_env::type_id::create("env", this);
        endfunction
        task run_phase(uvm_phase phase);
            alu34_directed_seq seq;
            phase.raise_objection(this);
            seq = alu34_directed_seq::type_id::create("seq");
            seq.start(env.request.seqr);
            // The last item was driven at negedge. Let the monitors finish
            // the next posedge sample before ending the run phase.
            @(negedge env.request.vif.clk);
            phase.drop_objection(this);
        endtask
    endclass

    class alu34_random_test extends alu34_test;
        `uvm_component_utils(alu34_random_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            alu34_directed_seq::type_id::set_type_override(alu34_random_seq::get_type());
            super.build_phase(phase);
        endfunction
    endclass
endpackage

module Top;
    import uvm_pkg::*;
    import alu34_pkg::*;
    logic clk = 0;
    always #5ns clk = ~clk;
    alu34_req_if req(clk);
    alu34_rsp_if rsp(clk, req.reset);
    alu34_dut dut(.req(req), .rsp(rsp));

    initial begin
        alu34_config cfg;
        {req.reset, req.valid, req.op, req.a, req.b, req.tag} =
            {1'b1, 1'b0, 2'b00, 8'h00, 8'h00, 4'h0};
        cfg = alu34_config::type_id::create("cfg");
        cfg.req = req;
        cfg.rsp = rsp;
        uvm_config_db#(alu34_config)::set(null, "uvm_test_top.env", "cfg", cfg);
        uvm_root::get().set_timeout(20us, 0);
        run_test("alu34_test");
    end
endmodule
