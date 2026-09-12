@echo off
setlocal enabledelayedexpansion
title Windows Defender Remover

:: Check for administrator privileges
fltmc >nul 2>&1
if errorlevel 1 (
    echo This script must be run with Administrator privileges
    pause & exit /b 1
)

:: Go to script's directory
cd /d "%~dp0"

:: Kill processes that may interfere
taskkill /f /im smartscreen.exe >nul 2>&1
taskkill /f /im SecHealthUI.exe >nul 2>&1

:: Display menu
:main
cls
echo.
echo                                                 \\!//
echo                                                 (o o)
echo              -------------------------------oOOo-(_)-oOOo-------------------------------
echo                                       Windows Defender Remover
echo              ---------------------------------------------------------------------------
echo.
echo    [1] Remove Windows Defender Antivirus + Windows Security App
echo    [2] Remove Windows Defender Antivirus App (keeps Windows Security App, it will be back if you update)
echo    [3] Remove Defender Files (if you removed antivirus first)
echo    [4] Verify that Windows Defender has been successfully removed
echo    [0] Exit
echo.
echo              ---------------------------------------------------------------------------

echo. & set "choice=" & set /p choice="Select an option: "
if "%choice%"=="1" goto remove_defender
if "%choice%"=="2" goto remove_antivirus
if "%choice%"=="3" goto remove_defender_files
if "%choice%"=="4" goto verify_defender
if "%choice%"=="0" exit /b

echo. & echo [ERROR] Invalid selection. Please choose a valid option between (0-4)
pause & goto main

:REMOVE_DEFENDER_FILES
echo. & echo Removing Defender files
start /wait "" "script\PowerRun.exe" /TI /SW:0 "script\files_removal.bat"
call :GO & exit /b

:REMOVE_DEFENDER
echo. & echo Removing Windows Security UWP App
start /wait "" "script\PowerRun.exe" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "script\RemoveSecHealthApp.ps1"

echo Unregister Windows Defender Security Components
for /r "script\Remove_defender" %%f in (*.reg) do (
    start /wait "" "script\PowerRun.exe" /TI /SW:0 regedit.exe /s "%%f"
)

for /r "script\Remove_SecurityComp" %%f in (*.reg) do (
    start /wait "" "script\PowerRun.exe" /TI /SW:0 regedit.exe /s "%%f"
)

echo Removing SmartScreen files
set "smartscreenFiles=%windir%\System32\smartscreen.exe %windir%\System32\smartscreen.dll %windir%\System32\smartscreenps.dll"
for %%f in (%smartscreenFiles%) do (
    if exist "%%f" (
        "script\PowerRun.exe" /TI /SW:0 cmd.exe /c del /f /q /a "%%f" >nul 2>&1
    )
)

call :restart
call :go
if errorlevel 2 (goto main) else (exit /b)

:remove_antivirus
echo. & echo Removing Windows Defender Antivirus Components
for /r "script\Remove_defender" %%f in (*.reg) do (
    start /wait "" "script\PowerRun.exe" /TI /SW:0 regedit.exe /s "%%f"
)

call :restart
call :go
if errorlevel 2 (goto main) else (exit /b)
cls
set /a OK=0
set /a WARN=0
set /a KO=0

call :section "1) Leftover folders removed"
call :check_folder_missing "%ProgramData%\Microsoft\Windows Defender" "ProgramData\Microsoft\Windows Defender"
call :check_folder_missing "%ProgramFiles%\Windows Defender" "Program Files\Windows Defender"
call :check_folder_missing "%ProgramFiles(x86)%\Windows Defender" "Program Files (x86)\Windows Defender"
call :check_folder_missing "%ProgramFiles%\Windows Defender Advanced Threat Protection" "Program Files\Windows Defender Advanced Threat Protection"

call :section "2) Leftover files removed"
call :check_files_missing "%windir%\System32\smartscreen.exe" "SmartScreen EXE"
call :check_files_missing "%windir%\System32\smartscreen.dll" "SmartScreen DLL"
call :check_files_missing "%windir%\System32\smartscreenps.dll" "SmartScreen PS DLL"

