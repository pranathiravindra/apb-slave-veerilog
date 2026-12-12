`timescale 1ns/1ps

// Self-checking testbench for apb_slave
// Tests: reset values, write/read all registers, overwrite,
//        random read/write with scoreboard, invalid address (PSLVERR), reset in the middle

module apb_tb;

    reg         PCLK    = 0;
    reg         PRESETn = 0;
    reg         PSEL    = 0;
    reg         PENABLE = 0;
    reg         PWRITE  = 0;
    reg  [7:0]  PADDR   = 0;
    reg  [31:0] PWDATA  = 0;
    wire [31:0] PRDATA;
    wire        PREADY;
    wire        PSLVERR;

    apb_slave dut (
        .PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL), .PENABLE(PENABLE),
        .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA),
        .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR)
    );

    // 100 MHz clock
    always #5 PCLK = ~PCLK;

    // Scoreboard (reference model)
    reg [31:0] exp_mem [0:15];
    integer pass_cnt = 0;
    integer fail_cnt = 0;
    integer i;
    reg [31:0] rdata;
    reg        err;

    // ---------------- APB write: setup phase + access phase ----------------
    task apb_write(input [7:0] addr, input [31:0] data, output e);
    begin
        @(posedge PCLK); #1;
        PSEL = 1; PWRITE = 1; PADDR = addr; PWDATA = data; PENABLE = 0;  // setup
        @(posedge PCLK); #1;
        PENABLE = 1;                                                      // access
        @(posedge PCLK);
        while (!PREADY) @(posedge PCLK);
        e = PSLVERR;
        #1;
        PSEL = 0; PENABLE = 0; PWRITE = 0;
    end
    endtask

    // ---------------- APB read ----------------
    task apb_read(input [7:0] addr, output [31:0] data, output e);
    begin
        @(posedge PCLK); #1;
        PSEL = 1; PWRITE = 0; PADDR = addr; PENABLE = 0;                  // setup
        @(posedge PCLK); #1;
        PENABLE = 1;                                                      // access
        @(posedge PCLK);
        while (!PREADY) @(posedge PCLK);
        data = PRDATA;
        e = PSLVERR;
        #1;
        PSEL = 0; PENABLE = 0;
    end
    endtask

    // ---------------- Checker ----------------
    task check(input [31:0] got, input [31:0] expected, input [255:0] name);
    begin
        if (got === expected) begin
            pass_cnt = pass_cnt + 1;
        end else begin
            fail_cnt = fail_cnt + 1;
            $display("[FAIL] %0s : got=%h expected=%h time=%0t", name, got, expected, $time);
        end
    end
    endtask

    // ---------------- Assertions (APB protocol rules) ----------------
    // If these cause errors in your ModelSim edition, comment them out.
    // Rule 1: PENABLE can only be high when PSEL is high
    assert property (@(posedge PCLK) disable iff (!PRESETn) PENABLE |-> PSEL)
        else $error("PENABLE high without PSEL");
    // Rule 2: after the setup phase, the next cycle must be the access phase
    assert property (@(posedge PCLK) disable iff (!PRESETn) (PSEL && !PENABLE) |=> (PSEL && PENABLE))
        else $error("Access phase did not follow setup phase");

    // ---------------- Main test ----------------
    initial begin
        for (i = 0; i < 16; i = i + 1) exp_mem[i] = 32'h0;

        // Reset
        PRESETn = 0;
        repeat (3) @(posedge PCLK);
        #1 PRESETn = 1;

        // Test 1: reset values must be zero
        $display("Test 1: reset values");
        for (i = 0; i < 16; i = i + 1) begin
            apb_read(i*4, rdata, err);
            check(rdata, 32'h0, "reset value");
            check(err, 1'b0, "reset read err");
        end

        // Test 2: write all registers then read back
        $display("Test 2: write/read all registers");
        for (i = 0; i < 16; i = i + 1) begin
            exp_mem[i] = 32'hA5A50000 + i;
            apb_write(i*4, exp_mem[i], err);
            check(err, 1'b0, "write err");
        end
        for (i = 0; i < 16; i = i + 1) begin
            apb_read(i*4, rdata, err);
            check(rdata, exp_mem[i], "readback");
            check(err, 1'b0, "read err");
        end

        // Test 3: overwrite the same register
        $display("Test 3: overwrite");
        apb_write(8'h0C, 32'h1111_1111, err);
        apb_write(8'h0C, 32'h2222_2222, err);
        exp_mem[3] = 32'h2222_2222;
        apb_read(8'h0C, rdata, err);
        check(rdata, 32'h2222_2222, "overwrite");

        // Test 4: random reads and writes checked against scoreboard
        $display("Test 4: random read/write");
        repeat (200) begin
            i = $urandom_range(0, 15);
            if ($urandom_range(0, 1)) begin
                exp_mem[i] = $urandom;
                apb_write(i*4, exp_mem[i], err);
                check(err, 1'b0, "random write err");
            end else begin
                apb_read(i*4, rdata, err);
                check(rdata, exp_mem[i], "random read");
                check(err, 1'b0, "random read err");
            end
        end

        // Test 5: invalid address must give PSLVERR and must not change memory
        $display("Test 5: invalid address");
        apb_write(8'h40, 32'hDEAD_BEEF, err);
        check(err, 1'b1, "invalid write PSLVERR");
        apb_write(8'hFC, 32'hDEAD_BEEF, err);
        check(err, 1'b1, "invalid write PSLVERR 2");
        apb_read(8'h40, rdata, err);
        check(err, 1'b1, "invalid read PSLVERR");
        check(rdata, 32'h0, "invalid read data");
        apb_read(8'h00, rdata, err);
        check(rdata, exp_mem[0], "reg0 unchanged after invalid write");

        // Test 6: reset in the middle clears all registers
        $display("Test 6: reset clears registers");
        #3 PRESETn = 0;
        #20 PRESETn = 1;
        for (i = 0; i < 16; i = i + 1) begin
            apb_read(i*4, rdata, err);
            check(rdata, 32'h0, "value after reset");
        end

        // Summary
        $display("----------------------------------------");
        $display("PASS checks = %0d, FAIL checks = %0d", pass_cnt, fail_cnt);
        if (fail_cnt == 0) $display("RESULT: TEST PASSED");
        else               $display("RESULT: TEST FAILED");
        $display("----------------------------------------");
        $finish;
    end

endmodule
