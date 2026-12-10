package com.autoclicker.driver

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import org.json.JSONArray
import org.json.JSONObject

/** Main-thread state with a durable snapshot. Old tap counters never become confirmed orders. */
object AutoAcceptConfig {
    val DEFAULT_KEYWORDS = listOf("Accept", "Match", "Confirm", "Accept Ride", "ஏற்க", "ஏற்றுக்கொள்", "स्वीकार")
    private var loaded = false
    private var values = defaults()
    private val history = mutableListOf<Map<String, Any?>>()
    private var appContext: Context? = null
    var serviceConnected = false
    var failure: String? = null
    var revision = 0L; private set
    val isServiceActive get() = values["active"] == true
    val allowedPackages get() = (values["packages"] as List<*>).filterIsInstance<String>().toSet()
    val targetKeywords get() = (values["keywords"] as List<*>).filterIsInstance<String>()
    val targetViewIds get() = (values["viewIds"] as List<*>).filterIsInstance<String>()
    val requireOrderContext get() = values["requireOrderContext"] == true
    val minDelayMs get() = (values["minDelayMs"] as Number).toLong()
    val maxDelayMs get() = (values["maxDelayMs"] as Number).toLong()
    val minFare get() = (values["minFare"] as Number).toDouble()
    val acceptedCount get() = (values["count"] as Number).toLong()
    val isConfigured get() = values["configured"] == true
    val monitorOnly get() = values["monitorOnly"] != false
    val spokenAlerts get() = values["spokenAlerts"] == true
    val pauseUntilMs get() = (values["pauseUntilMs"] as Number).toLong()
    val stopAtMs get() = (values["stopAtMs"] as Number).toLong()
    private val numericRules = listOf("minFare", "maxFare", "maxPickupKm", "minTripKm", "maxTripKm", "expensePerKm")
    private val stringRules = listOf("requiredDestination", "excludedAreas", "jobType")

    private fun defaults(): MutableMap<String, Any?> = mutableMapOf(
        "packages" to emptyList<String>(), "keywords" to DEFAULT_KEYWORDS, "viewIds" to emptyList<String>(),
        "requireOrderContext" to true, "minDelayMs" to 0L, "maxDelayMs" to 0L, "minFare" to 0.0,
        "maxFare" to 0.0, "maxPickupKm" to 0.0, "minTripKm" to 0.0, "maxTripKm" to 0.0,
        "expensePerKm" to 0.0, "requiredDestination" to "", "excludedAreas" to "", "jobType" to "",
        "profiles" to emptyMap<String, Any>(), "perAppRules" to emptyMap<String, Any>(), "activeProfile" to "",
        "pauseUntilMs" to 0L, "stopAtMs" to 0L, "spokenAlerts" to false, "monitorOnly" to true,
        "active" to false, "configured" to false, "count" to 0L, "attemptedCount" to 0L, "unknownCount" to 0L)

    fun load(context: Context) {
        appContext = context.applicationContext
        if (loaded) return
        val prefs = context.getSharedPreferences("autoclicker_config", Context.MODE_PRIVATE)
        try {
            val saved = prefs.getString("stateV2", null)
            if (saved != null) values.putAll(jsonMap(JSONObject(saved))) else {
                fun oldList(key: String) = prefs.getString(key, "").orEmpty().split('\n').filter { it.isNotBlank() }
                values["packages"] = oldList("allowedPackages")
                values["keywords"] = oldList("targetKeywords").ifEmpty { DEFAULT_KEYWORDS }
                values["viewIds"] = oldList("targetViewIds")
                values["minFare"] = prefs.getFloat("minFare", 0f).toDouble()
                values["configured"] = prefs.getBoolean("configured", false)
            }
            // Process recreation always requires a deliberate new start.
            values["active"] = false
            val rows = JSONArray(prefs.getString("historyV2", "[]"))
            for (i in 0 until rows.length()) history.add(jsonMap(rows.getJSONObject(i)))
        } catch (_: Exception) {
            values = defaults()
            history.clear()
            failure = "Saved settings unreadable; review settings before starting"
        }
        loaded = true
    }

