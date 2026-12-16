import Foundation
import Observation

public enum Reach: Equatable, Sendable { case unlinked, checking, online, offline }
public enum Gate: Equatable, Sendable { case welcome, setup, main }
public enum PairingState: Equatable, Sendable { case idle, working, failed(String) }
public enum WeatherState: Equatable, Sendable { case loading, ready, noPlace, unavailable }
public enum DeleteOutcome: Equatable, Sendable { case done, needsRecentSignIn, failed(String) }

/// What the owner is told after a change.
public enum Say {
    public static let settingsSaved = "Saved. NOCTIS uses it from the next conversation"
    public static let savedOnPhone = "Saved on this phone"
    public static let savedForLater = "Saved. It reaches NOCTIS when it’s back online"
    public static let peopleUpdated = "People updated"
    public static let unlinked = "NOCTIS unlinked"
    public static let unlinkedHere = "Unlinked on this phone"
    public static let linked = "NOCTIS linked"
    public static let forgotten = "NOCTIS forgot this phone. Link it again."
    public static let sharingOff = "Sharing turned off. NOCTIS is unlinked"
    public static let sharingOffKept = "Sharing off on this phone. Remote deletion unconfirmed."
    public static let agreeFirst = "Agree to sharing first, then enter the code."
    public static let alarmsSet = "Alarms set on NOCTIS"
    /// The one place the app says NOCTIS went quiet, and where to look.
    public static let noAnswer = "NOCTIS didn’t answer. Check it’s plugged in and on Wi-Fi. Saved alarms still ring on the device."
    public static let appleCalendarOn = "Apple Calendar connected"
    public static let appleCalendarOff = "Apple Calendar disconnected"
    public static let appleCalendarDenied = "Calendar access is off. Turn it on in Settings > Privacy & Security > Calendars."
    public static let alarmsNotYet = "This NOCTIS can’t take alarms from the phone yet. Set them on its face or by voice."
}

/// Everything the screens show and do. Runs on the main actor. The slow work (talking to NOCTIS, the forecast) happens in
/// tasks the model owns, never in a screen: leaving a screen can't cancel it and strand the app on "Checking".
@MainActor
@Observable
public final class AppModel {
    // MARK: What the screens read

    public private(set) var loaded = false
    public private(set) var person: Person?
    public private(set) var local = LocalData()
    public private(set) var link: Link?
    public private(set) var remote: RemoteState?
    public private(set) var reach: Reach = .unlinked
    public private(set) var reachNote: String?
    /// True while the app is asking NOCTIS something it hasn't had an answer to.
    public private(set) var isRefreshing = false
    public private(set) var morning: Morning?
    public private(set) var forecastReceived: Date?
    public private(set) var forecastHour = 7
    public private(set) var forecastDay: Date?
    public private(set) var weatherState: WeatherState = .loading
    /// The next week from Google Calendar, nil until NOCTIS has sent it (or when it isn't connected).
    public private(set) var googleEvents: [CalendarEvent]?
    /// The next week from Apple Calendar on this iPhone, nil when it is off or not allowed.
    public private(set) var appleEvents: [CalendarEvent]?
    /// Whether the app may read Apple Calendar.
    public private(set) var appleCalendarAccess: CalendarAccess = .notAsked

    /// The next week from every connected calendar, in time order. An event in both calendars shows once.
    /// Nil when no calendar is connected, or none has answered yet.
    public var events: [CalendarEvent]? {
        guard googleEvents != nil || appleEvents != nil else { return nil }
        var seen = Set<String>()
        return ((googleEvents ?? []) + (appleEvents ?? []))
            .sorted { $0.start < $1.start }
            .filter { seen.insert($0.start + "|" + $0.title.lowercased()).inserted }
    }

    /// Apple Calendar is on and allowed.
    public var appleCalendarOn: Bool { local.appleCalendar && appleCalendarAccess == .allowed }
    public private(set) var pairing: PairingState = .idle
    public private(set) var isUnlinking = false
    public private(set) var isDeleting = false
    /// A short line that fades by itself.
    public private(set) var toast: String?
    /// Counts toasts, so a screen can tell a repeat of the same line from the same line still showing.
    public private(set) var toastCount = 0

    public let appleSignInEnabled: Bool
    public var signInReady: Bool { account.isConfigured }

    // MARK: Where the work goes

    @ObservationIgnored public let account: any AccountService
    @ObservationIgnored private let store: any LocalStoring
    @ObservationIgnored private let secrets: any SecretStoring
    @ObservationIgnored private let weatherService: any WeatherServing
    @ObservationIgnored private let bridges: any BridgeProviding
    @ObservationIgnored private let deviceCalendar: any DeviceCalendar
    /// What was last sent to NOCTIS from Apple Calendar, so an unchanged calendar isn't sent again.
    @ObservationIgnored private var agendaSent: String?
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let timeZoneIdentifier: @Sendable () -> String
    @ObservationIgnored private let toastSeconds: Double
    @ObservationIgnored private let refreshInterval: TimeInterval

    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var refreshAgain = false
    @ObservationIgnored private var lastRefresh: Date?
    @ObservationIgnored private var pairTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var contactRunning = false
    @ObservationIgnored private var contactAgain: ContactMode?
    @ObservationIgnored private var pendingToast: String?

