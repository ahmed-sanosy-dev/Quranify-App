package com.tarteel.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.util.Log
import android.widget.RemoteViews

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

        fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.tarteel_widget)
            // عيب ٥ (١٠ ديسمبر ٢٠٢٦): الودجت كان بيطلب من المستخدم يفتح التطبيق.
            // دلوقتي بيعرض آخر آية محفوظة، ولو مفيش، آية مضمّنة في الودجت نفسه.
            val savedTitle = prefs.getString(KEY_TITLE, null)
            val savedBody = prefs.getString(KEY_BODY, null)
            val savedFooter = prefs.getString(KEY_FOOTER, null)
            Log.d(
                TAG,
                "buildViews saved=" + (savedBody != null) + " len=" + (savedBody?.length ?: 0),
            )
            views.setTextViewText(
                R.id.widget_title,
                savedTitle?.takeIf { it.isNotBlank() }
                    ?: context.getString(R.string.widget_default_title),
            )
            views.setTextViewText(
                R.id.widget_body,
                savedBody?.takeIf { it.isNotBlank() }
                    ?: context.getString(R.string.widget_default_body),
            )
            views.setTextViewText(
                R.id.widget_footer,
                savedFooter?.takeIf { it.isNotBlank() }
                    ?: context.getString(R.string.widget_default_footer),
            )
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (launch != null) {
                val pending = PendingIntent.getActivity(
                    context,
                    0,
                    launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                views.setOnClickPendingIntent(R.id.widget_root, pending)
            }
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
