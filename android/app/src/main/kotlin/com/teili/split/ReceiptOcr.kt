package com.teili.split

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.pdf.PdfRenderer
import android.media.ExifInterface
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.os.Handler
import android.os.Looper
import com.googlecode.tesseract.android.TessBaseAPI
import io.flutter.embedding.engine.loader.FlutterLoader
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/// Reads the text of a receipt photo or PDF with Tesseract, on this phone
/// only. PDF pages are drawn with Android's own PdfRenderer and read like
/// photos.
/// The language data ships as Flutter assets and is copied to the app's
/// files once, as Tesseract needs it as plain files.
class ReceiptOcr(private val context: Context, private val loader: FlutterLoader) {
    private val main = Handler(Looper.getMainLooper())

    /// Recognises [path] on a background thread and answers [result] with
    /// the text, or an error.
    fun recognize(path: String, result: MethodChannel.Result) {
        thread(name = "receipt-ocr") {
            val answer = runCatching { read(path) }
            main.post {
                answer.fold(
                    { result.success(it) },
                    { result.error("ocr", it.message, null) },
                )
            }
        }
    }

    /// The number of pages of the PDF at [uri], or the error pdf_locked for
    /// one with a password and pdf_broken for one that cannot be read.
    fun pdfPageCount(uri: String, result: MethodChannel.Result) =
        inBackground(result) { withPdf(uri) { it.pageCount } }

    /// Reads [pages] (counted from 0) of the PDF at [uri] and answers with
    /// their texts, one per page, or the errors of [pdfPageCount].
    fun recognizePdf(uri: String, pages: List<Int>, result: MethodChannel.Result) =
        inBackground(result) {
            withPdf(uri) { pdf ->
                withTesseract { tess ->
                    pages.filter { it in 0 until pdf.pageCount }.map { index ->
                        val bitmap = pdf.openPage(index).use { page -> render(page) }
                        try {
                            ocr(tess, bitmap)
                        } finally {
                            bitmap.recycle()
                        }
                    }
                }
            }
        }

    private fun <T> inBackground(result: MethodChannel.Result, work: () -> T) {
        thread(name = "receipt-ocr") {
            val answer = runCatching(work)
            main.post {
                answer.fold(
                    { result.success(it) },
                    {
                        val code = if (it is PdfProblem) it.code else "ocr"
                        result.error(code, it.message, null)
                    },
                )
            }
        }
    }

    private class PdfProblem(val code: String) : Exception(code)

    /// Opens the PDF straight from the document the person picked, and
    /// closes it again. Some apps hand a document over as a stream, which
    /// PdfRenderer cannot read. Such a one is copied to the cache, opened
    /// and deleted at once, so the copy is gone when reading ends.
    private fun <T> withPdf(uri: String, use: (PdfRenderer) -> T): T {
        val picked = try {
            context.contentResolver.openFileDescriptor(Uri.parse(uri), "r")
        } catch (e: Exception) {
            null
        } ?: throw PdfProblem("pdf_broken")
        val fd = if (seekable(picked)) picked else copied(picked)
        val pdf = try {
            PdfRenderer(fd)
        } catch (e: SecurityException) {
            // PdfRenderer refuses documents with a password this way.
            fd.close()
            throw PdfProblem("pdf_locked")
        } catch (e: Exception) {
            fd.close()
            throw PdfProblem("pdf_broken")
        }
        // Closing the renderer closes the file too.
        return pdf.use(use)
    }

    private fun seekable(fd: ParcelFileDescriptor): Boolean = try {
        Os.lseek(fd.fileDescriptor, 0, OsConstants.SEEK_CUR)
        true
    } catch (e: ErrnoException) {
        false
    }