    private enum ContactMode: Int, Comparable {
        case flush, full
        static func < (a: ContactMode, b: ContactMode) -> Bool { a.rawValue < b.rawValue }
    }

    public init(account: any AccountService, store: any LocalStoring, secrets: any SecretStoring,
                weather: any WeatherServing, bridges: any BridgeProviding,
                deviceCalendar: (any DeviceCalendar)? = nil,
                appleSignInEnabled: Bool = false,
                now: @escaping @Sendable () -> Date = { Date() },
                timeZoneIdentifier: @escaping @Sendable () -> String = { TimeZone.current.identifier },
                toastSeconds: Double = 2.6, refreshInterval: TimeInterval = 15) {
        self.account = account
        self.store = store
        self.secrets = secrets
        self.weatherService = weather
        self.bridges = bridges
        self.deviceCalendar = deviceCalendar ?? NoDeviceCalendar()
        self.appleSignInEnabled = appleSignInEnabled
        self.now = now
        self.timeZoneIdentifier = timeZoneIdentifier
        self.toastSeconds = toastSeconds
        self.refreshInterval = refreshInterval
    }

    // MARK: Derived

    public var gate: Gate {
        if person == nil && !local.guest { return .welcome }
        return local.onboarded ? .main : .setup
    }

    public var linked: Bool { link != nil }

    /// What NOCTIS calls the owner: the name they chose, else their first name.
    public var name: String {
        let n = local.ai.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? (person?.firstName ?? "") : n
    }

    /// The NOCTIS's name for display.
    public var boardName: String {
        let b = link?.board.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return b.isEmpty ? "NOCTIS" : b
    }

    /// Changes made on this phone that NOCTIS hasn't confirmed yet.
    public var hasPendingChanges: Bool { linked && (local.aiPending || local.contactsPending) }

    // MARK: Starting

    /// Loads what the phone keeps, then looks at NOCTIS and the weather. Safe to call more than once.
    public func start() {
        guard !loaded else { return }
        local = store.load()
        link = secrets.loadLink()
        person = account.current
        if let p = person { defaultNickname(p) }          // a session that outlived a reinstall has no settings yet
        reach = link == nil ? .unlinked : .checking
        loaded = true
        refresh(force: true)
        if person != nil {
            Task { [weak self] in
                guard let self, let fresh = await self.account.reload() else { return }
                self.person = fresh
            }
        }
    }

    private func mutate(_ change: (inout LocalData) -> Void) {
        var copy = local
        change(&copy)
        guard copy != local else { return }
        local = copy
        try? store.save(copy)
    }

    // MARK: Toasts

