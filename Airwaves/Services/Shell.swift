import Foundation

enum Shell {
    /// Returns stdout. A non-zero exit status does not throw (ping exits 2 when nothing replies); only a launch failure does.
    /// `onOutput` receives all output so far each time more arrives.
    static func run(_ executable: String, _ arguments: [String], onOutput: (@Sendable (String) -> Void)? = nil) async throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice // an unread pipe could fill and stall the child

        return try await withTaskCancellationHandler {
            try await Task.detached {
                try process.run()
                var data = Data()
                while case let chunk = out.fileHandleForReading.availableData, !chunk.isEmpty {
                    data += chunk
                    onOutput?(String(decoding: data, as: UTF8.self))
                }
                process.waitUntilExit()
                return String(decoding: data, as: UTF8.self)
            }.value
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }
}
