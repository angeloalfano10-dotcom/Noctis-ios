package tech.offhours.noctis.data

import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.Base64
import java.util.Locale
import java.util.UUID
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

// Sleep, as far as NOCTIS can hear it from the bedside table.
//
// NOCTIS's own microphone keeps only numbers: how loud each 30-second slice of the night was above the room's quiet, and how many
// short bursts (a body turning over, a rustle of the covers) it heard. No sound is kept, and this phone never listens. From those
// numbers the night is split into phases (awake, light, deep, dream sleep). Sound can't see the brain, so the phases are an
// estimate: movement says light or awake, long stillness early in the night says deep, stillness with small twitches late in a
// sleep cycle says dream (REM) sleep. The screens say "estimated" wherever a phase is shown.

/** A phase of sleep, as estimated from sound. */
enum class SleepStage(val depth: Int, val title: String) {
    Awake(0, "Awake"), Rem(1, "Dream sleep"), Light(2, "Light sleep"), Deep(3, "Deep sleep")
}

/** What NOCTIS heard in one slice of the night. */
data class SleepEpoch(
    /** Start of the slice, epoch milliseconds. */
    val start: Long,
    /** How loud the slice was above the room's quiet, in decibels (0 is the room's own hum). */
    val level: Double = 0.0,
    /** Short bursts of sound: a turn, a rustle of the covers. */
    val movements: Int = 0,
) {
    /** How much the slice says "not asleep". */
    val activity: Double get() = min(movements, 6).toDouble()

    companion object { const val SECONDS = 30L; const val MS = SECONDS * 1000 }
}

/** Estimates the phase of each slice. Actigraphy-style: activity is smoothed over the minutes around each slice, and a slice is
 *  asleep when that stays low. Inside sleep, a 90-minute cycle decides where deep and dream sleep can fall, and the sound itself
 *  decides whether they did. */
object SleepStager {
    private const val CYCLE = 180          // one sleep cycle, in slices
    private const val ONSET_RUN = 20       // ten minutes of quiet before sleep counts as begun

    fun stages(epochs: List<SleepEpoch>): List<SleepStage> {
        val n = epochs.size
        if (n == 0) return emptyList()
        val activity = epochs.map { it.activity }

        // Smoothed activity: the minutes before a slice weigh more than the ones after it.
        val weights = listOf(-4 to 0.06, -3 to 0.08, -2 to 0.12, -1 to 0.18, 0 to 0.3, 1 to 0.14, 2 to 0.08)
        val asleep = BooleanArray(n)
        for (i in 0 until n) {
            var s = 0.0
            for ((k, w) in weights) if (i + k in 0 until n) s += w * activity[i + k]
            asleep[i] = s < 0.55
        }

        // Rescoring: a short stretch of "sleep" inside a long wake is still wake.
        var i = 0
        while (i < n) {
            if (!asleep[i]) { i++; continue }
            var j = i
            while (j < n && asleep[j]) j++
            val before = wakeRun(i, asleep)
            if (j - i < 4 && before >= 10) for (k in i until j) asleep[k] = false
            i = j
        }

        val result = MutableList(n) { SleepStage.Awake }
        val onset = firstSustainedSleep(asleep) ?: return result
        val lastSleep = asleep.indexOfLast { it }.takeIf { it >= 0 } ?: onset

        var still = 0
        for (k in onset..lastSleep) {
            if (!asleep[k]) { result[k] = SleepStage.Awake; still = 0; continue }
            still = if (activity[k] == 0.0) still + 1 else 0
            val sinceOnset = k - onset
            val cycleIndex = sinceOnset / CYCLE
            val phase = (sinceOnset % CYCLE).toDouble() / CYCLE

            // Deep sleep sits early in each cycle and fades from cycle to cycle.
            val deepEnd = max(0.2, 0.6 - 0.12 * cycleIndex)
            val deepPossible = cycleIndex < 4 && phase >= 0.12 && phase <= deepEnd
            // Dream sleep closes each cycle and grows later in the night. Never in the first hour.
            val remStart = max(0.55, 0.82 - 0.07 * cycleIndex)
            val remPossible = sinceOnset >= 120 && phase >= remStart

            result[k] = when {
                deepPossible && still >= 6 && epochs[k].level < 12 -> SleepStage.Deep
                remPossible && activity[k] <= 1 -> SleepStage.Rem
                else -> SleepStage.Light
            }
        }
        return result
    }

    /** Where sleep begins: the first ten minutes in a row that are all asleep. */
    internal fun firstSustainedSleep(asleep: BooleanArray): Int? {
        var run = 0
        for ((i, a) in asleep.withIndex()) {
            run = if (a) run + 1 else 0
            if (run >= ONSET_RUN) return i - ONSET_RUN + 1
        }
        return null
    }

    private fun wakeRun(index: Int, asleep: BooleanArray): Int {
        var count = 0
        var k = index - 1
        while (k >= 0 && !asleep[k]) { count++; k-- }
        return count
    }
}

