@echo off
setlocal

REM ============================================================================
REM Script:  run_synthesis.bat
REM Project: Automotive Safety Monitoring SoC
REM Usage:   scripts\run_synthesis.bat
REM ============================================================================

pushd "%~dp0\.."

if exist "C:\tools\oss-cad-suite\environment.bat" (
    call "C:\tools\oss-cad-suite\environment.bat" >nul 2>&1
)

if not exist "synthesis\netlist" mkdir "synthesis\netlist"
if not exist "synthesis\reports" mkdir "synthesis\reports"

where yosys >nul 2>&1
if errorlevel 1 (
    echo [BLOCKED] yosys not found on PATH.
    popd
    exit /b 2
)

echo --- Running Yosys Synthesis ---
yosys -l "synthesis\reports\yosys_log.txt" -s "scripts\synth.ys"
set "RC=%ERRORLEVEL%"

if %RC% neq 0 (
    echo [FAIL] Yosys synthesis failed ^(exit code %RC%^). See synthesis\reports\yosys_log.txt
    popd
    exit /b %RC%
)

echo [PASS] Yosys synthesis completed.
echo   Netlist: synthesis\netlist\automotive_soc_netlist.v
echo   Stats:   synthesis\reports\synthesis_statistics.txt
echo   Log:     synthesis\reports\yosys_log.txt

popd
exit /b 0
