import NoctisCore
import SwiftUI

struct Daybreak: View {
    let night: SleepNight
    @Environment(AppModel.self) private var model
    @State private var status = ""
    @State private var read = false
    private var mode: Int { model.remote?.hardware?.briefing ?? 4 }

    private var summary: String {
        let now = Date()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = model.remote?.boardZone.flatMap(TimeZone.init(identifier:)) ?? .current
        let observation = night.hasSleep ? sleepDuration(night.asleep) + " estimated sleep" : "Sleep estimate unavailable"
        guard mode != 5, cal.isDate(now, inSameDayAs: night.end) else { return observation }
        let clock = DateFormatter()
        clock.timeZone = cal.timeZone
        clock.dateFormat = "HH:mm"
        var parts = ["It’s " + clock.string(from: now)]
        if mode != 1 && mode != 4 { parts.append(observation) }
        if model.reach == .online, mode != 2, let m = model.morning, let received = model.forecastReceived,
           (0..<3600).contains(now.timeIntervalSince(received)), let day = model.forecastDay {
            let when = cal.isDate(now, inSameDayAs: day) ? "Today" : "Tomorrow"
            parts.append("\(when) in \(m.place), \(m.words), \(m.tempAt7) degrees at \(model.forecastHour):00")
            if mode == 3 { parts.append("High \(m.high), low \(m.low). Chance of rain \(m.rainChance) percent") }
        }
        if mode != 4, model.reach == .online, let yesterday = cal.date(byAdding:.day,value:-1,to:now) {
            let today = Words.tomorrowKey(from: yesterday, calendar: cal)
            let tomorrow = Words.tomorrowKey(from: now, calendar: cal)
            if let event = model.events?.first(where: {
                !$0.allDay && (($0.date == today && $0.time > clock.string(from: now)) || $0.date == tomorrow)
            }) {
                parts.append((event.date == tomorrow ? "Tomorrow" : "Today") + " at " + event.time + ", " + event.title)
            }
        }
        return parts.joined(separator: ". ")
    }
    var body: some View {
        Tile {
            VStack(alignment:.leading,spacing:14) {
                Label("Your morning",systemImage:"sunrise.fill").noctis(.headline)
                Text(summary).noctis(.body)
                if mode != 5 { Button("Read aloud or stop") { RitualAudio.shared.read(summary) } }
                if model.remote?.hardware != nil {
                    let short = summary.replacingOccurrences(of:"\n",with:" ").fitting(72)
                    DisclosureGroup("Show on NOCTIS") {
                        Text(short)
                        Button("Display now") {
                            Task { status = await model.control("recap",value:1,text:short) ? "Sent." : "Check NOCTIS." }
                        }
                        Text(status)
                    }
                }
            }
        }.onDisappear { RitualAudio.shared.stopReading() }
        .onChange(of: mode) { _,_ in RitualAudio.shared.stopReading() }
        .onAppear {
            if mode != 5 && mode != 4 && model.local.ritual.speakRecap && !read { read = true; RitualAudio.shared.read(summary) }
        }
    }
}
