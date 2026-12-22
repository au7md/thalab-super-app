package com.au7md.thalab_app

import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * كتم إشعارات فعلي لواحة التركيز عبر «عدم الإزعاج» في أندرويد.
 *
 * setInterruptionFilter يحتاج إذن ACCESS_NOTIFICATION_POLICY
 * في الـmanifest + منح المستخدم «الوصول إلى عدم الإزعاج» من
 * إعدادات النظام (isNotificationPolicyAccessGranted). بلا المنح
 * لا نغيّر شيئًا ونُرجع الحالة الحقيقية لـDart ليعرضها بصدق.
 * Dart وحده يقرر متى يفعّل/يُعيد، ويحفظ الفلتر السابق.
 */
object FocusDndChannel {
    private const val CHANNEL = "com.au7md.thalab_app/focus_dnd"

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                val nm = activity.getSystemService(Context.NOTIFICATION_SERVICE)
                    as NotificationManager
                val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                when (call.method) {
                    "status" -> result.success(
                        mapOf(
                            "available" to supported,
                            "granted" to (supported &&
                                nm.isNotificationPolicyAccessGranted),
                            "filter" to if (supported) {
                                nm.currentInterruptionFilter
                            } else {
                                0
                            }
                        )
                    )
                    "openPolicySettings" -> {
                        if (!supported) {
                            result.success(false)
                        } else {
                            try {
                                activity.startActivity(
                                    Intent(
                                        Settings
                                            .ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS
                                    )
                                )
                                result.success(true)
                            } catch (e: Exception) {
                                android.util.Log.w("Thalab", "FocusDndChannel: swallowed failure", e)
                                try {
                                    activity.startActivity(
                                        Intent(Settings.ACTION_SETTINGS)
                                    )
                                    result.success(true)
                                } catch (e2: Exception) {
                                    android.util.Log.w("Thalab", "FocusDndChannel: swallowed failure", e2)
                                    result.success(false)
                                }
                            }
                        }
                    }
                    "setFilter" -> {
                        val wanted = (call.arguments as? Number)?.toInt()
                        if (!supported || wanted == null ||
                            !nm.isNotificationPolicyAccessGranted
                        ) {
                            result.success(null)
                        } else {
                            try {
                                nm.setInterruptionFilter(wanted)
                                // الفلتر الفعلي بعد المحاولة، لا المأمول:
                                // النظام قد يعدّله حسب إعدادات المستخدم.
                                result.success(nm.currentInterruptionFilter)
                            } catch (e: SecurityException) {
                                android.util.Log.w("Thalab", "FocusDndChannel: swallowed failure", e)
                                result.success(null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
