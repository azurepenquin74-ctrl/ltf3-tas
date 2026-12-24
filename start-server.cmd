@echo off
cd /d "%~dp0"
:loop
echo Starting ltf3-tas-beta server on http://127.0.0.1:8788/ ...
node server.js
echo Server exited (%errorlevel%). Restarting in 2 seconds...
timeout /t 2 /nobreak >nul
goto loop
