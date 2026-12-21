package com.teili.split

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import com.googlecode.tesseract.android.TessBaseAPI
import io.flutter.embedding.engine.loader.FlutterLoader
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/// Reads the text of a receipt photo with Tesseract, on this phone only.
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

    private fun read(path: String): String {
        val dataPath = prepareData()
        val bitmap = load(path) ?: throw IllegalArgumentException("Not an image")
        val tess = TessBaseAPI()
        try {
            if (!tess.init(dataPath, LANGUAGES)) throw IllegalStateException("No language data")
            // One block of lines, so a price stays on the line of its item
            // instead of ending up in a column of its own.
            tess.pageSegMode = TessBaseAPI.PageSegMode.PSM_SINGLE_BLOCK
            tess.setVariable("preserve_interword_spaces", "1")
            tess.setImage(bitmap)
            return tess.getUTF8Text() ?: ""
        } finally {
            tess.recycle()
            bitmap.recycle()
        }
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
    }
}
