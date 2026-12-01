import AppKit
import SwiftUI

@MainActor
final class PanelStore: ObservableObject {
    @Published private(set) var state: PanelState?
    @Published private(set) var disconnected = false
    @Published var selectedTopic: Data?
    @Published var selectedTask: UInt64?
    @Published var topicSearch = ""
    @Published var taskSearch = ""
    @Published var actionError: String?
    @Published var autolaunch: Bool?
    @Published var autolaunchError: String?
    @Published var autolaunchPending = false
    var onState: (() -> Void)?
    private var connection: PanelConnection?
    private var nextID: UInt64 = 0
    private var firstState = true
    private var replies: [UInt64: (Result<Any, Error>) -> Void] = [:]
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    var preferences: PanelPreferences {
        state?.preferences ?? PanelPreferences(theme: "system", language: "en")
    }
    var topics: [QueueTopic] {
        (state?.snapshot?.topics ?? []).filter { topicSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(topicSearch) }
    }
    var tasks: [QueueTask] {
        (state?.snapshot?.tasks ?? []).filter {
            ["queued", "running"].contains($0.state)
                && (selectedTopic == nil || $0.topics.contains { Data($0.utf8) == selectedTopic! })
                && (taskSearch.isEmpty || $0.name.localizedCaseInsensitiveContains(taskSearch))
        }
    }
    var topic: QueueTopic? { state?.snapshot?.topics.first { $0.id == selectedTopic } }
    var status: String {
        if disconnected { return state?.snapshot == nil ? "error" : "stale" }
        if firstState { return state?.snapshot == nil ? "loading" : "stale" }
        return state?.status ?? "loading"
    }

    #if INTEGRATION_TEST_HOOKS
    var helperPID: Int32? { connection?.helperPID }
    #endif

    func text(_ key: String) -> String { Localization.text(key, language: preferences.language) }

    func displayName(_ name: String) -> String { name.isEmpty ? "``" : name }

    func connect() {
        connection?.close()
        failReplies()
        disconnected = false
        firstState = true
        let current = PanelConnection()
        connection = current
        current.onMessage = { [weak self, weak current] data in
            guard let self, self.connection === current, !self.disconnected else { return }
            self.receive(data)
        }
        current.onExit = { [weak self, weak current] in
            guard let self, self.connection === current else { return }
            self.disconnected = true
            self.autolaunchPending = false
            self.failReplies()
            self.onState?()
        }
        do { try current.start() } catch {
            disconnected = true
            actionError = error.localizedDescription
        }
    }

    func stop() {
        connection?.close()
        connection = nil
        failReplies()
    }

    private func failReplies() {
        let pending = Array(replies.values)
        replies.removeAll()
        for reply in pending { reply(.failure(CocoaError(.fileReadUnknown))) }
    }

    func request(_ action: String, values: [String: Any] = [:], reply: ((Result<Any, Error>) -> Void)? = nil) {
        guard !disconnected, connection != nil else {
            reply?(.failure(CocoaError(.fileReadUnknown)))
            return
        }
        nextID += 1
        if let reply { replies[nextID] = reply }
        connection?.send(id: nextID, request: values.merging(["action": action]) { _, new in new })
    }

    func refresh() {
        if disconnected { connect() } else { request("refresh") }
    }

    func setVisible(_ visible: Bool) { request("set_visible", values: ["visible": visible]) }

    func save(_ preferences: PanelPreferences, completion: @escaping (Bool) -> Void) {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        guard let data = try? encoder.encode(preferences),
              let value = try? JSONSerialization.jsonObject(with: data) else { completion(false); return }
        request("save_preferences", values: ["preferences": value]) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let value):
                self.accept(value)
                self.actionError = nil
                completion(true)
            case .failure(let error):
                self.actionError = error.localizedDescription
                completion(false)
            }
        }
    }

    func readAutolaunch() {
        guard !autolaunchPending else { return }
        autolaunchPending = true
        request("get_autolaunch", reply: autolaunchReply)
    }

    func setAutolaunch(_ enabled: Bool) {
        autolaunchPending = true
        request("set_autolaunch", values: ["enabled": enabled], reply: autolaunchReply)
    }

    private func autolaunchReply(_ result: Result<Any, Error>) {
        autolaunchPending = false
        switch result {
        case .success(let value): autolaunch = value as? Bool; autolaunchError = nil
        case .failure(let error): autolaunchError = error.localizedDescription
        }
    }

    private func receive(_ data: Data) {
        guard let message = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        if message["event"] as? String == "state", let value = message["value"] {
            accept(value)
        } else if let number = message["id"] as? NSNumber, let reply = replies.removeValue(forKey: number.uint64Value) {
            if let error = message["error"] as? String {
                reply(.failure(NSError(domain: "anyq", code: 1, userInfo: [NSLocalizedDescriptionKey: error])))
            } else { reply(.success(message["value"] ?? NSNull())) }
        }
    }

    private func accept(_ value: Any) {
        guard let data = try? JSONSerialization.data(withJSONObject: value),
              let incoming = try? decoder.decode(PanelState.self, from: data) else { return }
        guard firstState || state == nil || incoming.generation > state!.generation
                || (incoming.generation == state!.generation && incoming.revision >= state!.revision) else { return }
        if firstState || state?.generation != incoming.generation {
            selectedTopic = nil
            selectedTask = nil
        }
        firstState = false
        state = incoming
        disconnected = false
        if let selectedTopic, !(incoming.snapshot?.topics.contains { $0.id == selectedTopic } ?? false) {
            self.selectedTopic = nil
        }
        if let selectedTask, !tasks.contains(where: { $0.id == selectedTask }) { self.selectedTask = nil }
        onState?()
    }
}
