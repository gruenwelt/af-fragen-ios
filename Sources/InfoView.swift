import SwiftUI

/// Info tab — condensed version of funkfragen.de's /info page:
/// what the app is, how to use it, exam rules, credits and licence.
struct InfoView: View {
    @State private var model = AppModel.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Funkfragen")
                        .font(.largeTitle.bold())
                    Text(model.t(
                        "Prepare for the German amateur radio exam for free.",
                        "Costlos auf die Hammond-Prüfung vorbereiten."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                card(model.t("Practice", "Üben"), "play.circle",
                      model.t("Choose a section and practise with 25, 100 or 200 randomly selected questions.",
                             "Wählen Sie einen Prüfungsteil und üben Sie mit 25, 100 oder 200 zufällig ausgewählten Fragen."))
                card(model.t("Questions", "Fragen"), "questionmark.circle",
                      model.t("Browse the catalogue or choose a topic. The first answer is always correct here.",
                             "Blättern Sie im Katalog oder wählen Sie ein Thema. Die erste Antwort ist immer richtig."))
                card(model.t("Exam", "Prüfung"), "clock",
                      model.t("Take a timed mock exam. You need 19 out of 25 correct answers in each section to pass.",
                             "Simulieren Sie eine Prüfung mit Zeitlimit. Zum Bestehen brauchen Sie in jedem Teil 19 von 25 richtigen Antworten."))

                Group {
                    Text(model.t("License classes and exam sections", "Prüfungsklassen und Prüfungsteile"))
                        .font(.headline)
                    HStack(spacing: 8) {
                        ForEach(ExamPlan.all) { plan in
                            Text(plan.label)
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Color(.systemGray5)))
                        }
                    }
                    Text(model.t(
                        "The questions come from the official catalogue (third edition, March 2024), under the Data Licence Germany – Attribution 2.0 by the Federal Network Agency. Funkfragen is independent of the Federal Network Agency and DARC. We cannot guarantee that the information is accurate, complete or up to date. Use it at your own risk.",
                        "Die Fragen stammen aus dem offiziellen Katalog (3. Auflage, März 2024) unter der Data Licence Germany – Attribution 2.0 der Bundesnetzagentur. Funkfragen ist unabhängig von Bundesnetzagentur und DARC. Wir übernehmen keine Gewähr für Richtigkeit, Vollständigkeit und Aktualität. Nutzung auf eigenes Risiko."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(model.t(
                        "Translations are machine-generated study aids. Refer to the German text for the original wording. The official exam may use different wording. Answer order is randomised. A formula sheet is provided for technical sections; a non-programmable calculator without text storage may be brought.",
                        "Übersetzungen sind maschinell erstellte Lernhilfen. Originalwortlaut: deutscher Text. Die offizielle Prüfung kann andere Formulierungen verwenden. Die Reihenfolge der Antworten ist zufällig. Für technische Teile gibt es einen Formelsatz; ein nicht programmierbarer Taschenrechner ohne Textspeicher ist erlaubt."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(model.t(
                        "After the final section, expand each result to see the solutions. “Retry mistakes” covers incorrect and skipped questions. Choose the red cross to submit a section or quit the exam. Each section is submitted automatically when time runs out.",
                        "Nach dem letzten Teil können Sie jedes Ergebnis ausklappen, um die Lösungen zu sehen. „Fehler wiederholen“ umfasst falsche und übersprungene Fragen. Das rote Kreuz gibt einen Teil ab oder bricht die Prüfung ab. Jeder Teil wird bei Zeitablauf automatisch abgegeben."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 6) {
                    Text(model.t("Thanks to", "Dank an"))
                        .font(.headline)
                    Text(model.t(
                        "The questions come from the Bundesnetzagentur catalogue; the source code is available on GitHub.",
                        "Die Fragen stammen aus dem Katalog der Bundesnetzagentur; der Quellcode ist auf GitHub verfügbar."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding()
        }
    }

    private func card(_ title: String, _ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.green)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}