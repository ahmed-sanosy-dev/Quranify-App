package com.tarteel.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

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
        Log.d(TAG, "adhan alarm fired resource=$resource")
        try {
            AdhanPlaybackService.start(context, resource)
        } catch (error: Exception) {
            // فشل بدء الخدمة (نظام قتلها أو قيد خلفية): إشعار القناة المجدول
            // بيفضل هو اللي بيصحّي المستخدم، فالأذان ما بيضيعش.
            Log.e(TAG, "adhan service start failed", error)
        }
    }

    companion object {
        private const val TAG = "TarteelAdhan"
        const val EXTRA_RESOURCE = "resource"
        const val ACTION_FIRE = "com.tarteel.app.adhan.FIRE"
    }
}
