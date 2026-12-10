package com.autoclicker.driver

import java.util.Locale

data class Offer(
    val packageName: String, val identity: String, val fare: Double?,
    val pickupKm: Double?, val tripKm: Double?, val pickupMinutes: Double?,
    val tripMinutes: Double?, val pickup: String?, val destination: String?,
    val jobType: String?, val parser: String, val automationSupported: Boolean = false,
    val ambiguous: Boolean = false
)

data class OfferDecision(val eligible: Boolean, val reason: String,
    val grossPerKm: Double? = null, val grossPerHour: Double? = null,
    val estimatedCost: Double? = null)

/** Label candidates only. No app/version has verified field or confirmation evidence yet. */
object OfferParser {
    private val candidates = mapOf("com.ubercab.driver" to "Uber", "com.olacabs.oladriver" to "Ola",
        "com.rapido.rider" to "Rapido")
    private val number = "([0-9]+(?:,[0-9]{3})*(?:\\.[0-9]+)?)"
    private fun numeric(lines: List<String>, labels: String, suffix: String): Pair<Double?, Boolean> {
        val pattern = Regex("^(?:$labels)\\s*:?\\s*$number\\s*($suffix)$", RegexOption.IGNORE_CASE)
        val relevant = Regex("^(?:$labels)(?:\\s|:|$)", RegexOption.IGNORE_CASE)
        val fields = lines.filter { relevant.containsMatchIn(it) }
        val values = fields.map { field ->
            val match = pattern.matchEntire(field)
            val value = match?.groupValues?.get(1)?.replace(",", "")?.toDoubleOrNull()
            if (match?.groupValues?.get(2)?.lowercase(Locale.ROOT) in listOf("m", "metres", "meters")) value?.div(1000) else value
        }
        val valid = values.filterNotNull().filter { it.isFinite() && it >= 0 }
        return Pair(valid.singleOrNull(), fields.size > 1 || valid.size != fields.size)
    }

    fun parse(packageName: String, texts: List<String>): Offer {
        val raw = texts.flatMap { it.lines() }.map { it.trim() }.filter { it.isNotEmpty() }
        val standalone = Regex("^(?:fare|offer fare|trip fare|pickup distance|trip distance|pickup time|pickup eta|trip time|trip duration|pickup|destination|dropoff|drop-off|job type)\\s*:?$", RegexOption.IGNORE_CASE)
        val numericLabel = Regex("^(?:fare|offer fare|trip fare|pickup distance|trip distance|pickup time|pickup eta|trip time|trip duration)$", RegexOption.IGNORE_CASE)
        val numericValue = Regex("^(?:₹|INR|Rs\\.?)?\\s*[0-9]", RegexOption.IGNORE_CASE)
        val control = Regex("^(?:accept|decline|reject|skip|ok|okay|cancel|confirm|dismiss|close|done|next|later|start|stop|pause|resume|go online|go offline)\\b", RegexOption.IGNORE_CASE)
        // Merge a bare label only with a line that can plausibly be its value.
        // Blindly joining the next line lets a control label ("Accept") become a
        // destination, which would bypass excluded-area rules.
        fun mergeable(label: String, next: String): Boolean {
            val value = next.trim()
            if (value.isEmpty() || standalone.matches(value) || value.contains(':') || control.containsMatchIn(value)) return false
            return if (numericLabel.matches(label.trim())) numericValue.containsMatchIn(value)
                else !numericValue.containsMatchIn(value) && value.length <= 120
        }
        val lines = mutableListOf<String>()
        var index = 0
        while (index < raw.size) {
            val line = raw[index++]
            if (standalone.matches(line) && index < raw.size && mergeable(line, raw[index]))
                lines.add(line.trimEnd(':', ' ') + ": " + raw[index++])
            else lines.add(line)
        }
        val fareLines = lines.filter { Regex("^(?:fare|offer fare|trip fare)\\b", RegexOption.IGNORE_CASE).containsMatchIn(it) }
        val farePattern = Regex("^(?:fare|offer fare|trip fare)\\s*:?\\s*(?:₹|INR|Rs\\.?)\\s*$number$", RegexOption.IGNORE_CASE)
        val fares = fareLines.map { farePattern.matchEntire(it)?.groupValues?.get(1)?.replace(",", "")?.toDoubleOrNull() }
        val fare = fares.singleOrNull()?.takeIf { it.isFinite() && it >= 0 }
        val pickupKm = numeric(lines, "pickup distance", "km|m|metres|meters")
        val tripKm = numeric(lines, "trip distance", "km|m|metres|meters")
        val pickupMinutes = numeric(lines, "pickup time|pickup eta", "min|mins|minutes")
        val tripMinutes = numeric(lines, "trip time|trip duration", "min|mins|minutes")
        fun label(name: String): String? {
            val found = lines.mapNotNull { Regex("^(?:$name)\\s*:\\s*(.+)$", RegexOption.IGNORE_CASE).matchEntire(it)?.groupValues?.get(1) }
            return found.singleOrNull()?.trim()?.takeIf { it.isNotEmpty() }
        }
        // Full normalized card content avoids joining two different same-price offers.
        val identity = packageName + "|" + lines.joinToString("\u001f") { it.lowercase(Locale.ROOT) }
        return Offer(packageName, identity, fare, pickupKm.first, tripKm.first, pickupMinutes.first,
            tripMinutes.first, label("pickup"), label("destination|dropoff|drop-off"), label("job type"),
            "${candidates[packageName] ?: "Generic"} labelled candidate (unverified)",
            automationSupported = packageName in candidates, ambiguous = fareLines.size > 1 || (fareLines.isNotEmpty() && fare == null) ||
                listOf(pickupKm, tripKm, pickupMinutes, tripMinutes).any { it.second })
    }
}

