// SPDX-License-Identifier: GPL-3.0-or-later
package ch.rosenweg4303.basis

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Kanaele zum Zustellweg (lib/src/zustellweg.dart), in jeder Flutter-Engine
 * (App, Vordergrund-Dienst, Hintergrund):
 *
 *  Methoden "ch.rosenweg4303.basis/zustellweg"
 *   - einrichten {dienst, broker, port}   Dienst-Klasse der App = Haken fuer "eigene Verbindung"
 *   - wunsch {an} / krise {aktiv} / fcm {ok}
 *   - abmelden, pruefen, stand -> Map
 *   - dienstGeaendert                      der Dienst der App lief an / hoerte auf
 *  Ereignisse "ch.rosenweg4303.basis/zustellweg_stand": Map bei jeder Aenderung
 */
class ZustellwegKanal(private val c: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val methoden = MethodChannel(messenger, KANAL).also { it.setMethodCallHandler(this) }
    private val ereignisse = EventChannel(messenger, KANAL_STAND).also { it.setStreamHandler(this) }
    private var senke: EventChannel.EventSink? = null

    init {
        // jede Engine (auch der Dienst der App) beobachtet das Netz, solange der Prozess lebt
        Zustellweg.anmeldenBeimSystem(c)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "einrichten" -> {
                val dienst = call.argument<String>("dienst") ?: return result.error("argument", "dienst fehlt", null)
                Zustellweg.einrichten(c, dienst, call.argument<String>("broker") ?: "mqtt.rosenweg4303.ch", call.argument<Int>("port") ?: 443)
                result.success(true)
            }
            "wunsch" -> {
                Zustellweg.setzen(c, "wunsch", call.argument<Boolean>("an") ?: false)
                result.success(true)
            }
            "krise" -> {
                Zustellweg.setzen(c, "krise", call.argument<Boolean>("aktiv") ?: false)
                result.success(true)
            }
            "fcm" -> {
                Zustellweg.setzen(c, "fcm_ok", call.argument<Boolean>("ok") ?: true)
                result.success(true)
            }
            "abmelden" -> {
                Zustellweg.abmelden(c)
                result.success(true)
            }
            "pruefen" -> {
                Zustellweg.pruefen(c)
                result.success(true)
            }
            "dienstGeaendert" -> {
                Zustellweg.dienstGeaendert(c)
                result.success(true)
            }
            "stand" -> Thread { // getRunningServices/Play-Dienste nicht auf dem Haupt-Faden
                val s = Zustellweg.stand(c)
                android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(s) }
            }.start()
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        senke = events
        Thread { Zustellweg.zuhoeren(events, c) }.start()
    }

    override fun onCancel(arguments: Any?) {
        senke?.let { Zustellweg.aufhoeren(it) }
        senke = null
    }

    fun abbauen() {
        onCancel(null)
        methoden.setMethodCallHandler(null)
        ereignisse.setStreamHandler(null)
    }

    companion object {
        const val KANAL = "ch.rosenweg4303.basis/zustellweg"
        const val KANAL_STAND = "ch.rosenweg4303.basis/zustellweg_stand"
    }
}
