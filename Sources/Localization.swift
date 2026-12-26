import Foundation

/// Supported UI languages, in the same order funkfragen.de lists them
/// (German and English first, the rest sorted by their German name).
enum Lang: String, CaseIterable, Identifiable {
    case de, en, es, fr, it, pl, ro, ru, tr, uk, zh, ar

    var id: String { rawValue }

    var label: String {
        switch self {
        case .de: return "Deutsch"
        case .en: return "English"
        case .es: return "Español"
        case .fr: return "Français"
        case .it: return "Italiano"
        case .pl: return "Polski"
        case .ro: return "Română"
        case .ru: return "Русский"
        case .tr: return "Türkçe"
        case .uk: return "Українська"
        case .zh: return "简体中文"
        case .ar: return "العربية"
        }
    }

    /// Audio voice: English has its own recordings; every other UI
    /// language plays the German audio (same rule as funkfragen.de).
    var voice: String { self == .en ? "en" : "de" }

    var isRTL: Bool { self == .ar }
}

/// Global app state: language, translations, topic titles, dark mode.
/// Mirrors the web app's `language` store + messages.json / questions-*
/// .json / topics-* .json dictionaries.
@Observable
final class AppModel {
    static let shared = AppModel()

    var lang: Lang = .de
    /// messages.json: [langCode: [englishKey: translation]]
    private var messages: [String: [String: String]] = [:]
    /// topics-<lang>.json: [germanTitle: translatedTitle]
    private var topicTitles: [String: String] = [:]
    /// questions-<lang>.json: [number: [question, a, b, c, d]]
    private var questionTranslations: [String: [String]] = [:]
    /// Manual dark-mode toggle (the web app's theme switch).
    var darkMode = false
    /// Selected class tab, shared by Practice and Questions: "V", "B",
    /// "1" (N), "2" (N→E), "3" (E→A) — the web app's ?class= param.
    var classTag = "V"

    private init() {
        if let url = Bundle.main.url(forResource: "messages", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: data) {
            messages = decoded
        }
        loadDictionaries()
    }

    /// (Re)loads the per-language dictionaries when the language changes.
    func setLanguage(_ lang: Lang) {
        self.lang = lang
        loadDictionaries()
    }

    private func loadDictionaries() {
        guard lang != .de else {
            topicTitles = [:]
            questionTranslations = [:]
            return
        }
        if let url = Bundle.main.url(forResource: "topics-\(lang.rawValue)", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            topicTitles = decoded
        } else {
            topicTitles = [:]
        }
        if let url = Bundle.main.url(forResource: "questions-\(lang.rawValue)", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([String: [String]].self, from: data) {
            questionTranslations = decoded
        } else {
            questionTranslations = [:]
        }
    }

    /// t(key, german): German inline, English keys, translations otherwise.
    func t(_ key: String, _ german: String) -> String {
        switch lang {
        case .de: return german
        case .en: return key
        default: return messages[lang.rawValue]?[key] ?? key
        }
    }

    /// Translated topic title (falls back to the German title).
    func topicTitle(_ german: String) -> String {
        topicTitles[german] ?? german
    }

    /// Translation row for a question: [question, a, b, c, d]; "" keeps
    /// the German original.
    func translation(_ number: String) -> [String] {
        questionTranslations[number] ?? []
    }
}