    private fun copied(stream: ParcelFileDescriptor): ParcelFileDescriptor {
        val file = File.createTempFile("receipt", ".pdf", context.cacheDir)
        try {
            ParcelFileDescriptor.AutoCloseInputStream(stream).use { input ->
                file.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        total += n
                        if (total > MAX_PDF_BYTES) throw PdfProblem("pdf_broken")
                        output.write(buffer, 0, n)
                    }
                }
            }
            return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        } catch (e: PdfProblem) {
            throw e
        } catch (e: Exception) {
            throw PdfProblem("pdf_broken")
        } finally {
            // Open files stay readable after being deleted, so nothing is
            // left behind, also if reading fails.
            file.delete()
        }
    }

    /// A page at 300 dpi, on white, as a PDF page is see-through where
    /// nothing is drawn. A large page is drawn smaller, to at most
    /// [MAX_PIXELS] pixels, the memory of a photo, while a long and narrow
    /// receipt keeps its detail.
    private fun render(page: PdfRenderer.Page): Bitmap {
        val area = page.width.toFloat() * page.height.toFloat()
        val scale = minOf(
            300f / 72f,
            kotlin.math.sqrt(MAX_PIXELS / maxOf(area, 1f)),
        )
        val bitmap = Bitmap.createBitmap(
            maxOf(1, (page.width * scale).toInt()),
            maxOf(1, (page.height * scale).toInt()),
            Bitmap.Config.ARGB_8888,
        )
        bitmap.eraseColor(Color.WHITE)
        page.render(
            bitmap,
            null,
            Matrix().apply { setScale(scale, scale) },
            PdfRenderer.Page.RENDER_MODE_FOR_PRINT,
        )
        return bitmap
    }

    private fun read(path: String): String {
        val bitmap = load(path) ?: throw IllegalArgumentException("Not an image")
        try {
            return withTesseract { ocr(it, bitmap) }
        } finally {
            bitmap.recycle()
        }
    }

    private fun <T> withTesseract(use: (TessBaseAPI) -> T): T {
        val dataPath = prepareData()
        val tess = TessBaseAPI()
        try {
            if (!tess.init(dataPath, LANGUAGES)) throw IllegalStateException("No language data")
            // One block of lines, so a price stays on the line of its item
            // instead of ending up in a column of its own.
            tess.pageSegMode = TessBaseAPI.PageSegMode.PSM_SINGLE_BLOCK
            tess.setVariable("preserve_interword_spaces", "1")
            return use(tess)
        } finally {
            tess.recycle()
        }
    }

    private fun ocr(tess: TessBaseAPI, bitmap: Bitmap): String {
        tess.setImage(bitmap)
        return tess.getUTF8Text() ?: ""
    }

    /// Copies the language data out of the APK, once per install or update.
    @Synchronized
    private fun prepareData(): String {
        val root = File(context.filesDir, "tesseract")
        val dir = File(root, "tessdata").apply { mkdirs() }
        @Suppress("DEPRECATION")
        val installed = context.packageManager
            .getPackageInfo(context.packageName, 0).lastUpdateTime
        for (lang in LANGUAGES.split('+')) {
            val file = File(dir, "$lang.traineddata")
            if (file.isFile && file.lastModified() >= installed) continue
            val key = loader.getLookupKeyForAsset("assets/tessdata/$lang.traineddata")
            val tmp = File(dir, "$lang.traineddata.tmp")
            context.assets.open(key).use { input ->
                tmp.outputStream().use { input.copyTo(it) }
            }
            if (!tmp.renameTo(file)) throw IllegalStateException("Could not store $lang")
        }
        return root.absolutePath
    }

    /// The photo upright, in the one pixel format Tesseract reads, and at
    /// most [MAX_SIDE] pixels on its long side, which is plenty for receipt
    /// text and keeps memory and OCR time low.
    private fun load(path: String): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        // Decode at the largest power of two that stays at or above
        // MAX_SIDE, then scale the rest of the way below.
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= MAX_SIDE) sample *= 2
        var bitmap = BitmapFactory.decodeFile(
            path,
            BitmapFactory.Options().apply {
                inSampleSize = sample
                inPreferredConfig = Bitmap.Config.ARGB_8888
            },
        ) ?: return null
        if (bitmap.config != Bitmap.Config.ARGB_8888) {
            // Such as a 16-bit PNG, which Android decodes as RGBA_F16.
            val converted = bitmap.copy(Bitmap.Config.ARGB_8888, false)
            bitmap.recycle()
            bitmap = converted ?: return null
        }
        val degrees = when (
            ExifInterface(path).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        ) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }
        val scale = minOf(1f, MAX_SIDE.toFloat() / maxOf(bitmap.width, bitmap.height))
        if (degrees == 0f && scale == 1f) return bitmap
        // Scaled and turned in one step, so only one more copy is made.
        val upright = Bitmap.createBitmap(
            bitmap, 0, 0, bitmap.width, bitmap.height,
            Matrix().apply {
                postScale(scale, scale)
                postRotate(degrees)
            },
            true,
        )
        if (upright != bitmap) bitmap.recycle()
        return upright
    }

    companion object {
        const val LANGUAGES = "deu+eng"
        const val MAX_SIDE = 2400

        /// About 6 million pixels, as a 2400 × 2400 photo.
        const val MAX_PIXELS = 2400f * 2400f

        /// A larger PDF is no receipt or invoice.
        const val MAX_PDF_BYTES = 50L * 1024 * 1024
    }
}
