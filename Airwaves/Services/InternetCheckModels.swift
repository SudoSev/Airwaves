import Foundation

enum StepID: CaseIterable, Codable, Sendable {
    case connection, router, internet, dns, web

    var title: String {
        switch self {
        case .connection: "Network connection"
        case .router: "Router"
        case .internet: "Internet"
        case .dns: "DNS"
        case .web: "Web (HTTPS)"
        }
    }

    var explanation: String {
        switch self {
        case .connection: Glossary.connection
        case .router: Glossary.router
        case .internet: Glossary.internet
        case .dns: Glossary.dns
        case .web: Glossary.web
        }
    }
}

enum StepStatus: Codable, Sendable { case pass, warn, fail, skipped }

struct StepResult: Codable, Sendable, Equatable {
    let id: StepID
    let status: StepStatus
    let detail: String
    let durationMs: Int
}

enum VerdictTone: Sendable { case good, caution, bad }

enum InternetVerdict: Sendable, Equatable {
    case online, slow, signInRequired, websitesBlocked, dnsBroken, noInternet, routerUnreachable, notConnected

    /// A pure function of the step results. Only a missing connection skips later steps, because a router
    /// or ICMP that ignores ping says nothing about whether web traffic works.
    init(steps: [StepResult]) {
        func status(_ id: StepID) -> StepStatus { steps.first { $0.id == id }?.status ?? .skipped }
        let router = status(.router), internet = status(.internet), dns = status(.dns), web = status(.web)

        if status(.connection) == .fail { self = .notConnected }
        else if web == .pass { self = internet == .warn ? .slow : .online }
        else if web == .warn { self = .signInRequired }
        else if dns == .fail && internet != .fail { self = .dnsBroken }
        else if internet == .fail { self = router == .fail ? .routerUnreachable : .noInternet }
        else { self = .websitesBlocked }
    }

    var title: String {
        switch self {
        case .online: "Online"
        case .slow: "Online, but slow"
        case .signInRequired: "Sign in required"
        case .websitesBlocked: "Websites are not loading"
        case .dnsBroken: "DNS isn't working"
        case .noInternet: "No internet"
        case .routerUnreachable: "Can't reach the router"
        case .notConnected: "Not connected to a network"
        }
    }

    var explanation: String {
        switch self {
        case .online: "Your router, internet and DNS all respond normally."
        case .slow: "You are online, but replies are slow or some packets are lost. Move closer to your router or restart it."
        case .signInRequired: "A sign-in page is probably blocking access. Open a browser and accept the network's terms."
        case .websitesBlocked: "The internet answers, but secure websites fail to load. A firewall, VPN or proxy may be blocking them."
        case .dnsBroken: "The internet works, but names like apple.com do not resolve. Try another DNS server or restart your router."
        case .noInternet: "Your router answers, but nothing beyond it does. Restart your router or check its cable to the modem."
        case .routerUnreachable: "This Mac cannot reach your router. Check your Wi-Fi or cable, then restart the router."
        case .notConnected: "This Mac has no network connection. Join a Wi-Fi network or plug in an Ethernet cable."
        }
    }

    var tone: VerdictTone {
        switch self {
        case .online: .good
        case .slow, .signInRequired: .caution
        default: .bad
        }
    }
}
