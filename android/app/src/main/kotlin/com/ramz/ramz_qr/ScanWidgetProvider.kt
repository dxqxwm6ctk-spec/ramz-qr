package com.ramz.ramz_qr

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent

/**
 * ويدجت "امسح": الضغط عليه بيفتح التطبيق على تبويب المسح.
 *
 * ويدجت ثابت، ما بيقرأ بيانات من التطبيق. الضغطة بتفتح MainActivity بـ
 * HomeWidgetLaunchIntent، فحزمة home_widget بتوصّل الرابط لـ Dart
 * (HomeWidget.widgetClicked و HomeWidget.initiallyLaunchedFromHomeWidget).
 */
class ScanWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.scan_widget)
            val openScan = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java,
                Uri.parse(SCAN_URI),
            )
            views.setOnClickPendingIntent(R.id.scan_widget_root, openScan)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    companion object {
        /** نفس الرابط اللي بيستعمله ويدجت iOS. */
        const val SCAN_URI = "ramz://scan?homeWidget"
    }
}
