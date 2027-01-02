# 🎵 Blue Up (v3.0.0)

**Blue Up** es un reproductor de música local, streaming y descargas para Android desarrollado en **Flutter / Dart** y **Kotlin** nativo. Combina una interfaz oscura moderna en Material 3 con paletas azules dinámicas, reproducción en segundo plano, ecualizador nativo de Android y un sistema de extracción en línea con respaldo en 3 niveles.

---

## ✨ Funcionalidades actuales

- **Rediseño visual en modo oscuro + 8 paletas dinámicas:**
  - Interfaz Material 3 con barra inferior flotante tipo píldora y `MiniPlayer` acoplado.
  - 8 paletas dinámicas en **Ajustes → Apariencia / Tono de Blue Up** (**Eléctrico**, **Zafiro**, **Cian**, **Índigo**, **Cielo**, **Turquesa**, **Marino** e **Hielo**) persistidas en `SharedPreferences`.
- **Biblioteca local y ordenamiento de canciones:**
  - Escaneo de audios locales con `on_audio_query` y filtro opcional para ocultar audios cortos (< 30s) o de WhatsApp (`AUD-...`).
  - Ordenamiento en tiempo real en Inicio (**Más recientes**, **Más antiguas**, **Alfabético (A-Z)**) guardado en `SharedPreferences`.
  - Colecciones inteligentes (**Favoritas**, **Más escuchadas**) y gestión completa de **Playlists** con collage de portadas.
- **Ecualizador nativo de Android:**
  - Ecualizador de **5 bandas** y **Refuerzo de bajos (Bass Boost)** conectado a la sesión de audio mediante `MethodChannel`.
  - **7 presets** integrados, modo **Personalizado** automático y persistencia de ajustes.
- **Reproducción en segundo plano y controles completos:**
  - Notificación multimedia y pantalla de bloqueo con `audio_service` + `just_audio`: **Anterior**, **Play/Pausa**, **Siguiente**, **Favorito**, **Aleatorio (Shuffle)** y **Repetir (Off / All / One)**.
  - **Temporizador de apagado (Sleep Timer):** 5, 10, 15, 30, 45, 60 minutos o al terminar la canción actual.
- **Streaming y descargas en línea (sistema de respaldo en 3 niveles):**
  - Resolución de streams de audio con fallback automático en 3 niveles: **NewPipeExtractor local (Kotlin)** → **`youtube_explode_dart`** → **backend fallback en Render** (`https://spotix-fallback.onrender.com`).
  - Descarga directa de audio en bloques paralelos hacia `Music/Spotix` mediante `MediaStore`.
- **Actualización obligatoria:**
  - Verificación remota al iniciar la app contra `version.json` en GitHub (`Isra1322/Spotix`) con diálogo bloqueante cuando la versión instalada es menor a `min_version`.

---

## 🛠️ Stack técnico

- **Frontend / App:** Flutter (`sdk: ^3.14.0`, Material 3), `flutter_riverpod` (Riverpod 3), `just_audio`, `audio_service`, `on_audio_query`, `sqflite`, `shared_preferences`, `palette_generator`, `share_plus`, `package_info_plus`, `url_launcher`.
- **Nativo Android (Kotlin):** `NewPipeExtractor` (`v0.27.2`), `OkHttp`, `jaudiotagger`, `android.media.audiofx.Equalizer` / `BassBoost` y APIs de `MediaStore` vía `MethodChannel`.
- **Streaming / Respaldo:** `NewPipeExtractor` + `youtube_explode_dart` + servidor fallback en Render.

---

## 🚀 Instalación y compilación

### Requisitos previos
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.14.0`)
- Android SDK y Java 17

### Pasos
1. Instalar dependencias:
   ```bash
   flutter pub get
   ```
2. Ejecutar en dispositivo o emulador conectado:
   ```bash
   flutter run
   ```
3. Compilar el APK en modo release (Gradle copia automáticamente la salida como `BlueUp.apk`):
   ```bash
   flutter build apk --release
   ```
   Archivo de salida: `build/app/outputs/flutter-apk/BlueUp.apk`.

---

## 📦 Descarga del APK

Las versiones compiladas están disponibles en GitHub Releases:

👉 [**Descargar última versión en Releases**](https://github.com/Isra1322/Spotix/releases/latest/download/BlueUp.apk)
