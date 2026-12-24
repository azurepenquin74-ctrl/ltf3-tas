@echo off
setlocal
cd /d "%~dp0"
echo LTF3 TAS (Beta) launcher
echo -------------------------
echo This will start the local server if needed, open the page, and the page will auto-load the beta modded SWF / connect the bridge.
echo.
set /p GO=Press Enter to continue (or type Q to quit): 
if /I "%GO%"=="Q" exit /b 0

powershell -NoProfile -Command "try { $r=Invoke-WebRequest -UseBasicParsing http://127.0.0.1:8788/api/health -TimeoutSec 1; if($r.StatusCode -eq 200){ exit 0 } } catch { exit 1 }" >nul 2>nul
if %errorlevel%==0 (
  echo Server already running.
  start "" http://127.0.0.1:8788/
  exit /b 0
)

echo Starting server...
start "ltf3-tas-beta server" cmd /k "%~dp0start-server.cmd"
powershell -NoProfile -Command "for($i=0;$i -lt 40;$i++){ try { $r=Invoke-WebRequest -UseBasicParsing http://127.0.0.1:8788/api/health -TimeoutSec 1; if($r.StatusCode -eq 200){ Start-Process 'http://127.0.0.1:8788/'; exit 0 } } catch {}; Start-Sleep -Milliseconds 500 }; Start-Process 'http://127.0.0.1:8788/'"
