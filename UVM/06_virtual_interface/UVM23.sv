import uvm_pkg::*;
`include "uvm_macros.svh"
`timescale 1ns/1ps

interface account_if(input logic clk);
    logic reset;
    logic valid;
    logic [1:0] op;
    logic [7:0] amount;
    logic [7:0] balance;
    logic done;
    logic error;

    modport DUT(
        input clk, reset, valid, op, amount,
        output balance, done, error
    );
endinterface

module account_dut(
    account_if.DUT bus
);
    logic [8:0] sum;
    assign sum = {1'b0, bus.balance} + {1'b0, bus.amount};

    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.balance <= 8'd0;
            bus.done <= 1'b0;
            bus.error <= 1'b0;
        end
        else begin
            bus.done <= bus.valid;
            bus.error <= 1'b0;
            if(bus.valid)begin
                case(bus.op)
                    2'b00:begin
                        if(sum > 9'd255) bus.error <= 1'b1;
                        else bus.balance <= sum[7:0];
                    end
                    2'b01:begin
                        if(bus.amount > bus.balance) bus.error <= 1'b1;
                        else bus.balance <= bus.balance - bus.amount;
                    end
                    2'b10:begin
                        bus.balance <= bus.balance;
                    end
                    2'b11:begin
                        bus.error <= 1'b1;
                    end
                endcase
            end
        end
    end
endmodule

//================================================================================

class account_item extends uvm_sequence_item;
    `uvm_object_utils(account_item)

    function new(string name = "ITEM");
        super.new(name);
    endfunction

    rand bit reset;
    rand bit valid;
    rand bit [1:0]op;
    rand bit [7:0] amount;
endclass

class account_sequence extends uvm_sequence #(account_item);
    `uvm_object_utils(account_sequence)
    account_item i1;
    account_item i2;
    account_item i3;
    account_item i4;
    account_item i5;
    account_item i6;
    account_item i7;
    account_item i8;
    account_item i9;
    account_item i10;
    account_item i11;
    account_item i12;
    account_item i13;
    account_item i14;
    account_item i15;
    account_item i16;
    account_item i17;
    account_item i18;
    account_item i19;
    account_item i20;
    account_item i21;

    function new(string name = "SEQUENCE");
        super.new(name);
    endfunction

    task body();
        i1 = account_item::type_id::create("item1");
        i2 = account_item::type_id::create("item2");
        i3 = account_item::type_id::create("item3");
        i4 = account_item::type_id::create("item4");
        i5 = account_item::type_id::create("item5");
        i6 = account_item::type_id::create("item6");
        i7 = account_item::type_id::create("item7");
        i8 = account_item::type_id::create("item8");
        i9 = account_item::type_id::create("item9");
        i10 = account_item::type_id::create("item10");
        i11 = account_item::type_id::create("item11");
        i12 = account_item::type_id::create("item12");
        i13 = account_item::type_id::create("item13");
        i14 = account_item::type_id::create("item14");
        i15 = account_item::type_id::create("item15");
        i16 = account_item::type_id::create("item16");
        i17 = account_item::type_id::create("item17");
        i18 = account_item::type_id::create("item18");
        i19 = account_item::type_id::create("item19");
        i20 = account_item::type_id::create("item20");
        i21 = account_item::type_id::create("item21");

        start_item(i1);     //reset
        i1.reset = 1'b1;
        i1.valid = 1'b0;
        i1.op = 2'b0;
        i1.amount = 8'd0;
        finish_item(i1);

        start_item(i2);      //50 입금
        i2.reset = 0;
        i2.valid = 1;
        i2.op = 2'b00;
        i2.amount = 8'd50;
        finish_item(i2);

        start_item(i3);      // 205입금 통장내 255
        i3.reset = 0;
        i3.valid = 1;
        i3.op = 2'b00;
        i3.amount = 8'd205;
        finish_item(i3);

        start_item(i4);      // 통장 금액 초과
        i4.reset = 0;
        i4.valid = 1;
        i4.op = 2'b00;
        i4.amount = 8'd01;
        finish_item(i4);

        start_item(i5);      //valid 0일떄 입금 200
        i5.reset = 0;
        i5.valid = 0;
        i5.op = 2'b00;
        i5.amount = 8'd200;
        finish_item(i5);

        start_item(i6);      //출금 100
        i6.reset = 0;
        i6.valid = 1;
        i6.op = 2'b01;
        i6.amount = 8'd100;
        finish_item(i6);

        start_item(i7);      //출금 150
        i7.reset = 0;
        i7.valid = 1;
        i7.op = 2'b01;
        i7.amount = 8'd150;
        finish_item(i7);

        start_item(i8);      //출금 10
        i8.reset = 0;
        i8.valid = 1;
        i8.op = 2'b01;
        i8.amount = 8'd10;
        finish_item(i8);

        start_item(i9);      //valid 0일때 출금 50
        i9.reset = 0;
        i9.valid = 0;
        i9.op = 2'b01;
        i9.amount = 8'd50;
        finish_item(i9);

        start_item(i10);      // 잔액확인
        i10.reset = 0;
        i10.valid = 1;
        i10.op = 2'b10;
        i10.amount = 8'd40;
        finish_item(i10);

        start_item(i11);      //reset = 1
        i11.reset = 1;
        i11.valid = 0;
        i11.op = 2'b00;
        i11.amount = 8'd20;
        finish_item(i11);
        
        start_item(i12);      //입금 60
        i12.reset = 0;
        i12.valid = 1;
        i12.op = 2'b00;
        i12.amount = 8'd60;
        finish_item(i12);

        start_item(i13);      //불법 명령
        i13.reset = 0;
        i13.valid = 1;
        i13.op = 2'b11;
        i13.amount = 8'd90;
        finish_item(i13);

        start_item(i14);      //출금 60
        i14.reset = 0;
        i14.valid = 1;
        i14.op = 2'b01;
        i14.amount = 8'd60;
        finish_item(i14);

        start_item(i15);      //잔액 조회
        i15.reset = 0;
        i15.valid = 1;
        i15.op = 2'b10;
        i15.amount = 8'd50;
        finish_item(i15);

        start_item(i16);      //불법 명령
        i16.reset = 0;
        i16.valid = 1;
        i16.op = 2'b11;
        i16.amount = 8'd65;
        finish_item(i16);

        start_item(i17);      //0원 입금
        i17.reset = 0;
        i17.valid = 1;
        i17.op = 2'b00;
        i17.amount = 8'd0;
        finish_item(i17);

        start_item(i18);      //0원 출금
        i18.reset = 0;
        i18.valid = 1;
        i18.op = 2'b01;
        i18.amount = 8'd0;
        finish_item(i18);

        start_item(i19);      //입금 30
        i19.reset = 0;
        i19.valid = 1;
        i19.op = 2'b00;
        i19.amount = 8'd30;
        finish_item(i19);

        start_item(i20);      //잔액조회
        i20.reset = 0;
        i20.valid = 1;
        i20.op = 2'b10;
        i20.amount = 8'd220;
        finish_item(i20);

        start_item(i21);      //초기화
        i21.reset = 1;
        i21.valid = 0;
        i21.op = 2'b00;
        i21.amount = 8'd0;
        finish_item(i21);
    endtask
endclass

class account_driver extends uvm_driver#(account_item);
    `uvm_component_utils(account_driver)
    virtual account_if vir;
    account_item item;

    function new(string name = "DRIVER", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual account_if)::get(this, "", "vif", vir))begin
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
            vir.amount = item.amount;

            seq_item_port.item_done();
            @(posedge vir.clk);
            `uvm_info("DRIVER", "====================================", UVM_LOW);
            `uvm_info("DRIVER", $sformatf("reset: %b || valid : %b | op : %b || amount : %h", vir.reset, vir.valid, vir.op, vir.amount),UVM_LOW);
        end
    endtask
endclass

class account_observation extends uvm_sequence_item;
    `uvm_object_utils(account_observation)

    function new(string name = "OBSERVATION");
        super.new(name);
    endfunction
    
    logic reset;
    logic valid;
    logic [1:0]op;
    logic [7:0]amount;
    logic [7:0]balance;
    logic done;
    logic error;
endclass

class account_monitor extends uvm_monitor;
    `uvm_component_utils(account_monitor)
    account_observation obs;
    virtual account_if vir;

    uvm_analysis_port#(account_observation) ap;

    function new(string name = "MONITOR", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        ap = new("ap", this);
        if(!uvm_config_db#(virtual account_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("MONITOR", "FATAL: virtual interface error");
        end
    endfunction

    task run_phase(uvm_phase phase);
        @(posedge vir.clk);
        forever begin
            obs = account_observation::type_id::create("obs");

            @(posedge vir.clk);
            #1;
            obs.reset = vir.reset;
            obs.valid = vir.valid;
            obs.op = vir.op;
            obs.amount = vir.amount;
            obs.balance = vir.balance;
            obs.done = vir.done;
            obs.error = vir.error;

            `uvm_info("MONITOR", $sformatf("balance: %h | done: %b | error: %b", vir.balance, vir.done, vir.error),UVM_LOW);
            ap.write(obs);
        end
    endtask
endclass

class account_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(account_scoreboard)
    logic [7:0]expected_b;
    logic expected_done;
    logic expected_error;
    int PASS = 0;


    uvm_analysis_imp #(account_observation, account_scoreboard) imp;

    function new(string name = "SCOREBOARD", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        imp = new("imp", this);
    endfunction

    function void write(account_observation obs);
        if(obs.reset)begin
            expected_b = 8'd0;
            expected_done = 0;
            expected_error = 0;
        end
        else begin
            if(!obs.valid)begin
                expected_done = 0;
                expected_error = 0;
            end
            else begin
                expected_done = 1;
                case(obs.op)
                    2'b00:begin
                        if(expected_b + obs.amount <=255)begin
                            expected_b = expected_b + obs.amount;
                            expected_error = 0;
                        end
                        else begin
                            expected_error = 1;
                        end
                    end 

                    2'b01:begin
                        if(expected_b >= obs.amount)begin
                            expected_b = expected_b - obs.amount;
                            expected_error = 0;
                        end
                        else begin
                            expected_error = 1;
                        end
                    end

                    2'b10:begin
                        expected_error = 0;
                    end

                    2'b11:begin
                        expected_error = 1;
                    end
                endcase
            end
        end

        if(expected_b !== obs.balance)begin
            `uvm_info("SCOREBOARD", $sformatf("expected: result = %h , done = %b, error = %b || actual: result = %h , done = %b, error = %b", expected_b, expected_done, expected_error, obs.balance, obs.done, obs.error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("PASS :%0d", PASS),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: result incorrect!");
        end
        else if(expected_done !== obs.done)begin
            `uvm_info("SCOREBOARD", $sformatf("expected: result = %h , done = %b, error = %b || actual: result = %h , done = %b, error = %b", expected_b, expected_done, expected_error, obs.balance, obs.done, obs.error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("PASS :%0d", PASS),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: done incorrect!");
        end
        else if(expected_error !== obs.error)begin
            `uvm_info("SCOREBOARD", $sformatf("expected: result = %h , done = %b, error = %b || actual: result = %h , done = %b, error = %b", expected_b, expected_done, expected_error, obs.balance, obs.done, obs.error),UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("PASS :%0d", PASS),UVM_LOW);
            `uvm_fatal("SCOREBOARD", "FATAL: error incorrect!");
        end
        else begin
            `uvm_info("SCOREBOARD", "PASS!", UVM_LOW);
            `uvm_info("SCOREBOARD", $sformatf("expected: result = %h , done = %b, error = %b || actual: result = %h , done = %b, error = %b", expected_b, expected_done, expected_error, obs.balance, obs.done, obs.error),UVM_LOW);
            PASS++;
        end
    endfunction
endclass

class account_test extends uvm_test;
    `uvm_component_utils(account_test)
    account_driver dri;
    account_monitor mon;
    account_scoreboard scr;

    uvm_sequencer#(account_item) seqr;
    account_sequence seq;

    virtual account_if vir;
    
    function new(string name = "TEST", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        dri = account_driver::type_id::create("DRIVER", this);
        mon = account_monitor::type_id::create("MONITOR", this);
        scr = account_scoreboard::type_id::create("SCOREBOARD", this);

        seqr = uvm_sequencer#(account_item)::type_id::create("seqr", this);

        if(!uvm_config_db#(virtual account_if)::get(this, "", "vif", vir))begin
            `uvm_fatal("TEST", "FATAL: virtual interface error");
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        mon.ap.connect(scr.imp);
        dri.seq_item_port.connect(seqr.seq_item_export);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("TEST", "start", UVM_LOW);

        seq = account_sequence::type_id::create("seq");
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
    account_if bus(clk);
    account_dut u_account_dut(.bus(bus));

    initial begin
        uvm_config_db#(virtual account_if)::set(null, "uvm_test_top", "vif", bus);
        uvm_config_db#(virtual account_if)::set(null, "uvm_test_top.DRIVER", "vif", bus);
        uvm_config_db#(virtual account_if)::set(null, "uvm_test_top.MONITOR", "vif", bus);
        bus.reset = 1;
        bus.valid = 0;
        bus.op = 0;
        bus.amount = 0;

        run_test("account_test");
    end
endmodule







