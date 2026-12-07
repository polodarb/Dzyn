import DzynCore

extension DictationKey {
    var title: String {
        switch self {
        case .microphone: "Microphone key (F5)"
        case .fn: "Fn / Globe"
        case .rightOption: "Right Option"
        case .rightCommand: "Right Command"
        }
    }

    var invitation: String {
        switch self {
        case .microphone: "Click the microphone key and talk"
        case .fn: "Hold Fn and talk"
        case .rightOption: "Hold right Option and talk"
        case .rightCommand: "Hold right Command and talk"
        }
    }

    var gesture: String {
        locksOnClick ? "Click again to finish, or hold the key while you talk. Esc cancels."
                     : "Let go to finish, or press twice for hands-free. Esc cancels."
    }

    var usage: String {
        let gesture = locksOnClick
            ? "Click to start and click to stop, or hold to talk."
            : "Hold to talk, or press twice for hands-free."
        let note = switch self {
        case .microphone:
            " While Dzyn runs, the key does not open system Dictation; quitting Dzyn gives it back."
        case .fn:
            " In Keyboard settings set \u{201C}Press 🌐 key to\u{201D} to \u{201C}Do Nothing\u{201D}, change the Dictation shortcut if it is \u{201C}Press 🌐 twice\u{201D}, and turn Fn off in other dictation apps."
        case .rightOption, .rightCommand:
            ""
        }
        return gesture + " Esc cancels." + note
    }
}

extension LanguageChoice {
    static let menuOrder: [LanguageChoice] = [.auto, .ukEn, .uk, .en, .ruEn, .ru]

    var title: String {
        switch self {
        case .auto: "Auto (Ukrainian, English, Russian)"
        case .ukEn: "Ukrainian and English"
        case .uk: "Ukrainian"
        case .en: "English"
        case .ruEn: "Russian and English"
        case .ru: "Russian"
        }
    }
}

extension Retention {
    var title: String {
        switch self {
        case .week: "7 days"
        case .month: "30 days"
        case .forever: "Forever"
        }
    }
}
