package app.alongside.mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Survives process death when a Alongside safety check-in deadline expires.
 * Posts a high-priority notification prompting immediate confirmation/SOS.
 */
class CheckInAlarmReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "alongside_checkin_alarm"
        const val NOTIFICATION_ID = 8002
        const val EXTRA_DESTINATION = "destination"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val destination = intent.getStringExtra(EXTRA_DESTINATION) ?: "destination"
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Safety Check-In Alarms",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Alerts if you do not check in before your scheduled arrival time."
            }
            manager.createNotificationChannel(channel)
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(context)
        }

        val notification = builder
            .setContentTitle("Alongside Check-In Overdue")
            .setContentText("No arrival check-in at $destination. Tap to confirm you are safe or send SOS.")
            .setSmallIcon(android.R.drawable.ic_dialog_alert)
            .setAutoCancel(true)
            .build()

        manager.notify(NOTIFICATION_ID, notification)
    }
}
