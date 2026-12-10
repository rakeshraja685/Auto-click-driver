package com.autoclicker.driver

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

/**
 * Lightweight native floating pill.
 *
 * A plain WindowManager view (no Flutter engine) keeps RAM use low and keeps
 * the Play/Pause control responsive on top of driver maps. The pill writes
 * directly to [AutoAcceptConfig], so pausing is instant and never round-trips
 * through Dart.
 */
class FloatingOverlayService : Service() {

    companion object {
        private const val CHANNEL_ID = "autoclicker_overlay"
        private const val NOTIFICATION_ID = 1001
    }

    private val windowManager: WindowManager by lazy {
        getSystemService(Context.WINDOW_SERVICE) as WindowManager
    }

    private lateinit var rootView: LinearLayout
    private lateinit var dragArea: LinearLayout
    private lateinit var statusDot: View
    private lateinit var statusText: TextView
    private lateinit var counterText: TextView
    private lateinit var toggleButton: TextView
    private lateinit var closeButton: TextView

    private var layoutParams: WindowManager.LayoutParams? = null

    private var dragging = false
    private var dragStartX = 0
    private var dragStartY = 0
    private var touchStartX = 0f
    private var touchStartY = 0f
    private var isCollapsed = false

    private enum class DockSide { LEFT, RIGHT }

    /** Edge the pill was last snapped to; pills re-anchor there on resize. */
    private var dockedSide = DockSide.LEFT
    private var isDocked = false

    override fun onCreate() {
        super.onCreate()

        if (!Settings.canDrawOverlays(this)) {
            stopSelf()
            return
        }

        createNotificationChannel()
        startForegroundCompat()
        createOverlay()
        AutoAcceptEventBus.setOverlayListener { updateUi() }
        updateUi()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    @Suppress("DEPRECATION")
    override fun onDestroy() {
        AutoAcceptEventBus.setOverlayListener(null)
        if (::rootView.isInitialized) {
            try {
                windowManager.removeView(rootView)
            } catch (_: Exception) {
            }
        }
        stopForeground(true)
        super.onDestroy()
    }

    // ------------------------------------------------------------------
    // Overlay
    // ------------------------------------------------------------------

    @Suppress("DEPRECATION")
    private fun createOverlay() {
        rootView = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(8), dp(8), dp(8))
            elevation = dp(8).toFloat()
        }

