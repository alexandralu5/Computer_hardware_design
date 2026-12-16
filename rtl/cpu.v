`timescale 1ns/1ps
module ALU(input [3:0] op,input [15:0] a,b,output reg [15:0] y,
           output z,n,output reg c); // АЛУ вычисляет результат и признаки без регистра флагов.
 always @* begin
   c=0; // Для логических операций и сдвига перенос равен нулю.
   case(op)
     0,6,7,8: {c,y}={1'b0,a}+{1'b0,b}; // ADD, ADDI и расчёт адреса LOAD/STORE.
     1: {c,y}={1'b0,a}-{1'b0,b}; // Старший бит разности показывает заём.
     2: y=a&b;
     3: y=a|b;
     4: y=a^b;
     5: y=~a;
     15: y=b[15] ? (a >> (16'd0-b)) : (a << b); // Отрицательный сдвиг направлен вправо.
     default: y=0;
   endcase
 end
 assign z=(y==0); // Признак нулевого результата.
 assign n=y[15]; // Старший бит полученного слова.
endmodule
// Регистровый файл с двумя независимыми портами чтения и одной записью по фронту.
module Register_File(input clk,rst,we,input [2:0] ra,rb,rd,
                     input [15:0] wd,output [15:0] a,b);
 reg [15:0] r[0:7];
 integer i;
 always @(posedge clk)
   if(rst) for(i=0;i<8;i=i+1) r[i]<=0; // Синхронный сброс имеет приоритет.
   else if(we && rd!=0) r[rd]<=wd; // Записи в R0 запрещены.
 assign a=r[ra];
 assign b=r[rb];
endmodule
// PC адресует слова ROM. В такте выборки en = 0, поэтому адрес не меняется.
module Program_Counter(input clk,rst,en,input [11:0] target,output reg [11:0] pc);
 always @(posedge clk)
   if(rst) pc<=0;
   else if(en) pc<=target;
endmodule
// Управляющий автомат чередует выборку и исполнение каждой инструкции.
module Control_Unit(input clk,rst,input [3:0] op,output reg execute,
                    output write_reg,write_mem,compare);
// Запись разрешена только в такте исполнения (execute = 1).
 always @(posedge clk)
   if(rst) execute<=0;
   else execute<=~execute;
 assign compare=(op>=9 && op<=11); // BEQ, BNE и BLT читают rd как операнд.
 assign write_reg=execute && (op<8 || op>=13);
 assign write_mem=execute && op==8; // Только STORE меняет память или порт.
endmodule
// Ядро связывает регистры и АЛУ с памятью и аппаратным блоком RAY_CAST.
module CPU_Core(input clk,rst,input [15:0] instruction,read_data,
                input [8:0] mask,output [11:0] pc,output [15:0] addr,wd,pos,
                output store);
 reg [15:0] ir;
 wire [3:0] op=ir[15:12];
 wire [2:0] rd=ir[11:9];
 wire [15:0] imm={{10{ir[5]}},ir[5:0]}; // Расширение знака imm6.
 wire execute,we,compare,z,n,c;
 wire [15:0] a,b,y; // Ветви сравнивают b = rd и a = rs1 напрямую.
 wire [15:0] result=op==7 ? read_data : op==13 ? {{7{ir[8]}},ir[8:0]} :
                    op==14 ? {7'd0,mask} : y; // LOAD, LI, RAY_CAST или выход АЛУ.
 wire take=(op==9 && b==a)||(op==10 && b!=a)||
           (op==11 && $signed(b)<$signed(a)); // BLT сравнивает со знаком.
 wire [11:0] target=op==12 ? ir[11:0] : pc+12'd1+(take ? imm[11:0] : 12'd0);
 always @(posedge clk) // JUMP задаёт адрес, смещение ветви считается от PC+1.
   if(rst) ir<=0;
   else if(!execute) ir<=instruction; // Во время исполнения IR сохраняется.
 Control_Unit cu(clk,rst,op,execute,we,store,compare);
 Program_Counter counter(clk,rst,execute,target,pc);
 Register_File rf(clk,rst,we,execute ? ir[8:6] : instruction[8:6],(compare||op==8) ? rd : ir[5:3],rd,result,a,b);
 ALU alu(op,a,(op>=6 && op<=8) ? imm : b,y,z,n,c); // ADDI, LOAD и STORE используют imm6.
 wire [15:0] early_addr=a+{{10{instruction[5]}},instruction[5:0]};
// Начинаем синхронное чтение RAM при выборке, чтобы LOAD уложился в два такта.
 assign addr=execute ? y : early_addr;
 assign wd=b; // Данные STORE берутся из rd.
 assign pos=a; // Координаты для RAY_CAST приходят из rs1.
endmodule
