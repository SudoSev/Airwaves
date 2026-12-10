import Foundation

/// The IPv4 default route: which router and interface traffic leaves through.
struct DefaultRoute: Sendable, Equatable {
    let gateway: String?
    let interface: String?

    /// Parses `route -n get default` output ("gateway: x" and "interface: y" lines).
    static func parse(_ output: String) -> DefaultRoute? {
        var fields: [String: String] = [:]
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2 { fields[parts[0]] = parts[1] }
        }
        guard fields["gateway"] != nil || fields["interface"] != nil else { return nil }
        return DefaultRoute(gateway: fields["gateway"], interface: fields["interface"])
    }

    /// nil when there is no default route (offline) or `route` fails.
    static func current() async -> DefaultRoute? {
        guard let output = try? await Shell.run("/sbin/route", ["-n", "get", "default"]) else { return nil }
        return parse(output)
    }
}