/** One tracked night: what NOCTIS heard, the phases estimated from it, and how it ended. */
class SleepNight(
    val id: String = UUID.randomUUID().toString(),
    /** Epoch milliseconds. */
    val start: Long,
    val end: Long,
    val epochs: List<SleepEpoch>,
    /** When NOCTIS woke the owner at a light moment, if it did. */
    val lightWake: Long? = null,
    /** Whether this night is invented, for the preview. */
    val sample: Boolean = false,
) {
    /** Phases are worked out from the slices every time, so a better estimate reaches old nights too. */
    val stages: List<SleepStage> = SleepStager.stages(epochs)

    private val slice get() = SleepEpoch.MS

    val onsetIndex: Int? get() = stages.indexOfFirst { it != SleepStage.Awake }.takeIf { it >= 0 }
    val lastSleepIndex: Int? get() = stages.indexOfLast { it != SleepStage.Awake }.takeIf { it >= 0 }
    val fellAsleep: Long? get() = onsetIndex?.let { epochs[it].start }
    val wokeUp: Long? get() = lastSleepIndex?.let { epochs[it].start + slice }

    /** Seconds in a phase, between falling asleep and waking. */
    fun seconds(stage: SleepStage): Long {
        val a = onsetIndex
        val b = lastSleepIndex
        if (a == null || b == null) return if (stage == SleepStage.Awake) (end - start) / 1000 else 0
        return stages.subList(a, b + 1).count { it == stage } * SleepEpoch.SECONDS
    }

    val asleepSeconds: Long get() = seconds(SleepStage.Light) + seconds(SleepStage.Deep) + seconds(SleepStage.Rem)
    val inBedSeconds: Long get() = (end - start) / 1000

    /** Times sleep was broken by two minutes or more awake. */
    val wakings: Int get() {
        val a = onsetIndex ?: return 0
        val b = lastSleepIndex ?: return 0
        var count = 0
        var run = 0
        for (i in a..b) {
            if (stages[i] == SleepStage.Awake) run++ else { if (run >= 4) count++; run = 0 }
        }
        return count
    }

    /** Whether there was enough sleep to say anything: half an hour. */
    val hasSleep: Boolean get() = asleepSeconds >= 30 * 60

    val bursts: Int get() = epochs.sumOf { it.movements }

    /** Phases as runs, for a chart. */
    data class Run(val stage: SleepStage, val start: Long, val end: Long)
    val runs: List<Run> get() {
        val out = ArrayList<Run>()
        for ((i, s) in stages.withIndex()) {
            val t = epochs[i].start
            val last = out.lastOrNull()
            if (last != null && last.stage == s && last.end == t) out[out.size - 1] = last.copy(end = t + slice)
            else out.add(Run(s, t, t + slice))
        }
        return out
    }

    /** The day the night belongs to: the morning it ended. */
    fun wakeDay(zone: ZoneId = ZoneId.systemDefault()): LocalDate = Instant.ofEpochMilli(end).atZone(zone).toLocalDate()

    /** "Last night", "Friday night", "Monday 7 December". */
    fun title(now: ZonedDateTime): String {
        val morning = wakeDay(now.zone)
        val days = java.time.temporal.ChronoUnit.DAYS.between(morning, now.toLocalDate())
        val evening = morning.minusDays(1)
        val weekday = evening.dayOfWeek.getDisplayName(java.time.format.TextStyle.FULL, Locale.getDefault())
        return when {
            days <= 0 -> "Last night"
            days < 7 -> "$weekday night"
            else -> "$weekday ${evening.dayOfMonth} ${evening.month.getDisplayName(java.time.format.TextStyle.FULL, Locale.getDefault())}"
        }
    }

    fun json(): JSONObject = jsonOf(
        "id" to id, "start" to start, "end" to end,
        "epochs" to epochs.toJson { JSONArray().put((it.start - start) / 1000).put((it.level * 10).roundToInt() / 10.0).put(it.movements) },
        "lightWake" to lightWake, "sample" to (if (sample) true else null))

    companion object {
        fun from(j: JSONObject): SleepNight? = try {
            val start = j.getLong("start")
            val epochs = j.getJSONArray("epochs").let { a ->
                (0 until a.length()).map { val e = a.getJSONArray(it); SleepEpoch(start + e.getLong(0) * 1000, e.getDouble(1), e.getInt(2)) }
            }
            SleepNight(j.getString("id"), start, j.getLong("end"), epochs, if (j.has("lightWake") && !j.isNull("lightWake")) j.getLong("lightWake") else null, j.bool("sample"))
        } catch (e: Exception) { null }

        /** One night from NOCTIS's report: one byte per 30 seconds, upper nibble the level in 2 dB steps, lower nibble the
         *  bursts, FF a missing reading. Null when the report isn't the one asked for. */
        fun decode(reply: JSONObject, id: String, startSeconds: Long): SleepNight? {
            if (reply.optDouble("start", -1.0).toLong() != startSeconds) return null
            val text = reply.optString("data")
            val bytes = try { Base64.getDecoder().decode(text) } catch (e: Exception) { return null }
            if (bytes.size > 1920) return null
            val startMs = startSeconds * 1000
            val epochs = bytes.withIndex().mapNotNull { (i, b) ->
                val v = b.toInt() and 0xFF
                if (v == 255) null else SleepEpoch(startMs + i * SleepEpoch.MS, (v shr 4) * 2.0, v and 15)
            }
            val end = startMs + bytes.size * SleepEpoch.MS
            val wake = reply.doubleOrNull("wake")?.takeIf { it > 0 }?.let { (it * 1000).toLong() }
            return SleepNight(id, startMs, end, epochs, wake?.takeIf { it in startMs..end })
        }
    }
}

