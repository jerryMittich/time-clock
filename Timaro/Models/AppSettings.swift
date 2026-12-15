import Foundation

/// Lightweight user preferences stored in UserDefaults.
enum AppSettings {
    enum Key {
        static let notifyOnAutoPunch = "notifyOnAutoPunch"
        static let roundingMinutes = "roundingMinutes"
        static let exitDelayMinutes = "exitDelayMinutes"
        static let dailyTargetHours = "dailyTargetHours"
        /// Starting balance of the time account, in minutes (may be negative).
        static let initialBalanceMinutes = "initialBalanceMinutes"
        /// Absence reasons other than vacation, e.g. sick leave ([String]).
        static let absenceReasons = "absenceReasons"
        /// Absence reasons with icon and colour ([AbsenceReason] as JSON); replaces `absenceReasons`.
        static let absenceReasonStyles = "absenceReasonStyles"
        /// Tags for shifts, e.g. home office ([String]).
        static let tags = "tags"
    }

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Key.notifyOnAutoPunch: true,
            Key.roundingMinutes: 0,
            Key.exitDelayMinutes: 5,
            Key.dailyTargetHours: 8.0,
            Key.initialBalanceMinutes: 0
        ])
    }

    static var notifyOnAutoPunch: Bool { UserDefaults.standard.bool(forKey: Key.notifyOnAutoPunch) }
    static var roundingMinutes: Int { UserDefaults.standard.integer(forKey: Key.roundingMinutes) }
    static var exitDelayMinutes: Int { UserDefaults.standard.integer(forKey: Key.exitDelayMinutes) }

    static let defaultVacationAllowance = 30.0

    /// Vacation allowance for a year. Falls back to the previous year's allowance, then 30 days.
    static func vacationAllowance(for year: Int) -> Double {
        let defaults = UserDefaults.standard
        for candidate in stride(from: year, through: year - 5, by: -1) {
            if let value = defaults.object(forKey: vacationKey(candidate)) as? Double {
                return value
            }
        }
        return defaultVacationAllowance
    }

    static func setVacationAllowance(_ days: Double, for year: Int) {
        UserDefaults.standard.set(days, forKey: vacationKey(year))
    }

    private static func vacationKey(_ year: Int) -> String { "vacationAllowance.\(year)" }

    /// Reasons to choose from when entering a day off that is not vacation.
    static var absenceReasons: [AbsenceReason] {
        get {
            let defaults = UserDefaults.standard
            if let data = defaults.data(forKey: Key.absenceReasonStyles),
               let reasons = try? JSONDecoder().decode([AbsenceReason].self, from: data) {
                return reasons
            }
            // Version 1.6 stored only the names.
            if let names = defaults.stringArray(forKey: Key.absenceReasons) {
                return names.map(AbsenceReason.init(name:))
            }
            return AbsenceReason.defaults
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: Key.absenceReasonStyles)
            }
        }
    }

    /// Tags to choose from when entering or editing a shift.
    static var tags: [String] {
        get { UserDefaults.standard.stringArray(forKey: Key.tags) ?? [String(localized: "Home office")] }
        set { UserDefaults.standard.set(newValue, forKey: Key.tags) }
    }

    /// Rounds a punch time to the nearest multiple of `roundingMinutes` (0 = no rounding).
    static func rounded(_ date: Date) -> Date {
        let step = roundingMinutes
        guard step > 0 else { return date }
        let interval = Double(step * 60)
        let rounded = (date.timeIntervalSinceReferenceDate / interval).rounded() * interval
        return Date(timeIntervalSinceReferenceDate: rounded)
    }
}
