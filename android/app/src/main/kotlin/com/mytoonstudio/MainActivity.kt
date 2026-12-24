package com.mytoonstudio

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Rect
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer

class MainActivity : FlutterActivity() {
    private val channelName = "com.mytoonstudio/media"
    private val reqPickFile = 9001

    private var pendingResult: MethodChannel.Result? = null
    private var pendingKind: String = "image"
    private var mediaPlayer: MediaPlayer? = null

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickFile" -> {
                        if (pendingResult != null) {
                            result.error("BUSY", "Picker already open", null)
                            return@setMethodCallHandler
                        }
                        val kindOrMime = (call.argument<String>("mime")
                            ?: call.argument<String>("kind")
                            ?: call.argument<String>("type")
                            ?: "image/*")

                        pendingKind = if (kindOrMime.contains("audio", ignoreCase = true)) {
                            "audio"
                        } else {
                            "image"
                        }
                        pendingResult = result

                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = if (pendingKind == "audio") "audio/*" else "image/*"
                            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)
                        }
                        try {
                            startActivityForResult(intent, reqPickFile)
                        } catch (e: Exception) {
                            pendingResult = null
                            result.error("PICK_ERROR", e.message, null)
                        }
                    }

                    "playAudio" -> {
                        val path = call.argument<String>("path")
                        val volume = (call.argument<Double>("volume") ?: 1.0).toFloat().coerceIn(0f, 1f)
                        if (path.isNullOrBlank()) {
                            result.error("ARG_ERROR", "Missing audio path", null)
                            return@setMethodCallHandler
                        }
                        try {
                            releasePlayer()
                            mediaPlayer = MediaPlayer().apply {
                                setDataSource(path)
                                setVolume(volume, volume)
                                prepare()
                                start()
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("AUDIO_ERROR", e.message, null)
                        }
                    }

                    "pauseAudio" -> {
                        try {
                            if (mediaPlayer?.isPlaying == true) {
                                mediaPlayer?.pause()
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("AUDIO_ERROR", e.message, null)
                        }
                    }

                    "setVolume" -> {
                        val volume = (call.argument<Double>("volume") ?: 1.0).toFloat().coerceIn(0f, 1f)
                        try {
                            mediaPlayer?.setVolume(volume, volume)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("AUDIO_ERROR", e.message, null)
                        }
                    }

                    "releaseAudio" -> {
                        releasePlayer()
                        result.success(true)
                    }

                    "savePngToGallery" -> {
                        val name = call.argument<String>("name")
                            ?: "toon_${System.currentTimeMillis()}.png"
                        val fileName = if (name.endsWith(".png", ignoreCase = true)) name else "$name.png"

                        val bytes: ByteArray? = call.argument<ByteArray>("bytes") ?: run {
                            val filePath = call.argument<String>("path")
                            if (!filePath.isNullOrBlank()) {
                                val file = File(filePath)
                                if (file.exists()) file.readBytes() else null
                            } else null
                        }

                        if (bytes == null || bytes.isEmpty()) {
                            result.error("ARG_ERROR", "Missing PNG bytes or path", null)
                            return@setMethodCallHandler
                        }

                        try {
                            val savedPath = saveBytesToGallery(
                                bytes = bytes,
                                fileName = fileName,
                                mimeType = "image/png",
                                relativeDir = Environment.DIRECTORY_PICTURES + "/MyToonStudio"
                            )
                            result.success(savedPath)
                        } catch (e: Exception) {
                            result.error("SAVE_PNG_ERROR", e.message, null)
                        }
                    }

                    "exportMp4" -> {
                        val rawFrames = call.argument<List<*>>("frames")
                        val width = call.argument<Int>("width") ?: 1280
                        val height = call.argument<Int>("height") ?: 720
                        val fps = (call.argument<Int>("fps") ?: 24).coerceIn(1, 60)

                        val frames: List<ByteArray> = rawFrames?.mapNotNull { item ->
                            when (item) {
                                is ByteArray -> item
                                is String -> {
                                    val file = File(item)
                                    if (file.exists()) file.readBytes() else null
                                }
                                else -> null
                            }
                        } ?: emptyList()

                        if (frames.isEmpty()) {
                            result.error("ARG_ERROR", "No frames provided", null)
                            return@setMethodCallHandler
                        }

                        Thread {
                            try {
                                val outPath = encodeFramesToMp4(
                                    frames = frames,
                                    width = width,
                                    height = height,
                                    fps = fps
                                )
                                runOnUiThread {
                                    result.success(outPath)
                                }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("EXPORT_MP4_ERROR", e.message, null)
                                }
                            }
                        }.start()
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun releasePlayer() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
    }

    override fun onDestroy() {
        releasePlayer()
        super.onDestroy()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == reqPickFile) {
            val res = pendingResult
            val kind = pendingKind
            pendingResult = null

            if (res == null) return

            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res.success(null)
                return
            }

            val uri: Uri = data.data!!
            try {
                val flags = data.flags and (
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    )
                if (flags != 0) {
                    try {
                        contentResolver.takePersistableUriPermission(
                            uri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )
                    } catch (_: Exception) {
                    }
                }
                val copied = copyUriToCache(uri, kind)
                res.success(mapOf("path" to copied.absolutePath))
            } catch (e: Exception) {
                res.error("COPY_ERROR", e.message, null)
            }
        }
    }

    private fun copyUriToCache(uri: Uri, kind: String): File {
        val mime = contentResolver.getType(uri) ?: ""
        val ext = when {
            mime.contains("png", ignoreCase = true) -> "png"
            mime.contains("jpeg", ignoreCase = true) || mime.contains("jpg", ignoreCase = true) -> "jpg"
            mime.contains("webp", ignoreCase = true) -> "webp"
            mime.contains("mp3", ignoreCase = true) || mime.contains("mpeg", ignoreCase = true) -> "mp3"
            mime.contains("wav", ignoreCase = true) -> "wav"
            mime.contains("m4a", ignoreCase = true) || mime.contains("aac", ignoreCase = true) -> "m4a"
            kind == "audio" -> "mp3"
            else -> "png"
        }

        val outFile = File(cacheDir, "picked_${System.currentTimeMillis()}.$ext")
        contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(outFile).use { output ->
                input.copyTo(output)
            }
        } ?: throw IllegalStateException("Cannot open selected file")

        return outFile
    }

    private fun saveBytesToGallery(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        relativeDir: String
    ): String {
        val resolver = applicationContext.contentResolver

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val collection = if (mimeType.startsWith("video/")) {
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            } else {
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI
            }

            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativeDir)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }

            val uri = resolver.insert(collection, values)
                ?: throw IllegalStateException("MediaStore insert failed")

            resolver.openOutputStream(uri)?.use { out ->
                out.write(bytes)
            } ?: throw IllegalStateException("Cannot open MediaStore output stream")

            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)

            return uri.toString()
        } else {
            val baseDir = if (mimeType.startsWith("video/")) {
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES)
            } else {
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
            }
            val dir = File(baseDir, "MyToonStudio").apply { mkdirs() }
            val outFile = File(dir, fileName)
            FileOutputStream(outFile).use { it.write(bytes) }
            return outFile.absolutePath
        }
    }

    private fun encodeFramesToMp4(
        frames: List<ByteArray>,
        width: Int,
        height: Int,
        fps: Int
    ): String {
        val safeWidth = if (width % 2 == 0) width else width - 1
        val safeHeight = if (height % 2 == 0) height else height - 1
        val outFile = File(cacheDir, "toon_export_${System.currentTimeMillis()}.mp4")

        val format = MediaFormat.createVideoFormat(
            MediaFormat.MIMETYPE_VIDEO_AVC,
            safeWidth,
            safeHeight
        ).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface
            )
            setInteger(MediaFormat.KEY_BIT_RATE, 4_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }

        val encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        encoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        val inputSurface = encoder.createInputSurface()
        encoder.start()

        val muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var trackIndex = -1
        var muxerStarted = false
        val bufferInfo = MediaCodec.BufferInfo()

        try {
            frames.forEach { frameBytes ->
                val decoded = BitmapFactory.decodeByteArray(frameBytes, 0, frameBytes.size)
                if (decoded != null) {
                    val scaled = Bitmap.createScaledBitmap(decoded, safeWidth, safeHeight, true)
                    val canvas = inputSurface.lockCanvas(null)
                    try {
                        canvas.drawBitmap(scaled, null, Rect(0, 0, safeWidth, safeHeight), null)
                    } finally {
                        inputSurface.unlockCanvasAndPost(canvas)
                    }
                    if (scaled != decoded) {
                        scaled.recycle()
                    }
                    decoded.recycle()
                }

                drainEncoder(
                    encoder = encoder,
                    muxer = muxer,
                    bufferInfo = bufferInfo,
                    endOfStream = false,
                    currentTrack = trackIndex,
                    currentStarted = muxerStarted,
                    onTrackReady = { idx -> trackIndex = idx },
                    onMuxerStarted = { started -> muxerStarted = started }
                )
            }

            encoder.signalEndOfInputStream()
            drainEncoder(
                encoder = encoder,
                muxer = muxer,
                bufferInfo = bufferInfo,
                endOfStream = true,
                currentTrack = trackIndex,
                currentStarted = muxerStarted,
                onTrackReady = { idx -> trackIndex = idx },
                onMuxerStarted = { started -> muxerStarted = started }
            )
        } finally {
            try {
                encoder.stop()
            } catch (_: Exception) {
            }
            encoder.release()
            inputSurface.release()

            if (muxerStarted) {
                try {
                    muxer.stop()
                } catch (_: Exception) {
                }
            }
            muxer.release()
        }

        val mp4Bytes = outFile.readBytes()
        val fileName = "toon_${System.currentTimeMillis()}.mp4"
        saveBytesToGallery(
            bytes = mp4Bytes,
            fileName = fileName,
            mimeType = "video/mp4",
            relativeDir = Environment.DIRECTORY_MOVIES + "/MyToonStudio"
        )

        return outFile.absolutePath
    }

    private fun drainEncoder(
        encoder: MediaCodec,
        muxer: MediaMuxer,
        bufferInfo: MediaCodec.BufferInfo,
        endOfStream: Boolean,
        currentTrack: Int,
        currentStarted: Boolean,
        onTrackReady: (Int) -> Unit,
        onMuxerStarted: (Boolean) -> Unit
    ) {
        var track = currentTrack
        var started = currentStarted

        while (true) {
            val idx = encoder.dequeueOutputBuffer(bufferInfo, 10_000)
            if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!endOfStream) break
            } else if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                if (started) throw IllegalStateException("Format changed after muxer started")
                track = muxer.addTrack(encoder.outputFormat)
                onTrackReady(track)
                muxer.start()
                started = true
                onMuxerStarted(true)
            } else if (idx >= 0) {
                val encodedData: ByteBuffer? = encoder.getOutputBuffer(idx)
                if (encodedData != null && bufferInfo.size > 0) {
                    if (!started) throw IllegalStateException("Muxer not started")
                    encodedData.position(bufferInfo.offset)
                    encodedData.limit(bufferInfo.offset + bufferInfo.size)
                    muxer.writeSampleData(track, encodedData, bufferInfo)
                }
                encoder.releaseOutputBuffer(idx, false)
                if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                    break
                }
            }
        }
    }
}

