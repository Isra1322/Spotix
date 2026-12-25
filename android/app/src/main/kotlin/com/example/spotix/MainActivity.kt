package com.example.spotix

import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ActivityNotFoundException
import android.content.ContentUris
import android.content.Intent
import android.os.Build
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {

    companion object {
        private const val CHANNEL = "com.example.spotix/media_store"
        private const val SHARE_CHANNEL = "com.example.spotix/share"
        private const val DELETE_REQUEST_CODE = 10042
    }

    private var pendingDeleteResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "deleteAudio") {
                    val songId = call.argument<Number>("id")?.toLong()
                    val filePath = call.argument<String>("path")
                    if (songId == null) {
                        result.error("INVALID_ARGS", "Missing audio id", null)
                        return@setMethodCallHandler
                    }
                    handleDeleteAudio(songId, filePath, result)
                } else {
                    result.notImplemented()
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
