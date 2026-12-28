@echo off
setlocal
cd /d "%~dp0"
chcp 65001 >nul
where py >nul 2>&1
if errorlevel 1 (
    python -X utf8 dev.py menu
) else (
    py -3 -X utf8 dev.py menu
)
if errorlevel 1 pause
