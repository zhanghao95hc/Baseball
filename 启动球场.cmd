@echo off
setlocal
set "ENGINE=E:\Godot_v471\Godot_v4.7.1-stable_win64.exe"
if exist "%ENGINE%" goto launch
set "ENGINE=%GODOT4%"
if defined ENGINE if exist "%ENGINE%" goto launch
set "ENGINE="
for %%G in (Godot_v4.7.1-stable_win64.exe godot4.exe godot.exe) do if not defined ENGINE if not "%%~$PATH:G"=="" set "ENGINE=%%~$PATH:G"
if defined ENGINE goto launch
echo Godot 4.7.1 is required. Set GODOT4 to the full path of the Godot executable.
pause
exit /b 1
:launch
start "" "%ENGINE%" --path "%~dp0." %*
