package com.ramz.ramz_qr

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import java.io.File

/**
 * ويدجت "رمزي": بيعرض رمز اختاره المستخدم من التطبيق (منيو المحل، الواي فاي…).
 *
 * Dart (lib/native/code_widget.dart) بيرسم الرمز PNG بملفات التطبيق، وبيحفظ مساره
 * وعنوانه بـ home_widget (HomeWidget.saveWidgetData)، وبعدين بيطلب تحديث.
 * الضغطة بتفتح التطبيق على نفس الرمز: ramz://code?homeWidget&id=...
 */
class CodeWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        val path = prefs.getString(KEY_PATH, null)
        val title = prefs.getString(KEY_TITLE, null) ?: ""
        val id = prefs.getString(KEY_ID, null) ?: ""
        val bitmap = path
            ?.let { File(it) }
            ?.takeIf { it.isFile }
            ?.let { file ->
                try {
                    BitmapFactory.decodeFile(file.absolutePath)
                } catch (_: Throwable) {
                    null
                }
            }

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.code_widget)
            if (bitmap != null) {
                views.setImageViewBitmap(R.id.code_widget_image, bitmap)
                views.setViewVisibility(R.id.code_widget_image, View.VISIBLE)
                views.setViewVisibility(R.id.code_widget_empty, View.GONE)
                views.setTextViewText(R.id.code_widget_title, title)
                views.setViewVisibility(
                    R.id.code_widget_title,
                    if (title.isBlank()) View.GONE else View.VISIBLE,
                )
                views.setContentDescription(R.id.code_widget_root, title)
            } else {
                views.setViewVisibility(R.id.code_widget_image, View.GONE)
                views.setViewVisibility(R.id.code_widget_title, View.GONE)
                views.setViewVisibility(R.id.code_widget_empty, View.VISIBLE)
            }
            val uri = if (bitmap != null && id.isNotEmpty()) {
                Uri.parse("ramz://code?homeWidget&id=" + Uri.encode(id))
            } else {
                Uri.parse("ramz://code?homeWidget")
            }
            val open = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, uri)
            views.setOnClickPendingIntent(R.id.code_widget_root, open)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    companion object {
        const val KEY_PATH = "code_widget_path"
        const val KEY_TITLE = "code_widget_title"
        const val KEY_ID = "code_widget_id"
    }
}
