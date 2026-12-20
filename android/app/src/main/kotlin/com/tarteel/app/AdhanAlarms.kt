package com.tarteel.app

import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Process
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

    /**
     * اسم الـappop للمنبّهات الدقيقة. مكتوب كنص لأن ثابت `AppOpsManager`
     * المقابل مش موجود في كل إصدارات الـSDK (`Unresolved reference` في
     * ترجمة CI ١٦ ديسمبر).
     */
    private const val EXACT_ALARM_OP = "android:schedule_exact_alarm"
    private const val REQUEST_BASE = 8100

    /** نفس `AdhanScheduler.idBase` في Dart؛ اختبار بيتأكد إن الاتنين متساويين. */
    private const val ID_BASE = 5100

    /**
     * هل المنبّهات الدقيقة مسموحة فعلًا؟
     *
     * ١٦ ديسمبر ٢٠٢٦: الجهاز كان `appops SCHEDULE_EXACT_ALARM deny` والتطبيق
     * بيقول `allowed=true`. عشان ما نعتمدش على مصدر واحد، بنسأل الاتنين:
     * `AlarmManager.canScheduleExactAlarms()` **و** الـappop نفسه، والرفض من
     * أي واحد معناه مرفوض. والقيمتين بيتكتبوا في الـlogcat كل مرة، فأي قياس
     * على الجهاز يقول مين اللي قال إيه.
     */
    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val byManager = context.getSystemService(AlarmManager::class.java)
            .canScheduleExactAlarms()
        val mode = appOpMode(context)
        Log.d(
            TAG,
            "exact check byManager=" + byManager + " appop=" + mode +
                " sdk=" + Build.VERSION.SDK_INT,
        )
        return byManager && mode == AppOpsManager.MODE_ALLOWED
    }

    private fun appOpMode(context: Context): Int {
        val appOps = context.getSystemService(AppOpsManager::class.java) ?: return -1
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    EXACT_ALARM_OP,
                    Process.myUid(),
                    context.packageName,
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    EXACT_ALARM_OP,
                    Process.myUid(),
                    context.packageName,
                )
            }
        } catch (error: Exception) {
            Log.w(TAG, "appop check failed", error)
            AppOpsManager.MODE_ALLOWED
        }
    }

    /** يرجّع true لو المنبّه اتجدول فعلًا (دقيق). false = الإذن مرفوض. */
    fun schedule(
        context: Context,
        id: Int,
        atMillis: Long,
        resource: String,
        prayer: String = "",
        recording: String = "",
    ): Boolean {
        val manager = context.getSystemService(AlarmManager::class.java)
        val pending = pendingIntent(context, id, resource, prayer, recording)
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

    /**
     * منبّه **غير دقيق** — البديل لما إذن المنبّهات الدقيقة مرفوض.
     *
     * قرار ٢٠ ديسمبر ٢٠٢٦: الأذان يفضل شغال بمؤقت غير دقيق (ممكن يتأخر
     * دقايق) بدل ما يقف خالص، والتطبيق يقول للمستخدم في سطر واحد في
     * الإعدادات. `setAndAllowWhileIdle` بتصحّي الجهاز حتى في وضع النوم،
     * لكن النظام بيجمعها مع منبّهات تانية فالتوقيت مش مضمون بالثانية.
     */
    fun scheduleInexact(
        context: Context,
        id: Int,
        atMillis: Long,
        resource: String,
        prayer: String = "",
        recording: String = "",
    ): Boolean {
        val manager = context.getSystemService(AlarmManager::class.java)
        val pending = pendingIntent(context, id, resource, prayer, recording)
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
            } else {
                manager.set(AlarmManager.RTC_WAKEUP, atMillis, pending)
            }
            Log.d(TAG, "adhan alarm INEXACT id=" + id + " at=" + atMillis)
            true
        } catch (error: Exception) {
            Log.w(TAG, "inexact schedule failed id=" + id, error)
            false
        }
    }

    /**
     * يلغي **كل** منبّهات الأذان الممكنة (٣١ يوم × ٥ صلوات).
     *
     * ١٦ ديسمبر ٢٠٢٦: لما الإذن يترفض، الإلغاء بالمعرّفات اللي في الحلقة مش
     * كفاية — منبّهات اتسجّلت في تشغيل سابق بمعرّفات مش في الحلقة الحالية
     * بتفضل مسجّلة. المسح الكامل بيضمن إن مفيش منبّه أذان بيفضل على الجهاز
     * من غير إذن.
     */
    fun cancelAll(context: Context) {
        var cancelled = 0
        for (day in 1..31) {
            for (index in 0..4) {
                cancel(context, ID_BASE + day * 10 + index)
                cancelled++
            }
        }
        Log.d(TAG, "adhan alarms cancelled=$cancelled")
    }

    fun cancel(context: Context, id: Int) {
        val manager = context.getSystemService(AlarmManager::class.java)
        manager.cancel(pendingIntent(context, id, null))
    }

    private fun pendingIntent(
        context: Context,
        id: Int,
        resource: String?,
        prayer: String? = null,
        recording: String? = null,
    ): PendingIntent {
        val intent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            action = AdhanAlarmReceiver.ACTION_FIRE
            if (resource != null) putExtra(AdhanAlarmReceiver.EXTRA_RESOURCE, resource)
            // اسم الصلاة بيمشي مع المنبّه لحد الإشعار.
            if (!prayer.isNullOrEmpty()) putExtra(AdhanAlarmReceiver.EXTRA_PRAYER, prayer)
            if (!recording.isNullOrEmpty()) {
                putExtra(AdhanAlarmReceiver.EXTRA_RECORDING, recording)
            }
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST_BASE + id,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
