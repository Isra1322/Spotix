# 🎵 Spotix

**Spotix** es un reproductor de música local personal desarrollado en **Flutter**, con una estética oscura y un flujo de navegación inspirados en Spotify. Escanea los archivos de audio almacenados en tu dispositivo Android, extrae sus metadatos y portadas, y ofrece una experiencia fluida con playlists, favoritos, ranking de reproducción y controles avanzados en segundo plano.

---

## ✨ Características principales

- **Lectura de audios locales y metadatos:** Escaneo automático de canciones del dispositivo (título, artista, álbum, duración y carátula incrustada) con filtro opcional para ocultar audios cortos (< 30s) o notas de voz de WhatsApp (`AUD-...`).
- **Reproducción en segundo plano y pantalla bloqueada:** Integración con el sistema de notificaciones multimedia de Android con portada real, ícono personalizado y 5 controles rápidos (Favorito, Anterior, Reproducir/Pausar, Siguiente y Repetir).
- **Biblioteca personal en SQLite:**
  - ❤️ **Tus me gusta:** Lista de canciones favoritas sincronizada entre la app y la notificación.
  - 📁 **Playlists / Carpetas manuales:** Creación, renombrado, eliminación y gestión de canciones (CRUD completo).
  - 📈 **Más escuchadas:** Ranking automático de canciones reproducidas por más de 15 segundos.
- **Perfil de usuario:** Configuración de nombre y foto de perfil desde galería (persistidos localmente), con saludo dinámico en Inicio (*"Buenos días / Buenas tardes / Buenas noches, [Nombre]"*).
- **Eliminación segura del dispositivo:** Borrado real de archivos de audio compatible con **Android 11+ (Scoped Storage)** mediante `MediaStore.createDeleteRequest` vía `MethodChannel`, limpiando referencias en SQLite y actualizando la cola de reproducción.
- **Menú de opciones y compartir estilizado:** Hoja inferior estilo Spotify en el reproductor a pantalla completa con accesos rápidos para compartir el archivo de audio directamente (WhatsApp, Telegram, Quick Share o selector completo del sistema).
- **Búsqueda en tiempo real y color dinámico:** Filtrado instantáneo por título o artista, y degradado dinámico en el reproductor adaptado a los colores dominantes de cada portada.

---

## 🛠️ Tecnologías y arquitectura

El proyecto sigue **Clean Architecture** organizada por features (`songs`, `player`, `library`, `profile`) con capas `domain`, `data` y `presentation`, además de utilidades compartidas en `core`.

```text
lib/
├── core/          # Constantes, tema, base de datos SQLite y widgets compartidos
└── features/
    ├── songs/     # Escaneo local, búsqueda, permisos y eliminación en dispositivo
    ├── player/    # AudioHandler, reproductor completo, mini-player y hojas de opciones
    ├── library/   # Favoritos, playlists CRUD y estadísticas de reproducción
    └── profile/   # Perfil de usuario (nombre, avatar y filtro de biblioteca)
```

### Stack principal
- **Framework:** Flutter
- **Gestión de estado:** `flutter_riverpod`
- **Base de datos local:** `sqflite` + `path`
- **Audio y segundo plano:** `just_audio` + `audio_service`
- **Metadatos y permisos:** `on_audio_query` + `permission_handler`
- **Color dinámico:** `palette_generator`
- **Perfil y utilidades:** `shared_preferences`, `image_picker`, `path_provider`
- **Compartir archivos:** `share_plus` + `MethodChannel` nativo en Kotlin

---

## 🚀 Cómo ejecutar el proyecto

### Requisitos previos
- [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado y en el `PATH`
- [Git](https://git-scm.com/)
- Android SDK / Android Studio (o un dispositivo/emulador Android configurado)

### 1. Clonar e instalar dependencias
```bash
git clone https://github.com/TU_USUARIO/Spotix.git
cd Spotix
flutter pub get
```

### 2. Ejecutar en un teléfono físico Android
1. Activa las **Opciones de desarrollador** y la **Depuración por USB** en tu teléfono.
2. Conecta el dispositivo por cable USB y acepta el aviso de depuración en pantalla.
3. Verifica que Flutter lo detecte y ejecuta la app:
   ```bash
   flutter devices
   flutter run
   ```

### 3. Ejecutar en BlueStacks
1. Abre **BlueStacks** y ve a **Ajustes > Avanzado**.
2. Activa la opción **Android Debug Bridge (ADB)** y anota el puerto que aparece (por defecto suele ser `5555`).
3. Conecta ADB desde la terminal:
   ```bash
   adb connect 127.0.0.1:5555
   ```
4. Verifica la conexión con `flutter devices` y ejecuta:
   ```bash
   flutter run
   ```
   *(También puedes compilar con `flutter build apk --release` y arrastrar el archivo `.apk` generado directamente a la ventana de BlueStacks).*

---

## 📦 Descarga del APK (sin compilar)

Si solo quieres probar la aplicación en tu dispositivo Android sin configurar el entorno de desarrollo, puedes descargar la última versión compilada directamente desde la pestaña de **Releases**:

👉 [**Descargar última versión en Releases**](https://github.com/TU_USUARIO/Spotix/releases)
