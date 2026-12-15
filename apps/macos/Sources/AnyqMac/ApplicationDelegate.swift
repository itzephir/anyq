import AppKit
import SwiftUI

@MainActor
final class ApplicationDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate {
    let store = PanelStore()
    private(set) var mainWindow: NSWindow!
    private(set) var settingsWindow: NSWindow?
    private(set) var statusItem: NSStatusItem!
    let popover = NSPopover()
    private var renderedPreferences: PanelPreferences?
    private var compactReturnApplication: NSRunningApplication?
    private var pendingContextMenuEvent: NSEvent?
    private var presentingContextMenu = false
    private var lastStatusPress: NSEvent?
    private var lastHandledStatusPressTimestamp: TimeInterval?
    #if INTEGRATION_TEST_HOOKS
    private var testDriver: NativeTestDriver?
    private(set) var statusActionCount = 0
    private(set) var statusEventType = -1
    private(set) var statusClickCount = 0
    private(set) var statusNativeClickCount = 0
    private(set) var statusMainRequestedInHandler = false
    private(set) var mainPresentationCount = 0
    private(set) var reopenCount = 0
    private(set) var lastReopenEvent = ""
    private(set) var lastCompactReturnPID: Int32 = 0
    private(set) var lastCompactFocusAccepted = false
    private(set) var lastCompactFocusAttemptPID: Int32 = 0
    private(set) var interactionTrace: [[String: Any]] = []
    private(set) var contextMenuTracking = false

