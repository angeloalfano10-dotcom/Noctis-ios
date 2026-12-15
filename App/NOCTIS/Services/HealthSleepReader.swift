import Foundation
import HealthKit
import NoctisCore

/// Optional, read-only Apple Health sleep reader requesting only `HKCategoryType(.sleepAnalysis)`.
/// Kept separate from NOCTIS room-sound reports; refusing access leaves NOCTIS features unaffected.
@MainActor
final class HealthSleepReader: ExternalSleepSource {
    private let healthStore = HKHealthStore()
    private static let requestedKey = "noctis.health.requested.v1"
    private static let deniedKey = "noctis.health.lastDenied.v1"

    var access: HealthAccess {
        guard HKHealthStore.isHealthDataAvailable(),
              HKObjectType.categoryType(forIdentifier: .sleepAnalysis) != nil else {
            return .unavailable
        }
        if UserDefaults.standard.bool(forKey: Self.deniedKey) {
            return .denied
        }
        if UserDefaults.standard.bool(forKey: Self.requestedKey) {
            return .allowed
        }
        return .notAsked
    }

    func requestAccess() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable(),
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return false
        }
        let granted: Bool = await withCheckedContinuation { continuation in
            healthStore.requestAuthorization(toShare: Set<HKSampleType>(), read: Set<HKObjectType>([sleepType])) { ok, _ in
                continuation.resume(returning: ok)
            }
        }
        UserDefaults.standard.set(true, forKey: Self.requestedKey)
        UserDefaults.standard.set(!granted, forKey: Self.deniedKey)
        return granted
    }

    func readSleepSummary(from start: Date, to end: Date) async -> ExternalSleepSummary? {
        guard HKHealthStore.isHealthDataAvailable(),
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return nil
        }
        let windowStart = start.addingTimeInterval(-3600)
        let windowEnd = end.addingTimeInterval(3600)
        let predicate = HKQuery.predicateForSamples(withStart: windowStart, end: windowEnd, options: [])
        let sort = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]

        let samples: [HKCategorySample] = await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: sort) { _, results, _ in
                continuation.resume(returning: (results as? [HKCategorySample]) ?? [])
            }
            healthStore.execute(query)
        }
        guard !samples.isEmpty else { return nil }

        var asleepSeconds: TimeInterval = 0
        var inBedSeconds: TimeInterval = 0
        var minStart = samples[0].startDate
        var maxEnd = samples[0].endDate

        for sample in samples {
            minStart = min(minStart, sample.startDate)
            maxEnd = max(maxEnd, sample.endDate)
            let span = max(0, sample.endDate.timeIntervalSince(sample.startDate))
            if sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue {
                inBedSeconds += span
            } else if sample.value != HKCategoryValueSleepAnalysis.awake.rawValue {
                asleepSeconds += span
            }
        }

        if inBedSeconds == 0 {
            inBedSeconds = max(asleepSeconds, maxEnd.timeIntervalSince(minStart))
        }

        UserDefaults.standard.set(false, forKey: Self.deniedKey)
        return ExternalSleepSummary(
            sourceLabel: "Apple Health (external)",
            start: minStart,
            end: maxEnd,
            asleepDuration: asleepSeconds,
            inBedDuration: inBedSeconds
        )
    }
}
