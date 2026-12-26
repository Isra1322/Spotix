package com.example.spotix

import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ActivityNotFoundException
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.schabi.newpipe.extractor.MediaFormat
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.ServiceList
import java.io.File
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {

    companion object {
        private const val CHANNEL = "com.example.spotix/media_store"
        private const val SHARE_CHANNEL = "com.example.spotix/share"
        private const val NEWPIPE_CHANNEL = "com.example.spotix/newpipe"
        private const val DELETE_REQUEST_CODE = 10042
    }

    private var pendingDeleteResult: MethodChannel.Result? = null
    private val newPipeExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var isNewPipeInitialized = false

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

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == DELETE_REQUEST_CODE) {
            pendingDeleteResult?.success(resultCode == Activity.RESULT_OK)
            pendingDeleteResult = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
