`timescale 1ns/1ps

// TX-only check against MATLAB.
// Reads golden_vectors.txt, sends each tx_data through the TX, and checks
// that the header and payload codewords match MATLAB's tx_hdr_cw / tx_pay_cw.

module tx_golden_tb;

    reg         clk, rst_n, tx_start;
    reg  [10:0] tx_data;
    wire        tx_busy;
    wire [14:0] tx_link_out;

    tx dut (
        .clk(clk), .rst_n(rst_n),
        .tx_start(tx_start), .tx_data(tx_data),
        .tx_busy(tx_busy), .tx_link_out(tx_link_out)
    );

    always #5 clk = ~clk;

    // ---- One line of the golden file ----
    integer    idx, exp_error;
    reg [10:0] data, exp_data;
    reg [14:0] hdr_cw, pay_cw;       // what MATLAB says the TX sends
    reg [14:0] rx_hdr, rx_pay;       // RX columns (not used here)
    reg [3:0]  hdr_syn, pay_syn;     // RX columns (not used here)

    // ---- What the TX actually sent ----
    reg [14:0] rtl_hdr, rtl_pay;

    integer fd_in, fd_out, n;
    reg [8*200-1:0] line;
    integer errors = 0, packets = 0;

    // Send one packet and compare both words with MATLAB
    task run_packet;
        begin
            tx_start = 1; tx_data = data;
            @(posedge clk); #1;                    // header is on the link
            tx_start = 0;
            rtl_hdr = tx_link_out;
            if (tx_link_out !== hdr_cw || tx_busy !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL #%0d: header %h busy=%b | MATLAB %h", idx, tx_link_out, tx_busy, hdr_cw);
            end

            @(posedge clk); #1;                    // payload is on the link
            rtl_pay = tx_link_out;
            if (tx_link_out !== pay_cw || tx_busy !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL #%0d: payload %h busy=%b | MATLAB %h", idx, tx_link_out, tx_busy, pay_cw);
            end

            @(posedge clk); #1;                    // back to idle
            if (tx_link_out !== 15'h0000 || tx_busy !== 1'b0) begin
                errors = errors + 1;
                $display("FAIL #%0d: not idle after packet (%h busy=%b)", idx, tx_link_out, tx_busy);
            end

            $fdisplay(fd_out, "%3d %03h %04h %04h", idx, data, rtl_hdr, rtl_pay);
            packets = packets + 1;
        end
    endtask

    initial begin
        clk = 0; rst_n = 0; tx_start = 0; tx_data = 0;
        #12 rst_n = 1;
        @(posedge clk); #1;

        fd_in  = $fopen("golden_vectors.txt", "r");
        fd_out = $fopen("tx_results.txt", "w");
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

        $display("TX packets compared with MATLAB: %0d", packets);
        if (errors == 0) $display("TX: ALL PACKETS MATCH MATLAB");
        else             $display("TX: %0d MISMATCHES", errors);
        $finish;
    end

endmodule
