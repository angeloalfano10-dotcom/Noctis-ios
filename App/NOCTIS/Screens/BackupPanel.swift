import NoctisCore
import SwiftUI
import UniformTypeIdentifiers

private struct LockedCopy: FileDocument {
    static let readableContentTypes = [UTType.data]
    var data: Data
    init(_ bytes:Data) { data = bytes }
    init(configuration:ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw BridgeError.unreadable }
        data = bytes
    }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }
}

struct BackupPanel: View {
    let owner: String
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @State private var key = ""
    @State private var input = ""
    @State private var copy: LockedCopy?
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: CompanionArchive?
    @State private var status = ""
    @State private var includeNights = false
    var body: some View {
        Tile {
            DisclosureGroup("Encrypted backup") {
                VStack(alignment:.leading,spacing:16) {
                    Footnote("Transfer routines, assistant preferences and forecast location using Files. Pair the new phone separately. Apple Health, passwords and device keys stay out.")
                    Toggle("Include NOCTIS nights",isOn:$includeNights)
                    if key.isEmpty {
                        Button("Create recovery key") { key = CompanionArchive.recoveryKey() }
                    } else {
                        Footnote("Save this key separately in a password manager. It can’t be recovered.")
                        Text(key).font(.body.monospaced()).textSelection(.enabled).privacySensitive()
                        Button("Export encrypted file") {
                            do {
                                let nights = includeNights ? sleep.book.nights.filter { !$0.sample } : []
                                copy = try LockedCopy(CompanionArchive(local:model.local,nights:nights,owner:owner).seal(key))
                                exporting = true
                            } catch { status = "Couldn’t create the archive." }
                        }
                        Button("Hide and discard key") { key = "" }
                    }
                    Hairline()
                    SecureField("Recovery key",text:$input).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Choose backup to restore") { importing = true }.disabled(input.isEmpty)
                    Text(status).noctis(.small,.secondary)
                }.padding(.top,16)
            }
        }
        .fileExporter(isPresented:$exporting,document:copy,contentType:.data,defaultFilename:"NOCTIS.backup") { result in
            copy = nil
            switch result {
            case .success: status = "Saved. Keep the key separate from the file."
            case .failure: status = "File wasn’t saved."
            }
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.data]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                guard let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize,size <= 64*1024*1024 else { throw BridgeError.unreadable }
                let archive = try CompanionArchive.open(Data(contentsOf:url),code:input)
                guard archive.owner == owner, model.fits(ai:archive.ai) else { throw BridgeError.unreadable }
                pending = archive
            } catch { status = "Check your account, file and recovery key." }
        }
        .confirmationDialog("Restore to this account?",isPresented:Binding(get:{ pending != nil },set:{ if !$0 { pending = nil } }),titleVisibility:.visible,presenting:pending) { archive in
            Button("Restore",role:.destructive) {
                guard owner == model.person?.uid, model.fits(ai:archive.ai) else { status = "Account or settings changed."; return }
                do {
                    if !archive.nights.isEmpty { try sleep.book.merge(archive.nights) }
                    model.saveRitual(archive.ritual)
                    model.saveAi(archive.ai)
                    if let place = archive.place { model.setPlace(place) }
                    input = ""
                    status = "Restored. Apply a wake profile separately to change the alarm."
                } catch { status = "Couldn’t save your nights." }
            }
        } message: { archive in
            Text("Backup from \(archive.created.formatted()). Replace preferences, sync assistant settings and merge \(archive.nights.count) nights, keeping the latest 90. Existing alarms stay unchanged.")
        }
    }
}
