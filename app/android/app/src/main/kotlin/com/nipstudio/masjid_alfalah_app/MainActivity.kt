package com.nipstudio.masjid_alfalah_app

import android.app.Activity
import android.app.UiModeManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    private val CHANNEL = "masjid_alfalah/device"
    private val PICK_IMAGE_REQ = 9021
    private var pendingImageResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isTelevision" -> {
                    val uiModeManager = getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
                    val isTvUiMode = uiModeManager?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
                    val hasLeanback = packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
                    val noTouch = !packageManager.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN)
                    result.success(isTvUiMode || hasLeanback || noTouch)
                }
                "playAlarm" -> {
                    val type = call.argument<String>("type") ?: "sholat"
                    Thread {
                        try {
                            when (type) {
                                "iqomah" -> playIqomahPattern()
                                "tick" -> playToneSequence(listOf(ToneStep(BEEP_FREQ_HZ, 200, 0)))
                                else -> playSholatPattern()
                            }
                        } catch (_: Exception) {}
                    }.start()
                    result.success(true)
                }
                "pickImage" -> {
                    if (pendingImageResult != null) {
                        result.error("ALREADY_ACTIVE", "Pemilih gambar sedang aktif", null)
                        return@setMethodCallHandler
                    }
                    pendingImageResult = result
                    val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                        type = "image/*"
                        addCategory(Intent.CATEGORY_OPENABLE)
                    }
                    startActivityForResult(Intent.createChooser(intent, "Pilih Gambar Banner TV"), PICK_IMAGE_REQ)
                }
                "compressQris" -> {
                    val rawBytes = call.argument<ByteArray>("bytes")
                    if (rawBytes == null || rawBytes.isEmpty()) {
                        result.error("EMPTY_BYTES", "Data gambar kosong", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val src = BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size)
                            if (src == null) {
                                runOnUiThread { result.error("DECODE_ERR", "Gagal membaca bitmap", null) }
                                return@Thread
                            }
                            val maxDim = 600f
                            val srcW = src.width.toFloat()
                            val srcH = src.height.toFloat()
                            val scale = minOf(1f, minOf(maxDim / srcW, maxDim / srcH))
                            val targetW = (srcW * scale).toInt().coerceAtLeast(1)
                            val targetH = (srcH * scale).toInt().coerceAtLeast(1)

                            val outBmp = Bitmap.createBitmap(targetW, targetH, Bitmap.Config.ARGB_8888)
                            val canvas = Canvas(outBmp)
                            canvas.drawColor(Color.WHITE)
                            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                            canvas.drawBitmap(
                                src,
                                Rect(0, 0, src.width, src.height),
                                RectF(0f, 0f, targetW.toFloat(), targetH.toFloat()),
                                paint
                            )

                            val baos = java.io.ByteArrayOutputStream()
                            outBmp.compress(Bitmap.CompressFormat.JPEG, 88, baos)
                            val compressed = baos.toByteArray()
                            src.recycle()
                            outBmp.recycle()

                            runOnUiThread {
                                result.success(
                                    mapOf(
                                        "bytes" to compressed,
                                        "width" to targetW,
                                        "height" to targetH,
                                        "mimeType" to "image/jpeg"
                                    )
                                )
                            }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("COMPRESS_ERR", e.message, null) }
                        }
                    }.start()
                }
                "compressBanner" -> {
                    val rawBytes = call.argument<ByteArray>("bytes")
                    val fitMode = call.argument<String>("fitMode") ?: "cover"
                    if (rawBytes == null || rawBytes.isEmpty()) {
                        result.error("EMPTY_BYTES", "Data gambar kosong", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val src = BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size)
                            if (src == null) {
                                runOnUiThread { result.error("DECODE_ERR", "Gagal membaca bitmap", null) }
                                return@Thread
                            }
                            val targetW = 1280
                            val targetH = 720
                            val outBmp = Bitmap.createBitmap(targetW, targetH, Bitmap.Config.ARGB_8888)
                            val canvas = Canvas(outBmp)
                            canvas.drawColor(Color.parseColor("#022C22"))

                            val srcW = src.width.toFloat()
                            val srcH = src.height.toFloat()
                            val dstW = targetW.toFloat()
                            val dstH = targetH.toFloat()
                            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

                            if (fitMode == "cover") {
                                val scale = maxOf(dstW / srcW, dstH / srcH)
                                val scaledW = dstW / scale
                                val scaledH = dstH / scale
                                val dx = ((srcW - scaledW) / 2f).toInt()
                                val dy = ((srcH - scaledH) / 2f).toInt()
                                val srcRect = Rect(dx, dy, (dx + scaledW).toInt(), (dy + scaledH).toInt())
                                val dstRect = RectF(0f, 0f, dstW, dstH)
                                canvas.drawBitmap(src, srcRect, dstRect, paint)
                            } else {
                                val scale = minOf(dstW / srcW, dstH / srcH)
                                val drawW = srcW * scale
                                val drawH = srcH * scale
                                val dx = (dstW - drawW) / 2f
                                val dy = (dstH - drawH) / 2f
                                val srcRect = Rect(0, 0, src.width, src.height)
                                val dstRect = RectF(dx, dy, dx + drawW, dy + drawH)
                                canvas.drawBitmap(src, srcRect, dstRect, paint)
                            }

                            val baos = java.io.ByteArrayOutputStream()
                            // Kompresi JPEG kualitas 85%: ukuran file ringan (~100-220 KB) namun tetap tajam HD di TV
                            outBmp.compress(Bitmap.CompressFormat.JPEG, 85, baos)
                            val compressed = baos.toByteArray()
                            src.recycle()
                            outBmp.recycle()

                            runOnUiThread {
                                result.success(
                                    mapOf(
                                        "bytes" to compressed,
                                        "width" to targetW,
                                        "height" to targetH,
                                        "mimeType" to "image/jpeg"
                                    )
                                )
                            }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("COMPRESS_ERR", e.message, null) }
                        }
                    }.start()
                }
                "shareReport" -> {
                    val subject = call.argument<String>("subject") ?: "Laporan Masjid Al-Falah"
                    val text = call.argument<String>("text") ?: ""
                    val filePath = call.argument<String>("filePath")
                    val sendIntent = Intent(Intent.ACTION_SEND)
                    var isFileAttached = false

                    if (!filePath.isNullOrEmpty()) {
                        val file = java.io.File(filePath)
                        if (file.exists()) {
                            try {
                                val uri = androidx.core.content.FileProvider.getUriForFile(
                                    context,
                                    "${context.packageName}.fileprovider",
                                    file
                                )
                                sendIntent.type = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                                sendIntent.putExtra(Intent.EXTRA_STREAM, uri)
                                sendIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                isFileAttached = true
                            } catch (_: Exception) {}
                        }
                    }

                    if (!isFileAttached) {
                        sendIntent.type = "text/plain"
                        sendIntent.putExtra(Intent.EXTRA_TEXT, text)
                    }

                    sendIntent.putExtra(Intent.EXTRA_SUBJECT, subject)
                    val shareIntent = Intent.createChooser(sendIntent, "Bagikan Laporan Excel via").apply {
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(shareIntent)
                    result.success(true)
                }
                "shareFile" -> {
                    val filePath = call.argument<String>("filePath")
                    val subject = call.argument<String>("subject") ?: "Laporan Excel Masjid Al-Falah"
                    if (filePath != null) {
                        val file = java.io.File(filePath)
                        if (file.exists()) {
                            try {
                                val uri = androidx.core.content.FileProvider.getUriForFile(
                                    context,
                                    "${context.packageName}.fileprovider",
                                    file
                                )
                                val mimeType = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                    type = mimeType
                                    putExtra(Intent.EXTRA_SUBJECT, subject)
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                val chooser = Intent.createChooser(sendIntent, "Bagikan File Excel via").apply {
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                startActivity(chooser)
                                result.success(true)
                                return@setMethodCallHandler
                            } catch (e: Exception) {
                                result.error("SHARE_ERROR", e.message, null)
                                return@setMethodCallHandler
                            }
                        }
                    }
                    result.error("FILE_NOT_FOUND", "File Excel tidak ditemukan pada perangkat", null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PICK_IMAGE_REQ) {
            val res = pendingImageResult
            pendingImageResult = null
            if (res == null) return

            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res.success(null)
                return
            }

            try {
                val uri = data.data!!
                val mimeType = contentResolver.getType(uri) ?: "image/jpeg"
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (bytes == null || bytes.isEmpty()) {
                    res.error("READ_ERROR", "Gagal membaca file gambar", null)
                    return
                }
                val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)

                res.success(
                    mapOf(
                        "bytes" to bytes,
                        "width" to opts.outWidth,
                        "height" to opts.outHeight,
                        "mimeType" to mimeType
                    )
                )
            } catch (e: Exception) {
                res.error("PICK_ERROR", e.message, null)
            }
        }
    }

    private data class ToneStep(val freqHz: Double, val durationMs: Int, val pauseAfterMs: Int)

    // Murni 1 frekuensi tunggal (1000 Hz - satu nada beep murni tanpa campuran frekuensi lain)
    private val BEEP_FREQ_HZ = 1000.0

    // Alarm Masuk Waktu Sholat: Satu nada murni (1000 Hz)
    private fun playSholatPattern() {
        val steps = listOf(
            ToneStep(BEEP_FREQ_HZ, 400, 180),
            ToneStep(BEEP_FREQ_HZ, 400, 180),
            ToneStep(BEEP_FREQ_HZ, 400, 180),
            ToneStep(BEEP_FREQ_HZ, 800, 0)
        )
        playToneSequence(steps)
    }

    // Alarm Waktu Iqomah Tiba: Satu nada murni (1000 Hz)
    private fun playIqomahPattern() {
        val steps = listOf(
            ToneStep(BEEP_FREQ_HZ, 250, 130),
            ToneStep(BEEP_FREQ_HZ, 250, 130),
            ToneStep(BEEP_FREQ_HZ, 250, 130),
            ToneStep(BEEP_FREQ_HZ, 1500, 0)
        )
        playToneSequence(steps)
    }

    private fun playToneSequence(steps: List<ToneStep>) {
        val sampleRate = 44100
        val totalMs = steps.sumOf { it.durationMs + it.pauseAfterMs }
        val totalSamples = (sampleRate * totalMs) / 1000
        if (totalSamples <= 0) return

        val pcm = ShortArray(totalSamples)
        var cursor = 0

        for (step in steps) {
            val toneSamples = (sampleRate * step.durationMs) / 1000
            val fadeSamples = (sampleRate * 8) / 1000
            for (i in 0 until toneSamples) {
                if (cursor >= totalSamples) break
                var env = 1.0
                if (i < fadeSamples) {
                    env = i.toDouble() / fadeSamples
                } else if (i > toneSamples - fadeSamples) {
                    env = (toneSamples - i).toDouble() / fadeSamples
                }
                val t = i.toDouble() / sampleRate
                // Gelombang sinus 1 nada murni (1000 Hz) tanpa harmonik ganda
                val pureWave = sin(2.0 * PI * step.freqHz * t)
                val sample = (pureWave * env * 32700).toInt().coerceIn(-32767, 32767)
                pcm[cursor++] = sample.toShort()
            }
            val pauseSamples = (sampleRate * step.pauseAfterMs) / 1000
            cursor = (cursor + pauseSamples).coerceAtMost(totalSamples)
        }

        val bufferSize = pcm.size * 2
        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(sampleRate)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setBufferSizeInBytes(bufferSize)
            .setTransferMode(AudioTrack.MODE_STATIC)
            .build()

        track.setVolume(AudioTrack.getMaxVolume())
        track.write(pcm, 0, pcm.size)
        track.play()
        Thread.sleep((totalMs + 150).toLong())
        track.stop()
        track.release()
    }
}
