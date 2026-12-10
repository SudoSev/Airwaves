import Foundation
import Observation

@MainActor @Observable
final class SpeedTestModel {
    enum State {
        case idle
        case running(since: Date)
        case result(SpeedTestResult)
        case failed
    }

    private(set) var state: State
    private(set) var history: [SpeedTestResult]
    /// Mbps, updated while a test runs.
    private(set) var liveDownload = 0.0
    private(set) var liveUpload = 0.0
    private var task: Task<Void, Never>?

    init() {
        let history = SpeedTestHistory.load()
        self.history = history
        state = history.first.map(State.result) ?? .idle
    }

    func start() {
        state = .running(since: .now)
        liveDownload = 0
        liveUpload = 0
        task = Task {
            let output = await SpeedTest.run { [self] download, upload in
                liveDownload = download
                liveUpload = upload
            }
            guard !Task.isCancelled else { return } // Stop already reset the state
            guard let output else { state = .failed; return }
            let result = SpeedTestResult(date: .now, output: output)
            history = SpeedTestHistory.trimmed([result] + history)
            SpeedTestHistory.save(history)
            state = .result(result)
        }
    }

    func stop() {
        task?.cancel()
        state = .idle
        liveDownload = 0
        liveUpload = 0
    }

    func clearHistory() {
        history = []
        SpeedTestHistory.save([])
    }
}
