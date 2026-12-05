package com.example.nudge // must match the package line in your MainActivity.kt

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class NudgeWidgetProvider : HomeWidgetProvider() {
    private val rows = intArrayOf(R.id.row0, R.id.row1, R.id.row2, R.id.row3)
    private val dots = intArrayOf(R.id.dot0, R.id.dot1, R.id.dot2, R.id.dot3)
    private val titles = intArrayOf(R.id.title0, R.id.title1, R.id.title2, R.id.title3)
    private val metas = intArrayOf(R.id.meta0, R.id.meta1, R.id.meta2, R.id.meta3)
    // Immediate, High, Medium, Low: mid-tones that read on light and dark.
    private val colors = intArrayOf(
        Color.parseColor("#E5483B"), Color.parseColor("#E07B00"),
        Color.parseColor("#3B72F2"), Color.parseColor("#8A919E"))

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val count = widgetData.getInt("count", 0)
        appWidgetIds.forEach { id ->
            val v = RemoteViews(context.packageName, R.layout.nudge_widget)
            v.setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            v.setTextViewText(R.id.header_count, if (count == 0) "" else "$count open")
            v.setViewVisibility(R.id.empty, if (count == 0) View.VISIBLE else View.GONE)
            v.setViewVisibility(R.id.more, if (count > 4) View.VISIBLE else View.GONE)
            v.setTextViewText(R.id.more, "+${count - 4} more")
            for (i in 0..3) {
                val title = widgetData.getString("title$i", "") ?: ""
                if (title.isEmpty()) {
                    v.setViewVisibility(rows[i], View.GONE)
                } else {
                    v.setViewVisibility(rows[i], View.VISIBLE)
                    v.setTextViewText(titles[i], title)
                    v.setTextViewText(metas[i], widgetData.getString("meta$i", "") ?: "")
                    v.setTextColor(dots[i], colors[widgetData.getInt("prio$i", 2).coerceIn(0, 3)])
                }
            }
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
