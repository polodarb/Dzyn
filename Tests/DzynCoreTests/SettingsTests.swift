import Foundation
import Testing
@testable import DzynCore

private func defaults() -> UserDefaults {
    let name = "dzyn.tests.\(UUID().uuidString)"
    return UserDefaults(suiteName: name)!
}

@Test func defaultsAreAutoAndMicrophone() {
    let s = Settings(defaults: defaults(), preferredLanguages: ["en-US"])
    #expect(s.language == .auto)
    #expect(s.key == .microphone)
    #expect(s.keepHistory && s.retention == .month)
}

@Test func choicesPersist() {
    let d = defaults()
    let s = Settings(defaults: d)
    s.language = .uk
    s.key = .fn
    #expect(Settings(defaults: d).language == .uk)
    #expect(Settings(defaults: d).key == .fn)
}

@Test func languageCodes() {
    #expect(LanguageChoice.auto.codes == ["en", "ru", "uk"])
    #expect(LanguageChoice.ru.codes == ["ru"])
    #expect(LanguageChoice.ruEn.codes == ["en", "ru"])
    #expect(LanguageChoice.ukEn.codes == ["en", "uk"])
}

@Test func ukrainianWithoutRussianDefaultsToUkrainianAndEnglish() {
    #expect(Settings(defaults: defaults(), preferredLanguages: ["en-UA", "uk-UA"]).language == .ukEn)
    #expect(Settings(defaults: defaults(), preferredLanguages: ["uk-UA", "ru-UA"]).language == .auto)
    #expect(Settings(defaults: defaults(), preferredLanguages: ["ru-RU"]).language == .auto)
}

@Test func anExplicitLanguageWinsOverTheDefault() {
    let s = Settings(defaults: defaults(), preferredLanguages: ["uk-UA"])
    s.language = .auto
    #expect(s.language == .auto)
}

@Test func historyChoicesPersist() {
    let d = defaults()
    let s = Settings(defaults: d)
    s.keepHistory = false
    s.retention = .week
    #expect(!Settings(defaults: d).keepHistory && Settings(defaults: d).retention == .week)
}
