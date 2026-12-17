package com.ramz.ramz_qr

import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * مربّع "امسح QR" بالإعدادات السريعة: بيفتح رَمز على المسح مباشرة.
 *
 * بيفتح MainActivity بالرابط ramz://scan، وMainActivity بتحوّله لـ home_widget
 * (نفس طريق ويدجت الشاشة الرئيسية)، فـ Dart بيفتح تبويب المسح.
 */
class ScanTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        val tile = qsTile ?: return
        tile.state = Tile.STATE_INACTIVE
        tile.label = getString(R.string.scan_tile_label)
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        // إذا الجهاز مقفول، النظام بيطلب فتحه أول وبعدين بيفتح التطبيق.
        if (isLocked) {
            unlockAndRun { openScan() }
        } else {
            openScan()
        }
    }

    @Suppress("DEPRECATION")
    private fun openScan() {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(SCAN_URI), this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            // أندرويد ١٤+: النسخة اللي بتاخذ Intent بترمي استثناء، لازم PendingIntent.
            val pending = PendingIntent.getActivity(
                this,
                0,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            startActivityAndCollapse(pending)
        } else {
            startActivityAndCollapse(intent)
        }
    }

    companion object {
        /** نفس رابط المسح اللي بتفهمه LaunchActions.isScanLink. */
        const val SCAN_URI = "ramz://scan"
    }
}
