@echo off
setlocal EnableExtensions EnableDelayedExpansion

:: ==================================================
:: TOOL INFO
:: ==================================================
set "TOOL_NAME=Bluetooth Audio Toolkit"
set "VERSION=v1.0.0"
set "AUTHOR=@power0matin"

title %TOOL_NAME% %VERSION% - %AUTHOR%

:: ==================================================
:: ENABLE ANSI (SAFE + FALLBACK)
:: ==================================================
reg add HKCU\Console /v VirtualTerminalLevel /t REG_DWORD /d 1 /f >nul 2>&1

for /f %%A in ('echo prompt $E ^| cmd') do set "ESC=%%A"

set "ANSI=1"
if "%ESC%"=="" set "ANSI=0"

set "GREEN=%ESC%[32m"
set "RED=%ESC%[31m"
set "YELLOW=%ESC%[33m"
set "CYAN=%ESC%[36m"
set "RESET=%ESC%[0m"

:: ==================================================
:: LOG FILE
:: ==================================================
set "LOGFILE=%~dp0bt_toolkit.log"
set "BT_BACKUP_FILE=%~dp0bt_toolkit_registry_backup.json"

goto init

:: ==================================================
:: INIT
:: ==================================================
:init
net session >nul 2>&1
if %errorlevel% neq 0 (
    cls
    echo ============================================
    echo   %TOOL_NAME% %VERSION%
    echo ============================================
    echo.
    echo [ERROR] Administrator privileges required
    echo.
    pause
    goto exit_safe
)

goto menu

:: ==================================================
:: LOG SYSTEM
:: ==================================================
:log
echo [%date% %time%] %*>>"%LOGFILE%"
goto :eof

:: ==================================================
:: LOADING ANIMATION (STABLE)
:: ==================================================
:loading
for /l %%i in (1,1,3) do (
    <nul set /p="Processing"
    timeout /t 1 >nul
    echo .
)
goto :eof

:: ==================================================
:: SAFE REG ADD
:: ==================================================
:safe_add
reg add %* >nul 2>&1

if %errorlevel% neq 0 (
    call :log ERROR ADD %*
    if "%ANSI%"=="1" (
        echo %RED%[FAILED]%RESET% %*
    ) else (
        echo [FAILED] %*
    )
) else (
    call :log SUCCESS ADD %*
    if "%ANSI%"=="1" (
        echo %GREEN%[SUCCESS]%RESET% %*
    ) else (
        echo [SUCCESS] %*
    )
)

goto :eof

:: ==================================================
:: SAFE REG DELETE
:: ==================================================
:safe_del
reg delete %* >nul 2>&1

if %errorlevel% neq 0 (
    call :log WARN DEL %*
    if "%ANSI%"=="1" (
        echo %YELLOW%[WARN]%RESET% %*
    ) else (
        echo [WARN] %*
    )
) else (
    call :log SUCCESS DEL %*
    if "%ANSI%"=="1" (
        echo %GREEN%[SUCCESS]%RESET% %*
    ) else (
        echo [SUCCESS] %*
    )
)

goto :eof

:: ==================================================
:: SNAPSHOT / RESTORE ONLY THE REGISTRY VALUES THIS TOOL MANAGES
:: ==================================================
:backup_values
if exist "%BT_BACKUP_FILE%" goto :eof
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $specs=@(@{Path='SYSTEM\CurrentControlSet\Services\BthHfEnum\Parameters';Name='DisableHfp'},@{Path='SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters';Name='EnableAAC'},@{Path='SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters';Name='MaxSupportedBitpool'},@{Path='SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters';Name='MinSupportedBitpool'}); $rows=foreach($s in $specs){$k=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($s.Path,$false); if($null -eq $k){[pscustomobject]@{Path=$s.Path;Name=$s.Name;Exists=$false;Kind='';Value=$null}}else{try{$names=$k.GetValueNames(); if($names -contains $s.Name){[pscustomobject]@{Path=$s.Path;Name=$s.Name;Exists=$true;Kind=$k.GetValueKind($s.Name).ToString();Value=$k.GetValue($s.Name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)}}else{[pscustomobject]@{Path=$s.Path;Name=$s.Name;Exists=$false;Kind='';Value=$null}}}finally{$k.Close()}}}; $tmp=$env:BT_BACKUP_FILE+'.tmp'; ConvertTo-Json -InputObject @($rows) -Depth 5 | Set-Content -LiteralPath $tmp -Encoding UTF8; Move-Item -LiteralPath $tmp -Destination $env:BT_BACKUP_FILE -Force"
if errorlevel 1 (
    call :log ERROR REGISTRY_BACKUP
    echo [FAILED] Could not snapshot original registry values. No settings were changed.
    exit /b 1
)
call :log SUCCESS REGISTRY_BACKUP
goto :eof

