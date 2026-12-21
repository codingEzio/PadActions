import AppKit
import GameController
import Observation

@Observable final class Model {
    var devices: [GCController] = []
    var current: GCController?
    var model = ""
    var buttons: [String] = []
    var selected = ""
    var profiles: Profiles = [:]
    var drafts: Profiles = [:]
    var trusted = false
    var error = ""
    var blocked = false
    var router = Router { _,_ in }
    var aliases = [String: String]()
    var seen = Set<String>()
    var lastInput = ""
    var presses = 0

    var aliasURL: URL { store.url.deletingLastPathComponent().appendingPathComponent("names.json") }
    var displayName: String { aliases[model] ?? model }
    var visibleButtons: [String] {
        buttons.filter { id in
            id != "Touchpad Button" || seen.contains(id) || profile[id] != nil || drafts[model]?[id] != nil
        }
    }
    func rename(_ name: String) {
        var next = aliases
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        next[model] = clean.isEmpty ? nil : String(clean.prefix(40))
        do {
            try FileManager.default.createDirectory(at: aliasURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: aliasURL, options: .atomic)
            aliases = next
        } catch { self.error = "无法保存手柄名称。" }
    }
    @ObservationIgnored private var observers = [NSObjectProtocol]()
    let store: Store

    var profile: Profile { profiles[model] ?? [:] }
    var draft: Action {
        get { drafts[model]?[selected] ?? profile[selected] ?? Action() }
        set { drafts[model, default: [:]][selected] = newValue }
    }
    @ObservationIgnored lazy var spotify = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client")

    func permitted(_ action: Action) -> Bool { action.kind == .app || trusted }
    var available: Int { buttons.lazy.compactMap { self.profile[$0] }.filter(permitted).count }

