`timescale 1ns/1ps

// RX-only check against MATLAB.
// Reads golden_vectors.txt, feeds the received words (rx_hdr_in, rx_pay_in)
// straight into the RX, and checks the syndromes and the final result
// (rx_data, rx_error) against MATLAB.

module rx_golden_tb;

    reg         clk, rst_n;
    reg  [14:0] rx_link_in;
    wire [10:0] rx_data;
    wire        rx_valid, rx_error;

    rx dut (
        .clk(clk), .rst_n(rst_n),
        .Rx_link_in(rx_link_in),
        .Rx_data(rx_data), .Rx_valid(rx_valid), .Rx_error(rx_error)
    );

    always #5 clk = ~clk;

    // ---- One line of the golden file ----
    integer    idx, exp_error;
    reg [10:0] data, exp_data;
    reg [14:0] hdr_cw, pay_cw;       // TX columns (not used here)
    reg [14:0] rx_hdr, rx_pay;       // words the RX receives
    reg [3:0]  hdr_syn, pay_syn;     // MATLAB syndromes

    // ---- What the RX actually did ----
    reg        rtl_error;
    reg [10:0] rtl_data;

    integer fd_in, fd_out, n;
    reg [8*200-1:0] line;
    integer errors = 0, packets = 0;

    // Feed one packet into the RX and compare with MATLAB
    task run_packet;
        begin
            // Header word
            rx_link_in = rx_hdr;
            #1;
            if (dut.S !== hdr_syn) begin           // internal syndrome of the RX
                errors = errors + 1;
                $display("FAIL #%0d: header syndrome %h | MATLAB %h", idx, dut.S, hdr_syn);
            end
            @(posedge clk); #1;                    // RX checked the header
            rtl_error = rx_error;

            // Payload word
            rx_link_in = rx_pay;
            #1;
            if (dut.S !== pay_syn) begin
                errors = errors + 1;
                $display("FAIL #%0d: payload syndrome %h | MATLAB %h", idx, dut.S, pay_syn);
            end
            @(posedge clk); #1;                    // RX checked the payload
            rtl_error = rtl_error | rx_error;
            rtl_data  = rx_data;

            // Compare the RX result with MATLAB
            if (rtl_error !== exp_error[0] || rtl_data !== exp_data) begin
                errors = errors + 1;
                $display("FAIL #%0d: RX data=%h error=%b | MATLAB data=%h error=%0d",
                         idx, rtl_data, rtl_error, exp_data, exp_error);
            end
            $fdisplay(fd_out, "%3d %03h %0d", idx, rtl_data, rtl_error);
            packets = packets + 1;

            // Idle word between packets
            rx_link_in = 15'h0000;
            @(posedge clk); #1;
        end
    endtask

    initial begin
        clk = 0; rst_n = 0; rx_link_in = 0;
        #12 rst_n = 1;
        @(posedge clk); #1;

        fd_in  = $fopen("golden_vectors.txt", "r");
        fd_out = $fopen("rx_results.txt", "w");
        if (fd_in == 0) begin
            $display("ERROR: cannot open golden_vectors.txt");
            $finish;
        end

        // Read the file line by line
        while (!$feof(fd_in)) begin
            n = $fgets(line, fd_in);               // n = 0 when nothing was read
            if (n > 0) begin
                n = $sscanf(line, "%d %h %h %h | %h %h | %h %d %h %h",
                            idx, data, hdr_cw, pay_cw, rx_hdr, rx_pay,
                            exp_data, exp_error, hdr_syn, pay_syn);
                if (n == 10)                       // comment lines are skipped
                    run_packet;
            end
        end

        $fclose(fd_in);
        $fclose(fd_out);

        $display("RX packets compared with MATLAB: %0d", packets);
        if (errors == 0) $display("RX: ALL PACKETS MATCH MATLAB");
        else             $display("RX: %0d MISMATCHES", errors);
        $finish;
    end

endmodule
