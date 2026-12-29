# FPGA_ITCH_DATA_PARSER

## Table of Contents
- [1. Overview](#1-overview)
- [2. Architecture](#2-architecture)
- [3. Module Breakdown](#3-module-breakdown)
- [4. Verification](#4-verification)
- [5. Synthesis, Timing & Utilisation](#5-synthesis-timing--utilisation)
- [6. Running on PYNQ-Z1 Hardware](#6-running-on-pynq-z1-hardware)
- [7. Limitations Understood](#7-limitations-understood)
- [8. Repository Structure](#8-repository-structure)

---

## 1. Overview

![PYNQ-Z1 Board](docs/pynq_z1.jpeg)

This project was started to increase my understanding of hardware trading systems, along with increasing my comfort with both RTL Design and Verification. As a summary, of the project it was done in SystemVerilog with some parts of the verification using Python and designed to run on a Pynq-Z1 FPGA. We take in simulated exchange data using AXI DMA, which is taken on in 8-byte chunks, to match real market data feeds that use a 64-bit datapath. The ITCH protocol 'Add Order' message uses 36 bytes, so we have to utilize 5 beats to take on 1 message worth of data. This is done using a shift register, where we first check that the message is a Sell Order, and compare the price against a target price set in BRAM, then deciding whether we want to send a trade trigger or not.

---

## 2. Architecture

![Vivado System Block Diagram](docs/block_diagram.png)

Above is the system level block diagram for the project, which shows how `parser_wrapper` connects to the ARM CPU on the board and DDR RAM.

For the architecture of the core RTL, I made use of a 320-bit shift register, that collects 5x 64 bit beats, and then slices this into the `itch_add_order_t` struct which has the exact byte order layout of a NASDAQ ITCH 5.0 'Add Order' message, which lets me access specific fields by name.

I then make use of a 3-state FSM, an `IDLE` state that waits for a valid beat starting with the ascii for 'A' (Add Order), then captures the `stock_id` on beat 1 to lookup in BRAM. This then transitions to `READ`, which shifts in the remaining beats. Next, we transition to the `DONE` state, which evaluates the price against our target price in BRAM, checks the type of order ('Buy' or 'Sell'). If `m_axis_tready` (input to parser from downstream) drops to 0 on a triggered trade, my FSM stays in the `DONE` state until this goes back high. While being stuck in this state, `s_axis_tready` (output from the parser) stays at 0, since the parser would not be ready to accept new data until downstream is ready to accept more data.

A Dual-port BRAM is used with Port A feeding the `target_price` into the parser's comparator, with Port B allowing the ARM CPU to update target prices during runtime without having to regenerate the bitstream.

---

## 3. Module Breakdown

- `rtl/itch_types.sv`: Contains the Struct Definition
- `rtl/core_parser.sv`: Contains the main logic, including the FSM, shift-register, comparator and AXI-Stream handshakes.
- `rtl/target_bram.sv`: Implements the Dual-port BRAM
- `rtl/verilog_wrapper.v`: Vivado rejects systemverilog files and packed `struct` ports for the block design, so needed a wrapper.

---

## 4. Verification

For Verification, I had 2 distinct parts, a python script that generated randomized test vectors, along with 4 specific test cases I definitively wanted tested, and a SystemVerilog file that tested these vectors, tested backpressures, mid packet transfer drops along with 2 SVA Assertions relating to if data is stable when `m_axis_tready` is 0 and for the relationship between `m_axis_tlast` (`trade_trigger` is just 1 beat, making it the first and last beat, so `tlast` has to be `== tvalid`) and `m_axis_tvalid`.

Running the testbench in Vivado I came across 0 errors with all 50 cases passed. However, I did catch some errors I had previously made, with `stock_id` originally missing from the reset and not filtering for 'Buy' vs 'Sell' order, which would've resulted in sending a trade trigger on a 'Buy' order which is pointless. After this, while my core RTL had no errors, the testbench itself had an error to do with blocking vs non-blocking assignments which was promptly corrected. You can check the Jupyter Notebook to see the results of the actual PYNQ-Z1 hardware test with the same vectors.

---

## 5. Synthesis, Timing & Utilisation

### Timing ([docs/timing_report.txt](docs/timing_report.txt))

- **Clock:** 50.000 MHz (20.000 ns period)
- **WNS (Setup):** +8.300 ns (TNS = 0.000 ns, 0 / 23,146 failing endpoints)
- **WHS (Hold):** +0.026 ns (THS = 0.000 ns, 0 / 23,146 failing endpoints)
- **WPWS (Pulse Width):** +8.750 ns (TPWS = 0.000 ns, 0 / 7,581 failing endpoints)
- **Rough theoretical Fmax:** ~85.5 MHz (1 / 11.7 ns)
- **Critical path (11.013 ns data path):** cascaded RAMB36E1 read (`target_price`) -> 32-bit comparator (CARRY4) -> `m_axis_tvalid`/`m_axis_tlast` -> `axi_dma_0` 

### Utilization ([docs/utilization_report.txt](docs/utilization_report.txt))

- **Slice LUTs:** 5,229 / 53,200 (**9.83%**)
- **Slice Registers (FFs):** 6,596 / 106,400 (**6.20%**)
- **Latches:** 0 (**0.00%**)
- **Block RAM Tiles:** 67 / 140 (**47.86%**) - 66 RAMB36E1 + 2 RAMB18E1
- **DSPs:** 0 / 220 (**0.00%**)

---

## 6. Running on PYNQ-Z1 Hardware

![PYNQ Jupyter Files](docs/jupyter_files.png)

Setup started with Booting the PYNQ from an SD card and connecting it via Ethernet to my laptop.

The bitstream and `.hwh` file were uploaded to the PYNQ, along with the input and expected vectors.

The Jupyter notebook in the 'Pynq' folder, loads the bitstream, writes a target price, and uses contiguous DDR buffers to stream each 5-beat message through AXI DMA, then compares the returned triggers against the expected vectors.

The result was all cases behaving as expected, with us expecting 10 triggers from these 50 cases, and getting exactly 10 triggers.

---

## 7. Limitations Understood

There are currently a few limitations of the project, that range from its current scope to the way it handles data:

- Currently it can only process a single message type which is 'Add Order', and to expand from this I would add more predefined structs, and use the first beat to direct which struct should define the incoming message, with different message types being different lengths.
- The slowest combinational path from the BRAM to reaching the DMA for a trade trigger, lowers F_max, which is currently around 85.5MHz. This would be fixed, by pipelining this path, increasing clock cycles of latency, but greatly increasing the max clock frequency.
- If there were simultaneous read/writes to the same `stock_id` across Port A and Port B risk data colliding across independent clocks. This could be fixed by double buffering the BRAM, so the parser and CPU are never interacting with the same bank at the same time, though this doubles the BRAM requirement.
- This projects large BRAM requirement comes from having a BRAM slot for every possible 16-bit `stock_locate` ID, which takes 64/67 BRAM tiles that we use (the PYNQ-Z1 has 140 available), which gives an O(1) lookup, realistically a system is not going to be trading that many stocks so the vast, vast majority of this BRAM would lie empty. To improve this I would use a hash-table to map the stocks we care about to lower-index slots so I can use just 1024 BRAM slots for example.
- A real trading system would stream directly from a 10GbE MAC, while I'm feeding packets from DDR over AXI DMA as the best parallel I can use, though this has its speed limitations.

---

## 8. Repository Structure

```text
ZYNQ-ITCH-Parser-SV/
├── rtl/
│   ├── itch_types.sv         # Packed 288-bit struct for ITCH 5.0 Add Order
│   ├── core_parser.sv        # 3-state FSM, shift register, comparator, AXI-Stream logic
│   ├── target_bram.sv        # 65,536 x 32-bit dual-port BRAM lookup table
│   └── verilog_wrapper.v     # Verilog wrapper for Vivado Block Design
├── tb/
│   ├── gen_vectors.py        # Python model (50 test cases)
│   ├── tb_parser.sv          # SystemVerilog testbench + SVA assertions
│   ├── input_vectors.hex     # Generated 64-bit input beats (250 lines)
│   └── expected_vectors.hex  # Expected trade trigger flags (50 lines)
├── pynq/
│   └── hardware_test.ipynb   # PYNQ-Z1 MMIO test notebook (with outputs)
├── docs/
│   ├── timing_report.txt     # Routed Vivado timing summary
│   └── utilization_report.txt # Routed Vivado resource utilization
├── .gitignore
└── README.md
```
