# 🎵 Spotix (v2.2.0)

**Spotix** es un reproductor de música para Android desarrollado en **Flutter** con estética oscura inspirada en Spotify. Combina la reproducción de tu biblioteca local con búsqueda, streaming y descarga directa de audio desde YouTube, funcionando en segundo plano y con controles completos en notificación y pantalla de bloqueo.

---

## ✨ Características principales

- **Reproducción local y online/offline:**
  - Escaneo de audios locales del dispositivo con `on_audio_query` y filtro opcional para ocultar pistas cortas (< 30s) o audios de WhatsApp (`AUD-...`).
  - Búsqueda en YouTube y reproducción en streaming con extracción nativa vía `NewPipeExtractor` (con respaldo de `youtube_explode_dart`).
  - Descarga directa de solo audio (`.m4a` / `.webm`) en bloques paralelos con progreso en tiempo real hacia `Music/Spotix` a través de `MediaStore`.
- **Notificación y pantalla de bloqueo:**
  - Reproducción en segundo plano con `audio_service` + `just_audio`, portada real (`artUri` cacheado o miniatura remota), ícono monocromático (`ic_stat_spotix`) y 6 controles: **Anterior**, **Play/Pausa**, **Siguiente**, **Favorito**, **Aleatorio (Shuffle)** y **Repetir (Off / All / One)**.
- **Edición de metadatos y portadas incrustadas:**
  - Edición manual de título, artista y portada desde la galería (o restauración de portada original).
  - Incrustación física de `TITLE`, `ARTIST`, `ALBUM` y portada comprimida en **JPEG (máx. 500×500 px, calidad 78%)** dentro de archivos `.m4a` / `.mp3` mediante `jaudiotagger`, además de respaldo inmediato en SQLite (`custom_artworks` y `custom_song_metadata`).
- **Biblioteca y utilidades:**
  - ❤️ **Favoritos** sincronizados con la notificación, 📁 **Playlists CRUD** y 📈 **Más escuchadas** (ranking automático tras 15s de reproducción).
  - 🌙 **Temporizador de apagado (Sleep Timer):** 5, 10, 15, 30, 45, 60 minutos o al terminar la canción actual.
  - 👤 **Perfil de usuario:** nombre, foto de galería y saludo dinámico en Inicio.
  - 📤 **Compartir estilizado** (WhatsApp, Telegram, Quick Share / selector del sistema) y **eliminación segura** del dispositivo compatible con Android 11+ (`MediaStore.createDeleteRequest`).
  - 📱 **Interfaz responsiva:** MiniPlayer compacto (`58 dp`), títulos largos con marquee periódico cada 30s, color dinámico con `palette_generator` y modales adaptables al teclado y barra de navegación.

---

## 🛠️ Stack tecnológico

### Flutter / Dart (`pubspec.yaml`)
- **Framework:** Flutter (`sdk: ^3.14.0`, `material_ui: ^1.1.0`)
- **Estado:** `flutter_riverpod: ^3.5.0`
- **Base de datos local:** `sqflite: ^2.4.8` + `path: ^1.9.1`
- **Reproducción y segundo plano:** `just_audio: ^0.10.6` + `audio_service: ^0.18.19`
- **Biblioteca local y permisos:** `on_audio_query: ^2.9.0` + `permission_handler: ^13.1.1` (`READ_MEDIA_AUDIO` / `READ_EXTERNAL_STORAGE`, `POST_NOTIFICATIONS`)
- **Streaming y descargas:** `youtube_explode_dart: ^3.1.0` + `http: ^1.7.0`
- **UI, perfil y utilidades:** `palette_generator: ^0.3.3+7`, `shared_preferences: ^2.5.6`, `image_picker: ^1.2.4`, `path_provider: ^2.1.7`, `share_plus: ^13.3.1`

