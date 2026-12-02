package com.money.moneytrack

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService

/** Supplies the scrollable list rows for the widget. */
class LoanWidgetViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        LoanWidgetViewsFactory(applicationContext)
}

private class LoanWidgetViewsFactory(
    private val context: Context,
) : RemoteViewsService.RemoteViewsFactory {

    private var items: List<LoanWidgetData.LoanItem> = emptyList()

    override fun onCreate() = load()

    override fun onDataSetChanged() = load()

    override fun onDestroy() {
        items = emptyList()
    }

    override fun getCount(): Int = items.size

    override fun getViewAt(position: Int): RemoteViews {
        val item = items[position]
        val row = RemoteViews(context.packageName, R.layout.loan_widget_row)
        val accent = LoanWidgetData.color(
            context,
            if (item.isLent) R.color.widget_lent else R.color.widget_owed,
        )

        row.setInt(R.id.widget_row_accent, "setBackgroundColor", accent)
        row.setTextViewText(
            R.id.widget_row_tag,
            context.getString(
                if (item.isLent) R.string.widget_tag_lent else R.string.widget_tag_owe,
            ),
        )
        row.setInt(R.id.widget_row_tag, "setTextColor", accent)
        row.setTextViewText(R.id.widget_row_title, item.title)
        row.setTextViewText(R.id.widget_row_subtitle, LoanWidgetData.subtitle(context, item))
        if (item.isOverdue) {
            row.setInt(
                R.id.widget_row_subtitle,
                "setTextColor",
                LoanWidgetData.color(context, R.color.widget_overdue),
            )
        }

        // Combined with setPendingIntentTemplate on the ListView, this opens
        // the app when a row is tapped.
        row.setOnClickFillInIntent(R.id.widget_row_root, Intent())
        return row
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long = position.toLong()

    override fun hasStableIds(): Boolean = true

    private fun load() {
        items = LoanWidgetData.readItems(context)
    }
}
