module MAC(
    MAC_if.MAC bus
);

    always_ff @(posedge bus.clk)begin
        if(bus.reset)begin
            bus.acc <= 0;
            bus.done <= 1'b0;
        end 
        else begin
            if(!bus.in_valid)begin
                bus.done <= 1'b0;
            end
            else begin
                bus.acc <= bus.acc + bus.a * bus.b;
                if(bus.in_last)begin
                    bus.done <= 1'b1;
                end
                else begin
                    bus.done <= 1'b0;
                end
            end
        end        
    end
endmodule