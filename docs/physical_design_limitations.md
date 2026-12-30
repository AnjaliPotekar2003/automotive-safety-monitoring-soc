# Physical Design Limitations

## Current Status: **BLOCKED** (Not Executed)

Full RTL-to-GDSII physical design (floorplanning, placement, clock tree synthesis, routing, static timing analysis, and signoff) was **not** executed in this environment. No fabricated area, timing, or power metrics are reported.

## Missing Dependencies

1. **OpenROAD Flow / Binary**: `openroad` is not installed on this Windows host (and WSL2 is not yet installed). OpenROAD is primarily distributed and supported on Linux (Ubuntu/WSL2) or via OpenROAD-flow-scripts (ORFS) Docker images.
2. **Standard-Cell Library & PDK**: Physical synthesis, placement, routing, and parasitic extraction require an open-source or foundry PDK with:
   - Technology LEF (`.tlef`) and macro/cell LEF (`.lef`) files
   - Liberty timing libraries (`.lib`) across PVT corners (slow/typical/fast)
   - Capacitance / RC parasitic extraction rules
   - GDSII cell abstracts (`.gds`)
   - Examples: **SkyWater SKY130**, **GF180MCU**, or **ASAP7**
3. **Timing & Design Constraints (SDC)**:
   - Clock definition (`create_clock -name pclk -period <T> [get_ports pclk]`)
   - Input/output delay budgets (`set_input_delay`, `set_output_delay`)
   - False-path / async-reset constraints (`set_false_path -from [get_ports presetn]`)
   - Load capacitance and driving-cell assumptions
4. **Power Grid & Floorplan Configuration**:
   - Die/core utilization targets, aspect ratio, pin placement constraints, and power distribution network (PDN) definitions.

## Recommended Next Steps to Complete Physical Design

1. Enable **WSL2 (Ubuntu 22.04/24.04)** or Docker Desktop on Windows.
2. Install **OpenROAD-flow-scripts (ORFS)** with the **SKY130** (`sky130hd`) open-source PDK.
3. Add a design configuration under `designs/sky130hd/automotive_soc_top/` specifying `config.mk` and `constraint.sdc`.
4. Run `make` to produce floorplan, placement, CTS, routing, post-route STA, DRC/LVS reports, and final GDSII.
