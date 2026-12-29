/*class my_item extends uvm_sequence_item;
    `uvm_object_utils(my_item)

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit [7:0]data;
endclass

class my_sequence extends uvm_sequence#(my_item);
    `uvm_object_utils(my_sequence)

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task send(bit reset = 0, bit valid = 0, bit [7:0]data = 0);
        my_item item;

        item = my_item::type_id::create("ITEM");
        start_item(item);
        item.reset = reset;
        item.valid = valid;
        item.data = data;
        finish_item(item);
    endtask

    virtual task exercise();
        send(0, 1, 8'd30);
        send (0, 1, 8'd20);
    endtask

    task body();
        repeat(2) send(1);
        exercise();
    endtask
endclass

class rand_sequence extends my_sequence;
    `uvm_object_utils(rand_sequence)
    my_item item;

    function new(string name = "RANDOM_ITEM");
        super.new(name);
    endfunction

    task exercise();
        super.exercise();
        repeat(100)begin
            item = my_item::type_id::create("random_item");
            start_item(item);
            if(item.randomize() == 0)begin
                `uvm_fatal("RANDOM", "FATAL:randomize error");
            end
            finish_item(item);
        end
    endtask
endclass
*/

class setting extends uvm_object;
    `uvm_object_utils(setting)

    function new(string name = "SETTING");
        super.new(name)
    endfunction

    virtual simple_in vir_in;
    virtual simple_out vir_out;
endclass

class my_driver extends uvm_driver#(my_item);
    `uvm_component_utils(my_driver)
    setting set;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        @(posedge set.vir_in.clk);
    endtask
endclass


class my_agent extends uvm_agent;
    `uvm_component_utils(my_agent)
    my_driver dri;
    setting set;

    function new(string name = "AGENT", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(get_is_active() == UVM_ACTIVE)begin
            dri = my_driver::type_id::create("DRIVER",this);
            dri.set = set;
        end
    endfunction
endclass


class my_env extends uvm_env;
    `uvm_component_utils(my_env)
    setting set;
    my_agent agent1;
    my_agent agent2;

    function new(string name = "ENV", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(setting)::get(this, "", "vif", set))begin
            `uvm_fatal("ENV", "set error");
        end
        agent1 = my_agent::type_id::create("agent1",this);
        agent2 = my_agent::type_id::create("agent2",this);

        agent1.set = set;
        agent2.set = set;
    endfunction
endclass

module Top;
    logic clk = 0;
    always #5 clk = ~clk;
    simple_in bus_in(clk);
    simple_out bus_out(clk);

    setting set;

    

    initial begin
        set = setting::type_id::create("set");

        set.vir_in = bus_in;
        set.vir_out = bus_out;

        uvm_config_db#(setting)::set(null, "uvm_test_top.ENV", "vif", set);
    end
endmodule
