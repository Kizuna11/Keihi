package my.keihi.app

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.math.max

// FlutterFragmentActivity: local_auth (app lock) needs a FragmentActivity for the fingerprint and face prompt.
// The "keihi/share" channel hands images shared to Keihi (Android share sheet) to Dart as JPEG files, shrunk to
// 2048 px at quality 85 like the gallery picker, so they go through the same reading as "Choose from gallery".
class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private val pending = mutableListOf<Uri>()
    private val main = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not again after a rotation, and not when reopened from Recents with the old share.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromHistory) pending += urisOf(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val uris = urisOf(intent)
        if (uris.isEmpty()) return
        pending += uris
        channel?.invokeMethod("sharedWaiting", null) // the app is open: Dart asks for them at once
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "keihi/share").apply {
            setMethodCallHandler { call, result ->
                // User testing: the phone's maker and model only (no serial or other unique id).
                if (call.method == "deviceModel") {
                    return@setMethodCallHandler result.success("${Build.MANUFACTURER} ${Build.MODEL} (Android ${Build.VERSION.RELEASE})")
                }
                if (call.method != "takeShared") return@setMethodCallHandler result.notImplemented()
                val uris = pending.toList()
                pending.clear()
                // Decoding can take a moment: off the main thread. One entry per item; null = not a usable image.
                Thread {
                    val files = uris.mapIndexed { i, uri -> prepare(uri, i) }
                    main.post { result.success(files) }
                }.start()
            }
        }
    }

    private fun urisOf(intent: Intent?): List<Uri> {
        if (intent == null) return emptyList()
        @Suppress("DEPRECATION")
        return when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri)
            Intent.ACTION_SEND_MULTIPLE ->
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.filterNotNull() ?: emptyList()
            else -> emptyList()
        }
    }

    /** The shared image as a JPEG in the cache folder, or null if it can't be read as an image. */
    private fun prepare(uri: Uri, index: Int): String? = try {
        val bitmap = decode(uri)
        if (bitmap == null) null else {
            val dir = File(cacheDir, "shared").apply { mkdirs() }
            // Copies from earlier shares that are a day old are no longer needed.
            dir.listFiles()?.filter { System.currentTimeMillis() - it.lastModified() > 86_400_000 }?.forEach { it.delete() }
            val out = File(dir, "shared_${System.currentTimeMillis()}_$index.jpg")
            out.outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG, 85, it) }
            bitmap.recycle()
            out.absolutePath
        }
    } catch (e: Exception) {
        null
    }

    private fun decode(uri: Uri): Bitmap? {
        val limit = 2048
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            // ImageDecoder reads JPEG, PNG, WebP and HEIF and turns the photo the right way up.
            return ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) { d, info, _ ->
                val w = info.size.width
                val h = info.size.height
                val scale = limit.toFloat() / max(w, h)
                if (scale < 1) d.setTargetSize((w * scale).toInt().coerceAtLeast(1), (h * scale).toInt().coerceAtLeast(1))
                d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            }
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / (sample * 2) >= limit) sample *= 2
        val raw = contentResolver.openInputStream(uri)?.use {
            BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = sample })
        } ?: return null
        val rotation = contentResolver.openInputStream(uri)?.use {
            when (android.media.ExifInterface(it).getAttributeInt(
                android.media.ExifInterface.TAG_ORIENTATION, android.media.ExifInterface.ORIENTATION_NORMAL)) {
                android.media.ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                android.media.ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                android.media.ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
        } ?: 0f
        val scale = minOf(1f, limit.toFloat() / max(raw.width, raw.height))
        if (rotation == 0f && scale == 1f) return raw
        val m = Matrix().apply { postRotate(rotation); postScale(scale, scale) }
        return Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, m, true).also { if (it != raw) raw.recycle() }
    }
}
