import uvm_pkg::*;
`include "uvm_macros.svh"

interface calc_if(input logic clk);
    logic reset;
    logic valid;
    logic [7:0]a,b;
    logic done;
    logic [8:0]result;

    clocking cb @(posedge clk);
        default input #1step output #0;
        input done, result;
        output reset, valid, a, b;
    endclocking

    modport DUT_calc(
        input reset, valid, a, b,clk,
        output done, result
    );

    modport TB(
        clocking cb
    );

    assert property(
        @(posedge clk) disable iff(reset)
        valid |=> done && (result == ($past(a) + $past(b)))
    )
    else $error("ASSERT ERROR!!");

    assert property(
        @(posedge clk) disable iff(reset)
        !valid |=> !done && $stable(result)
    )
    else $error("ASSERT ERROR!!");

    assert property(
        @(posedge clk)
        reset |-> !done && (result == 0)
    )
    else $error("RESET ERROR!!");
endinterface

//================================[DUT]=============================================================================
module calc(
    calc_if.DUT_calc bus
);
    always_ff @(posedge bus.clk) begin
        if(bus.reset)begin
            bus.done <= 0;
            bus.result <= 0;
        end
        else begin
            if(bus.valid)begin
                bus.result <= bus.a + bus.b;
                bus.done <= 1;
            end
            else begin
                bus.done <= 0;
            end
        end
    end
endmodule


//================================[class]=============================================================================
class my_driver extends uvm_component;
    `uvm_component_utils(my_driver)
    virtual calc_if vir;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif_dri", vir))begin
            `uvm_fatal("INTERFACE ERROR", "driver interface error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        #1;
        @(vir.cb);
        vir.reset <= 0;

//==============chapter1===============
        @(negedge vir.clk);
        vir.valid <= 1;
        vir.a <= 8'h03;
        vir.b <= 8'h05;

        @(vir.cb);
        vir.valid <= 0;

//==============chapter2===============
        @(negedge vir.clk);
        vir.valid <= 1;
        vir.a <= 8'hFF;
        vir.b <= 8'h01;

        @(vir.cb);
        vir.valid <= 0;

//==============chapter2===============
        @(negedge vir.clk);
        vir.valid <= 1;
        vir.a <= 8'h20;
        vir.b <= 8'h11;

        @(vir.cb);
        vir.valid <= 0;
    endtask
endclass

class my_monitor extends uvm_component;
    `uvm_component_utils(my_monitor)
    virtual calc_if vir;
    int count = 0;
    logic[8:0] actual_result;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        if(!uvm_config_db#(virtual calc_if)::get(this, "", "vif_mon", vir))begin
           `uvm_fatal("CLASS ERROR", "monitor fatal"); 
        end
    endfunction

    task run_phase(uvm_phase phase);
        while (count < 3) begin
            @(vir.cb);
            if(!vir.cb.done)begin
                actual_result = 0;
            end
            else begin
                actual_result = vir.cb.result;
                `uvm_info("MONITOR", $sformatf("actual_result: %h", actual_result),UVM_LOW);
                count++;
            end
        end
    endtask

endclass

class my_agent extends uvm_agent;
    `uvm_component_utils(my_agent)
    my_driver d;
    my_monitor m;
    virtual calc_if vir;

    function new(string name = "AGENT", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        d = my_driver::type_id::create("dri", this);
        m = my_monitor::type_id::create("mon", this);
    endfunction


endclass

class my_env extends uvm_env;
    `uvm_component_utils(my_env)
    my_agent a;

    function new(string name = "ENV", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        a = my_agent::type_id::create("AGENT", this);
    endfunction

endclass

class my_test extends uvm_test;
    `uvm_component_utils(my_test)
    my_env e;

    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        e = my_env::type_id::create("ENV", this);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "start", UVM_LOW);
        #100;
        `uvm_info("TEST", "END", UVM_LOW);
        phase.drop_objection(this);
    endtask
endclass


//==================[verification module]==============================
module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    calc_if bus(clk);
    calc u_calc(.bus(bus));

    initial begin
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top.ENV.AGENT.dri", "vif_dri", bus);
        uvm_config_db#(virtual calc_if)::set(null, "uvm_test_top.ENV.AGENT.mon", "vif_mon", bus);

        bus.reset = 1; bus.valid = 0; bus.a = 0; bus.b = 0; bus.done = 0;
        bus.result = 0;
        
        run_test("my_test");
    end
endmodule