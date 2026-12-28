@echo off
setlocal EnableDelayedExpansion
title Windows Defender Remover

:: Admin rights check and elevation
fltmc >nul 2>&1
if errorlevel 1 (
    echo This script must be run with Administrator privileges
    echo Attempting to run it as an administrator
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    if errorlevel 1 (
        echo Failed to run as administrator
        pause
        exit /b 1
    )
    exit /b 0
)

cd /d "%~dp0"

:: Kill processes that may interfere
taskkill /F /IM smartscreen.exe >nul 2>&1

:: Main menu
:Menu
cls
echo ------ Windows Defender Remover ------
echo.
echo [1] Remove Windows Defender Antivirus
echo [2] Remove Windows Defender Files
echo [3] Verify
echo [3] Exit

echo. & call :PROCESS_CHECK
echo. & set "choice=" & set /p "choice=Select an option (1/2/3): "
if "!choice!"=="0" goto exit /b
if "!choice!"=="1" goto REMOVE_DEFENDER
if "!choice!"=="2" goto REMOVE_FILES
if "!choice!"=="3" goto VERIFY

echo. & echo Invalid choice. Please enter 1, 2, or 3.
pause & goto Menu

:: Process check subroutine
:PROCESS_CHECK
set "found=0"
for %%P in (MsMpEng.exe NisSrv.exe SecurityHealthService.exe) do (
    tasklist /FI "IMAGENAME eq %%P" /NH 2>nul | find /i "%%P" >nul
    if not errorlevel 1 set "found=1"
)

if !found!==1 (
    echo [NOTICE] Defender-related processes detected:
    for /f "tokens=1,2 delims=," %%a in ('tasklist /FI "IMAGENAME eq MsMpEng.exe" /NH /FO CSV 2^>nul ^| find /i "MsMpEng.exe"') do (
        echo   %%~a - PID %%~b
    )
    for /f "tokens=1,2 delims=," %%a in ('tasklist /FI "IMAGENAME eq NisSrv.exe" /NH /FO CSV 2^>nul ^| find /i "NisSrv.exe"') do (
        echo   %%~a - PID %%~b
    )
    for /f "tokens=1,2 delims=," %%a in ('tasklist /FI "IMAGENAME eq SecurityHealthService.exe" /NH /FO CSV 2^>nul ^| find /i "SecurityHealthService.exe"') do (
        echo   %%~a - PID %%~b
    )
) else (
    echo Defender process check: no core Defender process detected at startup
)
goto :eof

:: Remove Windows Defender + Windows Security App
:REMOVE_DEFENDER
cls
set "confirm=N" & set /p "confirm=Are you sure you want to remove Windows Defender Antivirus? This action cannot be undone [y/N]: "
if /i not "%confirm%"=="Y" (
    echo. & echo Removal cancelled.
    pause & exit /b
)

echo. & echo Removing Windows Security UWP App
start /wait "" "%~dp0Files\PowerRun.exe" /SW:0 powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Files\RemoveSecHealthApp.ps1"

echo. & echo Unregistering Windows Defender registry components
call :IMPORT_REGISTRY "%~dp0Files\RemoveDefender"
call :IMPORT_REGISTRY "%~dp0Files\RemoveSecurityComp"

echo. & echo Removing SmartScreen files
call :REMOVE_FILE "%SystemRoot%\System32\smartscreen.exe"
call :REMOVE_FILE "%SystemRoot%\System32\smartscreen.dll"
call :REMOVE_FILE "%SystemRoot%\System32\smartscreenps.dll"

echo. & set "restart=Y" & set /p "restart=Restart Windows now to apply changes? [Y/n]: "
if /i "%restart%"=="Y" (
    echo. & echo Restarting Windows in 10 seconds
    shutdown /r /f /t 10
    timeout /t 3 /nobreak >nul
    exit /b
) else (
    echo. & echo Restart skipped. Please restart manually later to apply changes.
    pause & goto Menu
)

