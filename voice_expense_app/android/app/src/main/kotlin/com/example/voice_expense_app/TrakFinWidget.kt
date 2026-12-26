package com.example.voice_expense_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Shows the latest entry; the mic opens the recorder. */
class TrakFinWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val openApp = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
        val record = HomeWidgetLaunchIntent.getActivity(
            context, MainActivity::class.java, Uri.parse("trakfin://voice"))

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.trakfin_widget_layout).apply {
                setTextViewText(R.id.widget_expense_title,
                    widgetData.getString("last_expense_title", null)
                        ?: context.getString(R.string.widget_empty))
                setTextViewText(R.id.widget_expense_amount,
                    widgetData.getString("last_expense_amount", ""))
                setOnClickPendingIntent(R.id.widget_container, openApp)
                setOnClickPendingIntent(R.id.widget_mic_button, record)
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
