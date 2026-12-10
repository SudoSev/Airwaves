import Foundation
import Testing
@testable import Airwaves

@Suite(.serialized) // tests share the static ResultStore.directory
struct ResultStoreTests {
    private struct Item: Codable, Equatable {
        let date: Date
        let name: String
    }

    private func useTempDirectory() {
        ResultStore.directory = FileManager.default.temporaryDirectory.appendingPathComponent("airwaves-test-\(UUID().uuidString)")
    }

    @Test func roundTripsInOrder() {
        useTempDirectory()
        let items = [Item(date: Date(timeIntervalSince1970: 2_000), name: "new"), Item(date: Date(timeIntervalSince1970: 1_000), name: "old")]
        ResultStore.save(items, to: "items.json")
        #expect(ResultStore.load("items.json") as [Item] == items)
    }

    @Test func missingFileLoadsEmpty() {
        useTempDirectory()
        #expect((ResultStore.load("nope.json") as [Item]).isEmpty)
    }

    @Test @MainActor func wifiKeepsOnlyLast15Minutes() {
        let now = Date(timeIntervalSince1970: 10_000)
        let records = [0.0, 600, 900, 901].map { WiFiScannerService.Record(date: now - $0, networks: []) }
        #expect(WiFiScannerService.recent(records, now: now).count == 3)
    }
}
