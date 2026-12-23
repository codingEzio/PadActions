import SwiftUI
import GameController

let root = Bundle.main.bundleURL.deletingLastPathComponent()
let store = Store(url: root.appendingPathComponent("Local/mappings.json"))

class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate {
    let state = Model(store: store)
    private var window: NSWindow?
    private var item: NSStatusItem?
    private let panel = NSPopover()
    private var monitors: [Any] = []

    @MainActor @objc private func togglePanel() {
        guard let button = item?.button else { return }
        if panel.isShown { MenuPopover.close(panel); return }
        if panel.contentViewController == nil {
            panel.contentViewController = NSHostingController(rootView: ControllerPanel(state: state) { [weak self] in
                self?.showEditor()
            })
        }
        MenuPopover.show(panel, at: button)
        alignPanel()
        guard panel.isShown else { return }
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let local = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            self?.dismissOutside(event)
            return event
        }
        let global = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] event in
            self?.dismissOutside(event)
        }
        monitors = [local, global].compactMap { $0 }
    }

    @MainActor private func dismissOutside(_ event: NSEvent) {
        guard let window = panel.contentViewController?.view.window,
              let button = item?.button, let anchorWindow = button.window else { return }
        let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
        let anchor = anchorWindow.convertToScreen(button.convert(button.bounds, to: nil))
        if !window.frame.contains(point) && !anchor.contains(point) {
            MenuPopover.close(panel)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
    }

    func popoverDidShow(_ notification: Notification) { alignPanel() }

    private func alignPanel() {
        guard let anchor = item?.button?.window, let window = panel.contentViewController?.view.window,
              window.frame.intersects(anchor.frame) else { return }
        let bottom = anchor.screen?.visibleFrame.minY ?? -CGFloat.greatestFiniteMagnitude
        window.setFrameOrigin(NSPoint(x: window.frame.minX, y: max(bottom, anchor.frame.minY - window.frame.height)))
    }

    @MainActor private func showEditor() {
        MenuPopover.close(panel)
        if window == nil {
            let window = makeEditorWindow(state: state)
            window.delegate = self
            window.center()
            self.window = window
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showEditor()
        return true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let appMenu = NSMenu()
        menu.addItem(withTitle: productName, action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "退出 \(productName)", action: #selector(NSApplication.terminate(_:)),
                        keyEquivalent: "q")
        NSApp.mainMenu = menu
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item?.button?.image = NSImage(systemSymbolName: "gamecontroller", accessibilityDescription: productName)
        item?.button?.image?.isTemplate = true
        item?.button?.toolTip = productName
        item?.button?.target = self
        item?.button?.action = #selector(togglePanel)
        panel.delegate = self
        panel.behavior = .applicationDefined
        state.observe()
        if !CommandLine.arguments.contains("--menu-only") { showEditor() }
    }
    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === window { NSApp.terminate(nil) }
    }
    func applicationWillTerminate(_ notification: Notification) { state.attach(nil) }
}

func printJSON<T: Encodable>(_ value: T) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    print(String(decoding: try encoder.encode(value), as: UTF8.self))
}

switch CommandLine.arguments.dropFirst().first {
case "--devices":
    _ = NSApplication.shared
    // Return a snapshot as soon as initial discovery settles, with a
    // bounded wait for slow registration when no controller is visible.
    let deadline = ProcessInfo.processInfo.systemUptime + 1
    var devices = GCController.controllers()
    var stableSince = ProcessInfo.processInfo.systemUptime
    while ProcessInfo.processInfo.systemUptime < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        let next = GCController.controllers()
        if !devices.elementsEqual(next, by: { $0 === $1 }) {
            devices = next
            stableSince = ProcessInfo.processInfo.systemUptime
        }
        if !devices.isEmpty && ProcessInfo.processInfo.systemUptime - stableSince >= 0.05 { break }
    }
    let result = devices.map { [$0.model: orderedButtons($0.inputs)] }
    try printJSON(result)
case "--mappings":
    do { try printJSON(store.read()) }
    catch { fputs("无法读取映射文件\n", stderr); exit(1) }
default:
    let app = NSApplication.shared
    let delegate = Delegate()
    app.delegate = delegate
    app.run()
}
