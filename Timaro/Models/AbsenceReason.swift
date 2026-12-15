import Foundation

/// A reason for a day off other than vacation (sick leave, …), with the icon and colour it
/// is shown with. Days off store only the reason's name; the look comes from the settings.
struct AbsenceReason: Codable, Hashable, Identifiable {
    var name: String
    /// SF Symbol name.
    var icon: String
    /// One of `colorNames`.
    var colorName: String

    var id: String { name }

    init(name: String, icon: String, colorName: String) {
        self.name = name
        self.icon = icon
        self.colorName = colorName
    }

    /// A reason with the look of the matching default, or the generic look.
    init(name: String) {
        self = Self.defaults.first(where: { $0.name == name })
            ?? AbsenceReason(name: name, icon: Self.defaultIcon, colorName: Self.defaultColorName)
    }

    static let defaultIcon = "cross.case.fill"
    static let defaultColorName = "purple"

    static var defaults: [AbsenceReason] {
        [AbsenceReason(name: String(localized: "Sick leave"), icon: "cross.case.fill", colorName: "red"),
         AbsenceReason(name: String(localized: "Paternity leave"), icon: "stroller.fill", colorName: "blue"),
         AbsenceReason(name: String(localized: "Wedding leave"), icon: "heart.fill", colorName: "pink")]
    }

    static let icons = [
        "cross.case.fill", "bandage.fill", "pills.fill", "stethoscope", "heart.fill",
        "stroller.fill", "figure.and.child.holdinghands", "gift.fill", "graduationcap.fill", "book.fill",
        "briefcase.fill", "airplane", "car.fill", "house.fill", "building.columns.fill",
        "person.2.fill", "star.fill", "moon.zzz.fill", "flag.fill", "calendar"
    ]

    /// Yellow is left out: it stands for vacation.
    static let colorNames = ["purple", "red", "pink", "orange", "green", "teal", "blue", "indigo", "brown", "gray"]

    /// The look for every reason in the settings, by name. Days off whose reason was
    /// removed since fall back to `AbsenceReason(name:)`.
    static func stylesByName(_ reasons: [AbsenceReason] = AppSettings.absenceReasons) -> [String: AbsenceReason] {
        Dictionary(reasons.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
    }
}

extension Dictionary where Key == String, Value == AbsenceReason {
    func style(for name: String) -> AbsenceReason {
        self[name] ?? AbsenceReason(name: name)
    }
}
