package com.autoclicker.driver

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import kotlin.random.Random

/** Fresh-node, same-card pipeline. All Android state and actions are serialized on the main thread. */
class AutoAcceptAccessibilityService : AccessibilityService() {
    companion object {
        var instance: AutoAcceptAccessibilityService? = null; private set
    }
    private val handler = Handler(Looper.getMainLooper())
    private val session = OfferSession()
    private var scheduled = false
    private var pending: Runnable? = null
    private var speech: TextToSpeech? = null
    private var speechReady = false
    private val observed = LinkedHashSet<String>()
    private val scan = Runnable { scheduled = false; processScreen() }
    private val timer = object : Runnable {
        override fun run() {
            safe { AutoAcceptConfig.tick(this@AutoAcceptAccessibilityService) }
            handler.postDelayed(this, 1000)
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        AutoAcceptConfig.load(this)
        instance = this
        AutoAcceptConfig.serviceConnected = true
        AutoAcceptConfig.failure = null
        configurationChanged()
        handler.post(timer)
        AutoAcceptConfig.emitStatus()
    }
    override fun onInterrupt() { disconnect("Accessibility service interrupted") }
    override fun onUnbind(intent: Intent?): Boolean { disconnect(null); return super.onUnbind(intent) }
    override fun onDestroy() {
        disconnect(null)
        speech?.stop(); speech?.shutdown(); speech = null
        super.onDestroy()
    }
    private fun disconnect(reason: String?) {
        handler.removeCallbacksAndMessages(null)
        pending = null; scheduled = false; session.cancel()
        instance = null
        AutoAcceptConfig.serviceConnected = false
        AutoAcceptConfig.failure = reason
        safe { AutoAcceptConfig.setActive(this, false) }
        AutoAcceptConfig.emitStatus()
    }
    fun configurationChanged() {
        pending?.let { handler.removeCallbacks(it) }; pending = null
        session.cancel()
        observed.clear()
        if (!AutoAcceptConfig.spokenAlerts) { speech?.stop() }
        else if (speech == null) speech = TextToSpeech(this) { speechReady = it == TextToSpeech.SUCCESS }
        if (!scheduled) { scheduled = true; handler.postDelayed(scan, 120) }
    }
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || !AutoAcceptConfig.running()) return
        val pkg = event.packageName?.toString()
        if (pkg != null && pkg !in AutoAcceptConfig.allowedPackages) {
            pending?.let { handler.removeCallbacks(it) }; pending = null; session.cancel()
            return
        }
        if (!scheduled) { scheduled = true; handler.postDelayed(scan, 120) }
    }
    private fun safe(block: () -> Unit) {
        try { block() } catch (error: Exception) {
            session.cancel()
            pending?.let { handler.removeCallbacks(it) }; pending = null
            AutoAcceptConfig.failure = error.message ?: "Native engine failure"
            // Health failure gates further actions until the service reconnects.
            AutoAcceptConfig.emitStatus()
        }
    }
    private data class Card(val offer: Offer, val target: AccessibilityNodeInfo)

    private fun processScreen() = safe {
        if (!AutoAcceptConfig.running() || AutoAcceptConfig.failure != null) return@safe
        inspect { card ->
            val decision = OfferRules.evaluate(card.offer, AutoAcceptConfig.rules(card.offer.packageName))
            val key = card.offer.identity + decision.reason
            if (observed.add(key)) {
                if (observed.size > 500) observed.remove(observed.first())
                AutoAcceptConfig.record(card.offer, decision, if (decision.eligible) "would_accept" else "would_skip")
                if (AutoAcceptConfig.spokenAlerts && speechReady) speech?.speak(
                    if (decision.eligible) "Offer meets your rules" else "Offer skipped. ${decision.reason}",
                    TextToSpeech.QUEUE_FLUSH, null, key.hashCode().toString())
            }
            if (!decision.eligible || AutoAcceptConfig.monitorOnly || !card.offer.automationSupported || pending != null) return@inspect
            val expected = card.offer
            val token = session.token()
            val revision = AutoAcceptConfig.revision
            val work = Runnable {
                pending = null
                safe {
                    if (revision != AutoAcceptConfig.revision || !AutoAcceptConfig.running() || AutoAcceptConfig.failure != null) return@safe
                    inspect { fresh ->
                        val checked = OfferRules.evaluate(fresh.offer, AutoAcceptConfig.rules(fresh.offer.packageName))
                        if (!session.claim(token, expected, fresh.offer, AutoAcceptConfig.running(), AutoAcceptConfig.monitorOnly, checked.eligible)) return@inspect
                        // Persist unresolved attempt before issuing the action; never retry this identity automatically.
                        AutoAcceptConfig.record(fresh.offer, checked, "attempted", "Attempting accessibility action; acceptance unconfirmed")
                        val dispatched = fresh.target.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                        AutoAcceptConfig.record(fresh.offer, checked, "unknown", if (dispatched)
                            "Action dispatched; no reliable platform acceptance confirmation" else "Action failed; acceptance unknown")
                    }
                }
            }
            pending = work
            val min = AutoAcceptConfig.minDelayMs
            val max = AutoAcceptConfig.maxDelayMs
            handler.postDelayed(work, if (max > min) Random.nextLong(min, max + 1) else min)
        }
    }

    /** Only immediate card containers qualify. Never climb to an arbitrary window-wide ancestor. */
    @Suppress("DEPRECATION")
    private fun inspect(consume: (Card) -> Unit) {
        val nodes = mutableListOf<AccessibilityNodeInfo>()
        val parents = mutableMapOf<AccessibilityNodeInfo, AccessibilityNodeInfo>()
        try {
            val root = rootInActiveWindow ?: return
            nodes.add(root)
            val pkg = root.packageName?.toString() ?: return
            if (pkg !in AutoAcceptConfig.allowedPackages || pkg == packageName || pkg == "com.android.systemui") return
            val scanned = BoundedTreeScan.scan(root,
                childCount = { it.childCount },
                child = { node, index -> node.getChild(index) })
            // Copy every acquired node first so the finally block recycles them
            // even when the scan was truncated.
            for (entry in scanned.entries) {
                if (entry.value !== root) nodes.add(entry.value)
                entry.parent?.let { parents[entry.value] = it }
            }
            // A truncated tree can hide a second Accept control; never guess.
            if (!scanned.complete) return
            fun target(node: AccessibilityNodeInfo): Boolean = node.isVisibleToUser && node.isEnabled &&
                (node.viewIdResourceName in AutoAcceptConfig.targetViewIds || AutoAcceptConfig.targetKeywords.any { word ->
                    word.equals(node.text?.toString()?.trim(), true) || word.equals(node.contentDescription?.toString()?.trim(), true)
                })
            val targets = nodes.filter { target(it) }.mapNotNull { label ->
                if (label.isClickable) label else parents[label]?.takeIf { it.isClickable && it.isEnabled && it.isVisibleToUser }
            }.distinct()
            // More than one offer or Accept control is ambiguous; wait for manual selection.
            if (targets.size != 1) return
            val button = targets.single()
            val container = parents[button] ?: return
            if (container == root || !container.isVisibleToUser || container.packageName?.toString() != pkg) return
            val cardNodes = nodes.filter { node ->
                var current: AccessibilityNodeInfo? = node
                var inside = false
                while (current != null) {
                    if (current == container) { inside = true; break }
                    current = parents[current]
                }
                inside && node.isVisibleToUser
            }
            if (cardNodes.size > 80) return
            val bounds = Rect(); button.getBoundsInScreen(bounds)
            val cardBounds = Rect(); container.getBoundsInScreen(cardBounds)
            if (bounds.isEmpty || !cardBounds.contains(bounds) || bounds.top < 0) return
            val texts = cardNodes.mapNotNull { node -> node.text?.toString()?.takeIf { it.isNotBlank() }
                ?: node.contentDescription?.toString()?.takeIf { it.isNotBlank() } }
            val offer = OfferParser.parse(pkg, texts)
            // Fare plus another explicit offer field establishes conservative card context even with filters disabled.
            if (offer.fare == null || (offer.pickupKm == null && offer.tripKm == null && offer.pickup == null && offer.destination == null)) {
                val decision = OfferDecision(false, "Missing labelled fare or same-card offer context")
                if (observed.add(offer.identity + decision.reason)) AutoAcceptConfig.record(offer, decision, "would_skip")
                return
            }
            consume(Card(offer.copy(identity = "${root.windowId}|${bounds.toShortString()}|${offer.identity}"), button))
        } finally { nodes.forEach { it.recycle() } }
    }
}
