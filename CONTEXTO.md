# CONTEXTO.md — Spotix

Documento de referencia técnica del repositorio **Spotix** para su uso como contexto en futuros chats de desarrollo.

---

## 1. Resumen del proyecto

- **Propósito:** Reproductor de música con estética oscura inspirada en Spotify que unifica la reproducción de la biblioteca local del dispositivo con búsqueda, streaming y descarga directa de audio desde YouTube, incluyendo reproducción en segundo plano y controles en notificación y pantalla de bloqueo.
- **Plataformas soportadas:**
  - **Android** (plataforma principal, con integraciones nativas en Kotlin para `MediaStore`, `NewPipeExtractor`, `jaudiotagger` y `AudioService`).
  - **iOS** (existe el proyecto base en `ios/` con `UIBackgroundModes: audio` y `NSAppleMusicUsageDescription` en `Info.plist`, además de `flutter_launcher_icons: ios: true`, pero los `MethodChannel` nativos solo están implementados en Android).
  - No hay soporte configurado para Web ni Desktop (`windows/`, `macos/`, `linux/`, `web/` no existen).
- **Versión actual (`pubspec.yaml`):** `1.0.0+1` (SDK Dart `^3.14.0`). *(Nota: `README.md` documenta la app como `v2.2.0` a nivel de historial de releases).*

---

## 2. Arquitectura y estructura de carpetas

El proyecto sigue **Clean Architecture** organizada por *features* (`domain`, `data`, `presentation`) junto con una capa compartida `core/`.

- **Punto de entrada (`lib/main.dart`):** Inicializa `AudioService.init<SpotixAudioHandler>` con el canal `com.example.spotix.channel.audio.v2` e inyecta el handler mediante `ProviderScope` (`audioHandlerProvider.overrideWithValue(audioHandler)`).
- **Gestión de estado:** **Riverpod 3** (`flutter_riverpod: ^3.5.0`) usando `Provider`, `Notifier` / `AsyncNotifier` y `ConsumerWidget` / `ConsumerStatefulWidget`.

```text
lib/
├── main.dart
├── core/
│   ├── constants/      # AppConstants: BD (spotix.db v3, 6 tablas), umbral 15s y MethodChannels
│   ├── database/       # DatabaseHelper: singleton SQLite con migraciones (v1 -> v3)
│   ├── theme/          # AppColors y AppTheme (Material 3 oscuro, primario #1DB954)
│   ├── utils/          # DurationFormatter
│   └── widgets/        # MainShellPage (3 tabs con IndexedStack + Navigator anidado + MiniPlayer)
│                       # y SongArtwork (caché en memoria de portadas)
└── features/
    ├── songs/          # Escaneo local (on_audio_query), permisos, HomePage, SearchPage,
    │                   # diálogos de edición de info y borrado seguro
    ├── online/         # YoutubeDatasourceImpl (NewPipeExtractor + fallback youtube_explode_dart),
    │                   # YoutubeDownloadServiceImpl (descarga paralela en chunks) y botón de descarga
    ├── player/         # SpotixAudioHandler (just_audio + audio_service), FullPlayerPage, MiniPlayer,
    │                   # SleepTimerNotifier, PeriodicMarqueeText y sheets (compartir, opciones, timer)
    ├── library/        # Favoritos, Playlists CRUD, PlayStats (ranking) y overrides de portada/metadatos
    └── profile/        # Perfil local (nombre, avatar, filtro de audios cortos/WhatsApp en SharedPreferences)
```

- **Canales nativos (`MethodChannel`) definidos en `AppConstants` y atendidos en `MainActivity.kt`:**
  - `com.example.spotix/media_store`: `deleteAudio`, `scanFile`, `saveAudioToMusic`, `writeAudioTags`.
  - `com.example.spotix/share`: `shareAudioToPackage`.
  - `com.example.spotix/newpipe`: `getAudioStreamUrl`, `getAudioStreamUrls`.

---

## 3. Dependencias clave

