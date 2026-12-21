import SwiftUI
import GameController

var count = 0
func check(_ passed: Bool, _ name: String) {
    guard passed else { fatalError(name) }
    count += 1
    print("PASS", name)
}

check(Set(sortedKeyNames) == Set(keys.keys), "all key options remain available")

var events = [String]()
var router = Router { action, down in events.append(action.label + (down ? "+" : "-")) }
let key = Action(key: "N", mask: 12)
let click = Action(kind: .mouse, mouse: 1)
let launch = Action(kind: .app, path: "/Example.app")
router.input("A", true, key)
router.setEnabled(true)
router.input("A", true, key)
check(events.isEmpty, "paused and held across enable")
router.input("A", false, nil)
for _ in 0..<100 { router.input("A", true, key) }
router.input("B", true, Action(key: "N"))
router.input("B", false, nil)
check(events == ["⇧⌘N+"], "repeat suppression and overlapping key")
router.input("A", false, click)
check(events.last == "⇧⌘N-", "release original binding")
events.removeAll()
router.input("X", true, launch)
router.input("X", true, launch)
router.input("X", false, launch)
check(events == ["Example+"], "launch only once")
router.input("Y", true, click)
router.setEnabled(false)
router.setEnabled(false)
check(events.suffix(2) == ["鼠标右键+", "鼠标右键-"], "pause releases mouse once")
router.setEnabled(true)
router.input("A", true, key)
router.detach()
check(!router.enabled && router.held.isEmpty && events.last == "⇧⌘N-", "detach resets and releases")
events.removeAll()
router.setEnabled(true)
router.input("B", true, click)
router.input("C", true, key)
router.detach()
check(Set(events.suffix(2)) == ["鼠标右键-", "⇧⌘N-"] && events.count == 4, "release all simultaneous outputs")
let event = makeEvent(key, down: true)!
check(event.type == .keyDown && event.flags == [.maskCommand,.maskShift] &&
      event.getIntegerValueField(.keyboardEventKeycode) == 45, "shortcut flags and code, no posting")
check(makeEvent(key, down: false)?.type == .keyUp, "key up")
for i in 0...2 {
    let mouse = Action(kind: .mouse, mouse: i)
    check(makeEvent(mouse, down: true)?.type == [.leftMouseDown,.rightMouseDown,.otherMouseDown][i] &&
          makeEvent(mouse, down: false)?.type == [.leftMouseUp,.rightMouseUp,.otherMouseUp][i],
          "mouse pair \(i), no posting")
}

_ = NSApplication.shared
let temp = URL(fileURLWithPath: ".build").appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: temp) }
let store = Store(url: temp.appendingPathComponent("test.json"))
let model = Model(store: store)
model.router = Router { _,_ in fatalError("unexpected action") }
model.model = "DualShock 4 · Wireless Controller"
model.buttons = (Array(names.keys) + Array(faces.keys)).sorted()
let diagramIDs = PadKey.layout.map(\.id)
check(model.additionalButtons == ["Touchpad Button"], "unplaced controls reachable from map menu")
for id in diagramIDs + model.additionalButtons {
    model.selectOnMap(id)
    check(model.selected == id, "map selects " + id)
}
model.selectOnMap("unavailable")
check(model.selected == "Touchpad Button" && model.seen.isEmpty && model.presses == 0 &&
      model.profile.isEmpty && model.router.held.isEmpty, "map cannot fire or fabricate input")
model.selectOnMap("Button X")
model.draft = click
model.selectOnMap("Button Y")
model.selectOnMap("Button X")
check(model.draft == click, "return to draft via map")
model.drafts.removeAll()
model.receive("Button A", true)
check(model.selected == "Button A" && model.profile.isEmpty, "press to select without execution")
model.draft = key
model.receive("Button B", true)
model.receive("Button A", false)
model.receive("Button A", true)
check(model.draft == key, "draft survives switching")
var changed = key
changed.path = "/Unused.app"
model.save(changed)
check(try store.read()[model.model]?["Button A"] == key, "save and reopen")
model.save(click)
check(try store.read()[model.model]?["Button A"] == click, "replace and reopen")
model.save(nil)
check(try store.read()[model.model]?.isEmpty == true, "clear and reopen")
model.save(launch)
check(Model(store: store).profiles == model.profiles, "restart with app binding")
try Data("bad".utf8).write(to: store.url)
let broken = Model(store: store)
broken.model = "test"
broken.selected = "A"
broken.save(key)
check(broken.blocked && (try? Data(contentsOf: store.url)) == Data("bad".utf8), "protect corrupted data")

