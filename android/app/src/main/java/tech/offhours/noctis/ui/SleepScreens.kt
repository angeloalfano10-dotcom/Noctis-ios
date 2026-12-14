package tech.offhours.noctis.ui

import androidx.compose.foundation.border
import androidx.compose.foundation.shape.CircleShape
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import tech.offhours.noctis.AppModel
import tech.offhours.noctis.Ui
import tech.offhours.noctis.data.SleepNight
import tech.offhours.noctis.data.SleepStage
import tech.offhours.noctis.data.SleepTrend
import tech.offhours.noctis.data.sleepDuration
import tech.offhours.noctis.data.sleepDurationPadded
import java.time.LocalDate
import java.time.ZoneId

object StageColors {
    val Deep = Color(0xFF4E5BD6)
    val Light = Color(0xFF8EA2FF)
    val Rem = Color(0xFFC47BE4)
    @Composable fun awake() = P.accent
    @Composable fun of(s: SleepStage) = when (s) { SleepStage.Deep -> Deep; SleepStage.Light -> Light; SleepStage.Rem -> Rem; SleepStage.Awake -> awake() }
}

/** 0 to 1 once, a moment after a chart first shows: bars grow in from nothing. Straight to 1 with reduced motion. */
@Composable
fun rememberGrow(delayMs: Long = 150): Float {
    val reduce = rememberReducedMotion()
    val a = remember { Animatable(if (reduce) 1f else 0f) }
    LaunchedEffect(Unit) { if (a.value < 1f) { delay(delayMs); a.animateTo(1f, spring(dampingRatio = 0.9f, stiffness = 90f)) } }
    return a.value
}

const val ESTIMATE_LINE = "Estimated from room sound. Not a medical measurement."

private fun is24(ctx: android.content.Context) = android.text.format.DateFormat.is24HourFormat(ctx)

/** One night, read back as three questions, one card each. Used for last night, any night in the list, and the morning. */
@Composable
fun NightReport(night: SleepNight, m: AppModel) {
    val ctx = LocalContext.current
    val zone = m.clockNow().zone
    Column(verticalArrangement = Arrangement.spacedBy(28.dp)) {
        LabeledSection("How long did I sleep?") { NightSummary(night, zone, is24(ctx)) }
        if (night.hasSleep) LabeledSection("When did I sleep deeply?") {
            Tile {
                Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    Hypnogram(night, zone, is24(ctx))
                    Txt(breakdown(night), T.Small, P.secondary, Modifier.clearAndSetSemantics { })
                }
            }
        }
        LabeledSection("What did NOCTIS hear?") { Tile { RoomActivity(night) } }
    }
}

fun breakdown(n: SleepNight): String {
    val parts = listOf(SleepStage.Deep to "Deep", SleepStage.Light to "light", SleepStage.Rem to "dream (REM)", SleepStage.Awake to "awake").mapNotNull { (s, name) ->
        val d = n.seconds(s)
        if (d >= 60) "$name ${sleepDuration(d)}" else null
    }
    return if (parts.isEmpty()) "" else parts.joinToString(", ") + "."
}

fun wokeLine(wakings: Int) = when (wakings) { 0 -> "Didn’t wake up"; 1 -> "Woke up once"; else -> "Woke up $wakings times" }

@Composable
fun NightSummary(night: SleepNight, zone: ZoneId, is24: Boolean) {
    Tile {
        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
            if (night.hasSleep) {
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    val count = rememberGrow(120)      // the hours count up to the night's total, as the iPhone's numbers roll in
                    Txt(sleepDuration((night.asleepSeconds * count).toLong() / 60 * 60) + " asleep", T.Big, P.primary,
                        Modifier.clearAndSetSemantics { contentDescription = "Asleep for ${sleepDuration(night.asleepSeconds)}" })
                    Txt(ESTIMATE_LINE, T.Footnote, P.secondary)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Txt(sleepDuration(night.seconds(SleepStage.Deep)) + " deep", T.Headline, modifier = Modifier.weight(1f))
                    Txt(wokeLine(night.wakings), T.Headline, modifier = Modifier.weight(1f))
                }
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Txt("Too little sleep to read", T.Headline)
                    Txt(ESTIMATE_LINE, T.Footnote, P.secondary)
                }
            }
            Txt("In bed ${Words.time(night.start, zone, is24)} to ${Words.time(night.end, zone, is24)}, ${sleepDuration(night.inBedSeconds)}", T.Small, P.secondary)
            night.lightWake?.let { w ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Glyph(Glyphs.Alarm, tint = P.accent, size = 20.dp)
                    Txt("NOCTIS woke you at a light moment, ${Words.time(w, zone, is24)}.", T.Small, P.primary)
                }
            }
        }
    }
}

