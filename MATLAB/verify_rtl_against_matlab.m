clear; clc;

%% Paths
matlab_dir = fileparts(mfilename('fullpath'));
sim_dir    = fullfile(fileparts(matlab_dir), 'Simulation');
gold_file  = fullfile(matlab_dir, 'golden_vectors.txt');
rtl_file   = fullfile(sim_dir, 'rtl_results.txt');

%% Load MATLAB golden vectors
fid_g = fopen(gold_file, 'r');
assert(fid_g ~= -1, 'Cannot open %s', gold_file);
gold_idx = []; gold_data = []; gold_err = [];
while ~feof(fid_g)
    ln = fgetl(fid_g);
    if ischar(ln) && ~isempty(strtrim(ln)) && ln(1) ~= '#'
        vals = sscanf(ln, '%d %x %x %x | %x %x | %x %d %x %x');
        if numel(vals) == 10
            gold_idx(end+1)  = vals(1); %#ok<SAGROW>
            gold_data(end+1) = vals(7); %#ok<SAGROW>
            gold_err(end+1)  = vals(8); %#ok<SAGROW>
        end
    end
end
fclose(fid_g);

%% Load RTL simulation results (transceiver_golden_tb output)
fid_r = fopen(rtl_file, 'r');
assert(fid_r ~= -1, 'Cannot open %s (run QuestaSim RTL simulation first)', rtl_file);
rtl_idx = []; rtl_data = []; rtl_err = [];
while ~feof(fid_r)
    ln = fgetl(fid_r);
    if ischar(ln) && ~isempty(strtrim(ln))
        vals = sscanf(ln, '%d %x %d');
        if numel(vals) == 3
            rtl_idx(end+1)  = vals(1); %#ok<SAGROW>
            rtl_data(end+1) = vals(2); %#ok<SAGROW>
            rtl_err(end+1)  = vals(3); %#ok<SAGROW>
        end
    end
end
fclose(fid_r);

%% Automated comparison
assert(numel(gold_idx) == numel(rtl_idx), 'Packet count mismatch: MATLAB=%d, RTL=%d', numel(gold_idx), numel(rtl_idx));
mismatches = sum((gold_idx ~= rtl_idx) | (gold_data ~= rtl_data) | (gold_err ~= rtl_err));
fprintf('Automated MATLAB vs RTL Comparison: %d packets checked, %d mismatches.\n', numel(gold_idx), mismatches);
assert(mismatches == 0, 'RTL vs MATLAB verification FAILED with %d mismatches!', mismatches);
fprintf('STATUS: ALL %d PACKETS MATCH MATLAB GOLDEN MODEL\n', numel(gold_idx));
