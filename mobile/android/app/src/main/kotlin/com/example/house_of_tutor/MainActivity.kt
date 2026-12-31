package com.example.house_of_tutor

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Saves a downloaded file into the Downloads folder (lib/services/download_service.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "house_of_tutor/downloads")
            .setMethodCallHandler { call, result ->
                if (call.method != "save") {
                    result.notImplemented()
                } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                    // Older Android: the app offers its "Save as" dialog instead.
                    result.success(false)
                } else {
                    try {
                        save(
                            call.argument<String>("name")!!,
                            call.argument<String>("mimeType")!!,
                            call.argument<ByteArray>("bytes")!!,
                        )
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("save_failed", e.message, null)
                    }
                }
            }
    }

    private fun save(name: String, mimeType: String, bytes: ByteArray) {
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IllegalStateException("The file could not be saved.")
        try {
            contentResolver.openOutputStream(uri)!!.use { it.write(bytes) }
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
    }
}
