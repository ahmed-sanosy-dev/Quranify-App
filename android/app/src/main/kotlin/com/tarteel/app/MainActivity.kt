package com.tarteel.app

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    /// آية مستنية تتفتح (جاية من ضغطة على الودجت). بتتمسح أول ما Dart يقراها.
    private var pendingSurah = 0
    private var pendingAyah = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureVerse(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureVerse(intent)
    }

    /// يقرا السورة والآية من الـintent (extras، أو الـdata URI كاحتياطي).
    private fun captureVerse(intent: Intent?) {
        if (intent == null) return
        var surah = intent.getIntExtra(TarteelWidgetProvider.KEY_SURAH, 0)
        var ayah = intent.getIntExtra(TarteelWidgetProvider.KEY_AYAH, 0)
        if (surah <= 0 || ayah <= 0) {
            val data = intent.data
            if (data != null && data.scheme == "tarteel") {
                surah = data.getQueryParameter("surah")?.toIntOrNull() ?: 0
                ayah = data.getQueryParameter("ayah")?.toIntOrNull() ?: 0
            }
        }
        if (surah in 1..114 && ayah > 0) {
            pendingSurah = surah
            pendingAyah = ayah
            Log.d(
                TarteelWidgetProvider.TAG,
                "launched from widget surah=" + surah + " ayah=" + ayah,
            )
        }
    }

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
                                .putInt(
                                    TarteelWidgetProvider.KEY_SURAH,
                                    call.argument<Int>("surah") ?: 0,
                                )
                                .putInt(
                                    TarteelWidgetProvider.KEY_AYAH,
                                    call.argument<Int>("ayah") ?: 0,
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
                    "takePendingVerse" -> {
                        if (pendingSurah > 0 && pendingAyah > 0) {
                            val verse = mapOf(
                                "surah" to pendingSurah,
                                "ayah" to pendingAyah,
                            )
                            pendingSurah = 0
                            pendingAyah = 0
                            Log.d(TarteelWidgetProvider.TAG, "takePendingVerse " + verse)
                            result.success(verse)
                        } else {
                            result.success(null)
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
