import AppKit
import SwiftUI

enum ProviderReport {
    static func text(date: Date, verdict: InternetVerdict, steps: [StepResult], speedTests: [SpeedTestResult]) -> String {
        var lines = ["Airwaves report", date.formatted(date: .abbreviated, time: .shortened), "", "Internet Check", verdict.title]
        for step in StepID.allCases.compactMap({ id in steps.first { $0.id == id } }) {
            lines.append("- \(step.id.title): \(step.detail)")
        }
        lines += ["", "Recent speed tests"]
        if speedTests.isEmpty { lines.append("No speed tests yet") }
        for test in speedTests.prefix(5) {
            let o = test.output
            lines.append("- \(test.date.formatted(date: .abbreviated, time: .shortened)): "
                + "\(SpeedTest.formatMbps(o.dlThroughput)) Mbps down, \(SpeedTest.formatMbps(o.ulThroughput)) Mbps up, "
                + "\(SpeedTest.formatNumber(o.responsiveness)) RPM, \(SpeedTest.formatNumber(o.baseRtt)) ms idle latency")
        }
        return lines.joined(separator: "\n")
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Single page: the report is short, so it is not paginated.
    @MainActor static func savePDF(_ text: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "Airwaves Report.pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let page = Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.black)
            .frame(width: 612 - 72, alignment: .leading)
            .padding(36)
            .background(.white)
        let renderer = ImageRenderer(content: page)
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
    }
}
