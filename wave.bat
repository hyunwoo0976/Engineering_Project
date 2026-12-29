@echo off
chcp 65001 >nul
setlocal
if "%~1"=="" (
    echo Usage: wave ^<path\file.sv^>
    exit /b 1
)

call "%~dp0development\environment.cmd" >nul
set "SRC=%~f1"
if not exist "%SRC%" exit /b 2
set "WD=%~dp1_work\%~n1"
set "WAVE_TCL=%~dp0wave.tcl"
set "WAVE_TCL=%WAVE_TCL:\=/%"
set "GTKWAVE=C:\iverilog\gtkwave\bin\gtkwave.exe"

if not exist "%WD%" mkdir "%WD%"
pushd "%WD%" || exit /b 2

echo ===== COMPILE =====
call xvlog -sv -L uvm "%SRC%"
if errorlevel 1 goto :failed

echo ===== ELABORATE =====
call xelab Top -L uvm -s snap -debug typical
if errorlevel 1 goto :failed

echo ===== VCD =====
call xsim snap -tclbatch "%WAVE_TCL%" >nul 2>&1
set "RUN_RC=%ERRORLEVEL%"
echo ===== YOUR UVM MESSAGES =====
if exist "xsim.log" (
    powershell -NoProfile -Command "Get-Content -LiteralPath 'xsim.log' | Where-Object { $_ -match 'uvm_test_top' } | ForEach-Object { $_ -replace '^.*[\\/]', '' }"
    findstr /B /C:"Error:" "xsim.log"
    echo ===== UVM COUNTS =====
    findstr /B /C:"UVM_INFO :" /C:"UVM_WARNING :" /C:"UVM_ERROR :" /C:"UVM_FATAL :" "xsim.log"
)
if not "%RUN_RC%"=="0" goto :failed
if not exist "wave.vcd" goto :no_wave

echo ===== GTKWave =====
if /I "%~2"=="--no-gui" goto :end
start "" "%GTKWAVE%" "wave.vcd"
goto :end

:no_wave
echo ERROR: wave.vcd was not created.
goto :failed

:end
popd
endlocal
exit /b 0
:failed
popd
exit /b 1
