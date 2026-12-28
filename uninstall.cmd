@echo off
chcp 936 >nul
setlocal EnableExtensions
title Steel Wolverines 汉化补丁 v1.0.6 卸载

rem 注意：本脚本使用 GBK/CP936 编码和 CRLF 换行，请勿改为 UTF-8 或 LF。
set "LOC=%APPDATA%\Godot\app_userdata\Steel Wolverines- Modern Armored Combat\locale"
set "PO=%LOC%\zh.po"
set "BAK=%LOC%\zh.po.bak"

echo 正在卸载 Steel Wolverines 简体中文补丁...
set "RUNTIME_RC=1"
if not exist "%~dp0patch_runtime.ps1" goto :no_runtime_script
if not exist "%~dp0payload\manifest.json" goto :no_runtime_script
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0patch_runtime.ps1" -Mode Uninstall -LocaleDir "%LOC%"
set "RUNTIME_RC=%ERRORLEVEL%"
if not "%RUNTIME_RC%"=="0" goto :runtime_failed
goto :runtime_ok
:no_runtime_script
echo [错误] 补丁包不完整：缺少 patch_runtime.ps1 或 payload\manifest.json。
:runtime_failed
echo.
echo [错误] 运行时 PCK 未能回退（返回码 %RUNTIME_RC%）。
echo 为避免留下不匹配的 PCK 与语言文件，本次没有删除或还原语言文件，也没有改动装备数据。
echo 若上方提示游戏正在运行，请关闭游戏后重新运行 uninstall.cmd。
echo 若提示文件不匹配或备份校验失败，请不要手动截断 PCK；可保留现场后用 Steam 验证游戏文件完整性。
pause
exit /b %RUNTIME_RC%
:runtime_ok
echo 运行时增强已回退为校验通过的原版 PCK。
set "VEH_RC=0"
if exist "%~dp0patch_vehicles.ps1" goto :call_vehicles
goto :after_vehicles
:call_vehicles
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0patch_vehicles.ps1" -Mode Uninstall -LocaleDir "%LOC%"
set "VEH_RC=%ERRORLEVEL%"
:after_vehicles
if not "%VEH_RC%"=="0" echo [警告] 磨损装备显示兼容补丁回退返回错误码 %VEH_RC%，详见上方警告。
if not exist "%LOC%" goto :no_loc
if exist "%BAK%" goto :restore
if not exist "%PO%" goto :no_po
del /F /Q "%PO%" >nul 2>nul
if exist "%PO%" goto :err_delete
echo 已移除安装的 zh.po，游戏将回退英文。
goto :hint
:restore
copy /Y /B "%BAK%" "%PO%" >nul
if errorlevel 1 goto :err_restore
del /F /Q "%BAK%" >nul 2>nul
if exist "%BAK%" echo [警告] 已还原 zh.po，但旧备份 zh.po.bak 未能删除，可手动删除。
echo 已还原安装前的 zh.po。
goto :hint
:no_loc
echo 未找到游戏语言目录，补丁可能尚未安装。
goto :hint
:no_po
echo 未发现已安装的 zh.po，无需移除。
goto :hint
:hint
echo 中文字体文件保留在语言目录中，不影响英文游戏；如需清理可手动删除 zh.otf 与 zh-bold.otf。
echo 如需完全回到英文，请在游戏内 Options - Language 切回 English。
echo 原版完整备份（若存在）保留在语言目录的 compat-backup 中，不会自动删除。
echo.
if not "%VEH_RC%"=="0" goto :partial_fail
pause
exit /b 0
:partial_fail
echo [警告] PCK 与语言文件已回退，但装备显示数据未能确认恢复，请查看上方警告。
pause
exit /b 1
:err_delete
echo.
echo [错误] 无法删除 zh.po。请确认游戏已关闭，并检查文件是否被其他程序占用。
echo.
pause
exit /b 1
:err_restore
echo.
echo [错误] 无法从 zh.po.bak 还原 zh.po，备份文件和当前 zh.po 均未改动。
echo 请确认游戏已关闭，并检查 %LOC% 的写入权限后重试。
echo.
pause
exit /b 1
