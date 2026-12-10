import Foundation

enum Shell {
    /// Returns stdout. A non-zero exit status does not throw (ping exits 2 when nothing replies); only a launch failure does.
    static func run(_ executable: String, _ arguments: [String]) async throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice // an unread pipe could fill and stall the child

        return try await withTaskCancellationHandler {
            try await Task.detached {
                try process.run()
                let data = out.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                return String(decoding: data, as: UTF8.self)
            }.value
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }
}
