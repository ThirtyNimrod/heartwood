package app.heartwood.heartwood

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class HeartwoodWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        updateHeartwoodWidgets(
            context = context,
            appWidgetManager = appWidgetManager,
            appWidgetIds = appWidgetIds,
            widgetData = widgetData,
            layoutId = R.layout.heartwood_widget_small,
        )
    }
}

internal fun updateHeartwoodWidgets(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
    widgetData: SharedPreferences,
    layoutId: Int,
) {
    val loggedToday = widgetData.getBoolean("logged_today", false)
    val label = widgetData.getString(
        "status_label",
        if (loggedToday) "Today is logged" else "Tap if smoke-free",
    ) ?: "Tap if smoke-free"

    for (widgetId in appWidgetIds) {
        val views = RemoteViews(context.packageName, layoutId).apply {
            setTextViewText(R.id.widget_status_label, label)
            val tapIntent = if (loggedToday) {
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
            } else {
                HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("heartwood://log_clean"),
                )
            }
            setOnClickPendingIntent(R.id.widget_root, tapIntent)
        }
        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