/** The phases as four lanes, deep at the bottom: when, and for how long. */
@Composable
fun Hypnogram(night: SleepNight, zone: ZoneId, is24: Boolean) {
    val measurer = rememberTextMeasurer()
    val labelStyle = T.Footnote.copy(color = P.secondary)
    val lanes = listOf(SleepStage.Awake, SleepStage.Rem, SleepStage.Light, SleepStage.Deep)
    val colors = lanes.map { StageColors.of(it) }
    val hair = P.hair
    val desc = "Sleep phases from ${Words.time(night.start, zone, is24)} to ${Words.time(night.end, zone, is24)}. ${breakdown(night)}"
    val grow = rememberGrow()
    Canvas(Modifier.fillMaxWidth().height(170.dp).clearAndSetSemantics { contentDescription = desc }) {
        val left = 74.dp.toPx()
        val bottom = size.height - 22.dp.toPx()
        val laneH = bottom / 4
        val span = (night.end - night.start).coerceAtLeast(1).toFloat()
        val w = size.width - left
        lanes.forEachIndexed { i, s ->
            val y = i * laneH
            drawLine(hair, Offset(left, y + laneH), Offset(size.width, y + laneH), 1f)
            val label = when (s) { SleepStage.Awake -> "Awake"; SleepStage.Rem -> "Dream"; SleepStage.Light -> "Light"; SleepStage.Deep -> "Deep" }
            val layout = measurer.measure(label, labelStyle)
            drawText(layout, topLeft = Offset(0f, y + (laneH - layout.size.height) / 2))
        }
        // The night draws itself from left to right, each bar rising into its lane.
        night.runs.forEach { r ->
            val lane = lanes.indexOf(r.stage)
            val f = (r.start - night.start) / span
            val local = ((grow * 1.25f - f) / 0.25f).coerceIn(0f, 1f)
            if (local <= 0f) return@forEach
            val x0 = left + f * w
            val x1 = left + (r.end - night.start) / span * w
            val bh = laneH * 0.64f * local
            drawRoundRect(colors[lane], Offset(x0, lane * laneH + laneH * 0.5f - bh / 2), Size((x1 - x0).coerceAtLeast(2f), bh), CornerRadius(4.dp.toPx()))
        }
        // the time axis: start, middle, end
        listOf(0f, 0.5f, 1f).forEach { f ->
            val t = Words.time(night.start + (span * f).toLong(), zone, is24)
            val layout = measurer.measure(t, labelStyle)
            val x = (left + w * f - layout.size.width * f).coerceAtLeast(0f)
            drawText(layout, topLeft = Offset(x, bottom + 4.dp.toPx()))
        }
    }
}

@Composable
fun RoomActivity(night: SleepNight) {
    val bursts = night.bursts
    val missing = maxOf(0, (night.inBedSeconds / 30).toInt() - night.epochs.size)
    val amber = P.accent
    val calm = Color(0xFF879EFF)
    Column(verticalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.semantics(mergeDescendants = true) { }) {
        Txt("$bursts short sound bursts", T.Headline)
        val grow = rememberGrow(250)
        Canvas(Modifier.fillMaxWidth().height(90.dp).clearAndSetSemantics { }) {
            val span = (night.end - night.start).coerceAtLeast(1).toFloat()
            val peak = night.epochs.maxOfOrNull { it.level }?.coerceAtLeast(6.0) ?: 6.0
            night.epochs.forEach { e ->
                val x = (e.start - night.start) / span * size.width
                val h = (maxOf(0.7, e.level) / peak * size.height).toFloat().coerceAtMost(size.height) * grow
                drawRect(if (e.movements > 0) amber else calm, Offset(x, size.height - h), Size((size.width * 30_000f / span).coerceAtLeast(1f), h))
            }
        }
        Txt("Taller bars mean a louder room. Amber marks short bursts. Gaps are missing readings.", T.Small, P.secondary)
        if (missing > 0) Txt("${sleepDuration(missing * 30L)} without readings", T.Small, P.secondary)
    }
}