    private func traceInteraction(_ phase: String) {
        var entry: [String: Any] = ["phase": phase]
        entry["time"] = ProcessInfo.processInfo.systemUptime
        entry["active"] = NSApp.isActive
        entry["popover"] = popover.isShown
        entry["target"] = compactReturnApplication?.processIdentifier ?? 0
        entry["target_terminated"] = compactReturnApplication?.isTerminated ?? false
        entry["frontmost"] = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
        entry["event"] = NSApp.currentEvent.map { Int($0.type.rawValue) } ?? -1
        interactionTrace.append(entry)
        if interactionTrace.count > 50 { interactionTrace.removeFirst() }
        testDriver?.recordInteractionTrace(interactionTrace)
    }
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        PanelStyle.registerFonts()
        mainWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        mainWindow.title = "anyq"
        mainWindow.titleVisibility = .hidden
        mainWindow.titlebarAppearsTransparent = true
        mainWindow.titlebarSeparatorStyle = .none
        mainWindow.minSize = NSSize(width: 360, height: 500)
        mainWindow.isReleasedWhenClosed = false
        mainWindow.setFrameAutosaveName("anyq-native-main")
        mainWindow.delegate = self
        mainWindow.contentView = NSHostingView(rootView: MainView(store: store, showSettings: { [weak self] in self?.showSettings() }))
        mainWindow.center()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            if let path = Bundle.main.url(forResource: "tray-template", withExtension: "png"), let image = NSImage(contentsOf: path) {
                image.size = NSSize(width: 18, height: 18)
                image.isTemplate = true
                button.image = image
            }
            button.setAccessibilityLabel("anyq")
            button.setAccessibilityIdentifier("anyq-status-\(ProcessInfo.processInfo.processIdentifier)")
            button.toolTip = "anyq"
            button.target = self
            button.action = #selector(statusClicked(_:))
            button.sendAction(on: [.leftMouseDown, .rightMouseUp])
        }
        popover.behavior = .transient
        popover.delegate = self
        let compact = NSHostingController(rootView: CompactView(
            store: store,
            open: { [weak self] in self?.showMain() },
            settings: { [weak self] in self?.showSettings() },
            quit: { [weak self] in self?.quit(nil) }
        ))
        compact.sizingOptions = [.intrinsicContentSize]
        popover.contentViewController = compact
        resizeCompact()
        store.onState = { [weak self] in self?.updatePresentation() }
        updatePresentation()
        store.connect()
        showMain()
        #if INTEGRATION_TEST_HOOKS
        popover.animates = false
        testDriver = NativeTestDriver(application: self)
        #endif
    }

    @objc private func statusClicked(_ sender: Any?) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.type == .leftMouseDown && event.modifierFlags.contains(.control) {
            guard pendingContextMenuEvent == nil else { return }
            presentContextMenu(event)
        } else if event.type == .leftMouseDown {
            handleStatusPress(event)
        }
    }

    private func handleStatusPress(_ event: NSEvent) {
        // The transient popover can consume the second press and reset clickCount.
        // Both delivery paths use physical press timestamps, without deferring single clicks.
        guard lastHandledStatusPressTimestamp != event.timestamp else { return }
        lastHandledStatusPressTimestamp = event.timestamp
        let previous = lastStatusPress
        let interval = previous.map { event.timestamp - $0.timestamp }
        let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
        let previousPoint = previous.map { $0.window?.convertPoint(toScreen: $0.locationInWindow) ?? point }
        let nearby = previousPoint.map { hypot(point.x - $0.x, point.y - $0.y) <= 4 } ?? false
        let doubleClickInterval = min(NSEvent.doubleClickInterval, 0.2)
        let doubleClick = interval.map { $0 > 0 && $0 <= doubleClickInterval && nearby } == true
        lastStatusPress = event
        let clickCount = doubleClick ? 2 : 1
        #if INTEGRATION_TEST_HOOKS
        traceInteraction("status-press")
        statusActionCount += 1
        statusEventType = Int(event.type.rawValue)
        statusClickCount = clickCount
        statusNativeClickCount = event.clickCount
        statusMainRequestedInHandler = false
        #endif
        if clickCount == 2 {
            showMain()
            #if INTEGRATION_TEST_HOOKS
            statusMainRequestedInHandler = true
            #endif
        } else if clickCount < 2 { togglePopover() }
    }

    private func resetStatusPresses() {
        lastStatusPress = nil
    }

    func togglePopover() {
        guard let button = statusItem.button else { return }
        #if INTEGRATION_TEST_HOOKS
        traceInteraction("toggle")
        #endif
        if popover.isShown {
            restoreCompactFocus()
            popover.close()
        } else {
            pendingContextMenuEvent = nil
            let previous = NSWorkspace.shared.frontmostApplication
            compactReturnApplication = previous?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : previous
            #if INTEGRATION_TEST_HOOKS
            lastCompactReturnPID = compactReturnApplication?.processIdentifier ?? 0
            lastCompactFocusAttemptPID = 0
            traceInteraction("compact-open")
            #endif
            resizeCompact()
            // Choose the popover as key before activation so AppKit does not restore the main window.
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            popover.contentViewController?.view.window?.makeFirstResponder(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        updateVisibility()
    }

    private func queueContextMenu(_ event: NSEvent) {
        guard pendingContextMenuEvent == nil, !presentingContextMenu else { return }
        pendingContextMenuEvent = event
        DispatchQueue.main.async { [weak self] in
            guard let self, let event = self.pendingContextMenuEvent else { return }
            self.pendingContextMenuEvent = nil
            guard self.popover.isShown else { return }
            self.presentContextMenu(event)
        }
    }

    private func presentContextMenu(_ event: NSEvent) {
        guard !presentingContextMenu, let button = statusItem.button else { return }
        resetStatusPresses()
        presentingContextMenu = true
        defer { presentingContextMenu = false }
        let hadCompact = popover.isShown
        if !hadCompact { compactReturnApplication = nil }
        #if INTEGRATION_TEST_HOOKS
        contextMenuTracking = true
        traceInteraction("context-menu-open")
        defer { contextMenuTracking = false; traceInteraction("context-menu-close") }
        #endif
        NSMenu.popUpContextMenu(contextMenu(), with: event, for: button)
        if hadCompact && popover.isShown {
            if NSApp.isActive { restoreCompactFocus() } else { compactReturnApplication = nil }
            popover.close()
        }
    }

    private func restoreCompactFocus() {
        #if INTEGRATION_TEST_HOOKS
        traceInteraction("focus-return")
        #endif
        let previous = compactReturnApplication
        compactReturnApplication = nil
        guard let previous, !previous.isTerminated else { return }
        #if INTEGRATION_TEST_HOOKS
        lastCompactFocusAttemptPID = previous.processIdentifier
        #endif
        NSApp.yieldActivation(to: previous)
        let accepted = previous.activate(from: .current, options: [])
        #if INTEGRATION_TEST_HOOKS
        lastCompactFocusAccepted = accepted
        traceInteraction(accepted ? "focus-accepted" : "focus-declined")
        #else
        _ = accepted
        #endif
    }

    func showMain(topic: String? = nil) {
        resetStatusPresses()
        #if INTEGRATION_TEST_HOOKS
        mainPresentationCount += 1
        #endif
        if let topic { store.selectedTopic = Data(topic.utf8) }
        pendingContextMenuEvent = nil
        compactReturnApplication = nil
        popover.close()
        if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        mainWindow.deminiaturize(nil)
        mainWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        updateVisibility()
        store.refresh()
    }

    @objc func openMain(_ sender: Any?) { showMain() }
    @objc func refresh(_ sender: Any?) { store.refresh() }
    @objc func settings(_ sender: Any?) { showSettings() }

    @objc private func closeWindows(_ sender: Any?) {
        resetStatusPresses()
        pendingContextMenuEvent = nil
        compactReturnApplication = nil
        popover.close()
        settingsWindow?.close()
        mainWindow.close()
        if NSApp.activationPolicy() != .accessory { NSApp.setActivationPolicy(.accessory) }
        updateVisibility()
    }

    @objc private func quit(_ sender: Any?) { NSApp.terminate(sender) }

    func showSettings() {
        resetStatusPresses()
        pendingContextMenuEvent = nil
        compactReturnApplication = nil
        popover.close()
        if settingsWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 570),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            settingsWindow = window
        }
        // Recreate editor state on every opening so Cancel always discards edits.
        settingsWindow?.contentView = NSHostingView(rootView: SettingsView(store: store, close: { [weak self] in
            self?.settingsWindow?.close()
        }))
        settingsWindow?.title = store.text("settings")
        settingsWindow?.appearance = PanelStyle.appearance(store.preferences.theme)
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        updateVisibility()
    }

    func updateVisibility() {
        store.setVisible(mainWindow.isVisible && !mainWindow.isMiniaturized || settingsWindow?.isVisible == true || popover.isShown)
    }

    func popoverShouldClose(_ popover: NSPopover) -> Bool {
        #if INTEGRATION_TEST_HOOKS
        traceInteraction("popover-should-close")
        #endif
        if let event = NSApp.currentEvent, event.type == .keyDown, event.keyCode == 53 {
            resetStatusPresses()
            restoreCompactFocus()
        } else if let event = NSApp.currentEvent,
                  event.type == .leftMouseDown || event.type == .rightMouseDown,
                  let button = statusItem.button, let window = button.window {
            let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
            let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
            if frame.contains(point) {
                // Keep the popover as key while the native context menu tracks.
                if event.type == .rightMouseDown || event.modifierFlags.contains(.control) {
                    queueContextMenu(event)
                    return false
                }
                handleStatusPress(event)
                return false
            }
            resetStatusPresses()
        } else {
            resetStatusPresses()
        }
        return true
    }

    func popoverDidClose(_ notification: Notification) {
        #if INTEGRATION_TEST_HOOKS
        traceInteraction("popover-did-close")
        #endif
        // AppKit can dismiss the popover before the status-button action.
        // That action still needs the return target; a new presentation replaces it.
        updateVisibility()
    }
    func windowDidMiniaturize(_ notification: Notification) { updateVisibility() }
    func windowDidDeminiaturize(_ notification: Notification) { updateVisibility() }
    func windowDidBecomeKey(_ notification: Notification) { updateVisibility(); store.refresh() }
    func windowWillClose(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in self?.updateVisibility() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        #if INTEGRATION_TEST_HOOKS
        reopenCount += 1
        lastReopenEvent = NSAppleEventManager.shared().currentAppleEvent?.description ?? "No current Apple event"
        #endif
        // Status-item activation is not a request to restore another window.
        guard !popover.isShown else { return false }
        showMain()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { store.stop() }

    func resizeCompact() {
        guard let view = popover.contentViewController?.view else { return }
        view.invalidateIntrinsicContentSize()
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize
        let content = NSSize(width: 320, height: ceil(size.height))
        if popover.contentSize != content { popover.contentSize = content }
    }

    private func updatePresentation() {
        DispatchQueue.main.async { [weak self] in self?.resizeCompact() }
        statusItem.button?.toolTip = "anyq · \(store.text(store.status)) · \(store.state?.snapshot?.running ?? 0) / \(store.state?.snapshot?.queued ?? 0)"
        guard renderedPreferences != store.preferences else { return }
        renderedPreferences = store.preferences
        let appearance = PanelStyle.appearance(store.preferences.theme)
        mainWindow.appearance = appearance
        settingsWindow?.appearance = appearance
        settingsWindow?.title = store.text("settings")
        popover.appearance = appearance
        installMainMenu()
    }

    private func item(_ key: String, action: Selector, shortcut: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: store.text(key), action: action, keyEquivalent: shortcut)
        item.target = target
        return item
    }

    private func contextMenu() -> NSMenu {
        let menu = NSMenu()
        let summary = NSMenuItem(title: "\(store.state?.snapshot?.running ?? 0) \(store.text("running")) · \(store.state?.snapshot?.queued ?? 0) \(store.text("queued"))", action: nil, keyEquivalent: "")
        menu.addItem(summary)
        menu.addItem(.separator())
        menu.addItem(item("open", action: #selector(openMain(_:)), target: self))
        menu.addItem(item("refresh", action: #selector(refresh(_:)), target: self))
        menu.addItem(item("settings", action: #selector(settings(_:)), target: self))
        menu.addItem(.separator())
        menu.addItem(item("quit", action: #selector(quit(_:)), target: self))
        return menu
    }

    private func installMainMenu() {
        let bar = NSMenu()
        let application = NSMenu()
        application.addItem(item("settings", action: #selector(settings(_:)), shortcut: ",", target: self))
        application.addItem(.separator())
        application.addItem(item("hide", action: #selector(NSApplication.hide(_:)), shortcut: "h", target: NSApp))
        let others = item("hide_others", action: #selector(NSApplication.hideOtherApplications(_:)), shortcut: "h", target: NSApp)
        others.keyEquivalentModifierMask = [.command, .option]
        application.addItem(others)
        application.addItem(item("show_all", action: #selector(NSApplication.unhideAllApplications(_:)), target: NSApp))
        application.addItem(.separator())
        application.addItem(item("close_window", action: #selector(closeWindows(_:)), shortcut: "q", target: self))
        application.addItem(item("quit", action: #selector(quit(_:)), target: self))
        let appItem = NSMenuItem(title: "anyq", action: nil, keyEquivalent: "")
        appItem.submenu = application
        bar.addItem(appItem)
        let edit = NSMenu(title: store.text("edit"))
        for (key, action, shortcut) in [("cut", "cut:", "x"), ("copy", "copy:", "c"), ("paste", "paste:", "v"), ("select_all", "selectAll:", "a")] {
            edit.addItem(item(key, action: Selector(action), shortcut: shortcut))
        }
        let editItem = NSMenuItem(title: store.text("edit"), action: nil, keyEquivalent: "")
        editItem.submenu = edit
        bar.addItem(editItem)
        let windows = NSMenu(title: store.text("window"))
        windows.addItem(item("open", action: #selector(openMain(_:)), shortcut: "0", target: self))
        windows.addItem(item("refresh", action: #selector(refresh(_:)), shortcut: "r", target: self))
        windows.addItem(item("minimize", action: #selector(NSWindow.performMiniaturize(_:)), shortcut: "m"))
        windows.addItem(item("zoom", action: #selector(NSWindow.performZoom(_:))))
        windows.addItem(item("close", action: #selector(NSWindow.performClose(_:)), shortcut: "w"))
        let windowItem = NSMenuItem(title: store.text("window"), action: nil, keyEquivalent: "")
        windowItem.submenu = windows
        bar.addItem(windowItem)
        NSApp.windowsMenu = windows
        NSApp.mainMenu = bar
    }
}
