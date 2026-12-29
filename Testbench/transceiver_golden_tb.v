`timescale 1ns/1ps

// Reads golden_vectors.txt (made by generate_golden_vectors.m), sends every
// packet through the RTL with the same channel errors MATLAB used, and checks
// that the RTL gives the same answer as the MATLAB golden model.

module transceiver_golden_tb;

    reg         clk, rst_n, tx_start;
    reg  [10:0] tx_data;
    reg  [14:0] err_mask;
    wire        tx_busy, rx_valid, rx_error;
    wire [14:0] tx_link_out, rx_link_in;
    wire [10:0] rx_data;

    // Link between TX and RX: XOR with err_mask to inject errors
    assign rx_link_in = tx_link_out ^ err_mask;

    transceiver_top dut (
        .clk(clk), .rst_n(rst_n),
        .tx_start(tx_start), .tx_data(tx_data),
        .tx_busy(tx_busy), .tx_link_out(tx_link_out),
        .rx_link_in(rx_link_in),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_error(rx_error)
    );

    always #5 clk = ~clk;

    // ---- One line of the golden file ----
    integer    idx, exp_error;
    reg [10:0] data, exp_data;
    reg [14:0] hdr_cw, pay_cw;       // what MATLAB says the TX sends
    reg [14:0] rx_hdr, rx_pay;       // what MATLAB says the RX receives (after errors)
    reg [3:0]  hdr_syn, pay_syn;

    // ---- What the RTL actually did ----
    reg        rtl_error;
    reg [10:0] rtl_data;

    integer fd_in, fd_out, n;
    reg [8*200-1:0] line;
    integer errors = 0, packets = 0;

    // Send one packet from the file and compare with MATLAB
    task run_packet;
        begin
            // Start the packet
            tx_start = 1; tx_data = data;
            @(posedge clk); #1;                    // header is on the link
            tx_start = 0;
            if (tx_link_out !== hdr_cw) begin
                errors = errors + 1;
                $display("FAIL #%0d: TX header %h, MATLAB %h", idx, tx_link_out, hdr_cw);
            end
            err_mask = rx_hdr ^ hdr_cw;            // same header errors as MATLAB

            @(posedge clk); #1;                    // RX checked the header
            rtl_error = rx_error;
            if (tx_link_out !== pay_cw) begin
                errors = errors + 1;
                $display("FAIL #%0d: TX payload %h, MATLAB %h", idx, tx_link_out, pay_cw);
            end
            err_mask = rx_pay ^ pay_cw;            // same payload errors as MATLAB

            @(posedge clk); #1;                    // RX checked the payload
            rtl_error = rtl_error | rx_error;
            rtl_data  = rx_data;
            err_mask  = 0;

            // Compare the RTL result with the MATLAB result
            if (rtl_error !== exp_error[0] || rtl_data !== exp_data) begin
                errors = errors + 1;
                $display("FAIL #%0d: RTL data=%h error=%b | MATLAB data=%h error=%0d",
                         idx, rtl_data, rtl_error, exp_data, exp_error);
            end
            $fdisplay(fd_out, "%3d %03h %0d", idx, rtl_data, rtl_error);
            packets = packets + 1;

            @(posedge clk); #1;                    // link back to idle
        end
    endtask

    initial begin
        clk = 0; rst_n = 0; tx_start = 0; tx_data = 0; err_mask = 0;
        #12 rst_n = 1;
        @(posedge clk); #1;

        fd_in  = $fopen("golden_vectors.txt", "r");
        fd_out = $fopen("rtl_results.txt", "w");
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

        $display("Packets compared with MATLAB: %0d", packets);
        if (errors == 0) $display("ALL PACKETS MATCH MATLAB");
        else             $display("%0d MISMATCHES", errors);
        $finish;
    end

endmodule