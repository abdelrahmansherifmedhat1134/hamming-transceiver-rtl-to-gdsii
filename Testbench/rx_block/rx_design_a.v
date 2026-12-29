/* TX Parity Generation Equations: 
o P(3) = D(0) ⊕ D(1) ⊕ D(2) ⊕ D(4) ⊕ D(6) ⊕ D(7) ⊕ D(10) 
o P(2) = D(2) ⊕ D(3) ⊕ D(4) ⊕ D(5) ⊕ D(7) ⊕ D(9) ⊕ D(10) 
o P(1) = D(1) ⊕ D(2) ⊕ D(3) ⊕ D(4) ⊕ D(6) ⊕ D(8) ⊕ D(9) 
o P(0) = D(0) ⊕ D(1) ⊕ D(2) ⊕ D(3) ⊕ D(5) ⊕ D(7) ⊕ D(8) 

• RX Error Detection (Syndrome Check): 
o The receiver recomputes parity from DATA[10:0] and XORs it with 
the received PARITY[3:0] to form a 4-bit syndrome (S[3:0]). 
o If (S[3:0] = 4'b0000), the word is valid (word_err = 0). 
o If (S[3:0] ≠ 4'b0000), an error is detected (word_err = 1). */

module rx (clk, rst_n, Rx_link_in, Rx_data, Rx_valid, Rx_error);

input  wire        clk, rst_n ;
input  wire [14:0] Rx_link_in;
output reg  [10:0] Rx_data;
output reg         Rx_valid, Rx_error ;

wire [3:0]  calc_parity ;
wire [3:0]  PARITY, S;
wire [10:0] DATA ;
wire [14:0] link_idle ; 
wire        HDR_ok ;
reg         NS, CS ;

localparam IDLE  = 1'b0, 
           RX    = 1'b1,
           HDR   = 11'h7EB ;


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
assign HDR_ok = (DATA==HDR) && (S==4'b0) ;
assign link_idle = 15'b0 ;

always @(*) begin
    Rx_error = 0 ; Rx_valid = 0 ; Rx_data = 0 ; NS = IDLE ;
    case (CS)
    IDLE : begin
        if(Rx_link_in == link_idle) NS = IDLE ; 
        else begin
            if(HDR_ok) begin
                NS = RX ;
                Rx_valid = 1'b1 ;
            end
            else begin
                Rx_error = 1'b1 ;
                NS = IDLE ;
            end
        end
    end   
    RX : begin
        NS = IDLE ;
        if(S==4'h0) begin
            Rx_valid = 1 ;
            Rx_data = DATA ;       
        end
        else     Rx_error = 1 ; 
    end
    default : $display("ILLEGAL STATE") ;
    endcase
end         

endmodule