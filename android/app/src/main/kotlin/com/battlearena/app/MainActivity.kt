package com.battlearena.app

import android.content.ContentValues
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : FlutterActivity() {
    private val galleryChannel = "battle_arena/gallery"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, galleryChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveImageToGallery") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                val fileName = call.argument<String>("fileName")?.take(120)
                val mimeType = call.argument<String>("mimeType")
                val supportedImageTypes = setOf(
                    "image/jpeg", "image/png", "image/webp", "image/heic", "image/heif", "image/avif"
                )
                if (bytes == null || bytes.isEmpty() || fileName.isNullOrBlank() ||
                    (mimeType == null || mimeType !in supportedImageTypes)) {
                    result.error("INVALID_IMAGE", "Image data is missing or invalid.", null)
                    return@setMethodCallHandler
                }

                var imageUri: android.net.Uri? = null
                try {
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                        put(MediaStore.Images.Media.MIME_TYPE, mimeType)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Battle Arena")
                            put(MediaStore.Images.Media.IS_PENDING, 1)
                        }
                    }
                    imageUri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                        ?: throw IOException("Android could not create the Gallery image.")
                    contentResolver.openOutputStream(imageUri!!)?.use { stream ->
                        stream.write(bytes)
                        stream.flush()
                    } ?: throw IOException("Android could not open the Gallery image.")
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        val completed = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
                        contentResolver.update(imageUri!!, completed, null, null)
                    }
                    result.success(imageUri.toString())
                } catch (error: Exception) {
                    imageUri?.let { contentResolver.delete(it, null, null) }
                    result.error("GALLERY_SAVE_FAILED", error.message ?: "Unable to save image.", null)
                }
            }
    }
}