:: Remove Defender Files
:REMOVE_FILES
cls
set "confirm=N" & set /p "confirm=Are you sure you want to remove Windows Defender files? [y/N]: "
if /i not "%confirm%"=="Y" (
    echo. & echo Removal cancelled.
    pause & exit /b
)

echo.
call :REMOVE_FOLDER "C:\ProgramData\Microsoft\Windows Defender"
call :REMOVE_FOLDER "C:\Program Files\Windows Defender"
call :REMOVE_FOLDER "C:\Program Files (x86)\Windows Defender"
call :REMOVE_FOLDER "C:\Program Files\Windows Defender Advanced Threat Protection"

echo. & echo A restart is recommended after the file operation
pause & goto Menu

:: Verify
:VERIFY
cls
set /a OK=0
set /a WARN=0
set /a KO=0
call :SECTION "1) Leftover folders removed by S"
call :CHECK_FOLDER_MISSING "C:\ProgramData\Microsoft\Windows Defender" "ProgramData\Microsoft\Windows Defender"
call :CHECK_FOLDER_MISSING "C:\Program Files\Windows Defender" "Program Files\Windows Defender"
call :CHECK_FOLDER_MISSING "C:\Program Files (x86)\Windows Defender" "Program Files (x86)\Windows Defender"
call :CHECK_FOLDER_MISSING "C:\Program Files\Windows Defender Advanced Threat Protection" "Program Files\Windows Defender Advanced Threat Protection"

call :SECTION "2) Services / drivers the tool is supposed to remove"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\WinDefend" "WinDefend service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\WdFilter" "WdFilter driver"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\WdBoot" "WdBoot driver"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\WdNisSvc" "WdNisSvc service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\WdNisDrv" "WdNisDrv driver"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\wscsvc" "wscsvc service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\SecurityHealthService" "SecurityHealthService"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\SgrmBroker" "SgrmBroker service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\SgrmAgent" "SgrmAgent service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\MsSecCore" "MsSecCore service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\MsSecFlt" "MsSecFlt driver"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\MsSecWfp" "MsSecWfp service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\webthreatdefsvc" "webthreatdefsvc service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\webthreatdefusersvc" "webthreatdefusersvc service"
call :CHECK_REG_MISSING "HKLM\SYSTEM\CurrentControlSet\Services\whesvc" "whesvc service"

call :SECTION "3) Windows Security App (SecHealthUI)"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$a = Get-AppxPackage -AllUsers *SecHealthUI* -ErrorAction SilentlyContinue; $p = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue; $found = $false; foreach ($item in $p) { if ($item.PackageName -like '*SecHealthUI*') { $found = $true } }; if (($null -ne $a) -or $found) { exit 1 } else { exit 0 }"
if errorlevel 1 (
    call :KO "SecHealthUI is still present"
) else (
    call :OK "SecHealthUI is absent"
)

call :SECTION "4) Windows Defender scheduled tasks"
schtasks /query /fo list /v 2>nul | findstr /I /C:"\Microsoft\Windows\Windows Defender\" >nul
if errorlevel 1 (
    call :OK "No Windows Defender scheduled tasks found"
) else (
    call :WARN "Windows Defender scheduled tasks are still present"
)

call :SECTION "5) Consistency checks (WARN if they do not match)"
call :CHECK_REG_CONTAINS_WARN "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" "SettingsPageVisibility" "hide:windowsdefender;" "Windows Security page is hidden"
call :CHECK_REG_CONTAINS_WARN "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer" "SmartScreenEnabled" "off" "Explorer SmartScreen is set to off"
call :CHECK_REG_CONTAINS_WARN "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" "EnableSmartScreen" "0x0" "EnableSmartScreen = 0"
call :CHECK_REG_CONTAINS_WARN "HKLM\SOFTWARE\Microsoft\Windows Security Health\Platform" "Registered" "0x0" "Windows Security Health Registered = 0"
call :CHECK_REG_CONTAINS_WARN "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender" "DisableAntiSpyware" "0x1" "DisableAntiSpyware = 1"
call :CHECK_REG_CONTAINS_WARN "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection" "DisableRealtimeMonitoring" "0x1" "DisableRealtimeMonitoring = 1"
call :CHECK_REG_CONTAINS_WARN "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet" "SpynetReporting" "0x0" "SpynetReporting = 0"

