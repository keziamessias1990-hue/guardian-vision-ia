package com.example.guardian_kids

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build
import java.util.Calendar

internal object ScreenTime {
    @Suppress("DEPRECATION")
    fun hasAccess(context: Context): Boolean {
        val appOps = context.getSystemService(AppOpsManager::class.java)
        val operation = AppOpsManager.OPSTR_GET_USAGE_STATS
        val uid = context.applicationInfo.uid
        val mode = if (Build.VERSION.SDK_INT >= 29) {
            appOps.unsafeCheckOpNoThrow(operation, uid, context.packageName)
        } else {
            appOps.checkOpNoThrow(operation, uid, context.packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun today(context: Context, sources: Set<String>): Map<String, Any> {
        val now = System.currentTimeMillis()
        val start = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val manager = context.getSystemService(UsageStatsManager::class.java)
        val events = checkNotNull(manager.queryEvents(start - 86_400_000L, now))
        val started = mutableMapOf<String, Long>()
        val durations = mutableMapOf<String, Long>()
        val event = UsageEvents.Event()

        fun finish(source: String, end: Long) {
            val beginning = started.remove(source) ?: return
            val elapsed = (end - maxOf(beginning, start)).coerceAtLeast(0)
            durations[source] = (durations[source] ?: 0) + elapsed
        }

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val source = event.packageName
            when {
                event.eventType == UsageEvents.Event.SCREEN_NON_INTERACTIVE ||
                    event.eventType == UsageEvents.Event.DEVICE_SHUTDOWN ||
                    event.eventType == UsageEvents.Event.DEVICE_STARTUP ->
                    started.keys.toList().forEach { finish(it, event.timeStamp) }
                source in sources && event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ->
                    started.putIfAbsent(source, event.timeStamp)
                source in sources && event.eventType == UsageEvents.Event.ACTIVITY_PAUSED ->
                    finish(source, event.timeStamp)
            }
        }
        started.keys.toList().forEach { finish(it, now) }
        check(hasAccess(context))
        return mapOf(
            "periodStartMs" to start,
            "apps" to sources.sorted().map { source ->
                mapOf("source" to source, "seconds" to ((durations[source] ?: 0) / 1000))
            },
        )
    }
}
