@echo off
setlocal enabledelayedexpansion

REM ============================================================================
REM Script:  run_all.bat
REM Project: Automotive Safety Monitoring SoC
REM Usage:   scripts\run_all.bat
REM Runs tool check, simulation regression, Verilator lint, and Yosys synthesis.
REM ============================================================================

pushd "%~dp0\.."

if exist "C:\tools\oss-cad-suite\environment.bat" (
    call "C:\tools\oss-cad-suite\environment.bat" >nul 2>&1
)

echo ============================================================================
echo AUTOMOTIVE SAFETY MONITORING SoC - FULL AUTOMATED FLOW
echo ============================================================================

echo.
echo [1/4] Checking tool availability...
for %%T in (iverilog vvp gtkwave yosys verilator openroad python git gh) do (
    where %%T >nul 2>&1
    if errorlevel 1 (
        echo   [MISSING] %%T
    ) else (
        echo   [FOUND]   %%T
    )
)

echo.
echo [2/4] Running simulations...
call scripts\run_simulation.bat
set "SIM_RC=%ERRORLEVEL%"

echo.
echo [3/4] Running RTL lint...
call scripts\run_lint.bat
set "LINT_RC=%ERRORLEVEL%"

echo.
echo [4/4] Running Yosys synthesis...
call scripts\run_synthesis.bat
set "SYNTH_RC=%ERRORLEVEL%"

echo.
echo ============================================================================
echo FINAL STATUS SUMMARY
echo ============================================================================
if "%SIM_RC%"=="0" (
    echo   Simulation : PASS
) else if "%SIM_RC%"=="2" (
    echo   Simulation : BLOCKED ^(missing tool^)
) else (
    echo   Simulation : FAIL ^(rc=%SIM_RC%^)
)

if "%LINT_RC%"=="0" (
    echo   Lint       : PASS
) else if "%LINT_RC%"=="2" (
    echo   Lint       : BLOCKED ^(missing tool^)
) else (
    echo   Lint       : WARN/FAIL ^(rc=%LINT_RC%^)
)

if "%SYNTH_RC%"=="0" (
    echo   Synthesis  : PASS
) else if "%SYNTH_RC%"=="2" (
    echo   Synthesis  : BLOCKED ^(missing tool^)
) else (
    echo   Synthesis  : FAIL ^(rc=%SYNTH_RC%^)
)
echo   PhysDesign : BLOCKED ^(OpenROAD + PDK required^)
echo ============================================================================

popd
if "%SIM_RC%" neq "0" exit /b %SIM_RC%
if "%SYNTH_RC%" neq "0" exit /b %SYNTH_RC%
exit /b 0
