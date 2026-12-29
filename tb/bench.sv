`timescale 1ns/1ps
module top;
    bit clk, reset, ena, wea, enb, web;
    logic [3:0] aa, ab;
    logic [7:0] da, db;
    wire [7:0] qa, qb;
    dual_port_ram dut(.*);
    always #5 clk = ~clk;

    bit [7:0] model [16];
    bit initialized [16];
    bit valid_a, valid_b;
    bit [7:0] exp_a, exp_b;
    bit seen [3][3][2];
    int checks, collisions, cross_hits;
    bit inject;

    // Command 0 holds, 1 reads, 2 writes. Capture old values first.
    task automatic step(input int ca, cb, x, y, input byte unsigned a, b, input bit rst);
        @(negedge clk);
        reset = rst;
        ena = ca != 0; wea = ca == 2; aa = x[3:0]; da = a;
        enb = cb != 0; web = cb == 2; ab = y[3:0]; db = b;
        @(posedge clk);
        if (rst) begin
            exp_a = 0; exp_b = 0; valid_a = 1; valid_b = 1;
        end else begin
            seen[ca][cb][x==y] = 1;
            if (ca != 0) begin exp_a = model[x]; valid_a = initialized[x]; end
            if (cb != 0) begin exp_b = model[y]; valid_b = initialized[y]; end
            // Sequential model naturally gives the second writer priority.
            if (ca == 2) begin model[x] = a; initialized[x] = 1; end
            if (cb == 2) begin model[y] = b; initialized[y] = 1; end
            if (ca == 2 && cb == 2 && x == y) collisions++;
        end
        #1;
        if (valid_a) begin
            assert ((qa ^ ((inject && collisions==1 && ca==1) ? 8'h01 : 8'h00)) === exp_a)
                else $fatal(1,"RAM A mismatch at %0t addr=%h expected=%h raw=%h",$time,aa,exp_a,qa);
            checks++;
        end
        if (valid_b) begin
            assert (qb === exp_b) else $fatal(1,"RAM B mismatch at %0t addr=%h expected=%h raw=%h",$time,ab,exp_b,qb);
            checks++;
        end
    endtask

    initial begin
        inject = $test$plusargs("FAULT");
        if (!inject) begin $dumpfile("build/trace.vcd"); $dumpvars(0,top); end
        step(0,0,0,0,0,0,1);
        step(2,2,3,4,8'h12,8'h34,0);
        step(2,2,3,3,8'hA5,8'h5A,0);
        step(1,1,3,3,0,0,0);
        step(2,2,3,3,0,0,1);
        step(1,1,3,4,0,0,0);
        for (int i=0;i<16;i++) step(2,0,i,0,8'(i*17),0,0);
        // Read both addresses after every command pair to expose lost writes.
        for (int x=0;x<16;x++) for (int y=0;y<16;y++)
            for (int a=0;a<3;a++) for (int b=0;b<3;b++) begin
                step(a,b,x,y,8'(17*x+5*y+b),8'(251-x-11*y-a),0);
                step(1,1,x,y,0,0,0);
            end
        foreach (seen[i,j,k]) if (seen[i][j][k]) cross_hits++;
        if (cross_hits!=18 || collisions!=17) $fatal(1,"RAM coverage incomplete");
        $display("PASS RAM | 2304 command/address cases | %0d output checks | %0d write collisions | %0d/18 bins",checks,collisions,cross_hits);
        $finish;
    end
endmodule