/** A night in the list: when, how long, and a thumbnail of its phases. */
@Composable
fun PhaseStrip(night: SleepNight, modifier: Modifier = Modifier) {
    val colors = SleepStage.entries.associateWith { StageColors.of(it) }
    Canvas(modifier.clearAndSetSemantics { }) {
        val span = (night.end - night.start).coerceAtLeast(1).toFloat()
        night.runs.forEach { r ->
            val x0 = (r.start - night.start) / span * size.width
            val x1 = (r.end - night.start) / span * size.width
            val d = r.stage.depth / 3f
            val hgt = size.height * (0.34f + 0.66f * d)
            drawRect(colors.getValue(r.stage), Offset(x0, size.height - hgt), Size((x1 - x0).coerceAtLeast(1f), hgt))
        }
    }
}

/** The week as the iPhone draws it: one bar a night, deep at the bottom, then light, then dream sleep on top, with a dashed
 *  line at the average. The bars grow in when the chart first shows. */
@Composable
private fun WeekChart(week: List<Pair<LocalDate, SleepNight?>>) {
    val measurer = rememberTextMeasurer()
    val label = T.Footnote.copy(color = P.secondary)
    val small = T.Caption.copy(color = P.secondary, fontWeight = androidx.compose.ui.text.font.FontWeight.Medium)
    val empty = P.fill
    val hair = P.hair
    val ink = P.secondary
    val grow = rememberGrow(200)
    val real = week.mapNotNull { it.second?.takeIf { n -> n.hasSleep } }
    val avg = SleepTrend.averageAsleep(real)
    val top = ((week.mapNotNull { it.second?.asleepSeconds }.maxOrNull() ?: 0L).coerceAtLeast(8 * 3600L) / 3600f).let { kotlin.math.ceil(it / 2f) * 2f } * 3600f
    val desc = week.joinToString(". ") { (d, n) -> d.dayOfWeek.getDisplayName(java.time.format.TextStyle.FULL, java.util.Locale.getDefault()) + ": " + (n?.takeIf { it.hasSleep }?.let { sleepDuration(it.asleepSeconds) } ?: "no night") }
    Canvas(Modifier.fillMaxWidth().height(170.dp).clearAndSetSemantics { contentDescription = desc }) {
        val axis = 34.dp.toPx()
        val plotW = size.width - axis
        val slot = plotW / 7
        val plot = size.height - 24.dp.toPx()
        val y = { secs: Float -> plot - secs / top * (plot - 8.dp.toPx()) }
        // the hours at the side: 0 h, the middle, the top
        listOf(0f, top / 2, top).forEach { v ->
            val yy = y(v)
            drawLine(hair, Offset(0f, yy), Offset(plotW, yy), 1f, pathEffect = if (v == 0f) null else androidx.compose.ui.graphics.PathEffect.dashPathEffect(floatArrayOf(2.dp.toPx(), 3.dp.toPx())))
            val t = measurer.measure("${(v / 3600).toInt()} h", small)
            drawText(t, topLeft = Offset(plotW + 6.dp.toPx(), yy - t.size.height / 2))
        }
        week.forEachIndexed { i, (d, n) ->
            val x = i * slot + slot * 0.22f
            val bw = slot * 0.56f
            val night = n?.takeIf { it.hasSleep }
            if (night == null) drawRoundRect(empty, Offset(x, plot - 5.dp.toPx()), Size(bw, 5.dp.toPx()), CornerRadius(3.dp.toPx()))
            else {
                val local = ((grow * 1.3f - i * 0.05f) / 1f).coerceIn(0f, 1f)
                var base = plot
                listOf(SleepStage.Deep to StageColors.Deep, SleepStage.Light to StageColors.Light, SleepStage.Rem to StageColors.Rem).forEach { (st, c) ->
                    val hh = night.seconds(st) / top * (plot - 8.dp.toPx()) * local
                    if (hh > 0f) {
                        drawRoundRect(c, Offset(x, base - hh), Size(bw, hh), CornerRadius(minOf(5.dp.toPx(), hh / 2)))
                        base -= hh + 1.5f
                    }
                }
            }
            val day = measurer.measure(d.dayOfWeek.getDisplayName(java.time.format.TextStyle.SHORT, java.util.Locale.getDefault()).take(1), label)
            drawText(day, topLeft = Offset(i * slot + (slot - day.size.width) / 2, plot + 6.dp.toPx()))
        }
        if (avg != null) {
            val yy = y(avg.toFloat())
            drawLine(ink.copy(alpha = 0.7f * grow), Offset(0f, yy), Offset(plotW, yy), 1.5f, pathEffect = androidx.compose.ui.graphics.PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx())))
            val t = measurer.measure("Average ${sleepDurationPadded(avg)}", small.copy(color = ink))
            drawText(t, topLeft = Offset(plotW - t.size.width, yy - t.size.height - 3.dp.toPx()), alpha = grow)
        }
    }
}