### Dart / Flutter (`pubspec.yaml`)
- **UI y tema:** `material_ui: ^1.1.0`, `cupertino_icons: ^1.0.8`, `palette_generator: ^0.3.3+7` (color dominante de portada en `FullPlayerPage`).
- **Estado:** `flutter_riverpod: ^3.5.0`.
- **Audio y notificaciones:** `just_audio: ^0.10.6`, `audio_service: ^0.18.19`.
- **Biblioteca local y permisos:** `on_audio_query: ^2.9.0`, `permission_handler: ^13.1.1`.
- **Almacenamiento local:** `sqflite: ^2.4.8`, `path: ^1.9.1`, `shared_preferences: ^2.5.6`, `path_provider: ^2.1.7`.
- **Red y streaming YouTube:** `youtube_explode_dart: ^3.1.0` (búsqueda y fallback de streams), `http: ^1.7.0` (descargas paralelas).
- **Utilidades:** `image_picker: ^1.2.4` (avatar y portadas), `share_plus: ^13.3.1` (compartir archivos).
- **Dev:** `flutter_lints: ^6.0.0`, `flutter_launcher_icons: 0.14.4`.

### Nativas Android (`android/app/build.gradle.kts`)
- `com.github.TeamNewPipe:NewPipeExtractor:v0.27.2` + `com.squareup.okhttp3:okhttp:4.12.0` (`NewPipeDownloader.kt`).
- `net.jthink:jaudiotagger:3.0.1` (escritura de tags ID3/MP4 y carátulas JPEG incrustadas).
- `com.android.tools:desugar_jdk_libs:2.1.4` (`isCoreLibraryDesugaringEnabled = true`).

---

## 4. Configuración de Android / Release

### `android/app/build.gradle.kts` y `android/build.gradle.kts`
- **`namespace` / `applicationId`:** `"com.example.spotix"`.
- **SDKs y Java:** `compileSdk = 37` (también forzado a `>= 37` para subproyectos en `android/build.gradle.kts`), `minSdk = flutter.minSdkVersion`, `targetSdk = flutter.targetSdkVersion`, `JavaVersion.VERSION_17`, `jvmTarget = JVM_17`.
- **Build `release`:**
  - `signingConfig = signingConfigs.getByName("debug")` (firma con llaves de debug).
  - `isMinifyEnabled = false` y `isShrinkResources = false` (R8/ProGuard desactivado, aunque `android/app/proguard-rules.pro` ya incluye reglas `-keep` para `org.mozilla.javascript`, `org.schabi.newpipe.extractor`, `org.jaudiotagger`, `com.ryanheise.audioservice`, `com.ryanheise.just_audio`, `androidx.media` y `androidx.media3`).
  - Tarea Gradle post-`assembleRelease`: copia `app-release.apk` como `Spotix.apk` en `build/app/outputs/flutter-apk/` y `build/app/outputs/apk/release/`.

### `android/app/src/main/AndroidManifest.xml`
- **Permisos:** `INTERNET`, `POST_NOTIFICATIONS`, `READ_EXTERNAL_STORAGE` (`maxSdkVersion="32"`), `READ_MEDIA_AUDIO`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`.
- **Activity:** `.MainActivity` extiende `AudioServiceActivity`, `launchMode="singleTop"`.
- **Servicios y receptores de audio en segundo plano:**
  - `<service android:name="com.ryanheise.audioservice.AudioService" android:foregroundServiceType="mediaPlayback" android:stopWithTask="true" android:exported="true">` con intent-filter `android.media.browse.MediaBrowserService`.
  - `<receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true">` con intent-filter `android.intent.action.MEDIA_BUTTON`.
- **Visibilidad de paquetes (`<queries>`):** `com.whatsapp` y `org.telegram.messenger` (para compartir directo), además de `ACTION_PROCESS_TEXT`.

---

## 5. Funcionalidades implementadas

