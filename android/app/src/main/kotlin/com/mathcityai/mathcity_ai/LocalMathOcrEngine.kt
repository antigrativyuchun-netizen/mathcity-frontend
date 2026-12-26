package com.mathcityai.mathcity_ai

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import com.googlecode.tesseract.android.TessBaseAPI
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.min

/**
 * 100% on-device, zero-telemetry, Apache 2.0 Tesseract 5.5.1 OCR engine for MathCity AI.
 *
 * - Runs completely offline using bundled `assets/tessdata/eng.traineddata`.
 * - Makes zero network calls and uses zero Google ML Kit / DataTransport / analytics SDKs.
 * - Never fabricates text: returns `readable = false` when text is empty or confidence is low.
 */
class LocalMathOcrEngine(private val appContext: Context) {

    data class OcrOutcome(
        val text: String,
        val confidence: Int,
        val readable: Boolean,
    )

    private val executor = Executors.newSingleThreadExecutor()
    private var tessApi: TessBaseAPI? = null
    private var initialized = false

    fun recognizeBytes(
        imageBytes: ByteArray,
        onResult: (OcrOutcome) -> Unit,
        onError: (String) -> Unit,
    ) {
        executor.execute {
            var decoded: Bitmap? = null
            var processed: Bitmap? = null
            try {
                if (imageBytes.isEmpty()) {
                    onResult(OcrOutcome("", 0, false))
                    return@execute
                }
                val api = ensureInitialized()
                if (api == null) {
                    onError("ocr_init_failed")
                    return@execute
                }

                decoded = decodeScaledBitmap(imageBytes, maxDimension = 1600)
                if (decoded == null) {
                    onResult(OcrOutcome("", 0, false))
                    return@execute
                }

                processed = preprocessForMathOcr(decoded)
                api.setImage(processed)
                val rawText = (api.utF8Text ?: "").trim()
                val confidence = api.meanConfidence()
                api.clear()

                val cleaned = cleanOcrLines(rawText)
                val hasMeaningfulChar = cleaned.any { it.isLetterOrDigit() }
                val readable = hasMeaningfulChar && confidence >= 30
                onResult(
                    OcrOutcome(
                        text = if (readable) cleaned else "",
                        confidence = confidence,
                        readable = readable,
                    ),
                )
            } catch (e: Exception) {
                onError(e.message ?: "ocr_exception")
            } finally {
                if (processed != null && processed !== decoded) {
                    processed.recycle()
                }
                decoded?.recycle()
            }
        }
    }

    fun dispose() {
        executor.execute {
            try {
                tessApi?.recycle()
            } catch (_: Exception) {
            } finally {
                tessApi = null
                initialized = false
            }
        }
    }

    private fun ensureInitialized(): TessBaseAPI? {
        if (initialized && tessApi != null) return tessApi

        val dataDir = File(appContext.filesDir, "mathcity_ocr")
        val tessDir = File(dataDir, "tessdata")
        if (!tessDir.exists()) {
            tessDir.mkdirs()
        }
        val trainedData = File(tessDir, "eng.traineddata")
        if (!trainedData.exists() || trainedData.length() < 100_000L) {
            appContext.assets.open("tessdata/eng.traineddata").use { input ->
                FileOutputStream(trainedData).use { output ->
                    input.copyTo(output)
                }
            }
        }

        val api = TessBaseAPI()
        val ok = api.init(dataDir.absolutePath, "eng")
        if (!ok) {
            api.recycle()
            return null
        }
        api.pageSegMode = TessBaseAPI.PageSegMode.PSM_AUTO
        api.setVariable("preserve_interword_spaces", "1")
        tessApi = api
        initialized = true
        return api
    }

    private fun decodeScaledBitmap(bytes: ByteArray, maxDimension: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

        var sample = 1
        var w = bounds.outWidth
        var h = bounds.outHeight
        while (max(w, h) > maxDimension) {
            sample *= 2
            w /= 2
            h /= 2
        }

        val opts = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
    }

    /**
     * Converts to contrast-stretched grayscale ARGB_8888 bitmap so printed/handwritten
     * math on paper or screens reads cleanly even under uneven phone lighting.
     */
    private fun preprocessForMathOcr(source: Bitmap): Bitmap {
        val width = source.width
        val height = source.height
        val pixels = IntArray(width * height)
        source.getPixels(pixels, 0, width, 0, 0, width, height)

        val luma = IntArray(pixels.size)
        var minL = 255
        var maxL = 0
        for (i in pixels.indices) {
            val c = pixels[i]
            val r = Color.red(c)
            val g = Color.green(c)
            val b = Color.blue(c)
            val y = (r * 77 + g * 150 + b * 29) shr 8
            luma[i] = y
            if (y < minL) minL = y
            if (y > maxL) maxL = y
        }

        val range = max(1, maxL - minL)
        val outPixels = IntArray(pixels.size)
        for (i in luma.indices) {
            val stretched = if (range < 24) {
                luma[i]
            } else {
                min(255, max(0, ((luma[i] - minL) * 255) / range))
            }
            outPixels[i] = Color.rgb(stretched, stretched, stretched)
        }

        return Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).apply {
            setPixels(outPixels, 0, width, 0, 0, width, height)
        }
    }

    private fun cleanOcrLines(raw: String): String {
        return raw
            .replace("\r\n", "\n")
            .split("\n")
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .joinToString(" ")
            .replace(Regex("\\s+"), " ")
            .trim()
    }
}
