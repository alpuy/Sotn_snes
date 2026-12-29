module sa1_iram(input clock,input wren_a,input [10:0] address_a,input [7:0] data_a,output reg [7:0] q_a,input wren_b,input [10:0] address_b,input [7:0] data_b,output reg [7:0] q_b);
reg [7:0] m[0:2047];
always @(posedge clock) begin if(wren_a) m[address_a]<=data_a; q_a<=wren_a?data_a:m[address_a]; end
always @(posedge clock) begin if(wren_b) m[address_b]<=data_b; q_b<=wren_b?data_b:m[address_b]; end
endmodule
module sa1_mult(input clock,input signed [15:0] dataa,input signed [15:0] datab,output reg signed [31:0] result);
always @(posedge clock) result<=dataa*datab;
endmodule
module dec_table(input clock,input [7:0] address,output reg [31:0] q);
reg [31:0] m[0:255]; initial $readmemh("dec.hex",m);
always @(posedge clock) q<=m[address];
endmodule
