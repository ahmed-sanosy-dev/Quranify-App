package com.tarteel.app

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * الـactivity الحقيقية للتطبيق، وهي مضيف قناة `tarteel/widget`.
 *
 * عيب (١٣ ديسمبر ٢٠٢٦، مقاس): الكلاس ده كان `FlutterActivity` و**مش مذكور في
 * `AndroidManifest.xml` أصلًا**، فالـmanifest كان بيشغّل
 * `AudioServiceActivity` مباشرة و`configureFlutterEngine` هنا عمرها ما اشتغلت.
 * يعني قناة `tarteel/widget` ما كانتش موجودة في التطبيق اللي على الجهاز:
 * كل نداء `update` من Dart كان بيرمي `MissingPluginException`، والـprefs فضلت
 * ٠ بايت، و`takePendingVerse` رجّعت null دايمًا.
 *
 * الحل زي توثيق audio_service: نورّث `AudioServiceActivity` (عشان المشغّل
 * والـmedia session يفضلوا شغالين) ونسجّل الـactivity دي في الـmanifest.
 */
class MainActivity : AudioServiceActivity() {

    /** آية مستنية تتفتح (جاية من ضغطة على الودجت). بتتمسح أول ما Dart يقراها. */
    private var pendingSurah = 0
    private var pendingAyah = 0

