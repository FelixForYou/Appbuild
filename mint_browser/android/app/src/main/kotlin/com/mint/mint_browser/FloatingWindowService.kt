package com.mint.mint_browser

import android.animation.ValueAnimator
import android.annotation.SuppressLint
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
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.net.http.SslError
import android.os.Build
import android.os.IBinder
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.webkit.SslErrorHandler
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import java.io.ByteArrayInputStream
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * System-wide floating browser window.
 *
 * Runs as a foreground service so the window stays alive over other apps (and
 * after MINT itself is sent to the background). Draws with
 * TYPE_APPLICATION_OVERLAY, so it needs the "display over other apps"
 * permission. Everything is built in code (no XML) to keep it self-contained.
 *
 * Window features: drag by the title bar, resize from the bottom-right grip,
 * minimize to a draggable bubble, open the current page in MINT, close.
 *
 * Security: only http/https is ever loaded, SSL errors are cancelled, mixed
 * content is blocked, file/content access is off, and no JS bridge is added.
 */
class FloatingWindowService : Service() {

    companion object {
        const val ACTION_SHOW = "com.mint.mint_browser.floating.SHOW"
        const val ACTION_STOP = "com.mint.mint_browser.floating.STOP"
        const val EXTRA_URL = "url"
        private const val CHANNEL_ID = "mint_floating"
        private const val NOTIF_ID = 4101
        private const val HOME = "https://www.google.com"
        private const val UA =
            "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36 MintBrowser/1.0"

        private val AD_HOSTS = listOf(
            "doubleclick.net", "googlesyndication.com", "googleadservices.com", "google-analytics.com",
            "googletagmanager.com", "adnxs.com", "adsrvr.org", "scorecardresearch.com", "criteo.com",
            "taboola.com", "outbrain.com", "popads.net", "propellerads.com", "exoclick.com",
            "amazon-adsystem.com", "pubmatic.com", "rubiconproject.com", "openx.net", "hotjar.com",
        )

        fun safeUrl(raw: String?): String {
            val u = raw?.trim().orEmpty()
            val uri = runCatching { Uri.parse(u) }.getOrNull()
            val scheme = uri?.scheme?.lowercase()
            return if ((scheme == "http" || scheme == "https") && !uri?.host.isNullOrEmpty()) u else HOME
        }
    }

    private lateinit var wm: WindowManager
    private var panel: FrameLayout? = null
    private var bubble: TextView? = null
    private var web: WebView? = null
    private var urlField: EditText? = null
    private var progress: ProgressBar? = null
    private var panelParams: WindowManager.LayoutParams? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var panelAttached = false
    private var bubbleAttached = false

