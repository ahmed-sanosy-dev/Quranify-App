package com.tarteel.app

import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(true)
                    "update" -> {
                        try {
                            val body = call.argument<String>("body") ?: ""
                            if (body.isBlank()) {
                                Log.w(TarteelWidgetProvider.TAG, "update rejected: empty body")
                                result.error("empty_body", "نص الآية فاضي", null)
                                return@setMethodCallHandler
                            }
                            val prefs = getSharedPreferences(
                                TarteelWidgetProvider.PREFS,
                                Context.MODE_PRIVATE,
                            )
                            prefs.edit()
                                .putString(
                                    TarteelWidgetProvider.KEY_TITLE,
                                    call.argument<String>("title") ?: "",
                                )
                                .putString(TarteelWidgetProvider.KEY_BODY, body)
                                .putString(
                                    TarteelWidgetProvider.KEY_FOOTER,
                                    call.argument<String>("footer") ?: "",
                                )
                                .apply()
                            TarteelWidgetProvider.refreshAll(this)
                            Log.d(
                                TarteelWidgetProvider.TAG,
                                "update ok len=" + body.length,
                            )
                            result.success(true)
                        } catch (error: Exception) {
                            Log.e(TarteelWidgetProvider.TAG, "update failed", error)
                            result.error("update_failed", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // عيب R4-١٠: فتح شاشة إعدادات إشعارات التطبيق من داخل التطبيق.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SYSTEM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openNotificationSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (error: Exception) {
                            Log.e(SYSTEM_CHANNEL, "open notification settings failed", error)
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    companion object {
        private const val CHANNEL = "tarteel/widget"
        private const val SYSTEM_CHANNEL = "tarteel/system"
    }
}
