import Foundation

/// Owns only the private helper transport. Queue operations remain in Rust.
final class PanelConnection {
    private let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    private let writes = DispatchQueue(label: "anyq.panel.input")
    var onMessage: ((Data) -> Void)?
    var onExit: (() -> Void)?

    #if INTEGRATION_TEST_HOOKS
    var helperPID: Int32? { process.isRunning ? process.processIdentifier : nil }
    #endif

    func start() throws {
        guard let executable = Bundle.main.url(forAuxiliaryExecutable: "anyq-panel-service") else {
            throw CocoaError(.fileNoSuchFile)
        }
        process.executableURL = executable
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.standardError
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.onExit?() }
        }
        try process.run()
        // Close parent copies of the child's pipe ends so EOF is observable.
        try input.fileHandleForReading.close()
        try output.fileHandleForWriting.close()
        DispatchQueue(label: "anyq.panel.output").async { [weak self] in
            guard let self else { return }
            var buffer = Data()
            while true {
                let bytes = self.output.fileHandleForReading.availableData
                if bytes.isEmpty { break }
                buffer.append(bytes)
                guard buffer.count <= 134_217_728 else {
                    self.process.terminate()
                    break
                }
                while let end = buffer.firstIndex(of: 10) {
                    let line = Data(buffer[..<end])
                    buffer.removeSubrange(...end)
                    DispatchQueue.main.async { [weak self] in self?.onMessage?(line) }
                }
            }
            try? self.output.fileHandleForReading.close()
        }
    }

    func send(id: UInt64, request: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: ["id": id, "request": request]) else { return }
        writes.async { [weak self] in
            guard let self else { return }
            do {
                try self.input.fileHandleForWriting.write(contentsOf: data + Data([10]))
            } catch {
                DispatchQueue.main.async { [weak self] in self?.onExit?() }
            }
        }
    }

    func close() {
        onMessage = nil
        onExit = nil
        writes.async { [input] in try? input.fileHandleForWriting.close() }
    }
}
