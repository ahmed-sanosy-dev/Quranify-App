package com.tarteel.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import android.widget.RemoteViews
import java.util.Calendar

/**
 * ودجت ترتيل (FR-34): يعرض آية اليوم أو آخر ما دُفع إليه من التطبيق.
 *
 * المحتوى يُكتب من جهة Flutter في SharedPreferences باسم [PREFS]، والودجت
 * يقرأه فقط. لا شبكة ولا عمل في الخلفية.
 */
class TarteelWidgetProvider : AppWidgetProvider() {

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

        /**
         * الثيم المختار في التطبيق وألوانه (١٥ ديسمبر ٢٠٢٦).
         *
         * قرار أحمد: التطبيق فيه ثيمات يختار منها المستخدم، والودجت بيتبع الثيم
         * المختار. Dart بيبعت المعرّف والألوان كأرقام ARGB على قناة
         * `tarteel/widget` (setTheme)، والودجت بيرسم بيها: الخلفية من drawable
         * مطابق للثيم، والنصوص بالألوان المحفوظة.
         */
        const val KEY_THEME_ID = "theme_id"
        const val KEY_COLOR_SURFACE = "color_surface"
        const val KEY_COLOR_TEXT = "color_text"
        const val KEY_COLOR_SECONDARY = "color_secondary"
        const val KEY_COLOR_ACCENT = "color_accent"

        /** ألوان الودجت المستخدمة في نسخة واحدة. */
        private class WidgetTheme(
            val backgroundRes: Int,
            val text: Int,
            val secondaryText: Int,
            val accent: Int,
        )

        /**
         * ألوان الثيم المحفوظ. لو مفيش ثيم محفوظ (نسخة قديمة من التطبيق أو أول
         * تشغيل) بيرجع نفس ألوان الودجت اللي كانت قبل الثيمات، فالودجت ما
         * يفضلش بلا ألوان.
         */
        private fun themeColors(context: Context): WidgetTheme {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val id = prefs.getString(KEY_THEME_ID, null)
            // ثيمات التصميم الأربعة (سبِك v5، القسم ١٧)، وبعدهم الثيمين
            // القديمين للتوافق. الودجت واحد بيتغيّر لونه، مش ودجت لكل ثيم.
            // معرّفات v6 §١٨ (نص، مش ترتيب). المعرّفات القديمة بتتحوّل لنفس
            // الرسم عشان الاختيار المحفوظ في نسخة سابقة ما يتضيّعش.
            val backgroundRes = when (id) {
                "mihrab_night", "mihrab" -> R.drawable.widget_background_mihrab_night
                "parchment", "waraq" -> R.drawable.widget_background_parchment
                "nile", "nili" -> R.drawable.widget_background_nile
                "abbasid", "abbasi" -> R.drawable.widget_background_abbasid
                "day" -> R.drawable.widget_background_day
                "night" -> R.drawable.widget_background
                else -> R.drawable.widget_background_mihrab_night
            }
            return WidgetTheme(
                backgroundRes = backgroundRes,
                text = prefs.getInt(KEY_COLOR_TEXT, 0xFFEDE6D8.toInt()),
                secondaryText = prefs.getInt(KEY_COLOR_SECONDARY, 0xFF9BB0AA.toInt()),
                accent = prefs.getInt(KEY_COLOR_ACCENT, 0xFF2FD8A8.toInt()),
            )
        }

        fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.tarteel_widget)
            // عيب ٥ (١٠ ديسمبر ٢٠٢٦): الودجت كان بيطلب من المستخدم يفتح التطبيق.
            // دلوقتي بيعرض آخر آية محفوظة، ولو مفيش، بيحسبها بنفسه.
            val savedTitle = prefs.getString(KEY_TITLE, null)
            val savedBody = prefs.getString(KEY_BODY, null)
            val savedFooter = prefs.getString(KEY_FOOTER, null)
            val savedSurah = prefs.getInt(KEY_SURAH, 0)
            val savedAyah = prefs.getInt(KEY_AYAH, 0)
            val savedTextVersion = prefs.getString(KEY_TEXT_VERSION, null)
            // عيب (١٣ ديسمبر ٢٠٢٦، قياس المحاكي): `tarteel_widget.xml` كان ٠ بايت
            // والودجت على النص الافتراضي، لأن الكتابة كانت من Dart بس وقناة
            // `tarteel/widget` ما كانتش موجودة أصلًا (MainActivity مش في
            // الـmanifest). دلوقتي القرار كله هنا: لو مفيش محتوى محفوظ، الودجت
            // بيحسب آية اليوم من الجدول المضمّن ويكتبها بنفسه.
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
                    " used=" + payload.surah + ":" + payload.ayah,
            )
            // ألوان الثيم المختار: خلفية مطابقة للثيم ونصوص بألوان لوحته.
            val theme = themeColors(context)
            views.setInt(R.id.widget_root, "setBackgroundResource", theme.backgroundRes)
            views.setTextColor(R.id.widget_title, theme.accent)
            views.setTextColor(R.id.widget_body, theme.text)
            views.setTextColor(R.id.widget_footer, theme.secondaryText)
            views.setTextViewText(R.id.widget_title, payload.title)
            views.setTextViewText(R.id.widget_body, payload.body)
            views.setTextViewText(R.id.widget_footer, payload.footer)
            // عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): الضغط على الودجت كان بيفتح
            // التطبيق على شاشته الافتراضية («الختمة») لأن الـintent كان
            // getLaunchIntentForPackage بدون أي extra ولا data.
            //
            // بنسيب نفس launch intent (اللي كان بيفتح التطبيق فعلًا) وبنضيف
            // عليه السورة والآية: extras + data URI. محاولة استخدام
            // `Intent(context, MainActivity)` بدلًا منه خلت الضغط ما يفتحش
            // التطبيق خالص على الجهاز (قياس ١٢ ديسمبر ٢٠٢٦).
            // أرقام الـintent هي نفس الآية المعروضة فوق (آية اليوم المحسوبة
            // هنا أو المحفوظة)، ومش أرقام ثابتة من الموارد. أرقام
            // `widget_default_*` بقت آخر احتياطي جوه DailyVerseNative.choose.
            val surah = payload.surah
            val ayah = payload.ayah
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launch != null) {
                launch.addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                launch.data = Uri.parse("tarteel://verse?surah=" + surah + "&ayah=" + ayah)
                launch.putExtra(KEY_SURAH, surah)
                launch.putExtra(KEY_AYAH, ayah)
                val pending = PendingIntent.getActivity(
                    context,
                    0,
                    launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                views.setOnClickPendingIntent(R.id.widget_root, pending)
            }
            Log.d(TAG, "click intent surah=" + surah + " ayah=" + ayah)
            return views
        }

        /** يعيد رسم كل نسخ الودجت بعد تغيّر المحتوى. */
        fun refreshAll(context: Context) {
            Log.d(TAG, "refreshAll requested")
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, TarteelWidgetProvider::class.java),
            )
            for (id in ids) {
                manager.updateAppWidget(id, buildViews(context))
            }
        }
    }
}
