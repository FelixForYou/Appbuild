package com.example.glasslauncher

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

private const val COLUMNS = 4

@Composable
fun LauncherRoot(
    vm: LauncherViewModel,
    resumeTick: Int,
    homeTick: Int,
    onLaunch: (AppEntry, Rect) -> Boolean,
) {
    val context = LocalContext.current
    val palette = vm.theme.palette()
    val scope = rememberCoroutineScope()

    // 0 = layar home normal, 1 = layar home sudah "membesar & memudar" (aplikasi terbuka)
    val zoom = remember { Animatable(0f) }
    var rootSize by remember { mutableStateOf(IntSize.Zero) }
    var origin by remember { mutableStateOf(TransformOrigin.Center) }

    var searchOpen by remember { mutableStateOf(false) }
    var themeOpen by remember { mutableStateOf(false) }
    var menuApp by remember { mutableStateOf<AppEntry?>(null) }

    val dockApps = vm.dock.mapNotNull { p -> vm.apps.firstOrNull { it.packageName == p } }
    val pageApps = vm.apps.filter { it.packageName !in vm.dock }

    val open: (AppEntry, Rect) -> Unit = { app, bounds ->
        if (rootSize.width > 0 && rootSize.height > 0) {
            origin = TransformOrigin(
                bounds.center.x / rootSize.width,
                bounds.center.y / rootSize.height,
            )
        }
        scope.launch {
            if (onLaunch(app, bounds)) {
                searchOpen = false
                zoom.animateTo(1f, tween(380, easing = FastOutSlowInEasing))
            }
        }
    }
    val openMenu: (AppEntry) -> Unit = { menuApp = it }

    // Kembali dari aplikasi: layar home mengecil dari besar ke ukuran normal (zoom out).
    LaunchedEffect(resumeTick) {
        if (zoom.value > 0f) zoom.animateTo(0f, spring(dampingRatio = 0.9f, stiffness = 180f))
    }
    // Tombol Home ditekan: tutup semua overlay.
    LaunchedEffect(homeTick) {
        if (homeTick > 0) {
            searchOpen = false
            themeOpen = false
            menuApp = null
        }
    }

    val overlayActive = searchOpen || themeOpen || menuApp != null
    BackHandler(enabled = overlayActive) {
        when {
            menuApp != null -> menuApp = null
            themeOpen -> themeOpen = false
            else -> searchOpen = false
        }
    }

    // Blur latar saat overlay terbuka (berfungsi di Android 12+; di bawahnya diabaikan).
    val blurRadius by animateDpAsState(if (overlayActive) 22.dp else 0.dp, tween(250), label = "blur")

    Box(
        Modifier
            .fillMaxSize()
            .onSizeChanged { rootSize = it }
    ) {
        Crossfade(vm.theme, animationSpec = tween(450), label = "wallpaper") { Wallpaper(it.palette()) }

        Box(
            Modifier
                .fillMaxSize()
                .blur(blurRadius)
                .graphicsLayer {
                    val z = zoom.value
                    transformOrigin = origin
                    scaleX = 1f + 0.3f * z
                    scaleY = scaleX
                    alpha = 1f - z
                }
        ) {
            HomeContent(
                pageApps = pageApps,
                dockApps = dockApps,
                palette = palette,
                homeTick = homeTick,
                onOpen = open,
                onLong = openMenu,
                onSearch = { searchOpen = true },
                onTheme = { themeOpen = true },
            )
        }

        AnimatedVisibility(
            visible = searchOpen,
            enter = fadeIn(tween(200)) + scaleIn(tween(250), initialScale = 0.94f),
            exit = fadeOut(tween(150)),
        ) {
            SearchOverlay(
                apps = vm.apps,
                palette = palette,
                onOpen = open,
                onLong = openMenu,
                onClose = { searchOpen = false },
            )
        }

        menuApp?.let { app ->
            AppMenu(
                app = app,
                pinned = app.packageName in vm.dock,
                palette = palette,
                onPin = { vm.togglePin(app.packageName); menuApp = null },
                onInfo = {
                    runCatching {
                        context.startActivity(
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${app.packageName}"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                    }
                    menuApp = null
                },
                onUninstall = {
                    runCatching {
                        context.startActivity(
                            Intent(Intent.ACTION_DELETE, Uri.parse("package:${app.packageName}"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                    }
                    menuApp = null
                },
                onClose = { menuApp = null },
            )
        }

        AnimatedVisibility(
            visible = themeOpen,
            enter = fadeIn() + slideInVertically(tween(300)) { it / 2 },
            exit = fadeOut() + slideOutVertically(tween(250)) { it / 2 },
        ) {
            ThemeSheet(
                current = vm.theme,
                onSelect = vm::selectTheme,
                onClose = { themeOpen = false },
            )
        }
    }
}

@Composable
private fun HomeContent(
    pageApps: List<AppEntry>,
    dockApps: List<AppEntry>,
    palette: Palette,
    homeTick: Int,
    onOpen: (AppEntry, Rect) -> Unit,
    onLong: (AppEntry) -> Unit,
    onSearch: () -> Unit,
    onTheme: () -> Unit,
) {
    BoxWithConstraints(
        Modifier
            .fillMaxSize()
            .statusBarsPadding()
            .navigationBarsPadding()
    ) {
        // Sisakan ruang untuk titik halaman (24) + tombol cari (44) + dock (104) + margin atas.
        val rows = ((maxHeight - 192.dp) / 104.dp).toInt().coerceIn(1, 8)
        val perPage = rows * COLUMNS
        val pages = remember(pageApps, perPage) {
            pageApps.chunked(perPage).ifEmpty { listOf(emptyList()) }
        }
        val pager = rememberPagerState(pageCount = { pages.size })

        LaunchedEffect(homeTick) {
            if (homeTick > 0 && pager.currentPage != 0) pager.animateScrollToPage(0)
        }

        Column(Modifier.fillMaxSize()) {
            Box(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .padding(top = 8.dp)
                    // Tekan lama di area kosong -> pengaturan tema
                    .pointerInput(Unit) { detectTapGestures(onLongPress = { onTheme() }) }
                    // Geser ke bawah -> pencarian
                    .pointerInput(Unit) {
                        var acc = 0f
                        detectVerticalDragGestures(
                            onDragStart = { acc = 0f },
                            onDragEnd = { if (acc > 140f) onSearch() },
                            onDragCancel = { acc = 0f },
                        ) { _, dy -> acc += dy }
                    }
            ) {
                HorizontalPager(state = pager, modifier = Modifier.fillMaxSize()) { i ->
                    PageGrid(pages[i], rows, palette, onOpen, onLong)
                }
            }

            PageDots(current = pager.currentPage, count = pages.size)
            SearchPill(palette, onSearch)
            Dock(dockApps, palette, onOpen, onLong)
        }
    }
}

@Composable
private fun PageGrid(
    apps: List<AppEntry>,
    rows: Int,
    palette: Palette,
    onOpen: (AppEntry, Rect) -> Unit,
    onLong: (AppEntry) -> Unit,
) {
    Column(
        Modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp)
    ) {
        for (r in 0 until rows) {
            Row(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
            ) {
                for (c in 0 until COLUMNS) {
                    val app = apps.getOrNull(r * COLUMNS + c)
                    Box(
                        Modifier
                            .weight(1f)
                            .fillMaxHeight(),
                        contentAlignment = Alignment.Center,
                    ) {
                        if (app != null) AppIcon(app, palette, true, onOpen, onLong)
                    }
                }
            }
        }
    }
}

@Composable
private fun PageDots(current: Int, count: Int) {
    Row(
        Modifier
            .fillMaxWidth()
            .height(24.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (count > 1) {
            repeat(count) { i ->
                val alpha by animateFloatAsState(if (i == current) 0.95f else 0.38f, label = "dot")
                Box(
                    Modifier
                        .padding(horizontal = 4.dp)
                        .size(7.dp)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = alpha))
                )
            }
        }
    }
}

@Composable
private fun SearchPill(palette: Palette, onClick: () -> Unit) {
    Box(
        Modifier
            .fillMaxWidth()
            .height(44.dp),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            Modifier
                .height(34.dp)
                .glass(RoundedCornerShape(17.dp), palette)
                .clickable(onClick = onClick)
                .padding(horizontal = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(
                Icons.Filled.Search,
                contentDescription = null,
                tint = palette.text.copy(alpha = 0.9f),
                modifier = Modifier.size(16.dp),
            )
            Spacer(Modifier.width(6.dp))
            Text("Cari", color = palette.text.copy(alpha = 0.9f), fontSize = 13.sp)
        }
    }
}

@Composable
private fun Dock(
    apps: List<AppEntry>,
    palette: Palette,
    onOpen: (AppEntry, Rect) -> Unit,
    onLong: (AppEntry) -> Unit,
) {
    Row(
        Modifier
            .padding(horizontal = 14.dp, vertical = 8.dp)
            .fillMaxWidth()
            .height(88.dp)
            .glass(RoundedCornerShape(34.dp), palette),
        horizontalArrangement = Arrangement.SpaceEvenly,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        apps.forEach { AppIcon(it, palette, false, onOpen, onLong) }
    }
}

/** Ikon aplikasi: squircle, efek tekan (mengecil + membal), tekan lama = menu. */
@Composable
fun AppIcon(
    app: AppEntry,
    palette: Palette,
    showLabel: Boolean,
    onOpen: (AppEntry, Rect) -> Unit,
    onLong: (AppEntry) -> Unit,
    modifier: Modifier = Modifier,
) {
    val haptic = LocalHapticFeedback.current
    var pressed by remember { mutableStateOf(false) }
    var bounds by remember { mutableStateOf(Rect.Zero) }
    val scale by animateFloatAsState(
        targetValue = if (pressed) 0.88f else 1f,
        animationSpec = spring(dampingRatio = 0.6f, stiffness = 500f),
        label = "press",
    )

    Column(
        modifier
            .graphicsLayer { scaleX = scale; scaleY = scale }
            .pointerInput(app) {
                detectTapGestures(
                    onPress = {
                        pressed = true
                        tryAwaitRelease()
                        pressed = false
                    },
                    onTap = { onOpen(app, bounds) },
                    onLongPress = {
                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                        onLong(app)
                    },
                )
            },
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Image(
            bitmap = app.icon,
            contentDescription = app.label,
            modifier = Modifier
                .size(60.dp)
                .onGloballyPositioned { bounds = it.boundsInWindow() }
                .clip(RoundedCornerShape(percent = 22)),
        )
        if (showLabel) {
            Text(
                text = app.label,
                color = palette.text,
                fontSize = 11.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.Center,
                style = TextStyle(shadow = Shadow(Color.Black.copy(alpha = 0.35f), blurRadius = 4f)),
                modifier = Modifier
                    .padding(top = 5.dp)
                    .width(72.dp),
            )
        }
    }
}
