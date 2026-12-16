# apb-slave-verilog
# APB Slave in Verilog with SystemVerilog Testbench

AMBA APB slave with a 16 x 32-bit register file, verified with a self-checking
SystemVerilog testbench in ModelSim (Intel FPGA Starter Edition 2020.1).

## Design
- Zero wait state (PREADY always 1)
- Word addressing: PADDR[5:2] selects the register
- PADDR[7:6] must be 00, otherwise PSLVERR is asserted, the write is ignored and a read returns 0
- Asynchronous active-low reset clears all registers

## Testbench
Tests: reset values, write/read all 16 registers, overwrite, 200 random read/write
operations checked against a reference-model scoreboard, invalid addresses (PSLVERR),
and reset clearing the registers.

Result: 406 checks passed, 0 failed.

Note: two protocol assertions are included in the testbench, but they only run in
Questa. ModelSim Intel FPGA Starter Edition ignores them.

## How to run
1. Open ModelSim and change directory to this folder
2. Type: do run.do

## Files
- apb_slave.v: design
- apb_tb.sv: testbench
- run.do: compile and run script
- screenshots/: waveforms and test result

## Screenshots
![Write](screenshots/01_write_transfer.png)
![Read](screenshots/02_read_transfer.png)
![Invalid address](screenshots/03_pslverr_invalid_address.png)
![Result](screenshots/04_test_passed.png)
