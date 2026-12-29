# Dual-port RAM collision verification

[![Regression](https://github.com/CircuitSage25/Dual-Port-RAM-Verification/actions/workflows/verify.yml/badge.svg?branch=main)](https://github.com/CircuitSage25/Dual-Port-RAM-Verification/actions/workflows/verify.yml) · [RTL](rtl/dual_port_ram.v) · [Testbench](tb/bench.sv) · [Synthesis](results/synthesis.txt) · [Run summary](results/summary.txt)

Two clients share a 16 × 8-bit synchronous RAM. This project defines what each port reads during a write and verifies **all 2,304 combinations** of command pairs and address pairs.

## Simulation Results (Required)

Both ports must see the old byte on a write edge. If both write to address 3 at once, port B must win. A subsequent read must return `5A` on both ports.

![Annotated simulation reference](results/simulation.png)

The annotated reference uses the clean Verilator trace. Buses are hexadecimal.

## Simulation Results (Observed)

The write collision at 35 ns returns `12`. At **48 ns** both `qa` and `qb` show `5A`. Reset clears the output registers, and the following read recovers `5A` and `34` from addresses 3 and 4.

![Native GTKWave capture of Dual-port RAM collision verification](results/gtkwave.png)

<sub>Native GTKWave 3.3.121 · [Recorded results](results/summary.txt)</sub>

## Architecture and checks

```mermaid
flowchart LR
 A[Port A] --> P[Write arbitration]
 B[Port B] --> P
 P --> M[16 x 8 memory]
 M --> QA[Registered read A]
 M --> QB[Registered read B]
 QA --> C[Scoreboard]
 QB --> C
```

Each port has a 4-bit address, 8-bit data and separate enable and write controls. On the common rising edge, disabled ports hold their outputs. Enabled ports sample the stored byte before any write. A same-address double write suppresses the A write. Synchronous reset blocks both writes and leaves memory intact.

The scoreboard samples an independent array, applies A then B to the model and checks the registered outputs after a 1 ns settling interval. It skips unknown locations until they have been written. Both addresses are read again after each case. The sweep crosses idle, read and write on each port with equal and different addresses. All 18 bins must be hit. An injected bit flip on the A comparison path tests failure detection.

## Verification results

```text
PASS RAM | 2304 command/address cases | 9243 output checks | 17 write collisions | 18/18 bins
MATCH Icarus RTL, Verilator RTL and Icarus netlist summaries
DETECTED RAM A mismatch
```

The [runner](scripts/verify.py) applies the same scoreboard to the RTL in two simulators and to the Yosys netlist in Icarus. Each run must pass all 9,243 output comparisons. The generic netlist implements the array as 128 flip-flops, so the collision policy is checked after synthesis as well.

The recorded run used Icarus 12.0, Verilator 5.054 and Yosys 0.52. The negative control must fail with the expected A-port diagnostic. The [synthesis script](scripts/synth.py) runs Yosys on the RTL alone. Generic cell counts depend on the Yosys version.

## Reproduce the run

Use Ubuntu 24.04 and Python 3.12. Run these commands from the repository root.

```sh
sudo apt-get update
sudo apt-get install -y g++ perl make git yosys iverilog python3-venv
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
make verify
python3 scripts/check.py
```

The [Makefile](Makefile) writes generated files to `build/`. The [workflow](.github/workflows/verify.yml) reruns the checks on every push. Open the simulation on a Linux desktop with the following commands.

```sh
sudo apt-get install -y gtkwave
gtkwave -6 -r results/gtkwave.rc build/trace.vcd results/gtkwave.gtkw
```

To regenerate the annotated reference, install Matplotlib in a Python environment and run `python3 scripts/plot.py` after verification. This leaves the native screenshots unchanged.

## Limits and next experiment

The memory uses a single clock and explicit arbitration. A target FPGA may implement different read-during-write semantics. Compare the same test against a vendor RAM primitive before inferring block RAM behavior.

## Interview questions

**Why use nonblocking assignments?**

They let both reads sample the pre-write state, independent of the order of the statements.

**Why track initialized addresses?**

The array has no reset loop. Comparing an unwritten cell against zero would impose a requirement that the hardware does not guarantee.

## References and license

[Verilator guide](https://verilator.org/guide/latest/) · [Yosys](https://yosyshq.readthedocs.io/) · [MIT license](LICENSE) · [Engineering portfolio](https://github.com/CircuitSage25/ECE-Engineering-Portfolio)
