@echo off
rem Doppio clic dopo ogni modifica a Progetti o Immagini: rigenera tutti i visual-<progetto>.html
echo Aggiorno i progetti...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_motore\aggiorna-progetti.ps1"
echo.
pause
