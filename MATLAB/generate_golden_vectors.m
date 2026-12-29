clear; clc;

%% Simulation setup
num_packets = 200;
rng(1);
out_file = fullfile(fileparts(mfilename('fullpath')), 'golden_vectors.txt');

%% Generating random packets, injecting errors, and logging TX/RX I/O
fid = fopen(out_file, 'w');
fprintf(fid, '# idx tx_data tx_hdr_cw tx_pay_cw | rx_hdr_in rx_pay_in | rx_data rx_error hdr_syn pay_syn\n');
fprintf(fid, '# case_type: 0=clean 1=1bit_hdr 2=1bit_pay 3=2bit_hdr 4=2bit_pay 5=payload==header(7EB)\n');
bits2num = @(b) sum(double(reshape(b, 1, [])) .* 2.^(numel(b)-1:-1:0)); % Helper Function

for idx = 1:num_packets
    % Random input payload and test case
    tx_data = randi([0 2047]);
    case_type   = randi([0 5]);
    if case_type == 5
        tx_data = 2027;     % payload equals header (11'h7EB)
    end

    % Run TX golden model
    [tx_hdr, tx_pay] = TX_GOLDEN(tx_data);

    % Inject channel bit errors
    hdr_mask = zeros(1, 15);
    pay_mask = zeros(1, 15);
    switch case_type
        case 1, hdr_mask(randperm(15, 1)) = 1;
        case 2, pay_mask(randperm(15, 1)) = 1;
        case 3, hdr_mask(randperm(15, 2)) = 1;
        case 4, pay_mask(randperm(15, 2)) = 1;
    end
    rx_hdr_in = double(xor(tx_hdr, hdr_mask));
    rx_pay_in = double(xor(tx_pay, pay_mask));

    % Run RX golden model
    [rx_data, rx_error, hdr_syn, pay_syn] = RX_GOLDEN(rx_hdr_in, rx_pay_in);

    fprintf(fid, '%3d %03X %04X %04X | %04X %04X | %03X %d %X %X\n', ...
        idx, tx_data, bits2num(tx_hdr), bits2num(tx_pay), ...
        bits2num(rx_hdr_in), bits2num(rx_pay_in), ...
        bits2num(rx_data), rx_error, bits2num(hdr_syn), bits2num(pay_syn));
end

fclose(fid);