package com.ridelink.ridelink

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

class RideForegroundService : Service() {
    companion object {
        const val CHANNEL_ID = "ridelink_active_ride"
        const val NOTIFICATION_ID = 7001
        const val ACTION_START = "com.ridelink.ridelink.START_RIDE"
        const val ACTION_STOP = "com.ridelink.ridelink.STOP_RIDE"
        const val EXTRA_RIDE_NAME = "rideName"
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        val rideName = intent?.getStringExtra(EXTRA_RIDE_NAME) ?: "Active Group Ride"
        createChannel()
        val notification = buildNotification(rideName)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION or
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        return START_STICKY
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Active Ride Tracking & Intercom",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps group GPS, crash detection, and intercom active while riding."
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(rideName: String): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("RideLink · $rideName")
            .setContentText("Group GPS, crash detection & intercom active")
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setOngoing(true)
            .build()
    }
}
