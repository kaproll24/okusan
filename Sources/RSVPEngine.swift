import Foundation

final class RSVPEngine {
    private(set) var words: [String] = []
    private(set) var index = 0
    private(set) var isPlaying = false
    var wpm = 300

    var onWord: ((String, Int) -> Void)?
    var onFinish: (() -> Void)?

    private var timer: Timer?

    init(text: String) {
        words = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
    }

    func seek(to i: Int) {
        guard !words.isEmpty else { return }
        index = max(0, min(i, words.count - 1))
        emit()
        if isPlaying { schedule() }
    }

    func play() {
        guard !words.isEmpty else { return }
        if index >= words.count - 1 { index = 0 }
        isPlaying = true
        emit()
        schedule()
    }

    func pause() {
        isPlaying = false
        timer?.invalidate()
        timer = nil
    }

    func toggle() { isPlaying ? pause() : play() }

    private func emit() {
        guard index < words.count else { return }
        onWord?(words[index], index)
    }

    private func schedule() {
        timer?.invalidate()
        let t = Timer(timeInterval: delay(for: words[index]), repeats: false) { [weak self] _ in
            self?.advance()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func advance() {
        if index + 1 < words.count {
            index += 1
            emit()
            schedule()
        } else {
            pause()
            onFinish?()
        }
    }

    private func delay(for word: String) -> TimeInterval {
        let base = 60.0 / Double(max(wpm, 50))
        let trimmed = word.trimmingCharacters(in: CharacterSet(charactersIn: "\"'”’“‘)]}»"))
        var m = 1.0
        if let last = trimmed.last {
            if ".!?…".contains(last) { m = 2.2 }
            else if ",;:".contains(last) { m = 1.6 }
        }
        let len = trimmed.count
        if len > 12 { m += 0.5 } else if len > 8 { m += 0.25 }
        return base * m
    }
}
