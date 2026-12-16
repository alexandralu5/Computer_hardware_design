`timescale 1ns/1ps
// Independent checks of ALU flags, R0 and every possible player position.
module units;
 reg [3:0] op;
 reg [15:0] a,b,pos;
 wire [15:0] y,ra,rb;
 wire z,n,c;
 ALU alu(op,a,b,y,z,n,c);
 reg clk=0,rst=1;
 always #5 clk=~clk;
 Register_File rf(clk,rst,1'b1,3'd0,3'd1,3'd0,16'hffff,ra,rb);
 reg [15:0] rows[0:7];
 wire [63:0] walls;
 genvar g;
 generate for(g=0;g<8;g=g+1) begin: pack
   assign walls[g*8+:8]=rows[g][7:0];
 end endgenerate
 wire [8:0] mask;
 RAY_CAST ray(pos,walls,mask);
 integer x,row,k,xx,yy;
 reg expected;
 task check;
   input [3:0] fn;
   input [15:0] left,right,value;
   input [2:0] flags;
   begin
     op=fn; a=left; b=right; #1;
     if({y,z,n,c} !== {value,flags}) $fatal(1,"ALU op=%d",op);
   end
 endtask
 initial begin
   $readmemb("images/maze.map",rows);
   @(negedge clk); rst=0;
   @(negedge clk);
   if(ra!==0 || rb!==0) $fatal(1,"R0 or reset");
   check(0,65535,1,0,3'b101);
   check(1,0,1,65535,3'b011);
   check(2,15,12,12,0);
   check(3,8,4,12,0);
   check(4,15,12,3,0);
   check(5,0,0,65535,3'b010);
   check(15,1,15,32768,3'b010);
   check(15,32768,65535,16384,0);
   check(15,1,16,0,3'b100);
   $display("PASS reset, R0, 9 ALU checks (Z/N/C)");
   for(row=0;row<8;row=row+1) for(x=0;x<8;x=x+1) begin
     pos={8'd0,row[3:0],x[3:0]}; #1;
     for(k=0;k<9;k=k+1) begin
       xx=x+k%3-1; yy=row+k/3-1;
       if(xx<0 || xx>7 || yy<0 || yy>7) expected=1;
       else expected=rows[yy][xx];
       if(mask[k]!==expected) $fatal(1,"mask pos=%h bit=%d",pos,k);
     end
   end
   $display("PASS 64 positions, 576 RAY_CAST bits");
   $finish;
 end
endmodule
