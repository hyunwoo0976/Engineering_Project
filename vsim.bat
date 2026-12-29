@echo off
chcp 65001 >nul
setlocal
if "%~2"=="" ( echo Usage: vsim ^<path\file.sv^> ^<top_module^>  &  exit /b 1 )
call "%~dp0development\environment.cmd" >nul
set "SRC=%~f1"
if not exist "%SRC%" exit /b 2
set "WD=%~dp1_work\%~n1"
if not exist "%WD%" mkdir "%WD%"
pushd "%WD%" || exit /b 2
echo ===== COMPILE =====
call xvlog -sv "%SRC%"
if errorlevel 1 goto :failed
echo ===== ELABORATE =====
call xelab %2 -s snap
if errorlevel 1 goto :failed
echo ===== RUN =====
call xsim snap -R
if errorlevel 1 goto :failed
:end
popd
endlocal
exit /b 0
:failed
popd
exit /b 1
