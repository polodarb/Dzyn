import Foundation

public enum LanguageChoice: String, CaseIterable {
    case auto, ruEn, ukEn, ru, uk, en
    public var codes: [String] {
        switch self {
        case .auto: ["en", "ru", "uk"]
        case .ruEn: ["en", "ru"]  // Russian and Ukrainian are the pair the model mistakes for one another
        case .ukEn: ["en", "uk"]
        case .ru, .uk, .en: [rawValue]
        }
    }
}

public final class Settings {
    private let defaults: UserDefaults
    private let preferredLanguages: [String]

    public init(defaults: UserDefaults = .standard, preferredLanguages: [String] = Locale.preferredLanguages) {
        (self.defaults, self.preferredLanguages) = (defaults, preferredLanguages)
    }

    public var language: LanguageChoice {
        get { defaults.string(forKey: "language").flatMap(LanguageChoice.init) ?? defaultLanguage }
        set { defaults.set(newValue.rawValue, forKey: "language") }
    }

    public var key: DictationKey {
        get { defaults.string(forKey: "key").flatMap(DictationKey.init) ?? .microphone }
        set { defaults.set(newValue.rawValue, forKey: "key") }
    }

    public var keepHistory: Bool {
        get { defaults.object(forKey: "keepHistory") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "keepHistory") }
    }

    public var retention: Retention {
        get { defaults.string(forKey: "retention").flatMap(Retention.init) ?? .month }
        set { defaults.set(newValue.rawValue, forKey: "retention") }
    }

    /// Someone whose Mac speaks Ukrainian and not Russian must not get their speech written out in Russian.
    private var defaultLanguage: LanguageChoice {
        let codes = preferredLanguages.map { $0.prefix { $0 != "-" && $0 != "_" }.lowercased() }
        return codes.contains("uk") && !codes.contains("ru") ? .ukEn : .auto
    }
}
