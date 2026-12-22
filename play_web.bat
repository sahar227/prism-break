@echo off
rem Plays the browser build at http://localhost:8060 (needs Python).
python "%~dp0tools\web_serve.py" --open
pause
