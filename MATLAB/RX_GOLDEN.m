function [rx_data, rx_error, hdr_syn, pay_syn] = RX_GOLDEN(hdr_cw, pay_cw)
%% Parsing inputs into 1x15 MSB-first vectors [D(10), ..., D(0), P(3), ..., P(0)]
    hdr_cw = double(reshape(hdr_cw, 1, []));
    pay_cw = double(reshape(pay_cw, 1, []));
    if numel(hdr_cw) ~= 15 || numel(pay_cw) ~= 15
        error('RX_GOLDEN:InvalidInput', 'hdr_cw and pay_cw must be 15-element binary vectors.');
    end

%% Recomputing parity using built-in encode and computing syndrome S[3:0]
    % MATLAB encode(msg, 15, 11, 'hamming') places parity bits in positions 1 to 4
    hdr_enc = reshape(double(encode(hdr_cw(1:11), 15, 11, 'hamming')), 1, []);
    pay_enc = reshape(double(encode(pay_cw(1:11), 15, 11, 'hamming')), 1, []);

    hdr_syn = double(xor(hdr_enc(1:4), hdr_cw(12:15)));
    pay_syn = double(xor(pay_enc(1:4), pay_cw(12:15)));
    hdr_err = any(hdr_syn);
    pay_err = any(pay_syn);

%% Header detection: Word 0 data must equal 11'h7EB with zero syndrome
    hdr_bits = double(bitget(2027, 11:-1:1));
    hdr_ok   = isequal(hdr_cw(1:11), hdr_bits) && ~hdr_err;

%% Generating RX outputs
    if hdr_ok
        rx_error = pay_err;
    else
        rx_error = hdr_err;
    end

    if hdr_ok && ~pay_err
        rx_data = pay_cw(1:11);
    else
        rx_data = zeros(1, 11);
    end
end
