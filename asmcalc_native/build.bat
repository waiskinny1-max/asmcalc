@echo off
setlocal
if not exist build mkdir build
echo [asmcalc] building Windows GUI from src\win\main.S
gcc src\win\main.S -o build\asmcalc.exe -mwindows -luser32 -lgdi32
if errorlevel 1 exit /b %errorlevel%
echo [asmcalc] built build\asmcalc.exe
