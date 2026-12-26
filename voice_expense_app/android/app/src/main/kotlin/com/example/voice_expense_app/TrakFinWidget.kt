package com.example.voice_expense_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private fun openRecorder(context: Context): PendingIntent =
    HomeWidgetLaunchIntent.getActivity(
        context, MainActivity::class.java, Uri.parse("trakfin://voice"))

/** 4x1: what was spent today; the mic opens the recorder. */
class TrakFinWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        // The app may not have run since midnight, so its total can be old.
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val current = widgetData.getString("today_date", null) == today
        val spent = widgetData.getString(if (current) "today_spent" else "today_zero", null)
        val detail = if (current) widgetData.getString("today_detail", null) else null

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.trakfin_widget_layout).apply {
                setTextViewText(R.id.widget_amount,
                    spent ?: context.getString(R.string.app_name))
                setTextViewText(R.id.widget_detail,
                    detail ?: context.getString(
                        if (spent == null) R.string.widget_no_data else R.string.widget_empty))
                setOnClickPendingIntent(R.id.widget_container,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
                setOnClickPendingIntent(R.id.widget_mic_button, openRecorder(context))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

/** 1x1: only the mic. */
class TrakFinMicWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val views = RemoteViews(context.packageName, R.layout.trakfin_mic_widget_layout).apply {
            setOnClickPendingIntent(R.id.widget_mic_only, openRecorder(context))
        }
        appWidgetManager.updateAppWidget(appWidgetIds, views)
    }
}
