package app.paisabook.paisabook

import android.Manifest.permission.ACCESS_COARSE_LOCATION
import android.Manifest.permission.ACCESS_FINE_LOCATION
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Tells the app where the phone is, for as long as it listens. Every source of the phone is
 * asked, because satellites are exact but slow, and networks are quick but less exact. The app
 * chooses the best. Also asks the owner of the phone whether it may.
 */
class PlaceReader(private val activity: Activity) :
    EventChannel.StreamHandler,
    MethodChannel.MethodCallHandler,
    LocationListener {
    private val locations = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private val memory = activity.getSharedPreferences("place", Context.MODE_PRIVATE)
    private var app: EventChannel.EventSink? = null

    /** Waits for the owner to answer. */
    private var question: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "state" -> result.success(state())
            "ask" -> {
                question?.success(state())
                question = result
                askOwner()
            }
            "wasExplained" -> result.success(memory.getBoolean(EXPLAINED, false))
            "rememberExplained" -> {
                memory.edit().putBoolean(EXPLAINED, true).apply()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** The phone itself does not tell “never asked” from “never again”, so this remembers it. */
    private fun state() = when {
        isAllowed() -> "granted"
        memory.getBoolean(ASKED, false) -> "denied"
        else -> "notAsked"
    }

    private fun askOwner() {
        memory.edit().putBoolean(ASKED, true).apply()
        activity.requestPermissions(arrayOf(ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION), ASK_FOR_PLACE)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        app = events
        if (isAllowed()) start() else askOwner()
    }

    override fun onCancel(arguments: Any?) {
        app = null
        locations.removeUpdates(this)
    }

    /** The owner of the phone has answered. */
    fun onAnswer(requestCode: Int) {
        if (requestCode != ASK_FOR_PLACE) return
        question?.success(state())
        question = null
        if (app == null) return
        if (isAllowed()) start() else app?.error("denied", null, null)
    }

    private fun isAllowed() = listOf(ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION).any {
        activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    private fun start() {
        for (source in locations.allProviders - LocationManager.PASSIVE_PROVIDER) {
            try {
                locations.getLastKnownLocation(source)?.let(::onLocationChanged)
                locations.requestLocationUpdates(source, EVERY_MS, 0f, this, Looper.getMainLooper())
            } catch (_: SecurityException) {
                // This source needs the exact location, and only the rough one is allowed.
            }
        }
        tellWhenOff()
    }

    private fun tellWhenOff() {
        val sources = locations.getProviders(true) - LocationManager.PASSIVE_PROVIDER
        if (sources.isEmpty()) app?.error("off", null, null)
    }

    override fun onLocationChanged(location: Location) {
        if (!location.hasAccuracy()) return
        val age = (SystemClock.elapsedRealtimeNanos() - location.elapsedRealtimeNanos) / 1_000_000
        if (age > OLDEST_MS) return
        app?.success(
            mapOf(
                "lat" to location.latitude,
                "lng" to location.longitude,
                "accuracy" to location.accuracy.toDouble(),
                "age_ms" to age.toInt(),
            ),
        )
    }

    // Older phones call these three even though they have nothing to do.
    override fun onProviderEnabled(provider: String) = Unit

    override fun onProviderDisabled(provider: String) = tellWhenOff()

    @Deprecated("Only called before Android 10")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit

    private companion object {
        const val ASK_FOR_PLACE = 7302
        const val ASKED = "asked"
        const val EXPLAINED = "explained"
        const val EVERY_MS = 1000L
        const val OLDEST_MS = 15_000L
    }
}
