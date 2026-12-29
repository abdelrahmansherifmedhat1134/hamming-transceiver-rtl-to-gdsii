module tx 
    #(parameter [10:0] HEADER = 11'h7EB) 
 (
    input             clk,
    input             rst_n,
    input             tx_start,
    input      [10:0] tx_data,
    output reg        tx_busy,
    output reg [14:0] tx_link_out
 );
    localparam integer DATA_W = 11;
    localparam integer PARITY_W = 4;

    // FSM states
    localparam [1:0]  TX_IDLE = 2'b00 , TX_HDR = 2'b01 ,TX_PAYLOAD = 2'b10;

    // Current/next state and stored packet payload
    reg [1:0]  cs, ns;
    reg [DATA_W-1:0] data_reg;

    // Systematic encoder: retain the original data and append parity bits.
    function [DATA_W+PARITY_W-1:0] codeword;
        input [DATA_W-1:0] data;
        reg [PARITY_W-1:0] parity;
        begin
            parity[0] = data[0] ^ data[1] ^ data[2] ^ data[3] ^ data[5] ^ data[7] ^ data[8];
            parity[1] = data[1] ^ data[2] ^ data[3] ^ data[4] ^ data[6] ^ data[8] ^ data[9];
            parity[2] = data[2] ^ data[3] ^ data[4] ^ data[5] ^ data[7] ^ data[9] ^ data[10];
            parity[3] = data[0] ^ data[1] ^ data[2] ^ data[4] ^ data[6] ^ data[7] ^ data[10];
            codeword = {data, parity};
        end
    endfunction

    // Compute the fixed header codeword at elaboration, not at runtime.
    localparam [DATA_W+PARITY_W-1:0] HDR_CW = codeword(HEADER);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cs <= TX_IDLE;
        else
            cs <= ns;
    end

    // Payload register: capture at packet start, including back-to-back packets
    always @(posedge clk) begin
        if (rst_n && tx_start && (cs == TX_IDLE || cs == TX_PAYLOAD))
            data_reg <= tx_data;
    end

    // Next-state logic
    always @(*) begin
        ns = TX_IDLE;
        case (cs)
            TX_IDLE:    ns = tx_start ? TX_HDR : TX_IDLE;
            TX_HDR:     ns = TX_PAYLOAD;
            TX_PAYLOAD: ns = tx_start ? TX_HDR : TX_IDLE;
            default:    ns = TX_IDLE;
        endcase
    end

    // Registered outputs: decode the next state to launch the word on the same edge that enters the corresponding transmission state.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_link_out <= {(DATA_W+PARITY_W){1'b0}};
            tx_busy     <= 1'b0;
        end
        else begin
            case (ns)
                TX_HDR: begin
                    tx_link_out <= HDR_CW;
                    tx_busy     <= 1'b1;
                end
                TX_PAYLOAD: begin
                    tx_link_out <= codeword(data_reg);
                    tx_busy     <= 1'b1;
                end
                default: begin
                    tx_link_out <= {(DATA_W+PARITY_W){1'b0}};
                    tx_busy     <= 1'b0;
                end
            endcase
        end
    end

endmodule