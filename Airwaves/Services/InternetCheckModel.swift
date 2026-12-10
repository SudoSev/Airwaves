import Foundation
import Observation

@MainActor @Observable
final class InternetCheckModel {
    private(set) var results: [StepID: StepResult] = [:]
    private(set) var isRunning = false
    private(set) var checkedAt: Date?
    private(set) var history: [Record] = []

    struct Record: Codable, Identifiable {
        let date: Date
        let results: [StepResult]
        var id: Date { date }
        var verdict: InternetVerdict { InternetVerdict(steps: results) }
    }
    private static let file = "internet-checks.json"
    private static let limit = 20

    init() {
        history = ResultStore.load(Self.file)
        guard let latest = history.first else { return }
        results = Dictionary(uniqueKeysWithValues: latest.results.map { ($0.id, $0) })
        checkedAt = latest.date
    }

    var verdict: InternetVerdict? {
        isRunning || checkedAt == nil ? nil : InternetVerdict(steps: StepID.allCases.compactMap { results[$0] })
    }

    func run() async {
        guard !isRunning else { return }
        isRunning = true
        results = [:]
        let final = await InternetCheckRunner.run { self.results[$0.id] = $0 }
        results = Dictionary(uniqueKeysWithValues: final.map { ($0.id, $0) })
        checkedAt = .now
        isRunning = false
        history = Array(([Record(date: checkedAt ?? .now, results: final)] + history).prefix(Self.limit))
        ResultStore.save(history, to: Self.file)
    }

    func clearHistory() {
        history = []
        ResultStore.save(history, to: Self.file)
    }
}
