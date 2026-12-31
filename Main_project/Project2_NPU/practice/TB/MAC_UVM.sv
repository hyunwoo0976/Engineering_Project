`include "uvm_macros.svh"

package item_pkg;
    import uvm_pkg::*;

    class setting extends uvm_object;
        `uvm_object_utils(setting)

        virtual MAC_if vir;

        function new(string name = "SETTINE");
            super.new(name);
        endfunction
    endclass

    class my_item extends uvm_sequence_item;
        `uvm_object_utils(my_item)

        function new(string name = "ITEM");
            super.new(name);
        endfunction

        rand bit reset;
        rand bit signed [7:0]a, b;
        rand bit in_valid;
        rand bit in_last;

        constraint u_rand{
            reset dist{1'b0 := 96, 1'b1 := 4};
            in_valid dist{1'b0 := 30, 1'b1 := 70};
            in_last dist{1'b0 := 70, 1'b1 := 30};
        }
    endclass

    class my_observation extends uvm_sequence_item;
        `uvm_object_utils(my_observation)

        function new(string name = "OBSERVATION");
            super.new(name);
        endfunction

        logic reset;
        logic in_valid;
        logic in_last;
        logic signed[7:0]a;
        logic signed[7:0]b;
        logic signed[31:0]acc;
        logic done;
    endclass
endpackage

