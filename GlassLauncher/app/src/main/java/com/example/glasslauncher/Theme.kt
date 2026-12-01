package com.example.glasslauncher

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.dp

enum class LauncherTheme(val title: String) {
    Dark("Gelap"),
    Glass("Liquid Glass"),
    GlassDark("Liquid Glass Gelap"),
}

data class Palette(
    val wallpaper: List<Color>,
    val blobs: List<Color>,
    val glassTop: Color,
    val glassBottom: Color,
    val borderTop: Color,
    val borderBottom: Color,
    val text: Color = Color.White,
)

fun LauncherTheme.palette(): Palette = when (this) {
    LauncherTheme.Dark -> Palette(
        wallpaper = listOf(Color(0xFF08080B), Color(0xFF18181F)),
        blobs = emptyList(),
        glassTop = Color(0xFF34343C).copy(alpha = 0.92f),
        glassBottom = Color(0xFF26262D).copy(alpha = 0.92f),
        borderTop = Color.White.copy(alpha = 0.12f),
        borderBottom = Color.White.copy(alpha = 0.03f),
    )

    LauncherTheme.Glass -> Palette(
        wallpaper = listOf(Color(0xFF4F8DF5), Color(0xFF8E6BE8), Color(0xFFEA7AB5)),
        blobs = listOf(
            Color(0xFFFFC2E2).copy(alpha = 0.55f),
            Color(0xFF7FE3FF).copy(alpha = 0.50f),
            Color(0xFFB69CFF).copy(alpha = 0.50f),
        ),
        glassTop = Color.White.copy(alpha = 0.38f),
        glassBottom = Color.White.copy(alpha = 0.14f),
        borderTop = Color.White.copy(alpha = 0.75f),
        borderBottom = Color.White.copy(alpha = 0.12f),
    )

    LauncherTheme.GlassDark -> Palette(
        wallpaper = listOf(Color(0xFF0B0C2A), Color(0xFF1A1048), Color(0xFF06283D)),
        blobs = listOf(
            Color(0xFF7B4DFF).copy(alpha = 0.45f),
            Color(0xFF00B3FF).copy(alpha = 0.35f),
            Color(0xFFFF4DA6).copy(alpha = 0.25f),
        ),
        glassTop = Color.White.copy(alpha = 0.16f),
        glassBottom = Color.White.copy(alpha = 0.05f),
        borderTop = Color.White.copy(alpha = 0.40f),
        borderBottom = Color.White.copy(alpha = 0.05f),
    )
}

/** Panel kaca: isi tembus pandang bergradasi + garis tepi "specular" yang terang di atas. */
fun Modifier.glass(shape: Shape, p: Palette): Modifier = this
    .clip(shape)
    .background(Brush.verticalGradient(listOf(p.glassTop, p.glassBottom)))
    .border(1.dp, Brush.verticalGradient(listOf(p.borderTop, p.borderBottom)), shape)

@Composable
fun Wallpaper(p: Palette) {
    Box(
        Modifier
            .fillMaxSize()
            .background(Brush.linearGradient(p.wallpaper))
            .drawBehind {
                val xs = floatArrayOf(0.2f, 0.85f, 0.5f)
                val ys = floatArrayOf(0.2f, 0.5f, 0.85f)
                p.blobs.forEachIndexed { i, c ->
                    val center = Offset(size.width * xs[i % 3], size.height * ys[i % 3])
                    val r = size.minDimension * 0.7f
                    drawCircle(
                        brush = Brush.radialGradient(listOf(c, Color.Transparent), center = center, radius = r),
                        radius = r,
                        center = center,
                    )
                }
            }
    )
}
