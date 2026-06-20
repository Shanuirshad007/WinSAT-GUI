@echo off
REM Launch the WinSAT GUI elevated (winsat needs admin) with no console window.
powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command ^
  "Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-STA','-File','\"%~dp0WinSAT-GUI.ps1\"'"
