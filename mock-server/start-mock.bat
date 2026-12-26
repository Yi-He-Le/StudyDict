@echo off
cd /d "%~dp0"
title StudyDict Mock Server - port 3000
echo Starting StudyDict mock API on http://127.0.0.1:3000 ...
echo Keep this window open while the app is running.
echo.
node server.js
echo.
echo Mock server stopped. Press any key to close.
pause >nul
