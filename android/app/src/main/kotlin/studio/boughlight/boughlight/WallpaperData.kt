package studio.boughlight.boughlight

import android.os.Handler
import android.os.Looper
import android.system.Os
import android.util.JsonReader
import android.util.JsonToken
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

internal const val WALLPAPER_CHANNEL = "studio.boughlight/wallpaper"
private const val MAX_BYTES = 3 * 1024 * 1024

internal fun snapshotBytes(value: String): ByteArray? =
    if (value.length > MAX_BYTES) null else value.encodeToByteArray().takeIf { it.size <= MAX_BYTES }

// Check the signature, IHDR and IEND without decoding a second full-size bitmap.
internal fun isPng(bytes: ByteArray): Boolean {
    val header = byteArrayOf(-119, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82)
    val end = byteArrayOf(0, 0, 0, 0, 73, 69, 78, 68, -82, 66, 96, -126)
    return bytes.size >= 57 && header.indices.all { bytes[it] == header[it] } &&
        end.indices.all { bytes[bytes.size - end.size + it] == end[it] }
}

internal object WallpaperData {
    // One process and one queue keep reads, commits and their main-thread replies ordered.
    private val disk = ThreadPoolExecutor(0, 1, 15, TimeUnit.SECONDS, LinkedBlockingQueue())
    private val main = Handler(Looper.getMainLooper())
    private val channels = mutableSetOf<MethodChannel>()

    fun <T> runIo(work: () -> T, done: (Result<T>) -> Unit) {
        disk.execute {
            val result = try {
                Result.success(work())
            } catch (e: Exception) {
                Result.failure(e)
            }
            main.post { done(result) }
        }
    }

    private fun validJson(value: String): Boolean = try {
        JsonReader(value.reader()).use { reader ->
            if (reader.peek() != JsonToken.BEGIN_OBJECT) return false
            reader.skipValue()
            reader.peek() == JsonToken.END_DOCUMENT
        }
    } catch (_: IOException) {
        false
    }

    private fun current(directory: File): String? {
        val file = File(directory, "wallpaper.json")
        if (file.length() !in 1L..MAX_BYTES.toLong()) return null
        return file.readBytes().decodeToString(throwOnInvalidSequence = true).takeIf(::validJson)
    }

    fun save(directory: File, value: String, done: (Result<Unit>) -> Unit) {
        runIo({
            val bytes = requireNotNull(snapshotBytes(value))
            require(validJson(value))
            val target = File(directory, "wallpaper.json")
            val staged = File(directory, "wallpaper.tmp")
            try {
                staged.outputStream().use {
                    it.write(bytes)
                    it.fd.sync()
                }
                Os.rename(staged.path, target.path)
            } finally {
                staged.delete()
            }
        }) { result ->
            if (result.isSuccess) channels.forEach { it.invokeMethod("update", value) }
            done(result)
        }
    }

    fun connect(messenger: BinaryMessenger, directory: File): MethodChannel {
        val channel = MethodChannel(messenger, WALLPAPER_CHANNEL)
        channel.setMethodCallHandler { call, result ->
            if (call.method == "current") {
                runIo({ current(directory) }) {
                    if (channel in channels) result.success(it.getOrNull())
                }
            } else {
                result.notImplemented()
            }
        }
        channels.add(channel)
        return channel
    }

    fun disconnect(channel: MethodChannel) {
        channels.remove(channel)
        channel.setMethodCallHandler(null)
    }
}
