package com.example.spotix

import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ActivityNotFoundException
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaScannerConnection
import android.media.audiofx.BassBoost
import android.media.audiofx.Equalizer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.jaudiotagger.audio.AudioFileIO
import org.jaudiotagger.tag.FieldKey
import org.jaudiotagger.tag.TagOptionSingleton
import org.jaudiotagger.tag.images.AndroidArtwork
import org.jaudiotagger.tag.images.ArtworkFactory
import org.jaudiotagger.tag.mp4.Mp4Tag
import org.jaudiotagger.tag.mp4.field.Mp4TagCoverField
import org.jaudiotagger.tag.reference.PictureTypes
import org.schabi.newpipe.extractor.MediaFormat
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.ServiceList
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {

    companion object {
        private const val CHANNEL = "com.example.spotix/media_store"
        private const val SHARE_CHANNEL = "com.example.spotix/share"
        private const val NEWPIPE_CHANNEL = "com.example.spotix/newpipe"
        private const val EQUALIZER_CHANNEL = "com.example.spotix/equalizer"
        private const val DELETE_REQUEST_CODE = 10042
        private const val WRITE_REQUEST_CODE = 10043
    }

    private data class PendingWriteRequest(
        val tempFile: File,
        val uri: Uri,
        val originalPath: String?,
        val title: String?,
        val artist: String?,
        val result: MethodChannel.Result,
    )

    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingWriteRequest: PendingWriteRequest? = null
    private val newPipeExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var isNewPipeInitialized = false

    private var equalizer: Equalizer? = null
    private var bassBoost: BassBoost? = null
    private var currentAudioSessionId: Int = 0
    private var eqEnabled: Boolean = false
    private val eqBandLevels = mutableMapOf<Int, Short>()
    private var bassBoostStrength: Short = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "deleteAudio" -> {
                        val songId = call.argument<Number>("id")?.toLong()
                        val filePath = call.argument<String>("path")
                        if (songId == null) {
                            result.error("INVALID_ARGS", "Missing audio id", null)
                            return@setMethodCallHandler
                        }
                        handleDeleteAudio(songId, filePath, result)
                    }
                    "scanFile" -> {
                        val filePath = call.argument<String>("path")
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing path", null)
                            return@setMethodCallHandler
                        }
                        MediaScannerConnection.scanFile(
                            applicationContext,
                            arrayOf(filePath),
                            null,
                        ) { _, uri ->
                            mainHandler.post {
                                result.success(uri != null)
                            }
                        }
                    }
                    "saveAudioToMusic" -> {
                        val tempPath = call.argument<String>("tempPath")
                        val fileName = call.argument<String>("fileName")
                        val title = call.argument<String>("title")
                        val artist = call.argument<String>("artist")
                        val mimeType = call.argument<String>("mimeType") ?: "audio/mp4"
                        if (tempPath.isNullOrBlank() || fileName.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing tempPath or fileName", null)
                            return@setMethodCallHandler
                        }
                        handleSaveAudioToMusic(
                            tempPath = tempPath,
                            fileName = fileName,
                            title = title,
                            artist = artist,
                            mimeType = mimeType,
                            result = result,
                        )
                    }
                    "writeAudioTags" -> {
                        val path = call.argument<String>("path")
                        val songId = call.argument<Number>("songId")?.toLong()
                        val title = call.argument<String>("title")
                        val artist = call.argument<String>("artist")
                        val coverPath = call.argument<String>("coverPath")
                        if (path.isNullOrBlank() && songId == null) {
                            result.error("INVALID_ARGS", "Missing path or songId", null)
                            return@setMethodCallHandler
                        }
                        handleWriteAudioTags(
                            path = path,
                            songId = songId,
                            title = title,
                            artist = artist,
                            coverPath = coverPath,
                            result = result,
                        )
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "shareAudioToPackage") {
                    val songId = call.argument<Number>("id")?.toLong()
                    val packageName = call.argument<String>("packageName")
                    val text = call.argument<String>("text")
                    if (songId == null || packageName.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Missing id or packageName", null)
                        return@setMethodCallHandler
                    }
                    handleShareAudioToPackage(songId, packageName, text, result)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NEWPIPE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAudioStreamUrl", "getAudioStreamUrls" -> {
                        val videoId = call.argument<String>("videoId")?.trim()
                        if (videoId.isNullOrEmpty()) {
                            result.error("INVALID_ARGS", "Missing videoId", null)
                            return@setMethodCallHandler
                        }
                        handleGetAudioStreamUrls(
                            videoId = videoId,
                            asList = call.method == "getAudioStreamUrls",
                            result = result,
                        )
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, EQUALIZER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "attachSession" -> {
                        val sessionId = call.argument<Number>("sessionId")?.toInt()
                        if (sessionId == null || sessionId <= 0) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(handleAttachEqualizerSession(sessionId))
                    }
                    "setEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        handleSetEqualizerEnabled(enabled)
                        result.success(true)
                    }
                    "setBandLevel" -> {
                        val band = call.argument<Number>("band")?.toInt()
                        val level = call.argument<Number>("level")?.toInt()
                        if (band == null || level == null) {
                            result.error("INVALID_ARGS", "Missing band or level", null)
                            return@setMethodCallHandler
                        }
                        handleSetBandLevel(band, level)
                        result.success(true)
                    }
                    "setBassBoost" -> {
                        val strength = call.argument<Number>("strength")?.toInt()
                        if (strength == null) {
                            result.error("INVALID_ARGS", "Missing strength", null)
                            return@setMethodCallHandler
                        }
                        handleSetBassBoost(strength)
                        result.success(true)
                    }
                    "getBandInfo" -> {
                        result.success(handleGetBandInfo())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun releaseAudioEffects() {
        try {
            equalizer?.release()
        } catch (_: Exception) {
        } finally {
            equalizer = null
        }
        try {
            bassBoost?.release()
        } catch (_: Exception) {
        } finally {
            bassBoost = null
        }
    }

    private fun handleAttachEqualizerSession(sessionId: Int): Boolean {
        if (sessionId <= 0) return false
        if (currentAudioSessionId == sessionId && equalizer != null) {
            return true
        }

        releaseAudioEffects()
        currentAudioSessionId = sessionId

        return try {
            val eq = Equalizer(0, sessionId)
            val range = eq.bandLevelRange
            val minLv = range[0].toInt()
            val maxLv = range[1].toInt()
            val numBands = eq.numberOfBands.toInt()
            for (b in 0 until numBands) {
                val saved = eqBandLevels[b]?.toInt()
                if (saved != null) {
                    eq.setBandLevel(b.toShort(), saved.coerceIn(minLv, maxLv).toShort())
                }
            }
            eq.enabled = eqEnabled
            equalizer = eq

            try {
                val bb = BassBoost(0, sessionId)
                if (bb.strengthSupported) {
                    bb.setStrength(bassBoostStrength.toInt().coerceIn(0, 1000).toShort())
                }
                bb.enabled = eqEnabled
                bassBoost = bb
            } catch (e: Exception) {
                Log.w("SpotixEq", "BassBoost init warning: ${e.message}")
            }
            true
        } catch (e: Exception) {
            Log.e("SpotixEq", "Equalizer attachSession($sessionId) failed: ${e.message}")
            releaseAudioEffects()
            currentAudioSessionId = 0
            false
        }
    }

    private fun handleSetEqualizerEnabled(enabled: Boolean) {
        eqEnabled = enabled
        try {
            equalizer?.enabled = enabled
        } catch (e: Exception) {
            Log.w("SpotixEq", "Equalizer setEnabled warning: ${e.message}")
        }
        try {
            bassBoost?.enabled = enabled
        } catch (e: Exception) {
            Log.w("SpotixEq", "BassBoost setEnabled warning: ${e.message}")
        }
    }

    private fun handleSetBandLevel(band: Int, level: Int) {
        val eq = equalizer
        if (eq == null) {
            eqBandLevels[band] = level.coerceIn(-1500, 1500).toShort()
            return
        }
        try {
            val numBands = eq.numberOfBands.toInt()
            if (band < 0 || band >= numBands) return
            val range = eq.bandLevelRange
            val clamped = level.coerceIn(range[0].toInt(), range[1].toInt()).toShort()
            eqBandLevels[band] = clamped
            eq.setBandLevel(band.toShort(), clamped)
        } catch (e: Exception) {
            Log.w("SpotixEq", "setBandLevel($band, $level) warning: ${e.message}")
        }
    }

    private fun handleSetBassBoost(strength: Int) {
        val clamped = strength.coerceIn(0, 1000).toShort()
        bassBoostStrength = clamped
        try {
            val bb = bassBoost ?: return
            if (bb.strengthSupported) {
                bb.setStrength(clamped)
            }
        } catch (e: Exception) {
            Log.w("SpotixEq", "setBassBoost($strength) warning: ${e.message}")
        }
    }

    private fun handleGetBandInfo(): Map<String, Any> {
        val eq = equalizer
        if (eq == null) {
            return mapOf(
                "numberOfBands" to 5,
                "minLevel" to -1500,
                "maxLevel" to 1500,
                "centerFreqs" to listOf(60, 230, 910, 3600, 14000),
                "bandLevels" to listOf(0, 0, 0, 0, 0),
                "bassBoostSupported" to true,
            )
        }
        return try {
            val numBands = eq.numberOfBands.toInt()
            val range = eq.bandLevelRange
            val centerFreqs = (0 until numBands).map { b ->
                eq.getCenterFreq(b.toShort()) / 1000
            }
            val bandLevels = (0 until numBands).map { b ->
                eq.getBandLevel(b.toShort()).toInt()
            }
            mapOf(
                "numberOfBands" to numBands,
                "minLevel" to range[0].toInt(),
                "maxLevel" to range[1].toInt(),
                "centerFreqs" to centerFreqs,
                "bandLevels" to bandLevels,
                "bassBoostSupported" to (bassBoost?.strengthSupported ?: false),
            )
        } catch (e: Exception) {
            Log.w("SpotixEq", "getBandInfo warning: ${e.message}")
            mapOf(
                "numberOfBands" to 5,
                "minLevel" to -1500,
                "maxLevel" to 1500,
                "centerFreqs" to listOf(60, 230, 910, 3600, 14000),
                "bandLevels" to listOf(0, 0, 0, 0, 0),
                "bassBoostSupported" to true,
            )
        }
    }

    private fun ensureNewPipeInitialized() {
        if (!isNewPipeInitialized) {
            synchronized(this) {
                if (!isNewPipeInitialized) {
                    NewPipe.init(NewPipeDownloader.getInstance())
                    isNewPipeInitialized = true
                }
            }
        }
    }

    private fun handleGetAudioStreamUrls(
        videoId: String,
        asList: Boolean,
        result: MethodChannel.Result,
    ) {
        newPipeExecutor.execute {
            try {
                ensureNewPipeInitialized()
                val watchUrl = "https://www.youtube.com/watch?v=$videoId"
                val extractor = ServiceList.YouTube.getStreamExtractor(watchUrl)
                extractor.fetchPage()

                val validStreams = extractor.audioStreams
                    .filter { it.isUrl && it.content.isNotBlank() }

                if (validStreams.isEmpty()) {
                    mainHandler.post {
                        result.error(
                            "NEWPIPE_ERROR",
                            "No audio streams found for video $videoId",
                            null,
                        )
                    }
                    return@execute
                }

                fun isM4a(stream: org.schabi.newpipe.extractor.stream.AudioStream): Boolean {
                    return stream.format == MediaFormat.M4A ||
                        stream.format?.mimeType?.contains("mp4", ignoreCase = true) == true
                }

                val m4aPreferred = validStreams
                    .filter { isM4a(it) && it.averageBitrate in 96..192 }
                    .sortedByDescending { it.averageBitrate }
                val m4aOther = validStreams
                    .filter { isM4a(it) && it.averageBitrate !in 96..192 }
                    .sortedByDescending { it.averageBitrate }
                val otherAudio = validStreams
                    .filter { !isM4a(it) }
                    .sortedByDescending { it.averageBitrate }

                val orderedUrls = (m4aPreferred + m4aOther + otherAudio)
                    .map { it.content.trim() }
                    .filter { it.isNotBlank() }
                    .distinct()

                if (orderedUrls.isEmpty()) {
                    mainHandler.post {
                        result.error(
                            "NEWPIPE_ERROR",
                            "No valid audio stream URLs for video $videoId",
                            null,
                        )
                    }
                    return@execute
                }

                mainHandler.post {
                    if (asList) {
                        result.success(orderedUrls)
                    } else {
                        result.success(orderedUrls.first())
                    }
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error(
                        "NEWPIPE_ERROR",
                        e.message ?: e.javaClass.simpleName,
                        null,
                    )
                }
            }
        }
    }

    private fun handleSaveAudioToMusic(
        tempPath: String,
        fileName: String,
        title: String?,
        artist: String?,
        mimeType: String,
        result: MethodChannel.Result,
    ) {
        newPipeExecutor.execute {
            try {
                val sourceFile = File(tempPath)
                if (!sourceFile.exists()) {
                    mainHandler.post {
                        result.error("FILE_NOT_FOUND", "Temp file missing", null)
                    }
                    return@execute
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val values = ContentValues().apply {
                        put(MediaStore.Audio.Media.DISPLAY_NAME, fileName)
                        put(MediaStore.Audio.Media.MIME_TYPE, mimeType)
                        put(
                            MediaStore.Audio.Media.RELATIVE_PATH,
                            "${Environment.DIRECTORY_MUSIC}/Spotix",
                        )
                        put(MediaStore.Audio.Media.IS_MUSIC, 1)
                        put(MediaStore.Audio.Media.IS_PENDING, 1)
                        if (!title.isNullOrBlank()) {
                            put(MediaStore.Audio.Media.TITLE, title)
                        }
                        if (!artist.isNullOrBlank()) {
                            put(MediaStore.Audio.Media.ARTIST, artist)
                        }
                    }

                    val uri = contentResolver.insert(
                        MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                        values,
                    )
                    if (uri == null) {
                        mainHandler.post {
                            result.error("MEDIASTORE_ERROR", "Failed to create MediaStore entry", null)
                        }
                        return@execute
                    }

                    contentResolver.openOutputStream(uri)?.use { out ->
                        sourceFile.inputStream().use { input ->
                            input.copyTo(out)
                        }
                    } ?: run {
                        contentResolver.delete(uri, null, null)
                        mainHandler.post {
                            result.error("MEDIASTORE_ERROR", "Failed to open output stream", null)
                        }
                        return@execute
                    }

                    values.clear()
                    values.put(MediaStore.Audio.Media.IS_PENDING, 0)
                    contentResolver.update(uri, values, null, null)

                    val insertedId = try {
                        ContentUris.parseId(uri)
                    } catch (_: Exception) {
                        null
                    }

                    mainHandler.post {
                        result.success(
                            mapOf(
                                "location" to "Music/Spotix/$fileName",
                                "songId" to insertedId,
                                "fileName" to fileName,
                            ),
                        )
                    }
                } else {
                    @Suppress("DEPRECATION")
                    val musicDir = Environment.getExternalStoragePublicDirectory(
                        Environment.DIRECTORY_MUSIC,
                    )
                    val spotixDir = File(musicDir, "Spotix")
                    if (!spotixDir.exists()) {
                        spotixDir.mkdirs()
                    }
                    val destFile = File(spotixDir, fileName)
                    sourceFile.copyTo(destFile, overwrite = true)

                    MediaScannerConnection.scanFile(
                        applicationContext,
                        arrayOf(destFile.absolutePath),
                        arrayOf(mimeType),
                    ) { _, scannedUri ->
                        val scannedId = try {
                            scannedUri?.let { ContentUris.parseId(it) }
                        } catch (_: Exception) {
                            null
                        }
                        mainHandler.post {
                            result.success(
                                mapOf(
                                    "location" to destFile.absolutePath,
                                    "songId" to scannedId,
                                    "fileName" to fileName,
                                ),
                            )
                        }
                    }
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("SAVE_ERROR", e.message ?: e.javaClass.simpleName, null)
                }
            }
        }
    }

    override fun onDestroy() {
        newPipeExecutor.shutdown()
        super.onDestroy()
    }

    private fun handleShareAudioToPackage(
        songId: Long,
        packageName: String,
        text: String?,
        result: MethodChannel.Result,
    ) {
        val uri = ContentUris.withAppendedId(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            songId,
        )
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "audio/*"
            putExtra(Intent.EXTRA_STREAM, uri)
            if (!text.isNullOrBlank()) {
                putExtra(Intent.EXTRA_TEXT, text)
            }
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            setPackage(packageName)
        }

        try {
            if (intent.resolveActivity(packageManager) == null) {
                result.success(false)
                return
            }
            startActivity(intent)
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            result.success(false)
        } catch (e: Exception) {
            result.error("SHARE_ERROR", e.message, null)
        }
    }

    private fun handleDeleteAudio(
        songId: Long,
        filePath: String?,
        result: MethodChannel.Result,
    ) {
        if (pendingDeleteResult != null) {
            result.error("BUSY", "Another delete request is already in progress", null)
            return
        }

        val uri = ContentUris.withAppendedId(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            songId,
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val pendingIntent = MediaStore.createDeleteRequest(
                    contentResolver,
                    listOf(uri),
                )
                pendingDeleteResult = result
                startIntentSenderForResult(
                    pendingIntent.intentSender,
                    DELETE_REQUEST_CODE,
                    null,
                    0,
                    0,
                    0,
                )
                return
            }

            val deletedRows = contentResolver.delete(uri, null, null)
            if (deletedRows > 0) {
                result.success(true)
            } else if (!filePath.isNullOrEmpty()) {
                val deletedFile = File(filePath).delete()
                result.success(deletedFile)
            } else {
                result.success(false)
            }
        } catch (securityEx: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                securityEx is RecoverableSecurityException
            ) {
                pendingDeleteResult = result
                startIntentSenderForResult(
                    securityEx.userAction.actionIntent.intentSender,
                    DELETE_REQUEST_CODE,
                    null,
                    0,
                    0,
                    0,
                )
            } else {
                result.error("SECURITY_ERROR", securityEx.message, null)
            }
        } catch (e: Exception) {
            result.error("DELETE_ERROR", e.message, null)
        }
    }

    private fun encodeCoverToJpegBytes(coverFile: File): ByteArray? {
        val originalBitmap = BitmapFactory.decodeFile(coverFile.absolutePath) ?: return null
        val maxSide = 500
        val width = originalBitmap.width
        val height = originalBitmap.height

        val scaledBitmap = if (width > maxSide || height > maxSide) {
            val scale = maxSide.toFloat() / maxOf(width, height).toFloat()
            val targetWidth = (width * scale).toInt().coerceAtLeast(1)
            val targetHeight = (height * scale).toInt().coerceAtLeast(1)
            Bitmap.createScaledBitmap(originalBitmap, targetWidth, targetHeight, true)
        } else {
            originalBitmap
        }

        return try {
            val baos = ByteArrayOutputStream()
            scaledBitmap.compress(Bitmap.CompressFormat.JPEG, 78, baos)
            baos.toByteArray()
        } finally {
            if (scaledBitmap !== originalBitmap) {
                scaledBitmap.recycle()
            }
            originalBitmap.recycle()
        }
    }

    private fun writeTagsToFile(
        file: File,
        title: String?,
        artist: String?,
        coverPath: String?,
    ) {
        TagOptionSingleton.getInstance().isAndroid = true
        val audioFile = AudioFileIO.read(file)
        val tag = audioFile.tagOrCreateAndSetDefault

        if (!title.isNullOrBlank()) {
            val trimmedTitle = title.trim()
            tag.setField(FieldKey.TITLE, trimmedTitle)
            if (tag.getFirst(FieldKey.ALBUM).isNullOrBlank()) {
                tag.setField(FieldKey.ALBUM, trimmedTitle)
            }
        }
        if (!artist.isNullOrBlank()) {
            tag.setField(FieldKey.ARTIST, artist.trim())
        }
        if (!coverPath.isNullOrBlank()) {
            val coverFile = File(coverPath)
            if (coverFile.exists()) {
                try {
                    val jpegBytes = encodeCoverToJpegBytes(coverFile)
                    if (jpegBytes != null && jpegBytes.isNotEmpty()) {
                        tag.deleteArtworkField()
                        if (tag is Mp4Tag) {
                            tag.setField(Mp4TagCoverField(jpegBytes))
                        } else {
                            val artwork = AndroidArtwork().apply {
                                binaryData = jpegBytes
                                mimeType = "image/jpeg"
                                pictureType = PictureTypes.DEFAULT_ID
                            }
                            tag.setField(artwork)
                        }
                        Log.d(
                            "SpotixTags",
                            "Embedded JPEG artwork (${jpegBytes.size} bytes) into ${file.name} (tagClass=${tag.javaClass.simpleName})",
                        )
                    } else {
                        Log.w("SpotixTags", "Failed to decode cover image: $coverPath")
                    }
                } catch (e: Exception) {
                    Log.e("SpotixTags", "Error embedding artwork into ${file.name}: ${e.message}", e)
                }
            }
        }
        audioFile.commit()

        try {
            val verifyAudio = AudioFileIO.read(file)
            val firstArt = verifyAudio.tag?.firstArtwork
            Log.d(
                "SpotixTags",
                "Verify commit: file=${file.name} ext=${file.extension} " +
                    "firstArtworkNull=${firstArt == null} " +
                    "artBytes=${firstArt?.binaryData?.size ?: 0}",
            )
        } catch (e: Exception) {
            Log.w("SpotixTags", "Verify read failed for ${file.name}: ${e.message}")
        }
    }

    private fun handleWriteAudioTags(
        path: String?,
        songId: Long?,
        title: String?,
        artist: String?,
        coverPath: String?,
        result: MethodChannel.Result,
    ) {
        Log.d(
            "SpotixTags",
            "handleWriteAudioTags: songId=$songId path=$path coverPath=$coverPath title=$title artist=$artist",
        )
        newPipeExecutor.execute {
            // Case 1: Direct file tagging (e.g. temp file in app cache before saving to MediaStore)
            if (songId == null) {
                val targetFile = path?.let { File(it) }
                if (targetFile == null || !targetFile.exists()) {
                    mainHandler.post {
                        result.error("FILE_NOT_FOUND", "Audio file not found", null)
                    }
                    return@execute
                }
                try {
                    writeTagsToFile(targetFile, title, artist, coverPath)
                    mainHandler.post { result.success(true) }
                } catch (e: Exception) {
                    mainHandler.post {
                        result.error("TAG_ERROR", e.message ?: e.javaClass.simpleName, null)
                    }
                }
                return@execute
            }

            // Case 2: Existing MediaStore song (may require Scoped Storage write permission)
            val uri = ContentUris.withAppendedId(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                songId,
            )
            val ext = path?.substringAfterLast('.', "")?.takeIf { it.isNotBlank() } ?: "m4a"
            val tempTaggedFile = File(cacheDir, "spotix_tag_${songId}_${System.currentTimeMillis()}.$ext")

            try {
                val copied = contentResolver.openInputStream(uri)?.use { input ->
                    tempTaggedFile.outputStream().use { out -> input.copyTo(out) }
                    true
                } ?: false

                if (!copied && !path.isNullOrBlank() && File(path).exists()) {
                    File(path).copyTo(tempTaggedFile, overwrite = true)
                }

                if (!tempTaggedFile.exists() || tempTaggedFile.length() == 0L) {
                    tempTaggedFile.delete()
                    mainHandler.post {
                        result.error("FILE_NOT_FOUND", "Could not read audio file", null)
                    }
                    return@execute
                }

                writeTagsToFile(tempTaggedFile, title, artist, coverPath)

                try {
                    commitTempTaggedFileToMediaStore(
                        tempFile = tempTaggedFile,
                        uri = uri,
                        originalPath = path,
                        title = title,
                        artist = artist,
                        result = result,
                    )
                } catch (securityEx: SecurityException) {
                    if (pendingWriteRequest != null) {
                        tempTaggedFile.delete()
                        mainHandler.post {
                            result.error("BUSY", "Another write request is in progress", null)
                        }
                        return@execute
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        val pendingIntent = MediaStore.createWriteRequest(
                            contentResolver,
                            listOf(uri),
                        )
                        pendingWriteRequest = PendingWriteRequest(
                            tempFile = tempTaggedFile,
                            uri = uri,
                            originalPath = path,
                            title = title,
                            artist = artist,
                            result = result,
                        )
                        mainHandler.post {
                            startIntentSenderForResult(
                                pendingIntent.intentSender,
                                WRITE_REQUEST_CODE,
                                null,
                                0,
                                0,
                                0,
                            )
                        }
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                        securityEx is RecoverableSecurityException
                    ) {
                        pendingWriteRequest = PendingWriteRequest(
                            tempFile = tempTaggedFile,
                            uri = uri,
                            originalPath = path,
                            title = title,
                            artist = artist,
                            result = result,
                        )
                        mainHandler.post {
                            startIntentSenderForResult(
                                securityEx.userAction.actionIntent.intentSender,
                                WRITE_REQUEST_CODE,
                                null,
                                0,
                                0,
                                0,
                            )
                        }
                    } else {
                        tempTaggedFile.delete()
                        mainHandler.post {
                            result.error("SECURITY_ERROR", securityEx.message, null)
                        }
                    }
                }
            } catch (e: Exception) {
                tempTaggedFile.delete()
                mainHandler.post {
                    result.error("TAG_ERROR", e.message ?: e.javaClass.simpleName, null)
                }
            }
        }
    }

    private fun commitTempTaggedFileToMediaStore(
        tempFile: File,
        uri: Uri,
        originalPath: String?,
        title: String?,
        artist: String?,
        result: MethodChannel.Result,
    ) {
        val pfd = contentResolver.openFileDescriptor(uri, "rwt")
            ?: throw IllegalStateException("Failed to open ParcelFileDescriptor for $uri")

        pfd.use { descriptor ->
            FileOutputStream(descriptor.fileDescriptor).use { out ->
                out.channel.truncate(0)
                tempFile.inputStream().use { input ->
                    input.copyTo(out)
                }
                out.fd.sync()
            }
        }
        Log.d("SpotixTags", "Committed ${tempFile.length()} bytes to $uri")

        val committedSize = tempFile.length()
        val values = ContentValues().apply {
            if (!title.isNullOrBlank()) {
                put(MediaStore.Audio.Media.TITLE, title.trim())
                put(MediaStore.Audio.Media.ALBUM, title.trim())
            }
            if (!artist.isNullOrBlank()) put(MediaStore.Audio.Media.ARTIST, artist.trim())
            put(MediaStore.MediaColumns.DATE_MODIFIED, System.currentTimeMillis() / 1000L)
            put(MediaStore.MediaColumns.SIZE, committedSize)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.Audio.Media.IS_PENDING, 0)
            }
        }
        try {
            contentResolver.update(uri, values, null, null)
            contentResolver.notifyChange(uri, null)
        } catch (e: Exception) {
            Log.w("SpotixTags", "MediaStore update/notify warning for $uri: ${e.message}")
        }

        tempFile.delete()

        // Verify artwork in the final committed file
        try {
            val directFile = originalPath?.let { File(it) }?.takeIf { it.exists() && it.canRead() }
            if (directFile != null) {
                val finalAudio = AudioFileIO.read(directFile)
                val artSize = finalAudio.tag?.firstArtwork?.binaryData?.size ?: 0
                Log.d(
                    "SpotixTags",
                    "Final file verify (direct): path=${directFile.name} artBytes=$artSize",
                )
            } else {
                val ext = originalPath?.substringAfterLast('.', "")?.takeIf { it.isNotBlank() } ?: "m4a"
                val verifyTmp = File(cacheDir, "spotix_verify_${System.currentTimeMillis()}.$ext")
                try {
                    contentResolver.openInputStream(uri)?.use { input ->
                        verifyTmp.outputStream().use { out -> input.copyTo(out) }
                    }
                    if (verifyTmp.exists() && verifyTmp.length() > 0L) {
                        val finalAudio = AudioFileIO.read(verifyTmp)
                        val artSize = finalAudio.tag?.firstArtwork?.binaryData?.size ?: 0
                        Log.d(
                            "SpotixTags",
                            "Final file verify (MediaStore uri): uri=$uri artBytes=$artSize",
                        )
                    }
                } finally {
                    verifyTmp.delete()
                }
            }
        } catch (e: Exception) {
            Log.w("SpotixTags", "Final file verify warning: ${e.message}")
        }

        if (!originalPath.isNullOrBlank()) {
            val ext = originalPath.substringAfterLast('.', "").lowercase()
            val scanMime = when (ext) {
                "mp3" -> "audio/mpeg"
                "flac" -> "audio/flac"
                "ogg" -> "audio/ogg"
                "wav" -> "audio/wav"
                "webm" -> "audio/webm"
                else -> "audio/mp4"
            }
            MediaScannerConnection.scanFile(
                applicationContext,
                arrayOf(originalPath),
                arrayOf(scanMime),
            ) { scannedPath, scannedUri ->
                Log.d("SpotixTags", "MediaScanner finished: path=$scannedPath uri=$scannedUri")
                mainHandler.post { result.success(true) }
            }
        } else {
            mainHandler.post { result.success(true) }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == DELETE_REQUEST_CODE) {
            pendingDeleteResult?.success(resultCode == Activity.RESULT_OK)
            pendingDeleteResult = null
            return
        }
        if (requestCode == WRITE_REQUEST_CODE) {
            val pending = pendingWriteRequest
            pendingWriteRequest = null
            if (pending == null) return

            if (resultCode != Activity.RESULT_OK) {
                pending.tempFile.delete()
                pending.result.success(false)
                return
            }

            newPipeExecutor.execute {
                try {
                    commitTempTaggedFileToMediaStore(
                        tempFile = pending.tempFile,
                        uri = pending.uri,
                        originalPath = pending.originalPath,
                        title = pending.title,
                        artist = pending.artist,
                        result = pending.result,
                    )
                } catch (e: Exception) {
                    pending.tempFile.delete()
                    mainHandler.post {
                        pending.result.error("TAG_ERROR", e.message ?: e.javaClass.simpleName, null)
                    }
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        releaseAudioEffects()
        super.onDestroy()
    }
}
