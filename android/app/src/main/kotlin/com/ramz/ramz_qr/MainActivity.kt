package com.ramz.ramz_qr

import android.content.Intent
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        routeRamzLink(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        routeRamzLink(intent)
        super.onNewIntent(intent)
    }

    /**
     * رابط ramz:// عادي (مثل ramz://scan من متصفح أو من تطبيق ثاني) بنحوّله لنفس نوع
     * ضغطة الويدجت، عشان home_widget يوصّله لـ Dart بنفس الطريق.
     * ديب لينك فلاتر نفسه مطفي في AndroidManifest.xml لأن التطبيق ما فيه routes.
     */
    private fun routeRamzLink(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return
        if (intent.data?.scheme.equals("ramz", ignoreCase = true)) {
            intent.action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
        }
    }
}