object OfferRules {
    fun resolve(config: Map<String, Any?>, packageName: String): Map<String, Any?> {
        val result = config.toMutableMap()
        val profiles = config["profiles"] as? Map<*, *>
        val profile = profiles?.get(config["activeProfile"]) as? Map<*, *>
        val app = (config["perAppRules"] as? Map<*, *>)?.get(packageName) as? Map<*, *>
        for (layer in listOf(profile, app)) layer?.forEach { (key, value) -> if (key is String) result[key] = value }
        return result
    }

    fun evaluate(offer: Offer, rules: Map<String, Any?>): OfferDecision {
        fun limit(key: String) = (rules[key] as? Number)?.toDouble() ?: 0.0
        fun text(key: String) = (rules[key] as? String)?.trim().orEmpty()
        val distance = if (offer.pickupKm != null && offer.tripKm != null) offer.pickupKm + offer.tripKm else null
        val minutes = if (offer.pickupMinutes != null && offer.tripMinutes != null) offer.pickupMinutes + offer.tripMinutes else null
        fun decision(ok: Boolean, reason: String) = OfferDecision(ok, reason,
            if (offer.fare != null && distance != null && distance > 0) offer.fare / distance else null,
            if (offer.fare != null && minutes != null && minutes > 0) offer.fare * 60 / minutes else null,
            distance?.let { it * limit("expensePerKm") })
        if (offer.ambiguous) return decision(false, "Ambiguous or malformed labelled offer fields")
        if (offer.fare == null) return decision(false, "Missing labelled offer fare; manual review required")
        for ((key, value, minimum) in listOf(Triple("minFare", offer.fare, true), Triple("maxFare", offer.fare, false),
            Triple("maxPickupKm", offer.pickupKm, false), Triple("minTripKm", offer.tripKm, true), Triple("maxTripKm", offer.tripKm, false))) {
            val threshold = limit(key)
            if (!threshold.isFinite() || threshold < 0) return decision(false, "Invalid $key rule")
            if (threshold == 0.0) continue
            if (value == null) return decision(false, "Missing $key source data")
            if ((minimum && value < threshold) || (!minimum && value > threshold))
                return decision(false, "$key: $value ${if (minimum) "below" else "exceeds"} $threshold")
        }
        val destination = text("requiredDestination")
        if (destination.isNotEmpty() && offer.destination?.contains(destination, true) != true)
            return decision(false, "Destination missing or does not match required area")
        val job = text("jobType")
        if (job.isNotEmpty() && !job.equals(offer.jobType, true)) return decision(false, "Job type missing or does not match")
        val excluded = text("excludedAreas").split(',', '\n').map { it.trim() }.filter { it.isNotEmpty() }
        if (excluded.isNotEmpty()) {
            if (offer.pickup == null || offer.destination == null) return decision(false, "Missing labelled pickup or destination for excluded areas")
            if (excluded.any { offer.pickup.contains(it, true) || offer.destination.contains(it, true) })
                return decision(false, "Pickup or destination matches excluded area")
        }
        return decision(true, "All active rules pass; ${offer.parser}")
    }
}

/** One claim per observed identity; cancel invalidates delayed work without accepting anything. */
class OfferSession {
    private var generation = 0L
    private val attempted = mutableSetOf<String>()
    private val confirmed = mutableSetOf<String>()
    var attemptedCount = 0; private set
    val confirmedCount get() = confirmed.size
    val unknownCount get() = attemptedCount - confirmedCount
    fun token() = generation
    fun cancel() { generation++ }
    fun claim(token: Long, expected: Offer, current: Offer, active: Boolean, monitorOnly: Boolean, eligible: Boolean): Boolean {
        if (token != generation || !active || monitorOnly || !eligible || !current.automationSupported ||
            expected.identity != current.identity || !attempted.add(current.identity)) return false
        attemptedCount++
        return true
    }
    // Only a future verified app-specific confirmation adapter may supply reliable evidence.
    fun confirm(identity: String, reliableEvidence: Boolean): Boolean =
        reliableEvidence && identity in attempted && confirmed.add(identity)
}

