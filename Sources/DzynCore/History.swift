import Combine
import Foundation

public struct HistoryEntry: Codable, Identifiable, Equatable {
    public let id: UUID
    public let text: String
    public let date: Date
}

public enum Retention: String, CaseIterable {
    case week, month, forever
    public var days: Int? {
        switch self {
        case .week: 7
        case .month: 30
        case .forever: nil
        }
    }
}

/// Past dictations, text and time only, in one file on this Mac. Use on the main thread.
public final class History: ObservableObject {
    /// Newest first.
    @Published public private(set) var entries: [HistoryEntry] = []
    /// Why the file could not be read or written, if it could not.
    @Published public private(set) var failure: String?

    private let file: URL
    private let settings: Settings
    private let now: () -> Date

    public init(file: URL, settings: Settings, now: @escaping () -> Date = Date.init) {
        (self.file, self.settings, self.now) = (file, settings, now)
        load()
        prune()
    }

    public func add(_ text: String) {
        guard settings.keepHistory else { return }
        entries.insert(HistoryEntry(id: UUID(), text: text, date: now()), at: 0)
        entries = fresh()
        save()
    }

    public func remove(_ id: UUID) {
        entries.removeAll { $0.id == id }
        save()
    }

    public func clear() {
        entries = []
        save()
    }

    /// Drops what is older than the chosen retention.
    public func prune() {
        let kept = fresh()
        guard kept.count != entries.count else { return }
        entries = kept
        save()
    }

    public func matching(_ query: String) -> [HistoryEntry] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty ? entries : entries.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    private func fresh() -> [HistoryEntry] {
        guard let days = settings.retention.days else { return entries }
        let oldest = now().addingTimeInterval(-Double(days) * 86_400)
        return entries.filter { $0.date >= oldest }
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            entries = try JSONDecoder().decode([HistoryEntry].self, from: Data(contentsOf: file))
        } catch {
            // out of the way, so that the next write does not destroy it
            let aside = file.deletingPathExtension().appendingPathExtension("damaged-\(Int(now().timeIntervalSince1970)).json")
            do {
                try FileManager.default.moveItem(at: file, to: aside)
                failure = "The history file could not be read. It was kept as \(aside.lastPathComponent)."
            } catch {
                failure = "The history file could not be read: \(error.localizedDescription)"
                unwritable = true
            }
        }
    }

    private var unwritable = false  // an unread file is still in place

    private func save() {
        guard !unwritable else { return }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(entries).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            failure = nil
        } catch {
            failure = "The history could not be saved: \(error.localizedDescription)"
        }
    }
}
