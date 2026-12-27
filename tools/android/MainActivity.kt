package __PACKAGE__

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.FileProvider
import java.io.File
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        system(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "radarlocked/overlay")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canDraw" -> result.success(Settings.canDrawOverlays(this))
                    "request" -> {
                        startActivity(
                            Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                        )
                        result.success(null)
                    }
                    "show" -> {
                        if (!Settings.canDrawOverlays(this)) {
                            result.success(false)
                        } else {
                            Overlay.show(
                                applicationContext,
                                call.argument<String>("name") ?: "",
                                call.argument<String>("url") ?: "",
                                call.argument<Number>("atMs")?.toLong() ?: 0L,
                                call.argument<Number>("color")?.toInt() ?: Color.GREEN,
                            )
                            result.success(true)
                        }
                    }
                    "update" -> {
                        Overlay.declareAt = call.argument<Number>("atMs")?.toLong() ?: Overlay.declareAt
                        result.success(null)
                    }
                    "hide" -> {
                        Overlay.hide()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun system(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "radarlocked/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "abis" -> result.success(Build.SUPPORTED_ABIS.toList())
                    "cacheDir" -> result.success(cacheDir.absolutePath)
                    "install" -> result.success(install(call.argument<String>("path") ?: ""))
                    else -> result.notImplemented()
                }
            }
    }

    /** Hands a downloaded update to Android's installer, which asks the user to confirm. */
    private fun install(path: String): Boolean {
        val apk = File(path).canonicalFile
        val updates = File(cacheDir, "updates").canonicalFile
        if (!apk.isFile || apk.parentFile != updates) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
            )
            return false
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", apk)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        return true
    }

    override fun onDestroy() {
        if (isFinishing) Overlay.hide()
        super.onDestroy()
    }
}

/** A small draggable countdown drawn over other apps. Tap: declare page. Hold: close. */
private object Overlay {
    var declareAt = 0L
    private var view: TextView? = null
    private var manager: WindowManager? = null
    private val handler = Handler(Looper.getMainLooper())
    private var tick: Runnable? = null

    fun show(context: Context, name: String, url: String, atMs: Long, accent: Int) {
        hide()
        declareAt = atMs
        val density = context.resources.displayMetrics.density
        fun dp(v: Int) = (v * density).toInt()
        val shape = GradientDrawable().apply {
            setColor(Color.argb(235, 8, 12, 8))
            cornerRadius = dp(18).toFloat()
        }
        val text = TextView(context).apply {
            setPadding(dp(16), dp(10), dp(16), dp(10))
            setTextColor(Color.WHITE)
            textSize = 16f
            typeface = Typeface.MONOSPACE
            gravity = Gravity.CENTER
            background = shape
        }
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dp(12)
            y = dp(90)
        }
        val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager

        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var moved = false
        var held = false
        val close = Runnable {
            held = true
            hide()
        }
        text.setOnTouchListener { v: View, e: MotionEvent ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    downX = e.rawX
                    downY = e.rawY
                    startX = params.x
                    startY = params.y
                    moved = false
                    held = false
                    handler.postDelayed(close, 700)
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.rawX - downX
                    val dy = e.rawY - downY
                    if (abs(dx) > dp(8) || abs(dy) > dp(8)) {
                        moved = true
                        handler.removeCallbacks(close)
                        params.x = startX + dx.toInt()
                        params.y = startY + dy.toInt()
                        if (view != null) windows.updateViewLayout(v, params)
                    }
                }
                MotionEvent.ACTION_UP -> {
                    handler.removeCallbacks(close)
                    if (!moved && !held && url.startsWith("https://")) {
                        context.startActivity(
                            Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                    }
                }
                MotionEvent.ACTION_CANCEL -> handler.removeCallbacks(close)
            }
            true
        }

        windows.addView(text, params)
        view = text
        manager = windows

        tick = object : Runnable {
            override fun run() {
                val left = declareAt - System.currentTimeMillis()
                val seconds = left / 1000
                val (label, color) = when {
                    left <= -30000 -> "PASSED" to Color.rgb(255, 93, 115)
                    left <= 0 -> "DECLARE" to accent
                    left <= 3000 -> "READY" to Color.rgb(255, 200, 87)
                    left <= 20000 -> "CAPTCHA" to Color.rgb(255, 200, 87)
                    else -> "" to accent
                }
                val clock = when {
                    left <= 0 -> "GO"
                    left < 60000 -> String.format("%.1f", left / 1000.0)
                    seconds >= 3600 ->
                        String.format("%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
                    else -> String.format("%02d:%02d", seconds / 60, seconds % 60)
                }
                text.text = "${name.take(18)}\n$clock${if (label.isEmpty()) "" else "  $label"}"
                shape.setStroke(dp(2), color)
                handler.postDelayed(this, 100)
            }
        }.also { handler.post(it) }
    }

    fun hide() {
        tick?.let { handler.removeCallbacks(it) }
        tick = null
        view?.let { manager?.removeView(it) }
        view = null
    }
}