    private val density get() = resources.displayMetrics.density
    private fun dp(v: Int) = (v * density).toInt()
    private val screenW get() = resources.displayMetrics.widthPixels
    private val screenH get() = resources.displayMetrics.heightPixels

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }
        startAsForeground()
        wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val url = safeUrl(intent?.getStringExtra(EXTRA_URL))
        if (panel == null) buildViews()
        showPanel(animated = true)
        web?.loadUrl(url)
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        runCatching { if (panelAttached) panel?.let { wm.removeView(it) } }
        runCatching { if (bubbleAttached) bubble?.let { wm.removeView(it) } }
        panelAttached = false
        bubbleAttached = false
        web?.let {
            (it.parent as? ViewGroup)?.removeView(it)
            it.stopLoading()
            it.destroy()
        }
        web = null
        panel = null
        bubble = null
        super.onDestroy()
    }

    // ───────────────────────── foreground notification ─────────────────────────

    private fun startAsForeground() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Floating Browser", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val stop = PendingIntent.getService(
            this, 1,
            Intent(this, FloatingWindowService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL_ID) else Notification.Builder(this)
        @Suppress("DEPRECATION")
        val notif = builder
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle("MINT Floating Browser")
            .setContentText("Jendela mengambang aktif")
            .setContentIntent(open)
            .setOngoing(true)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Tutup", stop)
            .build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    // ───────────────────────── view construction ─────────────────────────

    private fun overlayType(): Int =
        if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

    private fun rounded(color: Int, radiusDp: Int, strokeColor: Int = 0, strokeDp: Int = 0) =
        GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radiusDp).toFloat()
            if (strokeDp > 0) setStroke(dp(strokeDp), strokeColor)
        }

    @SuppressLint("SetJavaScriptEnabled", "ClickableViewAccessibility")
    private fun buildViews() {
        // ── panel window params ──
        val w = min(dp(340), screenW - dp(24))
        val h = min(dp(470), (screenH * 0.62f).toInt())
        panelParams = WindowManager.LayoutParams(
            w, h, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(12); y = dp(96)
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_PAN
        }

        // ── root: rounded glass card ──
        val root = FrameLayout(this).apply {
            background = rounded(Color.parseColor("#F2101614"), 22, Color.parseColor("#30FFFFFF"), 1)
            clipToOutline = true
            outlineProvider = ViewOutlineProvider.BACKGROUND
        }

        val column = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }

        // ── title bar (liquid-glass strip) ──
        val titleBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), 0, dp(4), 0)
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#40FFFFFF"), Color.parseColor("#14FFFFFF"))
            )
        }
        val grip = iconButton("⋮⋮", 16) {}
        val back = iconButton("‹", 22) { web?.let { if (it.canGoBack()) it.goBack() } }

        val field = EditText(this).apply {
            setSingleLine(true)
            textSize = 12.5f
            setTextColor(Color.parseColor("#F2F5F3"))
            setHintTextColor(Color.parseColor("#929D98"))
            hint = "Cari atau masukkan URL"
            imeOptions = EditorInfo.IME_ACTION_GO
            inputType = android.text.InputType.TYPE_CLASS_TEXT or android.text.InputType.TYPE_TEXT_VARIATION_URI
            background = rounded(Color.parseColor("#4D000000"), 16, Color.parseColor("#1AFFFFFF"), 1)
            setPadding(dp(12), 0, dp(12), 0)
            setOnEditorActionListener { v, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_GO || actionId == EditorInfo.IME_ACTION_DONE) {
                    go(v.text.toString())
                    clearFocus()
                    (getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager)
                        .hideSoftInputFromWindow(v.windowToken, 0)
                    true
                } else false
            }
        }
        urlField = field
        val fieldLp = LinearLayout.LayoutParams(0, dp(34), 1f).apply { setMargins(dp(2), 0, dp(2), 0) }

        val minimize = iconButton("–", 20) { minimizeToBubble() }
        val openApp = iconButton("↗", 17) { openInApp() }
        val close = iconButton("✕", 15) { stopSelf() }

        titleBar.addView(grip)
        titleBar.addView(back)
        titleBar.addView(field, fieldLp)
        titleBar.addView(minimize)
        titleBar.addView(openApp)
        titleBar.addView(close)
        column.addView(titleBar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(46)))

        // ── progress ──
        val bar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progressDrawable = android.graphics.drawable.ClipDrawable(
                GradientDrawable().apply { setColor(Color.parseColor("#55DDC0")) },
                Gravity.START, android.graphics.drawable.ClipDrawable.HORIZONTAL
            )
            visibility = View.INVISIBLE
        }
        progress = bar
        column.addView(bar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(2)))

        // ── web view ──
        val wv = createWebView()
        web = wv
        column.addView(wv, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        root.addView(column, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))

        // ── resize grip ──
        val resize = TextView(this).apply {
            text = "◢"
            textSize = 15f
            gravity = Gravity.CENTER
            setTextColor(Color.parseColor("#B3F2F5F3"))
            background = rounded(Color.parseColor("#66000000"), 12)
        }
        root.addView(resize, FrameLayout.LayoutParams(dp(30), dp(30), Gravity.BOTTOM or Gravity.END).apply {
            setMargins(0, 0, dp(6), dp(6))
        })
        resize.setOnTouchListener(resizeTouch())

        // drag by title bar + grip
        val drag = dragTouch()
        titleBar.setOnTouchListener(drag)
        grip.setOnTouchListener(drag)

        panel = root

        // ── bubble ──
        bubble = TextView(this).apply {
            text = "M"
            textSize = 20f
            gravity = Gravity.CENTER
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            setTextColor(Color.parseColor("#06231C"))
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.parseColor("#7BEBD3"), Color.parseColor("#55DDC0"))
            ).apply {
                shape = GradientDrawable.OVAL
                setStroke(dp(1), Color.parseColor("#66FFFFFF"))
            }
            elevation = dp(6).toFloat()
        }
        bubbleParams = WindowManager.LayoutParams(
            dp(54), dp(54), overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = screenW - dp(54) - dp(8); y = dp(220)
        }
        bubble!!.setOnTouchListener(bubbleTouch())
    }

    private fun iconButton(label: String, sizeSp: Int, onClick: () -> Unit): TextView =
        TextView(this).apply {
            text = label
            textSize = sizeSp.toFloat()
            gravity = Gravity.CENTER
            setTextColor(Color.parseColor("#F2F5F3"))
            layoutParams = LinearLayout.LayoutParams(dp(34), dp(40))
            setOnClickListener { onClick() }
        }

    @SuppressLint("SetJavaScriptEnabled")
    private fun createWebView(): WebView {
        val ctx = android.view.ContextThemeWrapper(applicationContext, android.R.style.Theme_DeviceDefault)
        return WebView(ctx).apply {
            setBackgroundColor(Color.parseColor("#101413"))
            settings.apply {
                javaScriptEnabled = true
                domStorageEnabled = true
                mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                allowFileAccess = false
                allowContentAccess = false
                setSupportZoom(true)
                builtInZoomControls = true
                displayZoomControls = false
                userAgentString = UA
            }
            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                    val s = request.url.scheme?.lowercase()
                    return !(s == "http" || s == "https") // block intent:, file:, javascript: …
                }

                override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
                    val host = request.url.host ?: return null
                    if (AD_HOSTS.any { host == it || host.endsWith(".$it") }) {
                        return WebResourceResponse("text/plain", "utf-8", ByteArrayInputStream(ByteArray(0)))
                    }
                    return null
                }

                override fun onPageStarted(view: WebView, url: String?, favicon: android.graphics.Bitmap?) {
                    progress?.visibility = View.VISIBLE
                    syncUrl(url)
                }

                override fun onPageFinished(view: WebView, url: String?) {
                    progress?.visibility = View.INVISIBLE
                    syncUrl(url)
                }

                override fun onReceivedSslError(view: WebView, handler: SslErrorHandler, error: SslError) {
                    handler.cancel() // never proceed on a bad certificate
                }

                override fun onReceivedError(view: WebView, request: WebResourceRequest, error: android.webkit.WebResourceError) {
                    if (!request.isForMainFrame) return
                    view.loadDataWithBaseURL(
                        null,
                        "<html><body style='background:#101413;color:#929D98;font-family:sans-serif;text-align:center;padding-top:30%'>" +
                            "<h3 style='color:#F2F5F3'>Halaman tidak dapat dimuat</h3>Periksa koneksi lalu coba lagi.</body></html>",
                        "text/html", "utf-8", null
                    )
                }
            }
            webChromeClient = object : WebChromeClient() {
                override fun onProgressChanged(view: WebView, newProgress: Int) {
                    progress?.progress = newProgress
                }
            }
            setDownloadListener { url, _, _, _, _ -> openInApp(url) }
        }
    }

    private fun syncUrl(url: String?) {
        val f = urlField ?: return
        if (url != null && !f.hasFocus() && !url.startsWith("data:")) f.setText(url.removePrefix("https://").removeSuffix("/"))
    }

    private fun go(raw: String) {
        val t = raw.trim()
        if (t.isEmpty()) return
        val target = when {
            t.startsWith("http://") || t.startsWith("https://") -> t
            !t.contains(' ') && t.contains('.') -> "https://$t"
            else -> "https://www.google.com/search?q=" + Uri.encode(t)
        }
        web?.loadUrl(safeUrl(target))
    }

    private fun openInApp(url: String? = null) {
        val target = safeUrl(url ?: web?.url)
        val i = Intent(Intent.ACTION_VIEW, Uri.parse(target))
            .setClass(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        startActivity(i)
        stopSelf()
    }

    // ───────────────────────── show / minimize / restore ─────────────────────────

    private fun showPanel(animated: Boolean) {
        val p = panel ?: return
        val pp = panelParams ?: return
        if (bubbleAttached) { runCatching { bubble?.let { wm.removeView(it) } }; bubbleAttached = false }
        if (!panelAttached) {
            wm.addView(p, pp)
            panelAttached = true
            if (animated) {
                p.alpha = 0f; p.scaleX = 0.86f; p.scaleY = 0.86f
                p.pivotX = 0f; p.pivotY = 0f
                p.animate().alpha(1f).scaleX(1f).scaleY(1f)
                    .setDuration(280).setInterpolator(OvershootInterpolator(0.8f)).start()
            }
        }
    }

    private fun minimizeToBubble() {
        val p = panel ?: return
        val pp = panelParams ?: return
        val bp = bubbleParams ?: return
        hideKeyboard()
        // place the bubble where the panel's top-left was
        bp.x = pp.x.coerceIn(0, screenW - dp(54))
        bp.y = pp.y.coerceIn(0, screenH - dp(54))
        p.pivotX = 0f; p.pivotY = 0f
        p.animate().alpha(0f).scaleX(0.2f).scaleY(0.2f).setDuration(180)
            .setInterpolator(DecelerateInterpolator()).withEndAction {
                if (panelAttached) { runCatching { wm.removeView(p) }; panelAttached = false }
                p.scaleX = 1f; p.scaleY = 1f; p.alpha = 1f
                val b = bubble ?: return@withEndAction
                if (!bubbleAttached) {
                    wm.addView(b, bp)
                    bubbleAttached = true
                    b.scaleX = 0.3f; b.scaleY = 0.3f
                    b.animate().scaleX(1f).scaleY(1f).setDuration(240)
                        .setInterpolator(OvershootInterpolator(1.4f)).start()
                }
            }.start()
    }

    private fun restoreFromBubble() {
        val bp = bubbleParams
        val pp = panelParams
        if (bp != null && pp != null) {
            pp.x = bp.x.coerceIn(0, max(0, screenW - pp.width))
            pp.y = bp.y.coerceIn(0, max(0, screenH - pp.height))
        }
        showPanel(animated = true)
    }

    private fun hideKeyboard() {
        val v = urlField ?: return
        v.clearFocus()
        (getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager).hideSoftInputFromWindow(v.windowToken, 0)
    }

    // ───────────────────────── touch handling ─────────────────────────

    @SuppressLint("ClickableViewAccessibility")
    private fun dragTouch(): View.OnTouchListener {
        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0
        return View.OnTouchListener { _, e ->
            val pp = panelParams ?: return@OnTouchListener false
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ox = pp.x; oy = pp.y; true }
                MotionEvent.ACTION_MOVE -> {
                    pp.x = (ox + (e.rawX - sx)).toInt().coerceIn(0, max(0, screenW - pp.width))
                    pp.y = (oy + (e.rawY - sy)).toInt().coerceIn(0, max(0, screenH - pp.height))
                    if (panelAttached) panel?.let { wm.updateViewLayout(it, pp) }
                    true
                }
                else -> true
            }
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun resizeTouch(): View.OnTouchListener {
        var sx = 0f; var sy = 0f; var ow = 0; var oh = 0
        return View.OnTouchListener { _, e ->
            val pp = panelParams ?: return@OnTouchListener false
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ow = pp.width; oh = pp.height; true }
                MotionEvent.ACTION_MOVE -> {
                    pp.width = (ow + (e.rawX - sx)).toInt().coerceIn(dp(230), screenW - pp.x)
                    pp.height = (oh + (e.rawY - sy)).toInt().coerceIn(dp(280), screenH - pp.y)
                    if (panelAttached) panel?.let { wm.updateViewLayout(it, pp) }
                    true
                }
                else -> true
            }
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun bubbleTouch(): View.OnTouchListener {
        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0; var moved = false
        return View.OnTouchListener { v, e ->
            val bp = bubbleParams ?: return@OnTouchListener false
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ox = bp.x; oy = bp.y; moved = false; true }
                MotionEvent.ACTION_MOVE -> {
                    if (abs(e.rawX - sx) > dp(6) || abs(e.rawY - sy) > dp(6)) moved = true
                    if (moved) {
                        bp.x = (ox + (e.rawX - sx)).toInt().coerceIn(0, screenW - bp.width)
                        bp.y = (oy + (e.rawY - sy)).toInt().coerceIn(0, screenH - bp.height)
                        if (bubbleAttached) wm.updateViewLayout(v, bp)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) restoreFromBubble() else snapBubbleToEdge(v, bp)
                    true
                }
                else -> true
            }
        }
    }

    private fun snapBubbleToEdge(v: View, bp: WindowManager.LayoutParams) {
        val target = if (bp.x + bp.width / 2 < screenW / 2) dp(6) else screenW - bp.width - dp(6)
        ValueAnimator.ofInt(bp.x, target).apply {
            duration = 220
            interpolator = DecelerateInterpolator()
            addUpdateListener {
                bp.x = it.animatedValue as Int
                if (bubbleAttached) runCatching { wm.updateViewLayout(v, bp) }
            }
            start()
        }
    }
}
