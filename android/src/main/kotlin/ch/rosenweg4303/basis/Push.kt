// SPDX-License-Identifier: GPL-3.0-or-later
package ch.rosenweg4303.basis

import android.app.Application
import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.ListenableWorker
import androidx.work.OneTimeWorkRequest
import androidx.work.WorkManager
import ch.rosenweg4303.cloud.KartenSitzung
import ch.rosenweg4303.cloud.RosenwegAnmeldung
import ch.rosenweg4303.zustellung.Zustellung
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Android-Teil von RosenwegPush (lib/src/push.dart, docs/push.md).
 *
 * FCM-Token holt Dart (firebase_messaging) und meldet hier nur, ob es geht ([fcm]). Geht FCM
 * nicht, haelt das Modul `zustellung` von commons-rosenweg (dasselbe wie in der Uhr) eine eigene
 * MQTT-Verbindung zum Rosenweg-Broker. Jede Meldung - ueber FCM oder die eigene Verbindung - stoesst
 * die HintergrundAbfrage der App sofort an ([abfrageAnstossen]); Katalog-Meldungen gehen an den
 * Rosenweg Updater (fehlt im Play-Build).
 *
 * Alles hier laeuft auch ohne Oberflaeche: [PushStart] richtet die Zustellung bei jedem
 * Prozessstart ein, sobald die App Push einmal eingeschaltet hat.
 */
object RosenwegPushNativ {
    private const val TAG = "RosenwegPush"
    private const val PREFS = "rosenweg_push"
    private const val FRIST_MS = 20_000

    // Vertrag mit dem Plugin workmanager (workmanager_android 0.10.x, BackgroundWorker und
    // InputDataUtils): der Worker ruft den Dispatcher der App (HintergrundAbfrage.anmelden) mit
    // diesem Aufgabennamen. Per Name, damit die Basis nicht gegen das Plugin kompilieren muss.
    private const val WM_WORKER = "dev.fluttercommunity.workmanager.BackgroundWorker"
    private const val WM_AUFGABE = "dev.fluttercommunity.workmanager.DART_TASK"
    private const val WM_NAME = "dev.fluttercommunity.workmanager.UNIQUE_NAME"

    @Volatile private var eingerichtet = false

    fun prefs(c: Context) = c.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Hat die App Push je eingeschaltet? (dann richtet PushStart die Zustellung ein) */
    fun eingeschaltet(c: Context) = prefs(c).getBoolean("eingeschaltet", false)

    /** Kennung der App (RosenwegApp.kennung) - Name der HintergrundAbfrage. */
    private fun kennung(c: Context) = prefs(c).getString("kennung", null) ?: c.packageName

    /** Zustellung von commons-rosenweg einrichten (einmal je Prozess). */
    fun einrichten(c: Context) {
        if (eingerichtet) return
        val app = c.applicationContext as? Application ?: return
        eingerichtet = true
        Zustellung.einrichten(app, Anbindung)
    }

    /**
     * Angemeldet (Dart): Push an, Zustellung pruefen.
     * [einwilligungNoetig]: Fassung aus Google Play - die eigene Verbindung laeuft nur mit
     * gespeicherter Einwilligung ([einwilligung]); die APK-Fassung bleibt automatisch.
     */
    fun einschalten(c: Context, kennung: String, api: String, geteilt: Boolean, einwilligungNoetig: Boolean = false) {
        prefs(c).edit().putBoolean("eingeschaltet", true).putBoolean("angemeldet", true)
            .putString("kennung", kennung).putString("api", api.trimEnd('/')).putBoolean("geteilt", geteilt)
            .putBoolean("einwilligung_noetig", einwilligungNoetig).apply()
        einrichten(c)
        Zustellung.pruefen(c)
    }

    /**
     * Antwort auf die Frage der Play-Fassung (Stefan 22.12.2026): darf die App bei Ausfall von
     * FCM eine eigene Verbindung offen halten? Gespeichert als "ja"/"nein"; ohne Antwort gilt nein.
     */
    fun einwilligung(c: Context, erlaubt: Boolean) {
        prefs(c).edit().putString("einwilligung", if (erlaubt) "ja" else "nein").apply()
        einrichten(c)
        Zustellung.pruefen(c)
    }

    /** Darf die eigene Verbindung laufen? Play-Fassung: nur mit Einwilligung "ja". */
    internal fun eigeneVerbindungErlaubt(noetig: Boolean, antwort: String?): Boolean = !noetig || antwort == "ja"

    /** Abgemeldet (Dart): keine eigene Verbindung mehr. */
    fun ausschalten(c: Context) {
        prefs(c).edit().putBoolean("angemeldet", false).apply()
        if (eingerichtet) Zustellung.pruefen(c)
    }

    fun fcm(c: Context, ok: Boolean) {
        einrichten(c)
        Zustellung.fcm(c, ok)
    }

    fun stand(c: Context): Map<String, Any?> = mapOf(
        "grund" to Zustellung.grund(c)?.kennung,
        "eigen" to Zustellung.eigen(c),
        "wunsch" to Zustellung.wunsch(c),
        "playDienste" to Zustellung.playDiensteDa(c),
        "einwilligungNoetig" to prefs(c).getBoolean("einwilligung_noetig", false),
        "einwilligung" to prefs(c).getString("einwilligung", null),
    )

