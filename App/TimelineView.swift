import MemoryCore
import SwiftUI

struct TimelineView: View {
    let notebook: Notebook
    let selectedDay: Date?
    let choose: (Date?) -> Void
    @Environment(\.calendar) private var calendar
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(notebook.timeline(calendar: calendar)) { month in
                    Section {
                        ForEach(month.days) { day in
                            dayButton(day)
                        }
                    } header: {
                        Text(month.id, format: .dateTime.month(.wide).year())
                            .textCase(nil)
                    }
                }
            }
            .navigationTitle("Timeline")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                if selectedDay != nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("All dates") { select(nil) }
                    }
                }
            }
        }
        #if os(macOS)
        .frame(width: 440, height: 440)
        #endif
    }

    private func select(_ date: Date?) {
        choose(date)
        dismiss()
    }

    private func dayButton(_ day: Notebook.TimelineMonth.Day) -> some View {
        Button {
            select(day.id)
        } label: {
            HStack(spacing: 14) {
                Text(day.id, format: .dateTime.day())
                    .font(.title2.weight(.medium).monospacedDigit())
                    .frame(minWidth: 42, minHeight: 44)
                    .background(.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(day.id, format: .dateTime.weekday(.wide)).font(.headline)
                    Text(verbatim: day.latest.displayText)
                        .font(.system(.body, design: .serif))
                        .lineLimit(2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(day.count, format: .number)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                Image(systemName: selectedDay == day.id ? "checkmark" : "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(day.id, format: .dateTime.weekday().month().day().year()))
        .accessibilityValue(Text("Memories saved: \(day.count)"))
        .accessibilityIdentifier("timeline-day")
    }
}