let failed = Model(store: Store(url: store.url.appendingPathComponent("child.json")))
failed.model = "fixture"
failed.selected = "Button A"
failed.blocked = false
failed.draft = key
failed.save(key)
check(failed.profile.isEmpty && failed.draft == key && !failed.error.isEmpty, "save failure preserves draft")

check(recordedKey(45, [.command,.shift]) == key, "shortcut capture matches outgoing modifiers")
check(recordedKey(65535, []) == nil, "unknown key rejected")
let mixed = Model(store: Store(url: temp.appendingPathComponent("mixed.json")))
mixed.model = "fixture"
mixed.buttons = ["Touchpad Button", "Button X", "Button Y"]
mixed.selected = "Touchpad Button"
mixed.save(launch)
mixed.selected = "Button X"
mixed.save(key)
mixed.selected = "Button Y"
mixed.save(click)
mixed.selected = "Touchpad Button"
var launches = [Action]()
mixed.router = Router { action, _ in launches.append(action) }
mixed.updateTrust(false)
check(mixed.available == 1 && !mixed.router.enabled, "app-only availability without access")
mixed.testLaunch()
check(launches.isEmpty, "no trial while paused")
mixed.router.setEnabled(true)
mixed.testLaunch()
check(launches == [launch] && mixed.router.held.isEmpty, "trial routes saved touchpad binding once")
mixed.updateTrust(true)
check(!mixed.router.enabled && mixed.available == 3, "access change requires explicit re-enable")
mixed.router.setEnabled(true)
mixed.updateTrust(false)
check(!mixed.router.enabled && mixed.available == 1, "revocation pauses mixed bindings")
mixed.selected = "Button X"
mixed.router.setEnabled(true)
mixed.testLaunch()
check(launches == [launch], "trial never posts keyboard events")

let first = GCController.withExtendedGamepad()
let second = GCController.withExtendedGamepad()
let live = Model(store: Store(url: temp.appendingPathComponent("controllers.json")))
live.router = Router { _,_ in fatalError("unexpected device output") }
live.connect([first,second], preferred: second)
check(live.current === second, "use system current, not first controller")
live.physical(first, "Button A", true)
live.physical(first, "Button A", true)
check(live.presses == 1, "repeated down does not inflate count")
check(live.buttons == orderedButtons(first.inputs), "CLI and live layout use identical IDs")
live.physical(first, "Button A", false)
check(live.current === first && live.selected == "Button A" && live.seen == ["Button A"], "follow active controller and first press")
live.rename("Example pad")
check(Model(store: live.store).aliases[live.model] == "Example pad", "controller alias survives relaunch")
live.router.setEnabled(true)
live.physical(second, "Button B", true)
check(live.current === first && live.presses == 1, "ignore other controller during output")
live.connect([second], preferred: second)
check(live.current === second && !live.router.enabled && live.seen.isEmpty, "disconnect pauses and resets evidence")
live.physical(first, "Button B", true)
check(live.current === second && live.seen.isEmpty, "stale controller ignored")
live.buttons.append("Touchpad Button")
check(!live.visibleButtons.contains("Touchpad Button"), "unconfirmed touchpad hidden")
live.physical(second, "Touchpad Button", true)
check(live.visibleButtons.contains("Touchpad Button"), "actual touchpad event reveals input")
check(mixed.presses == 0 && mixed.seen.isEmpty, "software trial excluded from physical readings")
live.connect([], preferred: nil)
let fixture = GCController.withExtendedGamepad()
live.connect([fixture], preferred: fixture)
fixture.extendedGamepad!.buttonA.setValue(1)
RunLoop.main.run(until: Date().addingTimeInterval(0.05))
check(live.lastInput == "Button A" && live.router.held.contains("Button A"), "native GameController press callback")
fixture.extendedGamepad!.buttonA.setValue(0)
RunLoop.main.run(until: Date().addingTimeInterval(0.05))
check(live.router.held.isEmpty && live.presses == 1, "native GameController release callback")
live.connect([], preferred: nil)

