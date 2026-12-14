package tech.offhours.noctis

import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import tech.offhours.noctis.data.*
import tech.offhours.noctis.ui.Words
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.Base64

class SleepAndAlarmsTest {
    private val utc = ZoneId.of("UTC")
    private fun night(minutes: Int, startMs: Long = 0, shape: (Int) -> SleepEpoch) =
        (0 until minutes * 2).map { i -> shape(i).copy(start = startMs + i * SleepEpoch.MS) }

    @Test fun aStillNightHasEveryPhaseInTheRightPlace() {
        val epochs = night(8 * 60) { i -> SleepEpoch(0, 3.0, if (i % 37 == 0) 1 else 0) }
        val stages = SleepStager.stages(epochs)
        assertEquals(epochs.size, stages.size)
        assertTrue(SleepStage.Deep in stages); assertTrue(SleepStage.Rem in stages); assertTrue(SleepStage.Light in stages)
        assertFalse("no dream sleep in the first hour", SleepStage.Rem in stages.subList(0, 120))
        assertTrue("deep sleep comes early", stages.subList(0, 480).count { it == SleepStage.Deep } > stages.subList(480, stages.size).count { it == SleepStage.Deep })
        assertTrue("dream sleep comes late", stages.subList(480, stages.size).count { it == SleepStage.Rem } > stages.subList(0, 480).count { it == SleepStage.Rem })
    }

    @Test fun restlessnessBeforeSleepIsAwake() {
        val epochs = night(120) { i -> SleepEpoch(0, 3.0, if (i < 40) 3 else 0) }
        assertEquals(SleepStage.Awake, SleepNight(start = 0, end = 120 * 60_000L, epochs = epochs).stages[0])
    }

    @Test fun noSleepAtAllSaysSo() {
        val n = SleepNight(start = 0, end = 3_600_000, epochs = night(60) { SleepEpoch(0, 10.0, 4) })
        assertFalse(n.hasSleep); assertEquals(0L, n.asleepSeconds)
    }

    @Test fun theSampleNightLooksLikeANightAndItsRunsHaveNoGaps() {
        val n = SampleSleep.night(LocalDate.of(2026, 12, 13), utc)
        assertTrue(n.hasSleep)
        assertTrue(n.asleepSeconds > 5 * 3600)
        n.runs.zipWithNext().forEach { (a, b) -> assertEquals(a.end, b.start); assertNotEquals(a.stage, b.stage) }
    }

    @Test fun aNightSurvivesBeingSavedAndItsPhasesAreWorkedOutAgain() {
        val n = SampleSleep.night(LocalDate.of(2026, 12, 13), utc)
        val text = n.json().toString()
        assertFalse(text.contains("\"stages\""))
        assertTrue(text.length < 60_000)
        val back = SleepNight.from(JSONObject(text))!!
        assertEquals(n.stages, back.stages)
        assertEquals(n.asleepSeconds, back.asleepSeconds)
    }

    @Test fun theBoardsBytesBecomeSlicesAndGapsAreDropped() {
        // upper nibble: level in 2 dB steps, lower: bursts, FF: missing
        val bytes = byteArrayOf(0x32, 0x00, 0xFF.toByte(), 0x51)
        val reply = JSONObject().put("data", Base64.getEncoder().encodeToString(bytes)).put("start", 1_000_000).put("wake", 1_000_000 + 60)
        val n = SleepNight.decode(reply, "x", 1_000_000)!!
        assertEquals(3, n.epochs.size)
        assertEquals(6.0, n.epochs[0].level, 0.0); assertEquals(2, n.epochs[0].movements)
        assertEquals(10.0, n.epochs[2].level, 0.0); assertEquals(1, n.epochs[2].movements)
        assertEquals("the missing slice leaves a gap, not a quiet one", 1_000_000_000L + 3 * SleepEpoch.MS, n.epochs[2].start)
        assertEquals(1_000_000_000L + 4 * SleepEpoch.MS, n.end)
    }