    fun snapshot(): Map<String, Any?> = values.toMap() + mapOf("serviceConnected" to serviceConnected, "health" to when {
        failure != null -> "failure: $failure"
        !serviceConnected -> "disconnected"
        !isServiceActive -> "stopped"
        pauseUntilMs > System.currentTimeMillis() -> "paused"
        monitorOnly -> "monitoring"
        else -> "automation_unverified"
    })

    fun save(context: Context, input: Map<*, *>) {
        load(context)
        val next = values.toMutableMap()
        for (key in numericRules) if (input.containsKey(key)) next[key] = validNumber(input[key], key)
        for (key in stringRules + "activeProfile") if (input.containsKey(key)) {
            require(input[key] is String) { "$key must be text" }; next[key] = (input[key] as String).trim()
        }
        for (key in listOf("packages", "keywords", "viewIds")) if (input.containsKey(key)) {
            val list = input[key] as? List<*> ?: error("$key must be a list")
            require(list.all { it is String }) { "$key must contain text" }
            next[key] = list.filterIsInstance<String>().map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        }
        for (key in listOf("requireOrderContext", "monitorOnly", "spokenAlerts")) if (input.containsKey(key)) {
            require(input[key] is Boolean) { "$key must be boolean" }; next[key] = input[key]
        }
        for (key in listOf("minDelayMs", "maxDelayMs", "pauseUntilMs", "stopAtMs")) if (input.containsKey(key)) {
            val number = validNumber(input[key], key)
            require(number <= if (key.endsWith("DelayMs")) 60_000.0 else 9_007_199_254_740_991.0) { "$key out of range" }
            next[key] = number.toLong()
        }
        require((next["minDelayMs"] as Number).toLong() <= (next["maxDelayMs"] as Number).toLong()) { "Minimum delay exceeds maximum delay" }
        for (key in listOf("profiles", "perAppRules")) if (input.containsKey(key)) {
            val maps = input[key] as? Map<*, *> ?: error("$key must be a map")
            val clean = mutableMapOf<String, Any?>()
            maps.forEach { (name, raw) ->
                require(name is String && name.isNotBlank() && raw is Map<*, *>) { "Invalid $key entry" }
                val rule = mutableMapOf<String, Any?>()
                raw.forEach { (field, value) ->
                    require(field in numericRules || field in stringRules) { "Unknown rule $field" }
                    if (field in numericRules) rule[field as String] = validNumber(value, field)
                    else { require(value is String) { "$field must be text" }; rule[field as String] = value.trim() }
                }
                clean[name] = rule
            }
            next[key] = clean
        }
        val profile = next["activeProfile"] as String
        require(profile.isEmpty() || (next["profiles"] as Map<*, *>).containsKey(profile)) { "Active profile does not exist" }
        next["configured"] = true
        persist(next)
        values = next
        revision++
        AutoAcceptAccessibilityService.instance?.configurationChanged()
        emitStatus()
    }

    private fun validNumber(value: Any?, key: String): Double {
        val number = (value as? Number)?.toDouble() ?: error("$key must be numeric")
        require(number.isFinite() && number >= 0) { "$key must be finite and nonnegative" }
        return number
    }

    fun setActive(context: Context, active: Boolean) {
        load(context)
        require(!active || serviceConnected) { "Accessibility service disconnected; enable it in Settings" }
        require(!active || allowedPackages.isNotEmpty()) { "Select at least one driver app" }
        val next = values.toMutableMap()
        next["active"] = active
        if (active) {
            next["pauseUntilMs"] = 0L
            if (stopAtMs <= System.currentTimeMillis()) next["stopAtMs"] = 0L
        }
        persist(next)
        values = next
        revision++
        AutoAcceptAccessibilityService.instance?.configurationChanged()
        emitStatus()
    }

