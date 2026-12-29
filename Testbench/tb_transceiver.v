`timescale 1ns/1ps

module tb_transceiver;

    localparam [10:0] HEADER = 11'h7EB;
    localparam real HALF_PERIOD = 0.675;

    reg clk;
    reg clk_enable;
    reg rst_n;

    reg tx_start;
    reg [10:0] tx_data;
    reg [14:0] rx_link_in;

    wire tx_busy;
    wire [14:0] tx_link_out;

    wire [10:0] rx_data;
    wire rx_valid;
    wire rx_error;

    integer checks;
    integer errors;

    reg check_enable;
    reg exp_busy;
    reg [14:0] exp_link;
    reg exp_valid;
    reg exp_error;
    reg [10:0] exp_data;

    reg [14:0] sampled_tx_link;
    reg [14:0] channel_header;
    reg [14:0] channel_payload;

    // DUT instantiation
    transceiver_top dut (
        .clk(clk),
        .rst_n(rst_n),
        .tx_start(tx_start),
        .tx_data(tx_data),
        .tx_busy(tx_busy),
        .tx_link_out(tx_link_out),
        .rx_link_in(rx_link_in),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .rx_error(rx_error)
    );


    // ========================================
    // Clock generation: 740.74 MHz
    // ========================================

    initial begin
        clk = 0;

        forever begin
            wait (clk_enable == 1'b1);

            #(HALF_PERIOD);
            clk = ~clk;
        end
    end


    // ========================================
    // Independent Hamming reference encoder
    // ========================================

    function [14:0] encode;
        input [10:0] d;
        reg [3:0] p;

        begin
            p = 4'h0;

            if (d[0])  p = p ^ 4'h9;
            if (d[1])  p = p ^ 4'hB;
            if (d[2])  p = p ^ 4'hF;
            if (d[3])  p = p ^ 4'h7;
            if (d[4])  p = p ^ 4'hE;
            if (d[5])  p = p ^ 4'h5;
            if (d[6])  p = p ^ 4'hA;
            if (d[7])  p = p ^ 4'hD;
            if (d[8])  p = p ^ 4'h3;
            if (d[9])  p = p ^ 4'h6;
            if (d[10]) p = p ^ 4'hC;

            encode = {d, p};
        end
    endfunction

    localparam [14:0] HDR_CW = encode(HEADER);


    // ========================================
    // Automatic output checker
    // ========================================

    always @(posedge clk) begin : monitor

        reg saved_enable;
        reg saved_busy;
        reg [14:0] saved_link;
        reg saved_valid;
        reg saved_error;
        reg [10:0] saved_data;

        saved_enable = check_enable;
        saved_busy   = exp_busy;
        saved_link   = exp_link;
        saved_valid  = exp_valid;
        saved_error  = exp_error;
        saved_data   = exp_data;

        // Allow registered outputs to settle
        #1.0;

        // Capture actual TX output for loopback
        sampled_tx_link = tx_link_out;

        if (saved_enable) begin

            checks = checks + 1;

            if ({tx_busy, tx_link_out,
                 rx_valid, rx_error, rx_data} !==
                {saved_busy, saved_link,
                 saved_valid, saved_error, saved_data})
            begin

                errors = errors + 1;

                $display("FAIL at %0.3f ns",
                         $realtime);

                $display(
                    "TX actual: busy=%b link=%h",
                    tx_busy, tx_link_out
                );

                $display(
                    "TX expected: busy=%b link=%h",
                    saved_busy, saved_link
                );

                $display(
                    "RX actual: valid=%b error=%b data=%h",
                    rx_valid, rx_error, rx_data
                );

                $display(
                    "RX expected: valid=%b error=%b data=%h",
                    saved_valid, saved_error, saved_data
                );

            end
            else begin
                $display("PASS at %0.3f ns",
                         $realtime);
            end
        end
    end


    // ========================================
    // Apply inputs and expected outputs
    // ========================================

    task step;

        input start_value;
        input [10:0] tx_data_value;
        input [14:0] rx_link_value;

        input expected_busy;
        input [14:0] expected_link;

        input expected_valid;
        input expected_error;
        input [10:0] expected_data;

        begin

            tx_start   = start_value;
            tx_data    = tx_data_value;
            rx_link_in = rx_link_value;

            exp_busy  = expected_busy;
            exp_link  = expected_link;
            exp_valid = expected_valid;
            exp_error = expected_error;
            exp_data  = expected_data;

            check_enable = 1;

            @(posedge clk);

            // Apply next stimulus after clock edge
            #0.2;

        end
    endtask


    // ========================================
    // RX-only stimulus
    // ========================================

    task rx_step;

        input [14:0] link_value;
        input expected_valid;
        input expected_error;
        input [10:0] expected_data;

        begin

            step(
                0, 11'h000, link_value,
                0, 15'h0000,
                expected_valid,
                expected_error,
                expected_data
            );

        end
    endtask


    // ========================================
    // Idle cycle
    // ========================================

    task idle;
        begin
            rx_step(15'h0000, 0, 0, 0);
        end
    endtask


    // ========================================
    // Main test sequence
    // ========================================

    initial begin

        $timeformat(-9, 3, " ns", 10);

        checks = 0;
        errors = 0;

        clk_enable = 0;

        rst_n      = 1;
        tx_start   = 0;
        tx_data    = 0;
        rx_link_in = 0;

        check_enable = 0;

        exp_busy  = 0;
        exp_link  = 0;
        exp_valid = 0;
        exp_error = 0;
        exp_data  = 0;

        sampled_tx_link = 0;
        channel_header  = 0;
        channel_payload = 0;


                // ====================================
        // Startup initialization
        // ====================================

        $display("Startup initialization");

        #2.0;
        rst_n = 0;

        #5.0;
        rst_n = 1;

        #5.0;
        clk_enable = 1;

        @(posedge clk);
        #0.2;

        idle;

        // ====================================
        // TEST 1: Normal TX packet
        // ====================================

        $display("TEST 1: Normal TX packet");

        step(
            1, 11'h123, 0,
            1, HDR_CW, 0, 0, 0
        );

        step(
            0, 0, 0,
            1, encode(11'h123), 0, 0, 0
        );

        idle;


        // ====================================
        // TEST 2: Back-to-back TX packets
        // ====================================

        $display("TEST 2: Back-to-back packets");

        step(
            1, 11'h155, 0,
            1, HDR_CW, 0, 0, 0
        );

        step(
            0, 0, 0,
            1, encode(11'h155), 0, 0, 0
        );

        step(
            1, 11'h321, 0,
            1, HDR_CW, 0, 0, 0
        );

        step(
            0, 0, 0,
            1, encode(11'h321), 0, 0, 0
        );

        idle;


        // ====================================
        // TEST 3: Clean RX packet
        // ====================================

        $display("TEST 3: Clean RX packet");

        rx_step(HDR_CW, 1, 0, 0);

        rx_step(
            encode(11'h123),
            1, 0, 11'h123
        );

        idle;


        // ====================================
        // TEST 4: Single-bit header error
        // ====================================

        $display("TEST 4: Single-bit header error");

        rx_step(HDR_CW ^ 15'h0001, 0, 1, 0);

        rx_step(
            encode(11'h123),
            0, 0, 0
        );

        idle;


        // ====================================
        // TEST 5: Single-bit payload error
        // ====================================

        $display("TEST 5: Single-bit payload error");

        rx_step(HDR_CW, 1, 0, 0);

        rx_step(
            encode(11'h123) ^ 15'h0010,
            0, 1, 0
        );

        idle;


        // ====================================
        // TEST 6: Double-bit header error
        // ====================================

        $display("TEST 6: Double-bit header error");

        rx_step(HDR_CW ^ 15'h0021, 0, 1, 0);

        rx_step(
            encode(11'h123),
            0, 0, 0
        );

        idle;


        // ====================================
        // TEST 7: Double-bit payload error
        // ====================================

        $display("TEST 7: Double-bit payload error");

        rx_step(HDR_CW, 1, 0, 0);

        rx_step(
            encode(11'h123) ^ 15'h0030,
            0, 1, 0
        );

        idle;


        // ====================================
        // TEST 8: Payload equals header
        // ====================================

        $display("TEST 8: Payload equals header");

        rx_step(HDR_CW, 1, 0, 0);

        rx_step(HDR_CW, 1, 0, HEADER);

        rx_step(HDR_CW, 1, 0, 0);

        rx_step(
            encode(11'h456),
            1, 0, 11'h456
        );

        idle;


        // ====================================
        // TEST 9: Idle noise and recovery
        // ====================================

        $display("TEST 9: Idle noise and recovery");

        rx_step(15'h0001, 0, 1, 0);

        rx_step(HDR_CW, 1, 0, 0);

        rx_step(
            encode(11'h456),
            1, 0, 11'h456
        );

        idle;


        // ====================================
        // TEST 10: End-to-end TX and RX
        // ====================================

        $display("TEST 10: End-to-end packet");

        // Generate actual TX header
        step(
            1, 11'h5A3, 0,
            1, HDR_CW, 0, 0, 0
        );

        // Generate actual TX payload
        step(
            0, 0, 0,
            1, encode(11'h5A3), 0, 0, 0
        );

        // Header captured by monitor
        channel_header = sampled_tx_link;

        // Deliver actual TX header to RX
        rx_step(channel_header, 1, 0, 0);

        // Payload captured by monitor
        channel_payload = sampled_tx_link;

        // Deliver actual TX payload to RX
        rx_step(channel_payload, 1, 0, 11'h5A3);

        idle;


        // ====================================
        // Simulation summary
        // ====================================

        #0.9;

        check_enable = 0;

        $display("================================");
        $display("SIMULATION SUMMARY");
        $display("Total checks : %0d", checks);
        $display("Passed       : %0d", checks-errors);
        $display("Errors       : %0d", errors);

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SIMULATION FAILED");

        $display("================================");

        $finish;

    end

endmodule
