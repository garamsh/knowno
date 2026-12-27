package app.knowno

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Draws the pages of PDF files as JPEG for Dart, on a thread of its own and one at a time, since
 * the system's renderer holds one page open at once. A failure is a code alone: "password" for a
 * file that asks for one, "unreadable" for one that cannot be opened, and "page" for a page that
 * cannot be drawn. A file closed is deleted where it lies in [copies], the picker's copy of it.
 */
class PdfDrawing(private val copies: File) : MethodChannel.MethodCallHandler {
    private val thread = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** The files open, by the number Dart knows each by; touched on [thread] alone. */
    private val open = mutableMapOf<Int, Pair<File, PdfRenderer>>()
    private var next = 0

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> answer(result) { open(call.argument<String>("path")!!) }
            "draw" -> answer(result) {
                draw(call.argument<Int>("file")!!, call.argument<Int>("page")!!, call.argument<Int>("longSide")!!)
            }
            "close" -> answer(result) { open.remove(call.arguments as Int)?.let(::close) }
            else -> result.notImplemented()
        }
    }

    fun shutDown() {
        thread.execute {
            open.values.forEach(::close)
            open.clear()
        }
        thread.shutdown()
    }

    private fun close(opened: Pair<File, PdfRenderer>) {
        val (file, renderer) = opened
        renderer.close()
        if (file.startsWith(copies)) file.delete()
    }

    private fun open(path: String): Map<String, Any> {
        val file = try {
            ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
        } catch (_: IOException) {
            throw Failed("unreadable")
        }
        val renderer = try {
            PdfRenderer(file)
        } catch (_: SecurityException) {
            file.close()
            throw Failed("password")
        } catch (_: Exception) {
            file.close()
            throw Failed("unreadable")
        }
        if (renderer.pageCount == 0) {
            renderer.close()
            throw Failed("unreadable")
        }
        open[++next] = File(path) to renderer
        return mapOf("file" to next, "pages" to renderer.pageCount)
    }

    private fun draw(file: Int, index: Int, longSide: Int): Map<String, Any> {
        val (_, renderer) = open[file] ?: throw Failed("page")
        try {
            renderer.openPage(index).use { page ->
                val scale = longSide.toDouble() / max(page.width, page.height)
                val width = max(1, (page.width * scale).roundToInt())
                val height = max(1, (page.height * scale).roundToInt())
                val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                try {
                    // A page draws no paper of its own.
                    bitmap.eraseColor(Color.WHITE)
                    page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    val jpeg = ByteArrayOutputStream()
                    bitmap.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, jpeg)
                    return mapOf("jpeg" to jpeg.toByteArray(), "width" to width, "height" to height)
                } finally {
                    bitmap.recycle()
                }
            }
        } catch (_: Exception) {
            throw Failed("page")
        } catch (_: OutOfMemoryError) {
            throw Failed("page")
        }
    }

    /** Does [work] on [thread], and answers [result] with what it gives, on the main one. */
    private fun answer(result: MethodChannel.Result, work: () -> Any?) = thread.execute {
        try {
            val value = work()
            main.post { result.success(if (value === Unit) null else value) }
        } catch (failed: Failed) {
            main.post { result.error(failed.code, null, null) }
        }
    }

    private class Failed(val code: String) : Exception()

    companion object {
        const val CHANNEL = "app.knowno/pdf"
        private const val JPEG_QUALITY = 85
    }
}