### Nativo Android / Kotlin (`android/app/build.gradle.kts`)
- **Lenguaje y SDK:** Kotlin + Java 17 (`compileSdk = 37`, `coreLibraryDesugaringEnabled = true` con `desugar_jdk_libs:2.1.4`)
- **Extracción YouTube:** `com.github.TeamNewPipe:NewPipeExtractor:v0.27.2` + `okhttp:4.12.0` (vía `MethodChannel` `com.example.spotix/newpipe`)
- **Tagging de audio:** `net.jthink:jaudiotagger:3.0.1`
- **Scoped Storage y MediaStore:** `MethodChannel` `com.example.spotix/media_store` (`saveAudioToMusic`, `writeAudioTags`, `deleteAudio`, `scanFile`) y `com.example.spotix/share`

---

## 🧱 Arquitectura y estructura de carpetas

El proyecto implementa **Clean Architecture** dividida por features con capas `domain`, `data` y `presentation`, más un módulo compartido `core`:

```text
lib/
├── main.dart
├── core/
│   ├── constants/      # Constantes de BD y nombres de MethodChannel
│   ├── database/       # DatabaseHelper (SQLite v3 con migraciones)
│   ├── theme/          # Paleta oscura y ThemeData
│   ├── utils/          # Formateo de duración
│   └── widgets/        # MainShellPage y SongArtwork (caché en memoria)
└── features/
    ├── songs/          # Escaneo local, búsqueda, permisos, edición y borrado
    ├── online/         # YoutubeDatasource, descarga paralela y botones de descarga
    ├── player/         # SpotixAudioHandler, MiniPlayer, FullPlayerPage, SleepTimer y sheets
    ├── library/        # Favoritos, Playlists CRUD, PlayStats y overrides en SQLite
    └── profile/        # Nombre, avatar local y filtro de audios cortos/WhatsApp
```

---

## 🚀 Requisitos, instalación y compilación

### Requisitos previos
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.14.0`)
- [Git](https://git-scm.com/)
- Android SDK / Java 17

### Pasos
1. Clonar el repositorio e instalar dependencias:
   ```bash
   git clone https://github.com/TU_USUARIO/Spotix.git
   cd Spotix
   flutter pub get
   ```
2. Ejecutar en un dispositivo Android conectado (con depuración USB activada) o en **BlueStacks** (`adb connect 127.0.0.1:5555`):
   ```bash
   flutter run
   ```
3. Compilar el APK en modo release (el script Gradle genera `Spotix.apk` automáticamente además de `app-release.apk`):
   ```bash
   flutter build apk --release
   ```
   Archivo de salida: `build/app/outputs/flutter-apk/Spotix.apk`.

---

## 📦 Descarga del APK (sin compilar)

Puedes descargar las versiones compiladas directamente desde la pestaña de Releases:

👉 [**Descargar última versión en Releases**](https://github.com/TU_USUARIO/Spotix/releases)

---

## 📋 Historial de versión actual (v2.2.0) y notas conocidas

### Novedades en v2.2.0
- Extracción de streams de YouTube con **NewPipeExtractor `v0.27.2`** y descarga en bloques paralelos hacia `Music/Spotix`.
- Incrustación de metadatos y portada JPEG (500×500 px) en `.m4a` / `.mp3` con **`jaudiotagger:3.0.1`**.
- **Sleep Timer**, marquee periódico en `FullPlayerPage`, edición de título/artista/portada y hoja de compartir estilizada.
- Correcciones de responsividad (prevención de overflows con teclado en diálogos y `BottomSheet`s) y compatibilidad de notificaciones en Samsung/Xiaomi (`POST_NOTIFICATIONS`, `androidStopForegroundOnPause: false`, controles multimedia estándar + custom).

### Nota conocida
- **Caché de portadas en reproductores externos al editar archivos ya descargados:** Cuando se cambia la portada manualmente de una canción que ya existía en `Music/`, Spotix incrusta la nueva imagen en el archivo y notifica a `MediaStore` (`DATE_MODIFIED`, `SIZE`, `notifyChange` y `MediaScannerConnection.scanFile`); sin embargo, algunos reproductores de terceros o la galería de medios de Android mantienen su propia caché de miniaturas por `ALBUM_ID` y pueden tardar en refrescar la carátula antigua hasta reiniciar esa app o limpiar su caché.
