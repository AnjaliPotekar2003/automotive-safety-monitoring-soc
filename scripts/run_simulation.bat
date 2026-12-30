@echo off
setlocal enabledelayedexpansion

REM ============================================================================
REM Script:  run_simulation.bat
REM Project: Automotive Safety Monitoring SoC
REM Usage:   scripts\run_simulation.bat
REM ============================================================================

pushd "%~dp0\.."

REM Optionally activate OSS CAD Suite in this shell only
if exist "C:\tools\oss-cad-suite\environment.bat" (
    call "C:\tools\oss-cad-suite\environment.bat" >nul 2>&1
)

if not exist "simulation\logs" mkdir "simulation\logs"
if not exist "simulation\waveforms" mkdir "simulation\waveforms"

where iverilog >nul 2>&1
if errorlevel 1 (
    echo [BLOCKED] iverilog not found on PATH.
    echo Install Icarus Verilog or OSS CAD Suite ^(e.g. C:\tools\oss-cad-suite^).
    popd
    exit /b 2
)

where vvp >nul 2>&1
if errorlevel 1 (
    echo [BLOCKED] vvp not found on PATH.
    popd
    exit /b 2
)

set "RTL_FILES=rtl\apb_slave.v rtl\sensor_interface.v rtl\register_bank.v rtl\safety_monitor.v rtl\watchdog_timer.v rtl\interrupt_controller.v rtl\pwm_controller.v rtl\spi_controller.v rtl\automotive_soc_top.v"
set "FAIL_COUNT=0"

call :run_tb tb_apb_slave "rtl\apb_slave.v" "verification\tb_apb_slave.sv"
call :run_tb tb_safety_monitor "rtl\safety_monitor.v" "verification\tb_safety_monitor.sv"
call :run_tb tb_watchdog "rtl\watchdog_timer.v" "verification\tb_watchdog.sv"
call :run_tb tb_interrupt_controller "rtl\interrupt_controller.v" "verification\tb_interrupt_controller.sv"
call :run_tb tb_pwm "rtl\pwm_controller.v" "verification\tb_pwm.sv"
call :run_tb tb_automotive_soc "%RTL_FILES%" "verification\tb_automotive_soc.sv"

echo.
echo ============================================================================
echo SIMULATION REGRESSION COMPLETE - FAILED TESTBENCHES: !FAIL_COUNT!
echo ============================================================================
popd
if !FAIL_COUNT! neq 0 exit /b 1
exit /b 0

:run_tb
set "TB_NAME=%~1"
set "TB_RTL=%~2"
set "TB_SRC=%~3"
set "VVP_OUT=simulation\%TB_NAME%.vvp"
set "LOG_OUT=simulation\logs\%TB_NAME%.log"

echo.
echo --- Compiling %TB_NAME% ---
iverilog -g2012 -o "%VVP_OUT%" %TB_RTL% "%TB_SRC%" > "%LOG_OUT%" 2>&1
if errorlevel 1 (
    echo [FAIL] Compilation failed for %TB_NAME%. See %LOG_OUT%.
    set /a FAIL_COUNT+=1
    goto :eof
)

echo --- Simulating %TB_NAME% ---
vvp "%VVP_OUT%" >> "%LOG_OUT%" 2>&1
if errorlevel 1 (
    echo [FAIL] Simulation failed for %TB_NAME%. See %LOG_OUT%.
    set /a FAIL_COUNT+=1
    goto :eof
)

echo [PASS] %TB_NAME% passed. Log: %LOG_OUT%
goto :eof
