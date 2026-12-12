#!/bin/bash
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")" && pwd)"
APP=isabellallamadas
DIR="$RAIZ/apps/$APP"
source "$DIR/app.conf"
export PATH="$JAVA_HOME/bin:$PATH"
SDK="${ANDROID_HOME:?falta ANDROID_HOME}"
BT="$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)"
ANDROID_JAR="$SDK/platforms/android-34/android.jar"
LLAVE="$RAIZ/llaves/agente-isabella.jks"
ALIAS=agente-isabella
mkdir -p "$RAIZ/llaves"
PASS="$(openssl rand -hex 16)"
keytool -genkeypair -keystore "$LLAVE" -alias "$ALIAS" -keyalg RSA -keysize 4096 -validity 36500 \
  -dname "CN=Agente Isabella, OU=viajatech, C=MX" -storepass "$PASS" -keypass "$PASS"
T="$(mktemp -d)"
mkdir -p "$T/gen" "$T/clases" "$T/dex" "$DIR/build"
VC=$(( $(date +%s) / 60 ))
"$BT/aapt2" compile --dir "$DIR/res" -o "$T/res.zip"
"$BT/aapt2" link -o "$T/base.apk" -I "$ANDROID_JAR" --manifest "$DIR/AndroidManifest.xml" -R "$T/res.zip" \
  --java "$T/gen" --auto-add-overlay --min-sdk-version 34 --target-sdk-version 34 \
  --version-code "$VC" --version-name "$VERSION_NOMBRE"
find "$DIR/src" "$T/gen" -name '*.java' > "$T/fuentes.txt"
javac -encoding UTF-8 -source 8 -target 8 -Xlint:-options \
  -bootclasspath "$ANDROID_JAR:$BT/core-lambda-stubs.jar" -d "$T/clases" @"$T/fuentes.txt"
(cd "$T/clases" && jar cf "$T/clases.jar" .)
"$BT/d8" --release --min-api 34 --lib "$ANDROID_JAR" --output "$T/dex" "$T/clases.jar"
(cd "$T/dex" && zip -q -j "$T/base.apk" classes.dex)
"$BT/zipalign" -f -p 4 "$T/base.apk" "$T/alineado.apk"
"$BT/apksigner" sign --ks "$LLAVE" --ks-key-alias "$ALIAS" --ks-pass "pass:$PASS" \
  --out "$DIR/build/$APP.apk" "$T/alineado.apk"
echo "APK listo: $DIR/build/$APP.apk"
