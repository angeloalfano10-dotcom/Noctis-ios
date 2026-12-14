import NoctisCore
import SwiftUI

extension String {
    func fitting(_ bytes: Int, recent: Bool = false) -> String {
        var result = String(recent ? suffix(bytes) : prefix(bytes))
        while result.utf8.count > bytes {
            if recent { result.removeFirst() } else { result.removeLast() }
        }
        return result
    }
}

struct MessageComposer: View {
    let h: Hardware
    @Environment(AppModel.self) private var model
    @State private var note = ""
    @State private var at = Date().addingTimeInterval(3600)
    @State private var status = ""
    var body: some View {
        if !h.note.isEmpty {
            LabeledSection("Scheduled") {
                Text(h.note)
                if let date = h.noteAt { Text(date.formatted()) }
                Button("Cancel message",role:.destructive) { send("") }
            }
        }
        NightWindow {
            VStack(alignment:.leading,spacing:12) {
                Image(systemName:"text.bubble").foregroundStyle(Ink.lamp)
                Text(note.isEmpty ? "Remember your keys" : note).noctis(.headline,.night)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(24)
        }
        TextField("Message",text:$note).textFieldStyle(.roundedBorder)
        Footnote("\(note.utf8.count) / 72 bytes · Visible to anyone near NOCTIS.")
        DatePicker("Show at",selection:$at,in:Date()...Date().addingTimeInterval(30*86400))
        PillButton(title:h.note.isEmpty ? "Schedule message" : "Replace scheduled message") { send(note) }
            .disabled(note.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || note.utf8.count>72 || at <= Date() || model.isSavingAlarms)
        Text(status)
    }
    private func send(_ text:String) {
        Task {
            if await model.control("note",value:1,text:text,at:at) {
                status = text.isEmpty ? "Cancelled." : "Scheduled on NOCTIS."
                note = ""
            } else { status = "Change not confirmed. Check the device." }
        }
    }
}

struct Conversation: View {
    @Environment(AppModel.self) private var model
    @State private var chat = ""
    @State private var question = ""
    @State private var busy = false
    @State private var status = ""
    var body: some View {
        Footnote("Load the last exchange from NOCTIS. Asking a follow-up sends the recent transcript and question to Cloudflare Workers AI. This chat can’t operate your device.")
        if chat.isEmpty {
            PillButton(title:"Load last exchange",busy:busy) {
                run {
                    chat = try await model.conversation()
                    if chat.isEmpty { status = "No recent conversation." }
                }
            }
        } else {
            Tile { Text(chat).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
            TextField("Ask a follow-up",text:$question,axis:.vertical).textFieldStyle(.roundedBorder)
            PillButton(title:"Ask",busy:busy) {
                let prompt = question
                run {
                    let answer = try await model.followUp(prompt,context:chat.fitting(1400,recent:true))
                    chat += "\n\nYou · " + prompt + "\n\nNOCTIS · " + answer
                    question = ""
                }
            }.disabled(question.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || question.utf8.count>350)
            Button("Replace bedside memory with recent chat") {
                run {
                    let ok = await model.control("chat",value:1,text:chat.fitting(1200,recent:true))
                    status = ok ? "Ready to continue at your bedside." : "Couldn’t update NOCTIS."
                }
            }.disabled(busy)
            Button("Forget last exchange",role:.destructive) {
                run {
                    if await model.control("chat",value:1,text:"") { chat = ""; status = "Cleared on NOCTIS." }
                    else { status = "Couldn’t clear NOCTIS." }
                }
            }.disabled(busy)
        }
        Text(status)
    }
    private func run(_ action:@escaping @MainActor () async throws -> Void) {
        busy = true; status = ""
        Task {
            defer { busy = false }
            do { try await action() } catch { status = "Couldn’t reach the assistant. Try again." }
        }
    }
}

struct Memories: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @State private var lines: [String] = []
    @State private var status = ""
    var body: some View {
        Footnote("One preference per line. Saving updates the assistant’s About me settings under your existing sharing choices.")
        ForEach(lines.indices,id:\.self) { i in
            HStack {
                TextField("Remember…",text:Binding(get:{ lines.indices.contains(i) ? lines[i] : "" },
                    set:{ if lines.indices.contains(i) { lines[i] = $0 } }),axis:.vertical)
                Button(role:.destructive) { lines.remove(at:i) } label: { Image(systemName:"trash") }
                    .accessibilityLabel("Remove memory \(i+1)").frame(width:44,height:44)
            }
            Hairline()
        }
        Button("Add a preference") { lines.append("") }
        Toggle("Suggest preferences",isOn:Binding(get:{ model.local.ritual.learn },set:{
            var r = model.local.ritual; r.learn = $0; model.saveRitual(r)
        }))
        if model.local.ritual.learn {
            LabeledSection("Choose what to remember",detail:"Suggestions stay on this phone until you add and save them.") {
                ForEach(suggestions,id:\.self) { line in
                    if !lines.contains(line) { Button { lines.append(line) } label: { Label(line,systemImage:"plus.circle") } }
                }
            }
        }
        let text = lines.filter { !$0.isEmpty }.joined(separator:"\n")
        PillButton(title:"Save memories") {
            var ai = model.local.ai
            ai.about = text
            status = model.saveAi(ai) ? "Saved on this phone." : "Shorten your preferences."
        }.disabled(text.count>500)
        Footnote("\(text.count) / 500 characters · " + status)
    }
    private var suggestions: [String] {
        var list = ["Keep mornings quiet.","Greet me by name.","I like a short joke after breakfast.","Be more talkative in the evening."]
        let starts = sleep.book.nights.prefix(14).filter { !$0.sample && $0.hasSleep }.map {
            let c = Calendar.current
            return (c.component(.hour,from:$0.start)*60+c.component(.minute,from:$0.start)+720)%1440
        }.sorted()
        if starts.count >= 3 {
            let m = (starts[starts.count/2]+720)%1440
            list.insert(String(format:"I usually settle down around %02d:%02d. Keep replies brief then.",m/60,m%60),at:0)
        }
        return list
    }
}
