# Hamming (15,11) Error-Detecting Packet Transceiver: RTL to GDSII

A transmitter and receiver that frame 11-bit data words, protect them with systematic Hamming (15,11) parity and detect single- and double-bit errors. Taken from Verilog RTL to a 45 nm layout as a team project for ASIC Design and Automation, Ain Shams University, Fall 2026.

## Team

| Name | Role | Main files |
| :--- | :--- | :--- |
| Yossef Medhat Ali | MATLAB golden model | `MATLAB/` |
| Abdelrahman Sherif Medhat | RX RTL and verification | `RTL/Rx.v`, `Testbench/rx_golden_tb.v`, `Testbench/rx_block/` |
| Mustafa Mohamed Abdullah Abd Elnasser | Top module, synthesis and physical design | `RTL/transceiver_top.v`, `Testbench/transceiver_golden_tb.v`, `Testbench/tb_transceiver.v`, `flow/` |
| Ganna ElKhodary | TX RTL and verification | `RTL/Tx.v`, `Testbench/tx_golden_tb.v` |

## Results (Nangate 45 nm)

| Item | Result |
| :--- | :--- |
| Clock | 740.74 MHz (1.350 ns) |
| Post-layout cell area | 487.844 µm², 59.55% core utilization |
| Post-layout power, SS corner | 330.16 µW |
| Physical signoff | 0 DRC and 0 LVS errors |
| Formality | 73/73 points pass, before and after layout |
| RTL against MATLAB | 200/200 packets match |
| Gate-level simulation | 38/38 directed tests pass in SS, TT and FF |

Full method and results: [Hamming_Transceiver_ASIC_Report.pdf](Hamming_Transceiver_ASIC_Report.pdf).

## Repository

| Path | Contents |
| :--- | :--- |
| `RTL/` | Transmitter, receiver and top module |
| `Testbench/` | Self-checking testbenches; `rx_block/` holds the receiver design study and its 15,716-check testbench |
| `MATLAB/` | Golden models, vector generator and RTL checker |
| `flow/` | Synopsys DC, Formality, IC Compiler and PrimeTime scripts, for reference |

## Run the RTL simulation

Needs QuestaSim or ModelSim on the PATH and GNU Make:

```
make rtl_sim
```

## Not included

The Nangate library, tool logs and databases, generated netlists, GDSII and the course handout are left out because they belong to third parties or are tool output. The `flow/` scripts need your own licensed tools and libraries, with paths set for your machine.
