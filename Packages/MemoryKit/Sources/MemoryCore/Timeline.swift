import Foundation

extension Notebook {
    public struct TimelineMonth: Identifiable, Sendable {
        public let id: Date
        public let days: [Day]

        public struct Day: Identifiable, Sendable {
            public let id: Date
            public let latest: Entry
            public let count: Int
        }
    }

    /// Group originals by local calendar boundaries, including short and long days.
    public func timeline(calendar: Calendar) -> [TimelineMonth] {
        let groups = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.capturedAt) }
        let days = groups.compactMap { date, entries -> TimelineMonth.Day? in
            guard let latest = entries.max(by: { $0.capturedAt < $1.capturedAt }) else { return nil }
            return TimelineMonth.Day(id: date, latest: latest, count: entries.count)
        }
        let months = Dictionary(grouping: days) { day in
            calendar.dateInterval(of: .month, for: day.id)?.start ?? day.id
        }
        return months.map { date, days in
            TimelineMonth(id: date, days: days.sorted { $0.id > $1.id })
        }.sorted { $0.id > $1.id }
    }
}
