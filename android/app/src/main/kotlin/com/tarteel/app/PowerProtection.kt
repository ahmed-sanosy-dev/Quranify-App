package com.tarteel.app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log

/**
 * حماية الأذان من قتل التطبيقات في الخلفية.
 *
 * أندرويد الصيني (شاومي · أوبو · فيفو · هواوي · ون بلس · سامسونج) عنده مدير
 * طاقة بيقتل التطبيقات وبيقطع المنبّهات، فالمستخدم ما بيسمعش الأذان مهما كان
 * الكود صح. مفيش API موحّد للاستثناء، فالطريق: استثناء تحسين البطارية (رسمي)
 * + فتح شاشة «التشغيل التلقائي» بتاعة الشركة لو موجودة، وإلا إعدادات التطبيق.
 */
object PowerProtection {

    private const val TAG = "TarteelAdhan"

    fun isIgnoringBatteryOptimizations(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val manager = context.getSystemService(PowerManager::class.java)
        return manager.isIgnoringBatteryOptimizations(context.packageName)
    }

    /**
     * يطلب استثناء البطارية. بيرجّع true لو الشاشة اتفتحت.
     *
     * المسار الرسمي محتاج `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`، ولو الشركة
     * قافلته بننزل لشاشة قائمة الاستثناءات، ولو دي كمان مش موجودة بنفتح
     * إعدادات التطبيق. مفيش Intent بيتبعت من غير fallback.
     */
    fun requestIgnoreBatteryOptimizations(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val direct = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            .setData(Uri.parse("package:" + context.packageName))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (tryStart(context, direct)) return true
        val list = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (tryStart(context, list)) return true
        return openAppSettings(context)
    }

    /** اسم الشركة اللي بيتعرض للمستخدم في السطر. */
    fun manufacturer(): String = Build.MANUFACTURER ?: ""

    /**
     * شاشة «التشغيل التلقائي» بتاعة الشركة.
     *
     * كل شركة عندها Activity مختلفة، وبنحاول أكتر من مسار معروف. لو مفيش ولا
     * واحد موجود بنفتح إعدادات التطبيق — عشان ما نفتحش شاشة مش موجودة.
     */
    fun openAutostart(context: Context): Boolean {
        for (intent in autostartIntents()) {
            if (tryStart(context, intent)) return true
        }
        Log.d(TAG, "no autostart screen for ${manufacturer()}, opening app settings")
        return openAppSettings(context)
    }

    private fun autostartIntents(): List<Intent> {
        fun i(pkg: String, cls: String) =
            Intent().setComponent(android.content.ComponentName(pkg, cls))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return listOf(
            // شاومي / ريدمي / بوكو
            i("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            // أوبو / ريلمي
            i("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            i("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
            i("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
            // فيفو / آيكو
            i("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            i("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            // هواوي / هونر
            i("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            i("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
            // سامسونج
            i("com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"),
            // ون بلس / أوبو الجديدة
            i("com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"),
            i("com.oplus.safecenter", "com.oplus.safecenter.startupapp.StartupAppListActivity"),
        )
    }

    private fun tryStart(context: Context, intent: Intent): Boolean = try {
        context.startActivity(intent)
        true
    } catch (error: Exception) {
        Log.d(TAG, "intent not available: ${intent.component?.flattenToShortString()}")
        false
    }

    private fun openAppSettings(context: Context): Boolean = try {
        context.startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.parse("package:" + context.packageName))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        true
    } catch (error: Exception) {
        Log.e(TAG, "app settings not available", error)
        false
    }
}
