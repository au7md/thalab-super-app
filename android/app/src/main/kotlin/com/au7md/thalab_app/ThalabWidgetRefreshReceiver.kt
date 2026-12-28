package com.au7md.thalab_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** يصحّى عند وقت الصلاة القادمة، وبعد إعادة التشغيل، وعند تغيير الوقت/المنطقة. */
class ThalabWidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // تغيير المنطقة: إعادة تفسير مواضع الصلاة المحفوظة في
        // المنطقة الجديدة قبل الرسم، فلا تعرض الويدجت مواقيت
        // بلد سابق حتى يُفتح التطبيق (ADH-02).
        ThalabWidgetStore.reinterpretSlotsForTimezone(context)
        // GEN-05: نبضة المنبّه وحدها تمر بالبصمة فلا يُبنى إلا
        // المتغير ظاهرًا؛ الإقلاع وتحديث الحزمة وتغير الوقت/
        // المنطقة/التاريخ إعادة بناء قسرية كما كانت.
        val pulse = intent.action == ThalabWidgetUpdater.ACTION_REFRESH
        ThalabWidgetUpdater.updateAll(context, force = !pulse)
    }
}
