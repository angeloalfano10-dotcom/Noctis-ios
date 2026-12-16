import NoctisCore
import SwiftUI

extension AppModel {
    func currentEyes(_ fallback: EyeMood) -> EyeMood {
        switch phase {
        case .sleeping, .tracking: return .sleep
        case .listening, .speaking, .briefing: return .curious
        case .thinking: return .think
        case .ringing: return .concerned
        case .awake: return FaceStudio.moods[remote?.hardware?.style ?? 0]
        case nil: return fallback
        }
    }

    func nudge() {
        guard remote?.hardware != nil, phase == .awake else { return }
        Task { await control("hop",value:1) }
    }
}

struct LivePhase: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if let h = model.remote?.hardware {
            let today = dateCode(Date())
            let greeting = h.birthday == today % 10000 ? "Happy birthday" :
                h.occasion == today ? "Your special day" : today % 10000 == 101 ? "Happy New Year" : nil
            if let greeting { Text(greeting).foregroundStyle(Ink.lamp) }
            Label(model.phase?.label ?? "Waiting for device", systemImage:model.phase?.symbol ?? "wifi.slash")
                .noctis(.small,.nightSecondary)
        }
    }
}

private func dateCode(_ date: Date) -> Int {
    let c = Calendar(identifier:.gregorian)
    return c.component(.year,from:date)*10000 + c.component(.month,from:date)*100 + c.component(.day,from:date)
}

struct CompanionMenu: View {
    @Environment(AppModel.self) private var model
    private enum Page: String, Identifiable, CaseIterable {
        case status = "Device health & OS", face = "Face & celebrations", note = "Bedside message"
        case handoff = "Continue a conversation", memory = "What NOCTIS remembers"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .status: "waveform.path.ecg"
            case .face: "eyes"
            case .note: "note.text"
            case .handoff: "bubble.left.and.bubble.right"
            case .memory: "sparkles"
            }
        }
    }
    @State private var page: Page?
    var body: some View {
        Tile {
            VStack(spacing:4) {
                ForEach(Page.allCases) { item in
                    Button { page = item } label: {
                        HStack(spacing:14) {
                            Image(systemName:item.icon).frame(width:24).foregroundStyle(Ink.lamp)
                            Text(item.rawValue).noctis(.body).multilineTextAlignment(.leading)
                            Spacer()
                            if item == .status, let state = model.release["state"].string {
                                Text(state.capitalized).noctis(.small,.accent)
                            }
                            Chevron()
                        }.frame(minHeight:46).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if item != .memory { Hairline() }
                }
            }
        }.sheet(item:$page) { item in
            SheetPage(title:item.rawValue, onClose:{ page = nil }) {
                if item == .memory { Memories() }
                else if item == .status { DeviceHealth() }
                else if let h = model.remote?.hardware {
                    switch item {
                    case .face: FaceStudio(h:h)
                    case .note: MessageComposer(h:h)
                    case .handoff: Conversation()
                    default: EmptyView()
                    }
                } else {
                    Footnote("Connect a NOCTIS with companion firmware to use this feature.")
                    Button("Check connection") { model.refresh(force:true) }
                }
            }
        }
    }
}

