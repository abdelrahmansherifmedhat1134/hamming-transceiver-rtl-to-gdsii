function [hdr_cw, pay_cw] = TX_GOLDEN(tx_data)
%% Parsing input into 1x11 MSB-first vector [D(10), D(9), ..., D(0)]
    if isscalar(tx_data)
        if tx_data < 0 || tx_data > 2047 || floor(double(tx_data)) ~= double(tx_data)
            error('TX_GOLDEN:InvalidInput', 'Scalar tx_data must be an integer in [0, 2047].');
        end
        data_bits = double(bitget(tx_data, 11:-1:1));
    else
        data_bits = double(reshape(tx_data, 1, []));
        if numel(data_bits) ~= 11 || any(data_bits ~= 0 & data_bits ~= 1)
            error('TX_GOLDEN:InvalidInput', 'Vector tx_data must be an 11-element binary vector.');
        end
    end

%% Parity Generation for Word 0 (HDR = 11'h7EB) and Word 1 (Payload)
    % MATLAB encode(msg, 15, 11, 'hamming') places parity bits in
    % positions 1 to 4 and message bits in positions 5 to 15
    hdr_bits = double(bitget(2027, 11:-1:1));

    hdr_enc = reshape(double(encode(hdr_bits, 15, 11, 'hamming')), 1, []);
    pay_enc = reshape(double(encode(data_bits, 15, 11, 'hamming')), 1, []);

%% Assembling codewords: {DATA[10:0], P(3), P(2), P(1), P(0)}
    hdr_cw = [hdr_bits, hdr_enc(1:4)];
    pay_cw = [data_bits, pay_enc(1:4)];
end
