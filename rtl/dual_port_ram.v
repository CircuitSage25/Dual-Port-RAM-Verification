`timescale 1ns/1ps
// Shared rising edge. Outputs hold on idle. Reset leaves stored bytes intact.
module dual_port_ram (
    input wire clk, reset,
    input wire ena, wea, enb, web,
    input wire [3:0] aa, ab,
    input wire [7:0] da, db,
    output reg [7:0] qa, qb
);
    reg [7:0] mem [0:15];
    wire clash = ena && wea && enb && web && (aa == ab);
    always @(posedge clk) begin
        if (reset) begin
            qa <= 0;
            qb <= 0;
        end else begin
            // Nonblocking reads observe the contents before either write.
            if (ena) qa <= mem[aa];
            if (enb) qb <= mem[ab];
            if (ena && wea && !clash) mem[aa] <= da;
            if (enb && web) mem[ab] <= db;
        end
    end
endmodule
