import AVFoundation

/// Question audio, matching funkfragen.de's QuestionAudio/Audiobook:
/// single play/pause per question, "listen continuously from here"
/// (plays a whole topic in order), and an EN/DE voice toggle. Only
/// English has its own recordings; every other UI language uses German
/// audio unless the voice is switched to EN.
@Observable
@MainActor
final class StudyAudio {
    static let shared = StudyAudio()

    /// Number of the question whose audio is playing.
    private(set) var playingNumber: String?
    /// The numbers being played continuously, in order.
    private(set) var queue: [String] = []
    private(set) var voice: String = "de"

    private var player: AVAudioPlayer?
    private var queuePlayer: AVQueuePlayer?
    private var continuous = false

    private func url(for number: String) -> URL? {
        URL(string: "https://audio.funkfragen.de/study/\(voice)/\(number)-\(voice).mp3")
    }

    /// Tap-to-play/pause for one question (stops any continuous run).
    func toggle(number: String, voice: String) {
        self.voice = voice
        stop()
        guard let url = url(for: number) else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()
            self.player = player
            playingNumber = number
        } catch {
            playingNumber = nil
        }
    }

    /// "Listen continuously from here": plays every number in order.
    func playContinuously(numbers: [String], voice: String) {
        guard let first = numbers.first, url(for: first) != nil else { return }
        self.voice = voice
        stop()
        let queue = AVQueuePlayer()
        for number in numbers {
            if let url = url(for: number) {
                queue.insert(AVPlayerItem(url: url), after: nil)
            }
        }
        queue.play()
        queuePlayer = queue
        self.queue = numbers
        playingNumber = numbers[0]
        continuous = true
    }

    /// Voice toggle while playing: restarts playback in the new voice
    /// (the web app resumes after switching EN/DE).
    func setVoice(_ voice: String) {
        guard voice != self.voice else { return }
        self.voice = voice
        if continuous {
            playContinuously(numbers: queue, voice: voice)
        } else if let number = playingNumber, let url = url(for: number) {
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
                player.play()
                self.player = player
            } catch { /* keep current state */ }
        }
    }

    func stop() {
        player?.stop()
        player = nil
        queuePlayer?.removeAllItems()
        queuePlayer = nil
        playingNumber = nil
        queue = []
        continuous = false
    }

    var isPlaying: Bool { playingNumber != nil }
}