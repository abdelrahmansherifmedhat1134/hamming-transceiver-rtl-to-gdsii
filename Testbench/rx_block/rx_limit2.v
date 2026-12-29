// RX with header-distance classification (limit = 2 bit errors)
// A bad word in IDLE is treated as a corrupted HEADER if it is within
// 2 bit flips of the clean header codeword 15'h7EBE -> skip the payload
// (DISCARD). Otherwise it is treated as idle noise -> stay in IDLE so a
// header arriving on the next cycle is still caught.

module rx (clk, rst_n, Rx_link_in, Rx_data, Rx_valid, Rx_error);
input  wire        clk, rst_n ;
input  wire [14:0] Rx_link_in;
output reg  [10:0] Rx_data;
output reg         Rx_valid, Rx_error ;

wire [3:0]  calc_parity, PARITY, S ;
wire [10:0] DATA ;
wire        HDR_ok, HDR_like ;
reg  [1:0]  NS, CS ;
reg  [3:0]  hdr_dist ;
integer     k ;

localparam [1:0]  IDLE = 2'b00, RX = 2'b01, DISCARD = 2'b10 ;
localparam [10:0] HDR    = 11'h7EB ;
localparam [14:0] HDR_CW = {11'h7EB, 4'hE} ;   // encoded header

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) CS <= IDLE ;
    else       CS <= NS ;
end

assign PARITY = Rx_link_in[3:0] ;
assign DATA   = Rx_link_in[14:4] ;
assign calc_parity[3] = DATA[0] ^ DATA[1] ^ DATA[2] ^ DATA[4] ^ DATA[6] ^ DATA[7] ^ DATA[10] ;
assign calc_parity[2] = DATA[2] ^ DATA[3] ^ DATA[4] ^ DATA[5] ^ DATA[7] ^ DATA[9] ^ DATA[10] ;
assign calc_parity[1] = DATA[1] ^ DATA[2] ^ DATA[3] ^ DATA[4] ^ DATA[6] ^ DATA[8] ^ DATA[9] ;
assign calc_parity[0] = DATA[0] ^ DATA[1] ^ DATA[2] ^ DATA[3] ^ DATA[5] ^ DATA[7] ^ DATA[8] ;
assign S = calc_parity ^ PARITY ;

assign HDR_ok = (DATA == HDR) && (S == 4'h0) ;

// Hamming distance between the received word and the clean header codeword
always @(*) begin
    hdr_dist = 4'd0 ;
    for (k = 0; k < 15; k = k + 1) hdr_dist = hdr_dist + (Rx_link_in[k] ^ HDR_CW[k]) ;
end
assign HDR_like = (hdr_dist <= 4'd2) ;          // header with 1 or 2 flipped bits

always @(*) begin
    Rx_error = 0 ; Rx_valid = 0 ; Rx_data = 0 ; NS = IDLE ;
    case (CS)
    IDLE : begin
        if (Rx_link_in != 15'h0000) begin
            if (HDR_ok) begin
                Rx_valid = 1'b1 ; NS = RX ;
            end else begin
                Rx_error = 1'b1 ;
                NS = HDR_like ? DISCARD : IDLE ;  // skip payload only after a corrupted header
            end
        end
    end
    RX : begin
        if (S == 4'h0) begin Rx_valid = 1'b1 ; Rx_data = DATA ; end
        else                 Rx_error = 1'b1 ;
    end
    DISCARD : ;                                    // ignore payload of a corrupted frame
    default : NS = IDLE ;
    endcase
end
endmodule
