import Foundation

public enum SleepInsights {
    /// One bar per wake date. Keep the longest usable session, never count missing nights as zero.
    public static func period(_ nights: [SleepNight], ending: Date, days: Int,
                              calendar: Calendar = .current) -> [SleepNight] {
        let last = calendar.startOfDay(for: ending)
        guard days > 0, let first = calendar.date(byAdding: .day, value: 1 - days, to: last) else { return [] }
        var best: [Date: SleepNight] = [:]
        for night in nights {
            let day = night.wakeDay(calendar: calendar)
            guard day >= first, day <= last, night.hasSleep else { continue }
            if night.asleep > (best[day]?.asleep ?? 0) { best[day] = night }
        }
        return best.keys.sorted().compactMap { best[$0] }
    }

    /// Typical change between successive logged nights, including across midnight.
    public static func variation(_ dates: [Date], calendar: Calendar = .current) -> Int? {
        guard dates.count >= 2 else { return nil }
        let minutes = dates.map { calendar.component(.hour, from: $0) * 60 + calendar.component(.minute, from: $0) }
        var sum = 0
        for (a, b) in zip(minutes, minutes.dropFirst()) {
            let distance = abs(a - b)
            sum += min(distance, 1440 - distance)
        }
        return Int((Double(sum) / Double(dates.count - 1)).rounded())
    }

    public static func comparison(_ night: SleepNight, history: [SleepNight], calendar: Calendar = .current) -> String? {
        guard night.hasSleep, let yesterday = calendar.date(byAdding: .day, value: -1, to: night.end) else { return nil }
        let earlier = period(history, ending: yesterday, days: 7, calendar: calendar)
        guard earlier.count >= 2, let average = SleepTrend.averageAsleep(earlier) else { return nil }
        let delta = Int(((night.asleep - average) / 60).rounded())
        let baseline = "your \(earlier.count)-night average"
        if delta == 0 { return "You matched \(baseline)." }
        let difference = sleepDuration(Double(abs(delta)) * 60)
        return "\(difference) \(delta > 0 ? "above" : "below") \(baseline)."
    }
}
