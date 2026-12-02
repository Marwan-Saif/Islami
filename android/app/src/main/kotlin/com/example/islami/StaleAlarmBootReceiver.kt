package com.example.islami

import android.content.Context
import android.content.Intent
import android.util.Log
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * بعد تشغيل الموبايل (أو تحديث التطبيق) مكتبة flutter_local_notifications
 * بتعيد جدولة كل الإشعارات المحفوظة عندها، واللي معادها عدّى بيظهر على طول.
 * فلو الموبايل فضل مقفول كام يوم، كل الأذانات اللي فاتت كانت بتضرب مرة واحدة.
 *
 * الـ receiver ده بيحل محل بتاع المكتبة: بيشيل الإشعارات اللي بتتعرض مرة
 * واحدة ومعادها عدّى بأكتر من [GRACE_MILLIS]، وبعدين بيسيب المكتبة تكمل
 * زي العادة. الإشعارات المتكررة (الأذكار اليومية) بتفضل زي ما هي.
 */
class StaleAlarmBootReceiver : ScheduledNotificationBootReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            dropStaleNotifications(context)
        } catch (e: Exception) {
            Log.e(TAG, "could not clean up missed notifications", e)
        }
        super.onReceive(context, intent)
    }

    private fun dropStaleNotifications(context: Context) {
        val prefs = context.getSharedPreferences(CACHE, Context.MODE_PRIVATE)
        val json = prefs.getString(CACHE, null) ?: return
        val all = JSONArray(json)
        val kept = JSONArray()
        val oldest = System.currentTimeMillis() - GRACE_MILLIS
        for (i in 0 until all.length()) {
            val item = all.getJSONObject(i)
            if (isOneShot(item) && triggerTime(item) < oldest) continue
            kept.put(item)
        }
        if (kept.length() == all.length()) return
        prefs.edit().putString(CACHE, kept.toString()).commit()
        Log.i(TAG, "dropped ${all.length() - kept.length()} missed notifications")
    }

    private fun isOneShot(item: org.json.JSONObject) =
        !item.has("repeatInterval") &&
            !item.has("repeatIntervalMilliseconds") &&
            !item.has("matchDateTimeComponents") &&
            item.has("scheduledDateTime") &&
            item.has("timeZoneName")

    private fun triggerTime(item: org.json.JSONObject): Long =
        ZonedDateTime.of(
            LocalDateTime.parse(item.getString("scheduledDateTime")),
            ZoneId.of(item.getString("timeZoneName")),
        ).toInstant().toEpochMilli()

    companion object {
        private const val TAG = "StaleAlarmBootReceiver"

        // نفس الاسم اللي المكتبة بتحفظ بيه (ملف الـ SharedPreferences والمفتاح)
        private const val CACHE = "scheduled_notifications"

        // أذان فات من دقايق قليلة لسه مفيد يظهر، أقدم من كده لأ
        private const val GRACE_MILLIS = 10 * 60 * 1000L
    }
}
