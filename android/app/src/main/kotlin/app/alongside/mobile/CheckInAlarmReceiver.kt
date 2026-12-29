package app.alongside.mobile

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Survives process death & device reboot when an Alongside safety check-in
 * deadline expires. Posts a high-priority notification that opens the app.
 */
class CheckInAlarmReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "alongside_checkin_alarm"
        const val NOTIFICATION_ID = 8002
        const val EXTRA_DESTINATION = "destination"
        const val PREFS_NAME = "alongside_checkin_alarm_prefs"
        const val KEY_TRIGGER_MS = "trigger_at_ms"
        const val KEY_DESTINATION = "destination"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val triggerAt = prefs.getLong(KEY_TRIGGER_MS, 0L)
            val dest = prefs.getString(KEY_DESTINATION, "destination") ?: "destination"
            if (triggerAt <= 0L) return
            if (triggerAt > System.currentTimeMillis()) {
                val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val alarmIntent = Intent(context, CheckInAlarmReceiver::class.java).apply {
                    putExtra(EXTRA_DESTINATION, dest)
                }
                val pi = PendingIntent.getBroadcast(
                    context,
                    NOTIFICATION_ID,
                    alarmIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } else {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
                return
            }
            postOverdueNotification(context, dest)
            prefs.edit().clear().apply()
            return
        }

        val destination = intent.getStringExtra(EXTRA_DESTINATION) ?: "destination"
        postOverdueNotification(context, destination)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit().clear().apply()
    }

    private fun postOverdueNotification(context: Context, destination: String) {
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

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("alongside_checkin_overdue", true)
            putExtra(EXTRA_DESTINATION, destination)
        }
        val contentPi = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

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
            .setContentIntent(contentPi)
            .setAutoCancel(true)
            .build()

        manager.notify(NOTIFICATION_ID, notification)
    }
}
