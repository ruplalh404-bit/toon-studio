package com.mytoonstudio

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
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
    private val CHANNEL = "com.mytoonstudio/media"
    private val REQ_PICK_FILE = 9001
    private var pendingResult: MethodChannel.Result? = null
    private var pendingKind: String = "image"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickFile" -> {
                    if (pendingResult != null) {
                        result.error("BUSY", "Picker already open", null)
                        return@setMethodCallHandler
                    }
                    pendingKind = (call.argument<String>("kind") ?: "image")
                    pendingResult = result

                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = if (pendingKind == "audio") "audio/*" else "image/*"
                        putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)
                    }
                    startActivityForResult(intent, REQ_PICK_FILE)
                }

                "savePngToGallery" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val name = call.argument<String>("name") ?: "toon_${System.currentTimeMillis()}.png"
                    if (bytes == null) {
                        result.error("ARG_ERROR", "Missing PNG bytes", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val savedPath = saveBytesToGallery(
                            bytes = bytes,
                            fileName = if (name.endsWith(".png")) name else "$name.png",
                            mimeType = "image/png",
                            relativeDir = Environment.DIRECTORY_PICTURES + "/MyToonStudio"
                        )
                        result.success(savedPath)
                    } catch (e: Exception) {
                        result.error("SAVE_PNG_ERROR", e.message, null)
                    }
                }

                "exportMp4" -> {
                    val frames = call.argument<List<ByteArray>>("frames")
                    val width = call.argument<Int>("width") ?: 720
                    val height = call.argument<Int>("height") ?: 1280
                    val fps = call.argument<Int>("fps") ?: 24
                    val audioPath = call.argument<String>("audioPath")
                    if (frames.isNullOrEmpty()) {
                        result.error("ARG_ERROR", "No frames provided", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val outPath = encodeFramesToMp4(frames, width, height, fps, audioPath)
                            runOnUiThread { result.success(outPath) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("MP4_ERROR", e.message, null) }
                        }
                    }.start()
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_FILE) {
            val res = pendingResult
            pendingResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res?.success(null)
                return
            }
            val uri: Uri = data.data!!
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            } catch (_: Exception) { }

            try {
                val ext = if (pendingKind == "audio") "mp3" else "png"
                val outFile = File(cacheDir, "picked_${System.currentTimeMillis()}.$ext")
                contentResolver.openInputStream(uri)?.use { input ->
                    FileOutputStream(outFile).use { output -> input.copyTo(output) }
                }
                res?.success(outFile.absolutePath)
            } catch (e: Exception) {
                res?.error("COPY_ERROR", e.message, null)
            }
        }
    }

    private fun saveBytesToGallery(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        relativeDir: String
    ): String {
        val resolver = applicationContext.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativeDir)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val collection = if (mimeType.startsWith("video/")) {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        } else {
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        }
        val uri = resolver.insert(collection, values) ?: throw IllegalStateException("MediaStore insert failed")
        resolver.openOutputStream(uri)?.use { it.write(bytes) } ?: throw IllegalStateException("OutputStream null")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        }
        return uri.toString()
    }

    private fun encodeFramesToMp4(
        frames: List<ByteArray>,
        width: Int,
        height: Int,
        fps: Int,
        audioPath: String?
    ): String {
        val outFile = File(cacheDir, "toon_export_${System.currentTimeMillis()}.mp4")
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, 0x7F000789)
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

        // Surface-এ ফ্রেম আঁকার জন্য Canvas ব্যবহার
        val frameDurationUs = 1_000_000L / fps.coerceAtLeast(1)
        for ((index, rgbaOrPng) in frames.withIndex()) {
            val bmp = android.graphics.BitmapFactory.decodeByteArray(rgbaOrPng, 0, rgbaOrPng.size)
            if (bmp != null) {
                val canvas = inputSurface.lockCanvas(null)
                canvas.drawBitmap(
                    bmp,
                    null,
                    android.graphics.Rect(0, 0, width, height),
                    null
                )
                inputSurface.unlockCanvasAndPost(canvas)
                bmp.recycle()
            }
            drainEncoder(encoder, muxer, bufferInfo, false, { trackIndex = it }, { muxerStarted = it }, trackIndex, muxerStarted)
        }
        encoder.signalEndOfInputStream()
        drainEncoder(encoder, muxer, bufferInfo, true, { trackIndex = it }, { muxerStarted = it }, trackIndex, muxerStarted)

        encoder.stop()
        encoder.release()
        if (muxerStarted) {
            muxer.stop()
        }
        muxer.release()

        val bytes = outFile.readBytes()
        saveBytesToGallery(
            bytes = bytes,
            fileName = "toon_${System.currentTimeMillis()}.mp4",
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
        setTrack: (Int) -> Unit,
        setStarted: (Boolean) -> Unit,
        currentTrack: Int,
        currentStarted: Boolean
    ) {
        var track = currentTrack
        var started = currentStarted
        while (true) {
            val idx = encoder.dequeueOutputBuffer(bufferInfo, 10_000)
            if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!endOfStream) break
            } else if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                if (started) throw IllegalStateException("Format changed twice")
                track = muxer.addTrack(encoder.outputFormat)
                setTrack(track)
                muxer.start()
                started = true
                setStarted(true)
            } else if (idx >= 0) {
                val encodedData: ByteBuffer? = encoder.getOutputBuffer(idx)
                if (encodedData != null && bufferInfo.size > 0) {
                    if (!started) throw IllegalStateException("Muxer not started")
                    encodedData.position(bufferInfo.offset)
                    encodedData.limit(bufferInfo.offset + bufferInfo.size)
                    muxer.writeSampleData(track, encodedData, bufferInfo)
                }
                encoder.releaseOutputBuffer(idx, false)
                if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break
            }
        }
    }
}
