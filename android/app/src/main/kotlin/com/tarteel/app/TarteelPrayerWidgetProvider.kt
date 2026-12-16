package com.tarteel.app

import android.app.AlarmManager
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
import java.util.TimeZone

/**
 * ودجت المواقيت (٤×٢): التاريخ الهجري، الصلاة الجاية ووقتها، عدّاد، ومواقيت
 * اليوم الخمسة.
 *
 * البيانات بتتحسب في التطبيق (`WidgetPrayerData` في Dart) وبتتكتب هنا في
 * الـprefs؛ الودجت بيرسم بس، ومفيش شبكة ولا عمل في الخلفية.
 *
 * العدّاد كلام بأرقام عربية-هندية («ساعة و٥٩ دقيقة») وبيتحسب من وقت الصلاة عند
 * كل رسمة، مش رقم مخزّن. نبضة كل دقيقة (غير دقيقة عن قصد) بتحدّثه، وبتشتغل بس
 * لما فيه ودجت متركّب. ولو الوقت عدّى أو البيانات مش بتاعة النهارده، العدّاد
 * بيتشال والوقت لوحده يفضل: رقم صحيح بدل عدّاد غلط.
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

    /** أول ودجت اتركّب: نبدأ نبضة العدّاد. */
    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        WidgetTicker.start(context)
    }

    /** آخر ودجت اتشال: مفيش حاجة تتحدّث، فمفيش داعي نصحي الجهاز. */
    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        WidgetTicker.stop(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action != WidgetTicker.ACTION_TICK) return
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(
            android.content.ComponentName(context, TarteelPrayerWidgetProvider::class.java),
        )
        if (ids.isEmpty()) {
            WidgetTicker.stop(context)
            return
        }
        onUpdate(context, manager, ids)
    }

    companion object {
        const val TAG = "TarteelPrayerWidget"

        /** نفس prefs الودجت التاني: مصدر واحد للنص والمواقيت. */
        const val PREFS = TarteelWidgetProvider.PREFS

        const val KEY_DAY = "prayer_day"
        const val KEY_HIJRI = "prayer_hijri"
        const val KEY_NEXT_NAME = "prayer_next_name"
        const val KEY_NEXT_AT = "prayer_next_at"
        const val KEY_NEXT_LABEL = "prayer_next_label"
        const val KEY_TIME_PREFIX = "prayer_time_"
        const val KEY_TIME_LABEL_PREFIX = "prayer_time_label_"

        /** بادئة حقول بكرة: نفس المفاتيح، فالودجت بيقرا بالبادئة دي. */
        const val KEY_PREFIX_TOMORROW = "tomorrow_"

        private val KEYS = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")

        fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.tarteel_prayer_widget)
            val theme = WidgetTheme.current(context)

            // الخلفية والألوان من الثيم المختار.
            views.setInt(R.id.prayer_widget_root, "setBackgroundResource", theme.backgroundRes)
            views.setTextColor(R.id.prayer_widget_hijri, theme.secondaryText)
            views.setTextColor(R.id.prayer_widget_crescent, theme.secondaryText)
            views.setTextColor(R.id.prayer_widget_mark, theme.secondaryText)
            views.setTextColor(R.id.prayer_widget_next_label, theme.secondaryText)
            views.setTextColor(R.id.prayer_widget_remaining_label, theme.secondaryText)
            views.setTextColor(R.id.prayer_widget_next_name, theme.accent)
            views.setTextColor(R.id.prayer_widget_next_time, theme.text)
            views.setTextColor(R.id.prayer_widget_countdown, theme.accent)
            for (key in KEYS) {
                views.setTextColor(slotLabelIdFor(key), theme.secondaryText)
                views.setTextColor(timeIdFor(key), theme.text)
                views.setInt(slotIdFor(key), "setBackgroundColor", 0)
            }

            val today = DailyVerseNative.dayKey(Calendar.getInstance())
            val storedDay = prefs.getString(KEY_DAY, null)
            val tomorrowDay = prefs.getString(KEY_PREFIX_TOMORROW + KEY_DAY, null)
            // اليوم اتغيّر والتطبيق مقفول: بنقلب على بيانات بكرة اللي التطبيق
            // حفظها مع بيانات النهارده، بدل ما نستنى حد يفتح التطبيق.
            val prefix = if (storedDay != today && tomorrowDay == today) {
                KEY_PREFIX_TOMORROW
            } else {
                ""
            }
            val hijri = prefs.getString(prefix + KEY_HIJRI, null)
            views.setTextViewText(
                R.id.prayer_widget_hijri,
                hijri ?: context.getString(R.string.widget_prayer_no_data),
            )

            val day = if (prefix.isEmpty()) storedDay else tomorrowDay
            val nextAt = prefs.getLong(prefix + KEY_NEXT_AT, 0L)
            val nextName = prefs.getString(prefix + KEY_NEXT_NAME, null)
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
                    if (nextAt > 0L) label(prefs, nextAt, prefix = prefix) else "",
                )
            } else {
                views.setTextViewText(R.id.prayer_widget_next_name, nextName)
                views.setTextViewText(
                    R.id.prayer_widget_next_time,
                    label(prefs, nextAt, prefix = prefix),
                )
                // العدّاد بالكلام، وبيتحسب من وقت الصلاة عند كل رسمة — مش رقم
                // مخزّن بيتناقص، فلو Doze حبس التحديث ست دقايق الرسمة اللي
                // بعده بتقول الحقيقة. ولو الوقت عدّى أو البيانات مش بتاعة
                // النهارده، بنشيل العدّاد بدل ما نكتب رقم غلط: «العصر ٢:٤١ م»
                // لوحده جملة كاملة وصحيحة.
                val remaining = nextAt - now
                val words = if (remaining > 0) PrayerCountdownWords.words(remaining) else ""
                if (words.isEmpty()) {
                    views.setViewVisibility(R.id.prayer_widget_countdown, View.GONE)
                } else {
                    views.setTextViewText(R.id.prayer_widget_countdown, words)
                    views.setViewVisibility(R.id.prayer_widget_countdown, View.VISIBLE)
                }
            }

            for (key in KEYS) {
                val at = prefs.getLong(prefix + KEY_TIME_PREFIX + key, 0L)
                views.setTextViewText(
                    timeIdFor(key),
                    if (at > 0L) {
                        label(prefs, at, suffix = key, prefix = prefix)
                    } else {
                        context.getString(R.string.widget_time_placeholder)
                    },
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

            // شريط التقدّم: نسبة ما عدّى بين آخر صلاة قبله والصلاة الجاية.
            // لو مفيش طرفين معروفين بيفضل فاضي بدل ما يعرض نسبة مخترعة.
            val progress = if (upcoming) {
                progressPercent(prefs, now, nextAt, prefix)
            } else {
                0
            }
            views.setProgressBar(R.id.prayer_widget_progress, 100, progress, false)
            // مسار الشريط بلون «line» بتاع الثيم، والملوّن بلون التمييز.
            // اللون في XML كان ثابت، فكان بيبان خط غامق على كارت كريمي.
            views.setInt(R.id.prayer_widget_progress, "setBackgroundColor", theme.line)
            // الملوّن بيتلوّن بلون التمييز. `setProgressTintList` بتاخد
            // ColorStateList مش int، و`setColorInt` في RemoteViews بتاخد لونين
            // (نهار/ليل) — فالتنفيذ عبر `setColorStateList` (API عام، والـ
            // ProgressBar معلّم عليها @RemotableViewMethod).
            views.setColorStateList(
                R.id.prayer_widget_progress,
                "setProgressTintList",
                android.content.res.ColorStateList.valueOf(theme.accent),
            )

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

        /**
         * نسبة التقدّم بين آخر صلاة عدّت والصلاة الجاية (٠–١٠٠).
         * بترجع ٠ لو مفيش طرفين، فالودجت ما بيدّعيش نسبة مش محسوبة.
         */
        private fun progressPercent(
            prefs: android.content.SharedPreferences,
            now: Long,
            nextAt: Long,
            prefix: String,
        ): Int {
            var previous = 0L
            for (key in KEYS) {
                // الشروق مش صلاة، فمش طرف في التقدّم.
                if (key == "sunrise") continue
                val at = prefs.getLong(prefix + KEY_TIME_PREFIX + key, 0L)
                if (at in 1 until now && at > previous) previous = at
            }
            if (previous <= 0L || nextAt <= previous) return 0
            val elapsed = (now - previous).toDouble()
            val span = (nextAt - previous).toDouble()
            return ((elapsed / span) * 100).toInt().coerceIn(0, 100)
        }

        /** لون التمييز بشفافية ١٠٪ (accent.wash في جدول التوكنز). */
        private fun washColor(accent: Int): Int {
            val alpha = Math.round(255 * 0.10f)
            return (accent and 0x00FFFFFF) or (alpha shl 24)
        }

        /**
         * النص الجاهز اللي التطبيق كتبه («٥:٠٣ ص»)، ولو مش موجود (prefs قديمة)
         * بنحسبه هنا بنفس الصيغة: ١٢ ساعة بـص/م بأرقام عربية-هندية.
         */
        private fun label(
            prefs: android.content.SharedPreferences,
            epochMs: Long,
            suffix: String? = null,
            prefix: String = "",
        ): String {
            val key = prefix +
                if (suffix == null) KEY_NEXT_LABEL else KEY_TIME_LABEL_PREFIX + suffix
            val stored = prefs.getString(key, null)
            if (!stored.isNullOrBlank()) return stored
            return clock(epochMs)
        }

        /** وقت بأرقام عربية-هندية بنظام ١٢ ساعة: «٥:٠٣ ص»، بتوقيت القاهرة. */
        private fun clock(epochMs: Long): String {
            // نفس توقيت الشاشة: المواقيت محسوبة لمصر وبتتعرض بتوقيت القاهرة
            // حتى لو الجهاز في توقيت تاني (R3-١). الودجت كان بيستخدم توقيت
            // الجهاز، فكان بيفرق ٣ ساعات عن الشاشة (مقاس ١٦ ديسمبر).
            val calendar = Calendar.getInstance(TimeZone.getTimeZone("Africa/Cairo"))
                .apply { timeInMillis = epochMs }
            val hour24 = calendar.get(Calendar.HOUR_OF_DAY)
            val hour12 = if (hour24 % 12 == 0) 12 else hour24 % 12
            val hour = DailyVerseNative.arabicDigits(hour12)
            val minute = DailyVerseNative.arabicDigits(calendar.get(Calendar.MINUTE))
                .padStart(2, '٠')
            val suffix = if (hour24 >= 12) "م" else "ص"
            return hour + ":" + minute + " " + suffix
        }

        private fun prayerLabelIdFor(key: String): Int = when (key) {
            "fajr" -> R.string.prayer_fajr
            "sunrise" -> R.string.prayer_sunrise
            "dhuhr" -> R.string.prayer_dhuhr
            "asr" -> R.string.prayer_asr
            "maghrib" -> R.string.prayer_maghrib
            else -> R.string.prayer_isha
        }

        private fun slotIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.prayer_slot_fajr
            "sunrise" -> R.id.prayer_slot_sunrise
            "dhuhr" -> R.id.prayer_slot_dhuhr
            "asr" -> R.id.prayer_slot_asr
            "maghrib" -> R.id.prayer_slot_maghrib
            else -> R.id.prayer_slot_isha
        }

        private fun timeIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.prayer_time_fajr
            "sunrise" -> R.id.prayer_time_sunrise
            "dhuhr" -> R.id.prayer_time_dhuhr
            "asr" -> R.id.prayer_time_asr
            "maghrib" -> R.id.prayer_time_maghrib
            else -> R.id.prayer_time_isha
        }

        /** معرّف اسم الصلاة جوه الخانة (أول TextView في كل slot). */
        private fun slotLabelIdFor(key: String): Int = when (key) {
            "fajr" -> R.id.prayer_label_fajr
            "sunrise" -> R.id.prayer_label_sunrise
            "dhuhr" -> R.id.prayer_label_dhuhr
            "asr" -> R.id.prayer_label_asr
            "maghrib" -> R.id.prayer_label_maghrib
            else -> R.id.prayer_label_isha
        }
    }
}

