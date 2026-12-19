package com.dewevre.gallerie

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQ_POST_NOTIFICATIONS = 4205
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "medias_familly/updater"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppStorageDir" -> {
                    val dir = getExternalFilesDir(null) ?: cacheDir
                    result.success(dir.absolutePath)
                }
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath == null) {
                        result.error("INVALID_PATH", "filePath is required", null)
                        return@setMethodCallHandler
                    }
                    val file = File(filePath)
                    if (!file.exists()) {
                        result.error("FILE_NOT_FOUND", "File does not exist: $filePath", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${packageName}.fileprovider",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "medias_familly/upload_service"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS
                        ) == PackageManager.PERMISSION_GRANTED
                        if (!granted) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIFICATIONS
                            )
                        }
                        result.success(granted)
                    } else {
                        result.success(true)
                    }
                }
                "startService" -> {
                    try {
                        val total = call.argument<Int>("total") ?: 0
                        val done = call.argument<Int>("done") ?: 0
                        val failed = call.argument<Int>("failed") ?: 0
                        val currentFile = call.argument<String>("currentFile") ?: ""
                        val intent = Intent(this, UploadForegroundService::class.java).apply {
                            action = UploadForegroundService.ACTION_START
                            putExtra(UploadForegroundService.EXTRA_TOTAL, total)
                            putExtra(UploadForegroundService.EXTRA_DONE, done)
                            putExtra(UploadForegroundService.EXTRA_FAILED, failed)
                            putExtra(UploadForegroundService.EXTRA_CURRENT_FILE, currentFile)
                        }
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("START_SERVICE_ERROR", e.message, null)
                    }
                }
                "updateProgress" -> {
                    try {
                        val total = call.argument<Int>("total") ?: 0
                        val done = call.argument<Int>("done") ?: 0
                        val failed = call.argument<Int>("failed") ?: 0
                        val currentFile = call.argument<String>("currentFile") ?: ""
                        val intent = Intent(this, UploadForegroundService::class.java).apply {
                            action = UploadForegroundService.ACTION_UPDATE
                            putExtra(UploadForegroundService.EXTRA_TOTAL, total)
                            putExtra(UploadForegroundService.EXTRA_DONE, done)
                            putExtra(UploadForegroundService.EXTRA_FAILED, failed)
                            putExtra(UploadForegroundService.EXTRA_CURRENT_FILE, currentFile)
                        }
                        startService(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("UPDATE_SERVICE_ERROR", e.message, null)
                    }
                }
                "stopService" -> {
                    try {
                        val summary = call.argument<String>("summary")
                        val intent = Intent(this, UploadForegroundService::class.java).apply {
                            action = UploadForegroundService.ACTION_STOP
                            if (summary != null) {
                                putExtra(UploadForegroundService.EXTRA_SUMMARY, summary)
                            }
                        }
                        startService(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("STOP_SERVICE_ERROR", e.message, null)
                    }
                }
                "showDuplicateNotification" -> {
                    try {
                        val count = call.argument<Int>("count") ?: 0
                        val filenames = call.argument<List<String>>("filenames") ?: emptyList()
                        val albumName = call.argument<String>("albumName") ?: ""
                        if (count > 0) {
                            showDuplicateNotification(count, filenames, albumName)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("DUPLICATE_NOTIF_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun showDuplicateNotification(count: Int, filenames: List<String>, albumName: String) {
        val nm = getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val doneChannel = android.app.NotificationChannel(
                UploadForegroundService.DONE_CHANNEL_ID,
                "Envoi terminé et doublons",
                android.app.NotificationManager.IMPORTANCE_DEFAULT
            )
            nm.createNotificationChannel(doneChannel)
        }
        val title = if (count == 1) {
            "1 doublon détecté et ignoré"
        } else {
            "$count doublons détectés et ignorés"
        }
        val maxListed = 15
        val listed = filenames.take(maxListed)
        val remaining = (filenames.size - listed.size).coerceAtLeast(0)
        val preview = listed.take(3).joinToString(", ") + if (filenames.size > 3) "…" else ""
        val bigText = buildString {
            if (albumName.isNotBlank()) {
                append("Album : $albumName\n")
            }
            for (name in listed) {
                append("• $name\n")
            }
            if (remaining > 0) {
                append("… et $remaining autre(s)")
            }
        }.trim()

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
        } else {
            android.app.PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = android.app.PendingIntent.getActivity(this, 1, openIntent, piFlags)

        val notif = androidx.core.app.NotificationCompat.Builder(this, UploadForegroundService.DONE_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(preview.ifBlank { "Doublons ignorés lors de l'envoi." })
            .setStyle(androidx.core.app.NotificationCompat.BigTextStyle().bigText(bigText))
            .setAutoCancel(true)
            .setPriority(androidx.core.app.NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(pendingIntent)
            .build()
        nm.notify(UploadForegroundService.DUPLICATE_NOTIF_ID, notif)
    }
}
