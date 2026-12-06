#!/usr/bin/env bash
# Uso: AIR_SDK=/ruta/al/AIRSDK ./build.sh [cpu|gpu|direct]
set -e
: "${AIR_SDK:?Define AIR_SDK con la ruta del Harman AIR SDK}"
RENDER="${1:-cpu}"; PASS="miceforce123"
cd "$(dirname "$0")"; rm -rf bin; mkdir -p bin
"$AIR_SDK/bin/amxmlc" +configname=air -output bin/Loader.swf src/Main.as
sed "s/__RENDER__/$RENDER/" application.xml > bin/application.xml
cp -r icons bin/icons
[ -f cert.p12 ] || "$AIR_SDK/bin/adt" -certificate -validityPeriod 25 -cn MiceForce 2048-RSA cert.p12 "$PASS"
cd bin
"$AIR_SDK/bin/adt" -package -target apk-captive-runtime -arch armv8 -storetype pkcs12 -keystore ../cert.p12 -storepass "$PASS" MiceForce.apk application.xml Loader.swf icons
echo "Listo: bin/MiceForce.apk (render=$RENDER)"
