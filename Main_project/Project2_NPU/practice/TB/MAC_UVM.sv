package item_pkg;
    import uvm_pkg::*;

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
        logic [7:0]a;
        logic [7:0]b;
        logic [31:0]acc;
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
        virtual MAC_if vir;

        function new(string name = "DRIVER", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
        endfunction

        task run_phase(uvm_phase phase);
            forever begin
                seq_item_port.get_next_item(item);

                @(negedge vir.clk);
                #1;

                vir.reset = item.reset;
                vir.in_valid = item.in_valid;
                vir.in_last = item.in_last;
                vir.a = item.a;
                vir.b = item.b;

                `uvm_info("DRIVER", $sformat("reset: %b, in_valid: %b, in_last: %b, a: %h, b: %h",vir.reset, vir.in_valid, vir.in_last, vir.a, vir.b),UVM_LOW);

                seq_item_port.item_done(item);
            end
        endtask
    endclass


    class my_monitor extends uvm_monitor;
        `uvm_component_utils(my_monitor)
        my_item item;
        uvm_analysis_port#(my_observation)ap;
        my_observation obs;

        function new(string name = "MONITOR", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
        endfunction

        task run_phase(uvm_phase phase);
            forever begin
                obs = my_observation::type_id::create("obs");
                @(posedge vir.clk);
                #1;

                obs.reset = vir.reset;
                obs.in_valid = vir.in_valid;
                obs.in_last = vir.in_last;
                obs.a = vir.a;
                obs.b = vir.b;
                obs.acc = vir.acc;
                obs.done = vir.done;

                ap.write(obs);
            end
endpackage

package test_pkg;
    import uvm_pkg::*;
    import MAC_tb_pkg::*;
    import item_pkg::*;
    `include "uvm_macros.svh"
    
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
endpackage