    /** القناة بعد ما تتسجّل، عشان نقدر نبلّغ Dart بضغطة جديدة والتطبيق حي. */
    private var widgetChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyAdhanLockScreenFlags(intent)
        captureVerse(intent)
    }

    /**
     * شاشة الأذان لازم تبان والتليفون مقفول، وتصحّي الشاشة.
     *
     * مش بنعمل ده لكل فتحة للتطبيق: العلم بيتفعّل بس لما الـactivity تتفتح من
     * إشعار الأذان (`tarteel_adhan=true` في الـextras). غير كده السلوك زي ما
     * هو، لأن `setTurnScreenOn` على كل فتحة بيسخّف البطارية ومزعج.
     */
    private fun applyAdhanLockScreenFlags(intent: Intent?) {
        val fromAdhan = intent?.getBooleanExtra(KEY_ADHAN, false) ?: false
        if (!fromAdhan) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        Log.d(TarteelWidgetProvider.TAG, "adhan lock-screen flags applied")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureVerse(intent)
        // الحالة الساخنة: الـactivity موجودة في الخلفية والـintent الجديد بيوصل
        // هنا. من غير النداء ده Dart ما كانتش هتعرف إن فيه آية مستنية.
        notifyDart()
    }

    /** يقرا السورة والآية من الـintent (extras، أو الـdata URI كاحتياطي). */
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

    /** يبلّغ Dart إن فيه آية مستنية (الحالة الساخنة). */
    private fun notifyDart() {
        val channel = widgetChannel
        if (channel == null) {
            Log.d(TarteelWidgetProvider.TAG, "notifyDart skipped: channel not ready")
            return
        }
        if (pendingSurah <= 0 || pendingAyah <= 0) {
            Log.d(TarteelWidgetProvider.TAG, "notifyDart skipped: no pending verse")
            return
        }
        val verse = mapOf("surah" to pendingSurah, "ayah" to pendingAyah)
        Log.d(TarteelWidgetProvider.TAG, "notifyDart verse=$verse")
        // ما بنمسحش الأرقام هنا: Dart بياخدها بـtakePendingVerse وبيمسحها.
        channel.invokeMethod("onWidgetVerse", verse)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        widgetChannel = channel
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(true)
                    "update" -> {
                        // أول سطر في الهاندلر: إثبات إن النداء وصل للـnative.
                        // قبل ١٣ ديسمبر ٢٠٢٦ كان السطر ده غايب خالص لأن
                        // الـactivity دي ما كانتش شغالة.
                        Log.d(
                            TarteelWidgetProvider.TAG,
                            "update called body_len=" +
                                (call.argument<String>("body")?.length ?: -1),
                        )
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
                    "requestPin" -> {
                        try {
                            result.success(TarteelWidgetProvider.requestPin(this))
                        } catch (error: Exception) {
                            Log.e(TarteelWidgetProvider.TAG, "requestPin failed", error)
                            result.error("pin_failed", error.message, null)
                        }
                    }
                    "refresh" -> {
                        // Dart بيطلب إعادة حساب المحتوى؛ النص نفسه بيتجاب هنا من
                        // الجدول المضمّن (نفس نص صفحة القراءة)، فمفيش نص بيتكتب
                        // من برّه التطبيق.
                        Log.d(TarteelWidgetProvider.TAG, "refresh requested")
                        try {
                            TarteelWidgetProvider.refreshAll(this)
                            result.success(true)
                        } catch (error: Exception) {
                            Log.e(TarteelWidgetProvider.TAG, "refresh failed", error)
                            result.error("refresh_failed", error.message, null)
                        }
                    }
                    "updatePrayer" -> {
                        // بيانات ودجت المواقيت بتتحسب في Dart (نفس حساب
                        // الشاشة) وبتتكتب هنا، وبعدها الودجتات بتترسم.
                        try {
                            val prefs = getSharedPreferences(
                                TarteelWidgetProvider.PREFS,
                                Context.MODE_PRIVATE,
                            )
                            val editor = prefs.edit()
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_DAY,
                                call.argument<String>("day"),
                            )
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_HIJRI,
                                call.argument<String>("hijri"),
                            )
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_NEXT_NAME,
                                call.argument<String>("next_name"),
                            )
                            editor.putLong(
                                TarteelPrayerWidgetProvider.KEY_NEXT_AT,
                                call.argument<Long>("next_at") ?: 0L,
                            )
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_NEXT_LABEL,
                                call.argument<String>("next_label"),
                            )
                            // الشروق كمان: خانة سادسة في الودجت. من غيره كانت
                            // بتفضل `--:--` (مقاس ١٦ ديسمبر في شجرة الإتاحة).
                            for (key in listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")) {
                                editor.putLong(
                                    TarteelPrayerWidgetProvider.KEY_TIME_PREFIX + key,
                                    call.argument<Long>("time_" + key) ?: 0L,
                                )
                                // النص الجاهز ١٢ ساعة بـص/م من Dart: مصدر واحد
                                // للصيغة، والودجت بيرسمه زي ما هو.
                                editor.putString(
                                    TarteelPrayerWidgetProvider.KEY_TIME_LABEL_PREFIX + key,
                                    call.argument<String>("time_" + key + "_label"),
                                )
                            }
                            // بكرة: نفس الحقول ببادئة، فالودجت بيقلب لوحده عند
                            // نص الليل من غير ما التطبيق يتفتح.
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_PREFIX_TOMORROW +
                                    TarteelPrayerWidgetProvider.KEY_DAY,
                                call.argument<String>("tomorrow_day"),
                            )
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_PREFIX_TOMORROW +
                                    TarteelPrayerWidgetProvider.KEY_HIJRI,
                                call.argument<String>("tomorrow_hijri"),
                            )
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_PREFIX_TOMORROW +
                                    TarteelPrayerWidgetProvider.KEY_NEXT_NAME,
                                call.argument<String>("tomorrow_next_name"),
                            )
                            editor.putLong(
                                TarteelPrayerWidgetProvider.KEY_PREFIX_TOMORROW +
                                    TarteelPrayerWidgetProvider.KEY_NEXT_AT,
                                call.argument<Long>("tomorrow_next_at") ?: 0L,
                            )
                            editor.putString(
                                TarteelPrayerWidgetProvider.KEY_PREFIX_TOMORROW +
                                    TarteelPrayerWidgetProvider.KEY_NEXT_LABEL,
                                call.argument<String>("tomorrow_next_label"),
                            )
                            for (key in listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")) {
                                val prefix = TarteelPrayerWidgetProvider.KEY_PREFIX_TOMORROW
                                editor.putLong(
                                    prefix + TarteelPrayerWidgetProvider.KEY_TIME_PREFIX + key,
                                    call.argument<Long>("tomorrow_time_" + key) ?: 0L,
                                )
                                editor.putString(
                                    prefix + TarteelPrayerWidgetProvider.KEY_TIME_LABEL_PREFIX + key,
                                    call.argument<String>("tomorrow_time_" + key + "_label"),
                                )
                            }
                            editor.apply()
                            TarteelWidgets.refreshAll(this)
                            Log.d(
                                TarteelWidgetProvider.TAG,
                                "updatePrayer next=" + call.argument<String>("next_name"),
                            )
                            result.success(true)
                        } catch (error: Exception) {
                            Log.e(TarteelWidgetProvider.TAG, "updatePrayer failed", error)
                            result.error("update_prayer_failed", error.message, null)
                        }
                    }
                    "refreshWidgets" -> {
                        // التطبيق بيحفظ الثيم في SharedPreferences (الـplugin)
                        // وبعدها بينادي هنا: الودجتات بتقرا الثيم المحفوظ في
                        // لحظة الرسم وتترسم من جديد. مفيش ألوان بتتبعت من
                        // برّه، فمفيش مصدر تاني للاختيار.
                        try {
                            TarteelWidgets.refreshAll(this)
                            Log.d(
                                TarteelWidgetProvider.TAG,
                                "refreshWidgets theme=" +
                                    WidgetTheme.storedThemeId(this),
                            )
                            result.success(true)
                        } catch (error: Exception) {
                            Log.e(TarteelWidgetProvider.TAG, "refreshWidgets failed", error)
                            result.error("refresh_widgets_failed", error.message, null)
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
                            Log.d(TarteelWidgetProvider.TAG, "takePendingVerse none")
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // جدولة منبّهات الأذان: Dart بيطلب، وAlarmManager بيصحّي المستقبِل.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ADHAN_ALARM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val id = call.argument<Int>("id") ?: 0
                        val atMillis = call.argument<Long>("atMillis") ?: 0L
                        val resource = call.argument<String>("resource") ?: ""
                        val prayer = call.argument<String>("prayer") ?: ""
                        val recording = call.argument<String>("recording") ?: ""
                        if (id <= 0 || atMillis <= 0L || resource.isEmpty()) {
                            result.error("bad_args", "id/atMillis/resource ناقصين", null)
                        } else {
                            try {
                                result.success(
                                    AdhanAlarms.schedule(
                                        this, id, atMillis, resource, prayer,
                                        recording,
                                    ),
                                )
                            } catch (error: Exception) {
                                Log.e(ADHAN_ALARM_CHANNEL, "schedule failed", error)
                                result.error("schedule_failed", error.message, null)
                            }
                        }
                    }
                    "scheduleInexact" -> {
                        val id = call.argument<Int>("id") ?: 0
                        val atMillis = call.argument<Long>("atMillis") ?: 0L
                        val resource = call.argument<String>("resource") ?: ""
                        val prayer = call.argument<String>("prayer") ?: ""
                        val recording = call.argument<String>("recording") ?: ""
                        if (id <= 0 || atMillis <= 0L || resource.isEmpty()) {
                            result.error("bad_args", "id/atMillis/resource ناقصين", null)
                        } else {
                            try {
                                result.success(
                                    AdhanAlarms.scheduleInexact(
                                        this, id, atMillis, resource, prayer,
                                        recording,
                                    ),
                                )
                            } catch (error: Exception) {
                                Log.e(ADHAN_ALARM_CHANNEL, "scheduleInexact failed", error)
                                result.error("schedule_failed", error.message, null)
                            }
                        }
                    }
                    "cancel" -> {
                        try {
                            AdhanAlarms.cancel(this, call.argument<Int>("id") ?: 0)
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("cancel_failed", error.message, null)
                        }
                    }
                    "cancelAll" -> {
                        try {
                            AdhanAlarms.cancelAll(this)
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("cancel_all_failed", error.message, null)
                        }
                    }
                    "canScheduleExact" -> result.success(AdhanAlarms.canScheduleExact(this))
                    else -> result.notImplemented()
                }
            }

        // التحكم في تشغيل الأذان: الخدمة هي المصدر الوحيد للصوت.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ADHAN_PLAYBACK_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        val resource = call.argument<String>("resource") ?: ""
                        if (resource.isEmpty()) {
                            result.error("bad_args", "resource فاضي", null)
                        } else {
                            try {
                                AdhanPlaybackService.start(this, resource)
                                result.success(true)
                            } catch (error: Exception) {
                                Log.e(ADHAN_PLAYBACK_CHANNEL, "start failed", error)
                                result.error("start_failed", error.message, null)
                            }
                        }
                    }
                    "stop" -> {
                        AdhanPlaybackService.stop(this)
                        result.success(true)
                    }
                    "mute" -> {
                        AdhanPlaybackService.mute(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // حماية الأذان من قتل التطبيقات في الخلفية.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, POWER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "state" -> result.success(powerState())
                    "requestBatteryExemption" ->
                        result.success(PowerProtection.requestIgnoreBatteryOptimizations(this))
                    "openAutostart" ->
                        result.success(PowerProtection.openAutostart(this))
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

    /**
     * حالة حماية الطاقة. دالة منفصلة عشان `mapOf` جوه `when` بيتلخبط مع
     * سهم الشروط في Kotlin.
     */
    private fun powerState(): Map<String, Any> = mapOf(
        "ignoringBatteryOptimizations" to
            PowerProtection.isIgnoringBatteryOptimizations(this),
        "manufacturer" to PowerProtection.manufacturer(),
    )

    companion object {
        private const val CHANNEL = "tarteel/widget"
        const val KEY_ADHAN = "tarteel_adhan"
        private const val SYSTEM_CHANNEL = "tarteel/system"
        private const val ADHAN_ALARM_CHANNEL = "tarteel/adhan_alarm"
        private const val ADHAN_PLAYBACK_CHANNEL = "tarteel/adhan_playback"
        private const val POWER_CHANNEL = "tarteel/power"
    }
}
