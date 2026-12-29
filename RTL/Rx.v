module rx #(parameter [10:0] HEADER = 11'h7EB , parameter integer HEADER_ERROR_LIMIT = 2) 
(
    input wire clk, rst_n,
    input wire [14:0] Rx_link_in,
    output reg [10:0] Rx_data,
    output reg Rx_valid, Rx_error
);
    localparam integer DATA_W = 11;
    localparam integer PARITY_W = 4;
    localparam integer LINK_W = DATA_W + PARITY_W;
    
    // IDLE waits for a header; RX checks the payload; DISCARD skips one word.
    localparam [1:0] IDLE = 2'b00, RX = 2'b01, DISCARD = 2'b10;
    
    reg [1:0] NS, CS;
    reg [DATA_W-1:0] next_data;
    reg next_valid, next_error;
    
    // Split the systematic codeword into data (MSBs) and parity (LSBs).
    wire [DATA_W-1:0] DATA = Rx_link_in[LINK_W-1:PARITY_W];
    wire [PARITY_W-1:0] PARITY = Rx_link_in[PARITY_W-1:0];
    wire [PARITY_W-1:0] calc_parity, S;
    wire HDR_ok;

    // Recompute parity using the same Hamming equations as the transmitter.
    function [PARITY_W-1:0] parity_of;
        input [DATA_W-1:0] data;
        begin
            parity_of[0] = data[0] ^ data[1] ^ data[2] ^ data[3] ^ data[5] ^ data[7] ^ data[8];
            parity_of[1] = data[1] ^ data[2] ^ data[3] ^ data[4] ^ data[6] ^ data[8] ^ data[9];
            parity_of[2] = data[2] ^ data[3] ^ data[4] ^ data[5] ^ data[7] ^ data[9] ^ data[10];
            parity_of[3] = data[0] ^ data[1] ^ data[2] ^ data[4] ^ data[6] ^ data[7] ^ data[10];
        end
    endfunction
    
    // Generate the expected header at elaboration; no runtime encoding needed.
    localparam [LINK_W-1:0] HDR_CW = {HEADER, parity_of(HEADER)};
    assign calc_parity = parity_of(DATA);
    // A zero syndrome means no error was detected (not proof of no errors).
    assign S = calc_parity ^ PARITY;
    // Exact header match avoids using the payload syndrome for header acceptance.
    assign HDR_ok = (Rx_link_in == HDR_CW);
    // For the project header, each five-bit group has at least three ones.
    // Up to two flips can spoil at most two groups, or set at most two idle bits.
    wire possible_header = (Rx_link_in[14:10] == HDR_CW[14:10]) || (Rx_link_in[9:5] == HDR_CW[9:5]) || (Rx_link_in[4:0] == HDR_CW[4:0]);

    // Register state and outputs at the rising edge, with asynchronous reset.
    // Outputs describe the word sampled at that edge and hold between edges.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            CS       <= IDLE;
            Rx_data  <= {DATA_W{1'b0}};
            Rx_valid <= 1'b0;
            Rx_error <= 1'b0;
        end else begin
            CS       <= NS;
            Rx_data  <= next_data;
            Rx_valid <= next_valid;
            Rx_error <= next_error;
        end
    end

    // Combinational FSM and next-output logic. Defaults prevent latches
    // and clear data/status when there is no accepted word or detected error.
    always @(*) begin
        NS         = IDLE;
        next_data  = {DATA_W{1'b0}};
        next_valid = 1'b0;
        next_error = 1'b0;

        case (CS)
            // Ignore idle zeros; accept exact headers or report nonzero invalid words.
            IDLE: begin
                if (Rx_link_in != {LINK_W{1'b0}}) begin
                    if (HDR_ok) begin
                        next_valid = 1'b1;
                        NS = RX;
                    end else begin
                        next_error = 1'b1;
                        // Skip a damaged header's payload; keep listening after idle noise.
                        NS = possible_header ? DISCARD : IDLE;
                    end
                end
            end
            // Check the payload even if its data equals the header.
            // A clean payload is delivered; a nonzero syndrome flags an error.
            RX: begin
                if (S == {PARITY_W{1'b0}}) begin
                    next_valid = 1'b1;
                    next_data = DATA;
                end else begin
                    next_error = 1'b1;
                end
            end
            // Skip the payload after an invalid header to avoid false framing.
            DISCARD: NS = IDLE;
            default: NS = IDLE;
        endcase
    end
endmodule