private struct DeviceHealth: View {
    @Environment(AppModel.self) private var model
    @State private var message = ""
    @State private var checking = false
    @State private var selected: String?
    var body: some View {
        Tile {
            VStack(alignment:.leading,spacing:14) {
                if let h = model.remote?.hardware {
                    Label(model.phase?.label ?? "Disconnected",systemImage:model.phase?.symbol ?? "wifi.slash").noctis(.headline)
                    if let seen = model.lastPulse { LabeledContent("Last contact") { Text(seen,style:.relative) } }
                    LabeledContent("Wi-Fi",value:h.signal == 0 ? "Unknown" : "\(h.signal) dBm")
                    LabeledContent("Uptime",value:"\(h.uptime/3600)h \(h.uptime/60%60)m")
                    if let checked = model.remote?.confirmed, let skew = h.clockSkew {
                        LabeledContent("Clock at last check",value:"\(skew) s from server")
                        LabeledContent("Checked") { Text(checked,style:.relative) }
                    } else { LabeledContent("Clock",value:"Unverified") }
                    if let alarms = model.alarms, let checked = model.remote?.confirmed {
                        if let next = DeviceAlarm.nextRing(alarms, after:checked) {
                            LabeledContent("Next at last check") { Text(next.at,format:.dateTime.weekday().hour().minute().timeZone()) }
                        } else { LabeledContent("Next at last check",value:"None scheduled") }
                    } else { LabeledContent("Saved alarms",value:"Refresh to check") }
                    LabeledContent("Firmware",value:h.firmware)
                    LabeledContent("Build",value:String(h.build.prefix(12))).monospacedDigit()
                    if h.signal < -75 { Footnote("Weak signal. Try moving closer to the router before updating.") }
                } else { Footnote("Check the Wi-Fi picker on NOCTIS. Older firmware needs a one-time USB update.") }
                PillButton(title:"Check device",busy:checking) {
                    checking = true
                    Task {
                        _ = await model.inspect()
                        await model.pollStatus()
                        checking = false
                    }
                }
            }
        }
        let release = model.release
        let state = release["state"].string
        if model.remote?.hardware?.signedUpdates != true {
            Footnote("Signed updates unavailable or unverified. Check the device, then use a verified USB recovery build if needed.")
        } else if let version = release["version"].string, let hash = release["hash"].string {
            LabeledSection("OS " + version) {
                Tile {
                    VStack(alignment:.leading,spacing:12) {
                        Text(release["notes"].stringValue)
                        if let state { Text(state.capitalized).noctis(.headline) }
                        if state == "downloading" || state == nil && model.progress >= 0 {
                            if model.progress > 0 { ProgressView(value:Double(min(100,model.progress)),total:100) }
                            else { ProgressView("Waiting for device") }
                        }
                        if state == "failed" || model.progress == -2 && state == nil {
                            Footnote("Update unsuccessful. Check power and Wi-Fi, then retry.")
                        }
                        if state == "failed" || state == nil && model.progress < 0 {
                            Button(state == nil ? "Install update" : "Retry update") { selected = hash }
                        }
                        Footnote("Keep NOCTIS powered. Updates wait during sleep and within an hour of an alarm. Check the build after restart.")
                    }
                }
            }
        } else { Footnote("No release offered to this device.") }
        Text(message).noctis(.small,.secondary)
            .confirmationDialog("Update NOCTIS and restart?",isPresented:Binding(get:{ selected != nil },set:{ if !$0 { selected = nil } }),titleVisibility:.visible,presenting:selected) { digest in
                Button("Update") {
                    Task {
                        let ok: Bool
                        if state == nil { ok = await model.control("update",value:1,hash:digest) }
                        else { ok = await model.retryUpdate(hash:digest) }
                        message = ok ? "Request accepted. Check back after restart." : "Request not confirmed. Refresh and retry."
                    }
                }
            }
            .task { await model.pollStatus() }
    }
}

private struct FaceStudio: View {
    let h: Hardware
    static let moods: [EyeMood] = [.rest,.curious,.drowsy,.think,.rest,.curious]
    private let names = ["Original","Playful","Sleepy","Curious","Minimal","Energetic"]
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var angle = 0.0
    @State private var style = 0
    @State private var glow = 50.0
    @State private var birthday = Date()
    @State private var special = Date()
    @State private var status = ""
    var body: some View {
        NightWindow {
            VStack(spacing:20) {
                DeviceView(mood:Self.moods[style],hopSignal:style,bloom:glow/100,tapped:model.nudge)
                    .frame(width:180).brightness((glow-60)/400)
                    .rotation3DEffect(.degrees(angle),axis:(x:0,y:1,z:0),perspective:0.6)
                    .simultaneousGesture(DragGesture(minimumDistance:12).onChanged {
                        if !reduce { angle = min(58,max(-58,$0.translation.width/2)) }
                    })
                Slider(value:$angle,in:-58...58).accessibilityLabel("Viewing angle")
                Button("Face forward") { angle = 0 }.foregroundStyle(Ink.lamp)
            }.padding(24)
        }
        Tile {
            VStack(spacing:12) {
                Picker("Eye style",selection:$style) {
                    ForEach(names.indices,id:\.self) { i in Text(names[i]).tag(i) }
                }.pickerStyle(.menu)
                LabeledContent("Brightness",value:"\(Int(glow))%")
                Slider(value:$glow,in:5...100,step:5).accessibilityLabel("Brightness preview")
                Button("Apply to NOCTIS") {
                    Task {
                        let face = await model.control("style",value:style)
                        let light = await model.control("brightness",value:Int(glow))
                        status = face && light ? "Face and brightness saved." : "Check the device. Some changes weren’t confirmed."
                    }
                }
            }
        }.onAppear { style = h.style; glow = Double(model.remote?.brightness ?? 50) }
        LabeledSection("Celebrations",detail:"Birthdays repeat each year. Special days happen once.") {
            day("Birthday",$birthday,h.birthday,"birthday")
            day("Special day",$special,h.occasion,"occasion")
        }
        Text(status).noctis(.small,.secondary)
    }
    private func day(_ label:String,_ date:Binding<Date>,_ current:Int,_ key:String) -> some View {
        Tile {
            VStack(alignment:.leading) {
                DatePicker(label,selection:date,displayedComponents:.date)
                if current > 0 { Text("Saved · \(current/100%100)/\(current%100)" + (current>1231 ? "/\(current/10000)" : "")) }
                HStack {
                    Button("Save") { send(key,dateCode(date.wrappedValue) % (key=="birthday" ? 10000 : 100000000)) }
                    Spacer()
                    if current > 0 { Button("Clear",role:.destructive) { send(key,0) } }
                }.frame(minHeight:44)
            }
        }
    }
    private func send(_ key:String,_ value:Int) {
        Task { status = await model.control(key,value:value) ? "Saved on NOCTIS." : "Check the connection and try again." }
    }
}
