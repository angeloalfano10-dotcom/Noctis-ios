import HealthKit
import SwiftUI
import NoctisCore

struct WatchComparison: View {
    let night: SleepNight
    @Environment(\.preview) private var preview
    @State private var watch: TimeInterval?
    @State private var busy = false
    @State private var status = ""
    @State private var store = HKHealthStore()
    var body: some View {
        if !preview.isOn && !night.sample && night.hasSleep && HKHealthStore.isHealthDataAvailable() {
            Tile {
                VStack(alignment:.leading,spacing:14) {
                    Label("Apple Watch comparison",systemImage:"applewatch").noctis(.headline)
                    if let watch {
                        row("Watch · Apple Health",watch,.indigo)
                        row("NOCTIS · room estimate",night.asleep,Ink.lamp)
                        Text("Difference · " + sleepDuration(abs(watch-night.asleep))).noctis(.label)
                        Button("Hide comparison") { self.watch = nil }
                    } else {
                        Footnote("Compare time asleep between \(night.start.formatted()) and \(night.end.formatted()). Reads Apple Watch sleep only on this phone. Sources stay separate.")
                        Button("Compare in Apple Health") { Task { await compare() } }.disabled(busy)
                        if busy { ProgressView() }
                        if !status.isEmpty { Footnote(status) }
                    }
                }
            }
        }
    }
    private func row(_ title:String,_ seconds:TimeInterval,_ color:Color) -> some View {
        VStack {
            LabeledContent(title,value:sleepDuration(seconds))
            ProgressView(value:min(1,seconds/max(1,night.end.timeIntervalSince(night.start)))).tint(color)
        }.accessibilityElement(children:.combine)
    }
    private func compare() async {
        busy = true
        defer { busy = false }
        let type = HKCategoryType(.sleepAnalysis)
        do {
            try await store.requestAuthorization(toShare:[],read:[type])
            let predicate = HKQuery.predicateForSamples(withStart:night.start,end:night.end)
            let query = HKSampleQueryDescriptor(predicates:[.categorySample(type:type,predicate:predicate)],sortDescriptors:[])
            let samples = try await query.result(for:store)
            let asleep = [HKCategoryValueSleepAnalysis.asleepUnspecified,.asleepCore,.asleepDeep,.asleepREM].map(\.rawValue)
            let spans = samples.compactMap { sample -> DateInterval? in
                guard asleep.contains(sample.value),
                      sample.sourceRevision.productType?.hasPrefix("Watch") == true || sample.device?.model == "Watch" else { return nil }
                return DateInterval(start:sample.startDate,end:sample.endDate)
            }
            let seconds = WatchSleep.duration(spans,during:DateInterval(start:night.start,end:night.end))
            if seconds > 0 { watch = seconds }
            else { status = "No Watch sleep available. Check Health permissions and allow time for Watch sync." }
        } catch { status = "Open Health to check sleep access, then try again." }
    }
}
