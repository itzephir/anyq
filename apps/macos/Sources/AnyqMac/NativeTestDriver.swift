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

    func recordInteractionTrace(_ entries: [[String: Any]]) {
        if let data = try? JSONSerialization.data(withJSONObject: entries, options: [.sortedKeys]) {
            try? data.write(to: directory.appendingPathComponent("interactions.json"), options: .atomic)
        }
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
        case "minimize_main": application.mainWindow.miniaturize(nil)
        case "scroll_bottom":
            func scroll(_ view: NSView) {
                if let viewport = view as? NSScrollView, let document = viewport.documentView {
                    viewport.contentView.scroll(to: NSPoint(x: 0, y: max(0, document.bounds.height - viewport.contentSize.height)))
                    viewport.reflectScrolledClipView(viewport.contentView)
                }
                for child in view.subviews { scroll(child) }
            }
            if let view = application.mainWindow.contentView { scroll(view) }
        case "render_preview":
            // Developer preview only; acceptance always captures actual WindowServer pixels.
            let view = (request["surface"] as? String == "compact"
                ? application.popover.contentViewController?.view
                : request["surface"] as? String == "settings"
                    ? application.settingsWindow?.contentView : application.mainWindow.contentView)
            if let view, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: bitmap)
                try? bitmap.representation(using: .png, properties: [:])?.write(to: directory.appendingPathComponent("preview.png"))
            }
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

    private func rect(_ view: NSView?) -> Any {
        guard let view, let window = view.window, window.isVisible, !view.isHiddenOrHasHiddenAncestor else { return NSNull() }
        let frame = window.convertToScreen(view.convert(view.bounds, to: nil))
        return ["x": frame.minX, "y": NSScreen.screens[0].frame.maxY - frame.maxY,
                "width": frame.width, "height": frame.height, "scale": window.backingScaleFactor]
    }

    private func reply(_ id: Any, extra: [String: Any] = [:]) {
        guard let application else { return }
        application.mainWindow.contentView?.layoutSubtreeIfNeeded()
        let picker = NSApp.windows.compactMap { $0 as? NSOpenPanel }.first { $0.isVisible }
        var result: [String: Any] = ["id": id, "pid": ProcessInfo.processInfo.processIdentifier]
        result["helper_pid"] = application.store.helperPID as Any? ?? NSNull()
        result["popover"] = application.popover.isShown
        result["active"] = NSApp.isActive
        result["status_action_count"] = application.statusActionCount
        result["status_event_type"] = application.statusEventType
        result["status_click_count"] = application.statusClickCount
        result["status_native_click_count"] = application.statusNativeClickCount
        result["status_main_requested_in_handler"] = application.statusMainRequestedInHandler
        result["main_presentation_count"] = application.mainPresentationCount
        result["reopen_count"] = application.reopenCount
        result["last_reopen_event"] = application.lastReopenEvent
        result["last_compact_return_pid"] = application.lastCompactReturnPID
        result["last_compact_focus_accepted"] = application.lastCompactFocusAccepted
        result["last_compact_focus_attempt_pid"] = application.lastCompactFocusAttemptPID
        result["interaction_trace"] = application.interactionTrace
        result["activation_policy"] = NSApp.activationPolicy().rawValue
        result["context_menu_tracking"] = application.contextMenuTracking
        result["file_picker"] = picker != nil
        result["picker_sheet"] = picker?.attachedSheet != nil
        result["picker_key"] = picker?.isKeyWindow == true
        result["picker_prompt"] = picker?.prompt as Any? ?? NSNull()
        result["picker_urls"] = picker?.urls.map(\.path) ?? []
        result["action_error"] = application.store.actionError as Any? ?? NSNull()
        result["autolaunch"] = application.store.autolaunch as Any? ?? NSNull()
        result["autolaunch_error"] = application.store.autolaunchError as Any? ?? NSNull()
        result["autolaunch_pending"] = application.store.autolaunchPending
        result["compact_size"] = ["width": application.popover.contentSize.width, "height": application.popover.contentSize.height]
        result["compact_window_class"] = application.popover.contentViewController?.view.window.map { NSStringFromClass(type(of: $0)) } as Any? ?? NSNull()
        result["compact_is_panel"] = application.popover.contentViewController?.view.window is NSPanel
        result["application_main_window"] = NSApp.mainWindow?.windowNumber as Any? ?? NSNull()
        result["application_key_window"] = NSApp.keyWindow?.windowNumber as Any? ?? NSNull()
        result["main"] = rect(application.mainWindow.contentView)
        result["main_buttons"] = [
            "close": rect(application.mainWindow.standardWindowButton(.closeButton)),
            "minimize": rect(application.mainWindow.standardWindowButton(.miniaturizeButton)),
            "zoom": rect(application.mainWindow.standardWindowButton(.zoomButton))
        ]
        result["main_visible"] = application.mainWindow.isVisible
        result["main_minimized"] = application.mainWindow.isMiniaturized
        result["main_window_number"] = application.mainWindow.windowNumber
        result["settings"] = rect(application.settingsWindow?.contentView)
        result["compact"] = application.popover.isShown ? rect(application.popover.contentViewController?.view.window?.contentView) : NSNull()
        result["topic"] = application.store.topic?.name as Any? ?? NSNull()
        result["visible_tasks"] = application.store.tasks.map(\.id)
        result["task"] = application.store.selectedTask as Any? ?? NSNull()
        result["task_search"] = application.store.taskSearch
        result["topic_search"] = application.store.topicSearch
        result["status"] = application.store.status
        result.merge(extra) { _, new in new }
        if let data = try? JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]) {
            try? data.write(to: directory.appendingPathComponent("response.json"), options: .atomic)
        }
        busy = false
    }
}
#endif
