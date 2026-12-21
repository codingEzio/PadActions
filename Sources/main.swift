import SwiftUI
import GameController

let root = Bundle.main.bundleURL.deletingLastPathComponent()
let store = Store(url: root.appendingPathComponent("Local/mappings.json"))

class Delegate: NSObject, NSApplicationDelegate {
    let state = Model(store: store)
    var window: NSWindow!
    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let appMenu = NSMenu()
        menu.addItem(withTitle: productName, action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "退出 \(productName)", action: #selector(NSApplication.terminate(_:)),
                        keyEquivalent: "q")
        NSApp.mainMenu = menu
        state.observe()
        window = NSWindow(contentViewController: NSHostingController(rootView: MapperView(state: state)))
        window.title = productName
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(.init(width: 900, height: 640))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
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
    let monitor = Model(store: store)
    monitor.observe()
    RunLoop.main.run(until: Date().addingTimeInterval(1))
    monitor.refresh()
    let result = monitor.devices.map { device in
        monitor.attach(device)
        return [monitor.model: monitor.buttons]
    }
    monitor.attach(nil)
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
