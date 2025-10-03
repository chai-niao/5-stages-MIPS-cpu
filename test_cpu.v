`timescale 100fs/100fs
module cpu_tb();
    reg  CLK;
    CPU pppc (.CLK(CLK) );
    initial begin
        CLK <= 1'b0;
    end
    always begin
        #12 CLK = ~CLK;
    end
    always #4000 $finish(0);
    initial 
    begin
        $dumpfile("CPU.vcd");
        $dumpvars(0, cpu_tb);
    end
endmodule