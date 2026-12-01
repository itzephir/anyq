#if INTEGRATION_TEST_HOOKS
import AppKit
import Foundation

/// Disposable native acceptance only; not compiled into the production application.
@MainActor
final class NativeTestDriver {
    private weak var application: ApplicationDelegate?
    private let directory: URL
    private var timer: Timer?
    private var busy = false
    private let backdrop: NSWindow

    init?(application: ApplicationDelegate) {
        guard let path = ProcessInfo.processInfo.environment["ANYQ_MACOS_TEST_CONTROL"] else { return nil }
        self.application = application
        directory = URL(fileURLWithPath: path, isDirectory: true)
        // Own the pixels behind translucent native chrome without changing system settings.
        backdrop = NSWindow(contentRect: NSScreen.screens[0].frame, styleMask: .borderless, backing: .buffered, defer: false)
        let rgb = UInt32(ProcessInfo.processInfo.environment["ANYQ_MACOS_TEST_BACKDROP"] ?? "e6e9ed", radix: 16)!
        backdrop.backgroundColor = NSColor(srgbRed: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255, alpha: 1)
        backdrop.isOpaque = true
        backdrop.ignoresMouseEvents = true
        backdrop.level = NSWindow.Level(rawValue: -1)
        backdrop.orderBack(nil)
        timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in Task { @MainActor in self?.poll() } }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func poll() {
        let input = directory.appendingPathComponent("request.json")
        guard !busy, let data = try? Data(contentsOf: input),
              let request = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = request["id"], let action = request["action"] as? String, let application else { return }
        try? FileManager.default.removeItem(at: input)
        busy = true
        let store = application.store
        switch action {
        case "presentation": break
        case "clear_focus": NSApp.keyWindow?.makeFirstResponder(nil)
        case "toggle_compact": application.togglePopover()
        case "show_main": application.showMain()
        case "close_main": application.mainWindow.close()
        case "show_settings": application.showSettings()
        case "close_settings": application.settingsWindow?.close()
        case "configure":
            application.popover.performClose(nil)
            application.settingsWindow?.close()
            application.showMain()
            if let width = request["width"] as? Double, let height = request["height"] as? Double {
                application.mainWindow.setContentSize(NSSize(width: width, height: height))
                application.mainWindow.setFrameTopLeftPoint(NSPoint(x: 80, y: NSScreen.screens[0].visibleFrame.maxY - 40))
            }
            store.topicSearch = request["topic_search"] as? String ?? ""
            store.taskSearch = request["task_search"] as? String ?? ""
            store.selectedTopic = (request["topic"] as? String).map { Data($0.utf8) }
            store.selectedTask = (request["task"] as? NSNumber)?.uint64Value
            application.mainWindow.makeFirstResponder(nil)
        case "refresh": store.refresh()
        case "save_preferences":
            let preferences = PanelPreferences(databaseOverride: request["database_override"] as? String,
                                               theme: request["theme"] as? String ?? "light",
                                               language: request["language"] as? String ?? "en")
            store.save(preferences) { [weak self] saved in self?.reply(id, extra: ["saved": saved]) }
            return
        case "state":
            store.request("get_state") { [weak self] result in
                switch result {
                case .success(let value): self?.reply(id, extra: ["state": value])
                case .failure(let error): self?.reply(id, extra: ["error": error.localizedDescription])
                }
            }
            return
        default: reply(id, extra: ["error": "unknown native test action"]); return
        }
        reply(id)
    }

    private func rect(_ window: NSWindow?) -> Any {
        guard let window, window.isVisible, let view = window.contentView else { return NSNull() }
        let frame = window.convertToScreen(view.convert(view.bounds, to: nil))
        return ["x": frame.minX, "y": NSScreen.screens[0].frame.maxY - frame.maxY,
                "width": frame.width, "height": frame.height, "scale": window.backingScaleFactor]
    }

    private func reply(_ id: Any, extra: [String: Any] = [:]) {
        guard let application else { return }
        application.mainWindow.contentView?.layoutSubtreeIfNeeded()
        let picker = NSApp.windows.compactMap { $0 as? NSOpenPanel }.first { $0.isVisible }
        let result: [String: Any] = [
            "id": id, "pid": ProcessInfo.processInfo.processIdentifier,
            "helper_pid": application.store.helperPID as Any? ?? NSNull(),
            "popover": application.popover.isShown,
            "file_picker": picker != nil,
            "picker_sheet": picker?.attachedSheet != nil,
            "picker_urls": picker?.urls.map(\.path) ?? [],
            "action_error": application.store.actionError as Any? ?? NSNull(),
            "autolaunch": application.store.autolaunch as Any? ?? NSNull(),
            "autolaunch_error": application.store.autolaunchError as Any? ?? NSNull(),
            "autolaunch_pending": application.store.autolaunchPending,
            "compact_size": ["width": application.popover.contentSize.width, "height": application.popover.contentSize.height],
            "main": rect(application.mainWindow), "settings": rect(application.settingsWindow),
            "compact": application.popover.isShown ? rect(application.popover.contentViewController?.view.window) : NSNull(),
            "topic": application.store.topic?.name as Any? ?? NSNull(),
            "visible_tasks": application.store.tasks.map(\.id),
            "task": application.store.selectedTask as Any? ?? NSNull(),
            "task_search": application.store.taskSearch,
            "topic_search": application.store.topicSearch,
            "status": application.store.status,
        ].merging(extra) { _, new in new }
        if let data = try? JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]) {
            try? data.write(to: directory.appendingPathComponent("response.json"), options: .atomic)
        }
        busy = false
    }
}
#endif
