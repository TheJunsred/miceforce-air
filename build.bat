@echo off
REM Uso: set AIR_SDK=C:\AIRSDK  &&  build.bat [cpu|gpu|direct]
if "%AIR_SDK%"=="" (echo Define AIR_SDK con la ruta del Harman AIR SDK & exit /b 1)
set RENDER=%1
if "%RENDER%"=="" set RENDER=cpu
set PASS=miceforce123
cd /d "%~dp0"
if exist bin rmdir /s /q bin
mkdir bin
call "%AIR_SDK%\bin\amxmlc.bat" +configname=air -output bin\Loader.swf src\Main.as || exit /b 1
powershell -Command "(Get-Content application.xml) -replace '__RENDER__','%RENDER%' | Set-Content bin\application.xml"
xcopy /e /i /q icons bin\icons >nul
if not exist cert.p12 call "%AIR_SDK%\bin\adt.bat" -certificate -validityPeriod 25 -cn MiceForce 2048-RSA cert.p12 %PASS%
cd bin
call "%AIR_SDK%\bin\adt.bat" -package -target apk-captive-runtime -arch armv8 -storetype pkcs12 -keystore ..\cert.p12 -storepass %PASS% MiceForce.apk application.xml Loader.swf icons
echo Listo: bin\MiceForce.apk (render=%RENDER%)
