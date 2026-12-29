# Master Makefile for Hamming (15,11) Error-Detecting Packet Transceiver
# Automates RTL simulation against MATLAB golden vectors and workspace cleanup.

VLOG   ?= vlog
VSIM   ?= vsim
MATLAB ?= matlab

RTL_DIR := RTL
TB_DIR  := Testbench
MAT_DIR := MATLAB
SIM_DIR := Simulation

.PHONY: all rtl_sim tx_sim rx_sim top_golden_sim top_directed_sim matlab_gen verify_matlab clean

all: rtl_sim

matlab_gen:
	$(MATLAB) -batch "run('$(MAT_DIR)/generate_golden_vectors.m')"

rtl_sim: tx_sim rx_sim top_golden_sim top_directed_sim

tx_sim:
	mkdir -p $(SIM_DIR) && cd $(SIM_DIR) && cp ../$(MAT_DIR)/golden_vectors.txt . && \
	$(VLOG) -timescale 1ns/1ps ../$(RTL_DIR)/Tx.v ../$(TB_DIR)/tx_golden_tb.v && \
	$(VSIM) -c -do "run -all; quit -f" work.tx_golden_tb > tx_golden_sim.log

rx_sim:
	mkdir -p $(SIM_DIR) && cd $(SIM_DIR) && cp ../$(MAT_DIR)/golden_vectors.txt . && \
	$(VLOG) -timescale 1ns/1ps ../$(RTL_DIR)/Rx.v ../$(TB_DIR)/rx_golden_tb.v && \
	$(VSIM) -c -do "run -all; quit -f" work.rx_golden_tb > rx_golden_sim.log

top_golden_sim:
	mkdir -p $(SIM_DIR) && cd $(SIM_DIR) && cp ../$(MAT_DIR)/golden_vectors.txt . && \
	$(VLOG) -timescale 1ns/1ps ../$(RTL_DIR)/Tx.v ../$(RTL_DIR)/Rx.v ../$(RTL_DIR)/transceiver_top.v ../$(TB_DIR)/transceiver_golden_tb.v && \
	$(VSIM) -c -do "run -all; quit -f" work.transceiver_golden_tb > top_golden_sim.log

top_directed_sim:
	mkdir -p $(SIM_DIR) && cd $(SIM_DIR) && \
	$(VLOG) -timescale 1ns/1ps ../$(RTL_DIR)/Tx.v ../$(RTL_DIR)/Rx.v ../$(RTL_DIR)/transceiver_top.v ../$(TB_DIR)/tb_transceiver.v && \
	$(VSIM) -c -do "run -all; quit -f" work.tb_transceiver > top_directed_sim.log

verify_matlab:
	$(MATLAB) -batch "run('$(MAT_DIR)/verify_rtl_against_matlab.m')"



clean:
	rm -rf $(SIM_DIR)/work $(SIM_DIR)/transcript $(SIM_DIR)/vsim.wlf $(SIM_DIR)/*.vmkdir -p $(SIM_DIR) && cd $(SIM_DIR)/golden_vectors.txt