    public func say(_ text: String) {
        toastTask?.cancel()
        toast = text
        toastCount += 1
        toastTask = Task { [weak self, seconds = toastSeconds] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    // MARK: The account

    public func signedIn(_ p: Person) {
        person = p
        mutate { $0.guest = false }
        defaultNickname(p)
        refresh(force: true)
    }

    /// What NOCTIS calls the owner starts as their first name. That is a default, not a change to send: NOCTIS is told
    /// at its next contact if it has no name for them.
    private func defaultNickname(_ p: Person) {
        mutate { d in
            if d.ai.nickname.trimmingCharacters(in: .whitespaces).isEmpty { d.ai.nickname = p.firstName }
        }
    }

    @discardableResult
    public func signInWithGoogle() async throws -> Person {
        let p = try await account.signInWithGoogle()
        signedIn(p)
        return p
    }

    @discardableResult
    public func signInWithApple() async throws -> Person {
        let p = try await account.signInWithApple()
        signedIn(p)
        return p
    }

    @discardableResult
    public func signIn(email: String, password: String) async throws -> Person {
        let p = try await account.signIn(email: email, password: password)
        signedIn(p)
        return p
    }

    @discardableResult
    public func createAccount(name: String, email: String, password: String) async throws -> Person {
        let p = try await account.createAccount(name: name, email: email, password: password)
        signedIn(p)
        return p
    }

    public func continueAsGuest() {
        mutate { $0.guest = true }
    }

    public func reloadPerson() async {
        if let fresh = await account.reload() { person = fresh }
    }

    public func rename(_ newName: String) async throws {
        try await account.rename(newName)
        if let fresh = await account.reload() { person = fresh }
    }

    public func signOut() async {
        await account.signOut()
        person = nil
        mutate { $0.guest = false }
    }

    /// Deletes everything, in this order: NOCTIS forgets this phone, the account is deleted, then the phone is cleared.
    /// If the account needs a fresh sign-in first, nothing else changes and `needsRecentSignIn` comes back: sign in again
    /// (`account.reauthenticate`) and call this again. Steps already done are skipped.
    public func deleteEverything() async -> DeleteOutcome {
        guard !isDeleting else { return .failed("") }
        isDeleting = true
        defer { isDeleting = false }

        if let l = link {                                           // 1. NOCTIS forgets this phone and what it was told (best effort)
            refreshTask?.cancel()
            let bridge = bridges.bridge(for: l)
            let result = await eraseAtNoctis(bridge)
            guard result != .notReached else {
                return .failed("Remote deletion was not confirmed. Reconnect and retry before deleting the account.")
            }
            if result == .cleared {
                do { try await bridge.unlink() }
                catch { return .failed("Could not confirm unlinking. Reconnect and retry.") }
            }
            clearLink()
        }
        if person != nil {                                          // 2. the account
            do { try await account.deleteAccount() }
            catch AccountError.needsRecentSignIn { return .needsRecentSignIn }
            catch let e as AccountError { return .failed(e.message) }
            catch { return .failed(AccountError.failed("").message) }
        }
        wipePhone()                                                 // 3. this phone
        return .done
    }

    private func wipePhone() {
        refreshTask?.cancel()
        pairTask?.cancel()
        toastTask?.cancel()
        store.clear()
        secrets.clearLink()
        local = LocalData()
        person = nil
        link = nil
        remote = nil
        googleEvents = nil
        appleEvents = nil
        agendaSent = nil
        morning = nil
        weatherState = .loading
        reach = .unlinked
        reachNote = nil
        pairing = .idle
        toast = nil
        lastRefresh = nil
        pendingToast = nil
    }

    // MARK: Sharing with NOCTIS's services

    /// Whether the owner has agreed that what this phone sends NOCTIS may reach the services that power it.
    public var sharingAllowed: Bool { local.sharingAllowedAt != nil }

    /// The owner agreed. Nothing is sent to NOCTIS before this.
    public func allowSharing() {
        guard local.sharingAllowedAt == nil else { return }
        mutate { $0.sharingAllowedAt = now() }
    }

    /// The owner took the agreement back: NOCTIS is asked to forget what this phone told it, then unlinked.
    /// Everything on this phone stays; linking again asks again. Gives back whether NOCTIS could be asked to forget:
    /// when it can't be reached the phone is unlinked all the same, and the owner is told that NOCTIS still has the data.
    @discardableResult
    public func withdrawSharing() async -> Bool {
        guard !isUnlinking else { return false }
        isUnlinking = true
        var forgot = true
        if let l = link {
            refreshTask?.cancel()
            let bridge = bridges.bridge(for: l)
            let erased = await eraseAtNoctis(bridge)
            forgot = erased == .wiped
            if erased != .wiped {
                let unlinked = (try? await bridge.unlink()) != nil
                forgot = erased == .cleared && unlinked
            }
            clearLink()
        }
        mutate { $0.sharingAllowedAt = nil }
        isUnlinking = false
        say(forgot ? Say.sharingOff : Say.sharingOffKept)
        return forgot
    }

    enum Erased: Equatable, Sendable { case wiped, cleared, notReached }

    /// Asks NOCTIS's online service to delete what it holds for the owner. First the one `forget` request, which wipes the
    /// owner record, the Google tokens, the calendar feed and this phone's link on the service (`.wiped`). A service that
    /// doesn't know `forget` yet gets the older requests instead: the name and notes about the owner emptied, the people
    /// list emptied, Google disconnected (`.cleared`). Gives up after a few seconds (`.notReached`).
    private func eraseAtNoctis(_ bridge: any BridgeAPI) async -> Erased {
        if remote?.alarmOwner == false {
            // A second phone can remove its own link without touching the owner's data.
            return .cleared
        }
        if reach == .online || reach == .checking {
            let result: Erased? = await Self.within(seconds: 15) {
                do { try await bridge.forget(); return Erased.wiped }
                catch BridgeError.refused(let text) where text.hasPrefix("Unknown request forget") {
                    return Erased.cleared // legacy protocol, verify each field below
                }
                catch { return Erased.notReached }
            }
            if result == .wiped { return .wiped }
            guard result == .cleared else { return .notReached }
        }
        return await clearAtNoctis(bridge) ? .cleared : .notReached
    }

    private func clearAtNoctis(_ bridge: any BridgeAPI) async -> Bool {
        guard reach == .online else { return false }
        var cleared = local.ai
        cleared.nickname = ""
        cleared.about = ""
        let ai = cleared
        let calendarLinked = remote?.calendar.linked == true
        let gmailLinked = remote?.gmail.linked == true
        let nobody = Person(uid: "", name: "", email: "", verified: false, provider: .password)
        let answered: Bool? = await Self.within(seconds: 15) { () async -> Bool in
            let named = (try? await bridge.hello(who: nobody)) != nil
            let told = (try? await bridge.settings(ai)) != nil
            let listed = (try? await bridge.contacts([])) != nil
            var calendar = true
            if calendarLinked { calendar = (try? await bridge.disconnect(.calendar)) != nil }
            var gmail = true
            if gmailLinked { gmail = (try? await bridge.disconnect(.gmail)) != nil }
            return named && told && listed && calendar && gmail
        }
        return answered ?? false
    }

    /// Runs `work`, and stops waiting for it after `seconds`: nil if it was still going.
    private static func within<T: Sendable>(seconds: Double, _ work: @escaping @Sendable () async -> T) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask { await work() }
            group.addTask {
                try? await Task.sleep(for: .seconds(seconds))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    // MARK: Linking NOCTIS

    /// Links with the six-digit code. The work runs here, not in the screen, so it finishes whatever the screen does.
    public func pair(code: String) {
        guard pairing != .working else { return }
        guard sharingAllowed else {
            pairing = .failed(Say.agreeFirst)
            return
        }
        pairing = .working
        reachNote = nil
        pairTask = Task { [weak self] in
            guard let self else { return }
            do {
                let new = try await self.bridges.pair(code: code)
                try self.secrets.saveLink(new)
                self.link = new
                self.remote = nil
                self.googleEvents = nil
                // Settings the owner already chose on this phone go to NOCTIS. A phone that never had any takes NOCTIS's.
                self.mutate { d in
                    if d.aiRevision > 0 { d.aiRevision += 1 }
                    if d.contactsRevision > 0 { d.contactsRevision += 1 }
                }
                self.reach = .checking
                self.pairing = .idle
                self.say(Say.linked)
                self.runContact(.full)
            } catch is CancellationError {
                self.pairing = .idle
            } catch let e as BridgeError {
                self.pairing = .failed(e.message)
            } catch {
                self.pairing = .failed("Couldn’t save the link on this phone. Try again.")
            }
        }
    }

    public func dismissPairingError() {
        if case .failed = pairing { pairing = .idle }
    }

    /// Unlinks NOCTIS. NOCTIS is told if it answers within a few seconds; this phone forgets it either way.
    public func unlink() async {
        guard let l = link, !isUnlinking else { return }
        isUnlinking = true
        refreshTask?.cancel()
        let confirmed = (try? await bridges.bridge(for: l).unlink()) != nil
        clearLink()
        isUnlinking = false
        say(confirmed ? Say.unlinked : Say.unlinkedHere)
    }

    private func clearLink() {
        if refreshTask != nil {                     // what it was doing is for the old link: stop, and look again
            refreshTask?.cancel()
            refreshAgain = true
        }
        secrets.clearLink()
        phase = nil; lastPulse = nil; release = [:]; progress = -1
        alarmsConfirmedAt = nil
        link = nil
        remote = nil
        googleEvents = nil
        agendaSent = nil
        reach = .unlinked
        reachNote = nil
        mutate { d in
            d.aiRevision = d.aiSentRevision        // nothing is waiting for a NOCTIS that isn't linked
            d.contactsRevision = d.contactsSentRevision
            d.appleCalendarWasSent = false         // a NOCTIS linked next gets the calendar afresh
        }
    }

    /// NOCTIS says it doesn't know this phone.
    private func forget() {
        clearLink()
        reachNote = Say.forgotten
    }

    // MARK: Looking at NOCTIS and the weather

    /// Asks NOCTIS for its state and the next week of events, and the forecast. Many calls at once become one, and a call
    /// that comes while one is running runs once more after it. Calls close together are skipped unless `force`.
    public func refresh(force: Bool = false) {
        guard loaded else { return }
        if refreshTask != nil {
            if force { refreshAgain = true }
            return
        }
        if !force, let last = lastRefresh, now().timeIntervalSince(last) < refreshInterval { return }
        lastRefresh = now()
        refreshTask = Task { [weak self] in
            guard let self else { return }
            async let forecast: Void = self.loadWeather()
            await self.contact(.full)
            await self.loadAppleEvents()
            await forecast
            self.refreshTask = nil
            if self.refreshAgain {
                self.refreshAgain = false
                self.refresh(force: true)
            }
        }
    }

    /// Await the requested refresh even when the previous one is still finishing.
    public func refreshAndWait() async {
        refresh(force: true)
        while let task = refreshTask, !Task.isCancelled {
            await task.value
        }
    }

    /// The app came back to the front, or a sign-in sheet closed.
    public func appBecameActive() { refresh() }
    public func signInSheetClosed() { refresh(force: true) }

    /// The phone's connection came back: try again at once if NOCTIS was out of reach.
    public func connectionChanged(online: Bool) {
        guard online, loaded else { return }
        if reach == .offline || hasPendingChanges || weatherState == .unavailable { refresh(force: true) }
    }

    private func runContact(_ mode: ContactMode) {
        Task { [weak self] in await self?.contact(mode) }
    }

    private func contact(_ mode: ContactMode) async {
        guard link != nil, !isUnlinking, !isDeleting else { return }
        guard sharingAllowed else { reach = .offline; reachNote = Say.agreeFirst; return }
        if contactRunning {
            contactAgain = max(contactAgain ?? .flush, mode)
            return
        }
        contactRunning = true
        isRefreshing = true
        defer { contactRunning = false; isRefreshing = false }
        var next: ContactMode? = mode
        while let m = next, !Task.isCancelled, link != nil {
            contactAgain = nil
            await contactOnce(m)
            next = contactAgain
        }
    }

    private func contactOnce(_ mode: ContactMode) async {
        guard sharingAllowed, !isUnlinking, !isDeleting, let start = link else { return }
        let bridge = bridges.bridge(for: start)
        func same() -> Bool { sharingAllowed && !isDeleting && !isUnlinking && link?.channel == start.channel }

        if mode == .full {
            if reach != .online { reach = .checking }
            do {
                let state = try await bridge.hello(who: person)
                guard same() else { return }
                adopt(state)
                reach = .online
                reachNote = nil
            } catch is CancellationError {
                if same(), reach == .checking { reach = .offline }
                return
            } catch let e as BridgeError {
                guard same() else { return }
                if e == .forgotten { forget() } else { reach = .offline; reachNote = e.message }
                finishToast()
                return
            } catch {
                guard same() else { return }
                reach = .offline
                reachNote = BridgeError.noAnswer.message
                finishToast()
                return
            }
        }

        do {
            try await sendPending(bridge, channel: start.channel)
            guard same() else { return }
            if reach != .online { reach = .online; reachNote = nil }
        } catch is CancellationError {
            return
        } catch let e as BridgeError {
            guard same() else { return }
            if e == .forgotten { forget(); return }
            if e.isTemporary { reach = .offline; reachNote = e.message } else { say(e.message); pendingToast = nil }
        } catch {
            return
        }
        finishToast()

        if mode == .full {
            await loadEvents(bridge, channel: start.channel)
            await sendAgenda(bridge, channel: start.channel)
        }
    }

    /// Says what the last save came to: done, or kept for when NOCTIS can be reached.
    private func finishToast() {
        guard let text = pendingToast else { return }
        pendingToast = nil
        say(hasPendingChanges ? Say.savedForLater : text)
    }

    /// Sends settings and people that changed while NOCTIS couldn't be reached. An edit made while one is on its way
    /// stays pending (its revision is newer) and goes next.
    private func sendPending(_ bridge: any BridgeAPI, channel: String) async throws {
        var rounds = 0
        while rounds < 5, sharingAllowed, !isUnlinking, !isDeleting, link?.channel == channel {
            rounds += 1
            if local.aiPending {
                let revision = local.aiRevision, settings = local.ai
                let state = try await bridge.settings(settings)
                guard link?.channel == channel else { return }
                mutate { $0.aiSentRevision = revision }
                adopt(state)
            } else if local.contactsPending {
                let revision = local.contactsRevision, list = local.contacts
                let state = try await bridge.contacts(list)
                guard link?.channel == channel else { return }
                mutate { $0.contactsSentRevision = revision }
                adopt(state)
            } else {
                return
            }
        }
    }

    /// Takes NOCTIS's state. Settings changed by voice ("be calmer") come back to the app this way, unless the owner
    /// has changes of their own still on their way.
    private func adopt(_ state: RemoteState) {
        if let zone = state.boardZone, zone != remote?.boardZone {
            if remote?.boardZone != nil { googleEvents = nil }
            if appleCalendarOn { Task { await self.loadAppleEvents() } }
        }
        if state.bedside, let stamp = state.confirmed {
            if let last = alarmsConfirmedAt, stamp < last { return }
            if stamp == alarmsConfirmedAt, let old = remote?.revision, let next = state.revision, next < old { return }
            alarmsConfirmedAt = stamp
        }
        if let hardware = state.hardware {
            if lastPulse == nil || (state.confirmed ?? now()) >= (lastPulse ?? .distantPast) {
                phase = hardware.phase
                progress = hardware.progress
                lastPulse = state.confirmed
            }
        }
        remote = state
        mutate { d in
            if !d.aiPending, var s = state.settings {
                let mine = d.ai.nickname
                if s.nickname.trimmingCharacters(in: .whitespaces).isEmpty {
                    s.nickname = mine
                    // NOCTIS doesn't know what to call them yet: tell it.
                    if !mine.trimmingCharacters(in: .whitespaces).isEmpty { d.ai = s; d.aiRevision += 1 }
                }
                d.ai = s
            }
            if !d.contactsPending { d.contacts = state.contacts }
        }
        if var l = link, !state.board.trimmingCharacters(in: .whitespaces).isEmpty, l.board != state.board {
            l.board = state.board
            link = l
            try? secrets.saveLink(l)
        }
        if state.calendar.linked != true { googleEvents = nil }
    }

    private func loadEvents(_ bridge: any BridgeAPI, channel: String) async {
        guard remote?.calendar.linked == true else { googleEvents = nil; return }
        do {
            let list = try await bridge.events(days: 7)
            guard link?.channel == channel else { return }
            googleEvents = list
        } catch {
            // keep the last list
        }
    }

    // MARK: The assistant and its people

    /// True when there is room for these settings next to the people already kept (see `WireBudget`).
    public func fits(ai: AiSettings) -> Bool { WireBudget.fits(ai: ai, contacts: local.contacts) }

    /// True when there is room for this list of people next to the settings already kept.
    public func fits(contacts: [Contact]) -> Bool { WireBudget.fits(ai: local.ai, contacts: contacts) }

    /// Keeps the settings on the phone and sends them to NOCTIS when it can be reached. False, with nothing changed,
    /// when it is more than NOCTIS can keep.
    @discardableResult
    public func saveAi(_ ai: AiSettings, confirm: String? = Say.settingsSaved) -> Bool {
        guard fits(ai: ai) else { say(WireBudget.tooMuch); return false }
        mutate { $0.ai = ai; $0.aiRevision += 1 }
        saved(confirm)
        return true
    }

    @discardableResult
    public func saveContacts(_ list: [Contact]) -> Bool {
        let cleaned = Contact.cleaned(list)
        guard WireBudget.fits(ai: local.ai, contacts: cleaned) else { say(WireBudget.tooMuch); return false }
        mutate { $0.contacts = cleaned; $0.contactsRevision += 1 }
        saved(Say.peopleUpdated)
        return true
    }

    private func saved(_ confirm: String?) {
        guard linked else {
            if confirm != nil { say(Say.savedOnPhone) }
            return
        }
        pendingToast = confirm
        runContact(.flush)
    }

    // MARK: Alarms on NOCTIS

    /// The alarms set on NOCTIS. Nil when it can't be asked, or its software can't take alarms from the phone yet.
    public var alarms: [DeviceAlarm]? { remote?.alarms }

    /// The timestamp of the board snapshot, which the bridge may have cached.
    public private(set) var alarmsConfirmedAt: Date?
    public private(set) var isSavingAlarms = false
    public private(set) var alarmFeedback = 0
    public private(set) var phase: DevicePhase?
    public private(set) var lastPulse: Date?
    public private(set) var progress = -1
    public private(set) var release: JSON = [:]

    public func saveRitual(_ value: Ritual) { mutate { $0.ritual = value } }

    private func companionRequest(_ op: String, args: JSON = [:]) async throws -> JSON {
        guard sharingAllowed, !isUnlinking, !isDeleting, let current = link, let device = bridges.bridge(for:current) as? SealedBridge else { throw BridgeError.notLinked }
        let reply = try await device.call(op,args:args,timeout:op == "pulse" ? 9 : 45)
        guard current.channel == link?.channel else { throw BridgeError.notLinked }
        return reply
    }

    public func pollStatus() async {
        guard remote?.hardware != nil else { return }
        guard let result = try? await companionRequest("pulse") else {
            if let lastPulse, now().timeIntervalSince(lastPulse)>110 { phase = nil }
            return
        }
        release = result["release"]
        guard let stamp = result["seen"].double else { phase = nil; return }
        lastPulse = Date(timeIntervalSince1970:stamp)
        phase = DevicePhase(rawValue:result["mode"].int ?? -1)
        progress = result["progress"].int ?? -1
    }

    @discardableResult
    public func inspect() async -> Bool {
        guard linked, sharingAllowed else { return false }
        do {
            let result = try await companionRequest("inspect")
            let state = RemoteState(json:result["state"])
            guard state.bedside, state.alarms != nil, state.alarmOwner != false else { throw BridgeError.unreadable }
            adopt(state)
            reach = .online
            return true
        } catch { say("Couldn’t reach the device. Check Wi-Fi and try again."); return false }
    }

    public func retryUpdate(hash: String) async -> Bool {
        guard let result = try? await companionRequest("retryUpdate", args:["hash":.string(hash)]),
              result["release"]["state"].string == "queued" else { return false }
        release = result["release"]
        return true
    }

    public func conversation() async throws -> String {
        let result = try await companionRequest("chat")
        return result["chat"].stringValue
    }

    public func followUp(_ question: String, context: String) async throws -> String {
        let result = try await companionRequest("continue",args:["question":.string(question),"context":.string(context)])
        guard let answer = result["answer"].string else { throw BridgeError.unreadable }
        return answer
    }

    public func applyProfile(_ profile: WakeProfile) async -> String {
        guard profile.valid, var list = alarms else { return "Refresh the alarm list first." }
        list.removeAll { $0.id == profile.alarm.id }
        guard list.count < DeviceAlarm.limit else { return "Free one alarm slot first." }
        list.append(profile.alarm)
        guard await saveAlarms(list) else { return "Alarm not confirmed. Check NOCTIS." }
        mutate { $0.ritual.selected = profile.id }
        if remote?.hardware != nil {
            if await control("briefing", value:profile.briefing) { return "Alarm and briefing confirmed." }
        }
        return "Alarm confirmed. The briefing didn’t change."
    }

    @discardableResult
    public func control(_ key: String, value: Int, occurrence: (DeviceAlarm, Date)? = nil, text: String? = nil, at: Date? = nil, hash: String? = nil) async -> Bool {
        guard sharingAllowed, !isDeleting, !isUnlinking, !isSavingAlarms, let l = link, let device = bridges.bridge(for: l) as? SealedBridge,
              remote?.brightness != nil else { return false }
        isSavingAlarms = true
        defer { isSavingAlarms = false }
        var args: [String: JSON] = ["key": .string(key), "value": .number(Double(value))]
        if let text { args["text"] = .string(text) }
        if let at { args["at"] = .number(floor(at.timeIntervalSince1970)) }
        if let hash { args["hash"] = .string(hash) }
        if let (alarm, at) = occurrence {
            guard let revision = remote?.revision, alarms?.contains(alarm) == true else { return false }
            args["id"] = .string(alarm.id)
            args["at"] = .number(at.timeIntervalSince1970)
            args["revision"] = .number(Double(revision))
        }
        do {
            let result = try await device.call("control", args: .object(args))
            let state = RemoteState(json: result["state"])
            guard link?.channel == l.channel, state.brightness != nil else { return false }
            adopt(state)
            if occurrence != nil { alarmFeedback += 1; say(Say.alarmsSet) }
            return true
        } catch {
            guard link?.channel == l.channel else { return false }
            if (error as? BridgeError) == .forgotten { forget() }
            else { say((error as? BridgeError)?.message ?? "Couldn’t confirm the change. Check NOCTIS.") }
            return false
        }
    }

    public var alarmBaseline: AlarmBaseline? { AlarmBaseline(channel: link?.channel, state: remote) }
    public private(set) var alarmConflict: String?

    /// Never queue alarm writes offline. Compare a live read to the editor's starting revision.
    @discardableResult
    public func saveAlarms(_ list: [DeviceAlarm], from original: AlarmBaseline? = nil,
                           datedID: String? = nil) async -> Bool {
        guard let l = link else { say(BridgeError.notLinked.message); return false }
        guard sharingAllowed, !isDeleting, !isUnlinking, !isSavingAlarms, list.count <= DeviceAlarm.limit else { return false }
        let expected = original ?? alarmBaseline
        let bridge = bridges.bridge(for: l)
        alarmConflict = nil
        isSavingAlarms = true
        defer { isSavingAlarms = false }
        func fail(_ message: String) -> Bool {
            alarmConflict = message
            say(message)
            return false
        }
        do {
            if let device = bridge as? SealedBridge {
                guard let expected, expected.channel == l.channel, sharingAllowed else {
                    return fail("Check owner access and refresh alarms.")
                }
                guard await inspect(), let fresh = alarmBaseline, fresh.channel == l.channel else {
                    return fail("No live confirmation. Edit on NOCTIS offline or reconnect and retry.")
                }
                guard fresh.zone == expected.zone else { return fail("Board time zone changed. Review the time before saving.") }
                if fresh.matches(list, datedID: datedID) && fresh.revision >= expected.revision {
                    alarmFeedback += 1
                    say(Say.alarmsSet)
                    return true
                }
                guard fresh == expected else {
                    return fail("Alarms changed on NOCTIS. Review the latest list before saving your draft.")
                }
                guard datedID == nil || remote?.datedAlarms == true else {
                    return fail("Update the board and bridge to save a specific date.")
                }
                do {
                    let saved = try await device.replace(list, revision: fresh.revision, zone: fresh.zone, datedID: datedID)
                    guard link?.channel == l.channel else { return false }
                    adopt(saved)
                } catch {
                    guard link?.channel == l.channel else { return false }
                    if (error as? BridgeError) == .forgotten { forget(); return false }
                    // A timed-out write may have succeeded. Only read back, never repeat it here.
                }
                guard await inspect(), let confirmed = alarmBaseline, confirmed.channel == l.channel,
                      confirmed.zone == expected.zone, confirmed.revision > expected.revision,
                      confirmed.matches(list, datedID: datedID) else {
                    return fail("Save unconfirmed. Compare the board and your draft before retrying.")
                }
            } else {
                guard datedID == nil, alarms != nil else { return fail(Say.alarmsNotYet) }
                let state = try await bridge.alarms(list)
                guard link?.channel == l.channel else { return false }
                adopt(state)
            }
            alarmFeedback += 1
            say(Say.alarmsSet)
            return true
        } catch { return fail((error as? BridgeError)?.message ?? Say.noAnswer) }
    }

    /// The sleep endpoint is available only through the linked, sealed channel.
    func nightCommand(_ op: String, start: Date? = nil, slices: Int? = nil) async throws -> JSON {
        guard sharingAllowed, !isUnlinking, !isDeleting, let link, let bridge = bridges.bridge(for: link) as? SealedBridge else { throw BridgeError.notLinked }
        var args: [String: JSON] = start.map { ["start": .number($0.timeIntervalSince1970)] } ?? [:]
        if let slices { args["slices"] = .number(Double(slices)) }
        let reply = try await bridge.call(op, args: .object(args))
        guard self.link?.channel == link.channel else { throw BridgeError.notLinked }
        return reply
    }

    public func wakeNow(alarm: DeviceAlarm) async -> Bool {
        guard let l = link, alarms != nil else { return false }
        do {
            try await bridges.bridge(for: l).wake(alarm: alarm.id)
            return true
        } catch {
            return false
        }
    }

    // MARK: Google Calendar and Gmail

    /// The sign-in link for Google, to open in a browser tab. Nil when NOCTIS says it is connected already.
    public func connectionLink(for toolkit: Toolkit) async throws -> URL? {
        guard let l = link else { throw BridgeError.notLinked }
        switch try await bridges.bridge(for: l).connect(toolkit) {
        case .link(let url): return url
        case .connected(let state):
            adopt(state)
            return nil
        }
    }

    public func disconnect(_ toolkit: Toolkit) async throws {
        guard let l = link else { throw BridgeError.notLinked }
        let state = try await bridges.bridge(for: l).disconnect(toolkit)
        adopt(state)
        if toolkit == .calendar { googleEvents = nil }
    }

    // MARK: Apple Calendar

    /// Turns Apple Calendar on: iOS asks the owner the first time. The next week's events show in the app at once, and go
    /// to NOCTIS at the next check-in. False when iOS says no; the owner then needs Settings.
    @discardableResult
    public func connectAppleCalendar() async -> Bool {
        var allowed = deviceCalendar.access == .allowed
        if !allowed { allowed = await deviceCalendar.requestAccess() }
        appleCalendarAccess = deviceCalendar.access
        guard allowed else {
            say(Say.appleCalendarDenied)
            return false
        }
        mutate { $0.appleCalendar = true }
        agendaSent = nil
        await loadAppleEvents()
        say(Say.appleCalendarOn)
        runContact(.full)
        return true
    }

    /// Turns Apple Calendar off: the app stops reading it, and NOCTIS is told to drop what it had.
    public func disconnectAppleCalendar() async {
        mutate { $0.appleCalendar = false }
        appleEvents = nil
        agendaSent = nil
        say(Say.appleCalendarOff)
        if let l = link { await sendAgenda(bridges.bridge(for: l), channel: l.channel) }
    }

    /// Reads the next week from Apple Calendar when it is on and allowed.
    private func loadAppleEvents() async {
        appleCalendarAccess = deviceCalendar.access
        guard appleCalendarOn else { appleEvents = nil; return }
        let upcoming = await deviceCalendar.events(days: 7)
        guard appleCalendarOn else { appleEvents = nil; return }
        let zone = TimeZone(identifier: remote?.boardZone ?? timeZoneIdentifier()) ?? .current
        appleEvents = upcoming.prefix(40).map { Self.calendarEvent($0, zone) }
    }

    /// "YYYY-MM-DD HH:MM" in the supplied time zone. Use the board zone for the shared agenda.
    static func calendarEvent(_ e: DeviceEvent, _ zone: TimeZone) -> CalendarEvent {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: e.start)
        let start = String(format: "%04d-%02d-%02d %02d:%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0,
                           e.allDay ? 0 : (c.hour ?? 0), e.allDay ? 0 : (c.minute ?? 0))
        let title = e.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return CalendarEvent(title: title.isEmpty ? "(no title)" : title, start: start, allDay: e.allDay)
    }

    /// Sends the next two days of Apple Calendar to NOCTIS for its "Up next" and its answers, when it changed. Off is
    /// sent once, so NOCTIS drops what it had. Quiet on failure: the next check-in tries again.
    private func sendAgenda(_ bridge: any BridgeAPI, channel: String) async {
        guard sharingAllowed, !isUnlinking, !isDeleting else { return }
        let on = appleCalendarOn
        let horizon = now().addingTimeInterval(2 * 86400)
        var list: [DeviceEvent] = []
        if on {
            list = await deviceCalendar.events(days: 3).filter { $0.start < horizon }
            list = Array(list.prefix(12))
        }
        let zone = TimeZone(identifier: timeZoneIdentifier()) ?? .current
        let key = (on ? "on|" : "off|") + list.map { "\($0.start.timeIntervalSince1970)|\($0.allDay)|\($0.title)" }.joined(separator: "\n")
        guard sharingAllowed, !isUnlinking, !isDeleting, link?.channel == channel else { return }
        if agendaSent == key { return }
        if agendaSent == nil && !on && !local.appleCalendarWasSent { agendaSent = key; return }
        do {
            let state: RemoteState
            do { state = try await bridge.agenda(list, on: on, timeZone: zone) }
            catch BridgeError.tooLarge { state = try await bridge.agenda(Array(list.prefix(5)), on: on, timeZone: zone) }
            guard link?.channel == channel else { return }
            agendaSent = key
            mutate { $0.appleCalendarWasSent = on }
            adopt(state)
        } catch {
            // NOCTIS didn't take it: the next check-in sends it again
        }
    }

    // MARK: Weather

    private func loadWeather() async {
        let hadForecast = morning != nil
        if !hadForecast { weatherState = .loading }
        var place = local.place
        if place == nil {
            if let guess = await weatherService.guess(timeZoneIdentifier: timeZoneIdentifier()) {
                mutate { if $0.place == nil { $0.place = guess } }
            }
            place = local.place
        }
        guard let p = place else {
            morning = nil
            weatherState = .noPlace
            return
        }
        do {
            let instant = now()
            let hour = Calendar.current.component(.hour, from: instant)
            let tomorrow = hour >= 18
            let slot = tomorrow ? 7 : max(7, hour)
            let m: Morning
            if let service = weatherService as? OpenMeteo {
                m = try await service.forecast(at: p, dayIndex: tomorrow ? 1 : 0, hour: slot)
            } else {
                m = try await weatherService.tomorrow(at: p)
            }
            guard local.place == p else { return }           // another place was chosen meanwhile
            forecastHour = weatherService is OpenMeteo ? slot : 7
            forecastDay = Calendar.current.date(byAdding: .day, value: tomorrow ? 1 : 0, to: instant)
            morning = m
            forecastReceived = now()
            weatherState = .ready
        } catch is CancellationError {
            return
        } catch {
            guard local.place == p else { return }
            weatherState = hadForecast ? .ready : .unavailable
        }
    }

    public func setPlace(_ p: Place) {
        mutate { $0.place = p }
        morning = nil
        weatherState = .loading
        say("Weather for \(p.name)")
        Task { [weak self] in await self?.loadWeather() }
    }

    public func searchPlaces(_ query: String) async throws -> [Place] {
        try await weatherService.search(query)
    }

    // MARK: Setup

    public func finishSetup() {
        mutate { $0.onboarded = true }
    }
}
