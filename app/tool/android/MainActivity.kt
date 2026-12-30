package com.besnikbegunca.gjithcka

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var kanali: MethodChannel? = null
    private var pret: MethodChannel.Result? = null
    private var prekja: Map<String, Any>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        lexoPrekjen(intent)
        kanali = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gjithcka/njoftimet").apply {
            setMethodCallHandler { c, r ->
                when (c.method) {
                    "gjendja" -> r.success(gjendja())
                    "lejo" -> lejo(r)
                    "token" -> r.success(null) // Android i kontrollon vetë njoftimet, pa Firebase.
                    "prekja" -> { r.success(prekja); prekja = null }
                    "cilesimet" -> {
                        startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        r.success(null)
                    }
                    "ndiq" -> { Njoftimet.ruaj(applicationContext, c.arguments as String); r.success(null) }
                    "porosia" -> { Njoftimet.karta(applicationContext, c.arguments as String?); r.success(null) }
                    "kerkesat" -> r.success(null)
                    else -> r.notImplemented()
                }
            }
        }
    }

    private fun gjendja(): String = when {
        Njoftimet.lejuar(this) -> "lejuar"
        Build.VERSION.SDK_INT >= 33 && !Njoftimet.ruajtja(this).getBoolean("pyetur", false) -> "papyetur"
        else -> "ndaluar"
    }

    private fun lejo(r: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            r.success(gjendja())
            return
        }
        pret?.success("ndaluar")
        pret = r
        Njoftimet.ruajtja(this).edit().putBoolean("pyetur", true).apply()
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 71)
    }

    override fun onRequestPermissionsResult(kodi: Int, lejet: Array<out String>, pergjigjet: IntArray) {
        super.onRequestPermissionsResult(kodi, lejet, pergjigjet)
        if (kodi == 71) { pret?.success(gjendja()); pret = null }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (lexoPrekjen(intent)) kanali?.invokeMethod("prekje", null)
    }

    private fun lexoPrekjen(i: Intent?): Boolean {
        val lloji = i?.getStringExtra("lloji") ?: return false
        prekja = mapOf("lloji" to lloji, "nr" to i.getIntExtra("nr", 0))
        i.removeExtra("lloji")
        return true
    }
}