    // ─── Anbindung an das Modul zustellung (laeuft im Hintergrund) ──────────

    private object Anbindung : Zustellung.Anbindung {
        override fun angemeldet(c: Context): Boolean {
            val p = prefs(c)
            if (!p.getBoolean("angemeldet", false)) return false
            // Play-Fassung ohne Einwilligung: fuer die eigene Verbindung wie abgemeldet - sie startet nie
            if (!eigeneVerbindungErlaubt(p.getBoolean("einwilligung_noetig", false), p.getString("einwilligung", null))) return false
            // eigenes Handy: commons-rosenweg weiss es selbst (auch nach Abmelden ohne Dart)
            return p.getBoolean("geteilt", false) || RosenwegAnmeldung.angemeldet(c)
        }

        override fun zugang(c: Context): Zustellung.Zugang? {
            val koerper = JSONObject().put("app", kennung(c)).toString()
            val (status, json) = anfrage(c, "POST", "/api/me/zustellung", koerper) ?: return null
            if (status != 200 || json == null) {
                Log.w(TAG, "Zustellung: kein Zugang (HTTP $status)")
                return null
            }
            return Zustellung.Zugang.ausJson(json)
        }

        override fun nachricht(c: Context, thema: String, inhalt: ByteArray) {
            val daten = try {
                val o = JSONObject(String(inhalt, Charsets.UTF_8))
                o.keys().asSequence().associateWith { k -> o.opt(k)?.toString() }
            } catch (e: Exception) {
                Log.i(TAG, "Zustellung: Meldung unlesbar")
                return
            }
            // retained: der letzte Stand kommt bei jeder Verbindung - nur Neues zaehlt
            val version = daten["version"]?.toLongOrNull() ?: 0L
            val p = prefs(c)
            if (version > 0) {
                if (version <= p.getLong("version:$thema", 0L)) return
                p.edit().putLong("version:$thema", version).apply()
            }
            behandeln(c, daten)
        }
    }

