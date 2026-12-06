#!/usr/bin/env bash
# Crea la cartella android/ (non salvata nel repository) e la configura.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter create --project-name d_face_studio --org dev.domstudio --platforms=android . >/dev/null
rm -f test/widget_test.dart
G=$(ls android/app/build.gradle* | head -1)
sed -i -E 's/minSdk( =|) .*/minSdk = 24/' "$G"
sed -i 's/android:label="d_face_studio"/android:label="D. Face Studio"/' android/app/src/main/AndroidManifest.xml
# il controllo "lintVital" dei plugin si blocca con alcune versioni di Android Gradle: lo salto
RB=$(ls android/build.gradle* | head -1)
cat >> "$RB" <<'EOF'

subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) enabled = false
    }
}
EOF
# canale nativo per salvare i quadranti in Download
KT=android/app/src/main/kotlin/dev/domstudio/d_face_studio
mkdir -p "$KT" && rm -f "$KT"/MainActivity.* && cp android_extra/MainActivity.kt "$KT/"
flutter pub get
dart run flutter_launcher_icons