check(PadKey.identifiers.count == 17, "all diagram keys cached")
let ids = PadKey.layout.map(\.id)
check(Set(ids).count == ids.count && Set(ids) == Set(model.buttons).subtracting(["Touchpad Button"]), "each physical reference occurs once")
check(PadKey.layout.first { $0.mark == "RS / R3" }?.id == "Right Thumbstick Button", "RS points to right stick click")
check(PadKey.layout.allSatisfy { !$0.hint.isEmpty && $0.x > 0 && $0.x < 540 && $0.y > 0 && $0.y < 330 }, "location hints and anchors")
model.router.detach()
model.selected = "Right Thumbstick Button"
model.profiles[model.model] = [model.selected: Action(kind: .app, path: "/Applications/Example.app")]
model.aliases[model.model] = "Example Controller"
if CommandLine.arguments.contains("--sheet") {
    let host = NSHostingView(rootView: ButtonGuide(state: model, hovered: .constant(nil)).padding(22).frame(width:580,height:485)
        .background(Color(nsColor:.windowBackgroundColor)))
    let w = NSWindow(contentRect: NSRect(x:0,y:0,width:580,height:485), styleMask:.borderless,backing:.buffered,defer:false)
    w.appearance = NSAppearance(named:.darkAqua)
    w.contentView = host
    host.layoutSubtreeIfNeeded()
    let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds,to:rep)
    try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/guide.png"))
}
// Exercise the shipping editor and its native popup while changing selections.
do {
    model.selectOnMap("Button X")
    model.draft = key
    let editor = makeEditorWindow(state: model)
    let view = editor.contentView!
    func popup(_ view: NSView) -> NSPopUpButton? {
        if let menu = view as? NSPopUpButton, menu.numberOfItems == sortedKeyNames.count { return menu }
        for child in view.subviews {
            if let menu = popup(child) { return menu }
        }
        return nil
    }
    view.layoutSubtreeIfNeeded()
    let menu = popup(view)
    check(menu != nil && menu?.titleOfSelectedItem == key.key, "native key menu shows draft")
    model.selectOnMap("Button Y")
    view.needsLayout = true
    view.layoutSubtreeIfNeeded()
    check(popup(view) === menu && menu?.titleOfSelectedItem == Action().key, "reuse menu and reset selection")
    menu?.selectItem(withTitle: "Z")
    if let menu { _ = menu.sendAction(menu.action, to: menu.target) }
    check(model.draft.key == "Z" && !editor.isVisible, "native selection updates only current draft")
    model.selectOnMap("Button X")
    check(model.draft == key, "other button draft preserved")
    model.drafts.removeAll()
}
let sheet = NSImage(size: NSSize(width: 1680, height: 640))
sheet.lockFocus()
for i in 0...1 {
    model.selected = i == 0 ? "Button X" : "Right Thumbstick Button"
    if i == 0 { model.draft = key } else { model.drafts.removeAll() }
    let size = i == 0 ? NSSize(width: 720,height: 490) : NSSize(width: 920,height: 590)
    let host = NSHostingView(rootView: MapperView(state: model))
    let window = NSWindow(contentRect: NSRect(origin: .zero,size: size), styleMask: [.borderless],
                          backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: i == 0 ? .aqua : .darkAqua)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: rep)
    let x = CGFloat(i * 740)
    NSColor.white.setFill()
    NSRect(x:x,y:0,width:size.width,height:640).fill()
    NSColor(calibratedWhite: i == 0 ? 0.96 : 0.15, alpha:1).setFill()
    NSRect(x:x,y:0,width:size.width,height:size.height).fill()
    NSImage(cgImage: rep.cgImage!, size: size).draw(at: NSPoint(x:x,y:0), from: .zero, operation: .sourceOver, fraction: 1)
    ("\(i+1)  \(Int(size.width)) px" as NSString).draw(at: NSPoint(x:x,y:610),
        withAttributes: [.foregroundColor:NSColor.black])
    check(!window.isVisible && host.bounds.size == size, "offscreen layout \(size)")
}
sheet.unlockFocus()
if CommandLine.arguments.contains("--sheet") {
    try NSBitmapImageRep(data: sheet.tiffRepresentation!)!.representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: ".build/views.png"))
}
for theme in [NSAppearance.Name.aqua, .darkAqua] {
    let host = NSHostingView(rootView: ControllerPanel(state: model, openEditor: {}))
    let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: theme)
    window.contentView = host
    window.setContentSize(host.fittingSize)
    host.layoutSubtreeIfNeeded()
    check(!window.isVisible && host.bounds.size == NSSize(width: 300, height: 480), "menu panel")
    if CommandLine.arguments.contains("--sheet") {
        let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!
            .write(to: URL(fileURLWithPath: ".build/\(theme.rawValue).png"))
    }
}
print("\(count) checks passed")
