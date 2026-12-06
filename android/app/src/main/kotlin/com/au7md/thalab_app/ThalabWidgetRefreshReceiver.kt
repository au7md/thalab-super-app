package com.au7md.thalab_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** يصحّى عند وقت الصلاة القادمة، وبعد إعادة التشغيل، وعند تغيير الوقت/المنطقة. */
class ThalabWidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        ThalabWidgetUpdater.updateAll(context)
    }
}
