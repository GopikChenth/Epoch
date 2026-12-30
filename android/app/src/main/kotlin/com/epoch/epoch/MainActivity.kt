package com.epoch.epoch

import android.Manifest
import android.os.Build
import android.content.pm.PackageManager

import io.flutter.embedding.android.FlutterFragmentActivity

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 732) {
            pending?.success(results.firstOrNull() == PackageManager.PERMISSION_GRANTED && HabitReminder.enabled(this))
            pending = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val reminders = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "epoch/reminders")
        HabitReminder.onChanged = { reminders.invokeMethod("changed", null) }
        reminders.setMethodCallHandler { call, result ->
                when (call.method) {
                    "settings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= 26)
                            android.content.Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                        else android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            android.net.Uri.parse("package:$packageName"))
                        startActivity(intent)
                        result.success(null)
                    }
                    "request" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            if (pending != null) result.success(false)
                            else {
                                pending = result
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 732)
                            }
                        } else result.success(HabitReminder.enabled(this))
                    }
                    "clearAll" -> {
                        HabitReminder.clearAll(this)
                        result.success(null)
                    }
                    "update" -> {
                        HabitReminder.update(this, call.arguments as Map<*, *>)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "epoch/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "secureWindow") {
                    val flag = android.view.WindowManager.LayoutParams.FLAG_SECURE
                    if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                    result.success(null)
                } else if (call.method == "directory") result.success(filesDir.absolutePath)
                else result.notImplemented()
            }
    }
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        HabitReminder.onChanged = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
