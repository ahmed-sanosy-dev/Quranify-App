package com.tarteel.app

import android.content.Context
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
                        val prefs = getSharedPreferences(
                            TarteelWidgetProvider.PREFS,
                            Context.MODE_PRIVATE,
                        )
                        prefs.edit()
                            .putString(
                                TarteelWidgetProvider.KEY_TITLE,
                                call.argument<String>("title") ?: "",
                            )
                            .putString(
                                TarteelWidgetProvider.KEY_BODY,
                                call.argument<String>("body") ?: "",
                            )
                            .putString(
                                TarteelWidgetProvider.KEY_FOOTER,
                                call.argument<String>("footer") ?: "",
                            )
                            .apply()
                        TarteelWidgetProvider.refreshAll(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    companion object {
        private const val CHANNEL = "tarteel/widget"
    }
}
