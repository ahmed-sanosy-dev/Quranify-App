package com.tarteel.app

import android.content.BroadcastReceiver
import android.content.Context
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * مستقبِل منبّه الأذان: `AlarmManager` بيصحّيه في وقت الصلاة، وهو بيبدأ خدمة
 * التشغيل.
 *
 * بدء خدمة أمامية من `BroadcastReceiver` مبني على منبّه دقيق مسموح على أندرويد
 * ١٢+ — التوثيق بيحط «Your app invokes an exact alarm to complete an action
 * that the user requests» في حالات الاستثناء.
 * developer.android.com/develop/background-work/services/fgs/restrictions-bg-start
 */
class AdhanAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val resource = intent.getStringExtra(EXTRA_RESOURCE) ?: return
        val prayer = intent.getStringExtra(EXTRA_PRAYER) ?: ""
        val recording = intent.getStringExtra(EXTRA_RECORDING) ?: ""
        Log.d(TAG, "adhan alarm fired resource=$resource prayer=$prayer")
        try {
            AdhanPlaybackService.start(context, resource, prayer, recording)
        } catch (error: Throwable) {
            // فشل بدء الخدمة (قيد بدء الخدمات من الخلفية على أندرويد ١٢+، أو
            // النظام قتلها). القناة بقت صامتة (الصوت ملك الخدمة)، فالسكوت هنا
            // معناه أذان ضايع — بنعرض إشعار فيه زرار «تشغيل الأذان» بدل ما
            // نبلع الخطأ. الضغط على الزرار بدء من المستخدم، فمسموح.
            Log.e(TAG, "adhan service start failed", error)
            AdhanFallbackNotification.show(context, resource)
        }
    }

    companion object {
        private const val TAG = "TarteelAdhan"
        const val EXTRA_RESOURCE = "resource"
        const val EXTRA_PRAYER = "prayer"
        const val EXTRA_RECORDING = "recording"
        const val ACTION_FIRE = "com.tarteel.app.adhan.FIRE"
    }
}

/**
 * إشعار احتياطي لما خدمة الأذان ما تقدرش تبدأ من الخلفية.
 *
 * مش بديل عن الخدمة: ده مسار واحد كامل للمستخدم — يشوف إن وقت الأذان جاء،
 * ويشغّله بضغطة (بدء الخدمة من ضغطة مستخدم مسموح دايمًا)، أو يفتح التطبيق.
 */
object AdhanFallbackNotification {

    private const val CHANNEL_ID = "adhan_fallback"
    private const val NOTIFICATION_ID = 7302

    fun show(context: Context, resource: String) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "أذان محتاج تشغيل",
                        NotificationManager.IMPORTANCE_HIGH,
                    ).apply {
                        description = "لما النظام يمنع تشغيل الأذان في الخلفية"
                        setSound(null, null)
                    },
                )
            }
        }
        val startIntent = Intent(context, AdhanPlaybackService::class.java)
            .setAction(AdhanPlaybackService.ACTION_START)
            .putExtra(AdhanPlaybackService.EXTRA_RESOURCE, resource)
        val startPending = PendingIntent.getForegroundService(
            context,
            10,
            startIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val open = PendingIntent.getActivity(
            context,
            11,
            Intent(context, MainActivity::class.java)
                .putExtra(MainActivity.KEY_ADHAN, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setContentTitle("حان وقت الأذان")
            .setContentText("اضغط لتشغيل الأذان")
            .setSmallIcon(R.drawable.ic_launcher_monochrome)
            .setContentIntent(open)
            .setOngoing(true)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .addAction(0, "تشغيل الأذان", startPending)
            .addAction(0, "فتح", open)
            .build()
        manager.notify(NOTIFICATION_ID, notification)
    }
}
