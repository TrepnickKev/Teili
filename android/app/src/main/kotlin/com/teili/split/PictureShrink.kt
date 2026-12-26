package com.teili.split

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.roundToInt

/// Makes a group picture small enough to share with the group: at most
/// [MAX_SIDE] pixels on its longer side and about [TARGET_BYTES] as JPEG,
/// turned upright and without any metadata such as the place it was taken.
class PictureShrink {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun shrink(path: String, result: MethodChannel.Result) {
        worker.execute {
            try {
                val bytes = shrinkSync(path)
                main.post { result.success(bytes) }
            } catch (e: Exception) {
                main.post { result.error("unreadable", e.message, null) }
            }
        }
    }

    private fun shrinkSync(path: String): ByteArray {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) error("not a picture")
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / (sample * 2) >= MAX_SIDE) sample *= 2
        val decoded = BitmapFactory.decodeFile(
            path,
            BitmapFactory.Options().apply { inSampleSize = sample },
        ) ?: error("not a picture")
        var bitmap = upright(decoded, path)
        var side = MAX_SIDE
        while (true) {
            val scaled = scaled(bitmap, side)
            for (quality in intArrayOf(80, 70, 60, 50, 40)) {
                val out = ByteArrayOutputStream()
                scaled.compress(Bitmap.CompressFormat.JPEG, quality, out)
                if (out.size() <= TARGET_BYTES || (side <= MIN_SIDE && quality == 40)) {
                    return out.toByteArray()
                }
            }
            side = (side * 0.75).roundToInt()
            bitmap = scaled
        }
    }

    private fun scaled(b: Bitmap, side: Int): Bitmap {
        val longest = max(b.width, b.height)
        if (longest <= side) return b
        val f = side.toFloat() / longest
        return Bitmap.createScaledBitmap(b, (b.width * f).roundToInt(), (b.height * f).roundToInt(), true)
    }

    private fun upright(b: Bitmap, path: String): Bitmap {
        val degrees = try {
            when (ExifInterface(path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
        } catch (_: Exception) {
            0f
        }
        if (degrees == 0f) return b
        val m = Matrix().apply { postRotate(degrees) }
        return Bitmap.createBitmap(b, 0, 0, b.width, b.height, m, true)
    }

    private companion object {
        const val MAX_SIDE = 960
        const val MIN_SIDE = 400
        const val TARGET_BYTES = 120 * 1024
    }
}