echo.
echo =========================================================
echo                         SUMMARY
echo =========================================================
echo OK   : %OK%
echo WARN : %WARN%
echo KO   : %KO%

echo.
if %KO% equ 0 (
    if %WARN% equ 0 (
        echo FINAL RESULT: everything appears to have been removed correctly
    ) else (
        echo FINAL RESULT: removal was probably successful, but some secondary checks should be reviewed
    )
) else (
    echo FINAL RESULT: something still appears to be present or not fully removed
)

echo. & echo Verification finished
pause & goto Menu


:: -------------------------------------------------------------<FUNCTIONS>-------------------------------------------------------------
:: Import registry files from a folder
:IMPORT_REGISTRY
set "regDir=%~1"
if not exist "!regDir!\" goto :eof
for /r "!regDir!" %%f in (*.reg) do (
    echo  - Importing registry file: %%~nxf
    start /wait "" "%~dp0Files\PowerRun.exe" /SW:0 regedit.exe /s "%%f"
)
goto :eof

:: Remove protected folder
:REMOVE_FOLDER
set "removeFolder=%~1"
if not exist "!removeFolder!\" (
    echo  - [NOT FOUND] - skipping: !removeFolder!
    goto :eof
)

start /wait "" "%~dp0Files\PowerRun.exe" /SW:0 cmd.exe /c rd /s /q "!removeFolder!" >nul 2>&1
if exist "!removeFolder!\" (
    echo  - [FAILED TO FULLY REMOVE]: !removeFolder!
) else (
    echo  - [REMOVED]: !removeFolder!
)
goto :eof

:: Remove protected file
:REMOVE_FILE
set "removeFile=%~1"
if not exist "!removeFile!" (
    echo  - [NOT FOUND] - skipping: !removeFile!
    goto :eof
)

start /wait "" "%~dp0Files\PowerRun.exe" /SW:0 cmd.exe /c del /f /q /a "!removeFile!" >nul 2>&1
if exist "!removeFile!" (
    echo  - [FAILED TO REMOVE]: !removeFile!
) else (
    echo  - [REMOVED]: !removeFile!
)
goto :eof

:SECTION
echo.
echo ---------------------------------------------------------
echo %~1
echo ---------------------------------------------------------
exit /b

:CHECK_FOLDER_MISSING
set "checkFolder=%~1"
set "checkLabel=%~2"
if exist "!checkFolder!" (
    call :KO "!checkLabel! PRESENT"
) else (
    call :OK "!checkLabel! ABSENT"
)
exit /b

:CHECK_REG_MISSING
set "regPath=%~1"
set "regLabel=%~2"
reg query "!regPath!" >nul 2>&1
if errorlevel 1 (
    call :OK "!regLabel! ABSENT"
) else (
    call :KO "!regLabel! PRESENT"
)
exit /b

:CHECK_REG_CONTAINS_WARN
set "regPath=%~1"
set "regValue=%~2"
set "regExpected=%~3"
set "checkLabel=%~4"
reg query "!regPath!" /v "!regValue!" 2>nul | findstr /I /C:"!regExpected!" >nul
if errorlevel 1 (
    call :WARN "!checkLabel! not found / different than expected"
) else (
    call :OK "!checkLabel!"
)
exit /b

:OK
set /a OK+=1
echo [OK]   %~1
exit /b

:WARN
set /a WARN+=1
echo [WARN] %~1
exit /b

:KO
set /a KO+=1
echo [KO]   %~1
exit /b
