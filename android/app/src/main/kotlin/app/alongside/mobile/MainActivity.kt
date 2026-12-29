package app.alongside.mobile

import android.app.AlarmManager
import android.app.PendingIntent
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaRecorder
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.view.KeyEvent
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.OpenableColumns
import android.provider.Settings
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "app.alongside.mobile/audio"
    private val cockpitAudioChannel = "com.ridercomms/audio_router"
    private var savedMusicVolume: Int? = null
    private var isMusicDucked = false
    private var mixFocusRequest: AudioFocusRequest? = null
    private var silentRecorder: MediaRecorder? = null
    private var silentAudioPath: String? = null
    private var pendingDocResult: MethodChannel.Result? = null
    private val pickDocRequestCode = 9001

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val handler = MethodChannel.MethodCallHandler { call, result ->
            when (call.method) {
                "getConnectedHeadsets" -> result.success(getConnectedAudioDevices())
                "routeToBluetooth" -> {
                    val enable = call.argument<Boolean>("enable") ?: true
                    result.success(setBluetoothAudioRouting(enable))
                }
                "setSpeakerphoneOn" -> {
                    val enable = call.argument<Boolean>("enable") ?: true
                    result.success(setSpeakerphoneRouting(enable))
                }
                "getNetworkStatus" -> result.success(getNetworkStatus())
                "sendEmergencySms" -> {
                    val recipients = call.argument<List<String>>("recipients") ?: emptyList()
                    val message = call.argument<String>("message") ?: ""
                    result.success(sendEmergencySms(recipients, message))
                }
                "startForegroundRideService" -> {
                    val rideName = call.argument<String>("rideName") ?: "Group Ride"
                    result.success(startForegroundRideService(rideName))
                }
                "stopForegroundRideService" -> {
                    result.success(stopForegroundRideService())
                }
                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBatteryOptimizations())
                }
                "requestBatteryOptimizationExemption" -> {
                    result.success(requestBatteryOptimizationExemption())
                }
                "openBluetoothSettings" -> {
                    result.success(openBluetoothSettings())
                }
                "setAudioMultitasking" -> {
                    val enable = call.argument<Boolean>("enable") ?: false
                    result.success(setAudioMultitasking(enable))
                }
                "setMusicDucking" -> {
                    val duck = call.argument<Boolean>("duck") ?: false
                    val duckPercent = call.argument<Int>("duckPercent") ?: 25
                    result.success(setMusicDucking(duck, duckPercent))
                }
                "getMediaPlaybackState" -> {
                    result.success(getMediaPlaybackState())
                }
                "sendMediaKey" -> {
                    val action = call.argument<String>("action") ?: "play_pause"
                    result.success(sendMediaKey(action))
                }
                "secureWrite" -> {
                    val key = call.argument<String>("key") ?: ""
                    val value = call.argument<String>("value") ?: ""
                    result.success(secureWrite(key, value))
                }
                "secureRead" -> {
                    val key = call.argument<String>("key") ?: ""
                    result.success(secureRead(key))
                }
                "secureDelete" -> {
                    val key = call.argument<String>("key") ?: ""
                    result.success(secureDelete(key))
                }
                "startSilentAudioRecording" -> {
                    val maxSeconds = call.argument<Int>("maxSeconds") ?: 30
                    result.success(startSilentAudioRecording(maxSeconds))
                }
                "stopSilentAudioRecording" -> {
                    result.success(stopSilentAudioRecording())
                }
                "listSilentAudioRecordings" -> {
                    result.success(listSilentAudioRecordings())
                }
                "deleteSilentAudioRecording" -> {
                    val path = call.argument<String>("path") ?: ""
                    result.success(deleteSilentAudioRecording(path))
                }
                "getBatteryLevel" -> {
                    result.success(getBatteryLevel())
                }
                "scheduleCheckInAlarm" -> {
                    val triggerAt = call.argument<Long>("triggerAtMillis") ?: 0L
                    val dest = call.argument<String>("destination") ?: "destination"
                    result.success(scheduleCheckInAlarm(triggerAt, dest))
                }
                "cancelCheckInAlarm" -> {
                    result.success(cancelCheckInAlarm())
                }
                "pickDocumentBytes" -> {
                    if (pendingDocResult != null) {
                        result.error("DOC_BUSY", "A document picker request is already active.", null)
                        return@MethodCallHandler
                    }
                    pendingDocResult = result
                    openSystemDocumentPicker()
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler(handler)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, cockpitAudioChannel)
            .setMethodCallHandler(handler)
    }

    private fun getConnectedAudioDevices(): List<Map<String, Any>> {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val devices = mutableListOf<Map<String, Any>>()

        val outputs = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        for (device in outputs) {
            if (device.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                device.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                device.type == AudioDeviceInfo.TYPE_BLE_HEADSET
            ) {
                devices.add(
                    mapOf(
                        "id" to device.id.toString(),
                        "name" to (device.productName?.toString() ?: "Bluetooth Intercom"),
                        "type" to when (device.type) {
                            AudioDeviceInfo.TYPE_BLE_HEADSET -> "BLE Headset"
                            AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "HFP Intercom"
                            else -> "A2DP Audio"
                        },
                        "isSco" to (device.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                            device.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
                    )
                )
            }
        }

        // Return only actively connected Bluetooth audio devices (not full OS paired history).
        return devices.distinctBy { it["name"] }
    }

    @Suppress("DEPRECATION")
    private fun setSpeakerphoneRouting(enable: Boolean): Boolean {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return try {
            audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
            if (enable) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    audioManager.clearCommunicationDevice()
                } else {
                    audioManager.stopBluetoothSco()
                    audioManager.isBluetoothScoOn = false
                }
                audioManager.isSpeakerphoneOn = true
            } else {
                audioManager.isSpeakerphoneOn = false
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun setBluetoothAudioRouting(enable: Boolean): Boolean {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return try {
            if (enable) {
                audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val commDevices = audioManager.availableCommunicationDevices
                    val btDevice = commDevices.firstOrNull {
                        it.type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                            it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO
                    }
                    if (btDevice != null) {
                        audioManager.setCommunicationDevice(btDevice)
                    } else {
                        audioManager.startBluetoothSco()
                        audioManager.isBluetoothScoOn = true
                    }
                } else {
                    audioManager.startBluetoothSco()
                    audioManager.isBluetoothScoOn = true
                }
            } else {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    audioManager.clearCommunicationDevice()
                } else {
                    audioManager.stopBluetoothSco()
                    audioManager.isBluetoothScoOn = false
                }
                audioManager.mode = AudioManager.MODE_NORMAL
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun getNetworkStatus(): Map<String, Any> {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val network = cm.activeNetwork
        val caps = if (network != null) cm.getNetworkCapabilities(network) else null
        val connected = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
        val metered = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) != true
        val downstreamKbps = caps?.linkDownstreamBandwidthKbps ?: 0
        return mapOf(
            "connected" to connected,
            "metered" to metered,
            "downstreamKbps" to downstreamKbps
        )
    }

    @Suppress("DEPRECATION")
    private fun sendEmergencySms(recipients: List<String>, message: String): Boolean {
        if (recipients.isEmpty() || message.isBlank()) return false
        return try {
            val smsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                getSystemService(SmsManager::class.java)
            } else {
                SmsManager.getDefault()
            }
            val parts = smsManager.divideMessage(message)
            for (phone in recipients) {
                val clean = phone.trim()
                if (clean.isEmpty()) continue
                if (parts.size > 1) {
                    smsManager.sendMultipartTextMessage(clean, null, parts, null, null)
                } else {
                    smsManager.sendTextMessage(clean, null, message, null, null)
                }
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun startForegroundRideService(rideName: String): Boolean {
        return try {
            val intent = Intent(this, RideForegroundService::class.java).apply {
                action = RideForegroundService.ACTION_START
                putExtra(RideForegroundService.EXTRA_RIDE_NAME, rideName)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun stopForegroundRideService(): Boolean {
        return try {
            val intent = Intent(this, RideForegroundService::class.java).apply {
                action = RideForegroundService.ACTION_STOP
            }
            startService(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestBatteryOptimizationExemption(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openBluetoothSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun setAudioMultitasking(enable: Boolean): Boolean {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return try {
            if (enable) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                        .setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                .build()
                        )
                        .setOnAudioFocusChangeListener { }
                        .build()
                    mixFocusRequest = req
                    audioManager.requestAudioFocus(req)
                } else {
                    audioManager.requestAudioFocus(
                        null,
                        AudioManager.STREAM_VOICE_CALL,
                        AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
                    )
                }
            } else {
                setMusicDucking(false, 25)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    mixFocusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
                    mixFocusRequest = null
                } else {
                    audioManager.abandonAudioFocus(null)
                }
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun setMusicDucking(duck: Boolean, duckPercent: Int): Boolean {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return try {
            val clampedPercent = duckPercent.coerceIn(10, 80)
            if (duck && !isMusicDucked) {
                val current = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                savedMusicVolume = current
                val ducked = ((current * clampedPercent) / 100.0).toInt().coerceAtLeast(
                    if (current > 0) 1 else 0
                )
                audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, ducked, 0)
                isMusicDucked = true
            } else if (!duck && isMusicDucked) {
                savedMusicVolume?.let { prev ->
                    audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, prev, 0)
                }
                savedMusicVolume = null
                isMusicDucked = false
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun getMediaPlaybackState(): Map<String, Any> {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return mapOf(
            "isMusicActive" to audioManager.isMusicActive,
            "currentVolume" to audioManager.getStreamVolume(AudioManager.STREAM_MUSIC),
            "maxVolume" to audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC),
            "isDucked" to isMusicDucked
        )
    }

    private fun sendMediaKey(action: String): Boolean {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val keyCode = when (action) {
            "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
            "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
        }
        return try {
            audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
            audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, keyCode))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun getOrCreateAesKey(): SecretKey {
        val alias = "alongside_secure_kv_key_v1"
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = ks.getKey(alias, null) as? SecretKey
        if (existing != null) return existing
        val keyGen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        val spec = KeyGenParameterSpec.Builder(
            alias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGen.init(spec)
        return keyGen.generateKey()
    }

    private fun secureWrite(key: String, value: String): Boolean {
        if (key.isBlank()) return false
        return try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, getOrCreateAesKey())
            val iv = cipher.iv
            val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
            val payload = Base64.encodeToString(iv, Base64.NO_WRAP) + ":" +
                Base64.encodeToString(encrypted, Base64.NO_WRAP)
            getSharedPreferences("alongside_secure_store", Context.MODE_PRIVATE)
                .edit()
                .putString(key, payload)
                .apply()
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun secureRead(key: String): String? {
        if (key.isBlank()) return null
        return try {
            val raw = getSharedPreferences("alongside_secure_store", Context.MODE_PRIVATE)
                .getString(key, null) ?: return null
            val parts = raw.split(":")
            if (parts.size != 2) return null
            val iv = Base64.decode(parts[0], Base64.NO_WRAP)
            val data = Base64.decode(parts[1], Base64.NO_WRAP)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, getOrCreateAesKey(), GCMParameterSpec(128, iv))
            String(cipher.doFinal(data), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }

    private fun secureDelete(key: String): Boolean {
        if (key.isBlank()) return false
        getSharedPreferences("alongside_secure_store", Context.MODE_PRIVATE)
            .edit()
            .remove(key)
            .apply()
        return true
    }

    @Suppress("DEPRECATION")
    private fun startSilentAudioRecording(maxSeconds: Int): String? {
        if (checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) !=
            android.content.pm.PackageManager.PERMISSION_GRANTED
        ) {
            return null
        }
        return try {
            stopSilentAudioRecording()
            val dir = File(filesDir, "silent_sos").apply { mkdirs() }
            val outFile = File(dir, "sos_${System.currentTimeMillis()}.m4a")
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                MediaRecorder()
            }
            recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            recorder.setMaxDuration(maxSeconds.coerceIn(5, 60) * 1000)
            recorder.setOnInfoListener { _, what, _ ->
                if (what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_DURATION_REACHED) {
                    stopSilentAudioRecording()
                }
            }
            recorder.setOutputFile(outFile.absolutePath)
            recorder.prepare()
            recorder.start()
            silentRecorder = recorder
            silentAudioPath = outFile.absolutePath
            silentAudioPath
        } catch (_: Exception) {
            silentRecorder = null
            silentAudioPath = null
            null
        }
    }

    private fun listSilentAudioRecordings(): List<Map<String, Any>> {
        val dir = File(filesDir, "silent_sos")
        if (!dir.exists() || !dir.isDirectory) return emptyList()
        return dir.listFiles()
            ?.filter { it.isFile && it.name.endsWith(".m4a") }
            ?.sortedByDescending { it.lastModified() }
            ?.map {
                mapOf(
                    "path" to it.absolutePath,
                    "fileName" to it.name,
                    "sizeBytes" to it.length(),
                    "modifiedMillis" to it.lastModified()
                )
            } ?: emptyList()
    }

    private fun deleteSilentAudioRecording(path: String): Boolean {
        return try {
            val dir = File(filesDir, "silent_sos").canonicalFile
            val target = File(path).canonicalFile
            if (!target.path.startsWith(dir.path)) return false
            target.exists() && target.delete()
        } catch (_: Exception) {
            false
        }
    }

    private fun getBatteryLevel(): Int {
        return try {
            val bm = getSystemService(Context.BATTERY_SERVICE) as android.os.BatteryManager
            bm.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY).coerceIn(0, 100)
        } catch (_: Exception) {
            -1
        }
    }

    private fun stopSilentAudioRecording(): String? {
        val path = silentAudioPath
        try {
            silentRecorder?.apply {
                stop()
                release()
            }
        } catch (_: Exception) {
            try {
                silentRecorder?.release()
            } catch (_: Exception) {}
        }
        silentRecorder = null
        silentAudioPath = null
        return path
    }

    private fun scheduleCheckInAlarm(triggerAtMillis: Long, destination: String): Boolean {
        if (triggerAtMillis <= System.currentTimeMillis()) return false
        return try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(this, CheckInAlarmReceiver::class.java).apply {
                putExtra(CheckInAlarmReceiver.EXTRA_DESTINATION, destination)
            }
            val pi = PendingIntent.getBroadcast(
                this,
                8002,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } else {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            }
            getSharedPreferences(CheckInAlarmReceiver.PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putLong(CheckInAlarmReceiver.KEY_TRIGGER_MS, triggerAtMillis)
                .putString(CheckInAlarmReceiver.KEY_DESTINATION, destination)
                .apply()
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun cancelCheckInAlarm(): Boolean {
        return try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(this, CheckInAlarmReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                this,
                8002,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.cancel(pi)
            getSharedPreferences(CheckInAlarmReceiver.PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .clear()
                .apply()
            true
        } catch (_: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun openSystemDocumentPicker() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/pdf", "image/*"))
        }
        try {
            startActivityForResult(intent, pickDocRequestCode)
        } catch (e: Exception) {
            pendingDocResult?.error("DOC_ERR", e.message ?: "Unable to open document picker.", null)
            pendingDocResult = null
        }
    }

    override fun onDestroy() {
        try {
            stopSilentAudioRecording()
        } catch (_: Exception) {}
        try {
            setMusicDucking(false, 25)
        } catch (_: Exception) {}
        try {
            setAudioMultitasking(false)
        } catch (_: Exception) {}
        try {
            setBluetoothAudioRouting(false)
        } catch (_: Exception) {}
        pendingDocResult = null
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickDocRequestCode) return
        val callback = pendingDocResult ?: return
        pendingDocResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            callback.success(null)
            return
        }
        try {
            var displayName = "document"
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) {
                    displayName = cursor.getString(idx) ?: displayName
                }
            }
            val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
            if (bytes == null || bytes.size > 5 * 1024 * 1024) {
                callback.error("DOC_SIZE", "Unable to read file or file exceeds 5 MB limit.", null)
                return
            }
            callback.success(
                mapOf(
                    "fileName" to displayName,
                    "bytesBase64" to Base64.encodeToString(bytes, Base64.NO_WRAP)
                )
            )
        } catch (e: Exception) {
            callback.error("DOC_ERR", e.message, null)
        }
    }
}
