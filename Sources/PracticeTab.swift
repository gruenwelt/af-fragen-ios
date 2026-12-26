import SwiftUI

/// Practice engine: 25/100/200 randomly selected questions from the
/// chosen class tab; answers shuffle per question; tapping locks the
/// pick and shows feedback; 25-question sessions are timed (45 min,
/// 60 min for E→A / class "3"); results show a score message with
/// Review/Finish. Mirrors routes/+page.svelte + sessionLogic.ts.
@Observable
@MainActor
final class PracticeEngine {
    var limit = 25
    var questions: [Question] = []
    /// Per question: display order → original answer index.
    var orders: [[Int]] = []
    /// Per question: tapped display index (nil = untouched).
    var picks: [Int?] = []
    var index = 0
    var secondsLeft = 0
    var timedOut = false
    var showResults = false
    var started = false

    private var timer: Timer?

    func start(classTag: String) {
        timer?.invalidate()
        timer = nil
        questions = CatalogLoader.sample(
            topics: CatalogLoader.load(lang: AppModel.shared.lang),
            classTag: classTag, limit: limit)
        orders = questions.map { _ in [0, 1, 2, 3].shuffled() }
        picks = Array(repeating: nil, count: questions.count)
        index = 0
        timedOut = false
        showResults = false
        started = true
        // Timer: 25-question sessions only; class "3" (E→A) gets 60 min.
        secondsLeft = limit == 25 ? (classTag == "3" ? 60 * 60 : 45 * 60) : 0
        if limit == 25 {
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
                guard let self, self.started, !self.timedOut else { return }
                self.secondsLeft -= 1
                if self.secondsLeft <= 0 {
                    t.invalidate()
                    self.timedOut = true
                    self.showResults = true
                }
            }
            RunLoop.main.add(timer!, forMode: .common)
        }
    }

    func reset() {
        timer?.invalidate()
        timer = nil
        started = false
        showResults = false
        timedOut = false
        questions = []
        orders = []
        picks = []
        index = 0
        secondsLeft = 0
    }

    func pick(_ display: Int) {
        guard started, !timedOut, picks[index] == nil else { return }
        picks[index] = display
        // Auto-show results 400 ms after the last answer (web app).
        if picks.allSatisfy({ $0 != nil }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self, self.started, !self.timedOut else { return }
                self.showResults = true
            }
        }
    }

    var current: Question? { questions.indices.contains(index) ? questions[index] : nil }
    var currentOrder: [Int] { orders.indices.contains(index) ? orders[index] : [0, 1, 2, 3] }

    var winCount: Int {
        picks.enumerated().filter { $0.element != nil && orders[$0.offset][$0.element!] == 0 }.count
    }
    var answeredCount: Int { picks.filter { $0 != nil }.count }
    var passPercentage: Int {
        questions.isEmpty ? 0 : Int((Double(winCount) / Double(questions.count) * 100).rounded())
    }
    var passed: Bool { winCount >= 19 && passPercentage >= 76 }

    func timerString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

struct PracticeTab: View {
    @Environment(\.dismiss) private var dismiss
    @State private var engine = PracticeEngine()
    @State private var showExitConfirm = false

    private var classTabs: [(tag: String, de: String)] {
        [("V", "V"), ("B", "B"), ("1", "N"), ("2", "N→E"), ("3", "E→A")]
    }

    var body: some View {
        VStack(spacing: 0) {
            if !engine.started {
                startControls
            } else {
                sessionView
            }
        }
    }

    // ---- Start controls: class tabs + 25 / 100 / 200 + Los geht's! ----
    private var startControls: some View {
        ScrollView {
            VStack(spacing: 24) {
                Picker("", selection: Binding(
                    get: { AppModel.shared.classTag },
                    set: { AppModel.shared.classTag = $0 }
                )) {
                    ForEach(classTabs, id: \.tag) { t in
                        Text(AppModel.shared.lang == .de ? t.de : t.de).tag(t.tag)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.horizontal)

                HStack(spacing: 12) {
                    ForEach([25, 100, 200], id: \.self) { n in
                        Button {
                            engine.limit = n
                        } label: {
                            Text("\(n)")
                                .font(.title3.bold())
                                .frame(width: 64, height: 40)
                                .background(engine.limit == n ? Color.green : Color(.systemGray5))
                                .foregroundStyle(engine.limit == n ? .white : .primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    engine.start(classTag: AppModel.shared.classTag)
                } label: {
                    Text("Los geht's!")
                        .font(.title2.bold())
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

    // ---- Session: one question + footer + arrows ----
    private var sessionView: some View {
        VStack(spacing: 0) {
            if let question = engine.current {
                ScrollView {
                    QuestionCard(
                        question: question,
                        orders: engine.currentOrder,
                        selected: engine.picks[engine.index],
                        mode: .practice,
                        audioNumbers: nil,
                        onPick: { engine.pick($0) }
                    )
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .id(question.number)
                    Spacer(minLength: 90)
                }
                footer
            } else {
                ProgressView().task { engine.start(classTag: AppModel.shared.classTag) }
            }
        }
        .overlay(alignment: .bottom) {
            if engine.showResults {
                resultsOverlay
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                Button {
                    if engine.index > 0 { engine.index -= 1 }
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.title2.bold())
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Color(.systemGray5)))
                }
                .buttonStyle(.plain)
                .disabled(engine.index == 0)

                VStack(spacing: 2) {
                    Text("\(engine.index + 1) / \(engine.questions.count)")
                        .font(.subheadline)
                    if engine.limit == 25 {
                        Text(engine.timerString(engine.secondsLeft))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(engine.secondsLeft < 60 ? .red : .primary)
                    }
                    Text("\(engine.winCount)")
                        .font(.headline)
                        .foregroundStyle(.green)
                }
                .frame(maxWidth: .infinity)

                Button {
                    if engine.index < engine.questions.count - 1 { engine.index += 1 }
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.title2.bold())
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Color(.systemGray5)))
                }
                .buttonStyle(.plain)
                .disabled(engine.index >= engine.questions.count - 1)
            }
            .padding(.horizontal)

            Button {
                engine.showResults = true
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

    // ---- Results overlay: message + score + Review / Finish ----
    private var resultsOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture { engine.showResults = false }
            VStack(spacing: 18) {
                if engine.timedOut {
                    Text("Die Prüfungszeit ist abgelaufen.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Text(resultMessage)
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                Text("\(engine.winCount) richtige Antworten (\(engine.passPercentage)%)")
                    .font(.title.bold())
                    .foregroundStyle(engine.passed ? .green : .ffTheme)
                HStack(spacing: 12) {
                    Button {
                        engine.showResults = false // Review: back to the session
                    } label: {
                        Text("Rückblick")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.blue)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        engine.reset()
                    } label: {
                        Text("Beenden")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.green)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 24)
        }
    }

    private var resultMessage: String {
        let m = AppModel.shared
        if engine.timedOut { return m.t("Time is up.", "Die Prüfungszeit ist abgelaufen.") }
        if engine.passed { return m.t("Well done! You passed!", "Super gemacht! Du hast bestanden!") }
        if engine.passPercentage >= 60 {
            return m.t("Almost there! Keep practising.", "Noch nicht ganz – aber du bist fast am Ziel!")
        }
        if engine.passPercentage < 25 {
            return m.t("A little more practice will help.", "Vielleicht hilft noch etwas Lernen?")
        }
        return m.t("You didn't pass this time.", "Leider nicht bestanden!")
    }
}