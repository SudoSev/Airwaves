import SwiftUI

/// Plain-language explanations for the technical terms shown across the app.
enum Glossary {
    static let signal = "How strongly your device hears the router, in dBm. Closer to 0 is stronger: -50 is excellent, -70 is okay, -80 is poor."
    static let noise = "Background radio interference, in dBm. Lower (more negative) is better."
    static let snr = "Signal-to-noise ratio: how far the signal rises above the noise. Higher is better; 25 dB or more is good."
    static let channel = "The slice of the radio band the network uses. Networks on the same or overlapping channels compete for airtime."
    static let width = "How wide the channel is, in MHz. Wider channels can be faster but overlap more neighbors."
    static let standard = "The Wi-Fi generation the router supports, such as Wi-Fi 6 or Wi-Fi 7. Newer is generally faster."
    static let security = "How the network is protected. WPA3 is strongest, WPA2 is fine, Open and WEP are not safe."
    static let band = "The radio frequency range: 2.4 GHz reaches farther, 5 and 6 GHz are faster over shorter distances."
    static let routerIP = "Your router's address on your home network. Type it into a web browser to open your router's settings."
    static let macIP = "This Mac's address on your home network. Other devices use it to reach this Mac."
    static let subnet = "The range of addresses your home network hands out. LAN Scan checks every address in this range."
    static let privateAddress = "This device uses a private Wi-Fi address that changes over time, a privacy feature of newer phones and computers. That is why its maker cannot be shown."
    static let connection = "Whether this Mac is connected to a network at all, by Wi-Fi or by cable."
    static let router = "Your router is the box that creates your home network. This checks that this Mac can reach it."
    static let internet = "Checks that your connection reaches the wider internet by contacting two well-known public servers."
    static let dns = "DNS turns website names like apple.com into addresses computers can find. If it fails, websites will not load even when the internet works."
    static let web = "Opens a secure web page to confirm websites actually load. A failure here can mean a sign-in page, firewall or VPN is in the way."
    static let download = "How fast data reaches this Mac, in megabits per second (Mbps). It matters for streaming and downloads. 25 Mbps is enough for 4K video."
    static let upload = "How fast data leaves this Mac, in Mbps. It matters for video calls and sending files."
    static let responsiveness = "How quickly your connection reacts while it is busy, in round trips per minute (RPM). Higher is better. A low number means calls and games may lag while something else downloads."
    static let idleLatency = "How long a message takes to reach a server and come back when the connection is quiet, in milliseconds. Lower is better. Under 50 ms is good."
}

/// A small info icon that opens a popover explaining a term.
struct InfoButton: View {
    let term: String
    let text: String
    @State private var isShowing = false

    var body: some View {
        Button { isShowing.toggle() } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryInk)
                .frame(width: 20, height: 16) // keeps label rows their natural height; the tap area grows below
                .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("About \(term)")
        .help("What is \(term)?")
        .popover(isPresented: $isShowing, arrowEdge: .bottom) {
            Text(text)
                .font(.system(size: 14))
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 280, alignment: .leading)
                .padding(14)
        }
    }
}
