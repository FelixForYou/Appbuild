package com.komiklix.app

import android.content.Context
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay

// ---------- Data ----------
data class Comic(
    val id: String, val title: String, val genre: String, val rating: String,
    val chapters: Int, val updated: String, val synopsis: String,
    val c1: Color, val c2: Color, val accent: Color
)

val CATALOG = listOf(
    Comic("youngest", "Swordmaster's Youngest Son", "Fantasi", "9.6", 132, "2 jam lalu",
        "Jin Runcandel, anak bungsu klan pedang terkuat di dunia, dibuang keluarganya karena dianggap tak berbakat. Dewa bayangan memberinya kesempatan kedua — kali ini ia kembali sebagai bayi dengan ingatan utuh, tekad merebut kembali namanya, dan membuktikan siapa swordmaster sejati.",
        Color(0xFF1B2A4A), Color(0xFF0A0F1E), Color(0xFFE8B84B)),
    Comic("stellar", "Star-Embracing Swordmaster", "Fantasi", "9.8", 151, "Kemarin",
        "Vlad, anak jalanan dari daerah kumuh, bermimpi menjadi ksatria. Setelah tersambar petir hitam, ia bisa mendengar suara dari pedang yang ia pegang. Dari gang sempit menuju medan perang, bintang redup pun tetap bintang bila ia ingin bersinar.",
        Color(0xFF2A1B4A), Color(0xFF0D0A1E), Color(0xFF9DB8FF)),
    Comic("academy", "Academy's Genius Swordmaster", "Akademi", "9.3", 168, "3 jam lalu",
        "Ronan, pendekar yang mati di medan perang, terbangun kembali di masa mudanya dan masuk akademi pedang paling bergengsi. Dengan pengalaman satu kehidupan penuh, ia bertekad mengubah nasibnya dan orang-orang yang dulu tak bisa ia selamatkan.",
        Color(0xFF123A2E), Color(0xFF07150F), Color(0xFF5FD6A5)),
    Comic("northern", "Legend of the Northern Blade", "Murim", "9.7", 202, "Tamat",
        "Jin Mu-Won, pewaris sekte pedang utara yang hancur karena fitnah, berlatih sendirian selama bertahun-tahun di reruntuhan sektenya. Saat ia akhirnya turun gunung, dunia murim akan mengingat kembali nama Pedang Utara.",
        Color(0xFF2E2A26), Color(0xFF100E0C), Color(0xFFE0D6C2)),
    Comic("blossoming", "Return of the Blossoming Blade", "Murim", "9.5", 188, "5 jam lalu",
        "Cheongmyeong, swordmaster legendaris sekte Gunung Hua, reinkarnasi 100 tahun setelah kematiannya. Sektenya kini di ambang kehancuran — dan ia bertekad membangkitkannya lagi, dengan caranya sendiri yang jauh dari kata sopan.",
        Color(0xFF4A1B2E), Color(0xFF1E0A12), Color(0xFFFF9DB8)),
    Comic("assassin", "The Reincarnated Assassin is a Swordmaster", "Fantasi", "9.4", 74, "1 hari lalu",
        "Pembunuh bayaran terhebat dikhianati dan dibunuh majikannya sendiri. Ia terlahir kembali sebagai anak keluarga terkuat di benua, membawa ingatan dan dendam kehidupan lamanya ke jalan pedang yang baru.",
        Color(0xFF3A1414), Color(0xFF160707), Color(0xFFFF7A59)),
)

val GENRES = listOf("Semua", "Fantasi", "Murim", "Akademi")

// ---------- Tema kaca bening ----------
val Bg = Color(0xFF07090D)
val Glass = Color(0x1FFFFFFF)
val GlassStrong = Color(0x2EFFFFFF)
val GlassEdge = Color(0x40FFFFFF)
val TextMain = Color(0xFFF4F6FA)
val TextDim = Color(0xFF9AA3B2)
val Gold = Color(0xFFE8B84B)

