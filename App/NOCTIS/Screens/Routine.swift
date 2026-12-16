import NoctisCore
import SwiftUI
import AVFoundation

struct RoutineSummary: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            HStack(spacing:12) {
                Image(systemName:"moon.haze.fill").foregroundStyle(Ink.lamp)
                VStack(alignment:.leading,spacing:4) {
                    if let next = sleep.nextAlarm {
                        let time = next.at.addingTimeInterval(-Double(next.alarm.window)*60)
                        let plan = model.local.ritual.bedtime(for:time,history:sleep.book.nights)
                        Text("Wind down by " + plan.date.formatted(.dateTime.weekday().hour().minute())).noctis(.label)
                        Text("\(sleepDuration(Double(model.local.ritual.goal)*60)) goal · \(plan.latency) min to settle").noctis(.small,.secondary)
                    } else { Text("No alarm · Set a wake routine").noctis(.label) }
                }
                Spacer()
                Image(systemName:"slider.horizontal.3").frame(width:44,height:44)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).sheet(isPresented:$open) { RoutineEditor(draft:model.local.ritual) }
    }
}

private struct RoutineEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var draft: Ritual
    @State private var message = ""
    @State private var confirm: WakeProfile?
    var body: some View {
        SheetPage(title:"Good night",onClose:{ dismiss() }) {
            Tile {
                VStack(alignment:.leading,spacing:14) {
                    Stepper("Sleep goal · \(sleepDuration(Double(draft.goal)*60))",value:$draft.goal,in:240...720,step:15)
                    Stepper("Settle · \(draft.settle) min",value:$draft.settle,in:0...90,step:5)
                    Footnote("After three estimates, we use your typical time to fall asleep. The plan works back from the earliest possible wake time.")
                    Hairline()
                    Segmented(items:["Quiet","Rain","Waves"],selection:$draft.ambience,title:"iPhone sound")
                    if draft.ambience != 0 { Stepper("Play on iPhone · \(draft.ambientMinutes) min",value:$draft.ambientMinutes,in:5...60,step:5) }
                    Toggle("Read recap when opened",isOn:$draft.speakRecap)
                    Footnote("Includes your first calendar event. Anyone nearby can hear it.")
                }
            }
            LabeledSection("Wake profiles",detail:"Edits save on iPhone. Apply replaces the previous routine alarm and sets the device’s morning briefing.") {
                ForEach($draft.profiles) { $profile in
                    Tile {
                        DisclosureGroup {
                            ProfileEditor(profile:$profile)
                            Button("Apply to NOCTIS") { confirm = profile }.disabled(model.isSavingAlarms || !profile.valid)
                        } label: {
                            LabeledContent(profile.title,value:String(format:"%02d:%02d",profile.minutes/60,profile.minutes%60))
                        }
                    }
                }
                Text(message)
            }
            LabeledSection("Sleep Focus") {
                Footnote("In Shortcuts, create a shortcut with Set Focus → Sleep until turned off, then Start sleep with NOCTIS. Give it a name to use with Siri.")
                Link("Open Shortcuts",destination:URL(string:"shortcuts://")!)
            }
        }
        .onChange(of:draft) { model.saveRitual(draft) }
        .confirmationDialog("Replace the routine alarm?",isPresented:Binding(get:{confirm != nil},set:{ if !$0 { confirm = nil } }),titleVisibility:.visible,presenting:confirm) { p in
            Button("Apply " + p.title) { Task { message = await model.applyProfile(p); draft.selected = model.local.ritual.selected } }
        }
    }
}

private struct ProfileEditor: View {
    @Binding var profile: WakeProfile
    var body: some View {
        VStack(spacing:12) {
            TextField("Profile name",text:$profile.title)
            DatePicker("Wake",selection:Binding(get:{
                Calendar.current.date(bySettingHour:profile.minutes/60,minute:profile.minutes%60,second:0,of:Date()) ?? Date()
            },set:{ date in
                profile.minutes = Calendar.current.component(.hour,from:date)*60 + Calendar.current.component(.minute,from:date)
            }),displayedComponents:.hourAndMinute)
            Menu(profile.days.isEmpty ? "Once" : profile.days.sorted().map { DeviceAlarm.shortDay($0) }.joined(separator:" ")) {
                ForEach(1...7,id:\.self) { i in
                    Toggle(DeviceAlarm.shortDay(i),isOn:Binding(get:{ profile.days.contains(i) },set:{ on in
                        profile.days.removeAll { $0 == i }; if on { profile.days.append(i) }
                    }))
                }
            }.accessibilityLabel("Repeat days")
            Picker("Early wake",selection:$profile.window) { ForEach(DeviceAlarm.windows,id:\.self) { Text("\($0) min").tag($0) } }
            Picker("Sunrise",selection:$profile.glow) { ForEach(DeviceAlarm.lights,id:\.self) { Text("\($0) min").tag($0) } }
            Picker("Sound",selection:$profile.tone) { ForEach(DeviceAlarm.tones.indices,id:\.self) { Text(DeviceAlarm.tones[$0]).tag($0) } }
            Picker("Briefing",selection:$profile.briefing) { Text("Normal · 25 sec").tag(0)
                Text("Quick · 10 sec").tag(1)
                Text("Calendar").tag(2)
                Text("Detailed · 60 sec").tag(3)
                Text("Private · no calendar").tag(4)
                Text("Off").tag(5) }
        }.padding(.vertical,12)
    }
}

@MainActor final class RitualAudio {
    static let shared = RitualAudio()
    private var sound: AVAudioPlayer?
    private var timer: Task<Void,Never>?
    private let voice = AVSpeechSynthesizer()
    func stop() {
        timer?.cancel()
        if let sound {
            sound.stop()
            self.sound = nil
            try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
        }
    }
    func begin(_ routine:Ritual) {
        stop()
        guard routine.ambience>0,let url = Bundle.main.url(forResource:"tone\(routine.ambience+1)",withExtension:"m4a") else { return }
        do {
            let player = try AVAudioPlayer(contentsOf:url)
            player.volume = 0.18
            player.numberOfLoops = -1
            try AVAudioSession.sharedInstance().setCategory(.playback,options:.mixWithOthers)
            sound = player
            guard player.play() else { stop(); return }
            timer = Task {
                do { try await Task.sleep(for:.seconds(routine.ambientMinutes*60)) } catch { return }
                stop()
            }
        } catch { stop() }
    }
    func stopReading() { voice.stopSpeaking(at: .immediate) }
    func read(_ text:String) {
        if voice.isSpeaking { voice.stopSpeaking(at:.immediate); return }
        voice.speak(AVSpeechUtterance(string:text))
    }
}
