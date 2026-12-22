package studio.boughlight.boughlight

import android.annotation.TargetApi
import android.app.WallpaperManager
import android.content.ComponentName
import android.content.ContentResolver
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Process
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

private const val CREATE_PNG = 0x424c

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pending: MethodChannel.Result? = null
    private var documentBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WALLPAPER_CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                if (pending != null) {
                    result.error("busy", "Finish the current export first.", null)
                    return@setMethodCallHandler
                }
                pending = result
                when (call.method) {
                    "apply" -> applyWallpaper(call.arguments as? String)
                    "savePng" -> savePng(call.arguments as? ByteArray)
                    else -> {
                        pending = null
                        result.notImplemented()
                    }
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        fail("cancelled", "Export cancelled.")
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun fail(code: String, message: String) {
        documentBytes = null
        pending?.error(code, message, null)
        pending = null
    }

    private fun succeed(message: String? = null) {
        pending?.success(message)
        pending = null
    }

    private fun applyWallpaper(snapshot: String?) {
        val invalid = "Expected a JSON scene up to 3 MiB."
        if (snapshot == null) return fail("invalid_snapshot", invalid)
        val request = pending
        WallpaperData.save(noBackupFilesDir, snapshot) { saved ->
            if (pending !== request) return@save
            val error = saved.exceptionOrNull()
            when {
                error is IllegalArgumentException -> fail("invalid_snapshot", invalid)
                error != null -> fail("write_failed", "Could not save the wallpaper scene.")
                isFinishing || isDestroyed -> fail("cancelled", "Wallpaper preview cancelled.")
                else -> try {
                    startActivity(Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER).apply {
                        putExtra(
                            WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT,
                            ComponentName(this@MainActivity, BoughWallpaper::class.java),
                        )
                    })
                    succeed()
                } catch (_: RuntimeException) {
                    fail("preview_unavailable", "This device could not open live wallpaper preview.")
                }
            }
        }
    }

    private fun savePng(bytes: ByteArray?) {
        if (bytes == null || !isPng(bytes)) return fail("invalid_png", "Expected a PNG image.")
        val name = "Boughlight-${System.currentTimeMillis()}.png"
        if (Build.VERSION.SDK_INT >= 29) {
            saveImage { it.insertPng(name, bytes) }
        } else {
            documentBytes = bytes
            try {
                startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "image/png"
                    putExtra(Intent.EXTRA_TITLE, name)
                }, CREATE_PNG)
            } catch (_: RuntimeException) {
                fail("picker_unavailable", "Could not open the system file picker.")
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != CREATE_PNG) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val bytes = documentBytes ?: return
        documentBytes = null
        if (resultCode != RESULT_OK) return fail("cancelled", "Save cancelled.")
        val uri = data?.data
        if (uri == null || uri.scheme != ContentResolver.SCHEME_CONTENT ||
            checkUriPermission(uri, Process.myPid(), Process.myUid(), Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                != PackageManager.PERMISSION_GRANTED
        ) {
            return fail("invalid_destination", "Choose a writable document.")
        }
        saveImage {
            it.writePng(uri, bytes)
            "PNG saved."
        }
    }

    private fun saveImage(write: (ContentResolver) -> String) {
        val request = pending
        val resolver = applicationContext.contentResolver
        WallpaperData.runIo({ write(resolver) }) { result ->
            if (pending !== request) return@runIo
            result.fold(::succeed) { fail("write_failed", "Could not save the PNG. Check available space.") }
        }
    }
}

@TargetApi(29)
private fun ContentResolver.insertPng(name: String, bytes: ByteArray): String {
    val images = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
    val values = ContentValues().apply {
        put(MediaStore.Images.Media.DISPLAY_NAME, name)
        put(MediaStore.Images.Media.MIME_TYPE, "image/png")
        put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Boughlight")
        put(MediaStore.Images.Media.IS_PENDING, 1)
    }
    val uri = insert(images, values) ?: throw IOException("Could not create image")
    try {
        writePng(uri, bytes)
        values.clear()
        values.put(MediaStore.Images.Media.IS_PENDING, 0)
        if (update(uri, values, null, null) != 1) throw IOException("Could not publish image")
        return "Saved to Pictures/Boughlight."
    } catch (error: Exception) {
        delete(uri, null, null)
        throw error
    }
}

private fun ContentResolver.writePng(uri: Uri, bytes: ByteArray) {
    val stream = openOutputStream(uri, "w") ?: throw IOException("Could not open image")
    stream.use { it.write(bytes) }
}
