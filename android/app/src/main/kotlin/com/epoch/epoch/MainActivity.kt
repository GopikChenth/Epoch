package com.epoch.epoch

import android.Manifest
import android.os.Build
import android.content.pm.PackageManager

import io.flutter.embedding.android.FlutterFragmentActivity

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.epoch.epoch.widgets.Widgets
import com.epoch.epoch.widgets.prefs

class MainActivity : FlutterFragmentActivity() {
    private var quick: MethodChannel? = null
    private fun takeShortcut(intent: android.content.Intent): String? {
        val action = intent.action ?: return null
        if (action !in setOf("epoch.task","epoch.habit","epoch.project","epoch.search",
                "epoch.tasks","epoch.habits","epoch.github","epoch.gym")) return null
        intent.action = null
        return action
    }
    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        quick?.invokeMethod("open",null)
    }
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "epoch/widgets")
            .setMethodCallHandler { call, result ->
                val editor = prefs(this).edit()
                when (call.method) {
                    "preferences" -> {
                        editor.putBoolean("locked", call.argument<Boolean>("locked") ?: true)
                            .putBoolean("gym", call.argument<Boolean>("gym") ?: false)
                            .putString("mode", call.argument<String>("mode"))
                            .putBoolean("dynamic", call.argument<Boolean>("dynamic") ?: true)
                        for (key in listOf("light", "dark")) {
                            call.argument<Number>(key)?.let { editor.putInt(key, it.toInt()) }
                        }
                    }
                    "calendar" -> {
                        editor.putString("levels", call.argument<String>("levels"))
                            .putBoolean("branches", call.argument<Boolean>("branches") ?: false)
                    }
                    "refresh" -> Unit
                    else -> { result.notImplemented(); return@setMethodCallHandler }
                }
                editor.apply()
                Widgets.refresh(this)
                result.success(null)
            }
        quick = MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"epoch/quick").also { channel ->
            channel.setMethodCallHandler { _, result -> result.success(takeShortcut(intent)) }
        }
        val reminders = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "epoch/reminders")
        HabitReminder.onChanged = { reminders.invokeMethod("changed", null) }
        reminders.setMethodCallHandler { call, result ->
                when (call.method) {
                    "sound" -> {
                        HabitReminder.enabled(this)
                        val target = if (Build.VERSION.SDK_INT >= 26)
                            android.content.Intent(android.provider.Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                                .putExtra(android.provider.Settings.EXTRA_CHANNEL_ID, HabitReminder.CHANNEL)
                        else android.content.Intent(android.provider.Settings.ACTION_SOUND_SETTINGS)
                        startActivity(target)
                        result.success(null)
                    }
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
        quick = null
        HabitReminder.onChanged = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
