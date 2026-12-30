@echo off
setlocal

REM ============================================================================
REM Script:  run_lint.bat
REM Project: Automotive Safety Monitoring SoC
REM Usage:   scripts\run_lint.bat
REM ============================================================================

pushd "%~dp0\.."

if exist "C:\tools\oss-cad-suite\environment.bat" (
    call "C:\tools\oss-cad-suite\environment.bat" >nul 2>&1
)

if not exist "synthesis\reports" mkdir "synthesis\reports"

where verilator >nul 2>&1
if errorlevel 1 (
    echo [BLOCKED] verilator not found on PATH.
    popd
    exit /b 2
)

set "RTL_FILES=rtl\apb_slave.v rtl\sensor_interface.v rtl\register_bank.v rtl\safety_monitor.v rtl\watchdog_timer.v rtl\interrupt_controller.v rtl\pwm_controller.v rtl\spi_controller.v rtl\automotive_soc_top.v"

echo --- Running Verilator Lint ---
verilator --lint-only -Wall --top-module automotive_soc_top %RTL_FILES% > "synthesis\reports\verilator_lint.txt" 2>&1
set "RC=%ERRORLEVEL%"

if %RC% neq 0 (
    echo [WARN/FAIL] Verilator reported issues ^(exit code %RC%^). See synthesis\reports\verilator_lint.txt
) else (
    echo [PASS] Verilator lint clean. See synthesis\reports\verilator_lint.txt
)

popd
exit /b %RC%