object SleepTrend {
    /** The average time asleep over the nights given, ignoring nights without sleep. */
    fun averageAsleep(nights: List<SleepNight>): Long? {
        val real = nights.filter { it.hasSleep }
        return if (real.isEmpty()) null else real.sumOf { it.asleepSeconds } / real.size
    }

    /** How much the time of falling asleep varies, in minutes. */
    fun bedtimeSpread(nights: List<SleepNight>, zone: ZoneId = ZoneId.systemDefault()): Double? {
        val minutes = nights.mapNotNull { n ->
            val t = n.fellAsleep?.takeIf { n.hasSleep } ?: return@mapNotNull null
            val z = Instant.ofEpochMilli(t).atZone(zone)
            var m = (z.hour * 60 + z.minute).toDouble()
            if (m < 12 * 60) m += 24 * 60
            m
        }
        if (minutes.size < 2) return null
        val mean = minutes.average()
        return sqrt(minutes.sumOf { (it - mean) * (it - mean) } / minutes.size)
    }
}

/** "7 h 25 min", "45 min". */
fun sleepDuration(seconds: Long): String {
    val total = (seconds / 60.0).roundToInt()
    val h = total / 60
    val m = total % 60
    return when { h == 0 -> "$m min"; m == 0 -> "$h h"; else -> "$h h $m min" }
}

/** "7 h 04 min": minutes always two digits, so an average reads the same width every week. */
fun sleepDurationPadded(seconds: Long): String {
    val total = (seconds / 60.0).roundToInt()
    return if (total / 60 == 0) "${total % 60} min" else String.format(Locale.US, "%d h %02d min", total / 60, total % 60)
}

/** Invented nights, for the preview (Look around with sample data) and for tests. */
object SampleSleep {
    private class SplitMix64(var state: Long) {
        fun next(): Long {
            state += -0x61c8864680b583ebL
            var z = state
            z = (z xor (z ushr 30)) * -0x40a7b892e31b1a47L
            z = (z xor (z ushr 27)) * -0x6b2fb644ecceee15L
            return z xor (z ushr 31)
        }
        fun unit(): Double = (next() ushr 11).toDouble() / (1L shl 53).toDouble()
    }

    /** A plausible night: in bed at 23:20, asleep by about 23:40, a few stirs, a short waking around 3:42, a light moment at
     *  6:48 inside the alarm's window. Deterministic, so pictures are the same every run. */
    fun night(endingOn: LocalDate, zone: ZoneId = ZoneId.systemDefault(), seed: Long = 7, shiftMinutes: Int = 0): SleepNight {
        val rng = SplitMix64(seed)
        val morning = endingOn.atStartOfDay(zone).toInstant().toEpochMilli()
        val start = morning - 40 * 60_000L + shiftMinutes * 60_000L
        val end = morning + (6 * 3600 + 48 * 60) * 1000L
        val count = ((end - start) / SleepEpoch.MS).toInt()
        val epochs = ArrayList<SleepEpoch>()
        for (i in 0 until count) {
            val t = start + i * SleepEpoch.MS
            val minute = i / 2.0
            var level = 2 + rng.unit() * 3
            var moves = 0
            if (minute < 18) moves = (rng.unit() * 4).toInt() + 1
            else {
                val phase = ((minute - 18) % 90) / 90
                if (phase > 0.92 || phase < 0.03) moves = if (rng.unit() < 0.5) 2 else 1
                else if (phase > 0.78) moves = if (rng.unit() < 0.25) 1 else 0
                else if (rng.unit() < 0.03) moves = 1
            }
            if (minute > 150 && minute < 205 && rng.unit() < 0.7) level += 8
            if (kotlin.math.abs(minute - 262) < 4) moves = 3
            if (minute > 444) moves = 2
            epochs.add(SleepEpoch(t, (level * 10).roundToInt() / 10.0, moves))
        }
        return SleepNight(String.format(Locale.US, "00000000-0000-0000-0000-%012x", seed), start, end, epochs.filter { it.start < end }, end, true)
    }

    fun week(endingOn: LocalDate, zone: ZoneId = ZoneId.systemDefault()): List<SleepNight> =
        (0 until 7).map { back -> night(endingOn.minusDays(back.toLong()), zone, 7L + back, listOf(0, 25, -15, 40, 10, -30, 55)[back]) }
}
