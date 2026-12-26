import SwiftUI

/// Root app: four tabs mirroring funkfragen.de's header nav —
/// Practice (/), Questions (/fragen), Exam (/pruefung), Info (/info) —
/// plus the language menu from the header.
struct RootView: View {
    @State private var model = AppModel.shared
    @State private var tab = 0

    private var tabs: [(title: String, icon: String)] {
        [
            (model.t("Practice", "Üben"), "play.circle"),
            (model.t("Questions", "Fragen"), "questionmark.circle"),
            (model.t("Exam", "Prüfung"), "clock"),
            (model.t("Info", "Info"), "info.circle"),
        ]
    }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                PracticeTab()
                    .navigationTitle(tabs[0].title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { languageMenu }
            }
            .tag(0)
            NavigationStack {
                BrowseView()
                    .navigationTitle(tabs[1].title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { languageMenu }
            }
            .tag(1)
            NavigationStack {
                ExamTab()
                    .navigationTitle(tabs[2].title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { languageMenu }
            }
            .tag(2)
            NavigationStack {
                InfoView()
                    .navigationTitle(tabs[3].title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { languageMenu }
            }
            .tag(3)
        }
        .environment(model)
        .tint(.green)
        .preferredColorScheme(model.darkMode ? .dark : .light)
    }

    /// Header language selector (web app's language dropdown).
    private var languageMenu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                ForEach(Lang.allCases) { lang in
                    Button(lang.label) {
                        model.setLanguage(lang)
                    }
                }
                Divider()
                Button {
                    model.darkMode.toggle()
                } label: {
                    Label(model.darkMode
                        ? model.t("Switch to light mode", "Zum hellen Modus wechseln")
                        : model.t("Switch to dark mode", "Zum dunklen Modus wechseln"),
                          systemImage: model.darkMode ? "sun.max" : "moon")
                }
            } label: {
                Text(model.lang.label)
                    .font(.subheadline)
            }
        }
    }
}

@main
struct FunkfragenApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}