package com.example.glasslauncher

import android.app.Application
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.AdaptiveIconDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.provider.MediaStore
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

data class AppEntry(
    val label: String,
    val packageName: String,
    val component: ComponentName,
    val icon: ImageBitmap,
)

object AppLoader {
    private const val ICON_PX = 192

    fun load(context: Context): List<AppEntry> {
        val pm = context.packageManager
        val query = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(query, 0)
            .filter { it.activityInfo.packageName != context.packageName }
            .map { ri ->
                AppEntry(
                    label = ri.loadLabel(pm).toString(),
                    packageName = ri.activityInfo.packageName,
                    component = ComponentName(ri.activityInfo.packageName, ri.activityInfo.name),
                    icon = ri.loadIcon(pm).toIconBitmap().asImageBitmap(),
                )
            }
            .sortedBy { it.label.lowercase() }
    }

    /** Tebak dock bawaan: telepon, pesan, browser, kamera; sisanya diisi aplikasi pertama. */
    fun defaultDock(context: Context, apps: List<AppEntry>): List<String> {
        val pm = context.packageManager
        val probes = listOf(
            Intent(Intent.ACTION_DIAL, Uri.parse("tel:")),
            Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:")),
            Intent(Intent.ACTION_VIEW, Uri.parse("https://example.com")),
            Intent(MediaStore.ACTION_IMAGE_CAPTURE),
        )
        val installed = apps.map { it.packageName }.toSet()
        val result = probes
            .mapNotNull { pm.resolveActivity(it, PackageManager.MATCH_DEFAULT_ONLY)?.activityInfo?.packageName }
            .filter { it in installed }
            .distinct()
            .toMutableList()
        for (a in apps) {
            if (result.size >= 4) break
            if (a.packageName !in result) result += a.packageName
        }
        return result.take(4)
    }

    /**
     * Ikon adaptif digambar tanpa mask sistem (lapisan latar + depan, lalu dipotong ke area
     * terlihat) supaya bisa dipotong ulang jadi squircle ala iPhone.
     */
    private fun Drawable.toIconBitmap(): Bitmap {
        val s = ICON_PX
        if (this is AdaptiveIconDrawable) {
            val big = (s * 1.5f).toInt() // lapisan 108dp, area terlihat 72dp
            val bmp = Bitmap.createBitmap(big, big, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            background?.apply { setBounds(0, 0, big, big); draw(c) }
            foreground?.apply { setBounds(0, 0, big, big); draw(c) }
            val inset = (big - s) / 2
            return Bitmap.createBitmap(bmp, inset, inset, s, s)
        }
        // Ikon lama (non-adaptif): taruh di atas latar netral supaya tampil rapi.
        val bmp = Bitmap.createBitmap(s, s, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(0xFF3A3A42.toInt())
        val pad = (s * 0.14f).toInt()
        setBounds(pad, pad, s - pad, s - pad)
        draw(c)
        return bmp
    }
}

class LauncherViewModel(application: Application) : AndroidViewModel(application) {
    private val ctx = application
    private val prefs = ctx.getSharedPreferences("launcher", Context.MODE_PRIVATE)

    var apps by mutableStateOf<List<AppEntry>>(emptyList())
        private set

    var theme by mutableStateOf(readTheme())
        private set

    /** Nama paket yang disematkan di dock (maks. 4). */
    var dock by mutableStateOf<List<String>>(emptyList())
        private set

    init {
        reload()
    }

    private fun readTheme(): LauncherTheme =
        runCatching { LauncherTheme.valueOf(prefs.getString("theme", "") ?: "") }
            .getOrDefault(LauncherTheme.GlassDark)

    fun reload() {
        viewModelScope.launch(Dispatchers.Default) {
            val list = AppLoader.load(ctx)
            val saved = prefs.getString("dock", null)
            val names = (saved?.split(",")?.filter { it.isNotBlank() } ?: AppLoader.defaultDock(ctx, list))
                .filter { p -> list.any { it.packageName == p } }
                .distinct()
                .take(4)
            withContext(Dispatchers.Main) {
                apps = list
                dock = names
            }
        }
    }

    fun selectTheme(t: LauncherTheme) {
        theme = t
        prefs.edit().putString("theme", t.name).apply()
    }

    fun togglePin(pkg: String) {
        val next = if (pkg in dock) dock - pkg else (dock + pkg).takeLast(4)
        dock = next
        prefs.edit().putString("dock", next.joinToString(",")).apply()
    }
}
