import DzynCore
import SwiftUI

struct HistoryView: View {
    @Bindable var model: AppModel
    @ObservedObject var history: History

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .searchable(text: $model.historyQuery, placement: .toolbar, prompt: "Search")
            .safeAreaInset(edge: .bottom) {
                if let failure = history.failure {
                    Label(failure, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .padding(10)
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        let days = HistoryDay.group(history.matching(model.historyQuery))
        if history.entries.isEmpty {
            ContentUnavailableView {
                Label("No Dictations Yet", systemImage: "waveform")
            } description: {
                Text(model.keepsHistory
                     ? "What you dictate appears here and stays on this Mac."
                     : "Saving history is turned off in Settings.")
            }
        } else if days.isEmpty {
            ContentUnavailableView.search(text: model.historyQuery)
        } else {
            List {
                ForEach(days) { day in
                    Section(day.title) {
                        ForEach(day.entries) { entry in
                            HistoryRow(entry: entry, copy: { model.copy(entry.text) }, delete: { history.remove(entry.id) })
                        }
                    }
                }
            }
        }
    }
}

private struct HistoryDay: Identifiable {
    let id: Date
    let entries: [HistoryEntry]

    var title: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(id) { return "Today" }
        if calendar.isDateInYesterday(id) { return "Yesterday" }
        return id.formatted(date: .long, time: .omitted)
    }

    static func group(_ entries: [HistoryEntry]) -> [HistoryDay] {
        Dictionary(grouping: entries) { Calendar.current.startOfDay(for: $0.date) }
            .map { HistoryDay(id: $0.key, entries: $0.value) }
            .sorted { $0.id > $1.id }
    }
}
