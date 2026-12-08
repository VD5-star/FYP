package com.psybot.games

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private var askResult: MethodChannel.Result? = null
    private var pickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "psybot/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "files" -> result.success(filesDir.absolutePath)
                    "dial" -> result.success(
                        launch(Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + call.argument<String>("number"))))
                    )
                    "open" -> result.success(
                        launch(Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url"))))
                    )
                    "canText" -> result.success(canText())
                    "askText" -> {
                        if (canText()) {
                            result.success(true)
                        } else {
                            askResult = result
                            requestPermissions(arrayOf(Manifest.permission.SEND_SMS), ASK_TEXT)
                        }
                    }
                    "text" -> result.success(
                        text(call.argument<String>("number") ?: "", call.argument<String>("body") ?: "")
                    )
                    "pickAudio" -> {
                        pickResult = result
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "audio/*"
                        }
                        try {
                            startActivityForResult(i, PICK_AUDIO)
                        } catch (e: Exception) {
                            pickResult = null
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launch(i: Intent): Boolean = try {
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(i)
        true
    } catch (e: Exception) {
        false
    }

    private fun canText(): Boolean =
        checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED

    private fun text(number: String, body: String): Boolean {
        if (!canText() || number.isBlank()) return false
        return try {
            val sms = if (Build.VERSION.SDK_INT >= 31) {
                getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION") SmsManager.getDefault()
            }
            sms.sendMultipartTextMessage(number, null, sms.divideMessage(body), null, null)
            true
        } catch (e: Exception) {
            false
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, permissions, grants)
        if (code == ASK_TEXT) {
            askResult?.success(grants.isNotEmpty() && grants[0] == PackageManager.PERMISSION_GRANTED)
            askResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(code: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(code, resultCode, data)
        if (code != PICK_AUDIO) return
        val result = pickResult ?: return
        pickResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            val dir = File(filesDir, "music").apply { mkdirs() }
            dir.listFiles()?.forEach { it.delete() }
            val out = File(dir, "own_track")
            contentResolver.openInputStream(uri)?.use { input ->
                out.outputStream().use { input.copyTo(it) }
            }
            result.success(out.absolutePath)
        } catch (e: Exception) {
            result.success(null)
        }
    }

    companion object {
        private const val ASK_TEXT = 4101
        private const val PICK_AUDIO = 4102
    }
}
