import Foundation

/// A date phrase limits when a passage was saved. It says nothing about when an event happened.
struct RecallQuery {
    let topic: String
    let dates: Range<Date>?
    let label: String?
    let invalidPeriod: Bool

    init(_ text: String, now: Date, calendar: Calendar) {
        let words = text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        var remaining = words
        var periods: [Range<Date>] = []
        var invalid = false

        // Parse from the end so removing a date does not shift earlier words.
        for end in words.indices.reversed() where end < remaining.count {
            guard let match = Self.period(endingAt: end, words: words, now: now, calendar: calendar) else { continue }
            var start = match.start
            if start > 0 {
                let previous = words[start - 1]
                if ["since", "before", "after", "until", "through", "between"].contains(previous) {
                    invalid = true
                }
                if ["in", "on", "from", "during"].contains(previous) { start -= 1 }
            }
            remaining.removeSubrange(start...end)
            if let dates = match.dates { periods.append(dates) } else { invalid = true }
        }
        invalidPeriod = invalid || periods.count > 1
        dates = periods.first
        if let dates {
            let formatter = DateIntervalFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            label = formatter.string(from: dates.lowerBound, to: dates.upperBound.addingTimeInterval(-1))
            topic = remaining.joined(separator: " ")
        } else {
            label = nil
            topic = text
        }
    }

    private typealias Period = (start: Int, dates: Range<Date>?)

    private static func period(endingAt end: Int, words: [String], now: Date, calendar: Calendar) -> Period? {
        func shifted(_ unit: Calendar.Component, by offset: Int) -> Range<Date>? {
            // Moving from the first instant of the unit handles short months and DST boundaries.
            guard let current = calendar.dateInterval(of: unit, for: now),
                  let target = calendar.date(byAdding: unit, value: offset, to: current.start),
                  let interval = calendar.dateInterval(of: unit, for: target) else { return nil }
            return interval.start..<interval.end
        }

        let word = words[end]
        if word == "today" || word == "yesterday" {
            return (end, shifted(.day, by: word == "today" ? 0 : -1))
        }
        guard end > 0 else { return nil }
        let previous = words[end - 1]
        let units: [String: Calendar.Component] = [
            "day": .day, "week": .weekOfYear, "month": .month, "year": .year
        ]
        if let unit = units[word], previous == "last" || previous == "this" {
            return (end - 1, shifted(unit, by: previous == "last" ? -1 : 0))
        }
        if word == "ago", end >= 2 {
            let key = previous.hasSuffix("s") ? String(previous.dropLast()) : previous
            guard let unit = units[key] else { return nil }
            let numbers = ["zero", "one", "two", "three", "four", "five", "six", "seven",
                           "eight", "nine", "ten", "eleven", "twelve"]
            let number = words[end - 2]
            guard let count = Int(number) ?? numbers.firstIndex(of: number) ?? (number == "a" ? 1 : nil),
                  (0...9999).contains(count) else { return (end - 2, nil) }
            return (end - 2, shifted(unit, by: -count))
        }
        let months = ["january", "february", "march", "april", "may", "june",
                      "july", "august", "september", "october", "november", "december"]
        if word.count == 4, let year = Int(word), let month = months.firstIndex(of: previous) {
            var gregorian = Calendar(identifier: .gregorian)
            gregorian.timeZone = calendar.timeZone
            guard let start = gregorian.date(from: DateComponents(year: year, month: month + 1, day: 1)),
                  let next = gregorian.date(byAdding: .month, value: 1, to: start) else { return (end - 1, nil) }
            return (end - 1, start..<next)
        }
        return nil
    }
}
