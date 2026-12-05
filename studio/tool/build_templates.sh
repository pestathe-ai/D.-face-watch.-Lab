#!/usr/bin/env bash
# Compila i modelli di quadrante (uno per posto: face1..face3) con aapt2.
# L'app li usa per creare il quadrante sul telefono sostituendo immagini e watchface.xml.
set -euo pipefail
cd "$(dirname "$0")/.."
BT=$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)
JAR=$(ls -d "$ANDROID_HOME"/platforms/android-*/ | sort -V | tail -1)android.jar
mkdir -p assets/templates build/tpl
for i in 1 2 3; do
  W=build/tpl/face$i; rm -rf "$W"; cp -r template "$W"
  sed -i "s/__PKG__/dev.domstudio.dfacestudio.face$i/" "$W/AndroidManifest.xml"
  sed -i "s/__LABEL__/D. Face Mio $i/" "$W/res/values/strings.xml"
  "${BT}aapt2" compile --no-crunch --dir "$W/res" -o "$W/res.zip"
  "${BT}aapt2" link -o "assets/templates/face$i.apk" -I "$JAR" --manifest "$W/AndroidManifest.xml" \
    --min-sdk-version 33 --target-sdk-version 34 --version-code 1 --version-name 1.0 "$W/res.zip"
done
ls -la assets/templates
