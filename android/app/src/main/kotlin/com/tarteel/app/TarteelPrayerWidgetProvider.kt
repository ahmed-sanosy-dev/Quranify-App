package com.tarteel.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/**
 * ودجت المواقيت (٤×٢): التاريخ الهجري، الصلاة الجاية ووقتها، عدّاد، ومواقيت
 * اليوم الخمسة.
 *
 * البيانات بتتحسب في التطبيق (`WidgetPrayerData` في Dart) وبتتكتب هنا في
 * الـprefs؛ الودجت بيرسم بس، ومفيش شبكة ولا عمل في الخلفية.
 *
 * العدّاد أمانته: `Chronometer` بيعد بنفسه من غير أي تحديث، فمينفعش «يتجمّد على
 * رقم قديم». ولو البيانات مش بتاعة النهارده أو وقت الصلاة الجاية عدّى، الودجت
 * بيعرض وقت الصلاة بدل العدّاد — رقم صحيح بدل عدّاد غلط.
 *
 * الألوان كلها من [WidgetTheme] (الثيم المختار) وقت الرسم، زي ودجت الآية.
 */
class TarteelPrayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context))
        }
    }

    companion object {
        const val TAG = "TarteelPrayerWidget"

        /** نفس prefs الودجت التاني: مصدر واحد للنص والمواقيت. */
        const val PREFS = TarteelWidgetProvider.PREFS

        const val KEY_DAY = "prayer_day"
        const val KEY_HIJRI = "prayer_hijri"
        const val KEY_NEXT_NAME = "prayer_next_name"
        const val KEY_NEXT_AT = "prayer_next_at"
        const val KEY_TIME_PREFIX = "prayer_time_"

        private val KEYS = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")

        fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.tarteel_prayer_widget)
            val theme = WidgetTheme.current(context)

            // الخلفية والألوان من الثيم المختار.
            views.setInt(R.id.prayer_widget_root, "setBackgroundResource", theme.backgroundRes)
            views.setTextColor(R.id.prayer_widget_hijri, theme.secondaryText)
            views.setTextColor(R.id.prayer_widget_next_name, theme.accent)
            views.setTextColor(R.id.prayer_widget_next_time, theme.text)
            views.setTextColor(R.id.prayer_widget_countdown, theme.accent)
            for (key in KEYS) {
                views.setTextColor(slotLabelIdFor(key), theme.secondaryText)
                views.setTextColor(timeIdFor(key), theme.text)
                views.setInt(slotIdFor(key), "setBackgroundColor", 0)
            }

            val hijri = prefs.getString(KEY_HIJRI, null)
            views.setTextViewText(
                R.id.prayer_widget_hijri,
                hijri ?: context.getString(R.string.widget_prayer_no_data),
            )

            val day = prefs.getString(KEY_DAY, null)
            val today = DailyVerseNative.dayKey(Calendar.getInstance())
            val nextAt = prefs.getLong(KEY_NEXT_AT, 0L)
            val nextName = prefs.getString(KEY_NEXT_NAME, null)
            val now = System.currentTimeMillis()
            // البيانات صالحة لو بتاعة النهارده ووقت الصلاة الجاية لسه جاي.
            val fresh = day != null && day == today
            val upcoming = fresh && nextAt > now && !nextName.isNullOrBlank()

            if (!upcoming) {
                Log.d(TAG, "prayer data not usable day=" + day + " today=" + today +
                    " nextAt=" + nextAt + " now=" + now)
                views.setViewVisibility(R.id.prayer_widget_countdown, View.GONE)
                views.setTextViewText(
                    R.id.prayer_widget_next_name,
                    if (fresh && !nextName.isNullOrBlank()) {
                        nextName
                    } else {
                        context.getString(R.string.widget_prayer_no_data)
                    },
                )
                views.setTextViewText(
                    R.id.prayer_widget_next_time,
                    if (nextAt > 0L) clock(nextAt) else "",
                )
            } else {
                views.setTextViewText(R.id.prayer_widget_next_name, nextName)
                views.setTextViewText(R.id.prayer_widget_next_time, clock(nextAt))
                // العدّاد بيعد بنفسه؛ الأساس = الوقت المتبقي من لحظة الرسم.
                val base = android.os.SystemClock.elapsedRealtime() + (nextAt - now)
                views.setChronometer(R.id.prayer_widget_countdown, base, "باقي %s", true)
                views.setChronometerCountDown(R.id.prayer_widget_countdown, true)
                views.setViewVisibility(R.id.prayer_widget_countdown, View.VISIBLE)
            }

            for (key in KEYS) {
                val at = prefs.getLong(KEY_TIME_PREFIX + key, 0L)
                views.setTextViewText(
                    timeIdFor(key),
                    if (at > 0L) clock(at) else context.getString(R.string.widget_time_placeholder),
                )
                val isNext = upcoming && nextName != null &&
                    nextName == context.getString(prayerLabelIdFor(key))
                if (isNext) {
                    // تظليل الصلاة الجاية بلون التمييز الشفاف (accent.wash).
                    views.setInt(
                        slotIdFor(key),
                        "setBackgroundColor",
                        washColor(theme.accent),
                    )
                }
            }

            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launch != null) {
                launch.addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                launch.data = Uri.parse("tarteel://prayer")
                val pending = PendingIntent.getActivity(
                    context,
                    0,
                    launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                views.setOnClickPendingIntent(R.id.prayer_widget_root, pending)
            }
            return views
        }

        /** لون التمييز بشفافية ١٠٪ (accent.wash في جدول التوكنز). */
        private fun washColor(accent: Int): Int {
            val alpha = Math.round(255 * 0.10f)
            return (accent and 0x00FFFFFF) or (alpha shl 24)
        }

        /** وقت بأرقام عربية-هندية `H:mm`. */
        private fun clock(epochMs: Long): String {
            val calendar = Calendar.getInstance().apply { timeInMillis = epochMs }
            val hour = DailyVerseNative.arabicDigits(calendar.get(Calendar.HOUR_OF_DAY))
            val minute = DailyVerseNative.arabicDigits(calendar.get(Calendar.MINUTE))
                .padStart(2, '٠')
            return hour + ":" + minute
        }

        private fun prayerLabelIdFor(key: String): Int = when (key) {
            "fajr" -> R.string.prayer_fajr
            "dhuhr" -> R.string.prayer_dhuhr
            "asr" -> R.string.prayer_asr
            "maghrib" -> R.string.prayer_maghrib
            else -> R.string.prayer_isha
        }

        private fun slotIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.prayer_slot_fajr
            "dhuhr" -> R.id.prayer_slot_dhuhr
            "asr" -> R.id.prayer_slot_asr
            "maghrib" -> R.id.prayer_slot_maghrib
            else -> R.id.prayer_slot_isha
        }

        private fun timeIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.prayer_time_fajr
            "dhuhr" -> R.id.prayer_time_dhuhr
            "asr" -> R.id.prayer_time_asr
            "maghrib" -> R.id.prayer_time_maghrib
            else -> R.id.prayer_time_isha
        }

        /** معرّف اسم الصلاة جوه الخانة (أول TextView في كل slot). */
        private fun slotLabelIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.prayer_label_fajr
            "dhuhr" -> R.id.prayer_label_dhuhr
            "asr" -> R.id.prayer_label_asr
            "maghrib" -> R.id.prayer_label_maghrib
            else -> R.id.prayer_label_isha
        }
    }
}