package MAC_tb_pkg;
    import uvm_pkg::*;
    import item_pkg::*;
    `include "uvm_macros.svh"

    class my_driver extends uvm_driver#(my_item);
        `uvm_component_utils(my_driver)
        my_item item;
        setting set;

        function new(string name = "DRIVER", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
        endfunction

        task run_phase(uvm_phase phase);
            forever begin
                seq_item_port.get_next_item(item);

                @(negedge set.vir.clk);
                #1;

                set.vir.reset = item.reset;
                set.vir.in_valid = item.in_valid;
                set.vir.in_last = item.in_last;
                set.vir.a = item.a;
                set.vir.b = item.b;

                `uvm_info("CASE", "==========================[START CASE]==========================",UVM_LOW);
                `uvm_info("DRIVER", $sformatf("reset: %b, in_valid: %b, in_last: %b, a: %h, b: %h",set.vir.reset, set.vir.in_valid, set.vir.in_last, set.vir.a, set.vir.b),UVM_LOW);

                seq_item_port.item_done();
            end
        endtask
    endclass


    class my_monitor extends uvm_monitor;
        `uvm_component_utils(my_monitor)
        my_item item;
        uvm_analysis_port#(my_observation)ap;
        my_observation obs;
        setting set;

        function new(string name = "MONITOR", uvm_component parent = null);
            super.new(name, parent);
            ap = new("ap", this);
        endfunction

        task run_phase(uvm_phase phase);
            forever begin
                obs = my_observation::type_id::create("obs");
                @(posedge set.vir.clk);
                #1;

                obs.reset = set.vir.reset;
                obs.in_valid = set.vir.in_valid;
                obs.in_last = set.vir.in_last;
                obs.a = set.vir.a;
                obs.b = set.vir.b;
                obs.acc = set.vir.acc;
                obs.done = set.vir.done;

                ap.write(obs);
            end
        endtask
    endclass

    class my_agent extends uvm_agent;
        `uvm_component_utils(my_agent)
        my_driver dri;
        my_monitor mon;
        uvm_sequencer#(my_item) seqr;
        setting set;

        function new(string name = "AGENT", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if(get_is_active() == UVM_ACTIVE)begin
                dri = my_driver::type_id::create("DRIVER", this);
                seqr = uvm_sequencer#(my_item)::type_id::create("SEQR", this);
                dri.set = set;
            end
            mon = my_monitor::type_id::create("MONITOR", this);
            mon.set = set;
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
        logic signed[31:0]e_acc = 0;
        logic e_done = 0;

        function new(string name = "SCOREBOARD", uvm_component parent = null);
            super.new(name, parent);
            imp = new("imp", this);
        endfunction

        function void write(my_observation obs);

            if(obs.reset)begin
                e_acc = 0;
                e_done = 0;
            end
            else begin
                if(!obs.in_valid)begin
                    e_done = 0;   
                end
                else begin
                    e_acc = e_acc + (obs.a * obs.b);
                    e_done = 0;
                    if(obs.in_last)begin
                        e_done = 1'b1;
                    end
                    else begin
                        e_done = 1'b0;
                    end
                end
            end


            if((e_acc !== obs.acc) || (e_done !== obs.done))begin
                `uvm_info("LOG", "-------------------------FAIL!!-------------------------",UVM_LOW);
                `uvm_info("SCOREBOARD", $sformatf("expected: acc= %h, done = %b",e_acc, e_done),UVM_LOW);
                `uvm_info("SCOREBOARD", $sformatf("actual: acc= %h, done = %b",obs.acc, obs.done),UVM_LOW);
                `uvm_fatal("SCOREBOARD", "incorrect acc");
            end
            else begin
                `uvm_info("LOG", "-------------------------PASS!!-------------------------",UVM_LOW);
                `uvm_info("SCOREBOARD", $sformatf("expected: acc= %h, done = %b",e_acc, e_done),UVM_LOW);
                `uvm_info("SCOREBOARD", $sformatf("actual: acc= %h, done = %b",obs.acc, obs.done),UVM_LOW);
                `uvm_info("CASE", "==========================[END CASE]==========================",UVM_LOW);
            end
        endfunction
    endclass



    class my_env extends uvm_env;
        `uvm_component_utils(my_env)
        my_agent passive;
        my_agent active;
        my_scoreboard scr;
        setting set;

        function new(string name = "ENV", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            scr = my_scoreboard::type_id::create("SCOREBOARD", this);
            passive = my_agent::type_id::create("PASSIVE", this);
            active = my_agent::type_id::create("ACTIVE", this);
            if(!uvm_config_db#(setting)::get(this, "", "set", set))begin
                `uvm_fatal("ENV", "SETTING ERROR");
            end
            uvm_config_db#(uvm_active_passive_enum)::set(this, "PASSIVE", "is_active", UVM_PASSIVE);
            uvm_config_db#(uvm_active_passive_enum)::set(this, "ACTIVE", "is_active", UVM_ACTIVE);
            passive.set = set;
            active.set = set;
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            passive.mon.ap.connect(scr.imp);
        endfunction
    endclass
        
endpackage

package test_pkg;
    import uvm_pkg::*;
    import MAC_tb_pkg::*;
    import item_pkg::*;
    
    class my_sequence extends uvm_sequence#(my_item);
        `uvm_object_utils(my_sequence)
        my_item i;
        int num = 200;

        function new(string name = "SEQUENCE");
            super.new(name);
        endfunction

        task body();
            repeat(2)begin
                i = my_item::type_id::create("reset_ITEM");
                start_item(i);
                i.reset = 1'b1;
                i.in_valid = 1'b0;
                i.in_last = 1'b0;
                i.a = 0;
                i.b = 0;
                finish_item(i);
            end

            repeat(num)begin
                i = my_item::type_id::create("rand_ITEM");
                start_item(i);
                if(i.randomize() == 0)begin
                    `uvm_fatal("SEQUENCE", "randomize error");
                end
                finish_item(i);
            end

            repeat(2)begin
                i = my_item::type_id::create("reset_ITEM");
                start_item(i);
                i.reset = 1'b1;
                i.in_valid = 1'b0;
                i.in_last = 1'b0;
                i.a = 0;
                i.b = 0;
                finish_item(i);
            end
            
            
            i = my_item::type_id::create("ITEM_case");
            start_item(i);
            i.reset = 1'b0;
            i.in_valid = 1'b1;
            i.a = 3;
            i.b = 2;
            i.in_last = 1'b0;
            finish_item(i);

            start_item(i);
            i.reset = 1'b0;
            i.in_valid = 1'b1;
            i.a = 2;
            i.b = -1;
            i.in_last = 1'b0;
            finish_item(i);

            start_item(i);
            i.reset = 1'b0;
            i.in_valid = 1'b0;
            i.a = 2;
            i.b = -100;
            i.in_last = 1'b0;
            finish_item(i);

            start_item(i);
            i.reset = 1'b0;
            i.in_valid = 1'b1;
            i.a = 2;
            i.b = -10;
            i.in_last = 1'b0;
            finish_item(i);

            start_item(i);
            i.reset = 1'b0;
            i.in_valid = 1'b1;
            i.a = 3;
            i.b = 20;
            i.in_last = 1'b1;
            finish_item(i);

            start_item(i);
            i.reset = 1'b0;
            i.in_valid = 1'b0;
            i.a = 0;
            i.b = 0;
            i.in_last = 1'b0;
            finish_item(i);

            start_item(i);
            i.reset = 1'b1;
            i.in_valid = 1'b0;
            i.a = 0;
            i.b = 0;
            i.in_last = 1'b0;
            finish_item(i);
        endtask
    endclass



    class my_test extends uvm_test;
        `uvm_component_utils(my_test)
        my_env env;
        my_sequence seq;

        function new(string name = "TEST", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = my_env::type_id::create("ENV", this);
        endfunction

        task run_phase(uvm_phase phase);
            phase.raise_objection(this);
            `uvm_info("TEST", "====================================[ START ]====================================",UVM_LOW);
            
            seq = my_sequence::type_id::create("seq");
            seq.start(env.active.seqr);

            #20;

            `uvm_info("TEST", "=====================================[ END ]=====================================",UVM_LOW);
            phase.drop_objection(this);
        endtask
    endclass
endpackage

module Top;
    import uvm_pkg::*;
    import item_pkg::*;
    import test_pkg::*;

    setting set;

    logic clk = 0;
    always #5 clk = ~clk;
    MAC_if bus(clk);
    MAC u_MAC(.bus(bus));

    initial begin
        set = setting::type_id::create("set");
        set.vir = bus;
        uvm_config_db#(setting)::set(null, "uvm_test_top.ENV", "set", set);

        bus.reset = 1;
        bus.in_valid = 0; bus.in_last = 0;
        bus.a = 0;
        bus.b = 0;

        run_test("my_test");
    end
endmodule