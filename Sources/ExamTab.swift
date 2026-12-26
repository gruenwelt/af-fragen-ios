import SwiftUI

/// Exam plans (exams.ts): key, label, section keys. Section keys V/B
/// are standalone pools; N/E/A map to technical classes "1"/"2"/"3".
struct ExamPlan: Identifiable, Hashable {
    let key: String
    let label: String
    let sections: [String]
    var id: String { key }

    static let all: [ExamPlan] = [
        ExamPlan(key: "N", label: "N", sections: ["V", "B", "N"]),
        ExamPlan(key: "E", label: "E", sections: ["V", "B", "N", "E"]),
        ExamPlan(key: "A", label: "A", sections: ["V", "B", "N", "E", "A"]),
        ExamPlan(key: "NE", label: "N→E", sections: ["E"]),
        ExamPlan(key: "NA", label: "N→A", sections: ["E", "A"]),
        ExamPlan(key: "EA", label: "E→A", sections: ["A"]),
    ]

    static func selected(_ key: String) -> ExamPlan {
        all.first { $0.key == key } ?? all[0]
    }

    /// Minutes per section: Technical A gets 60, everything else 45.
    func minutes(_ section: String) -> Int { section == "A" ? 60 : 45 }

    /// Title: "Klasse N" for single-letter plans, "Zusatzprüfung N→E"
    /// for upgrades (same rule as the web app).
    func title(_ m: AppModel) -> String {
        let prefix = key.count == 1 ? m.t("Class", "Klasse") : m.t("Upgrade", "Zusatzprüfung")
        return prefix + " " + label
    }

    func sectionName(_ key: String, _ m: AppModel) -> String {
        switch key {
        case "V": return m.t("Regulations", "Vorschriften")
        case "B": return m.t("Operating procedures", "Betriebliche Kenntnisse")
        case "N": return m.t("Technical N", "Technik N")
        case "E": return m.t("Technical E", "Technik E")
        default: return m.t("Technical A", "Technik A")
        }
    }
}

/// Exam engine: multi-section timed mock exam. Each section samples 25
/// questions from its pool, answers shuffle, picks are changeable, a
/// per-section timer runs (A→60 min, else 45); timeout submits the
/// section automatically; between sections a pause screen appears; the
/// final screen lists missed questions per section and offers
/// "Fehler wiederholen" / "Beenden". Mirrors routes/pruefung/+page.svelte.
@Observable
@MainActor
final class ExamEngine {
    struct Item: Identifiable {
        let question: Question
        var order: [Int]      // display order → original index
        var pick: Int?        // display index
        var id: String { question.number }
    }
    struct SectionResult: Identifiable {
        let id: String
        let items: [Item]
        var score: Int
    }

    enum Mode { case setup, exam, pause, results }

    var planKey = "N"
    var mode: Mode = .setup
    var results: [SectionResult] = []
    var items: [Item] = []
    var pos = 0
    var secondsLeft = 0
    var showExitDialog = false
    var timedOutSection = false

    private var timer: Timer?
    var step = 0

    var plan: ExamPlan { ExamPlan.selected(planKey) }
    var parts: [String] { plan.sections }
    var currentKey: String { parts[step] }
    var current: Item? { items.indices.contains(pos) ? items[pos] : nil }

    func setPlan(_ key: String) {
        planKey = key
        reset()
    }

    func reset() {
        timer?.invalidate()
        timer = nil
        mode = .setup
        results = []
        items = []
        pos = 0
        step = 0
        secondsLeft = 0
        showExitDialog = false
        timedOutSection = false
    }

    func start() {
        results = []
        step = 0
        begin()
    }

