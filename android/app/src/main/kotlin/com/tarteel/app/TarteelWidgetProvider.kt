package com.tarteel.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/**
 * ودجت ترتيل: الصلاة الجاية بالاسم والوقت والعدّاد، مواقيت اليوم، التاريخ الهجري،
 * وسطر آية اليوم.
 *
 * المحتوى كله بيتحسب في التطبيق أو هنا (آية اليوم)، والودجت بيرسم ويشغّل العدّاد
 * بـ`Chronometer` (بيتحرك من غير ما حد يكتب فيه). مفيش شبكة ولا عمل في الخلفية.
 *
 * عيب (١٥ ديسمبر ٢٠٢٦، ملاحظة أحمد): الودجت كان «نص في مربع» — مفيش مواقيت ولا
 * عدّاد ولا تاريخ. دلوقتي فيه حجمين: ٤×٢ (كل حاجة) و٢×٢ (الصلاة الجاية بس).
 */
class TarteelWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context, id))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        // الحجم اتغيّر (المستخدم كبّر/صغّر الودجت): نعيد الرسم بالتخطيط المناسب.
        appWidgetManager.updateAppWidget(appWidgetId, buildViews(context, appWidgetId))
    }

    companion object {
        const val TAG = "TarteelWidget"
        const val PREFS = "tarteel_widget"
        const val KEY_TITLE = "title"
        const val KEY_BODY = "body"
        const val KEY_FOOTER = "footer"

        /** سورة/آية آية اليوم: الودجت بيدوس عليه فيفتح صفحة القراءة عليها. */
        const val KEY_SURAH = "surah"
        const val KEY_AYAH = "ayah"

        /** بصمة نص الجدول المضمّن: لو المحفوظ غيرها، المحتوى قديم ويتكتب من جديد. */
        const val KEY_TEXT_VERSION = "text_version"

        /** مواقيت اليوم والصلاة الجاية (بتتكتب من التطبيق). */
        const val KEY_PRAYER_DAY = "prayer_day"
        const val KEY_PRAYER_HIJRI = "prayer_hijri"
        const val KEY_PRAYER_NEXT_NAME = "prayer_next_name"
        const val KEY_PRAYER_NEXT_AT = "prayer_next_at"
        const val KEY_PRAYER_TIME_PREFIX = "prayer_time_"

        private val PRAYER_KEYS = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")

        /** أقل عرض (dp) اللي تحته بنستخدم تخطيط ٢×٢. */
        private const val COMPACT_MAX_WIDTH_DP = 200

        private fun isCompact(context: Context, widgetId: Int): Boolean {
            if (widgetId < 0) return false
            val options = AppWidgetManager.getInstance(context).getAppWidgetOptions(widgetId)
            val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
            return width in 1 until COMPACT_MAX_WIDTH_DP
        }

        fun buildViews(context: Context, widgetId: Int = -1): RemoteViews {
            val compact = isCompact(context, widgetId)
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(
                context.packageName,
                if (compact) R.layout.tarteel_widget_compact else R.layout.tarteel_widget,
            )
            val savedTitle = prefs.getString(KEY_TITLE, null)
            val savedBody = prefs.getString(KEY_BODY, null)
            val savedFooter = prefs.getString(KEY_FOOTER, null)
            val savedSurah = prefs.getInt(KEY_SURAH, 0)
            val savedAyah = prefs.getInt(KEY_AYAH, 0)
            val savedTextVersion = prefs.getString(KEY_TEXT_VERSION, null)
            // آية اليوم: لو مفيش محتوى محفوظ، الودجت بيحسبها من الجدول المضمّن
            // (نفس نص صفحة القراءة) ويكتبها بنفسه.
            val choice = DailyVerseNative.choose(
                savedTitle,
                savedBody,
                savedFooter,
                savedSurah,
                savedAyah,
                savedTextVersion,
                Calendar.getInstance(),
                context.getString(R.string.widget_default_title),
                context.getString(R.string.widget_default_body),
                context.getString(R.string.widget_default_footer),
                context.resources.getInteger(R.integer.widget_default_surah),
                context.resources.getInteger(R.integer.widget_default_ayah),
            )
            val payload = choice.payload
            if (choice.needsWrite) {
                prefs.edit()
                    .putString(KEY_TITLE, payload.title)
                    .putString(KEY_BODY, payload.body)
                    .putString(KEY_FOOTER, payload.footer)
                    .putInt(KEY_SURAH, payload.surah)
                    .putInt(KEY_AYAH, payload.ayah)
                    .putString(KEY_TEXT_VERSION, DailyVerseNative.TEXT_VERSION)
                    .apply()
                Log.d(
                    TAG,
                    "prefs written by widget surah=" + payload.surah +
                        " ayah=" + payload.ayah + " len=" + payload.body.length,
                )
            }
            Log.d(
                TAG,
                "buildViews saved=" + (savedBody != null) + " len=" + (savedBody?.length ?: 0) +
                    " used=" + payload.surah + ":" + payload.ayah + " compact=" + compact,
            )

            renderPrayer(context, views, prefs, compact)
            if (!compact) {
                views.setTextViewText(R.id.widget_body, payload.body)
            }

            // الضغط على الودجت بيفتح صفحة القراءة على الآية المعروضة.
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launch != null) {
                launch.addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                launch.data = Uri.parse(
                    "tarteel://verse?surah=" + payload.surah + "&ayah=" + payload.ayah,
                )
                launch.putExtra(KEY_SURAH, payload.surah)
                launch.putExtra(KEY_AYAH, payload.ayah)
                val pending = PendingIntent.getActivity(
                    context,
                    0,
                    launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                views.setOnClickPendingIntent(R.id.widget_root, pending)
            }
            Log.d(TAG, "click intent surah=" + payload.surah + " ayah=" + payload.ayah)
            return views
        }

        /** الصلاة الجاية والمواقيت والعدّاد والتاريخ الهجري. */
        private fun renderPrayer(
            context: Context,
            views: RemoteViews,
            prefs: android.content.SharedPreferences,
            compact: Boolean,
        ) {
            val hijri = prefs.getString(KEY_PRAYER_HIJRI, null)
            if (hijri != null) views.setTextViewText(R.id.widget_hijri, hijri)

            val day = prefs.getString(KEY_PRAYER_DAY, null)
            val today = DailyVerseNative.dayKey(Calendar.getInstance())
            val fresh = day != null && day == today
            val nextAt = prefs.getLong(KEY_PRAYER_NEXT_AT, 0L)
            val nextName = prefs.getString(KEY_PRAYER_NEXT_NAME, null)

            if (!fresh || nextAt <= 0L || nextName.isNullOrBlank()) {
                // المواقيت قديمة: بنقولها صريح بدل ما نعرض وقت غلط.
                Log.d(TAG, "prayer data stale day=" + day + " today=" + today)
                views.setTextViewText(R.id.widget_next_name, context.getString(R.string.widget_default_next))
                views.setTextViewText(R.id.widget_next_time, context.getString(R.string.widget_time_placeholder))
                views.setViewVisibility(R.id.widget_countdown, View.GONE)
                if (!compact) {
                    for (key in PRAYER_KEYS) {
                        views.setTextViewText(
                            timeIdFor(key),
                            context.getString(R.string.widget_time_placeholder),
                        )
                        views.setInt(slotIdFor(key), "setBackgroundResource", 0)
                    }
                }
                return
            }

            views.setTextViewText(R.id.widget_next_name, nextName)
            views.setTextViewText(
                R.id.widget_next_time,
                clock(prefs.getLong(KEY_PRAYER_TIME_PREFIX + nextKeyName(nextName), 0L), nextAt),
            )
            // العدّاد: Chronometer بين العد التنازلي بنفسه، مفيش تحديث من التطبيق.
            val base = nextAt - SystemClock.elapsedRealtime()
            views.setChronometer(R.id.widget_countdown, base, null, true)
            views.setChronometerCountDown(R.id.widget_countdown, true)
            views.setViewVisibility(R.id.widget_countdown, View.VISIBLE)

            if (!compact) {
                for (key in PRAYER_KEYS) {
                    val at = prefs.getLong(KEY_PRAYER_TIME_PREFIX + key, 0L)
                    val isNext = nextName == context.getString(prayerLabelIdFor(key))
                    views.setTextViewText(timeIdFor(key), clock(at, at))
                    views.setInt(
                        slotIdFor(key),
                        "setBackgroundResource",
                        if (isNext) R.drawable.widget_pill else 0,
                    )
                    views.setInt(
                        timeIdFor(key),
                        "setTextColor",
                        if (isNext) 0xFF6FBDB3.toInt() else 0xFFEDE6D8.toInt(),
                    )
                }
            }
        }

        private fun nextKeyName(nextName: String): String = when (nextName) {
            "الفجر" -> "fajr"
            "الظهر" -> "dhuhr"
            "العصر" -> "asr"
            "المغرب" -> "maghrib"
            "العشاء" -> "isha"
            else -> "fajr"
        }

        private fun prayerLabelIdFor(key: String): Int = when (key) {
            "fajr" -> R.string.prayer_fajr
            "dhuhr" -> R.string.prayer_dhuhr
            "asr" -> R.string.prayer_asr
            "maghrib" -> R.string.prayer_maghrib
            else -> R.string.prayer_isha
        }

        private fun slotIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.widget_slot_fajr
            "dhuhr" -> R.id.widget_slot_dhuhr
            "asr" -> R.id.widget_slot_asr
            "maghrib" -> R.id.widget_slot_maghrib
            else -> R.id.widget_slot_isha
        }

        private fun timeIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.widget_time_fajr
            "dhuhr" -> R.id.widget_time_dhuhr
            "asr" -> R.id.widget_time_asr
            "maghrib" -> R.id.widget_time_maghrib
            else -> R.id.widget_time_isha
        }

        /** وقت بأرقام عربية هندية `HH:mm`. */
        private fun clock(epochMs: Long, fallback: Long): String {
            val value = if (epochMs > 0L) epochMs else fallback
            if (value <= 0L) return "--:--"
            val calendar = Calendar.getInstance().apply { timeInMillis = value }
            val hour = DailyVerseNative.arabicDigits(calendar.get(Calendar.HOUR_OF_DAY))
            val minute = DailyVerseNative.arabicDigits(calendar.get(Calendar.MINUTE)).padStart(2, '٠')
            return hour + ":" + minute
        }

        /** يعيد رسم كل نسخ الودجت بعد تغيّر المحتوى. */
        fun refreshAll(context: Context) {
            Log.d(TAG, "refreshAll requested")
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, TarteelWidgetProvider::class.java),
            )
            for (id in ids) {
                manager.updateAppWidget(id, buildViews(context, id))
            }
        }
    }
}
