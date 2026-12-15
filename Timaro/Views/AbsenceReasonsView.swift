import SwiftUI
import SwiftData

extension AbsenceReason {
    var color: Color { .named(colorName) }
}

extension DayOffInfo {
    /// Yellow-orange for vacation, the reason's own colour for other absences.
    var color: Color {
        showsAbsence ? (absenceStyle?.color ?? Theme.absence) : Theme.pause
    }
}

/// The absence reasons (sick leave, paternity leave, …) offered when entering a day off,
/// each with its own icon and colour.
struct AbsenceReasonsView: View {
    @State private var reasons = AppSettings.absenceReasons
    @State private var editing: AbsenceReason?
    @State private var adding = false

    var body: some View {
        List {
            Section {
                ForEach(reasons) { reason in
                    Button { editing = reason } label: {
                        HStack(spacing: 12) {
                            Image(systemName: reason.icon)
                                .foregroundStyle(reason.color)
                                .frame(width: 28)
                            Text(reason.name)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { reasons.remove(atOffsets: $0) }
                .onMove { reasons.move(fromOffsets: $0, toOffset: $1) }

                Button { adding = true } label: {
                    Label("Add absence reason", systemImage: "plus")
                }
            } footer: {
                Text("Choose these when you enter a day off that isn't vacation. Absences lower that day's target like vacation, but don't count against your vacation allowance. Removing a reason keeps the days already entered with it.")
            }
        }
        .screenBackground()
        .navigationTitle("Absence reasons")
        .toolbar { EditButton() }
        .onChange(of: reasons) { _, value in AppSettings.absenceReasons = value }
        .sheet(item: $editing) { reason in
            AbsenceReasonEditor(reason: reason, takenNames: names(except: reason.name)) { updated in
                if let index = reasons.firstIndex(where: { $0.name == reason.name }) {
                    reasons[index] = updated
                }
            }
        }
        .sheet(isPresented: $adding) {
            AbsenceReasonEditor(reason: nil, takenNames: names(except: nil)) { reasons.append($0) }
        }
    }

    private func names(except name: String?) -> Set<String> {
        Set(reasons.map(\.name).filter { $0 != name })
    }
}

/// Name, colour and icon of one absence reason.
private struct AbsenceReasonEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// nil when adding a new reason.
    let original: AbsenceReason?
    let takenNames: Set<String>
    let onSave: (AbsenceReason) -> Void

    @State private var name: String
    @State private var icon: String
    @State private var colorName: String

    init(reason: AbsenceReason?, takenNames: Set<String>, onSave: @escaping (AbsenceReason) -> Void) {
        original = reason
        self.takenNames = takenNames
        self.onSave = onSave
        _name = State(initialValue: reason?.name ?? "")
        _icon = State(initialValue: reason?.icon ?? AbsenceReason.defaultIcon)
        _colorName = State(initialValue: reason?.colorName ?? AbsenceReason.defaultColorName)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmed.isEmpty && !takenNames.contains(trimmed) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: icon)
                            .font(.title2)
                            .foregroundStyle(Color.named(colorName))
                            .frame(width: 36)
                        TextField("Name", text: $name)
                    }
                } footer: {
                    if takenNames.contains(trimmed) {
                        Text("This name is already used.")
                    }
                }

                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                        ForEach(AbsenceReason.colorNames, id: \.self) { candidate in
                            Button { colorName = candidate } label: {
                                Circle()
                                    .fill(Color.named(candidate))
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        if candidate == colorName {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(LocalizedStringKey(candidate)))
                            .accessibilityAddTraits(candidate == colorName ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                        ForEach(AbsenceReason.icons, id: \.self) { candidate in
                            Button { icon = candidate } label: {
                                Image(systemName: candidate)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(candidate == icon ? .white : Color.named(colorName))
                                    .background(candidate == icon ? Color.named(colorName) : Color.clear,
                                                in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(candidate == icon ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .screenBackground()
            .navigationTitle(original == nil ? LocalizedStringKey("New absence reason") : "Edit absence reason")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let updated = AbsenceReason(name: trimmed, icon: icon, colorName: colorName)
        // Days off store the reason's name, so a renamed reason takes its days along.
        if let old = original?.name, old != updated.name {
            let days = (try? context.fetch(FetchDescriptor<VacationDay>(predicate: #Predicate { $0.reason == old }))) ?? []
            for day in days { day.reason = updated.name }
            try? context.save()
            WidgetBridge.refresh()
        }
        onSave(updated)
        dismiss()
    }
}
