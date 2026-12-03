package com.au7md.thalab_app

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadata
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.media.MediaScannerConnection
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.util.ArrayList
import java.util.HashMap

class MainActivity : FlutterFragmentActivity() {
    private var mediaRecorder: MediaRecorder? = null
    private var currentRecordPath: String? = null
    private var currentRecordTitle: String? = null
    private var isRecPaused: Boolean = false
    private var studioChannel: MethodChannel? = null
    private var mediaSession: MediaSession? = null

    // نتائج معلّقة بانتظار ردّ النظام (صلاحيات / تأكيد الحذف)
    private var pendingAudioPermResult: MethodChannel.Result? = null
    private var pendingRecPermResult: MethodChannel.Result? = null
    private var pendingDeleteResult: MethodChannel.Result? = null

    private companion object {
        const val REQ_REC_PERM = 401
        const val REQ_AUDIO_PERM = 402
        const val REQ_DELETE = 7301
    }

    private val actionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            runOnUiThread {
                when (intent?.action) {
                    "THALAB_REC_PAUSE_RESUME" -> {
                        if (isRecPaused) resumeRecordingInternal() else pauseRecordingInternal()
                        studioChannel?.invokeMethod("onRecNotificationAction", if (isRecPaused) "paused" else "resumed")
                    }
                    "THALAB_REC_STOP_SAVE" -> {
                        val saved = stopAndExportRecordingInternal()
                        studioChannel?.invokeMethod("onRecNotificationAction", "stopped:$saved")
                    }
                    "THALAB_REC_CANCEL" -> {
                        cancelRecordingInternal()
                        studioChannel?.invokeMethod("onRecNotificationAction", "cancelled")
                    }
                    "THALAB_MEDIA_PREV" -> studioChannel?.invokeMethod("onMediaAction", "prev")
                    "THALAB_MEDIA_PLAY_PAUSE" -> studioChannel?.invokeMethod("onMediaAction", "play_pause")
                    "THALAB_MEDIA_NEXT" -> studioChannel?.invokeMethod("onMediaAction", "next")
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createNotificationChannels()
        initMediaSession()
        AdhanChannel.register(flutterEngine, this)
        VideoEditChannel.register(flutterEngine, this)

        val filter = IntentFilter().apply {
            addAction("THALAB_REC_PAUSE_RESUME")
            addAction("THALAB_REC_STOP_SAVE")
            addAction("THALAB_REC_CANCEL")
            addAction("THALAB_MEDIA_PREV")
            addAction("THALAB_MEDIA_PLAY_PAUSE")
            addAction("THALAB_MEDIA_NEXT")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(actionReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(actionReceiver, filter)
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/system_volume")
            .setMethodCallHandler { call, result ->
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                when (call.method) {
                    "getVolume" -> {
                        val cur = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                        result.success(if (maxVol > 0) cur.toDouble() / maxVol.toDouble() else 0.5)
                    }
                    "setVolume" -> {
                        val vol = (call.argument<Double>("volume") ?: 0.5).coerceIn(0.0, 1.0)
                        val target = (vol * maxVol).toInt().coerceIn(0, maxVol)
                        audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/audio_studio")
        studioChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateMediaNotification" -> {
                    val title = call.argument<String>("title") ?: "ملف صوتي"
                    val subtitle = call.argument<String>("subtitle") ?: "الثعلب"
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val durationMs = (call.argument<Number>("durationMs") ?: 0).toLong()
                    val positionMs = (call.argument<Number>("positionMs") ?: 0).toLong()
                    showMediaNotification(title, subtitle, isPlaying, durationMs, positionMs)
                    result.success(true)
                }
                "hideMediaNotification" -> {
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    AudioForegroundService.stop(this, AudioForegroundService.MODE_PLAY)
                    nm.cancel(AudioForegroundService.ID_PLAY)
                    mediaSession?.isActive = false
                    result.success(true)
                }
                "openExternalUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "hasAudioPermission" -> {
                    result.success(hasAudioPermissionInternal())
                }
                "requestAudioPermission" -> {
                    if (hasAudioPermissionInternal()) {
                        result.success(true)
                    } else {
                        pendingAudioPermResult?.success(false)
                        pendingAudioPermResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(audioPermissionName()), REQ_AUDIO_PERM)
                    }
                }
                "getDeviceAudios" -> {
                    if (!hasAudioPermissionInternal()) {
                        // سلوك قديم: نطلب الصلاحية ونرجع قائمة فارغة (الواجهة الجديدة تستخدم requestAudioPermission).
                        ActivityCompat.requestPermissions(this, arrayOf(audioPermissionName()), REQ_AUDIO_PERM)
                        result.success(ArrayList<Any>())
                        return@setMethodCallHandler
                    }
                    Thread {
                        val list = try {
                            queryDeviceAudios()
                        } catch (_: Exception) {
                            ArrayList<HashMap<String, Any>>()
                        }
                        runOnUiThread { result.success(list) }
                    }.start()
                }
                "deleteAudios" -> {
                    val ids = call.argument<List<String>>("ids") ?: emptyList()
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    deleteAudiosInternal(ids, paths, result)
                }
                "getWaveform" -> {
                    val path = call.argument<String>("path") ?: ""
                    val bars = (call.argument<Number>("bars") ?: 90).toInt().coerceIn(8, 400)
                    Thread {
                        val values = try {
                            AudioStudioTools.computeWaveform(path, bars)
                        } catch (_: Exception) {
                            DoubleArray(bars)
                        }
                        val list = ArrayList<Double>(values.size)
                        for (v in values) list.add(v)
                        runOnUiThread { result.success(list) }
                    }.start()
                }
                "hasRecordPermission" -> {
                    val perms = mutableListOf(Manifest.permission.RECORD_AUDIO)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        perms.add(Manifest.permission.POST_NOTIFICATIONS)
                    }
                    val recGranted = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                    if (!recGranted) {
                        ActivityCompat.requestPermissions(this, perms.toTypedArray(), REQ_REC_PERM)
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 403)
                    }
                    result.success(recGranted)
                }
                "ensureRecordPermission" -> {
                    val recGranted = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                    if (recGranted) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 403)
                        }
                        result.success(true)
                    } else {
                        val perms = mutableListOf(Manifest.permission.RECORD_AUDIO)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            perms.add(Manifest.permission.POST_NOTIFICATIONS)
                        }
                        pendingRecPermResult?.success(false)
                        pendingRecPermResult = result
                        ActivityCompat.requestPermissions(this, perms.toTypedArray(), REQ_REC_PERM)
                    }
                }
                "startRecord" -> {
                    val path = call.argument<String>("path") ?: ""
                    val title = call.argument<String>("title") ?: "تسجيل الثعلب"
                    val bitrate = (call.argument<Number>("bitrate") ?: 128000).toInt().coerceIn(32000, 320000)
                    val sampleRate = (call.argument<Number>("sampleRate") ?: 44100).toInt().coerceIn(8000, 48000)
                    try {
                        mediaRecorder?.release()
                        val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            MediaRecorder(this)
                        } else {
                            @Suppress("DEPRECATION")
                            MediaRecorder()
                        }
                        recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
                        recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                        recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                        recorder.setAudioEncodingBitRate(bitrate)
                        recorder.setAudioSamplingRate(sampleRate)
                        recorder.setOutputFile(path)
                        recorder.prepare()
                        recorder.start()
                        mediaRecorder = recorder
                        currentRecordPath = path
                        currentRecordTitle = title
                        isRecPaused = false
                        showRecordingNotification(title, false)
                        result.success(true)
                    } catch (e: Exception) {
                        try { mediaRecorder?.release() } catch (_: Exception) {}
                        mediaRecorder = null
                        result.error("REC_ERR", e.message, null)
                    }
                }
                "getAmplitude" -> {
                    try {
                        val amp = mediaRecorder?.maxAmplitude ?: 0
                        result.success((amp / 32767.0).coerceIn(0.08, 1.0))
                    } catch (_: Exception) {
                        result.success(0.15)
                    }
                }
                "pauseRecord" -> {
                    pauseRecordingInternal()
                    result.success(true)
                }
                "resumeRecord" -> {
                    resumeRecordingInternal()
                    result.success(true)
                }
                "stopRecord" -> {
                    val saved = stopAndExportRecordingInternal()
                    result.success(saved)
                }
                "cancelRecord" -> {
                    cancelRecordingInternal()
                    result.success(true)
                }
                "exportToMusicFolder" -> {
                    val srcPath = call.argument<String>("srcPath") ?: ""
                    val title = call.argument<String>("title") ?: "Thalab_Audio"
                    val subFolder = call.argument<String>("subFolder") ?: "Thalab Recordings"
                    Thread {
                        val exportedPath = saveAudioToPublicMusic(srcPath, title, subFolder)
                        runOnUiThread { result.success(exportedPath) }
                    }.start()
                }
                "processAudioEdit" -> {
                    val srcPath = call.argument<String>("srcPath") ?: ""
                    val dstPath = call.argument<String>("dstPath") ?: ""
                    val mode = call.argument<String>("mode") ?: "keep"
                    val startMs = (call.argument<Number>("startMs") ?: 0).toLong()
                    val endMs = (call.argument<Number>("endMs") ?: 0).toLong()
                    processAudioEditAsync(srcPath, dstPath, mode, startMs, endMs, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    // ------------------------------------------------------------------
    // الصلاحيات ونتائج الأنشطة
    // ------------------------------------------------------------------
    private fun audioPermissionName(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    private fun hasAudioPermissionInternal(): Boolean =
        ContextCompat.checkSelfPermission(this, audioPermissionName()) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_AUDIO_PERM) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingAudioPermResult?.success(granted)
            pendingAudioPermResult = null
        } else if (requestCode == REQ_REC_PERM) {
            var granted = false
            for (i in permissions.indices) {
                if (permissions[i] == Manifest.permission.RECORD_AUDIO &&
                    i < grantResults.size &&
                    grantResults[i] == PackageManager.PERMISSION_GRANTED
                ) {
                    granted = true
                }
            }
            pendingRecPermResult?.success(granted)
            pendingRecPermResult = null
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_DELETE) {
            pendingDeleteResult?.success(resultCode == Activity.RESULT_OK)
            pendingDeleteResult = null
        }
    }

    // ------------------------------------------------------------------
    // مكتبة الصوتيات والحذف
    // ------------------------------------------------------------------
    private fun queryDeviceAudios(): ArrayList<HashMap<String, Any>> {
        val list = ArrayList<HashMap<String, Any>>()
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.MIME_TYPE
        )
        val cursor = contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projection,
            "${MediaStore.Audio.Media.IS_MUSIC} != 0 OR ${MediaStore.Audio.Media.DURATION} > 1000",
            null,
            "${MediaStore.Audio.Media.DATE_ADDED} DESC"
        )
        cursor?.use { c ->
            val idCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val dataCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
            val durCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val dateCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            val sizeCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
            val mimeCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)
            while (c.moveToNext()) {
                val path = c.getString(dataCol) ?: continue
                val fileObj = File(path)
                if (!fileObj.exists()) continue
                val title = c.getString(titleCol) ?: fileObj.nameWithoutExtension
                val artist = c.getString(artistCol) ?: ""
                val album = c.getString(albumCol) ?: ""
                val durMs = c.getLong(durCol)
                val folderName = fileObj.parentFile?.name ?: "ملفات صوتية"
                val item = HashMap<String, Any>()
                item["id"] = c.getLong(idCol).toString()
                item["title"] = title
                item["artist"] = if (artist == "<unknown>" || artist.isEmpty()) folderName else artist
                item["album"] = if (album == "<unknown>") "" else album
                item["folder"] = folderName
                item["path"] = path
                item["durationSec"] = (durMs / 1000L).toInt()
                // DATE_ADDED بالثواني؛ نرسله كما هو والواجهة تحوّله.
                item["dateAdded"] = c.getLong(dateCol)
                item["size"] = c.getLong(sizeCol)
                item["mime"] = c.getString(mimeCol) ?: ""
                list.add(item)
            }
        }
        return list
    }

    private fun deleteAudiosInternal(ids: List<String>, paths: List<String>, result: MethodChannel.Result) {
        val longIds = ids.mapNotNull { it.toLongOrNull() }
        if (longIds.isEmpty()) {
            result.success(true)
            return
        }
        val remaining = ArrayList<Uri>()
        for ((index, id) in longIds.withIndex()) {
            val uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)
            var done = false
            try {
                contentResolver.delete(uri, null, null)
                done = true
            } catch (_: Exception) {
                done = false
            }
            if (!done && Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                // أندرويد 10 وأقل: محاولة حذف الملف مباشرة ثم تنظيف السجل.
                val p = paths.getOrNull(index)
                if (p != null) {
                    try {
                        if (File(p).delete()) {
                            try { contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                            done = true
                        }
                    } catch (_: Exception) {
                    }
                }
            }
            if (!done) remaining.add(uri)
        }
        if (remaining.isEmpty()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val pi = MediaStore.createDeleteRequest(contentResolver, remaining)
                pendingDeleteResult?.success(false)
                pendingDeleteResult = result
                startIntentSenderForResult(pi.intentSender, REQ_DELETE, null, 0, 0, 0)
            } catch (_: Exception) {
                pendingDeleteResult = null
                result.success(false)
            }
        } else {
            result.success(false)
        }
    }

    // ------------------------------------------------------------------
    // قص/تحرير الصوت لأي صيغة
    // ------------------------------------------------------------------
    private fun processAudioEditAsync(
        srcPath: String,
        dstPath: String,
        mode: String,
        startMs: Long,
        endMs: Long,
        result: MethodChannel.Result
    ) {
        if (!File(srcPath).exists()) {
            result.error("EDIT_ERR", "الملف غير موجود", null)
            return
        }
        Thread {
            val aac = AudioStudioTools.isAacSource(srcPath)
            if (aac) {
                try {
                    editAudioTrack(srcPath, dstPath, mode, startMs * 1000L, endMs * 1000L)
                    runOnUiThread { result.success(true) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("EDIT_ERR", e.message, null) }
                }
            } else {
                runOnUiThread {
                    if (mode == "keep") {
                        AudioStudioTools.transcodeToM4a(this, srcPath, dstPath, startMs, endMs) { ok, err ->
                            if (ok) result.success(true) else result.error("EDIT_ERR", err, null)
                        }
                    } else {
                        // الحذف من الوسط: نحوّل أولاً إلى AAC ثم نطبّق القص على الملف الناتج.
                        val normalized = File("$dstPath.norm.m4a")
                        AudioStudioTools.transcodeToM4a(this, srcPath, normalized.absolutePath, 0L, 0L) { ok, err ->
                            if (!ok) {
                                result.error("EDIT_ERR", err, null)
                            } else {
                                Thread {
                                    try {
                                        editAudioTrack(normalized.absolutePath, dstPath, mode, startMs * 1000L, endMs * 1000L)
                                        normalized.delete()
                                        runOnUiThread { result.success(true) }
                                    } catch (e: Exception) {
                                        normalized.delete()
                                        runOnUiThread { result.error("EDIT_ERR", e.message, null) }
                                    }
                                }.start()
                            }
                        }
                    }
                }
            }
        }.start()
    }

    // ------------------------------------------------------------------
    // جلسة الوسائط والإشعارات
    // ------------------------------------------------------------------
    private fun initMediaSession() {
        mediaSession = MediaSession(this, "ThalabMediaSession").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "play_pause") } }
                override fun onPause() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "play_pause") } }
                override fun onSkipToNext() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "next") } }
                override fun onSkipToPrevious() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "prev") } }
                override fun onSeekTo(pos: Long) {
                    runOnUiThread {
                        val args = HashMap<String, Any>()
                        args["action"] = "seekTo"
                        args["positionMs"] = pos
                        studioChannel?.invokeMethod("onMediaAction", args)
                    }
                }
            })
            isActive = false
        }
    }

    private fun showMediaNotification(
        title: String,
        subtitle: String,
        isPlaying: Boolean,
        durationMs: Long,
        positionMs: Long
    ) {
        val session = mediaSession ?: return
        session.isActive = true
        session.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, title)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, subtitle)
                .putLong(MediaMetadata.METADATA_KEY_DURATION, durationMs)
                .build()
        )
        session.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or
                    PlaybackState.ACTION_PAUSE or
                    PlaybackState.ACTION_PLAY_PAUSE or
                    PlaybackState.ACTION_SKIP_TO_NEXT or
                    PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                    PlaybackState.ACTION_SEEK_TO
                )
                .setState(
                    if (isPlaying) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                    positionMs,
                    if (isPlaying) 1.0f else 0.0f
                )
                .build()
        )

        val openPending = PendingIntent.getActivity(
            this, 20, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val prevPending = PendingIntent.getBroadcast(
            this, 21, Intent("THALAB_MEDIA_PREV").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val playPausePending = PendingIntent.getBroadcast(
            this, 22, Intent("THALAB_MEDIA_PLAY_PAUSE").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val nextPending = PendingIntent.getBroadcast(
            this, 23, Intent("THALAB_MEDIA_NEXT").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, "thalab_media_channel")
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder.setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setContentIntent(openPending)
            .setOngoing(isPlaying)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_previous, "السابق", prevPending).build())
            .addAction(Notification.Action.Builder(
                if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                if (isPlaying) "إيقاف" else "تشغيل", playPausePending).build())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_next, "التالي", nextPending).build())
            .setStyle(Notification.MediaStyle()
                .setMediaSession(session.sessionToken)
                .setShowActionsInCompactView(0, 1, 2))

        val notification = builder.build()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(AudioForegroundService.ID_PLAY, notification)

        if (isPlaying) {
            AudioForegroundService.playNotification = notification
            if (!AudioForegroundService.running || AudioForegroundService.activeMode != AudioForegroundService.MODE_PLAY) {
                AudioForegroundService.start(this, AudioForegroundService.MODE_PLAY)
            }
        } else {
            AudioForegroundService.detach(this, AudioForegroundService.MODE_PLAY)
        }
    }

    // ------------------------------------------------------------------
    // التسجيل
    // ------------------------------------------------------------------
    private fun pauseRecordingInternal() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                mediaRecorder?.pause()
                isRecPaused = true
                showRecordingNotification(currentRecordTitle ?: "تسجيل الثعلب", true)
            }
        } catch (_: Exception) {}
    }

    private fun resumeRecordingInternal() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                mediaRecorder?.resume()
                isRecPaused = false
                showRecordingNotification(currentRecordTitle ?: "تسجيل الثعلب", false)
            }
        } catch (_: Exception) {}
    }

    private fun stopAndExportRecordingInternal(): String {
        try {
            mediaRecorder?.stop()
            mediaRecorder?.release()
        } catch (_: Exception) {}
        mediaRecorder = null
        isRecPaused = false
        dismissRecordingNotification()
        val src = currentRecordPath ?: return ""
        val title = currentRecordTitle ?: File(src).nameWithoutExtension
        val exported = saveAudioToPublicMusic(src, title, "Thalab Recordings")
        currentRecordPath = null
        if (exported.isNotEmpty() && exported != src) {
            // النسخة العامة في Music هي المرجع الوحيد؛ نحذف النسخة الخاصة لمنع التكرار.
            try { File(src).delete() } catch (_: Exception) {}
            return exported
        }
        return src
    }

    private fun cancelRecordingInternal() {
        try {
            mediaRecorder?.stop()
            mediaRecorder?.release()
        } catch (_: Exception) {}
        mediaRecorder = null
        isRecPaused = false
        dismissRecordingNotification()
        currentRecordPath?.let { File(it).delete() }
        currentRecordPath = null
    }

    private fun mimeForExtension(ext: String): String = when (ext) {
        "m4a", "mp4" -> "audio/mp4"
        "mp3" -> "audio/mpeg"
        "aac" -> "audio/aac"
        "wav" -> "audio/x-wav"
        "ogg", "opus" -> "audio/ogg"
        "flac" -> "audio/flac"
        "amr" -> "audio/amr"
        else -> "audio/mp4"
    }

    /** ينسخ الملف إلى Music/<subFolder> ويرجع المسار النهائي، أو "" عند الفشل. */
    private fun saveAudioToPublicMusic(srcPath: String, title: String, subFolder: String): String {
        val srcFile = File(srcPath)
        if (!srcFile.exists()) return ""
        val ext = srcFile.extension.lowercase().ifEmpty { "m4a" }
        val baseName = if (title.lowercase().endsWith(".$ext")) title.substring(0, title.length - ext.length - 1) else title
        val cleanName = "$baseName.$ext"
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.DISPLAY_NAME, cleanName)
                    put(MediaStore.Audio.Media.TITLE, baseName)
                    put(MediaStore.Audio.Media.MIME_TYPE, mimeForExtension(ext))
                    put(MediaStore.Audio.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MUSIC}/$subFolder")
                    put(MediaStore.Audio.Media.IS_MUSIC, 1)
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values) ?: return ""
                var copied = false
                try {
                    val out = contentResolver.openOutputStream(uri)
                    if (out != null) {
                        out.use { o -> FileInputStream(srcFile).use { input -> input.copyTo(o) } }
                        copied = true
                    }
                } catch (_: Exception) {
                    copied = false
                }
                if (!copied) {
                    try { contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                    return ""
                }
                val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
                contentResolver.update(uri, done, null, null)
                var finalPath = ""
                try {
                    contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)?.use { c ->
                        if (c.moveToFirst()) finalPath = c.getString(0) ?: ""
                    }
                } catch (_: Exception) {
                }
                if (finalPath.isEmpty()) {
                    finalPath = "${Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC)}/$subFolder/$cleanName"
                }
                finalPath
            } else {
                val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC), subFolder)
                if (!dir.exists()) dir.mkdirs()
                val dst = File(dir, cleanName)
                srcFile.copyTo(dst, overwrite = true)
                MediaScannerConnection.scanFile(this, arrayOf(dst.absolutePath), null, null)
                dst.absolutePath
            }
        } catch (_: Exception) {
            ""
        }
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(
                NotificationChannel("thalab_voice_rec_channel", "مسجل صوت الثعلب", NotificationManager.IMPORTANCE_HIGH)
            )
            nm.createNotificationChannel(
                NotificationChannel("thalab_media_channel", "مشغل صوتيات الثعلب", NotificationManager.IMPORTANCE_LOW)
            )
        }
    }

    private fun showRecordingNotification(title: String, paused: Boolean) {
        val openPending = PendingIntent.getActivity(
            this, 10, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val pauseIntent = PendingIntent.getBroadcast(
            this, 11, Intent("THALAB_REC_PAUSE_RESUME").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = PendingIntent.getBroadcast(
            this, 12, Intent("THALAB_REC_STOP_SAVE").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val cancelIntent = PendingIntent.getBroadcast(
            this, 13, Intent("THALAB_REC_CANCEL").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, "thalab_voice_rec_channel")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(if (paused) "التسجيل متوقف مؤقتاً • الثعلب" else "جاري التسجيل الصوتي • الثعلب")
            .setContentText(title)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openPending)
            .addAction(0, if (paused) "استئناف" else "إيقاف مؤقت", pauseIntent)
            .addAction(0, "حفظ وإنهاء", stopIntent)
            .addAction(0, "إلغاء", cancelIntent)

        val notification = builder.build()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(AudioForegroundService.ID_REC, notification)
        AudioForegroundService.recNotification = notification
        if (!AudioForegroundService.running || AudioForegroundService.activeMode != AudioForegroundService.MODE_REC) {
            AudioForegroundService.start(this, AudioForegroundService.MODE_REC)
        }
    }

    private fun dismissRecordingNotification() {
        AudioForegroundService.stop(this, AudioForegroundService.MODE_REC)
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(AudioForegroundService.ID_REC)
    }

    private fun editAudioTrack(
        srcPath: String,
        dstPath: String,
        mode: String,
        startUs: Long,
        endUs: Long
    ) {
        val extractor = MediaExtractor()
        extractor.setDataSource(srcPath)
        var audioTrackIndex = -1
        var format: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val fmt = extractor.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
            if (mime.startsWith("audio/")) {
                audioTrackIndex = i
                format = fmt
                break
            }
        }
        if (audioTrackIndex < 0 || format == null) {
            extractor.release()
            throw IllegalStateException("No audio track")
        }
        extractor.selectTrack(audioTrackIndex)
        val muxer = MediaMuxer(dstPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val outTrack = muxer.addTrack(format)
        muxer.start()

        val buffer = ByteBuffer.allocate(256 * 1024)
        val info = MediaCodec.BufferInfo()
        val cutGapUs = (endUs - startUs).coerceAtLeast(0L)

        if (mode == "keep") {
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            while (true) {
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val sampleTime = extractor.sampleTime
                if (sampleTime > endUs) break
                if (sampleTime >= startUs) {
                    info.offset = 0
                    info.size = sampleSize
                    info.presentationTimeUs = sampleTime - startUs
                    info.flags = extractor.sampleFlags
                    muxer.writeSampleData(outTrack, buffer, info)
                }
                extractor.advance()
            }
        } else {
            extractor.seekTo(0L, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            while (true) {
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val sampleTime = extractor.sampleTime
                if (sampleTime < startUs) {
                    info.offset = 0
                    info.size = sampleSize
                    info.presentationTimeUs = sampleTime
                    info.flags = extractor.sampleFlags
                    muxer.writeSampleData(outTrack, buffer, info)
                } else if (sampleTime > endUs) {
                    info.offset = 0
                    info.size = sampleSize
                    info.presentationTimeUs = (sampleTime - cutGapUs).coerceAtLeast(0L)
                    info.flags = extractor.sampleFlags
                    muxer.writeSampleData(outTrack, buffer, info)
                }
                extractor.advance()
            }
        }

        muxer.stop()
        muxer.release()
        extractor.release()
    }

    override fun onDestroy() {
        try { unregisterReceiver(actionReceiver) } catch (_: Exception) {}
        mediaSession?.release()
        super.onDestroy()
    }
}
