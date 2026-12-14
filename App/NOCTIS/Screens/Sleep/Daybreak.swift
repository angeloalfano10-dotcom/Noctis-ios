import NoctisCore
import SwiftUI

struct Daybreak: View {
    let night: SleepNight
    @Environment(AppModel.self) private var model
    @State private var status = ""
    @State private var read = false
    private var summary: String {
        var parts = [night.hasSleep ? sleepDuration(night.asleep) + " asleep" : "Sleep estimate unavailable"]
        let cal = Calendar.current
        if let m = model.morning,let date = model.forecastDay, cal.isDate(date,inSameDayAs:night.end) {
            parts.append("\(m.tempAt7)° · \(m.words)")
        }
        if let yesterday = cal.date(byAdding:.day,value:-1,to:night.end),
           let event = Words.firstEvent(on:Words.tomorrowKey(from:yesterday),in:model.events ?? []) {
            parts.append((event.allDay ? "All day" : event.time) + " · " + event.title)
        }
        return parts.joined(separator:". ")
    }
    var body: some View {
        Tile {
            VStack(alignment:.leading,spacing:14) {
                Label("Your morning",systemImage:"sunrise.fill").noctis(.headline)
                Text(summary).noctis(.body)
                Button("Read aloud or stop") { RitualAudio.shared.read(summary) }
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
        }.onAppear {
            if model.local.ritual.speakRecap && !read { read = true; RitualAudio.shared.read(summary) }
        }
    }
}