/**
 * نبضة كل دقيقة لتحديث عدّاد الودجت.
 *
 * قرار ١٥ ديسمبر ٢٠٢٦: **غير دقيقة عن قصد** — المنبّهات الدقيقة محجوزة للأذان
 * نفسه، ومش صح نصرفها على عدّاد. بتشتغل بس لما فيه ودجت متركّب، وبتتقفل لما
 * آخر ودجت يتشال. في Doze ممكن تتأخر، ولما تصحى الرسمة بتحسب من جديد من وقت
 * الصلاة، فالمكتوب بيفضل صحيح أو ما يبقاش موجود.
 */
object WidgetTicker {

    const val ACTION_TICK = "com.tarteel.app.PRAYER_WIDGET_TICK"

    private const val REQUEST = 9100
    private const val INTERVAL_MS = 60_000L

    fun start(context: Context) {
        val manager = context.getSystemService(AlarmManager::class.java) ?: return
        manager.setInexactRepeating(
            AlarmManager.RTC,
            System.currentTimeMillis() + INTERVAL_MS,
            INTERVAL_MS,
            pending(context),
        )
    }

    fun stop(context: Context) {
        val manager = context.getSystemService(AlarmManager::class.java) ?: return
        manager.cancel(pending(context))
    }

    private fun pending(context: Context): PendingIntent {
        val intent = Intent(context, TarteelPrayerWidgetProvider::class.java).apply {
            action = ACTION_TICK
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
