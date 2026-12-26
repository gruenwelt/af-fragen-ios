import Foundation

/// One catalog question. `answers` is always in the catalog's original
/// order with the correct answer at index 0 (answer_a). Sessions shuffle
/// a display order separately; the question itself stays untouched.
struct Question: Identifiable, Hashable {
    let number: String
    let question: String
    let answers: [String]
    /// "1"/"2"/"3" for the technical classes N/E/A, "B" for operating
    /// procedures, "V" for regulations — the web app's topLevelClass.
    let classTag: String
    let topic: String

    var id: String { number }
}

/// A leaf topic of the catalog: a group of questions under a path of
/// section titles (part › … › topic).
struct Topic: Identifiable, Hashable {
    let part: String
    let title: String
    let questions: [Question]

    var id: String { part + "§" + title }
}

enum CatalogLoader {
    private struct RawSection: Codable {
        let title: String
        let questions: [RawQuestion]?
        let sections: [RawSection]?
    }

    private struct RawQuestion: Codable {
        let number: String
        let question: String
        let classTag: String?
        let answerA: String
        let answerB: String
        let answerC: String
        let answerD: String

        enum CodingKeys: String, CodingKey {
            case number, question
            case classTag = "class"
            case answerA = "answer_a"
            case answerB = "answer_b"
            case answerC = "answer_c"
            case answerD = "answer_d"
        }
    }

    /// Loads the catalog tree and flattens it into topics, applying the
    /// selected language overlay (questions-<lang>.json, topics-<lang>.json).
    static func load(lang: Lang) -> [Topic] {
        guard let url = Bundle.main.url(forResource: "fragenkatalog3b", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let tree = try? JSONDecoder().decode([RawSection].self, from: data)
        else { return [] }

        let model = AppModel.shared
        var topics: [Topic] = []

        func walk(_ sections: [RawSection], path: [String]) {
            for section in sections {
                let rawTitle = clean(section.title)
                let title = model.topicTitle(rawTitle)
                let current = path + [rawTitle]
                let partTag = partTag(of: current.first ?? "")
                if let questions = section.questions, !questions.isEmpty {
                    let mapped = questions.map { q -> Question in
                        let overlay = model.translation(q.number)
                        func text(_ translation: String?, _ original: String) -> String {
                            translation?.isEmpty == false ? translation! : stripHTML(original)
                        }
                        return Question(
                            number: q.number,
                            question: text(overlay.first, q.question),
                            answers: [
                                text(overlay.count > 1 ? overlay[1] : nil, q.answerA),
                                text(overlay.count > 2 ? overlay[2] : nil, q.answerB),
                                text(overlay.count > 3 ? overlay[3] : nil, q.answerC),
                                text(overlay.count > 4 ? overlay[4] : nil, q.answerD),
                            ],
                            classTag: partTag == "1" ? (q.classTag ?? "") : partTag,
                            topic: title
                        )
                    }
                    topics.append(Topic(part: partTag, title: title, questions: mapped))
                }
                if let sub = section.sections {
                    walk(sub, path: current)
                }
            }
        }
        walk(tree, path: [])
        return topics
    }

    /// Top-level part tag: technical questions keep their own class
    /// ("1"/"2"/"3"), the other two parts are "B" and "V".
    private static func partTag(of firstTitle: String) -> String {
        if firstTitle.contains("Technische") { return "1" }
        if firstTitle.contains("Betriebliche") { return "B" }
        return "V"
    }

    /// Questions of one class tab (V, B, N, N→E, E→A → tags V/B/1/2/3);
    /// an empty tag means "all".
    static func filter(_ topics: [Topic], classTag: String) -> [Topic] {
        if classTag.isEmpty { return topics }
        return topics.compactMap { topic in
            let questions = topic.questions.filter { $0.classTag == classTag }
            return questions.isEmpty ? nil : Topic(part: topic.part, title: topic.title, questions: questions)
        }
    }

    /// Random sample for a session (25/100/200 questions), like the web
    /// app's `initializeSession`: shuffle the filtered pool, slice.
    static func sample(topics: [Topic], classTag: String, limit: Int) -> [Question] {
        let pool = filter(topics, classTag: classTag).flatMap(\.questions)
        return Array(pool.shuffled().prefix(limit))
    }

    private static func clean(_ title: String) -> String {
        title.replacingOccurrences(of: "Prüfungsfragen im Prüfungsteil: ", with: "")
    }

    /// Removes HTML tags (the web app renders HTML; this app shows
    /// plain text; KaTeX markup is left as-is).
    private static func stripHTML(_ text: String) -> String {
        text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}