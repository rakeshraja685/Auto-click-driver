package com.autoclicker.driver

import org.junit.Assert.*
import org.junit.Test

class OfferEngineTest {
    private val pkg = "com.ubercab.driver"
    private fun offer(vararg extra: String) = OfferParser.parse(pkg, listOf("Fare: INR 150", *extra))

    @Test fun rupeeFareAndIncentiveAreSeparate() {
        val parsed = OfferParser.parse(pkg, listOf("Fare: ₹70", "Incentive: ₹500", "Pickup distance: 2 km"))
        assertEquals(70.0, parsed.fare!!, 0.0)
        assertFalse(OfferRules.evaluate(parsed, mapOf("minFare" to 100)).eligible)
    }

    @Test fun labelledMetresAndSplitAccessibilityFields() {
        val parsed = OfferParser.parse(pkg, listOf("Fare", "INR 150", "Pickup distance", "500 m", "Trip distance: 8 km"))
        assertEquals(150.0, parsed.fare!!, 0.0)
        assertEquals(0.5, parsed.pickupKm!!, 0.0)
        assertEquals(8.0, parsed.tripKm!!, 0.0)
    }

    @Test fun bareLabelsDoNotSwallowControlsOrOtherFields() {
        val control = OfferParser.parse(pkg, listOf("Fare: INR 300", "Destination", "Accept"))
        assertNull(control.destination)
        assertFalse(OfferRules.evaluate(control, mapOf("excludedAreas" to "Airport")).eligible)

        val otherField = OfferParser.parse(pkg, listOf("Fare: INR 300", "Pickup", "Destination: Airport"))
        assertNull(otherField.pickup)
        assertEquals("Airport", otherField.destination)

        val numeric = OfferParser.parse(pkg, listOf("Fare: INR 300", "Destination", "12 min"))
        assertNull(numeric.destination)
    }

    @Test fun distanceLimitsAreIndependentAndInclusive() {
        val parsed = offer("Pickup distance: 2 km", "Trip distance: 8 km")
        assertTrue(OfferRules.evaluate(parsed, mapOf("maxPickupKm" to 2, "minTripKm" to 8, "maxTripKm" to 8)).eligible)
        for (rules in listOf(mapOf("maxPickupKm" to 1.99), mapOf("minTripKm" to 8.01), mapOf("maxTripKm" to 7.99)))
            assertFalse(rules.toString(), OfferRules.evaluate(parsed, rules).eligible)
        assertFalse(OfferRules.evaluate(offer("Trip distance: 1 km"), mapOf("maxPickupKm" to 2)).eligible)
        assertFalse(OfferRules.evaluate(offer("Pickup distance: 1 km"), mapOf("maxTripKm" to 10)).eligible)
    }

    @Test fun missingMalformedAndAmbiguousDataBlock() {
        for (texts in listOf(
            listOf("Accept", "₹150 • 2 km"),
            listOf("Fare: INR 150", "Fare: INR 200"),
            listOf("Fare: INR 150", "Pickup distance: 1 km", "Pickup distance: 2 km"),
            listOf("Fare: INR 150", "Pickup distance: -1 km"),
            listOf("Fare: INR 150", "Pickup distance: 2 bananas")
        )) assertFalse(texts.toString(), OfferRules.evaluate(OfferParser.parse(pkg, texts), mapOf("maxPickupKm" to 3)).eligible)
    }

    @Test fun fareRangeBoundariesAndInvalidLimits() {
        val parsed = offer("Pickup distance: 2 km")
        assertTrue(OfferRules.evaluate(parsed, mapOf("minFare" to 150, "maxFare" to 150)).eligible)
        assertFalse(OfferRules.evaluate(parsed, mapOf("minFare" to 151)).eligible)
        assertFalse(OfferRules.evaluate(parsed, mapOf("maxFare" to 149)).eligible)
        for (value in listOf(-1.0, Double.NaN, Double.POSITIVE_INFINITY))
            assertFalse(OfferRules.evaluate(parsed, mapOf("maxPickupKm" to value)).eligible)
    }

    @Test fun profileThenAppOverridePrecedence() {
        val config = mapOf("maxPickupKm" to 10, "minFare" to 50, "activeProfile" to "near",
            "profiles" to mapOf("near" to mapOf("maxPickupKm" to 3)),
            "perAppRules" to mapOf(pkg to mapOf("maxPickupKm" to 1)))
        assertEquals(1, OfferRules.resolve(config, pkg)["maxPickupKm"])
        assertEquals(3, OfferRules.resolve(config, "another.app")["maxPickupKm"])
        assertEquals(50, OfferRules.resolve(config, pkg)["minFare"])
    }

    @Test fun destinationAliasesJobTypeAndExclusions() {
        for (label in listOf("Destination", "Dropoff", "Drop-off")) {
            val parsed = offer("Pickup: Park Street", "$label: Airport", "Job type: Ride")
            assertEquals("Airport", parsed.destination)
            assertTrue(OfferRules.evaluate(parsed, mapOf("requiredDestination" to "airport", "jobType" to "ride")).eligible)
            assertFalse(OfferRules.evaluate(parsed, mapOf("excludedAreas" to "Park, Harbour")).eligible)
        }
        assertFalse(OfferRules.evaluate(offer(), mapOf("requiredDestination" to "Airport")).eligible)
        assertFalse(OfferRules.evaluate(offer(), mapOf("excludedAreas" to "Park")).eligible)
        assertFalse(OfferRules.evaluate(offer(), mapOf("jobType" to "Ride")).eligible)
    }

    @Test fun estimatesUseBothDistancesAndDurations() {
        val result = OfferRules.evaluate(offer("Pickup distance: 2 km", "Trip distance: 8 km",
            "Pickup time: 10 min", "Trip time: 20 min"), mapOf("expensePerKm" to 4))
        assertEquals(15.0, result.grossPerKm!!, 0.0)
        assertEquals(300.0, result.grossPerHour!!, 0.0)
        assertEquals(40.0, result.estimatedCost!!, 0.0)
        assertNull(OfferRules.evaluate(offer("Trip distance: 8 km"), emptyMap()).grossPerKm)
    }

    @Test fun cancellationMonitorStaleAndDuplicateClaimsNeverTap() {
        val parsed = offer("Pickup distance: 1 km")
        val session = OfferSession()
        val token = session.token()
        assertFalse(session.claim(token, parsed, parsed, true, true, true))
        assertFalse(session.claim(token, parsed, parsed, false, false, true))
        assertFalse(session.claim(token, parsed, parsed, true, false, false))
        assertFalse(session.claim(token, parsed, offer("Pickup distance: 2 km"), true, false, true))
        session.cancel()
        assertFalse(session.claim(token, parsed, parsed, true, false, true))
        assertTrue(session.claim(session.token(), parsed, parsed, true, false, true))
        assertFalse(session.claim(session.token(), parsed, parsed, true, false, true))
        assertEquals(1, session.unknownCount)
        assertFalse(session.confirm(parsed.identity, false))
        assertEquals(0, session.confirmedCount)
        assertTrue(session.confirm(parsed.identity, true))
        assertEquals(0, session.unknownCount)
    }
}
