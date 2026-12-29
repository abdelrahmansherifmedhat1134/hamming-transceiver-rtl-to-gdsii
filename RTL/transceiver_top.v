module transceiver_top 
    #(parameter [10:0] HEADER = 11'h7EB , parameter integer HEADER_ERROR_LIMIT = 2) 
    (
    input         clk,
    input         rst_n,
    input         tx_start,
    input  [10:0] tx_data,
    output        tx_busy,
    output [14:0] tx_link_out,
    input  [14:0] rx_link_in,
    output [10:0] rx_data,
    output        rx_valid,
    output        rx_error
);
    tx #(.HEADER(HEADER)) 
        u_tx (.clk(clk), .rst_n(rst_n), .tx_start(tx_start),.tx_data(tx_data), .tx_busy(tx_busy),.tx_link_out(tx_link_out));

    rx #(.HEADER(HEADER),.HEADER_ERROR_LIMIT(HEADER_ERROR_LIMIT)) 
        u_rx (.clk(clk), .rst_n(rst_n), .Rx_link_in(rx_link_in),.Rx_data(rx_data), .Rx_valid(rx_valid),.Rx_error(rx_error));
endmodule