    func openAccess() {
        let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: address), NSWorkspace.shared.open(url) { return }
        error = "请手动打开「系统设置 › 隐私与安全性 › 辅助功能」。"
    }

    func testLaunch() {
        let id = selected
        guard router.enabled, profile[id]?.kind == .app, !router.held.contains(id) else { return }
        receive(id, true)
        receive(id, false)
    }

    init(store: Store) {
        self.store = store
        do { profiles = try store.read() }
        catch {
            blocked = true
            self.error = "无法读取映射，已保护原文件。请检查 Local/mappings.json 后重启。"
        }
        if FileManager.default.fileExists(atPath: aliasURL.path) {
            do { aliases = try JSONDecoder().decode([String:String].self, from: Data(contentsOf: aliasURL)) }
            catch { self.error = "无法读取手柄别名，显示系统名称。" }
        }
        router.emit = { [weak self] action, down in
            if action.kind == .app {
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: action.path),
                    configuration: .init()) { _, failure in
                    if let failure {
                        DispatchQueue.main.async { self?.error = "启动失败，请重新选择应用。\(failure.localizedDescription)" }
                    }
                }
            } else if let event = makeEvent(action, down: down) {
                event.post(tap: .cghidEventTap)
            } else {
                DispatchQueue.main.async { self?.error = "无法创建输入事件，请暂停后重试。" }
            }
        }
    }

    func observe() {
        GCController.shouldMonitorBackgroundEvents = true
        for name in [Notification.Name.GCControllerDidConnect, .GCControllerDidDisconnect,
                     NSApplication.didBecomeActiveNotification, .GCControllerDidBecomeCurrent] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil,
                queue: .main) { [weak self] note in
                guard let self else { return }
                if note.name == .GCControllerDidBecomeCurrent, let device = note.object as? GCController {
                    self.follow(device)
                    return
                }
                if note.name == .GCControllerDidDisconnect, let device = note.object as? GCController,
                   device === self.current { self.attach(nil) }
                self.refresh()
            })
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name,
                object: nil, queue: .main) { [weak self] _ in self?.enable(false) })
        }
        refresh()
    }

    func refresh() {
        connect(GCController.controllers(), preferred: GCController.current)
        checkAccess()
    }

    func connect(_ connected: [GCController], preferred: GCController?) {
        for old in devices where !connected.contains(where: { $0 === old }) {
            old.inputs.values.forEach { $0.pressedChangedHandler = nil }
        }
        for device in connected where !devices.contains(where: { $0 === device }) {
            device.handlerQueue = .main
            for (id, button) in device.inputs {
                button.pressedChangedHandler = { [weak self, weak device] _, _, down in
                    guard let self, let device else { return }
                    self.physical(device, id, down)
                }
            }
        }
        if !devices.elementsEqual(connected, by: { $0 === $1 }) { devices = connected }
        if current == nil || !devices.contains(where: { $0 === current }) {
            attach(devices.first(where: { $0 === preferred }) ?? devices.first)
        }
    }

    // Follow real input while learning. Enabled output stays bound to one device.
    func follow(_ device: GCController) {
        guard !router.enabled, device !== current, devices.contains(where: { $0 === device }) else { return }
        attach(device)
    }

    func physical(_ device: GCController, _ id: String, _ down: Bool) {
        if down { follow(device) }
        guard device === current, buttons.contains(id) else { return }
        if down && !router.held.contains(id) {
            if !seen.contains(id) { seen.insert(id) }
            lastInput = id
            presses += 1
        }
        receive(id, down)
    }

    func checkAccess() {
        updateTrust(AXIsProcessTrusted())
    }

    func updateTrust(_ allowed: Bool) {
        if router.enabled && trusted != allowed && profile.values.contains(where: { $0.kind != .app }) { enable(false) }
        trusted = allowed
    }

    func enable(_ value: Bool) {
        if value {
            checkAccess()
            guard current != nil, !blocked, available > 0 else { return }
            error = ""
        }
        router.setEnabled(value)
    }

    func attach(_ device: GCController?) {
        router.detach()
        lastInput = ""
        presses = 0
        seen.removeAll()
        current = device
        model = device?.model ?? ""
        selected = ""
        buttons = []
        guard let device else { return }
        let inputs = device.inputs
        buttons = orderedButtons(inputs)
        selected = buttons.first(where: { profile[$0] != nil }) ?? ""
        for (id, button) in inputs where button.isPressed { router.input(id, true, nil) }
    }

    func receive(_ id: String, _ down: Bool) {
        let action = profile[id]
        if down && router.enabled && action?.kind != .app && action != nil { checkAccess() }
        let fresh = router.input(id, down, action.flatMap { permitted($0) ? $0 : nil })
        if fresh && !router.enabled { selected = id }
    }

    func save(_ action: Action?) {
        guard !blocked, !router.enabled, !selected.isEmpty, action?.valid != false else { return }
        var next = profiles
        next[model, default: [:]][selected] = action.map { value in
            switch value.kind {
            case .key: return Action(key: value.key, mask: value.mask)
            case .mouse: return Action(kind: .mouse, mouse: value.mouse)
            case .app: return Action(kind: .app, path: value.path)
            }
        }
        do {
            try store.save(next)
            profiles = next
            drafts[model]?[selected] = nil
            error = ""
        } catch { self.error = "保存失败，草稿已保留。\(error.localizedDescription)" }
    }

    func label(_ id: String) -> String {
        if faces[id] != nil { return "面键 " + id.suffix(1) }
        return names[id] ?? id
    }

    func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        let owner = model, id = selected
        var value = draft
        if panel.runModal() == .OK, let url = panel.url {
            value.path = url.path
            drafts[owner, default: [:]][id] = value
            if model == owner { selected = id }
        }
    }
}

extension Model {
    var additionalButtons: [String] {
        return buttons.filter { !PadKey.identifiers.contains($0) }
    }

    func selectOnMap(_ id: String) {
        guard buttons.contains(id) else { return }
        selected = id
    }
}