    /// Sample 25 questions for the current section (retry: missed only).
    private func begin() {
        timer?.invalidate()
        let key = currentKey
        let retry = results.first { $0.id == key }
        let pool: [Question]
        if let retry {
            pool = retry.items.filter { missed($0) }.map { $0.question }
        } else {
            pool = CatalogLoader.load(lang: AppModel.shared.lang)
                .flatMap(\.questions)
                .filter { q in
                    let technical: [String: String] = ["N": "1", "E": "2", "A": "3"]
                    return q.classTag == (technical[key] ?? key)
                }
            guard pool.count >= 25 else { mode = .setup; return }
        }
        items = Array(pool.shuffled().prefix(25)).map {
            Item(question: $0, order: [0, 1, 2, 3].shuffled(), pick: nil)
        }
        pos = 0
        step = parts.firstIndex(of: key) ?? 0
        mode = .exam
        secondsLeft = plan.minutes(key) * 60
        timedOutSection = false
        startTimer()
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
            guard let self, self.mode == .exam else { return }
            self.secondsLeft -= 1
            if self.secondsLeft <= 0 {
                t.invalidate()
                self.timedOutSection = true
                self.finish()
            }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func missed(_ item: Item) -> Bool {
        item.pick == nil || item.order[item.pick!] != 0
    }

    var answered: Int { items.filter { $0.pick != nil }.count }

    func pick(_ display: Int) {
        guard mode == .exam, let item = current else { return }
        items[pos].pick = display
    }

    /// Submit the section and advance (manual submit). The next section
    /// starts immediately; a timeout goes through the pause screen.
    func submitAndAdvance() {
        guard mode == .exam else { return }
        finish()
        if step + 1 < parts.count {
            step += 1
            begin()
        }
    }

    func startNextSection() {
        guard mode == .pause else { return }
        step += 1
        begin()
    }

    private func finish() {
        guard mode == .exam else { return }
        timer?.invalidate()
        timer = nil
        let key = currentKey
        let merged = results.first { $0.id == key }?.items.map { old in
            items.first { $0.question.number == old.question.number } ?? old
        } ?? items
        let result = SectionResult(id: key, items: merged, score: merged.count - merged.filter { missed($0) }.count)
        if let idx = results.firstIndex(where: { $0.id == key }) {
            results[idx] = result
        } else {
            results.append(result)
        }
        mode = step + 1 < parts.count ? .pause : .results
    }

    func quit() {
        timer?.invalidate()
        timer = nil
        reset()
    }

    var failed: [SectionResult] { results.filter { $0.score < 19 } }
    var passed: Bool { !failed.isEmpty == false }
    /// Retry: sections with missed questions, replaying only those.
    var retries: [(id: String, items: [Item])] {
        results.map { r in (id: r.id, items: r.items.filter { missed($0) }) }
            .filter { !$0.items.isEmpty }
    }

    func retryMissed() {
        guard !retries.isEmpty else { return }
        let ids = retries.map(\.id)
        // Replay only the failed sections with their missed questions.
        planKey = planKey // keep plan; parts come from results below
        retryParts = ids
        step = 0
        beginRetry()
    }

    private var retryParts: [String] = []

    private func beginRetry() {
        timer?.invalidate()
        let key = retryParts[step]
        let items = results.first { $0.id == key }?.items.filter { missed($0) } ?? []
        self.items = items.map { var i = $0; i.pick = nil; return i }
        pos = 0
        mode = .exam
        secondsLeft = plan.minutes(key) * 60
        startTimer()
    }

    private func nextRetry() {
        if step + 1 < retryParts.count {
            step += 1
            beginRetry()
        } else {
            mode = .results
        }
    }
}

struct ExamTab: View {
    @State private var engine = ExamEngine()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            switch engine.mode {
            case .setup: setupView
            case .exam: examView
            case .pause: pauseView
            case .results: resultsView
            }
        }
    }

    // ---- Plan tabs + setup ----
    private var setupView: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Prüfung", selection: Binding(
                    get: { engine.planKey },
                    set: { engine.setPlan($0) }
                )) {
                    ForEach(ExamPlan.all) { p in
                        Text(p.label).tag(p.key)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                VStack(alignment: .leading, spacing: 6) {
                    Text(engine.plan.title(AppModel.shared))
                        .font(.title2.bold())
                    Text("\(engine.plan.sections.count * 25) Fragen · \(engine.plan.sections.reduce(0) { $0 + engine.plan.minutes($1) }) Minuten")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 10) {
                    ForEach(engine.plan.sections, id: \.self) { key in
                        HStack {
                            Text(key)
                                .font(.caption.bold())
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(Color(.systemGray5)))
                            Text(engine.plan.sectionName(key, AppModel.shared))
                                .font(.subheadline)
                            Spacer()
                            Text("25 Fragen")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(engine.plan.minutes(key)) min")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(AppModel.shared.t(
                        "You need at least 19 out of 25 correct in each section. Results appear at the end.",
                        "Mindestens 19 von 25 richtig pro Teil. Die Auswertung folgt am Schluss."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)

                Button {
                    engine.start()
                } label: {
                    Text(AppModel.shared.t("Start exam", "Prüfung starten"))
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.green)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 40)
            }
            .padding()
        }
    }

    // ---- Running section ----
    private var examView: some View {
        VStack(spacing: 0) {
            if let item = engine.current {
                ScrollView {
                    QuestionCard(
                        question: item.question,
                        orders: item.order,
                        selected: item.pick,
                        mode: .exam,
                        audioNumbers: nil,
                        onPick: { engine.pick($0) }
                    )
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .id(item.id)
                    Spacer(minLength: 90)
                }
                examFooter
            } else {
                ProgressView()
            }
        }
        .overlay(alignment: .bottom) {
            if engine.showExitDialog { exitDialog }
        }
    }

    private var examFooter: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                Button {
                    if engine.pos > 0 { engine.pos -= 1 }
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.title2.bold())
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Color(.systemGray5)))
                }
                .buttonStyle(.plain)
                .disabled(engine.pos == 0)

                VStack(spacing: 2) {
                    Text("\(engine.plan.sectionName(engine.currentKey, AppModel.shared)) \(engine.stepLabel)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(engine.timerString)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(engine.secondsLeft < 60 ? .red : .primary)
                }
                .frame(maxWidth: .infinity)

                Button {
                    if engine.pos < engine.items.count - 1 {
                        engine.pos += 1
                    } else if engine.answered < engine.items.count {
                        engine.showExitDialog = true
                    } else {
                        engine.submitAndAdvance()
                    }
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.title2.bold())
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Color(.systemGray5)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal)

            Button {
                engine.showExitDialog = true
            } label: {
                Image(systemName: "xmark")
                    .font(.title2.bold())
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(.red))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 6)
        }
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }

    // ---- Exit dialog (ExamExit) ----
    private var exitDialog: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(engine.plan.sectionName(engine.currentKey, AppModel.shared))
                    .font(.title3.bold())
                Text("\(engine.answered) von \(engine.items.count) beantwortet")
                    .font(.title2.bold())
                Text(AppModel.shared.t(
                    "Quitting the exam will discard all your answers.",
                    "Beim Abbruch der gesamten Prüfung gehen alle Antworten verloren."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                VStack(spacing: 10) {
                    Button(AppModel.shared.t("Continue exam", "Weiterprüfen")) {
                        engine.showExitDialog = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                    Button(engine.step + 1 < engine.plan.sections.count
                        ? AppModel.shared.t("Submit and continue →", "Abgeben und zum nächsten Teil →")
                        : AppModel.shared.t("Submit and view results", "Abgeben und Ergebnis ansehen")) {
                        engine.showExitDialog = false
                        engine.submitAndAdvance()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    Button(AppModel.shared.t("Quit exam", "Gesamte Prüfung abbrechen")) {
                        engine.showExitDialog = false
                        engine.quit()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.ffTheme)
                }
            }
            .padding(24)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 24)
        }
    }

    // ---- Pause screen ----
    private var pauseView: some View {
        VStack(spacing: 20) {
            Spacer()
            VStack(spacing: 8) {
                Text((engine.timedOutSection ? "Zeit abgelaufen · " : "")
                    + engine.plan.sectionName(engine.currentKey, AppModel.shared)
                    + (engine.step + 1 < engine.plan.sections.count ? "" : ""))
                    .font(.title2.bold())
                Text(AppModel.shared.t("Next up", "Als Nächstes folgt") + " "
                    + engine.plan.sectionName(engine.plan.sections[engine.step + 1], AppModel.shared) + " "
                    + AppModel.shared.t("with", "mit") + " 25 "
                    + AppModel.shared.t("questions", "Fragen") + " "
                    + AppModel.shared.t("in", "in") + " "
                    + "\(engine.plan.minutes(engine.plan.sections[engine.step + 1])) "
                    + AppModel.shared.t("minutes", "Minuten") + ".")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                engine.startNextSection()
            } label: {
                Text(AppModel.shared.t("Start next section", "Nächsten Teil starten") + " →")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.green)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 40)
            Spacer()
        }
        .padding()
    }

    // ---- Final results ----
    private var resultsView: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(engine.plan.title(AppModel.shared) + " · "
                    + (engine.failed.isEmpty
                        ? AppModel.shared.t("Passed", "Bestanden")
                        : AppModel.shared.t("Failed", "Nicht bestanden")))
                    .font(.title2.bold())
                    .foregroundStyle(engine.failed.isEmpty ? .green : .red)

                if engine.failed.count == 1, let f = engine.failed.first, f.score >= 17 {
                    Text(AppModel.shared.t(
                        "The chair may allow an oral re-examination.",
                        "Eine mündliche Nachprüfung ist nach Entscheidung des Vorsitzes möglich."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                ForEach(engine.results) { result in
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(result.items.filter { missedItem($0) }) { item in
                                missedQuestion(item)
                            }
                        }
                    } label: {
                        HStack {
                            Text(engine.plan.sectionName(result.id, AppModel.shared))
                                .font(.headline)
                            Spacer()
                            Text("\(result.score)/25")
                                .font(.subheadline.bold())
                                .foregroundStyle(result.score >= 19 ? .green : .red)
                            Text(result.score >= 19
                                ? AppModel.shared.t("Passed", "Bestanden")
                                : AppModel.shared.t("Failed", "Nicht bestanden"))
                                .font(.caption)
                                .foregroundStyle(result.score >= 19 ? .green : .red)
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                HStack(spacing: 12) {
                    if !engine.retries.isEmpty {
                        Button(AppModel.shared.t("Retry mistakes", "Fehler wiederholen")) {
                            engine.retryMissed()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                    }
                    Button(AppModel.shared.t("Finish", "Beenden")) {
                        engine.quit()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
            }
            .padding()
        }
    }

    private func missedItem(_ item: ExamEngine.Item) -> Bool {
        item.pick == nil || item.order[item.pick!] != 0
    }

    private func missedQuestion(_ item: ExamEngine.Item) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.question.number + " · " + item.question.question)
                .font(.subheadline.bold())
            let lines = AppModel.shared.translation(item.question.number)
            if !lines.isEmpty, !lines[0].isEmpty {
                Text(lines[0]).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(item.order.indices, id: \.self) { display in
                let original = item.order[display]
                if display == item.pick || original == 0 {
                    HStack(alignment: .top, spacing: 6) {
                        Text(display == item.pick
                            ? (original == 0
                                ? AppModel.shared.t("Your answer (correct)", "Deine Antwort (richtig)")
                                : AppModel.shared.t("Your answer", "Deine Antwort"))
                            : AppModel.shared.t("Correct", "Richtig"))
                            .font(.caption.bold())
                            .foregroundStyle(display == item.pick && original != 0 ? .red : .green)
                        Text(item.question.answers[original])
                            .font(.caption)
                        if let translated = lines.count > original + 1 ? lines[original + 1] : nil,
                           !translated.isEmpty {
                            Text(translated).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

extension ExamEngine {
    var stepLabel: String { "\(step + 1) / \(parts.count)" }
    var timerString: String {
        String(format: "%d:%02d", secondsLeft / 60, secondsLeft % 60)
    }
}