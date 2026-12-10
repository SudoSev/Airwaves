import Testing
@testable import Airwaves

struct PingTests {
    @Test func parsesNormalReply() {
        let output = """
        PING 192.0.2.1 (192.0.2.1): 56 data bytes

        --- 192.0.2.1 ping statistics ---
        3 packets transmitted, 3 packets received, 0.0% packet loss
        round-trip min/avg/max/stddev = 10.1/12.3/15.0/2.0 ms
        """
        let result = Ping.parse(output)
        #expect(result == PingResult(sent: 3, received: 3, averageMs: 12.3))
        #expect(result?.lossPercent == 0)
        #expect(result?.isReachable == true)
    }

    @Test func parsesTotalLoss() {
        let output = """
        --- 198.51.100.1 ping statistics ---
        3 packets transmitted, 0 packets received, 100.0% packet loss
        """
        let result = Ping.parse(output)
        #expect(result == PingResult(sent: 3, received: 0, averageMs: nil))
        #expect(result?.lossPercent == 100)
        #expect(result?.isReachable == false)
    }

    @Test func rejectsGarbage() {
        #expect(Ping.parse("ping: cannot resolve host: Unknown host") == nil)
    }
}