        statusDot = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(10), dp(10)).apply {
                marginEnd = dp(8)
            }
        }

        statusText = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 13f
            setPadding(0, 0, dp(10), 0)
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        counterText = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 13f
            setPadding(dp(10), 0, dp(10), 0)
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        toggleButton = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(8), dp(14), dp(8))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                dp(48)
            )
            isClickable = true
            isFocusable = true
            setOnClickListener { togglePlayPause() }
        }

        closeButton = TextView(this).apply {
            setTextColor(Color.WHITE)
            text = "\u2715"
            textSize = 14f
            gravity = Gravity.CENTER
            // A fixed size keeps the close control visible and tappable even
            // when the glyph has no width in the current font.
            layoutParams = LinearLayout.LayoutParams(dp(48), dp(48))
            isClickable = true
            isFocusable = true
            contentDescription = "Close floating overlay"
            setOnClickListener { closeOverlay() }
        }

        dragArea = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            addView(statusDot)
            addView(statusText)
            addView(counterText)
            // Only the status area drags/docks; buttons keep their own taps.
            setOnTouchListener { _, event -> handleDrag(event) }
        }

        rootView.addView(dragArea)
        rootView.addView(toggleButton)
        rootView.addView(closeButton)

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(16)
            y = dp(140)
        }
        layoutParams = params

        try {
            windowManager.addView(rootView, params)
        } catch (_: Exception) {
            stopSelf()
        }
    }

    private fun handleDrag(event: MotionEvent): Boolean {
        val params = layoutParams ?: return false
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                if (isCollapsed) {
                    isCollapsed = false
                    applyUiState()
                    if (isDocked) dockToSide()
                }
                dragging = false
                dragStartX = params.x
                dragStartY = params.y
                touchStartX = event.rawX
                touchStartY = event.rawY
                return true
            }

            MotionEvent.ACTION_MOVE -> {
                val dx = (event.rawX - touchStartX).toInt()
                val dy = (event.rawY - touchStartY).toInt()
                if (!dragging && (kotlin.math.abs(dx) > dp(4) || kotlin.math.abs(dy) > dp(4))) {
                    dragging = true
                }
                if (dragging) {
                    val bounds = usableBounds()
                    val maxX = (bounds.width() - rootView.width).coerceAtLeast(0)
                    val maxY = (bounds.height() - rootView.height).coerceAtLeast(0)
                    params.x = (dragStartX + dx).coerceIn(0, maxX)
                    params.y = (dragStartY + dy).coerceIn(0, maxY)
                    try {
                        windowManager.updateViewLayout(rootView, params)
                    } catch (_: Exception) {
                    }
                }
                return true
            }

            MotionEvent.ACTION_UP,
            MotionEvent.ACTION_CANCEL -> {
                if (dragging) snapToEdge()
                dragging = false
                return true
            }
        }
        return false
    }

    private fun togglePlayPause() {
        val next = !AutoAcceptConfig.isServiceActive
        try {
            AutoAcceptConfig.setActive(this, next)
        } catch (error: Exception) {
            Toast.makeText(this, error.message ?: "Could not change engine state", Toast.LENGTH_LONG).show()
        }
        updateUi()
        emitStatus()
    }

    /**
     * Closes the floating control. Auto-accept is deactivated first so clicks
     * never keep running without a visible control to stop them.
     */
    private fun closeOverlay() {
        try {
            AutoAcceptConfig.setActive(this, false)
        } catch (error: Exception) {
            // Keep the control visible: auto-accept may still be active, and
            // hiding the overlay would leave the driver without a stop button.
            AutoAcceptConfig.failure = error.message ?: "Could not stop engine"
            AutoAcceptAccessibilityService.instance?.configurationChanged()
            Toast.makeText(this, error.message ?: "Could not stop engine", Toast.LENGTH_LONG).show()
            updateUi()
            emitStatus()
            return
        }
        AutoAcceptEventBus.emit(
            mapOf(
                "type" to "status",
                "active" to AutoAcceptConfig.isServiceActive,
                "count" to AutoAcceptConfig.acceptedCount
            )
        )
        stopSelf()
    }

    private fun snapToEdge() {
        val params = layoutParams ?: return
        if (!::rootView.isInitialized) return
        if (rootView.width <= 0 || rootView.height <= 0) return

        val bounds = usableBounds()
        val margin = dp(8)
        val midX = params.x + rootView.width / 2
        dockedSide = if (midX < bounds.width() / 2) DockSide.LEFT else DockSide.RIGHT
        isDocked = true

        // Collapse first, then re-anchor with the collapsed width so the dot
        // sits flush against the chosen edge (not the expanded pill's position).
        isCollapsed = true
        applyUiState()
        dockToSide()
    }

    /**
     * Pins the pill to [dockedSide] using its *current* measured size. Measuring
     * synchronously keeps this correct right after [applyUiState] changes the
     * view (expanded <-> collapsed) without waiting for a layout pass.
     */
    private fun dockToSide() {
        val params = layoutParams ?: return
        if (!::rootView.isInitialized) return

        val bounds = usableBounds()
        val margin = dp(8)

        rootView.measure(
            View.MeasureSpec.makeMeasureSpec(bounds.width(), View.MeasureSpec.AT_MOST),
            View.MeasureSpec.makeMeasureSpec(bounds.height(), View.MeasureSpec.AT_MOST)
        )
        val w = rootView.measuredWidth
        val h = rootView.measuredHeight
        if (w <= 0 || h <= 0) return

        params.x = when (dockedSide) {
            DockSide.LEFT -> margin
            DockSide.RIGHT -> (bounds.width() - w - margin).coerceAtLeast(margin)
        }
        params.y = params.y.coerceIn(
            margin,
            (bounds.height() - h - margin).coerceAtLeast(margin)
        )
        try {
            windowManager.updateViewLayout(rootView, params)
        } catch (_: Exception) {
        }
    }

    private fun usableBounds(): Rect {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            windowManager.currentWindowMetrics.bounds
        } else {
            val metrics = resources.displayMetrics
            Rect(0, 0, metrics.widthPixels, metrics.heightPixels)
        }
    }

    private fun updateUi() {
        if (!::rootView.isInitialized) return

        val active = AutoAcceptConfig.isServiceActive
        val dark = resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK ==
            android.content.res.Configuration.UI_MODE_NIGHT_YES
        val accent = Color.parseColor(if (dark) "#D0BCFF" else "#6750A4")
        val foreground = Color.parseColor(if (dark) "#E6E0E9" else "#1D1B20")
        val success = Color.parseColor(if (dark) "#8FDDA5" else "#146C2E")
        val idle = Color.parseColor(if (dark) "#938F99" else "#79747E")
        statusText.setTextColor(foreground)
        counterText.setTextColor(foreground)
        closeButton.setTextColor(foreground)

        rootView.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(16).toFloat()
            setColor(Color.parseColor(if (dark) "#141218" else "#FEF7FF"))
            setStroke(dp(1), Color.parseColor(if (dark) "#49454F" else "#CAC4D0"))
        }

        statusDot.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(if (active) success else idle)
        }

        statusText.text = if (active) {
            overlayText("Running", "இயங்குகிறது", "चल रहा है")
        } else {
            overlayText("Stopped", "நிறுத்தப்பட்டது", "रुका हुआ")
        }
        counterText.text =
            "${overlayText("Orders", "ஆர்டர்கள்", "ऑर्डर")}: ${AutoAcceptConfig.acceptedCount}"

        toggleButton.text = if (active) {
            overlayText("STOP", "நிறுத்து", "रोकें")
        } else {
            overlayText("START", "தொடங்கு", "शुरू")
        }
        toggleButton.contentDescription = if (active) {
            overlayText("Stop auto-accept", "தானியங்கி ஏற்பை நிறுத்து", "ऑटो-स्वीकार रोकें")
        } else {
            overlayText("Start auto-accept", "தானியங்கி ஏற்பைத் தொடங்கு", "ऑटो-स्वीकार शुरू करें")
        }
        closeButton.contentDescription = overlayText(
            "Close floating overlay",
            "மிதக்கும் ஓவர்லேவை மூடு",
            "फ़्लोटिंग ओवरले बंद करें"
        )
        toggleButton.setTextColor(
            if (active) {
                Color.parseColor(if (dark) "#601410" else "#FFFFFF")
            } else {
                Color.parseColor(if (dark) "#381E72" else "#FFFFFF")
            }
        )
        toggleButton.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(12).toFloat()
            setColor(
                if (active) {
                    Color.parseColor(if (dark) "#F2B8B5" else "#B3261E")
                } else {
                    accent
                }
            )
        }
        applyUiState()

        // Label/state changes alter the pill width; keep a docked pill flush.
        if (isDocked && !isCollapsed && !dragging) dockToSide()
    }

    private fun applyUiState() {
        if (!::rootView.isInitialized) return
        if (isCollapsed) {
            // Edge-docked: shrink to a quiet dot so it never blocks the screen.
            statusText.visibility = View.GONE
            counterText.visibility = View.GONE
            toggleButton.visibility = View.GONE
            closeButton.visibility = View.GONE
            rootView.alpha = 0.5f
            rootView.setPadding(dp(10), dp(10), dp(10), dp(10))
            setDotSize(dp(14))
        } else {
            statusText.visibility = View.VISIBLE
            counterText.visibility = View.VISIBLE
            toggleButton.visibility = View.VISIBLE
            closeButton.visibility = View.VISIBLE
            rootView.alpha = 1.0f
            rootView.setPadding(dp(14), dp(8), dp(4), dp(8))
            setDotSize(dp(10))
        }
        rootView.requestLayout()
    }

    private fun setDotSize(size: Int) {
        val dotLp = statusDot.layoutParams as? LinearLayout.LayoutParams ?: return
        dotLp.width = size
        dotLp.height = size
        statusDot.layoutParams = dotLp
    }

    private fun emitStatus() {
        AutoAcceptEventBus.emit(
            mapOf(
                "type" to "status",
                "active" to AutoAcceptConfig.isServiceActive,
                "count" to AutoAcceptConfig.acceptedCount,
                "packages" to AutoAcceptConfig.allowedPackages.toList(),
                "keywords" to AutoAcceptConfig.targetKeywords,
                "viewIds" to AutoAcceptConfig.targetViewIds,
                "requireOrderContext" to AutoAcceptConfig.requireOrderContext,
                "minDelayMs" to AutoAcceptConfig.minDelayMs,
                "maxDelayMs" to AutoAcceptConfig.maxDelayMs,
                "minFare" to AutoAcceptConfig.minFare
            )
        )
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    /**
     * Picks the overlay wording in the language chosen in the app.
     * Flutter stores SharedPreferences values under the "flutter." prefix.
     */
    private fun overlayText(english: String, tamil: String, hindi: String): String =
        when (currentLanguage()) {
            "ta" -> tamil
            "hi" -> hindi
            else -> english
        }

    private fun currentLanguage(): String = try {
        getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.app_language", "en") ?: "en"
    } catch (_: Exception) {
        "en"
    }

    // ------------------------------------------------------------------
    // Foreground notification
    // ------------------------------------------------------------------

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.overlay_channel_name),
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = getString(R.string.overlay_notification_text)
            setShowBadge(false)
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(channel)
    }

    @Suppress("DEPRECATION")
    private fun buildNotification(): Notification {
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }

        return builder
            .setSmallIcon(R.drawable.ic_stat_autoclicker)
            .setContentTitle(getString(R.string.overlay_notification_title))
            .setContentText(getString(R.string.overlay_notification_text))
            .setContentIntent(contentIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(Notification.PRIORITY_LOW)
            .build()
    }

    private fun startForegroundCompat() {
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }
}
