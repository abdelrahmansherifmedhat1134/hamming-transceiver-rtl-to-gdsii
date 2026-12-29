# RX block verification package

**Owner:** Abdelrahman Sherif

Block-level design study and exhaustive verification of the receiver, done before integration.
The final RX is `RTL/Rx.v`; it is checked against MATLAB by `../rx_golden_tb.v`.

| File | Contents |
|---|---|
| `RX_block_documentation.pdf` | RX design and verification document: requirements, FSM, header-synchronisation analysis (corrupted header vs. idle noise, why the 2-bit limit), test strategy, results, mutation testing |
| `tb_rx.v` | Self-checking RX testbench: 15,716 checks over directed, exhaustive 1/2-bit error, idle-noise, reset and constrained-random tests |
| `rx_limit2.v` | RX version `tb_rx.v` was written for (combinational, Mealy outputs) |
| `rx_design_a.v` | Earlier "always resynchronise" RX (Design A in the document), kept for comparison |

```sh
iverilog -g2005 -o sim rx_limit2.v tb_rx.v
vvp sim
```

The final `Rx.v` registers its outputs (one cycle later), so `tb_rx.v` targets `rx_limit2.v`.
