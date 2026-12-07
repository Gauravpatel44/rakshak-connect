package com.gaurav.rakshak_connect

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log

/**
 * SosWidgetReceiver
 *
 * Instant Native Home-Screen Widget SOS Handler.
 * When the user taps SOS on the home-screen widget, this BroadcastReceiver runs
 * immediately in the native Android process and launches MainActivity with deep
 * link "rakshak://sos" to present the active UI, start siren, and dispatch SOS alerts.
 */
class SosWidgetReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_WIDGET_SOS = "com.gaurav.rakshak_connect.ACTION_WIDGET_SOS"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != ACTION_WIDGET_SOS) return

        Log.i("SosWidgetReceiver", "Instant Widget SOS received in native BroadcastReceiver")

        // Immediately launch MainActivity with rakshak://sos to display active UI
        try {
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse("rakshak://sos")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            context.startActivity(launchIntent)
        } catch (e: Exception) {
            Log.e("SosWidgetReceiver", "Failed to launch MainActivity from widget: ${e.message}")
        }
    }
}
