#!/bin/bash
# === detecta SDK de Android, escribe local.properties y compila ===
set -euo pipefail

PROJECT_ROOT="$(pwd)"
cd "$PROJECT_ROOT"

echo "🔎 Buscando Android SDK…"

# Candidatos comunes + variables de entorno
candidates=()
[ -n "${ANDROID_SDK_ROOT-}" ] && candidates+=("$ANDROID_SDK_ROOT")
[ -n "${ANDROID_HOME-}" ] && candidates+=("$ANDROID_HOME")
candidates+=("$HOME/Android/Sdk" \
             "/usr/local/android-sdk" "/usr/local/lib/android/sdk" \
             "/usr/lib/android-sdk" "/usr/lib/android/sdk" \
             "/opt/android-sdk" "/sdk" "/android-sdk" "/workspace/.android/sdk")

# Descubrir por 'find' (rápido, a profundidad moderada)
mapfile -t found < <(sudo bash -lc 'shopt -s nullglob; for base in /usr /opt /usr/local /workspace /home/*; do [ -d "$base" ] && find "$base" -maxdepth 5 -type d -name platforms -printf "%h\n"; done' 2>/dev/null || true)
candidates+=("${found[@]}")

# Función de validación: debe tener 'platforms' y 'platform-tools/adb'
is_valid_sdk() {
  local d="$1"
  [ -d "$d/platforms" ] && [ -f "$d/platform-tools/adb" ]
}

SDK_DIR=""
# Elegir el primer candidato válido
for c in "${candidates[@]}"; do
  [ -z "${c-}" ] && continue
  c="${c%/}"               # sin barra final
  if is_valid_sdk "$c"; then
    SDK_DIR="$c"
    break
  fi
done

if [ -z "$SDK_DIR" ]; then
  echo "❌ No se encontró un SDK válido. Revisa si el contenedor tiene Android SDK instalado."
  echo "   Pistas: instala cmdline-tools + platforms y platform-tools, o dime y te paso script de instalación."
  exit 1
fi

echo "✅ SDK encontrado en: $SDK_DIR"

# Escribir local.properties (ruta absoluta)
printf "sdk.dir=%s\n" "$SDK_DIR" > "$PROJECT_ROOT/local.properties"
echo "📝 Escrito $PROJECT_ROOT/local.properties"

# Exportar para esta sesión
export ANDROID_SDK_ROOT="$SDK_DIR"
export ANDROID_HOME="$SDK_DIR"
export PATH="$PATH:$SDK_DIR/platform-tools:$SDK_DIR/tools:$SDK_DIR/tools/bin"

# Mostrar versión de Java/Gradle para diagnóstico
java -version || true
./gradlew --version || true

# Compilar
echo "🏗️ Ejecutando build Debug…"
./gradlew --no-daemon assembleDebug
echo "🎉 Build completado."
