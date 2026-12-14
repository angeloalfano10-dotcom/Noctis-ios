package tech.offhours.noctis.ui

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
                    Txt(sleepDuration(night.asleepSeconds) + " asleep", T.Big, P.primary, Modifier.semantics { contentDescription = "Asleep for ${sleepDuration(night.asleepSeconds)}" })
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
                    Glyph(Glyphs.Voice, tint = P.accent, size = 20.dp)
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
        night.runs.forEach { r ->
            val lane = lanes.indexOf(r.stage)
            val x0 = left + (r.start - night.start) / span * w
            val x1 = left + (r.end - night.start) / span * w
            drawRoundRect(colors[lane], Offset(x0, lane * laneH + laneH * 0.18f), Size((x1 - x0).coerceAtLeast(2f), laneH * 0.64f), CornerRadius(4.dp.toPx()))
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
        Canvas(Modifier.fillMaxWidth().height(90.dp).clearAndSetSemantics { }) {
            val span = (night.end - night.start).coerceAtLeast(1).toFloat()
            val peak = night.epochs.maxOfOrNull { it.level }?.coerceAtLeast(6.0) ?: 6.0
            night.epochs.forEach { e ->
                val x = (e.start - night.start) / span * size.width
                val h = (maxOf(0.7, e.level) / peak * size.height).toFloat().coerceAtMost(size.height)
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

@Composable
private fun WeekChart(week: List<Pair<LocalDate, SleepNight?>>) {
    val measurer = rememberTextMeasurer()
    val label = T.Footnote.copy(color = P.secondary)
    val bar = StageColors.Light
    val empty = P.fill
    val maxSecs = (week.mapNotNull { it.second?.asleepSeconds }.maxOrNull() ?: 8 * 3600L).coerceAtLeast(8 * 3600L).toFloat()
    val desc = week.joinToString(". ") { (d, n) -> d.dayOfWeek.getDisplayName(java.time.format.TextStyle.FULL, java.util.Locale.getDefault()) + ": " + (n?.takeIf { it.hasSleep }?.let { sleepDuration(it.asleepSeconds) } ?: "no night") }
    Canvas(Modifier.fillMaxWidth().height(150.dp).clearAndSetSemantics { contentDescription = desc }) {
        val slot = size.width / 7
        val plot = size.height - 24.dp.toPx()
        week.forEachIndexed { i, (d, n) ->
            val secs = n?.takeIf { it.hasSleep }?.asleepSeconds
            val h = if (secs == null) 6.dp.toPx() else (secs / maxSecs * (plot - 18.dp.toPx())).coerceAtLeast(6.dp.toPx())
            val x = i * slot + slot * 0.2f
            drawRoundRect(if (secs == null) empty else bar, Offset(x, plot - h), Size(slot * 0.6f, h), CornerRadius(6.dp.toPx()))
            if (secs != null) {
                val t = measurer.measure(sleepDuration(secs).replace(" min", "m").replace(" h ", "h "), label)
                drawText(t, topLeft = Offset(i * slot + (slot - t.size.width) / 2, plot - h - t.size.height - 2.dp.toPx()))
            }
            val day = measurer.measure(d.dayOfWeek.getDisplayName(java.time.format.TextStyle.SHORT, java.util.Locale.getDefault()).take(3), label)
            drawText(day, topLeft = Offset(i * slot + (slot - day.size.width) / 2, plot + 6.dp.toPx()))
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

    TabPage("Sleep", avatar) {
        if (ui.preview) PreviewNote(onLeavePreview)
        val last = ui.latestNight
        if (last != null) {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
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
                        Row(Modifier.fillMaxWidth().heightIn(min = 60.dp).clickable(onClickLabel = "Open the night") { open = n.id }
                            .padding(horizontal = 18.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically,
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

@Composable
fun PreviewNote(onLeave: () -> Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(P.accent.copy(alpha = 0.14f)).padding(start = 14.dp, top = 4.dp, bottom = 4.dp, end = 4.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Txt("Sample data. Nothing is sent or saved.", T.Small, P.primary, Modifier.weight(1f))
        SmallPill("Leave", onLeave)
    }
}

@Composable
private fun HowItWorks() {
    var open by remember { mutableStateOf(false) }
    Tile(padding = 0.dp) {
        DropdownRow("How it works", Glyphs.Info, open, { open = !open }) {
            Column {
                RowItem(Glyphs.Moon, "NOCTIS measures room sound", "Quiet stretches and short bursts help estimate sleep. Other people and pets can affect the result.")
                RowItem(Glyphs.Shield, "Nothing is recorded", "Every 30 seconds NOCTIS keeps a sound level and a count of bursts. Your phone gets those numbers in the morning.")
                RowItem(Glyphs.Device, "NOCTIS wakes you gently", "A wake window lets NOCTIS ring early when it hears stirring.")
                RowItem(Glyphs.Info, "Estimates, not measurements", "NOCTIS is not a medical device and doesn’t diagnose or treat any sleep condition.")
            }
        }
    }
}

@Composable
private fun NightPage(night: SleepNight, m: AppModel, onBack: () -> Unit) {
    var confirm by remember { mutableStateOf(false) }
    SubPage(night.title(m.clockNow()), onBack) {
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

    NightBackdrop {
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().verticalScroll(rememberScrollState()).padding(horizontal = Margin, vertical = 20.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(22.dp)) {
            Spacer(Modifier.height(12.dp))
            NoctisDevice(Modifier.widthIn(max = 200.dp).fillMaxWidth(0.5f), mood = Mood.Sleep, bloom = 0.6f, interactive = false)
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Txt("Good night" + (if (ui.name.isEmpty()) "." else ", ${ui.name}."), T.Hero, Night.Text, align = androidx.compose.ui.text.style.TextAlign.Center)
                Txt("On NOCTIS · ${sleepDuration(elapsed)}", T.Body, Night.Muted)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                Glyph(Glyphs.Voice, tint = Night.Lamp, size = 20.dp)
                Txt(when {
                    next == null -> "Check NOCTIS for your next alarm."
                    next.first.window > 0 -> "NOCTIS may wake you between ${Words.time(next.second.minusMinutes(next.first.window.toLong()).toInstant().toEpochMilli(), zone, is24)} and ${Words.time(next.second.toInstant().toEpochMilli(), zone, is24)}."
                    else -> "NOCTIS rings at ${Words.time(next.second.toInstant().toEpochMilli(), zone, is24)}."
                }, T.Body, Night.Text)
            }
            Spacer(Modifier.weight(1f, fill = false).heightIn(min = 12.dp))
            s.syncError?.let { Notice(it, NoticeKind.Error) }
            if (s.syncing) Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                EyesLoader(width = 56.dp, color = Night.Lamp); Txt("Bringing your night home", T.Body, Night.Muted)
            } else {
                HoldButton("Hold to end the night", "End the night and show how it went", { scope.launch { m.wakeUp() } })
                Txt("You can lock your phone. NOCTIS keeps the numbers for up to 16 hours.", T.Footnote, Night.Muted, align = androidx.compose.ui.text.style.TextAlign.Center)
                if (s.syncError != null) PillButton("Leave without report", { m.leaveReport() }, kind = Kind.Quiet, onNight = true)
                Txt("NOCTIS stops automatically after 16 hours.", T.Footnote, Night.Muted)
            }
        }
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
            Canvas(Modifier.matchParent()) {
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

private fun Modifier.matchParent() = this.fillMaxSize()
