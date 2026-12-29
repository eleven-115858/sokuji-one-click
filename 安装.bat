@echo off
title 一键同传 · 安装
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0安装.ps1" %*
pause
