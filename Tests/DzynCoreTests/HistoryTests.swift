import Foundation
import Testing
@testable import DzynCore

private final class Clock { var now = Date(timeIntervalSince1970: 1_800_000_000) }

private struct Shelf {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("dzyn.history.\(UUID().uuidString)")
    let settings = DzynCore.Settings(defaults: UserDefaults(suiteName: "dzyn.tests.\(UUID().uuidString)")!)
    let clock = Clock()
    var file: URL { folder.appendingPathComponent("history.json") }
    func open() -> History { History(file: file, settings: settings, now: { [clock] in clock.now }) }
}

private let day: TimeInterval = 86_400

@Test func historyIsEmptyWithoutAFile() {
    let shelf = Shelf()
    let history = shelf.open()
    #expect(history.entries.isEmpty && history.failure == nil)
    #expect(!FileManager.default.fileExists(atPath: shelf.file.path))
}

@Test func addedDictationsSurviveReopeningNewestFirst() {
    let shelf = Shelf()
    let history = shelf.open()
    history.add("Раз.")
    shelf.clock.now += 60
    history.add("Два.")
    #expect(shelf.open().entries.map(\.text) == ["Два.", "Раз."])
}

@Test func onlyTheOwnerCanReadTheFile() throws {
    let shelf = Shelf()
    shelf.open().add("Секрет.")
    let mode = try FileManager.default.attributesOfItem(atPath: shelf.file.path)[.posixPermissions] as? Int
    #expect(mode == 0o600)
}

@Test func retentionDropsOldDictationsFromDiskToo() {
    let shelf = Shelf()
    shelf.open().add("Старое.")
    shelf.clock.now += 31 * day
    #expect(shelf.open().entries.isEmpty)
    shelf.settings.retention = .forever
    #expect(shelf.open().entries.isEmpty)
}

@Test func shorterRetentionAppliesOnPrune() {
    let shelf = Shelf()
    let history = shelf.open()
    history.add("Неделю назад.")
    shelf.clock.now += 8 * day
    history.add("Сегодня.")
    #expect(history.entries.count == 2)
    shelf.settings.retention = .week
    history.prune()
    #expect(history.entries.map(\.text) == ["Сегодня."])
}

@Test func foreverKeepsEverything() {
    let shelf = Shelf()
    shelf.settings.retention = .forever
    shelf.open().add("Давнее.")
    shelf.clock.now += 3000 * day
    #expect(shelf.open().entries.count == 1)
}

@Test func nothingIsWrittenWhileSavingIsOff() {
    let shelf = Shelf()
    shelf.settings.keepHistory = false
    let history = shelf.open()
    history.add("Не сохранять.")
    #expect(history.entries.isEmpty)
    #expect(!FileManager.default.fileExists(atPath: shelf.file.path))
}

@Test func removeAndClearReachTheDisk() {
    let shelf = Shelf()
    let history = shelf.open()
    history.add("Раз.")
    history.add("Два.")
    history.remove(history.entries[0].id)
    #expect(shelf.open().entries.map(\.text) == ["Раз."])
    shelf.settings.keepHistory = false
    history.clear()
    #expect(shelf.open().entries.isEmpty)
}

@Test func damagedFileIsKeptAsideNotOverwritten() throws {
    let shelf = Shelf()
    try FileManager.default.createDirectory(at: shelf.folder, withIntermediateDirectories: true)
    try Data("not json".utf8).write(to: shelf.file)
    let history = shelf.open()
    #expect(history.entries.isEmpty && history.failure != nil)
    history.add("Новое.")
    let aside = try FileManager.default.contentsOfDirectory(atPath: shelf.folder.path).filter { $0.contains("damaged") }
    #expect(aside.count == 1)
    #expect(try String(contentsOf: shelf.folder.appendingPathComponent(aside[0]), encoding: .utf8) == "not json")
}

@Test func failedWriteIsReported() throws {
    let shelf = Shelf()
    try Data().write(to: shelf.folder)  // a file where the folder should be
    let history = shelf.open()
    history.add("Некуда.")
    #expect(history.failure != nil)
}

@Test func searchIgnoresCaseAndSurroundingSpace() {
    let history = Shelf().open()
    history.add("Привіт, світе.")
    history.add("Hello there.")
    #expect(history.matching("  ПРИВІТ ").map(\.text) == ["Привіт, світе."])
    #expect(history.matching("").count == 2)
}
