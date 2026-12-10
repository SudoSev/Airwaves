import Testing
@testable import Airwaves

struct DefaultRouteTests {
    @Test func parsesGatewayAndInterface() {
        let output = """
           route to: default
        destination: default
               mask: default
            gateway: 192.0.2.1
          interface: en0
              flags: <UP,GATEWAY,DONE,STATIC,PRCLONING,GLOBAL>
        """
        #expect(DefaultRoute.parse(output) == DefaultRoute(gateway: "192.0.2.1", interface: "en0"))
    }

    @Test func noRouteIsNil() {
        #expect(DefaultRoute.parse("route: writing to routing socket: not in table") == nil)
    }
}
