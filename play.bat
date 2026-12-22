@echo off
rem Starts PRISM BREAK. Edit GODOT if your Godot lives elsewhere.
if not defined GODOT set "GODOT=D:\Programs\Godot\Godot_v4.8-stable_win64_console.exe"
start "" "%GODOT%" --path "%~dp0."
