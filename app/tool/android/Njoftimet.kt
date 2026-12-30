package com.besnikbegunca.gjithcka

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.concurrent.TimeUnit

/** Njoftimet pa Firebase: çdo 15 minuta kontrollohen kërkesat e klientit dhe, te ekipi, ato të rejat. */
object Njoftimet {
    private val HAPAT = listOf("paid", "depot", "transit", "customs", "delivered")
    private val EMRAT = listOf("U pagua", "Te depoja në Kinë", "Në rrugë", "Te dogana", "Mbërriti")
    private val RRUGA = listOf(4, 18, 50, 82, 100)
    private val TITUJT = mapOf(
        "offered" to "Erdhi oferta", "paid" to "Porosia u pagua", "depot" to "Malli është te depoja në Kinë",
        "transit" to "Porosia u nis për Kosovë", "customs" to "Porosia është te dogana",
        "delivered" to "Porosia mbërriti në Kosovë", "cancelled" to "Kërkesa u anulua",
    )
    private const val KARTA = 1

    fun ruajtja(c: Context): SharedPreferences = c.getSharedPreferences("njoftimet", Context.MODE_PRIVATE)
    fun lejuar(c: Context) = NotificationManagerCompat.from(c).areNotificationsEnabled()

    /** Gjendja e plotë nga aplikacioni: {serveri, kerkesat:[{nr,celesi,status,titulli}], ekipi, fundit}. */
    fun ruaj(c: Context, json: String) {
        ruajtja(c).edit().putString("ndiq", json).apply()
        val j = JSONObject(json)
        val w = WorkManager.getInstance(c)
        if (j.optString("serveri").isEmpty() || (j.getJSONArray("kerkesat").length() == 0 && j.optString("ekipi").isEmpty())) {
            w.cancelUniqueWork("njoftimet")
            return
        }
        val p = PeriodicWorkRequestBuilder<Kontrolli>(15, TimeUnit.MINUTES)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()).build()
        w.enqueueUniquePeriodicWork("njoftimet", ExistingPeriodicWorkPolicy.KEEP, p)
    }

    private fun kanalet(c: Context) {
        val m = c.getSystemService(NotificationManager::class.java)
        m.createNotificationChannel(NotificationChannel("porosite", "Ofertat dhe porositë", NotificationManager.IMPORTANCE_HIGH))
        m.createNotificationChannel(NotificationChannel("karta", "Ku është porosia", NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) })
    }

    private fun hap(c: Context, lloji: String, nr: Int): PendingIntent = PendingIntent.getActivity(
        c, nr * 2 + (if (lloji == "ekipi") 1 else 0),
        Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP).putExtra("lloji", lloji).putExtra("nr", nr),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun ndertuesi(c: Context, kanali: String) = NotificationCompat.Builder(c, kanali)
        .setSmallIcon(R.drawable.ic_njoftim).setColor(0xFF1C3AFF.toInt())

    private fun shfaq(c: Context, id: Int, n: NotificationCompat.Builder) {
        if (!lejuar(c)) return
        try {
            NotificationManagerCompat.from(c).notify(id, n.build())
        } catch (e: SecurityException) {
            // Leja u hoq ndërkohë.
        }
    }

    fun njofto(c: Context, lloji: String, nr: Int, titulli: String, trupi: String) {
        kanalet(c)
        shfaq(c, 1000 + nr, ndertuesi(c, "porosite").setContentTitle(titulli).setContentText(trupi)
            .setStyle(NotificationCompat.BigTextStyle().bigText(trupi)).setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH).setContentIntent(hap(c, lloji, nr)))
    }

    private fun dite(arrin: String): Int? {
        val d = try { SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(arrin) } catch (e: Exception) { null } ?: return null
        val sot = Calendar.getInstance().apply { set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0) }
        return Math.round((d.time - sot.timeInMillis) / 86400000.0).toInt().takeIf { it > 0 }
    }

    /** Karta që rri te njoftimet dhe në ekranin e kyçur me vijën Kinë – Kosovë; null e heq. */
    fun karta(c: Context, json: String?) {
        val m = NotificationManagerCompat.from(c)
        if (json == null) { m.cancel(KARTA); return }
        val j = JSONObject(json)
        val h = j.getInt("hapi").coerceIn(0, HAPAT.size - 1)
        if (h == HAPAT.size - 1) { m.cancel(KARTA); return }
        kanalet(c)
        val d = dite(j.optString("arrin"))
        val koka = EMRAT[h] + (d?.let { if (it == 1) ", edhe 1 ditë" else ", edhe $it ditë" } ?: "")
        shfaq(c, KARTA, ndertuesi(c, "karta").setContentTitle(koka).setContentText(j.getString("titulli")).setSubText("Kinë → Kosovë")
            .setProgress(100, RRUGA[h], false).setOngoing(true).setOnlyAlertOnce(true).setShowWhen(false)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC).setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setContentIntent(hap(c, "porosia", j.getInt("nr"))))
    }

    private fun merr(url: String, koka: String, vlera: String): String? {
        val k = URL(url).openConnection() as HttpURLConnection
        return try {
            k.connectTimeout = 15000; k.readTimeout = 15000
            k.setRequestProperty(koka, vlera)
            if (k.responseCode == 200) k.inputStream.bufferedReader().readText() else null
        } catch (e: java.io.IOException) {
            null
        } finally {
            k.disconnect()
        }
    }

    fun kontrollo(c: Context) {
        val r = ruajtja(c)
        val j = JSONObject(r.getString("ndiq", null) ?: return)
        val s = j.getString("serveri")
        val l = j.getJSONArray("kerkesat")
        for (i in 0 until l.length()) {
            val k = l.getJSONObject(i)
            val p = JSONObject(merr("$s/kerkesat/${k.getInt("nr")}", "X-Token", k.getString("celesi")) ?: continue)
            val st = p.getString("status")
            val nr = k.getInt("nr")
            if (st != k.getString("status")) {
                TITUJT[st]?.let { njofto(c, "porosia", nr, it, p.getString("title")) }
                k.put("status", st)
            }
            if (nr == j.optInt("karta")) {
                val h = HAPAT.indexOf(st)
                karta(c, if (h < 0) null else JSONObject().put("nr", nr).put("titulli", p.getString("title")).put("hapi", h).put("arrin", p.optString("arrin")).toString())
            }
        }
        val e = j.optString("ekipi")
        if (e.isNotEmpty()) {
            merr("$s/ekipi/kerkesat", "Authorization", "Bearer $e")?.let { t ->
                val a = JSONArray(t)
                val fundit = j.optInt("fundit")
                var max = fundit
                for (i in 0 until a.length()) {
                    val k = a.getJSONObject(i)
                    val nr = k.getInt("nr")
                    if (nr > fundit && k.getString("status") == "new") njofto(c, "ekipi", nr, "Kërkesë e re nga ${k.getString("name")}", "${k.getString("title")}, ${k.getInt("qty")} copë")
                    if (nr > max) max = nr
                }
                j.put("fundit", max)
            }
        }
        r.edit().putString("ndiq", j.toString()).apply()
    }
}

class Kontrolli(c: Context, p: WorkerParameters) : Worker(c, p) {
    override fun doWork(): Result {
        Njoftimet.kontrollo(applicationContext)
        return Result.success()
    }
}
