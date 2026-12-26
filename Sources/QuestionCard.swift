import SwiftUI

/// How a question card behaves:
/// - `.browse`: answers in catalog order, first (correct) highlighted,
///   taps disabled, audio controls shown (Questions tab).
/// - `.practice`: shuffled answers, tap locks the pick and shows
///   feedback (correct green, wrong orange-red, correct answer green).
/// - `.exam`: shuffled answers, tap marks the pick (changeable), no
///   correctness feedback (Prüfung tab).
enum CardMode {
    case browse, practice, exam
}

/// Funkfragen theme colour (#ff3e00), used for the wrong/selected
/// answer highlight and accent buttons.
extension Color {
    static let ffTheme = Color(red: 1.0, green: 0.243, blue: 0.0)
}

struct QuestionCard: View {
    let question: Question
    /// Display order → original answer index. Nil = catalog order.
    let orders: [Int]?
    let selected: Int?
    let mode: CardMode
    /// Non-nil (browse mode): numbers for continuous playback.
    let audioNumbers: [String]?
    let onPick: (Int) -> Void

    private var displayOrder: [Int] { orders ?? question.answers.indices.map { $0 } }
    private var correctDisplay: Int? {
        if let orders { return orders.firstIndex(of: 0) }
        return mode == .browse ? 0 : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question.question)
                .font(.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            let lines = AppModel.shared.translation(question.number)
            if !lines.isEmpty, !lines[0].isEmpty {
                Text(lines[0])
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .environment(\.layoutDirection, AppModel.shared.lang.isRTL ? .rightToLeft : .leftToRight)
            }
            if let audioNumbers {
                AudioRow(number: question.number, numbers: audioNumbers)
            }
            ForEach(displayOrder.indices, id: \.self) { display in
                answerButton(display)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func answerButton(_ display: Int) -> some View {
        let original = displayOrder[display]
        let locked = mode == .practice && selected != nil
        return Button {
            onPick(display)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Text(["A", "B", "C", "D"][display])
                    .font(.caption.bold())
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(Color(.systemGray5)))
                Text(question.answers[original])
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(background(display))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(locked || mode == .browse)
        .opacity(mode == .browse && display != correctDisplay ? 0.9 : 1)
    }

    private func background(_ display: Int) -> Color {
        let original = displayOrder[display]
        switch mode {
        case .browse:
            return display == 0 ? Color.green : Color(.systemGray6)
        case .practice:
            if let sel = selected {
                if display == sel { return original == 0 ? .green : .ffTheme }
                if original == 0 { return .green }
                return .clear
            }
            return .clear
        case .exam:
            return selected == display ? .ffTheme : .clear
        }
    }
}

/// Play / continuous / EN–DE voice controls (Questions tab only).
struct AudioRow: View {
    let number: String
    let numbers: [String]
    @Environment(\.horizontalSizeClass) private var hSize

    private var audio: StudyAudio { StudyAudio.shared }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                if audio.playingNumber == number {
                    audio.stop()
                } else {
                    audio.toggle(number: number, voice: AppModel.shared.lang.voice)
                }
            } label: {
                Image(systemName: audio.playingNumber == number ? "stop.circle.fill" : "play.circle")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            Button {
                // "Listen continuously from here": play this topic from
                // this question onward.
                let from = numbers.firstIndex(of: number) ?? 0
                audio.playContinuously(numbers: Array(numbers[from...]), voice: AppModel.shared.lang.voice)
            } label: {
                Image(systemName: "play.fill")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            Button {
                audio.setVoice(audio.voice == "de" ? "en" : "de")
            } label: {
                Text(audio.voice.uppercased())
                    .font(.caption.bold())
                    .frame(width: 34, height: 24)
                    .background(Capsule().fill(Color(.systemGray5)))
            }
            .buttonStyle(.plain)
            Spacer()
        }
    }
}