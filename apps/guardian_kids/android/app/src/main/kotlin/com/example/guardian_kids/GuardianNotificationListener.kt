package com.example.guardian_kids

import android.app.KeyguardManager
import android.app.Notification
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.util.UUID

class GuardianNotificationListener : NotificationListenerService() {
    private var engine: FlutterEngine? = null
    private var channel: MethodChannel? = null
    private var ready = false
    private val handler = Handler(Looper.getMainLooper())
    private val pending = ArrayDeque<Candidate>()
    private val completed = LinkedHashSet<String>()
    private var inFlightId: String? = null
    private var queueSession: Long? = null
    private val drainTask = Runnable { drain() }

    private data class Candidate(
        val fingerprint: String,
        val text: String,
        val time: Long,
        val expiresAt: Long,
        val eventId: String = UUID.randomUUID().toString(),
        var retryAt: Long = 0,
        var attempts: Int = 0,
    )

    override fun onListenerConnected() {
        if (engine != null) return
        NotificationProtection.stop(this)
        NotificationProtection.onStopped = ::clearQueue
        startEngine()
    }

    private fun startEngine() {
        val worker = FlutterEngine(applicationContext, null, false)
        val bridge = MethodChannel(worker.dartExecutor.binaryMessenger, "guardian/notification_worker")
        bridge.setMethodCallHandler { call, result ->
            when (call.method) {
                "ready" -> {
                    ready = true
                    NotificationProtection.connected = true
                    result.success(null)
                    drain()
                }
                "session" -> {
                    val id = call.argument<Number>("id")?.toLong()
                    val session = NotificationProtection.current(this)
                    result.success(if (session != null && session.id == id && !isLocked()) {
                        mapOf("childId" to session.childId, "token" to session.token)
                    } else null)
                }
                "policyStatus" -> {
                    val status = call.argument<String>("status")
                    if (status in setOf("synced", "unavailable", "rejected")) {
                        NotificationProtection.policyStatus = status!!
                    }
                    result.success(null)
                }
                "policyLink", "applyPolicy", "confirmPolicy", "rejectPolicy", "invalidateLink", "unlinked" -> {
                    try {
                        when (call.method) {
                            "policyLink" -> {
                                NotificationProtection.current(this)
                                result.success(DeviceLinkStorage.read(this)?.get("deviceToken"))
                            }
                            "applyPolicy" -> result.success(NotificationProtection.applyPolicy(
                                this,
                                call.argument<String>("deviceToken"),
                                call.argument<List<String>>("sources").orEmpty().toSet(),
                            ))
                            "confirmPolicy" -> {
                                val id = call.argument<Number>("id")?.toLong()
                                result.success(id != null && NotificationProtection.confirmPolicy(this, id))
                            }
                            "rejectPolicy" -> {
                                val id = call.argument<Number>("id")?.toLong()
                                if (id != null && NotificationProtection.current(this)?.id == id) {
                                    NotificationProtection.stop(this, forgetApproval = true)
                                }
                                result.success(null)
                            }
                            "invalidateLink" -> {
                                call.argument<String>("deviceToken")?.let {
                                    NotificationProtection.invalidateLink(this, it)
                                }
                                result.success(null)
                            }
                            "unlinked" -> {
                                val id = call.argument<Number>("id")?.toLong()
                                val session = NotificationProtection.current(this)
                                if (session != null && session.id == id) {
                                    NotificationProtection.invalidateLink(this, session.token)
                                }
                                result.success(null)
                            }
                        }
                    } catch (_: Exception) {
                        result.error("protection_sync", "Não foi possível sincronizar a proteção.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        engine = worker
        channel = bridge
        worker.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(
            FlutterInjector.instance().flutterLoader().findAppBundlePath(), "notificationWorker",
        ))
    }

    private fun isLocked() =
        (getSystemService(KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (!NotificationProtection.selectedSource(sbn.packageName)) return
        val session = NotificationProtection.current(this) ?: return
        if (isLocked()) {
            clearPending()
            return
        }
        val notification = sbn.notification
        if (notification.flags and Notification.FLAG_GROUP_SUMMARY != 0 ||
            notification.flags and Notification.FLAG_ONGOING_EVENT != 0 ||
            notification.visibility == Notification.VISIBILITY_SECRET) return

        if (queueSession != session.id) {
            clearQueue()
            queueSession = session.id
        }

        val messages = try {
            NotificationCompat.MessagingStyle.extractMessagingStyleFromNotification(notification)
                ?.messages.orEmpty()
        } catch (_: RuntimeException) {
            emptyList()
        }
        val expiresAt = SystemClock.elapsedRealtime() + 35_000
        if (messages.isNotEmpty()) {
            for (message in messages.takeLast(25)) {
                val sender = message.person
                val time = message.timestamp.takeIf { it > 0 } ?: sbn.postTime
                if (time < session.startedAt) continue
                enqueue(
                    sbn.key, time, sender?.key ?: sender?.uri ?: sender?.name?.toString().orEmpty(),
                    message.text, expiresAt,
                )
            }
        } else if (notification.category == Notification.CATEGORY_MESSAGE) {
            val extras = notification.extras ?: return
            val content = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?.takeIf { it.isNotBlank() } ?: extras.getCharSequence(Notification.EXTRA_TEXT)
            enqueue(sbn.key, sbn.postTime, "", content, expiresAt)
        }
        drain()
    }

    private fun enqueue(key: String, time: Long, sender: String, text: CharSequence?, expiresAt: Long) {
        val preview = text?.take(1000)?.toString()?.trim().orEmpty()
        if (preview.isEmpty()) return
        val identity = "${key.length}:$key:$time:${sender.length}:$sender:$preview"
        val fingerprint = MessageDigest.getInstance("SHA-256")
            .digest(identity.toByteArray()).joinToString("") { "%02x".format(it) }
        val now = SystemClock.elapsedRealtime()
        pending.removeAll { it.eventId != inFlightId && it.expiresAt <= now }
        if (fingerprint in completed || pending.any { it.fingerprint == fingerprint }) return
        if (pending.size >= 32) {
            NotificationProtection.deliveryStatus = "queue_full"
            return
        }
        pending.addLast(Candidate(fingerprint, preview, time, expiresAt))
        scheduleDrain(1000)
    }

    private fun scheduleDrain(delay: Long) {
        handler.removeCallbacks(drainTask)
        handler.postDelayed(drainTask, delay)
    }

    private fun drain() {
        if (queueSession == null) return
        val session = NotificationProtection.current(this)
        if (session == null || session.id != queueSession) {
            clearQueue()
            return
        }
        if (isLocked()) {
            clearPending()
            return
        }
        if (inFlightId != null) {
            scheduleDrain(1000)
            return
        }
        val now = SystemClock.elapsedRealtime()
        pending.removeAll { it.expiresAt <= now }
        if (pending.isEmpty()) return
        val candidate = pending.firstOrNull { it.retryAt <= now }
        val bridge = channel
        if (!ready || bridge == null || candidate == null) {
            scheduleDrain(1000)
            return
        }
        val eventId = candidate.eventId
        inFlightId = eventId
        candidate.attempts++
        scheduleDrain(1000)
        bridge.invokeMethod(
            "analyze",
            mapOf(
                "text" to candidate.text, "id" to session.id,
                "time" to candidate.time, "eventId" to candidate.eventId,
            ),
            object : MethodChannel.Result {
                override fun success(result: Any?) = finish(eventId, result as? String ?: "failed")
                override fun error(code: String, message: String?, details: Any?) = finish(eventId, "retry")
                override fun notImplemented() = finish(eventId, "failed")
            },
        )
    }

    private fun finish(eventId: String, outcome: String) {
        if (inFlightId != eventId) return
        inFlightId = null
        val candidate = pending.firstOrNull { it.eventId == eventId }
        if (candidate == null) {
            drain()
            return
        }
        // Keep retrying within the original lifetime, even if HTTP errors return immediately.
        val backoff = minOf(8_000L, 1_000L shl minOf(candidate.attempts, 3))
        val retryAt = SystemClock.elapsedRealtime() + backoff
        if (outcome == "retry" && retryAt < candidate.expiresAt) {
            candidate.retryAt = retryAt
            NotificationProtection.deliveryStatus = "retrying"
        } else {
            pending.remove(candidate)
            NotificationProtection.deliveryStatus = when (outcome) {
                "delivered" -> "delivered"
                "ignored" -> "ignored"
                "cancelled" -> "cancelled"
                else -> "failed"
            }
            if (outcome == "delivered" || outcome == "ignored") {
                completed.add(candidate.fingerprint)
                if (completed.size > 256) completed.remove(completed.first())
            }
        }
        drain()
    }

    private fun clearPending() {
        handler.removeCallbacks(drainTask)
        pending.clear()
    }

    private fun clearQueue() {
        clearPending()
        completed.clear()
        queueSession = null
        NotificationProtection.deliveryStatus = "idle"
    }

    override fun onListenerDisconnected() {
        shutdown()
    }

    override fun onDestroy() {
        shutdown()
        super.onDestroy()
    }

    private fun shutdown() {
        NotificationProtection.connected = false
        NotificationProtection.stop(this)
        channel?.setMethodCallHandler(null)
        engine?.destroy()
        channel = null
        engine = null
        ready = false
        inFlightId = null
        NotificationProtection.onStopped = null
        NotificationProtection.policyStatus = "idle"
        clearQueue()
    }
}
