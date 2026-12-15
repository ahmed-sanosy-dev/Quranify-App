package com.tarteel.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * جدولة منبّهات الأذان في `AlarmManager`.
 *
 * المنبّه الدقيق بيحتاج `SCHEDULE_EXACT_ALARM` (معلنة في المانيفست). لو الإذن
 * مرفوض **مش بننزّل لمنبّه غير دقيق**: أذان في وقت غلط والمستخدم فاكره في وقته
 * أوعى من مفيش أذان. الشاشة بتقول له يسمح بالإذن، والدالة بترجّع false عشان
 * التطبيق يعرف إن مفيش جدولة.
 *
 * **مش بنستخدم `USE_EXACT_ALARM`**: جوجل بتحصرها على تطبيقات المنبّه والساعة
 * والمراجعة بترفض غيرهم.
 */
object AdhanAlarms {

    private const val TAG = "TarteelAdhan"
    private const val REQUEST_BASE = 8100

    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()
    }

    /** يرجّع true لو المنبّه اتجدول فعلًا (دقيق). false = الإذن مرفوض. */
    fun schedule(context: Context, id: Int, atMillis: Long, resource: String): Boolean {
        val manager = context.getSystemService(AlarmManager::class.java)
        val pending = pendingIntent(context, id, resource)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            if (!canScheduleExact(context)) {
                Log.w(TAG, "adhan alarm NOT scheduled id=$id at=$atMillis (no exact permission)")
                return false
            }
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
            Log.d(TAG, "adhan alarm exact id=$id at=$atMillis")
            return true
        }
        manager.setExact(AlarmManager.RTC_WAKEUP, atMillis, pending)
        return true
    }

    fun cancel(context: Context, id: Int) {
        val manager = context.getSystemService(AlarmManager::class.java)
        manager.cancel(pendingIntent(context, id, null))
    }

    private fun pendingIntent(context: Context, id: Int, resource: String?): PendingIntent {
        val intent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            action = AdhanAlarmReceiver.ACTION_FIRE
            if (resource != null) putExtra(AdhanAlarmReceiver.EXTRA_RESOURCE, resource)
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST_BASE + id,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
