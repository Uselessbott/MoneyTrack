package com.money.moneytrack

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews

/** Home-screen widget that lists loans/lends by nearest due date (scrollable). */
class LoanWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            updateOne(context, manager, id)
            manager.notifyAppWidgetViewDataChanged(id, R.id.widget_list)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            ACTION_REFRESH,
            -> refreshAll(context)
        }
    }

    companion object {
        const val ACTION_REFRESH = "com.money.moneytrack.LOAN_WIDGET_REFRESH"

        /** Called from Flutter (via MethodChannel) after any data change. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, LoanWidgetProvider::class.java),
            )
            for (id in ids) {
                updateOne(context, manager, id)
                manager.notifyAppWidgetViewDataChanged(id, R.id.widget_list)
            }
        }

        private fun updateOne(context: Context, manager: AppWidgetManager, id: Int) {
            val view = RemoteViews(context.packageName, R.layout.loan_widget)
            val hasItems = LoanWidgetData.readItems(context).isNotEmpty()

            view.setViewVisibility(
                R.id.widget_empty,
                if (hasItems) View.GONE else View.VISIBLE,
            )

            // Tapping the widget opens the app.
            val launchIntent = context.packageManager
                .getLaunchIntentForPackage(context.packageName)
                ?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                ?: Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)

            val openAppFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    PendingIntent.FLAG_MUTABLE
                } else {
                    0
                })
            val openAppTemplate = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                openAppFlags,
            )
            view.setPendingIntentTemplate(R.id.widget_list, openAppTemplate)

            // Tapping the refresh icon recomputes from the database.
            val refreshIntent = Intent(context, LoanWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            val refreshPendingIntent = PendingIntent.getBroadcast(
                context,
                1,
                refreshIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            view.setOnClickPendingIntent(R.id.widget_refresh, refreshPendingIntent)

            // The list is filled by RemoteViewsService, so it can scroll.
            view.setRemoteAdapter(
                R.id.widget_list,
                Intent(context, LoanWidgetViewsService::class.java),
            )

            manager.updateAppWidget(id, view)
        }
    }
}