    fun tick(context: Context, now: Long = System.currentTimeMillis()) {
        if (isServiceActive && stopAtMs > 0 && now >= stopAtMs) setActive(context, false)
        if (pauseUntilMs > 0 && now >= pauseUntilMs) save(context, mapOf("pauseUntilMs" to 0L))
    }
    fun running(now: Long = System.currentTimeMillis()) = isServiceActive && serviceConnected &&
        pauseUntilMs <= now && (stopAtMs == 0L || now < stopAtMs)
    fun rules(packageName: String) = OfferRules.resolve(values, packageName)
    fun getHistory(): List<Map<String, Any?>> = history.map { it.toMap() }.reversed()
    fun clearHistory() {
        check(appContext!!.getSharedPreferences("autoclicker_config", Context.MODE_PRIVATE).edit().putString("historyV2", "[]").commit()) { "Could not clear history" }
        history.clear()
    }
    fun record(offer: Offer, decision: OfferDecision, state: String, reason: String = decision.reason) {
        val now = System.currentTimeMillis()
        val row = mapOf("id" to java.util.UUID.randomUUID().toString(), "timestamp" to now,
            "package" to offer.packageName, "fare" to offer.fare, "pickupKm" to offer.pickupKm,
            "tripKm" to offer.tripKm, "pickupMinutes" to offer.pickupMinutes, "tripMinutes" to offer.tripMinutes,
            "decision" to state, "reason" to reason, "grossPerKm" to decision.grossPerKm,
            "grossPerHour" to decision.grossPerHour, "estimatedCost" to decision.estimatedCost)
        val next = values.toMutableMap()
        if (state == "attempted") {
            next["attemptedCount"] = (values["attemptedCount"] as Number).toLong() + 1
            // A tap is unresolved immediately; neither successful ACTION_CLICK nor disappearance confirms it.
            next["unknownCount"] = (values["unknownCount"] as Number).toLong() + 1
        }
        val nextHistory = (history + row).takeLast(500)
        persist(next, nextHistory)
        values = next
        history.clear(); history.addAll(nextHistory)
        AutoAcceptEventBus.emit(mapOf("type" to "decision", "decision" to row))
        emitStatus()
    }
    private fun persist(next: Map<String, Any?>, rows: List<Map<String, Any?>> = history) {
        check(appContext!!.getSharedPreferences("autoclicker_config", Context.MODE_PRIVATE).edit()
            .putString("stateV2", JSONObject(next).toString()).putString("historyV2", JSONArray(rows).toString()).commit()) { "Could not persist settings/history" }
    }
    fun emitStatus() = AutoAcceptEventBus.emit(snapshot() + mapOf("type" to "status"))
    private fun jsonMap(json: JSONObject): Map<String, Any?> = json.keys().asSequence().associateWith { key -> decode(json.get(key)) }
    private fun decode(value: Any?): Any? = when (value) {
        JSONObject.NULL -> null
        is JSONObject -> jsonMap(value)
        is JSONArray -> (0 until value.length()).map { decode(value.get(it)) }
        else -> value
    }
}

object AutoAcceptEventBus {
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var overlay: (() -> Unit)? = null
    fun setEventSink(value: EventChannel.EventSink?) { sink = value }
    fun setOverlayListener(value: (() -> Unit)?) { overlay = value }
    fun emit(payload: Map<String, Any?>) { main.post {
        try { sink?.success(payload) } catch (_: Exception) { }
        try { overlay?.invoke() } catch (_: Exception) { }
    } }
}

object PopupSimulator {
    fun evaluate(packageName: String?, texts: List<String>): OfferDecision {
        if (packageName !in AutoAcceptConfig.allowedPackages) return OfferDecision(false, "App is not selected")
        if (texts.none { text -> AutoAcceptConfig.targetKeywords.any { it.equals(text.trim(), true) } })
            return OfferDecision(false, "No matching accept button")
        val offer = OfferParser.parse(packageName!!, texts)
        if (offer.fare == null || (offer.pickupKm == null && offer.tripKm == null && offer.pickup == null && offer.destination == null))
            return OfferDecision(false, "Missing labelled fare or same-card offer context")
        return OfferRules.evaluate(offer, AutoAcceptConfig.rules(packageName))
    }
}