fun Modifier.glass(radius: Int = 20): Modifier = this
    .clip(RoundedCornerShape(radius.dp))
    .background(Glass)
    .border(1.dp, GlassEdge, RoundedCornerShape(radius.dp))

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme(colorScheme = darkColorScheme(background = Bg, surface = Bg)) {
                KomiklixApp()
            }
        }
    }
}

sealed interface Screen {
    data object Home : Screen
    data object Explore : Screen
    data object Library : Screen
    data class Detail(val comic: Comic) : Screen
    data class Reader(val comic: Comic, val chapter: Int) : Screen
}

@Composable
fun KomiklixApp() {
    val ctx = LocalContext.current
    val prefs = remember { ctx.getSharedPreferences("komiklix", Context.MODE_PRIVATE) }
    var splash by remember { mutableStateOf(true) }
    var screen by remember { mutableStateOf<Screen>(Screen.Home) }
    var bookmarks by remember {
        mutableStateOf(prefs.getStringSet("bookmarks", emptySet())?.toSet() ?: emptySet())
    }
    var progress by remember {
        mutableStateOf(CATALOG.associate { it.id to prefs.getInt("ch_${it.id}", 0) })
    }

    fun toggleBookmark(c: Comic) {
        bookmarks = if (c.id in bookmarks) bookmarks - c.id else bookmarks + c.id
        prefs.edit().putStringSet("bookmarks", bookmarks).apply()
    }
    fun saveProgress(c: Comic, ch: Int) {
        progress = progress + (c.id to maxOf(progress[c.id] ?: 0, ch))
        prefs.edit().putInt("ch_${c.id}", progress[c.id] ?: ch).apply()
    }

    LaunchedEffect(Unit) { delay(1400); splash = false }

    Box(Modifier.fillMaxSize().background(Bg)) {
        // cahaya ambient dari warna cover unggulan, tembus blur
        Box(Modifier.size(340.dp).offset(x = (-90).dp, y = (-70).dp)
            .background(Color(0xFF2A4A8A).copy(alpha = .55f), CircleShape).blur(90.dp))
        Box(Modifier.size(300.dp).align(Alignment.BottomEnd).offset(x = 110.dp, y = 90.dp)
            .background(Color(0xFF8A5A2A).copy(alpha = .4f), CircleShape).blur(90.dp))

        if (splash) {
            Column(Modifier.fillMaxSize(), Arrangement.Center, Alignment.CenterHorizontally) {
                Image(painterResource(R.drawable.logo_kx), "Logo Komiklix",
                    Modifier.size(112.dp).clip(RoundedCornerShape(26.dp)), contentScale = ContentScale.Crop)
                Spacer(Modifier.height(18.dp))
                Text("Komiklix", color = TextMain, fontSize = 30.sp, fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Serif)
                Text("Baca manhwa tanpa iklan", color = TextDim, fontSize = 13.sp)
            }
            return@Box
        }

        when (val s = screen) {
            is Screen.Detail -> DetailScreen(s.comic, s.comic.id in bookmarks,
                progress[s.comic.id] ?: 0,
                onBack = { screen = Screen.Home },
                onBookmark = { toggleBookmark(s.comic) },
                onRead = { ch -> saveProgress(s.comic, ch); screen = Screen.Reader(s.comic, ch) })
            is Screen.Reader -> ReaderScreen(s.comic, s.chapter,
                onBack = { screen = Screen.Detail(s.comic) },
                onChapter = { ch -> saveProgress(s.comic, ch); screen = Screen.Reader(s.comic, ch) })
            else -> {
                Column(Modifier.fillMaxSize()) {
                    when (s) {
                        Screen.Home -> HomeScreen(progress,
                            onOpen = { screen = Screen.Detail(it) },
                            onRead = { c, ch -> saveProgress(c, ch); screen = Screen.Reader(c, ch) })
                        Screen.Explore -> ExploreScreen(onOpen = { screen = Screen.Detail(it) })
                        Screen.Library -> LibraryScreen(bookmarks, progress,
                            onOpen = { screen = Screen.Detail(it) },
                            onExplore = { screen = Screen.Explore })
                        else -> {}
                    }
                }
                // dock navigasi kaca melayang
                Row(
                    Modifier.align(Alignment.BottomCenter).padding(bottom = 18.dp)
                        .glass(999).padding(horizontal = 10.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    DockItem(Icons.Filled.Home, "Beranda", s == Screen.Home) { screen = Screen.Home }
                    DockItem(Icons.Filled.Explore, "Jelajah", s == Screen.Explore) { screen = Screen.Explore }
                    DockItem(Icons.Filled.CollectionsBookmark, "Perpustakaan", s == Screen.Library) { screen = Screen.Library }
                }
            }
        }
    }
}

@Composable
fun DockItem(icon: ImageVector, label: String, active: Boolean, onClick: () -> Unit) {
    Row(
        Modifier.clip(RoundedCornerShape(999.dp))
            .background(if (active) GlassStrong else Color.Transparent)
            .clickable { onClick() }.padding(horizontal = 14.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, label, tint = if (active) TextMain else TextDim, modifier = Modifier.size(20.dp))
        if (active) {
            Spacer(Modifier.width(6.dp))
            Text(label, color = TextMain, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
fun Header() {
    Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Image(painterResource(R.drawable.logo_kx), "Komiklix",
            Modifier.size(38.dp).clip(RoundedCornerShape(10.dp)), contentScale = ContentScale.Crop)
        Spacer(Modifier.width(10.dp))
        Column {
            Text("Komiklix", color = TextMain, fontSize = 19.sp, fontWeight = FontWeight.Bold,
                fontFamily = FontFamily.Serif)
            Text("Swordmaster pilihan hari ini", color = TextDim, fontSize = 11.sp)
        }
    }
}

/** Cover digambar sendiri: gradasi + siluet pedang + panel komik, bukan sampul resmi. */
@Composable
fun CoverArt(comic: Comic, modifier: Modifier = Modifier) {
    Box(modifier.clip(RoundedCornerShape(14.dp))
        .background(Brush.verticalGradient(listOf(comic.c1, comic.c2)))) {
        Canvas(Modifier.fillMaxSize()) {
            val w = size.width; val h = size.height
            // panel-panel komik samar
            val panel = Color.White.copy(alpha = .07f)
            drawRect(panel, Offset(w * .08f, h * .08f), androidx.compose.ui.geometry.Size(w * .38f, h * .3f))
            drawRect(panel, Offset(w * .54f, h * .08f), androidx.compose.ui.geometry.Size(w * .38f, h * .3f))
            drawRect(panel, Offset(w * .08f, h * .46f), androidx.compose.ui.geometry.Size(w * .84f, h * .2f))
            // bilah pedang diagonal
            val blade = Path().apply {
                moveTo(w * .30f, h * .88f); lineTo(w * .78f, h * .18f)
                lineTo(w * .86f, h * .12f); lineTo(w * .84f, h * .24f)
                lineTo(w * .40f, h * .92f); close()
            }
            drawPath(blade, Brush.linearGradient(
                listOf(Color.White.copy(alpha = .95f), comic.accent), Offset(0f, h), Offset(w, 0f)))
            // gagang
            drawLine(comic.accent, Offset(w * .24f, h * .80f), Offset(w * .42f, h * .96f), strokeWidth = w * .045f)
            drawCircle(comic.accent, w * .035f, Offset(w * .22f, h * .98f))
        }
        Text(comic.title, color = TextMain, fontSize = 13.sp, fontWeight = FontWeight.Bold,
            fontFamily = FontFamily.Serif, maxLines = 3, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.align(Alignment.BottomStart).padding(10.dp))
    }
}

@Composable
fun SectionTitle(text: String) {
    Text(text, color = TextMain, fontSize = 17.sp, fontWeight = FontWeight.Bold,
        modifier = Modifier.padding(start = 20.dp, top = 22.dp, bottom = 10.dp))
}

@Composable
fun HomeScreen(progress: Map<String, Int>, onOpen: (Comic) -> Unit, onRead: (Comic, Int) -> Unit) {
    val featured = CATALOG[0]
    val continuing = CATALOG.filter { (progress[it.id] ?: 0) > 0 }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 110.dp)) {
        item { Header() }
        item {
            // unggulan
            Box(Modifier.padding(horizontal = 20.dp).glass(24).clickable { onOpen(featured) }) {
                Row(Modifier.padding(16.dp)) {
                    CoverArt(featured, Modifier.width(118.dp).height(168.dp))
                    Spacer(Modifier.width(16.dp))
                    Column(Modifier.weight(1f)) {
                        Text("UNGGULAN", color = Gold, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                        Spacer(Modifier.height(4.dp))
                        Text(featured.title, color = TextMain, fontSize = 20.sp,
                            fontWeight = FontWeight.Bold, fontFamily = FontFamily.Serif)
                        Spacer(Modifier.height(6.dp))
                        Text("★ ${featured.rating}  •  ${featured.chapters} chapter  •  ${featured.genre}",
                            color = TextDim, fontSize = 12.sp)
                        Spacer(Modifier.height(10.dp))
                        Text(featured.synopsis, color = TextDim, fontSize = 12.sp,
                            maxLines = 4, overflow = TextOverflow.Ellipsis)
                        Spacer(Modifier.height(12.dp))
                        Button(onClick = { onRead(featured, maxOf(1, progress[featured.id] ?: 1)) },
                            colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = Color.Black),
                            shape = RoundedCornerShape(999.dp)) {
                            Icon(Icons.Filled.PlayArrow, null, Modifier.size(18.dp))
                            Spacer(Modifier.width(4.dp))
                            Text(if ((progress[featured.id] ?: 0) > 0) "Lanjut Ch. ${progress[featured.id]}" else "Baca Ch. 1",
                                fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }
        }
        if (continuing.isNotEmpty()) {
            item { SectionTitle("Lanjut Baca") }
            item {
                LazyRow(contentPadding = PaddingValues(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    items(continuing) { c ->
                        Column(Modifier.width(120.dp).clickable { onOpen(c) }) {
                            CoverArt(c, Modifier.width(120.dp).height(160.dp))
                            Spacer(Modifier.height(6.dp))
                            Text(c.title, color = TextMain, fontSize = 12.sp, maxLines = 1,
                                overflow = TextOverflow.Ellipsis)
                            Text("Terakhir Ch. ${progress[c.id]} dari ${c.chapters}",
                                color = TextDim, fontSize = 11.sp)
                            Spacer(Modifier.height(4.dp))
                            LinearProgressIndicator(
                                progress = { (progress[c.id] ?: 0).toFloat() / c.chapters },
                                modifier = Modifier.fillMaxWidth().height(3.dp).clip(RoundedCornerShape(99.dp)),
                                color = Gold, trackColor = GlassStrong)
                        }
                    }
                }
            }
        }
        item { SectionTitle("Update Terbaru") }
        items(CATALOG) { c ->
            Row(Modifier.padding(horizontal = 20.dp, vertical = 5.dp).fillMaxWidth()
                .glass(18).clickable { onOpen(c) }.padding(12.dp),
                verticalAlignment = Alignment.CenterVertically) {
                CoverArt(c, Modifier.width(52.dp).height(70.dp))
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(c.title, color = TextMain, fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text("Chapter ${c.chapters}  •  ${c.updated}", color = TextDim, fontSize = 12.sp)
                }
                Text("★ ${c.rating}", color = Gold, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
            }
        }
        item { SectionTitle("Sedang Ramai") }
        item {
            LazyRow(contentPadding = PaddingValues(horizontal = 20.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                items(CATALOG.sortedByDescending { it.rating }) { c ->
                    Column(Modifier.width(128.dp).clickable { onOpen(c) }) {
                        CoverArt(c, Modifier.width(128.dp).height(172.dp))
                        Spacer(Modifier.height(6.dp))
                        Text(c.title, color = TextMain, fontSize = 12.sp, maxLines = 2,
                            overflow = TextOverflow.Ellipsis)
                        Text("★ ${c.rating}  •  ${c.genre}", color = TextDim, fontSize = 11.sp)
                    }
                }
            }
        }
    }
}

@Composable
fun ExploreScreen(onOpen: (Comic) -> Unit) {
    var query by remember { mutableStateOf("") }
    var genre by remember { mutableStateOf("Semua") }
    val filtered = CATALOG.filter {
        (genre == "Semua" || it.genre == genre) &&
            it.title.contains(query, ignoreCase = true)
    }
    Column(Modifier.fillMaxSize().padding(top = 14.dp)) {
        Text("Jelajah", color = TextMain, fontSize = 24.sp, fontWeight = FontWeight.Bold,
            fontFamily = FontFamily.Serif, modifier = Modifier.padding(horizontal = 20.dp))
        Spacer(Modifier.height(12.dp))
        OutlinedTextField(
            value = query, onValueChange = { query = it },
            placeholder = { Text("Cari judul manhwa…", color = TextDim) },
            leadingIcon = { Icon(Icons.Filled.Search, null, tint = TextDim) },
            singleLine = true, shape = RoundedCornerShape(999.dp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedTextColor = TextMain, unfocusedTextColor = TextMain,
                focusedBorderColor = GlassEdge, unfocusedBorderColor = GlassEdge,
                focusedContainerColor = Glass, unfocusedContainerColor = Glass),
            modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp))
        Spacer(Modifier.height(12.dp))
        Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 20.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            GENRES.forEach { g ->
                val active = g == genre
                Text(g, color = if (active) Color.Black else TextMain, fontSize = 13.sp,
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.clip(RoundedCornerShape(999.dp))
                        .background(if (active) Color.White else Glass)
                        .border(1.dp, GlassEdge, RoundedCornerShape(999.dp))
                        .clickable { genre = g }.padding(horizontal = 16.dp, vertical = 8.dp))
            }
        }
        Spacer(Modifier.height(14.dp))
        if (filtered.isEmpty()) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text("Tidak ada judul yang cocok.\nCoba kata kunci lain.", color = TextDim,
                    fontSize = 14.sp)
            }
        } else {
            LazyVerticalGrid(GridCells.Fixed(3),
                contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 110.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)) {
                items(filtered) { c ->
                    Column(Modifier.clickable { onOpen(c) }) {
                        CoverArt(c, Modifier.fillMaxWidth().aspectRatio(0.72f))
                        Spacer(Modifier.height(6.dp))
                        Text(c.title, color = TextMain, fontSize = 12.sp, maxLines = 2,
                            overflow = TextOverflow.Ellipsis)
                        Text("★ ${c.rating}  •  ${c.chapters} ch", color = TextDim, fontSize = 11.sp)
                    }
                }
            }
        }
    }
}

@Composable
fun LibraryScreen(bookmarks: Set<String>, progress: Map<String, Int>,
                  onOpen: (Comic) -> Unit, onExplore: () -> Unit) {
    val saved = CATALOG.filter { it.id in bookmarks }
    Column(Modifier.fillMaxSize().padding(top = 14.dp)) {
        Text("Perpustakaan", color = TextMain, fontSize = 24.sp, fontWeight = FontWeight.Bold,
            fontFamily = FontFamily.Serif, modifier = Modifier.padding(horizontal = 20.dp))
        Text(if (saved.isEmpty()) "Belum ada yang tersimpan" else "${saved.size} judul tersimpan",
            color = TextDim, fontSize = 13.sp, modifier = Modifier.padding(horizontal = 20.dp, vertical = 4.dp))
        if (saved.isEmpty()) {
            Column(Modifier.fillMaxSize().padding(bottom = 90.dp),
                Arrangement.Center, Alignment.CenterHorizontally) {
                Image(painterResource(R.drawable.logo_kx), null,
                    Modifier.size(72.dp).clip(RoundedCornerShape(18.dp)), contentScale = ContentScale.Crop)
                Spacer(Modifier.height(14.dp))
                Text("Perpustakaanmu masih kosong", color = TextMain, fontSize = 16.sp,
                    fontWeight = FontWeight.SemiBold)
                Text("Simpan judul favoritmu dari halaman detail,\nnanti muncul di sini.", color = TextDim,
                    fontSize = 13.sp)
                Spacer(Modifier.height(16.dp))
                Button(onClick = onExplore,
                    colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = Color.Black),
                    shape = RoundedCornerShape(999.dp)) { Text("Jelajah judul", fontWeight = FontWeight.SemiBold) }
            }
        } else {
            LazyColumn(contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 10.dp, bottom = 110.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)) {
                items(saved) { c ->
                    Row(Modifier.fillMaxWidth().glass(18).clickable { onOpen(c) }.padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        CoverArt(c, Modifier.width(52.dp).height(70.dp))
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text(c.title, color = TextMain, fontSize = 14.sp,
                                fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(if ((progress[c.id] ?: 0) > 0) "Terakhir Ch. ${progress[c.id]} dari ${c.chapters}"
                                 else "Belum dibaca  •  ${c.chapters} chapter",
                                color = TextDim, fontSize = 12.sp)
                        }
                        Icon(Icons.Filled.Bookmark, null, tint = Gold, modifier = Modifier.size(20.dp))
                    }
                }
            }
        }
    }
}

@Composable
fun DetailScreen(comic: Comic, bookmarked: Boolean, lastChapter: Int,
                 onBack: () -> Unit, onBookmark: () -> Unit, onRead: (Int) -> Unit) {
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 40.dp)) {
        item {
            Box {
                CoverArt(comic, Modifier.fillMaxWidth().height(300.dp))
                Box(Modifier.fillMaxWidth().height(300.dp)
                    .background(Brush.verticalGradient(listOf(Color.Transparent, Bg))))
                IconButton(onClick = onBack,
                    modifier = Modifier.padding(16.dp).glass(999)) {
                    Icon(Icons.Filled.ArrowBack, "Kembali", tint = TextMain)
                }
            }
            Column(Modifier.padding(horizontal = 20.dp)) {
                Text(comic.title, color = TextMain, fontSize = 26.sp, fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Serif)
                Spacer(Modifier.height(6.dp))
                Text("★ ${comic.rating}  •  ${comic.genre}  •  ${comic.chapters} chapter  •  Update ${comic.updated}",
                    color = TextDim, fontSize = 13.sp)
                Spacer(Modifier.height(14.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Button(onClick = { onRead(maxOf(1, lastChapter)) },
                        colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = Color.Black),
                        shape = RoundedCornerShape(999.dp), modifier = Modifier.weight(1f)) {
                        Icon(Icons.Filled.PlayArrow, null, Modifier.size(18.dp))
                        Spacer(Modifier.width(4.dp))
                        Text(if (lastChapter > 0) "Lanjut Ch. $lastChapter" else "Baca Ch. 1",
                            fontWeight = FontWeight.SemiBold)
                    }
                    OutlinedButton(onClick = onBookmark, shape = RoundedCornerShape(999.dp),
                        colors = ButtonDefaults.outlinedButtonColors(contentColor = TextMain),
                        border = androidx.compose.foundation.BorderStroke(1.dp, GlassEdge)) {
                        Icon(if (bookmarked) Icons.Filled.Bookmark else Icons.Filled.BookmarkBorder,
                            null, Modifier.size(18.dp), tint = if (bookmarked) Gold else TextMain)
                        Spacer(Modifier.width(4.dp))
                        Text(if (bookmarked) "Tersimpan" else "Simpan")
                    }
                }
                Spacer(Modifier.height(16.dp))
                Text("Sinopsis", color = TextMain, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(6.dp))
                Text(comic.synopsis, color = TextDim, fontSize = 14.sp, lineHeight = 21.sp)
                Spacer(Modifier.height(20.dp))
                Text("Daftar Chapter", color = TextMain, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(10.dp))
            }
        }
        items((comic.chapters downTo 1).toList()) { ch ->
            val read = ch <= lastChapter
            Row(Modifier.padding(horizontal = 20.dp, vertical = 4.dp).fillMaxWidth()
                .glass(16).clickable { onRead(ch) }.padding(horizontal = 16.dp, vertical = 13.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Text("Chapter $ch", color = if (read) TextDim else TextMain, fontSize = 14.sp,
                    fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
                if (read) Icon(Icons.Filled.CheckCircle, "Sudah dibaca",
                    tint = Gold, modifier = Modifier.size(18.dp))
                else Icon(Icons.Filled.ChevronRight, null, tint = TextDim, modifier = Modifier.size(18.dp))
            }
        }
    }
}

@Composable
fun ReaderScreen(comic: Comic, chapter: Int, onBack: () -> Unit, onChapter: (Int) -> Unit) {
    Box(Modifier.fillMaxSize().background(Color(0xFF0B0D11))) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())
            .padding(horizontal = 14.dp, vertical = 84.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)) {
            // panel pratinjau digambar sendiri (katalog contoh, bukan halaman asli)
            repeat(6) { i ->
                Box(Modifier.fillMaxWidth().aspectRatio(0.78f).clip(RoundedCornerShape(12.dp))
                    .background(Brush.verticalGradient(
                        listOf(comic.c1.copy(alpha = .85f), comic.c2)))) {
                    Canvas(Modifier.fillMaxSize()) {
                        val w = size.width; val h = size.height
                        val panel = Color.White.copy(alpha = .08f)
                        drawRect(panel, Offset(w * .07f, h * .07f),
                            androidx.compose.ui.geometry.Size(w * .86f, h * .38f))
                        drawRect(panel, Offset(w * .07f, h * .53f),
                            androidx.compose.ui.geometry.Size(w * .4f, h * .4f))
                        drawRect(panel, Offset(w * .53f, h * .53f),
                            androidx.compose.ui.geometry.Size(w * .4f, h * .4f))
                        val blade = Path().apply {
                            moveTo(w * (.25f + i * .06f), h * .9f)
                            lineTo(w * (.72f + i * .03f), h * .16f)
                            lineTo(w * (.8f + i * .03f), h * .1f)
                            lineTo(w * (.78f + i * .03f), h * .22f)
                            lineTo(w * (.35f + i * .06f), h * .94f); close()
                        }
                        drawPath(blade, Brush.linearGradient(
                            listOf(Color.White.copy(alpha = .9f), comic.accent),
                            Offset(0f, h), Offset(w, 0f)))
                    }
                    Text("Panel ${i + 1}", color = TextDim, fontSize = 11.sp,
                        modifier = Modifier.align(Alignment.BottomEnd).padding(10.dp))
                }
            }
            Text("Pratinjau katalog contoh — halaman chapter asli belum tersambung ke sumber komik.",
                color = TextDim, fontSize = 12.sp, modifier = Modifier.padding(vertical = 8.dp))
        }
        // bar atas kaca melayang
        Row(Modifier.align(Alignment.TopCenter).padding(top = 14.dp, start = 16.dp, end = 16.dp)
            .fillMaxWidth().glass(999).padding(horizontal = 8.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = onBack) {
                Icon(Icons.Filled.ArrowBack, "Kembali", tint = TextMain)
            }
            Column(Modifier.weight(1f)) {
                Text(comic.title, color = TextMain, fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text("Chapter $chapter", color = TextDim, fontSize = 11.sp)
            }
        }
        // bar bawah kaca melayang
        Row(Modifier.align(Alignment.BottomCenter).padding(bottom = 18.dp)
            .glass(999).padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextButton(onClick = { if (chapter > 1) onChapter(chapter - 1) },
                enabled = chapter > 1) {
                Icon(Icons.Filled.ChevronLeft, null, tint = if (chapter > 1) TextMain else TextDim)
                Text("Sebelumnya", color = if (chapter > 1) TextMain else TextDim, fontSize = 13.sp)
            }
            Text("Ch. $chapter / ${comic.chapters}", color = TextDim, fontSize = 12.sp)
            TextButton(onClick = { if (chapter < comic.chapters) onChapter(chapter + 1) },
                enabled = chapter < comic.chapters) {
                Text("Berikutnya", color = if (chapter < comic.chapters) TextMain else TextDim, fontSize = 13.sp)
                Icon(Icons.Filled.ChevronRight, null,
                    tint = if (chapter < comic.chapters) TextMain else TextDim)
            }
        }
    }
}