- **Biblioteca local:** Escaneo de canciones con `on_audio_query` (descartando clips < 5s) y filtro opcional para ocultar pistas < 30s o audios de WhatsApp (`AUD-`).
- **Búsqueda dual:** Búsqueda local instantánea y búsqueda en YouTube con debounce de 600 ms.
- **Streaming y descarga desde YouTube:** Extracción de audio vía `NewPipeExtractor` nativo (con fallback a `youtube_explode_dart`), reproducción directa en streaming y descarga paralela en chunks hacia `Music/Spotix` vía `MediaStore` con progreso en tiempo real y limpieza automática de título/artista.
- **Reproducción en segundo plano y notificación:** `SpotixAudioHandler` con `just_audio` + `audio_service` (`androidStopForegroundOnPause: false`), portada cacheada/remota y 6 controles en notificación/pantalla de bloqueo: Anterior, Play/Pausa, Siguiente, Favorito, Shuffle y Repetir (`Off` / `All` / `One`).
- **Reproductor UI:** `MiniPlayer` persistente sobre la barra inferior y `FullPlayerPage` con gradiente dinámico (`palette_generator`), marquee periódico para títulos largos y controles de cola.
- **Biblioteca y estadísticas (SQLite v3):** Favoritos sincronizados con la notificación, Playlists CRUD, y ranking automático "Más escuchadas" (contabiliza reproducción tras 15s acumulados o al completar la pista).
- **Edición de metadatos y portadas:** Edición manual de título, artista y portada (desde galería o restaurando la original), incrustando tags y JPEG (máx. 500x500 px) en el archivo con `jaudiotagger` más respaldo en SQLite (`custom_artworks`, `custom_song_metadata`).
- **Utilidades:** Temporizador de apagado (`SleepTimer`: 5–60 min o al finalizar la canción actual), borrado seguro compatible con Android 11+ (`MediaStore.createDeleteRequest`), compartir estilizado (sistema, WhatsApp, Telegram) y perfil de usuario local (nombre, avatar, saludo por hora del día).

---

## 6. Problemas conocidos / Pendientes

- **`TODO`s en `android/app/build.gradle.kts`:**
  - `applicationId` sigue como `"com.example.spotix"` (pendiente definir ID único).
  - `buildTypes.release` firma con `signingConfigs.getByName("debug")` (pendiente configurar keystore de release).
  - R8/ProGuard está desactivado en release (`isMinifyEnabled = false`, `isShrinkResources = false`).
- **Inconsistencia de versión:** `pubspec.yaml` declara `1.0.0+1`, mientras `README.md` referencia `v2.2.0`.
- **Cobertura de tests mínima:** Solo existe `test/widget_test.dart` con 3 tests unitarios (`DurationFormatter` y `SearchSongsUseCase`); faltan tests de providers, SQLite, descarga y `SpotixAudioHandler`.
- **Paridad iOS incompleta:** Los canales nativos (`media_store`, `share`, `newpipe`) solo tienen implementación en Android (`MainActivity.kt`), por lo que en iOS no funcionarían la extracción con NewPipe, guardado en MediaStore, tagging con `jaudiotagger`, borrado ni compartir por paquete.
- **Caché de portadas en reproductores externos (documentado en `README.md`):** Al cambiar la portada de un archivo ya existente en `Music/`, otros reproductores o la galería de Android pueden seguir mostrando la carátula antigua cacheada por `ALBUM_ID` hasta limpiar su caché.
- **Fallback silencioso de `AudioService.init`:** En `lib/main.dart`, si `AudioService.init` falla, se instancia `SpotixAudioHandler()` directamente sin servicio en primer plano, degradando controles en segundo plano.

---

## 7. Comandos útiles

```bash
# Instalar dependencias
flutter pub get

# Análisis estático y pruebas
flutter analyze
flutter test

# Ejecutar en modo debug (Android conectado o BlueStacks vía: adb connect 127.0.0.1:5555)
flutter run

# Ejecutar en modo release
flutter run --release

# Compilar APK release (genera app-release.apk y la copia automática Spotix.apk)
flutter build apk --release

# Compilar App Bundle para Play Store
flutter build appbundle --release
```
