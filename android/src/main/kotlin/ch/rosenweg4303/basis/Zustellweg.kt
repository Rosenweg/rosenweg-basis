// SPDX-License-Identifier: GPL-3.0-or-later
package ch.rosenweg4303.basis

import android.app.ActivityManager
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import io.flutter.plugin.common.EventChannel
import java.net.InetSocketAddress
import java.util.concurrent.Executors

/**
 * Zustellweg: kommen Meldungen ueber Google (FCM) oder braucht die App ihre
 * eigene Verbindung (MQTT im Vordergrund-Dienst)? Die Basis entscheidet und
 * startet/stoppt den Dienst der App (Haken = Klassenname des Dienstes); die
 * Verbindung selbst baut die App. Regeln: README "Zustellweg" (gleich in den
 * Kotlin-Apps von commons-rosenweg).
 *
 *  1. Nichts ohne Einrichtung (Dienst-Klasse) und Anmeldung.
 *  2. eigene Verbindung = Wunsch ODER Krise ODER automatisch.
 *  3. automatisch, in dieser Reihenfolge:
 *     keine Google-Play-Dienste            -> "keine-play-dienste"
 *     die App meldet FCM kaputt            -> "fcm-fehlt"
 *     Netz ohne bestaetigtes Internet (INTERNET, nicht VALIDATED) und der
 *     Broker antwortet in diesem Netz      -> "ohne-internet"
 *  4. Entprellen: ein neues Ergebnis von 3. gilt erst, wenn es zweimal gesehen
 *     wurde, mindestens 30 s (zur eigenen Verbindung) bzw. 3 min (zurueck zu
 *     FCM) auseinander. Wunsch und Krise wirken sofort.
 *  5. Pruefen: Start/Einrichten, Netz verfuegbar (PendingIntent, auch ohne
 *     Prozess), Aenderung von INTERNET/VALIDATED (nur solange ein Prozess
 *     laeuft), alle 15 min (ungenauer Wecker), Meldungen der App, Neustart.
 */
object Zustellweg {
    private const val TAG = "RosenwegZustellweg"
    private const val PREFS = "rosenweg_zustellweg"
    const val AKTION_PRUEFEN = "ch.rosenweg4303.basis.ZUSTELLWEG_PRUEFEN"
    const val AKTION_NETZ = "ch.rosenweg4303.basis.ZUSTELLWEG_NETZ"
    private const val HALTEN_EIGEN_MS = 30_000L
    private const val HALTEN_FCM_MS = 180_000L
    private const val BROKER_WARTEN_MS = 3_000
    private const val MELDUNG_KANAL = "rosenweg_zustellweg"
    private const val MELDUNG_ID = 4390

    const val GRUND_PLAY = "keine-play-dienste"
    const val GRUND_FCM = "fcm-fehlt"
    const val GRUND_OFFLINE = "ohne-internet"

    private val faden = Executors.newSingleThreadExecutor()
    private val haupt = Handler(Looper.getMainLooper())
    private val zuhoerer = mutableListOf<EventChannel.EventSink>()

    @Volatile private var beobachtet = false
    private var letztesNetz: Pair<Boolean, Boolean>? = null

    fun prefs(c: Context): SharedPreferences = c.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ── Eingaben der App ────────────────────────────────────────────────

    /** Die App meldet ihren Dienst (voller Klassenname) und den Broker an. */
    fun einrichten(c: Context, dienst: String, broker: String, port: Int) {
        prefs(c).edit().putString("dienst", dienst).putString("broker", broker).putInt("port", port)
            .putBoolean("angemeldet", true).apply()
        anmeldenBeimSystem(c)
        pruefen(c)
    }

    fun setzen(c: Context, schluessel: String, wert: Boolean) {
        prefs(c).edit().putBoolean(schluessel, wert).apply()
        // Wunsch und Krise wirken sofort, FCM-Stand geht durch die Entprellung
        pruefen(c)
    }

    /** Abmelden: Dienst aus, nichts mehr automatisch. */
    fun abmelden(c: Context) {
        prefs(c).edit().putBoolean("angemeldet", false).putBoolean("wunsch", false).putBoolean("krise", false)
            .remove("auto").remove("kandidat").remove("kandidat_seit").apply()
        abgleichen(c)
    }

