@echo off
title 一键同传
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0一键同传.ps1" %*
pause
