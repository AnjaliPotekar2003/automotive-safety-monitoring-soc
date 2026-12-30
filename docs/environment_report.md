# Environment Report

**Inspection Date:** 2026-12-30  
**Project Directory:** `C:\Users\Anjali\OneDrive\Desktop\Projects\Automotive-Safety-SoC`

## 1. Host Hardware & OS

| Property | Value |
|---|---|
| Operating System | Microsoft Windows 11 Home Single Language |
| OS Version / Build | `10.0.26300` (Build `26300`) |
| Architecture | 64-bit (`x86_64`) |
| CPU | AMD Ryzen AI 5 330 w/ Radeon 820M |
| Cores / Logical Processors | 4 cores / 8 logical |
| Total RAM | 23.0 GB |
| Available RAM (at inspection) | 6.1 GB |
| Disk `C:` Free / Used | 357.76 GB free / 117.67 GB used |

## 2. Installed & Checked Tools

| Tool | Status | Version / Details | Path |
|---|---|---|---|
| Python | Available | `Python 3.11.9` | `C:\Users\Anjali\AppData\Local\Programs\Python\Python311\python.exe` |
| Git | Available | `git version 2.56.1.windows.2` | `C:\Users\Anjali\AppData\Local\Microsoft\WinGet\Packages\Git.MinGit_...\cmd\git.exe` |
| GitHub CLI (`gh`) | Available | `gh version 2.106.0 (2026-11-25)` (authenticated) | `C:\Users\Anjali\AppData\Local\Microsoft\WinGet\Packages\GitHub.cli_...\bin\gh.exe` |
| `winget` | Available | `v1.30.320` | `C:\Users\Anjali\AppData\Local\Microsoft\WindowsApps\winget.exe` |
| VS Code (`code`) | Available | Installed | `C:\Users\Anjali\AppData\Local\Programs\Microsoft VS Code\bin\code.cmd` |
| WSL2 (`wsl`) | Not Installed | `wsl --status` reports WSL is not installed | `C:\WINDOWS\system32\wsl.exe` |
| Icarus Verilog (`iverilog`, `vvp`) | **BLOCKED** | Downloaded in OSS CAD Suite `2026-12-30`; execution blocked by Windows Application Control (`NotSigned`) | `C:\tools\oss-cad-suite\bin\iverilog.exe` |
| GTKWave (`gtkwave`) | **BLOCKED** | Downloaded in OSS CAD Suite `2026-12-30`; execution blocked by Windows Application Control (`NotSigned`) | `C:\tools\oss-cad-suite\bin\gtkwave.exe` |
| Yosys (`yosys`) | **BLOCKED** | Downloaded in OSS CAD Suite `2026-12-30`; execution blocked by Windows Application Control (`NotSigned`) | `C:\tools\oss-cad-suite\bin\yosys.exe` |
| Verilator (`verilator`) | **BLOCKED** | Present in OSS CAD Suite `2026-12-30` (`verilator_bin.exe`); execution blocked by Windows Application Control (`NotSigned`) | `C:\tools\oss-cad-suite\bin\verilator_bin.exe` |
| OpenROAD (`openroad`) | Not Installed | Not available in `winget` or OSS CAD Suite Windows bundle | — |

## 3. OSS CAD Suite Installation Notes

- None of `iverilog`, `gtkwave`, `yosys`, `verilator`, or `OSS CAD Suite` were found in `winget`.
- Downloaded the official **OSS CAD Suite** Windows x64 archive from `https://github.com/YosysHQ/oss-cad-suite-build/releases/download/2026-12-30/oss-cad-suite-windows-x64-20261230.tgz` (540.3 MB) and extracted it to `C:\tools\oss-cad-suite`.
- No system-wide environment variables were modified. The project batch scripts (`scripts\*.bat`) call `C:\tools\oss-cad-suite\environment.bat` only within their local shell session.
- Authenticode check confirmed `iverilog.exe` is `NotSigned`. Windows Application Control / Smart App Control actively prevents running unsigned binaries from `C:\tools\oss-cad-suite\bin\`, returning:
  > `An Application Control policy has blocked this file`
- In compliance with security best practices, no OS security policy was bypassed or disabled.

## 4. Recommended Options to Execute Simulations & Synthesis

1. **WSL2 + Ubuntu (Recommended):** Run `wsl --install` (with reboot), then inside Ubuntu run:
   ```bash
   sudo apt update && sudo apt install -y iverilog gtkwave yosys verilator
   ```
   Linux ELF binaries inside WSL2 are not blocked by Windows Smart App Control.
2. **GitHub Actions CI (Included):** Pushing the repository (after user approval) triggers `.github/workflows/ci.yml` on `ubuntu-latest`, automatically executing `iverilog` simulation, `verilator` lint, and `yosys` synthesis.
3. **Windows Application Control Settings:** Only if you choose to adjust Smart App Control manually in *Windows Security → App & browser control*, the already-extracted `C:\tools\oss-cad-suite` binaries can run directly via `scripts\run_all.bat`.