    // ── Beim System anmelden (Netz, Wecker) ─────────────────────────────

    private fun absicht(c: Context, aktion: String, code: Int, veraenderlich: Boolean = false): PendingIntent =
        PendingIntent.getBroadcast(
            c.applicationContext, code,
            Intent(c.applicationContext, ZustellwegEmpfang::class.java).setAction(aktion),
            PendingIntent.FLAG_UPDATE_CURRENT or (if (veraenderlich && Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else PendingIntent.FLAG_IMMUTABLE)
        )

    /** Netz-Rueckruf als PendingIntent (ueberlebt den Prozess) und Wecker alle 15 min. Mehrfach harmlos. */
    fun anmeldenBeimSystem(c: Context) {
        val app = c.applicationContext
        if (prefs(app).getString("dienst", null) == null) return
        try {
            val cm = app.getSystemService(ConnectivityManager::class.java)
            val anfrage = NetworkRequest.Builder().addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET).build()
            // FLAG_MUTABLE: das System haengt EXTRA_NETWORK an
            cm.registerNetworkCallback(anfrage, absicht(app, AKTION_NETZ, 4391, veraenderlich = true))
        } catch (e: Exception) {
            Log.w(TAG, "Netz-Rueckruf", e)
        }
        try {
            app.getSystemService(AlarmManager::class.java).setInexactRepeating(
                AlarmManager.ELAPSED_REALTIME_WAKEUP,
                SystemClock.elapsedRealtime() + AlarmManager.INTERVAL_FIFTEEN_MINUTES,
                AlarmManager.INTERVAL_FIFTEEN_MINUTES,
                absicht(app, AKTION_PRUEFEN, 4392)
            )
        } catch (e: Exception) {
            Log.w(TAG, "Wecker", e)
        }
        beobachten(app)
    }