:restore_values
if not exist "%BT_BACKUP_FILE%" (
    echo [WARN] No original registry snapshot exists. Registry values were left unchanged.
    call :log WARN NO_REGISTRY_BACKUP
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $rows=Get-Content -LiteralPath $env:BT_BACKUP_FILE -Raw | ConvertFrom-Json; foreach($r in $rows){$k=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey([string]$r.Path,$true); if($null -eq $k){$k=[Microsoft.Win32.Registry]::LocalMachine.CreateSubKey([string]$r.Path)}; if($null -eq $k){throw ('Cannot open registry key: '+$r.Path)}; try{if($r.Exists){$kind=[Enum]::Parse([Microsoft.Win32.RegistryValueKind],[string]$r.Kind); $value=$r.Value; switch([string]$r.Kind){'DWord'{$value=[int]$r.Value};'QWord'{$value=[long]$r.Value};'Binary'{$value=[byte[]]$r.Value};'MultiString'{$value=[string[]]$r.Value};default{$value=[string]$r.Value}}; $k.SetValue([string]$r.Name,$value,$kind)}else{$k.DeleteValue([string]$r.Name,$false)}}finally{$k.Close()}}"
if errorlevel 1 (
    call :log ERROR REGISTRY_RESTORE
    echo [FAILED] Registry restore failed. The backup file was kept for recovery.
    exit /b 1
)
del /q "%BT_BACKUP_FILE%" "%BT_BACKUP_FILE%.tmp" >nul 2>&1
call :log SUCCESS REGISTRY_RESTORE
echo Original managed registry values restored.
goto :eof

:: ==================================================
:: MENU
:: ==================================================
:menu
cls
echo ============================================
echo   %TOOL_NAME% %VERSION%
echo   Author: %AUTHOR%
echo ============================================
echo.
echo [1] Full Optimization (Best Quality)
echo [2] Enable AAC Only
echo [3] Force SBC Mode
echo [4] Reset to Default
echo [0] Exit
echo.
set /p choice=Select option: 

if "%choice%"=="1" goto opt
if "%choice%"=="2" goto aac
if "%choice%"=="3" goto sbc
if "%choice%"=="4" goto reset
if "%choice%"=="0" goto exit_safe

echo Invalid input
timeout /t 1 >nul
goto menu

:: ==================================================
:: FULL OPTIMIZATION
:: ==================================================
:opt
cls
echo Applying FULL optimization...
call :log START OPT

call :loading
call :backup_values
if errorlevel 1 goto menu

call :safe_add "HKLM\SYSTEM\CurrentControlSet\Services\BthHfEnum\Parameters" /v DisableHfp /t REG_DWORD /d 1 /f
call :safe_add "HKLM\SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters" /v EnableAAC /t REG_DWORD /d 1 /f
call :safe_add "HKLM\SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters" /v MaxSupportedBitpool /t REG_DWORD /d 53 /f
call :safe_add "HKLM\SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters" /v MinSupportedBitpool /t REG_DWORD /d 2 /f

echo.
echo ============================
echo Optimization Completed
echo ============================
call :log DONE OPT
pause
goto menu

:: ==================================================
:: AAC MODE
:: ==================================================
:aac
cls
echo Enabling AAC...
call :backup_values
if errorlevel 1 goto menu
call :safe_add "HKLM\SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters" /v EnableAAC /t REG_DWORD /d 1 /f
pause
goto menu

:: ==================================================
:: SBC MODE
:: ==================================================
:sbc
cls
echo Forcing SBC Mode...
call :backup_values
if errorlevel 1 goto menu
call :safe_add "HKLM\SYSTEM\CurrentControlSet\Services\BthA2dp\Parameters" /v EnableAAC /t REG_DWORD /d 0 /f
pause
goto menu

:: ==================================================
:: RESET
:: ==================================================
:reset
cls
echo Restoring original managed registry values...
call :loading
call :restore_values
if errorlevel 1 (
    pause
    goto menu
)

echo.
echo Reset Completed
pause
goto menu

:: ==================================================
:: EXIT
:: ==================================================
:exit_safe
endlocal
exit /b 0