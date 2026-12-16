`timescale 1ns/1ps
module RAY_CAST(input [15:0] pos,input [63:0] walls,output reg [8:0] mask);
 integer x,y,i,j; // Комбинационная маска 3 × 3. Бит 4 соответствует игроку.
 always @* begin
   x={28'd0,pos[3:0]}; // Столбец X — младшая тетрада.
   y={28'd0,pos[7:4]}; // Строка Y — следующая тетрада.
   mask=9'h1ff; // За пределами карты остаются единицы (стены).
   for(j=0;j<3;j=j+1)
     for(i=0;i<3;i=i+1)
       if(x+i>=1 && x+i<=8 && y+j>=1 && y+j<=8)
         mask[3*j+i]=walls[8*(y+j-1)+x+i-1]; // Биты идут по строкам слева направо.
 end
endmodule
// Раздельные ROM и RAM. Параметр WORDS задаёт число загружаемых команд.
module Memory_Top #(parameter ROM="images/maze.hex",DATA="images/maze.ram",
                    MAP="images/maze.map",WORDS=61,BINARY=0)
 (input clk,rst,input [11:0] pc,output [15:0] instruction,
  input store,input [15:0] addr,wd,output reg [15:0] read_data,
  input [5:0] keys,input [1:0] dip,output reg [15:0] led,
  output reg [63:0] video,output [63:0] walls);
 reg [15:0] rom[0:4095],init_ram[0:255],ram[0:255],map[0:7];
 initial begin // Формат ROM зависит от выбранной прошивки.
   if(BINARY) $readmemb(ROM,rom,0,WORDS-1); // Ручной образ.
   else $readmemh(ROM,rom,0,WORDS-1); // Выход ассемблера в HEX.
   $readmemb(DATA,init_ram);
   $readmemb(MAP,map);
 end
 assign instruction=rom[pc]; // PC адресует команды независимо от addr.
 genvar k;
 generate for(k=0;k<8;k=k+1) begin: pack_rows
   assign walls[k*8+:8]=map[k][7:0]; // Восемь пикселей одной строки карты.
 end endgenerate
// До первой записи после сброса LOAD возвращает слово из начального образа.
 reg [255:0] valid; // Один признак записи на адрес RAM.
 reg [15:0] ram_q;
 always @(posedge clk) begin
   ram_q<=ram[addr[7:0]]; // Адрес подготовлен ядром при выборке.
   if(store && !rst && addr[15:8]==0) ram[addr[7:0]]<=wd;
   if(rst) begin
     led<=0;
     video<=0;
     valid<=0; // Сбрасываем признаки, сохраняя блочную реализацию RAM.
   end else if(store) begin // Запись разрешена в RAM, LED и VIDEO.
     if(addr[15:8]==0) valid[addr[7:0]]<=1;
     else if(addr==16'hff02) led<=wd;
     else if(addr[15:3]==13'h1fe2) video[addr[2:0]*8+:8]<=wd[7:0];
   end
 end
 always @* begin
   read_data=0; // Незанятые адреса читаются как ноль.
   if(addr[15:8]==0) read_data=valid[addr[7:0]] ? ram_q : init_ram[addr[7:0]];
   else case(addr)
     16'hff00: read_data={10'd0,keys}; // WASD и две кнопки.
     16'hff01: read_data={14'd0,dip}; // Выбор логической операции.
     16'hff02: read_data=led;
     default: begin // Младшие три бита адреса выбирают строку.
       if(addr[15:3]==13'h1fe2) read_data={8'd0,video[addr[2:0]*8+:8]}; // VIDEO: FF10–FF17.
       if(addr[15:3]==13'h1fe4) read_data={8'd0,walls[addr[2:0]*8+:8]}; // MAZE: FF20–FF27.
     end
   endcase
 end
endmodule
// Верхний уровень. Стенд переопределяет прошивку лабиринта для других программ.
module soc_top #(parameter ROM="images/maze.hex",DATA="images/maze.ram",
                 MAP="images/maze.map",WORDS=61,BINARY=0)
 (input clk,rst,input [5:0] keys,input [1:0] dip,
  output [15:0] led,output [63:0] video);
 wire [11:0] pc;
 wire [15:0] instruction,addr,wd,pos,read_data;
 wire [63:0] walls; // Все восемь строк доступны одновременно.
 wire [8:0] mask; // Девять бит дополняются нулями при записи в регистр.
 wire store;
 CPU_Core cpu(clk,rst,instruction,read_data,mask,pc,addr,wd,pos,store);
 Memory_Top #(ROM,DATA,MAP,WORDS,BINARY) mem(clk,rst,pc,instruction,
             store,addr,wd,read_data,keys,dip,led,video,walls);
 RAY_CAST ray(pos,walls,mask);
endmodule
