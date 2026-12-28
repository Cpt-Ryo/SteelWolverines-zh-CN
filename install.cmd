@echo off
chcp 936 >nul
setlocal EnableExtensions
title Steel Wolverines 汉化补丁 v1.0.6 安装

rem 注意：本脚本使用 GBK/CP936 编码和 CRLF 换行，请勿改为 UTF-8 或 LF。
set "ROOT=%~dp0"
set "SRC=%ROOT%zh.po"
set "FONTS=%ROOT%fonts"
set "LOC=%APPDATA%\Godot\app_userdata\Steel Wolverines- Modern Armored Combat\locale"
set "BAK=%LOC%\zh.po.bak"
set "LANGUAGE_ONLY="
if /I "%~1"=="--language-only" set "LANGUAGE_ONLY=1"

echo 正在安装 Steel Wolverines 简体中文润色版 v1.0.6...
if not exist "%SRC%" goto :err_src
if not exist "%FONTS%\zh.otf" goto :err_font_src
if not exist "%FONTS%\zh-bold.otf" goto :err_font_src
if not exist "%LOC%" mkdir "%LOC%" >nul 2>nul
if not exist "%LOC%" goto :err_dir

rem 保留首次安装前的 zh.po；重复运行或升级补丁时不覆盖这份备份。
if not exist "%LOC%\zh.po" goto :do_copy
if exist "%BAK%" goto :do_copy
call :make_backup
if errorlevel 1 goto :err_backup

:do_copy
copy /Y /B "%SRC%" "%LOC%\zh.po" >nul
if errorlevel 1 goto :err_copy

if exist "%LOC%\zh.otf" goto :check_bold
copy /Y /B "%FONTS%\zh.otf" "%LOC%\zh.otf" >nul
if errorlevel 1 goto :err_font
:check_bold
if exist "%LOC%\zh-bold.otf" goto :locale_done
copy /Y /B "%FONTS%\zh-bold.otf" "%LOC%\zh-bold.otf" >nul
if errorlevel 1 goto :err_font
goto :locale_done

:make_backup
rem 若现有 zh.po 与即将安装的文件完全相同，则不需要备份。
fc /b "%LOC%\zh.po" "%SRC%" >nul 2>nul
if not errorlevel 1 exit /b 0
copy /Y /B "%LOC%\zh.po" "%BAK%" >nul
if errorlevel 1 exit /b 1
echo 已将安装前的 zh.po 备份为 zh.po.bak。
exit /b 0

:locale_done
if defined LANGUAGE_ONLY goto :language_only_done

rem 磨损装备的显示兼容补丁。语言文件此时已经复制完成。
set "VEH_RC=0"
if not exist "%ROOT%patch_vehicles.ps1" goto :after_vehicles
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%ROOT%patch_vehicles.ps1" -Mode Install -LocaleDir "%LOC%"
set "VEH_RC=%ERRORLEVEL%"
:after_vehicles

rem v1.0.6：升级已安装的追加式补丁；追加 17 个已编译的本地化显示脚本。
set "RUNTIME_RC=1"
if not exist "%ROOT%patch_runtime.ps1" goto :missing_runtime
if not exist "%ROOT%payload\manifest.json" goto :missing_runtime
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%ROOT%patch_runtime.ps1" -Mode Install -LocaleDir "%LOC%"
set "RUNTIME_RC=%ERRORLEVEL%"
goto :runtime_done
:missing_runtime
echo [错误] 补丁包不完整：缺少 patch_runtime.ps1 或 payload\manifest.json。
:runtime_done
if "%RUNTIME_RC%"=="0" goto :runtime_ok
if "%RUNTIME_RC%"=="2" goto :runtime_skipped
echo.
echo [错误] 运行时增强安装失败，详细原因见上方警告。语言文件已经就位。
echo 安装器会保持原 PCK，或按撤消日志/完整备份恢复；如仍显示错误，请不要反复重试。
echo 可运行 uninstall.cmd 清理语言文件，再用 Steam 的“验证游戏文件完整性”恢复原版 PCK。
pause
exit /b 1
:runtime_skipped
echo.
echo 语言文件已经安装，但运行时 PCK 增强被跳过（返回码 %RUNTIME_RC%）。
echo 常见原因：游戏仍在运行，或当前 PCK 不是本补丁支持的 0.8.6.2 原版/旧汉化版本。
echo 请先关闭游戏；若为受支持的版本，重新运行 install.cmd 即可。若版本不符，请不要强改 PCK。
pause
exit /b 2
:runtime_ok
if not "%VEH_RC%"=="0" goto :vehicle_failed
echo.
echo 安装完成！简体中文语言文件、附加显示修正与追加式运行时润色均已就位。
echo 若游戏原本是 v1.0.1 或 v1.0.2 全量包，或已安装 v1.0.3、v1.0.4、v1.0.5 追加补丁，本版会先校验并回到原版，再完成升级；原版备份保留不删。
echo 游戏设置、存档、可执行文件均未修改。启动游戏后，请在 Options - Language 选择「简体中文」。
pause
exit /b 0
:vehicle_failed
echo.
echo [警告] 运行时润色已安装，但磨损装备显示兼容补丁返回错误码 %VEH_RC%。
echo 语言文件与运行时增强已就位。请查看上方警告；该附加修正可能在其它模组改动过数据文件时被跳过。
pause
exit /b 1
:language_only_done
echo.
echo 已按 --language-only 仅安装 zh.po 与中文字体。
echo 未修改运行时 PCK、备份、撤消日志或 GameData 中的装备数据。
echo 启动游戏后，请在 Options - Language 选择「简体中文」。
pause
exit /b 0
:err_src
echo.
echo [错误] 找不到补丁自带的 zh.po。
echo 请先将整个补丁文件夹完整解压，不要只复制 install.cmd。
goto :fail
:err_font_src
echo.
echo [错误] 找不到补丁自带的 fonts\zh.otf 或 fonts\zh-bold.otf。
echo 请先将整个补丁文件夹完整解压。
goto :fail
:err_dir
echo.
echo [错误] 无法创建游戏语言目录：
echo %LOC%
echo 请检查 APPDATA 是否可写，或关闭阻止写入的安全软件后重试。
goto :fail
:err_backup
echo.
echo [错误] 备份原有 zh.po 失败，尚未覆盖现有文件。
echo 请检查磁盘空间以及 %LOC% 的写入权限后重试。
goto :fail
:err_copy
echo.
echo [错误] 复制 zh.po 失败。请确认游戏已关闭，且磁盘空间和目录权限正常。
goto :fail
:err_font
echo.
echo [错误] 中文字体复制失败。请确认游戏已关闭，并检查磁盘空间和目录权限。
goto :fail
:fail
echo.
echo 安装未完成，请根据上面的提示处理后重试。
echo.
pause
exit /b 1
