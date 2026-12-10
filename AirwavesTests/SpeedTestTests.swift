import Foundation
import Testing
@testable import Airwaves

struct SpeedTestTests {
    // Hand-written fixture with fake values; keys mirror real `networkQuality -c` output.
    private let fixture = """
    {"base_rtt": 12.5, "dl_throughput": 245300000, "ul_throughput": 18700000,
     "responsiveness": 1234.5, "interface_name": "en0", "test_endpoint": "example.invalid",
     "dl_flows": 12, "il_h2_req_resp": [10.0, 11.0], "other": {}}
    """

    @Test func decodesFixture() throws {
        let output = try #require(SpeedTest.parse(fixture))
        #expect(output.dlThroughput == 245_300_000)
        #expect(output.ulThroughput == 18_700_000)
        #expect(output.responsiveness == 1234.5)
        #expect(output.baseRtt == 12.5)
        #expect(output.interfaceName == "en0")
    }

    @Test func averageIgnoresNilValues() {
        #expect(SpeedTestView.average([10, nil, 20]) == 15)
        #expect(SpeedTestView.average([nil, nil]) == nil)
    }

    @Test func decodesWithMissingKeys() throws {
        let output = try #require(SpeedTest.parse(#"{"dl_throughput": 1000000}"#))
        #expect(output.dlThroughput == 1_000_000)
        #expect(output.ulThroughput == nil)
        #expect(output.interfaceName == nil)
    }

    @Test func rejectsEmptyAndMeasurementlessOutput() {
        #expect(SpeedTest.parse("") == nil)
        #expect(SpeedTest.parse("{}") == nil)
        #expect(SpeedTest.parse("not json") == nil)
    }

    @Test func formatsMbps() {
        #expect(SpeedTest.formatMbps(245_300_000) == "245.3")
        #expect(SpeedTest.formatMbps(18_749_999) == "18.7")
        #expect(SpeedTest.formatMbps(nil) == "—")
    }

    @Test func historyKeepsNewest20() {
        let results = (0..<25).map {
            SpeedTestResult(date: Date(timeIntervalSince1970: Double($0)), output: NetworkQualityOutput())
        }
        let trimmed = SpeedTestHistory.trimmed(results)
        #expect(trimmed.count == 20)
        #expect(trimmed.first?.date == Date(timeIntervalSince1970: 24))
        #expect(trimmed.last?.date == Date(timeIntervalSince1970: 5))
    }
}

struct SpeedTestLiveTests {
    @Test func parsesNewestCompleteLine() throws {
        let output = "Downlink: 100.5 Mbps, 900 RPM - Uplink: 10.0 Mbps, 800 RPM\rDownlink: 399.691 Mbps, 978 RPM - Uplink: 22.051 Mbps, 1475 RPM\rDownlink: 4"
        let live = try #require(SpeedTest.latestLive(in: output))
        #expect(live.download == 399.691) // the trailing "Downlink: 4" is unfinished and ignored
        #expect(live.upload == 22.051)
        #expect(SpeedTest.latestLive(in: "Starting...\r") == nil)
    }
}
