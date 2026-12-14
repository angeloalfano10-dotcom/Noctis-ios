import AVFoundation
import NoctisCore
import SwiftUI

final class SoundPreview {
    private var player: AVAudioPlayer?
    func play(_ tone: Int) {
        stop()
        guard let url = Bundle.main.url(forResource: "tone\(tone)", withExtension: "m4a") else { return }
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
    }
    func stop() { player?.stop() }
}

struct VoiceSample: View {
    @Environment(AppModel.self) private var model
    @State private var speaker = AVSpeechSynthesizer()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                speaker.stopSpeaking(at: .immediate)
                let ai = model.local.ai
                let sample = AVSpeechUtterance(string: PersonalityPicker.sample(ai.personality, name: ai.nickname))
                let gender: AVSpeechSynthesisVoiceGender = VoicePicker.isFemale(ai.voice) ? .female : .male
                let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
                sample.voice = voices.first { $0.gender == gender } ?? AVSpeechSynthesisVoice(language: "en-US")
                sample.rate = ai.personality == .calm ? 0.42 : 0.5
                speaker.speak(sample)
            } label: {
                Label("Hear a sample", systemImage: "speaker.wave.2").frame(minHeight: 44)
            }
            Footnote("Uses an iPhone voice to preview the style. The voice on NOCTIS will sound different.")
        }.onDisappear { speaker.stopSpeaking(at: .immediate) }
    }
}
