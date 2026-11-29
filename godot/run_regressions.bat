@echo off
setlocal
cd /d "%~dp0"
if not defined GODOT_BIN set "GODOT_BIN=D:\zgcv2\.tools\godot-4.7.2-stable\Godot_v4.7.2-stable_win64.exe"
if not defined GODOT_PLUGIN_ROOT set "GODOT_PLUGIN_ROOT=C:\Users\FLY\AppData\Roaming\kimi-desktop\daimon-share\daimon\runtime\kimi-code\home\plugins\managed\godot"
python "tests\run_all_regressions.py" %*
set "TEST_EXIT=%ERRORLEVEL%"
echo.
if "%TEST_EXIT%"=="0" (
  echo All Godot regressions passed.
) else (
  echo Regression suite failed. See artifacts\regression-report.json.
)
if /I not "%ZGC_TEST_NO_PAUSE%"=="1" pause
exit /b %TEST_EXIT%