// ---------------------------------------------------------------- the Sleep tab

@Composable
fun SleepTab(ui: Ui, m: AppModel, avatar: @Composable () -> Unit, onLeavePreview: () -> Unit) {
    val actions = LocalActions.current
    val ctx = LocalContext.current
    val now = m.clockNow()
    var open by remember { mutableStateOf<String?>(null) }
    val openNight = ui.nights.firstOrNull { it.id == open }
    BackHandler(openNight != null) { open = null }

    if (openNight != null) { NightPage(openNight, m, onBack = { open = null }); return }

    TabPage("Sleep", avatar, banner = if (ui.preview) ({ PreviewNote(onLeavePreview) }) else null) {
        val last = ui.latestNight
        if (last != null) {
            Column(Modifier.rise(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Txt(last.title(now), T.Section, P.primary, Modifier.semantics { heading() })
                NightReport(last, m)
            }
            val week = (6 downTo 0).map { back ->
                val d = now.toLocalDate().minusDays(back.toLong())
                d to ui.nights.firstOrNull { it.wakeDay(now.zone) == d }
            }
            val real = week.mapNotNull { it.second }
            val avg = SleepTrend.averageAsleep(real)
            LabeledSection("This week", avg?.let {
                "Average ${sleepDurationPadded(it)}. Time asleep on ${if (real.size == 1) "the one night" else "the ${real.size} nights"} NOCTIS tracked in the last seven days."
            }) { Tile { WeekChart(week) } }
            if (ui.nights.size > 1) LabeledSection("Earlier nights") {
                Tile(padding = 0.dp) {
                    ui.nights.drop(1).take(30).forEachIndexed { i, n ->
                        if (i > 0) Hairline()
                        Row(Modifier.fillMaxWidth().heightIn(min = 60.dp).pressable({ open = n.id }, label = "Open the night", scale = 1f, dim = 0.55f)
                            .padding(horizontal = 16.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                            Column(Modifier.weight(1f)) {
                                Txt(n.title(now), T.Label)
                                Txt(if (n.hasSleep) sleepDuration(n.asleepSeconds) + " asleep" else "Too little sleep to read", T.Small, P.secondary)
                            }
                            PhaseStrip(n, Modifier.width(84.dp).height(22.dp))
                            Chevron()
                        }
                    }
                }
            }
        } else {
            NightWindow(hour = now.hour + now.minute / 60f) {
                Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                    NoctisDevice(Modifier.width(120.dp).align(Alignment.CenterHorizontally), mood = Mood.Sleep, bloom = 0.35f)
                    Txt("Your first night shows here", T.Hero, Night.Text)
                    Txt("Start sleep on NOCTIS tonight, and your estimate arrives here in the morning.", T.Body, Night.Muted)
                    PillButton("Go to Tonight", { actions.tab(MainTab.Tonight) }, onNight = true)
                }
            }
        }
        HowItWorks()
    }
}

/** "Preview, sample data" in a capsule under the title, with a way out, as on the iPhone. */
@Composable
fun PreviewNote(onLeave: () -> Unit) {
    Row(Modifier.rise().fillMaxWidth().heightIn(min = 46.dp).clip(PillShape).background(P.card).border(0.5.dp, P.hair, PillShape)
        .padding(start = 18.dp, end = 4.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Box(Modifier.size(8.dp).clip(CircleShape).background(P.accent))
        Txt("Preview, sample data", T.Small, P.primary, Modifier.weight(1f))
        Box(Modifier.heightIn(min = 44.dp).clip(PillShape).pressable(onLeave, label = "Leave preview").padding(horizontal = 14.dp), contentAlignment = Alignment.Center) {
            Txt("Leave", T.Eyebrow, P.accent)
        }
    }
}

@Composable
private fun HowItWorks() {
    var open by remember { mutableStateOf(false) }
    Tile(padding = 0.dp) {
        DropdownRow("How it works", Glyphs.Info, open, { open = !open }) {
            Column {
                Hairline(RowInset)
                RowItem(Glyphs.Moon, "NOCTIS measures room sound", "Quiet stretches and short bursts help estimate sleep. Other people and pets can affect the result.")
                Hairline(RowInset)
                RowItem(Glyphs.Shield, "Nothing is recorded", "Every 30 seconds NOCTIS keeps a sound level and a count of bursts. Your phone gets those numbers in the morning.")
                Hairline(RowInset)
                RowItem(Glyphs.Device, "NOCTIS wakes you gently", "A wake window lets NOCTIS ring early when it hears stirring.")
                Hairline(RowInset)
                RowItem(Glyphs.Info, "Estimates, not measurements", "NOCTIS is not a medical device and doesn’t diagnose or treat any sleep condition.")
            }
        }
    }
}

@Composable
private fun NightPage(night: SleepNight, m: AppModel, onBack: () -> Unit) {
    var confirm by remember { mutableStateOf(false) }
    SubPage(night.title(m.clockNow()), onBack, "Sleep") {
        NightReport(night, m)
        PillButton("Delete this night", { confirm = true }, kind = Kind.Destructive)
        Footnote("It’s removed from this phone. NOCTIS holds the last readings until it restarts or another night begins.")
    }
    if (confirm) AlertDialog(onDismissRequest = { confirm = false }, containerColor = P.card,
        title = { Txt("Delete this night?", T.Headline) }, text = { Txt("It’s removed from this phone.", T.Body, P.secondary) },
        confirmButton = { TextButton({ confirm = false; m.deleteNight(night.id); onBack() }) { Txt("Delete", T.Button, P.error) } },
        dismissButton = { TextButton({ confirm = false }) { Txt("Cancel", T.Button, P.secondary) } })
}

// ---------------------------------------------------------------- the night, and the morning

/** Shown while NOCTIS is tracking: the phone is out of the way, and this is how to end the night. */
@Composable
fun SleepModeScreen(ui: Ui, m: AppModel) = ForceDark {
    val s = ui.sleep
    val ctx = LocalContext.current
    val zone = m.clockNow().zone
    val is24 = is24(ctx)
    val elapsed by produceState(0L, s.started) { while (true) { value = ((System.currentTimeMillis() - (s.started ?: System.currentTimeMillis())) / 1000).coerceAtLeast(0); delay(30_000) } }
    val scope = rememberCoroutineScope()
    val next = ui.nextAlarm(m.clockNow())

    // The screen fades to almost nothing after a little while, so it doesn't light the room. A touch brings it back.
    var awake by remember { mutableStateOf(true) }
    var touches by remember { mutableIntStateOf(0) }
    LaunchedEffect(touches) { awake = true; delay(10_000); awake = false }
    val dim by androidx.compose.animation.core.animateFloatAsState(if (awake) 1f else 0.18f,
        if (awake) Pace.page() else tween(2400), label = "dim")
    val now = rememberClock(m)
    Box(Modifier.fillMaxSize().background(Color.Black).pointerInput(Unit) { awaitEachGesture { awaitFirstDown(requireUnconsumed = false); touches++ } }) {
        NightSky(Modifier.matchParentSize(), now.hour + now.minute / 60f, strength = 1.2f)
        Box(Modifier.matchParentSize().background(Color.Black.copy(alpha = 0.35f)))
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().graphicsLayer { alpha = dim }.padding(bottom = 8.dp),
            horizontalAlignment = Alignment.CenterHorizontally) {
            Row(Modifier.padding(top = 12.dp).clip(PillShape).background(Color.White.copy(alpha = 0.08f)).padding(horizontal = 14.dp, vertical = 8.dp)
                .semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                PulseDot()
                Txt(if (elapsed >= 16 * 3600) "16 hours reached · Collect report" else "On NOCTIS · ${sleepDuration(elapsed)}", T.Small, Color.White)
            }
            Spacer(Modifier.weight(1f).heightIn(min = 12.dp))
            Txt(Words.clock(now.hour, now.minute, is24), TextStyle(fontFamily = Rounded, fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold, fontSize = 84.sp,
                lineHeight = 92.sp, fontFeatureSettings = "tnum", letterSpacing = (-0.01).em), Color.White.copy(alpha = 0.92f), align = TextAlign.Center)
            Txt(now.format(java.time.format.DateTimeFormatter.ofPattern("EEEE d MMMM", java.util.Locale.getDefault())), T.Body, Color.White.copy(alpha = 0.72f))
            NoctisDevice(Modifier.padding(top = 28.dp).width(150.dp), mood = Mood.Sleep, bloom = 0.25f, interactive = false)
            s.syncError?.let {
                Txt(it, T.Small, Color.White, Modifier.padding(16.dp), align = TextAlign.Center)
                PillButton("Leave without report", { m.leaveReport() }, kind = Kind.Quiet, onNight = true, modifier = Modifier.padding(horizontal = 32.dp))
                Txt("NOCTIS stops automatically after 16 hours.", T.Footnote, Color.White.copy(alpha = 0.72f))
            }
            Spacer(Modifier.weight(1f).heightIn(min = 12.dp))
            Row(Modifier.padding(horizontal = 32.dp).padding(bottom = 20.dp).semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalAlignment = Alignment.CenterVertically) {
                if (next != null) Glyph(Glyphs.Alarm, tint = Night.Lamp, size = 20.dp)
                Txt(when {
                    next == null -> "Check NOCTIS for your next alarm."
                    next.first.window > 0 -> "NOCTIS may wake you between ${Words.time(next.second.minusMinutes(next.first.window.toLong()).toInstant().toEpochMilli(), zone, is24)} and ${Words.time(next.second.toInstant().toEpochMilli(), zone, is24)}."
                    else -> "NOCTIS rings at ${Words.time(next.second.toInstant().toEpochMilli(), zone, is24)}."
                }, T.Small, if (next == null) Color.White.copy(alpha = 0.72f) else Color.White)
            }
            Box(Modifier.padding(horizontal = 32.dp).padding(bottom = 12.dp)) {
                if (s.syncing) Row(Modifier.fillMaxWidth().heightIn(min = 52.dp), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                    EyesLoader(width = 46.dp, color = Night.Lamp); Spacer(Modifier.width(12.dp)); Txt("Bringing your night home", T.Body, Color.White.copy(alpha = 0.72f))
                } else HoldButton("Hold to end the night", "End the night and show how it went", { scope.launch { m.wakeUp() } })
            }
            Txt("You can lock your phone. NOCTIS keeps the numbers for up to 16 hours.", T.Footnote, Color.White.copy(alpha = 0.72f),
                Modifier.padding(horizontal = 40.dp), align = TextAlign.Center)
        }
    }
}

/** A soft amber dot with a ring that keeps spreading out from it, while NOCTIS listens. */
@Composable
private fun PulseDot() {
    val reduce = rememberReducedMotion()
    val t = if (reduce) 0f else androidx.compose.animation.core.rememberInfiniteTransition(label = "pulse").animateFloat(0f, 1f,
        androidx.compose.animation.core.infiniteRepeatable(tween<Float>(1800)), label = "p").value
    Canvas(Modifier.size(8.dp)) {
        drawCircle(Night.Lamp.copy(alpha = 0.35f * (1f - t)), radius = size.minDimension / 2 * (1f + 1.4f * t))
        drawCircle(Night.Lamp)
    }
}

/** The morning: dawn, a greeting, and the night read back. */
@Composable
fun MorningScreen(ui: Ui, m: AppModel) {
    val night = ui.sleep.finished
    var hop by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) { delay(500); hop++ }
    Column(Modifier.fillMaxSize().background(P.page).verticalScroll(rememberScrollState()).statusBarsPadding().navigationBarsPadding()
        .padding(horizontal = Margin).padding(top = 12.dp, bottom = 32.dp), verticalArrangement = Arrangement.spacedBy(24.dp)) {
        val rise = remember { Animatable(0f) }
        LaunchedEffect(Unit) { rise.animateTo(1f, tween(1800)) }
        Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(30.dp)).background(Brush.verticalGradient(listOf(Color(0xFF10122A), Color(0xFF3B2A4A), Color(0xFFC8794A), Color(0xFFFFC27A))))) {
            Canvas(Modifier.matchParentSize()) {
                val r = size.width * (0.35f + 0.5f * rise.value)
                drawCircle(Brush.radialGradient(listOf(Color(0xFFFFE2B0).copy(alpha = 0.75f), Color.Transparent), center = Offset(size.width / 2, size.height), radius = r), r, Offset(size.width / 2, size.height))
            }
            Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                NoctisDevice(Modifier.width(120.dp), hopSignal = hop, bloom = 0.6f)
                Txt(if (ui.name.isEmpty()) "Good morning." else "Good morning, ${ui.name}.", T.Hero, Night.Text, Modifier.fillMaxWidth().semantics { heading() })
            }
        }
        if (night != null) {
            if (ui.sleep.finishedTooShort) Tile { Txt("NOCTIS needs ten minutes of room readings to estimate a night.", T.Body) }
            else NightReport(night, m)
        }
        PillButton("Done", { m.closeMorning() })
    }
}

