@echo off
rem Lanzador Windows para script teclado (delega en el .ps1 de esta carpeta)
setlocal
powershell -ExecutionPolicy Bypass -File "%~dp0script-teclado.ps1" %*
exit /b %ERRORLEVEL%
