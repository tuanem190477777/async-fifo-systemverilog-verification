# Asynchronous FIFO SystemVerilog Verification

This project implements and verifies an 8-bit asynchronous FIFO with independent write and read clock domains.

## Configuration

| Parameter | Value |
|---|---:|
| Data width | 8 bits |
| FIFO depth | 8 entries |
| Write clock period | 10 ns |
| Read clock period | 14 ns |
| Pointer encoding | Gray code |
| CDC synchronizer | Two flip-flops |

## Design Features

- Independent write and read clock domains
- Binary pointers for memory addressing
- Gray-code pointers for clock-domain crossing
- Two-stage pointer synchronizers
- Full and empty flag generation
- Write protection when full
- Read protection when empty

## Verification Features

- Self-checking mailbox scoreboard
- Reset test
- Full and empty boundary tests
- Blocked write and blocked read tests
- Boundary data test with `8'h00` and `8'hFF`
- Concurrent constrained-random write and read traffic
- SystemVerilog Assertions for pointer and control checks
- Functional coverage for requests, flags and data values
- VCD waveform generation for EPWave

## Files

| File | Description |
|---|---|
| `fifodesign.sv` | Asynchronous FIFO RTL |
| `tbfifo.sv` | Self-checking SystemVerilog testbench |

## Run on EDA Playground

1. Select `SystemVerilog/Verilog`.
2. Select `Cadence Xcelium`.
3. Paste `fifodesign.sv` into the Design pane.
4. Paste `tbfifo.sv` into the Testbench pane.
5. Add `-access +rwc -coverage all` to Compile Options.
6. Enable `Open EPWave after run`.
7. Click `Run`.

## Expected Result

```text
ASYNCHRONOUS FIFO VERIFICATION REPORT
Accepted writes     : 60
Checked reads       : 60
Total errors        : 0
FINAL RESULT        : TEST PASSED
```

Coverage values can vary with the random seed.

## Important Waveform Signals

- `wclk`, `rclk`
- `w_en`, `w_data`, `full`
- `r_en`, `r_data`, `empty`
- `dut.wptr_bin`, `dut.wptr_gray`
- `dut.rptr_bin`, `dut.rptr_gray`
- `dut.rptr_gray_wsync2`, `dut.wptr_gray_rsync2`
