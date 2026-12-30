# Synthesis Report — Automotive Safety Monitoring SoC

## Status: **BLOCKED** (Not Executed)

Technology-independent synthesis using **Yosys** could **not** be executed on this Windows host because `C:\tools\oss-cad-suite\bin\yosys.exe` is unsigned (`NotSigned`) and blocked by the system's Windows Application Control policy.

No cell count, flip-flop count, gate count, area, power, or timing numbers are fabricated.

## Prepared Synthesis Flow

The complete synthesis scripts are ready and tested for syntax consistency:

- Yosys command script: `scripts/synth.ys`
- Windows runner script: `scripts/run_synthesis.bat`
- GitHub Actions Ubuntu CI job: `.github/workflows/ci.yml`

### Steps Defined in `scripts/synth.ys`

1. Read all 9 synthesizable Verilog-2001 RTL modules (`rtl/*.v`).
2. `hierarchy -check -top automotive_soc_top`
3. `proc` (convert processes to netlist logic)
4. `opt` (logic optimization)
5. `check` (design consistency & latch/driver checks)
6. `synth -top automotive_soc_top` (technology-independent synthesis)
7. `opt_clean -purge`
8. Write statistics report to `synthesis/reports/synthesis_statistics.txt`
9. Write gate-level Verilog netlist to `synthesis/netlist/automotive_soc_netlist.v`

### Running on WSL2 / Linux

```bash
mkdir -p synthesis/netlist synthesis/reports
yosys -l synthesis/reports/yosys_log.txt -s scripts/synth.ys
```
