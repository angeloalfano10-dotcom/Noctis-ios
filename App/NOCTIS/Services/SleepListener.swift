import AVFoundation
import NoctisCore
import SoundAnalysis

/// Hears the bedroom through the phone's microphone. Each tenth of a second it works out how loud the room is, and Apple's
/// on-device sound classifier says when it hears snoring, talking or a cough. The sound itself is never saved and never
/// leaves the phone: once a moment is measured it is gone.
@MainActor
final class SleepListener: SleepListening {
    private let engine = AVAudioEngine()
    private let analysisQueue = DispatchQueue(label: "tech.offhours.noctis.sleep-sounds", qos: .utility)
    private var analyzer: SNAudioStreamAnalyzer?
    private var observer: SoundObserver?
    private var onLevel: (@MainActor (Double) -> Void)?
    private var onSound: (@MainActor (SleepSound) -> Void)?
    private var watchers: [NSObjectProtocol] = []
    private var tapped = false

    var access: MicrophoneAccess {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return .allowed
        case .denied: return .refused
        default: return .notAsked
        }
    }

    func requestAccess() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start(level: @escaping @MainActor (Double) -> Void, sound: @escaping @MainActor (SleepSound) -> Void) throws {
        stop()
        onLevel = level
        onSound = sound
        let session = AVAudioSession.sharedInstance()
        // Measurement turns off the phone's own loudness levelling, so a quiet room reads as quiet. Mixing lets music or a
        // sleep sound from another app keep playing.
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
        try session.setActive(true)
        try begin()
        watch()
    }

    private func begin() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw CocoaError(.featureUnsupported) }

        let analyzer = SNAudioStreamAnalyzer(format: format)
        let observer = SoundObserver { [weak self] sound in
            Task { @MainActor in self?.onSound?(sound) }
        }
        let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
        try analyzer.add(request, withObserver: observer)
        self.analyzer = analyzer
        self.observer = observer

        let report: @Sendable (Double) -> Void = { [weak self] db in
            Task { @MainActor in self?.onLevel?(db) }
        }
        input.installTap(onBus: 0, bufferSize: AVAudioFrameCount(format.sampleRate / 10), format: format,
                         block: Self.tap(analyzer: analyzer, queue: analysisQueue, report: report))
        tapped = true
        engine.prepare()
        try engine.start()
    }

    /// Built outside the main actor: the microphone calls it on its own thread.
    nonisolated private static func tap(analyzer: SNAudioStreamAnalyzer, queue: DispatchQueue,
                                        report: @escaping @Sendable (Double) -> Void) -> AVAudioNodeTapBlock {
        { buffer, when in
            report(loudness(of: buffer))
            let frame = when.sampleTime
            queue.async { analyzer.analyze(buffer, atAudioFramePosition: frame) }
        }
    }

    /// How loud a buffer is, in dBFS: 0 is the loudest the microphone can take, a quiet bedroom is around -60.
    nonisolated private static func loudness(of buffer: AVAudioPCMBuffer) -> Double {
        guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return -120 }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<count { sum += channel[i] * channel[i] }
        let rms = sqrt(Double(sum) / Double(count))
        return rms > 0 ? max(-120, 20 * log10(rms)) : -120
    }

    func stop() {
        for watcher in watchers { NotificationCenter.default.removeObserver(watcher) }
        watchers = []
        end()
        onLevel = nil
        onSound = nil
    }

    private func end() {
        if tapped {
            engine.inputNode.removeTap(onBus: 0)
            tapped = false
        }
        engine.stop()
        analyzer?.removeAllRequests()
        analyzer = nil
        observer = nil
    }

    /// A phone call, an alarm from another app or headphones going in stop the microphone for a while. When it is free again,
    /// listening starts again by itself.
    private func watch() {
        let center = NotificationCenter.default
        watchers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated {
                guard let raw, AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
                self?.resume()
            }
        })
        watchers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.resume() }
        })
    }

    private func resume() {
        guard onLevel != nil else { return }
        end()
        try? AVAudioSession.sharedInstance().setActive(true)
        try? begin()
    }
}

/// Turns what the classifier hears into the three sounds a night cares about.
private final class SoundObserver: NSObject, SNResultsObserving, @unchecked Sendable {
    private let heard: @Sendable (SleepSound) -> Void

    init(heard: @escaping @Sendable (SleepSound) -> Void) {
        self.heard = heard
    }

    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let result = result as? SNClassificationResult else { return }
        for item in result.classifications.prefix(3) where item.confidence >= 0.6 {
            if let sound = Self.sound(for: item.identifier) { heard(sound) }
        }
    }

    static func sound(for identifier: String) -> SleepSound? {
        let id = identifier.lowercased()
        if id.contains("snor") { return .snoring }
        if id.contains("cough") { return .coughing }
        if id.contains("speech") || id.contains("whisper") || id.contains("conversation") || id.contains("talk") { return .talking }
        return nil
    }
}
