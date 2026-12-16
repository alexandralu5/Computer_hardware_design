`timescale 1ns/1ps
module tb;
 reg clk=0,rst=1;
 reg [5:0] keys=0;
 reg [1:0] dip=0;
 always #5 clk=~clk;
 wire [15:0] led;
 wire [63:0] video;
`ifdef COMPILED
 `define MODE
 soc_top #("images/mode.hex","images/mode.ram","images/mode.map",21,0)
`elsif MODE
 soc_top #("programs/manual.bin","images/mode.ram","images/mode.map",21,1)
`elsif GATES
 soc_top #("images/gates.hex","images/gates.ram","images/gates.map",23,0)
`else
 soc_top
`endif
 dut(clk,rst,keys,dip,led,video);
 wire [15:0] answer=dut.mem.ram[0],freq=dut.mem.ram[11],best=dut.cpu.rf.r[7];
 integer i,j;
 reg expected;
 task check_mode;
   input [15:0] value,count;
   begin
     while(dut.pc!==17) @(negedge clk);
     if(answer!==value || best!==count || dut.mem.ram[dut.mem.init_ram[0]+1]!==count)
       $fatal(1,"mode failed");
     $display("PASS N=%d mode=%d count=%d",dut.mem.init_ram[0],answer,best);
   end
 endtask
 initial begin
   #1000000; $fatal(1,"timeout");
 end
 initial begin
`ifdef COMPILED
   $dumpfile("results/compiled.vcd");
`elsif MODE
   $dumpfile("results/mode.vcd");
`elsif GATES
   $dumpfile("results/gates.vcd");
`else
   $dumpfile("results/maze.vcd");
`endif
   $dumpvars(0,tb);
   repeat(3) @(negedge clk);
   rst=0;
`ifdef MODE
   check_mode(9,4);
   rst=1; dut.mem.init_ram[0]=4; dut.mem.init_ram[1]=65535;
   dut.mem.init_ram[2]=0; dut.mem.init_ram[3]=0; dut.mem.init_ram[4]=65535;
   @(negedge clk); rst=0; check_mode(65535,2);
   rst=1; dut.mem.init_ram[0]=0;
   @(negedge clk); rst=0; check_mode(0,0);
`elsif GATES
   for(i=0;i<4;i=i+1) for(j=0;j<4;j=j+1) begin
     dip=i[1:0]; keys={j[1:0],4'd0};
     case(i)
       0: expected=j[0]&j[1];
       1: expected=j[0]|j[1];
       2: expected=j[0]^j[1];
       default: expected=0;
     endcase
     repeat(85) @(negedge clk);
     if(led!=={15'd0,expected}) $fatal(1,"gate failed");
     $display("PASS DIP=%d A=%b B=%b LED=%b",dip,keys[4],keys[5],led[0]);
   end
`else
   wait(led==1); @(negedge clk);
   if(video!==64'h0101) $fatal(1,"initial video %h",video);
   keys=8; wait(led==0); repeat(120) @(negedge clk); keys=0;
   wait(led==1); @(negedge clk);
   if(answer!==1 || video!==64'h0506) $fatal(1,"step %h",video);
   $display("PASS held key D: pos=%h video=%h",answer,video);
`endif
   $finish;
 end
endmodule