call :section "3) Services / drivers the tool is supposed to remove"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\WinDefend" "WinDefend service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\WdFilter" "WdFilter driver"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\WdBoot" "WdBoot driver"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\WdNisSvc" "WdNisSvc service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\WdNisDrv" "WdNisDrv driver"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\wscsvc" "wscsvc service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\SecurityHealthService" "SecurityHealthService"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\SgrmBroker" "SgrmBroker service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\SgrmAgent" "SgrmAgent service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\MsSecCore" "MsSecCore service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\MsSecFlt" "MsSecFlt driver"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\MsSecWfp" "MsSecWfp service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\webthreatdefsvc" "webthreatdefsvc service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\webthreatdefusersvc" "webthreatdefusersvc service"
call :check_reg_missing "HKLM\SYSTEM\CurrentControlSet\Services\whesvc" "whesvc service"

call :section "4) Windows Security App (SecHealthUI)"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$a = Get-AppxPackage -AllUsers *SecHealthUI* -ErrorAction SilentlyContinue; $p = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue; $found = $false; foreach ($item in $p) { if ($item.PackageName -like '*SecHealthUI*') { $found = $true } }; if (($null -ne $a) -or $found) { exit 1 } else { exit 0 }"
if errorlevel 1 (
    call :ko "SecHealthUI is still present"
) else (
    call :ok "SecHealthUI is absent"
)

call :section "5) Windows Defender scheduled tasks"
powershell -NoProfile -ExecutionPolicy Bypass -Command "if (Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\*' -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }"
if errorlevel 1 (
    call :warn "Windows Defender scheduled tasks are still present"
) else (
    call :ok "No Windows Defender scheduled tasks found"
)

call :section "6) Consistency checks (WARN if they do not match)"
call :check_reg_contains_warn "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" "SettingsPageVisibility" "hide:windowsdefender;" "Windows Security page is hidden"
call :check_reg_contains_warn "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer" "SmartScreenEnabled" "off" "Explorer SmartScreen is set to off"
call :check_reg_contains_warn "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "EnableSmartScreen" "0x0" "EnableSmartScreen = 0"
call :check_reg_contains_warn "HKLM\SOFTWARE\Microsoft\Windows Security Health\Platform" "Registered" "0x0" "Windows Security Health Registered = 0"
call :check_reg_contains_warn "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender" "DisableAntiSpyware" "0x1" "DisableAntiSpyware = 1"
call :check_reg_contains_warn "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection" "DisableRealtimeMonitoring" "0x1" "DisableRealtimeMonitoring = 1"
call :check_reg_contains_warn "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet" "SpynetReporting" "0x0" "SpynetReporting = 0"

echo.
echo =========================================================
echo                         SUMMARY
echo =========================================================
echo [REMOVED]   : %OK%
echo [PRESENT]   : %KO%
echo [WARN]      : %WARN%

if %KO% equ 0 (
    if %WARN% equ 0 (
        echo FINAL RESULT: everything appears to have been removed correctly
    ) else (
        echo FINAL RESULT: removal was probably successful, but some secondary checks should be reviewed
    )
) else (
    echo FINAL RESULT: something still appears to be present or not fully removed
)

call :go & goto main



:: -------------------------------------------------------------<FUNCTIONS>-------------------------------------------------------------
:section
echo.
echo ---------------------------------------------------------
echo %~1
echo ---------------------------------------------------------
exit /b

:check_files_missing
call :check_folder_missing "%~1" "%~2"
exit /b

:check_folder_missing
if exist "%~1" (
    call :ko "%~2 PRESENT"
) else (
    call :ok "%~2 ABSENT"
)
exit /b

:check_reg_missing
reg query "%~1" >nul 2>&1
if errorlevel 1 (
    call :ok "%~2"
) else (
    call :ko "%~2"
)
exit /b

:check_reg_contains_warn
reg query "%~1" /v "%~2" 2>nul | findstr /I /C:"%~3" >nul
if errorlevel 1 (
    call :warn "%~4 not found / different than expected"
) else (
    call :ok "%~4"
)
exit /b

:ok
set /a OK+=1
echo [REMOVED]   %~1
exit /b

:ko
set /a KO+=1
echo [PRESENT]   %~1
exit /b

:warn
set /a WARN+=1
echo [WARN] %~1
exit /b

:restart
echo. & echo Restarting your device is necessary to apply changes
choice /C YN /N /M "Do you want to restart now? [Y/n]: "
if !errorlevel! equ 1 (
    echo Your device will restart after 5 seconds
    shutdown /r /t 5
    timeout /t 3 >nul
)
exit /b

:go
echo. & echo The operation is done.
pause & exit /b