    /**
     * Anfrage an die Haupt-API ohne Oberflaeche: eigenes Handy mit dem Zugang von commons-rosenweg,
     * geteiltes Telefon ueber Rosenweg Geraet (portal_anfrage, wie GeraetTransport in Dart).
     * -> (Status, JSON-Text) oder null (Netz, nicht angemeldet).
     */
    private fun anfrage(c: Context, methode: String, pfad: String, koerper: String): Pair<Int, String?>? {
        val p = prefs(c)
        return try {
            if (p.getBoolean("geteilt", false)) {
                val b = Bundle().apply {
                    putString("methode", methode)
                    putString("koerper", koerper)
                    putString("paket", kennung(c))
                }
                val r = c.contentResolver.call(Uri.parse("content://${RosenwegBasisPlugin.ANLAGE_AUTHORITY}"), "portal_anfrage", pfad, b)
                    ?: return null
                if (r.getBoolean("nicht_angemeldet", false) || !r.containsKey("status")) return null
                r.getInt("status") to r.getString("json")
            } else {
                val token = RosenwegAnmeldung.zugangsToken(c) ?: return null
                val api = p.getString("api", null) ?: "https://rosenweg4303.ch"
                val v = URL(api + pfad).openConnection() as HttpURLConnection
                try {
                    v.requestMethod = methode
                    v.connectTimeout = FRIST_MS
                    v.readTimeout = FRIST_MS
                    v.doOutput = true
                    v.setRequestProperty("Authorization", "Bearer $token")
                    v.setRequestProperty("Content-Type", "application/json")
                    v.setRequestProperty("Accept", "application/json")
                    v.outputStream.use { it.write(koerper.toByteArray()) }
                    val status = v.responseCode
                    if (status == 401) RosenwegAnmeldung.zugangUngueltig()
                    val strom = if (status in 200..299) v.inputStream else v.errorStream
                    status to strom?.bufferedReader()?.use { it.readText() }
                } finally {
                    v.disconnect()
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Anfrage $pfad: ${e.javaClass.simpleName}")
            null
        }
    }

    // ─── Meldungen (FCM und eigene Verbindung) ──────────────────────────────

    /** Gleiche Regel wie pushAktion in lib/src/push.dart. */
    fun behandeln(c: Context, daten: Map<String, String?>) {
        if (daten["art"] == "katalog") {
            katalog(c, daten["apps"])
            return
        }
        val app = daten["app"]
        if (app != null && app != c.packageName && app != kennung(c)) return
        abfrageAnstossen(c)
    }

    /** HintergrundAbfrage der App jetzt (ohne Netz-Bedingung: die eigene Verbindung hat oft kein geprueftes Internet). */
    fun abfrageAnstossen(c: Context) {
        val aufgabe = "${kennung(c)}.abfrage"
        val name = "${kennung(c)}.push"
        try {
            val worker = Class.forName(WM_WORKER).asSubclass(ListenableWorker::class.java)
            val r = OneTimeWorkRequest.Builder(worker)
                .setInputData(Data.Builder().putString(WM_AUFGABE, aufgabe).putString(WM_NAME, name).build())
                .build()
            WorkManager.getInstance(c).enqueueUniqueWork(name, ExistingWorkPolicy.APPEND_OR_REPLACE, r)
            Log.i(TAG, "Meldung: Abfrage angestossen")
        } catch (e: ClassNotFoundException) {
            Log.w(TAG, "Meldung: workmanager fehlt - keine Abfrage")
        } catch (e: Exception) {
            Log.w(TAG, "Meldung: Abfrage ${e.javaClass.simpleName}")
        }
    }

    /** Neue Versionen im Katalog: Rosenweg Updater (per Name, fehlt im Play-Build). */
    private fun katalog(c: Context, json: String?) {
        val apps = try {
            val o = JSONObject(json ?: return)
            o.keys().asSequence().mapNotNull { k -> o.optLong(k, -1).takeIf { it >= 0 }?.let { k to it } }.toMap()
        } catch (e: Exception) {
            return
        }
        if (apps.isEmpty()) return
        try {
            val u = Class.forName("ch.rosenweg4303.updater.RosenwegUpdater")
            val inst = u.getField("INSTANCE").get(null)
            u.getMethod("katalogGemeldet", Context::class.java, Map::class.java).invoke(inst, c, apps)
        } catch (e: ReflectiveOperationException) {
            // Play-Build: ohne Updater
        } catch (e: LinkageError) {
            // dito
        }
    }
}

/** Startet mit dem Prozess (vor Application.onCreate): Zustellung einrichten, falls Push an ist. */
class PushStart : ContentProvider() {
    override fun onCreate(): Boolean {
        val c = context ?: return true
        try {
            if (RosenwegPushNativ.eingeschaltet(c)) RosenwegPushNativ.einrichten(c)
        } catch (e: Exception) {
            Log.w("RosenwegPush", "Start: ${e.javaClass.simpleName}")
        }
        return true
    }

    override fun query(u: Uri, p: Array<out String>?, s: String?, a: Array<out String>?, o: String?): Cursor? = null
    override fun getType(u: Uri): String? = null
    override fun insert(u: Uri, v: ContentValues?): Uri? = null
    override fun delete(u: Uri, s: String?, a: Array<out String>?): Int = 0
    override fun update(u: Uri, v: ContentValues?, s: String?, a: Array<out String>?): Int = 0
}

/**
 * Kanal "ch.rosenweg4303.basis/push" (lib/src/push.dart), in jeder Engine (App, FCM-Hintergrund):
 *  - einschalten {app, api, geteilt} / ausschalten
 *  - fcm {ok}, wunsch {an}, stand -> Map, geraet -> Name
 *  - nachricht {daten}   FCM-Datennachricht -> HintergrundAbfrage bzw. Updater
 * Richtung Dart: "gewechselt", wenn die eigene Verbindung an- oder ausgeht.
 */
class PushKanal(private val c: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val kanal = MethodChannel(messenger, KANAL).also { it.setMethodCallHandler(this) }
    private val faden = Executors.newSingleThreadExecutor()
    private val haupt = Handler(Looper.getMainLooper())
    private val hoerer: (Boolean) -> Unit = { kanal.invokeMethod("gewechselt", it) }

    init {
        Zustellung.beobachten(hoerer)
    }

    fun abbauen() {
        Zustellung.nichtMehrBeobachten(hoerer)
        kanal.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "einschalten" -> {
                val app = call.argument<String>("app") ?: return result.error("argument", "app fehlt", null)
                RosenwegPushNativ.einschalten(c, app, call.argument<String>("api") ?: "https://rosenweg4303.ch",
                    call.argument<Boolean>("geteilt") ?: false, call.argument<Boolean>("einwilligungNoetig") ?: false)
                result.success(true)
            }
            "einwilligung" -> {
                RosenwegPushNativ.einwilligung(c, call.argument<Boolean>("erlaubt") ?: false)
                result.success(true)
            }
            "ausschalten" -> {
                RosenwegPushNativ.ausschalten(c)
                result.success(true)
            }
            "fcm" -> {
                RosenwegPushNativ.fcm(c, call.argument<Boolean>("ok") ?: false)
                result.success(true)
            }
            "wunsch" -> {
                RosenwegPushNativ.einrichten(c)
                Zustellung.wunsch(c, call.argument<Boolean>("an") ?: false)
                result.success(true)
            }
            "stand" -> faden.execute {
                val s = try {
                    RosenwegPushNativ.stand(c)
                } catch (e: Exception) {
                    emptyMap()
                }
                haupt.post { result.success(s) }
            }
            "geraet" -> result.success(
                try {
                    KartenSitzung.geraetName()
                } catch (e: Exception) {
                    null
                }
            )
            "nachricht" -> {
                val d = call.argument<Map<String, String?>>("daten") ?: emptyMap()
                faden.execute { RosenwegPushNativ.behandeln(c, d) }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val KANAL = "ch.rosenweg4303.basis/push"
    }
}
