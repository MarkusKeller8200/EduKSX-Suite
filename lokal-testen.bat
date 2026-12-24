@echo off
rem EduKSX-Suite auf dem eigenen Rechner ausprobieren (Windows, Docker Desktop). Doppelklick genuegt.
rem   lokal-testen.bat          bauen, installieren, starten: http://eduksx.localhost:8480
rem   lokal-testen.bat stop     anhalten, Daten bleiben
rem Nur erfundene Daten eingeben.
setlocal
chcp 65001 >nul
cd /d "%~dp0"
set "LOKAL=docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v eduksx-lokal:/var/lib/docker/volumes/eduksx-lokal/_data eduksx-suite-lokal"

docker info >nul 2>nul
if errorlevel 1 echo [Fehler] Docker laeuft nicht. Bitte Docker Desktop starten und nochmals versuchen.& goto :fehler

if not "%~1"=="" if /i not "%~1"=="start" %LOKAL% %* & goto :eof

echo Paket bauen (beim ersten Mal einige Minuten) ...
docker build -f lokal/Dockerfile -t eduksx-suite-lokal .
if errorlevel 1 goto :fehler
%LOKAL% start
if errorlevel 1 goto :fehler
%LOKAL% passwort > einmalpasswort.txt
if errorlevel 1 goto :fehler

echo.
echo Testanwendung: http://eduksx.localhost:8480
echo Zugangsdaten:  %CD%\einmalpasswort.txt
if not defined EDUKSX_OHNE_BROWSER start "" http://eduksx.localhost:8480
if not defined EDUKSX_OHNE_BROWSER pause
exit /b 0

:fehler
if not defined EDUKSX_OHNE_BROWSER pause
exit /b 1