    // ---------------------------------------------------------------- alarms

    private fun at(y: Int, mo: Int, d: Int, h: Int, mi: Int) = ZonedDateTime.of(y, mo, d, h, mi, 0, 0, utc)

    @Test fun weekdayAlarmsSkipTheWeekend() {
        val a = DeviceAlarm("a1", 6, 30, listOf(1, 2, 3, 4, 5), 30, true)
        val friEvening = at(2026, 12, 11, 22, 0)       // Friday 11 Dec 2026
        assertEquals(at(2026, 12, 14, 6, 30), a.next(friEvening))
        assertEquals(at(2026, 12, 11, 6, 30), a.next(at(2026, 12, 10, 23, 0)))
    }

    @Test fun anAlarmThatIsOffNeverRings() = assertNull(DeviceAlarm("a1", 6, 30, on = false).next(at(2026, 12, 11, 22, 0)))

    @Test fun theNextOfSeveral() {
        val list = listOf(DeviceAlarm("a1", 6, 30, listOf(1, 2, 3, 4, 5)), DeviceAlarm("a2", 9, 0, listOf(6, 7), 0))
        val (alarm, time) = DeviceAlarm.nextRing(list, at(2026, 12, 11, 22, 0))!!       // Friday night: Saturday 09:00 comes first
        assertEquals("a2", alarm.id); assertEquals(at(2026, 12, 12, 9, 0), time)
    }

    @Test fun onTheWire() {
        val j = DeviceAlarm("a1", 6, 5, listOf(5, 1, 1, 9), 30, true, tone = 2).json()
        assertEquals("06:05", j.getString("time"))
        assertEquals(listOf(1, 5), (0 until j.getJSONArray("days").length()).map { j.getJSONArray("days").getInt(it) })
        assertEquals(30, j.getInt("window")); assertEquals(2, j.getInt("tone")); assertTrue(j.getBoolean("on"))
        val back = DeviceAlarm.from(j)!!
        assertEquals(6, back.hour); assertEquals(5, back.minute); assertEquals(listOf(1, 5), back.days)
    }

    @Test fun noAlarmsInTheStateMeansNoctisCantTakeThem() {
        assertNull(RemoteState.from(JSONObject("""{"board":"NOCTIS"}""")).alarms)
        assertNotNull(RemoteState.from(JSONObject("""{"board":"NOCTIS","alarms":[]}""")).alarms)
    }

    @Test fun timesRead() {
        assertEquals("6:30 AM", Words.clock(6, 30, false)); assertEquals("18:05", Words.clock(18, 5, true))
        assertEquals("12:00 AM", Words.clock(0, 0, false))
        assertEquals("7 h 25 min", sleepDuration(7 * 3600 + 25 * 60L)); assertEquals("45 min", sleepDuration(45 * 60L))
    }
}

class WireBudgetTest {
    @Test fun unitsAreHowPythonWritesJson() {
        assertEquals(3, WireBudget.units("abc")); assertEquals(6, WireBudget.units("é")); assertEquals(24, WireBudget.units("γεια"))
        assertEquals(12, WireBudget.units("🌙")); assertEquals(9, WireBudget.units("a\"b\\c\n")); assertEquals(6, WireBudget.units("\u0001")); assertEquals(0, WireBudget.units(""))
    }
    @Test fun everydayContentFits() {
        val ai = AiSettings(nickname = "Angelo", about = "I like quiet mornings. ".repeat(21))
        val people = (1..12).map { Contact("Person $it", "person$it@example.com") }
        assertTrue(WireBudget.fits(ai, people)); assertTrue(WireBudget.used(ai, people) < WireBudget.LIMIT)
    }
    @Test fun fiveHundredLettersOfGreekDoNot() {
        assertFalse(WireBudget.fits(AiSettings(nickname = "Άγγελος", about = "α".repeat(500)), emptyList()))
        assertTrue(WireBudget.fits(AiSettings(nickname = "Άγγελος", about = "α".repeat(300)), emptyList()))
    }
}
