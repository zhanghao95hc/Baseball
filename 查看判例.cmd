@echo off
setlocal
chcp 65001 >nul
call "%~dp0启动球场.cmd" res://review.tscn %*
