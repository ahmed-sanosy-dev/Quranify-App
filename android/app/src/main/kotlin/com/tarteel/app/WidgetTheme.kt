package com.tarteel.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent

/**
 * ألوان ودجت الشاشة الرئيسية من الثيم المختار في التطبيق.
 *
 * عيب (١٥ ديسمبر ٢٠٢٦، قياس على المحاكي): الودجت فضل بخلفية `#0C211B` في
 * الأربع ثيمات. السبب إن الودجت كان بياخد ألوانه من prefs خاصة
 * (`tarteel_widget`) بتتكتب بقناة من Dart؛ لو النداء ما وصلش (أو التطبيق
 * اتقفل قبل الرد) الـprefs فضلت فاضية، والودجت رجع للافتراضي في كل ثيم.
 *
 * الحل: مصدر واحد. التطبيق بيحفظ الثيم في `FlutterSharedPreferences` بمفتاح
 * `flutter.themeId` (اللي الـshared_preferences plugin بيكتبه)، والودجت
 * بيقرا **نفس** المفتاح في لحظة الرسم. مفيش نسخة تانية من الاختيار، ومفيش
 * لون افتراضي بيسيب الودجت على ثيم واحد.
 *
 * الأرقام هنا لازم تطابق `lib/themes/app_themes.dart` بالحرف؛ في اختبار
 * (`widget_theme_wiring_test.dart`) بيقارن الاتنين وبيفشل لو اختلفوا.
 */
object WidgetTheme {

    /** prefs اللي بيستخدمها الـshared_preferences plugin. */
    private const val FLUTTER_PREFS = "FlutterSharedPreferences"

    /** المفتاح اللي التطبيق بيحفظ فيه معرّف الثيم (SharedPrefs.themeIdKey). */
    private const val THEME_KEY = "flutter.themeId"

    /** الافتراضي: «ليلة المحراب» (ثيم ١). */
    const val DEFAULT_THEME_ID = "mihrab_night"

    /** ألوان ثيم واحد كما تُرسم على الودجت. */
    class Palette(
        val backgroundRes: Int,
        val surface: Int,
        val text: Int,
        val secondaryText: Int,
        val accent: Int,
        /** لون الخطوط والفواصل — مسار شريط التقدّم في الودجت. */
        val line: Int,
    )

    /** معرّف الثيم المحفوظ. لو مفيش (تثبيت جديد) بيرجع الافتراضي. */
    fun storedThemeId(context: Context): String {
        val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val id = prefs.getString(THEME_KEY, null)
        return id ?: DEFAULT_THEME_ID
    }

    /** ألوان الثيم المحفوظ، بتُقرأ في لحظة الرسم مش وقت الحفظ. */
    fun current(context: Context): Palette = forId(storedThemeId(context))

    /** ألوان ثيم بمعرّفه. المعرّفات القديمة بتتحوّل لنفس الثيم. */
    fun forId(id: String): Palette = when (id) {
        "mihrab_night", "mihrab" -> Palette(
            R.drawable.widget_background_mihrab_night,
            0xFF0C211B.toInt(),
            0xFFEDE6D8.toInt(),
            0xFF9BB0AA.toInt(),
            0xFF2FD8A8.toInt(),
            0xFF1E443B.toInt(),
        )
        "parchment", "waraq" -> Palette(
            R.drawable.widget_background_parchment,
            0xFFFFFCF4.toInt(),
            0xFF16211D.toInt(),
            0xFF4A5A52.toInt(),
            0xFF0B6B52.toInt(),
            0xFFDCCFB4.toInt(),
        )
        "nile", "nili" -> Palette(
            R.drawable.widget_background_nile,
            0xFF0D2130.toInt(),
            0xFFEDF3F8.toInt(),
            0xFF9FB4C2.toInt(),
            0xFF4E9FE0.toInt(),
            0xFF1B3E52.toInt(),
        )
        "abbasid", "abbasi" -> Palette(
            R.drawable.widget_background_abbasid,
            0xFF221523.toInt(),
            0xFFF7F0F3.toInt(),
            0xFFB9A3AE.toInt(),
            0xFFE38AA6.toInt(),
            0xFF432C42.toInt(),
        )
        "day" -> Palette(
            R.drawable.widget_background_day,
            0xFFF8F7EF.toInt(),
            0xFF12222E.toInt(),
            0xFF54626D.toInt(),
            0xFF1C6B66.toInt(),
            0xFFD9D3C2.toInt(),
        )
        "night" -> Palette(
            R.drawable.widget_background,
            0xFF121E27.toInt(),
            0xFFEDE6D8.toInt(),
            0xFF96A8A5.toInt(),
            0xFF6FBDB3.toInt(),
            0xFF24343D.toInt(),
        )
        else -> forId(DEFAULT_THEME_ID)
    }
}

/**
 * تحديث كل ودجتات التطبيق في نداء واحد.
 *
 * الودجتات بتتعدّد من الـmanifest نفسه (أي receiver عليه
 * `android.appwidget.provider`)، مش من قايمة مكتوبة بالإيد: أي ودجت جديد
 * بيتحدّث مع الثيم من غير كود إضافي.
 */
object TarteelWidgets {

    /** كل مكوّنات الودجت المعلنة في التطبيق (من الـmanifest). */
    fun providerComponents(context: Context): List<ComponentName> {
        val packageInfo = context.packageManager.getPackageInfo(
            context.packageName,
            android.content.pm.PackageManager.GET_RECEIVERS,
        )
        val result = ArrayList<ComponentName>()
        for (receiver in packageInfo.receivers ?: emptyArray()) {
            val component = ComponentName(context.packageName, receiver.name)
            val info = try {
                context.packageManager.getReceiverInfo(
                    component,
                    android.content.pm.PackageManager.GET_META_DATA,
                )
            } catch (error: Exception) {
                continue
            }
            if (info.metaData?.containsKey("android.appwidget.provider") == true) {
                result.add(component)
            }
        }
        return result
    }

    /** يعيد رسم كل نسخ كل ودجت من الثيم المحفوظ حاليًا. */
    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for (component in providerComponents(context)) {
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) continue
            // كل ودجت بيرسم نسخته هو؛ الألوان جوه الاتنين من WidgetTheme.
            val views = viewsFor(context, component.className) ?: continue
            for (id in ids) manager.updateAppWidget(id, views)
        }
    }

    /** نسخة الودجت حسب كلاس المزوّد. ودجت جديد بيتضاف هنا بسطر واحد. */
    private fun viewsFor(context: Context, className: String): android.widget.RemoteViews? =
        when (className) {
            TarteelWidgetProvider::class.java.name ->
                TarteelWidgetProvider.buildViews(context)
            TarteelPrayerWidgetProvider::class.java.name ->
                TarteelPrayerWidgetProvider.buildViews(context)
            else -> {
                // مزوّد مش معروف: بنقوله بصراحة بدل ما نتجاهله في صمت.
                android.util.Log.e(
                    "TarteelWidget",
                    "provider بدون بناء نسخة: " + className,
                )
                null
            }
        }
}
