package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews

/** ودجة آية اليوم: نص الآية بخط قرآني + المرجع. */
class ThalabVerseWidgetReceiver : ThalabWidgetBase() {

    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_verse)
        views.setOnClickPendingIntent(R.id.w_root, ThalabWidgetUpdater.openApp(context))
        views.setInt(R.id.w_bg, "setBackgroundResource", R.drawable.widget_bg_verse)

        val verse = ThalabWidgetStore.verse(context)
        if (verse == null) {
            views.setTextViewText(R.id.w_verse, ThalabLocale.pick(context, "افتح التطبيق لتحميل آية اليوم", "Open the app to load today's verse"))
            views.setTextViewText(R.id.w_verse_ref, "")
            views.setViewVisibility(R.id.w_verse_ref, View.GONE)
        } else {
            views.setTextViewText(R.id.w_verse, "﴿${verse.text}﴾")
            views.setTextViewText(R.id.w_verse_ref, verse.reference)
            views.setViewVisibility(
                R.id.w_verse_ref,
                if (verse.reference.isEmpty()) View.GONE else View.VISIBLE
            )
        }
        return views
    }
}
