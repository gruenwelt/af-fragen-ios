import SwiftUI

/// Questions browser (web app's /fragen): class tabs, a searchable
/// topic list, and question cards in browse mode — catalog order,
/// first answer highlighted green, taps disabled, audio controls.
struct BrowseView: View {
    @State private var model = AppModel.shared
    @State private var search = ""
    @State private var topics: [Topic] = []

    private var classTabs: [(tag: String, de: String)] {
        [("V", "V"), ("B", "B"), ("1", "N"), ("2", "N→E"), ("3", "E→A")]
    }

    /// Topics for the selected class, filtered by the search field.
    private var visibleTopics: [Topic] {
        let filtered = CatalogLoader.filter(topics, classTag: model.classTag)
        guard !search.isEmpty else { return filtered }
        let q = search.lowercased()
        return filtered.compactMap { topic in
            let qs = topic.questions.filter {
                $0.number.lowercased().contains(q)
                    || $0.question.lowercased().contains(q)
                    || $0.answers.contains { $0.lowercased().contains(q) }
            }
            return qs.isEmpty ? nil : Topic(part: topic.part, title: topic.title, questions: qs)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: Binding(
                get: { model.classTag },
                set: { model.classTag = $0 }
            )) {
                ForEach(classTabs, id: \.tag) { t in
                    Text(t.de).tag(t.tag)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal)
            .padding(.top, 6)

            List {
                ForEach(visibleTopics) { topic in
                    Section(topic.title) {
                        ForEach(topic.questions) { question in
                            QuestionCard(
                                question: question,
                                orders: nil,
                                selected: nil,
                                mode: .browse,
                                audioNumbers: topic.questions.map { $0.number },
                                onPick: { _ in }
                            )
                            .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollDismissesKeyboard(.interactively)
            .searchable(text: $search, prompt: model.t("Search", "Suchen"))
            .refreshable { reload() }
        }
        .onAppear(perform: reload)
        .onChange(of: model.lang) { _, _ in reload() }
    }

    private func reload() {
        topics = CatalogLoader.load(lang: model.lang)
    }
}