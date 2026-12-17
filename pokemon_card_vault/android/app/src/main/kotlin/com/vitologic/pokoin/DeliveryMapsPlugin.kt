package com.vitologic.pokoin

import android.content.Context
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executors

/** Postal lookups only, without GPS permission or persisting address data. */
class DeliveryMapsPlugin(private val context: Context) : MethodChannel.MethodCallHandler {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    @Suppress("DEPRECATION")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "configured") {
            val info = context.packageManager.getApplicationInfo(context.packageName, PackageManager.GET_META_DATA)
            result.success(!info.metaData?.getString("com.google.android.geo.API_KEY").isNullOrBlank())
            return
        }
        if (call.method != "locate" && call.method != "reverse") {
            result.notImplemented()
            return
        }
        val query = call.argument<String>("query")
        val lat = call.argument<Number>("latitude")?.toDouble()
        val lng = call.argument<Number>("longitude")?.toDouble()
        worker.execute {
            try {
                check(Geocoder.isPresent())
                val geocoder = Geocoder(context, Locale.getDefault())
                val addresses = if (call.method == "locate") {
                    require(!query.isNullOrBlank())
                    geocoder.getFromLocationName(query, 1)
                } else {
                    require(lat != null && lng != null && lat.isFinite() && lng.isFinite())
                    require(lat in -90.0..90.0 && lng in -180.0..180.0)
                    geocoder.getFromLocation(lat, lng, 1)
                }
                val data = addresses?.firstOrNull()?.let { postal(it) }
                main.post { result.success(data) }
            } catch (_: Exception) {
                main.post { result.error("geocoder_unavailable", "Postal lookup unavailable", null) }
            }
        }
    }

    private fun postal(a: Address): Map<String, Any> = mapOf(
        "latitude" to a.latitude, "longitude" to a.longitude,
        "addressLine1" to listOfNotNull(a.thoroughfare, a.subThoroughfare).joinToString(" "),
        "postalCode" to (a.postalCode ?: ""),
        "city" to (a.locality ?: a.subAdminArea ?: ""),
        "countryCode" to (a.countryCode ?: "")
    )

    fun close() { worker.shutdownNow() }
}
