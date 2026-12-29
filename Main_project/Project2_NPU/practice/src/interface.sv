interface MAC_if(input logic clk);
    logic reset;
    logic signed[7:0]a,b;
    logic in_valid;
    logic in_last;
    logic signed[31:0]acc;
    logic done;

    modport MAC(
        input reset, a, b, in_valid, in_last,clk,
        output acc, done
    );

    assert property(
        @(posedge clk) disable iff(reset)
        in_valid && in_last |=> done
    )
    else $error("DONE ERROR");
endinterface