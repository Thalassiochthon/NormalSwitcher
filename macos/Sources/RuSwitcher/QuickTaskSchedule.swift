import Foundation

struct QuickTaskLabel: Codable, Equatable, Hashable {
    enum Tint: String, Codable, CaseIterable, Identifiable {
        case orange, blue, green, purple, red, gray
        var id: Self { self }

        var title: String {
            switch self {
            case .orange: taskText("Orange", "Оранжевая")
            case .blue: taskText("Blue", "Синяя")
            case .green: taskText("Green", "Зелёная")
            case .purple: taskText("Purple", "Фиолетовая")
            case .red: taskText("Red", "Красная")
            case .gray: taskText("Gray", "Серая")
            }
        }
    }

    var tint: Tint
    var name: String
    var title: String { name.isEmpty ? tint.title : name }
}

struct QuickTaskSchedule: Codable, Equatable {
    enum Frequency: String, Codable, CaseIterable, Identifiable {
        case daily, weekly, monthly
        var id: Self { self }

        var title: String {
            switch self {
            case .daily: taskText("Daily", "Ежедневно")
            case .weekly: taskText("Weekly", "По дням недели")
            case .monthly: taskText("Monthly", "Ежемесячно")
            }
        }
    }

    var frequency: Frequency
    var start: Date
    var weekInterval = 1
    var weekdays: Set<Int> = [] // Gregorian: Sunday = 1, Monday = 2.

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = 2
        return calendar
    }

    var isValid: Bool {
        frequency != .weekly || ((1...52).contains(weekInterval) &&
            !weekdays.isEmpty && weekdays.allSatisfy { (1...7).contains($0) })
    }

    func next(onOrAfter date: Date, calendar: Calendar = Self.calendar) -> Date? {
        guard isValid else { return nil }
        let first = calendar.startOfDay(for: start)
        let earliest = max(first, calendar.startOfDay(for: date))
        switch frequency {
        case .daily:
            return earliest
        case .weekly:
            guard let startingWeek = calendar.dateInterval(of: .weekOfYear, for: first)?.start,
                  let currentWeek = calendar.dateInterval(of: .weekOfYear, for: earliest)?.start
            else { return nil }
            let elapsed = calendar.dateComponents([.day], from: startingWeek, to: currentWeek).day ?? 0
            let remainder = (elapsed / 7) % weekInterval
            let offset = (remainder == 0 ? 0 : weekInterval - remainder) * 7
            guard let week = calendar.date(byAdding: .day, value: offset, to: currentWeek) else { return nil }
            let days = weekdays.map { ($0 + 5) % 7 }.sorted()
            for day in days {
                if let candidate = calendar.date(byAdding: .day, value: day, to: week), candidate >= earliest {
                    return candidate
                }
            }
            return calendar.date(byAdding: .day, value: 7 * weekInterval + days[0], to: week)
        case .monthly:
            let day = calendar.component(.day, from: first)
            guard let month = calendar.dateInterval(of: .month, for: earliest)?.start else { return nil }
            func occurrence(in month: Date) -> Date? {
                guard let count = calendar.range(of: .day, in: .month, for: month)?.count else { return nil }
                return calendar.date(byAdding: .day, value: min(day, count) - 1, to: month)
            }
            if let candidate = occurrence(in: month), candidate >= earliest { return candidate }
            guard let followingMonth = calendar.date(byAdding: .month, value: 1, to: month) else { return nil }
            return occurrence(in: followingMonth)
        }
    }

    func next(after date: Date, calendar: Calendar = Self.calendar) -> Date? {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: date) else { return nil }
        return next(onOrAfter: tomorrow, calendar: calendar)
    }
}