    /** Solange ein Prozess laeuft: Aenderungen von INTERNET/VALIDATED sofort sehen (gedaempft). */
    private fun beobachten(app: Context) {
        if (beobachtet) return
        beobachtet = true
        try {
            app.getSystemService(ConnectivityManager::class.java).registerDefaultNetworkCallback(object : ConnectivityManager.NetworkCallback() {
                override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                    val jetzt = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) to
                        caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
                    // Signalstaerke u. a. aendern die Faehigkeiten dauernd: nur echte Wechsel zaehlen
                    if (jetzt == letztesNetz) return
                    letztesNetz = jetzt
                    spaeterPruefen(app, 5_000L)
                }

                override fun onLost(network: Network) {
                    letztesNetz = null
                    spaeterPruefen(app, 5_000L)
                }
            })
        } catch (e: Exception) {
            beobachtet = false
            Log.w(TAG, "Netz beobachten", e)
        }
    }

    private var geplant: Runnable? = null

    private fun spaeterPruefen(app: Context, ms: Long) {
        geplant?.let { haupt.removeCallbacks(it) }
        val r = Runnable { pruefen(app) }
        geplant = r
        haupt.postDelayed(r, ms)
    }

    // ── Entscheiden ─────────────────────────────────────────────────────

    /** Prueft im Hintergrund und gleicht ab; [fertig] danach (fuer goAsync). */
    fun pruefen(c: Context, fertig: (() -> Unit)? = null) {
        val app = c.applicationContext
        faden.execute {
            try {
                val p = prefs(app)
                if (p.getString("dienst", null) != null && p.getBoolean("angemeldet", false)) {
                    entprellen(app, automatischerGrund(app))
                }
                abgleichen(app)
            } catch (e: Exception) {
                Log.w(TAG, "pruefen", e)
            } finally {
                fertig?.invoke()
            }
        }
    }

    /** Regel 3. null = FCM genuegt. */
    private fun automatischerGrund(app: Context): String? {
        if (!playDiensteDa(app)) return GRUND_PLAY
        if (!prefs(app).getBoolean("fcm_ok", true)) return GRUND_FCM
        val cm = app.getSystemService(ConnectivityManager::class.java)
        val netz = cm.activeNetwork ?: return null
        val caps = cm.getNetworkCapabilities(netz) ?: return null
        if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) return null
        if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) return null
        return if (brokerErreichbar(app, netz)) GRUND_OFFLINE else null
    }

    /** Google-Play-Dienste: ueber GoogleApiAvailability, wenn die App sie mitbringt (Firebase), sonst ueber das Paket. */
    fun playDiensteDa(app: Context): Boolean {
        try {
            val k = Class.forName("com.google.android.gms.common.GoogleApiAvailability")
            val g = k.getMethod("getInstance").invoke(null)
            val r = k.getMethod("isGooglePlayServicesAvailable", Context::class.java).invoke(g, app) as Int
            return r == 0 // ConnectionResult.SUCCESS
        } catch (_: ClassNotFoundException) {
        } catch (e: Exception) {
            Log.w(TAG, "GoogleApiAvailability", e)
        }
        return try {
            app.packageManager.getApplicationInfo("com.google.android.gms", 0).enabled
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    private fun brokerErreichbar(app: Context, netz: Network): Boolean {
        val p = prefs(app)
        val host = p.getString("broker", null) ?: return false
        val port = p.getInt("port", 443)
        return try {
            val adresse = netz.getAllByName(host).firstOrNull() ?: return false
            netz.socketFactory.createSocket().use { s -> s.connect(InetSocketAddress(adresse, port), BROKER_WARTEN_MS) }
            true
        } catch (_: Exception) {
            false
        }
    }

    /** Regel 4: "auto" wechselt erst nach zwei Beobachtungen mit Abstand. */
    private fun entprellen(app: Context, grund: String?) {
        val p = prefs(app)
        val jetzt = p.getString("auto", null)
        if (grund == jetzt) {
            p.edit().remove("kandidat").remove("kandidat_seit").apply()
            return
        }
        val kandidat = p.getString("kandidat", KEIN)
        val seit = p.getLong("kandidat_seit", 0L)
        val halten = if (grund != null) HALTEN_EIGEN_MS else HALTEN_FCM_MS
        val zeit = System.currentTimeMillis()
        if (kandidat == (grund ?: KEIN_GRUND) && seit > 0 && zeit - seit >= halten) {
            p.edit().putString("auto", grund).remove("kandidat").remove("kandidat_seit").apply()
            Log.i(TAG, "automatisch: ${grund ?: "FCM"}")
            return
        }
        if (kandidat != (grund ?: KEIN_GRUND)) {
            p.edit().putString("kandidat", grund ?: KEIN_GRUND).putLong("kandidat_seit", zeit).apply()
        }
        // nochmals schauen, wenn die Haltezeit um ist (Prozess: Handler; sonst ungenauer Wecker)
        try {
            app.getSystemService(AlarmManager::class.java)
                .set(AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + halten + 2_000L, absicht(app, AKTION_PRUEFEN, 4393))
        } catch (e: Exception) {
            Log.w(TAG, "Nachpruefen", e)
        }
        spaeterPruefenAusFaden(app, halten + 1_000L)
    }

    private fun spaeterPruefenAusFaden(app: Context, ms: Long) = haupt.post { spaeterPruefen(app, ms) }

    private const val KEIN = ""
    private const val KEIN_GRUND = "-"

    // ── Abgleichen: Dienst der App an/aus ───────────────────────────────

    fun stand(c: Context): Map<String, Any?> {
        val p = prefs(c)
        val wunsch = p.getBoolean("wunsch", false)
        val krise = p.getBoolean("krise", false)
        val auto = p.getString("auto", null)
        val eigen = p.getBoolean("angemeldet", false) && p.getString("dienst", null) != null && (wunsch || krise || auto != null)
        return mapOf(
            "eigen" to eigen,
            "grund" to when {
                !eigen -> null
                krise -> "krise"
                auto != null -> auto
                else -> "wunsch"
            },
            "wunsch" to wunsch,
            "krise" to krise,
            "auto" to auto,
            "laeuft" to dienstLaeuft(c),
            "playDienste" to playDiensteDa(c.applicationContext),
            "fcmOk" to p.getBoolean("fcm_ok", true),
        )
    }

    @Suppress("DEPRECATION")
    private fun dienstLaeuft(c: Context): Boolean {
        val klasse = prefs(c).getString("dienst", null) ?: return false
        return try {
            // liefert fuer die eigene App weiterhin die eigenen Dienste
            c.getSystemService(ActivityManager::class.java).getRunningServices(Int.MAX_VALUE)
                .any { it.service.className == klasse && it.service.packageName == c.packageName && it.foreground }
        } catch (_: Exception) {
            false
        }
    }

    private fun dienstAbsicht(c: Context): Intent? {
        val klasse = prefs(c).getString("dienst", null) ?: return null
        return Intent().setClassName(c.packageName, klasse)
    }

    fun abgleichen(c: Context) {
        val app = c.applicationContext
        val s = stand(app)
        val soll = s["eigen"] == true
        val laeuft = s["laeuft"] == true
        val i = dienstAbsicht(app)
        if (i != null && soll && !laeuft) {
            try {
                app.startForegroundService(i)
                app.getSystemService(NotificationManager::class.java).cancel(MELDUNG_ID)
            } catch (e: Exception) {
                // Android 12+: aus dem Hintergrund oft verboten (ausser Akku-Optimierung aus).
                // Dann fragt eine Meldung; Tippen startet den Dienst (Ausnahme "Nutzer tippt").
                Log.w(TAG, "Dienst starten", e)
                startenErfragen(app, i)
            }
        } else if (i != null && !soll && laeuft) {
            try {
                app.stopService(i)
            } catch (e: Exception) {
                Log.w(TAG, "Dienst stoppen", e)
            }
            app.getSystemService(NotificationManager::class.java).cancel(MELDUNG_ID)
        } else if (!soll) {
            app.getSystemService(NotificationManager::class.java).cancel(MELDUNG_ID)
        }
        melden(app)
    }

    private fun startenErfragen(app: Context, i: Intent) {
        try {
            val nm = app.getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(
                NotificationChannel(MELDUNG_KANAL, "Zustellung", NotificationManager.IMPORTANCE_DEFAULT).apply {
                    description = "Wenn Meldungen über Google nicht ankommen, braucht die App ihre eigene Verbindung"
                }
            )
            val tippen = PendingIntent.getForegroundService(app, 4394, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val n = Notification.Builder(app, MELDUNG_KANAL)
                .setSmallIcon(app.applicationInfo.icon)
                .setContentTitle("Eigene Verbindung nötig")
                .setContentText("Meldungen kommen gerade nicht über Google. Tippen, um die eigene Verbindung zu starten.")
                .setContentIntent(tippen)
                .setAutoCancel(true)
                .build()
            nm.notify(MELDUNG_ID, n)
        } catch (e: Exception) {
            Log.w(TAG, "Meldung", e)
        }
    }

    // ── Stand an Dart ───────────────────────────────────────────────────

    fun zuhoeren(s: EventChannel.EventSink, c: Context) {
        synchronized(zuhoerer) { zuhoerer.add(s) }
        val st = stand(c)
        haupt.post { s.success(st) }
    }

    fun aufhoeren(s: EventChannel.EventSink?) {
        synchronized(zuhoerer) { if (s == null) zuhoerer.clear() else zuhoerer.remove(s) }
    }

    private fun melden(c: Context) {
        val st = stand(c)
        val alle = synchronized(zuhoerer) { zuhoerer.toList() }
        if (alle.isEmpty()) return
        haupt.post { alle.forEach { runCatching { it.success(st) } } }
    }

    /** Der Dienst der App ist an- oder ausgegangen (die App ruft das, damit Einstellungen stimmen). */
    fun dienstGeaendert(c: Context) = faden.execute { melden(c.applicationContext) }
}

/** Netz verfuegbar, 15-min-Wecker, Nachpruefen, Neustart, Update: pruefen und abgleichen. */
class ZustellwegEmpfang : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val a = intent.action
        if (a == Intent.ACTION_BOOT_COMPLETED || a == Intent.ACTION_MY_PACKAGE_REPLACED) {
            // Netz-Rueckruf und Wecker gelten nach Neustart/Update nicht mehr
            Zustellweg.anmeldenBeimSystem(context)
        } else if (a != Zustellweg.AKTION_PRUEFEN && a != Zustellweg.AKTION_NETZ) {
            return
        }
        val fertig = goAsync()
        Zustellweg.pruefen(context) { fertig.finish() }
    }
}
